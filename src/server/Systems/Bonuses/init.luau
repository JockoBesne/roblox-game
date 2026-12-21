--!strict
-- Bonus entre les vagues (GAME.md, section 5).
-- - Début de pause : 3 cartes tirées pour chaque joueur en jeu (BonusRules.draw), envoyées par BonusOffer.
-- - ChooseBonus(id) : accepté pendant la pause, une seule fois, si l'id fait partie de l'offre du joueur.
-- - Fin de pause sans choix : une des cartes au hasard.
-- - Effets : Pieds légers (vitesse), Dash rapide (recharge), Tirelire (pièces), Vie en plus, Bouclier bulle,
--   Réflexes (InvincibleBonus), Fantôme (Ghost), Phénix (Phoenix),
--   Roi de l'arène (ArenaKing, pièces ×2). Attributs lus par Lives et par les contrôleurs client.
--   Tout est remis à zéro au départ de la manche suivante et au retour en salle d'attente.
-- Signal Bonuses.cardTaken(player, id, count) : une carte est prise (count : combien de fois pendant la Coupe) (choisie, ou tirée au hasard faute de choix).
-- Attribut Bonuses sur chaque Player : JSON { id = cumul }, pour l'affichage.
-- Attribut Joker : id de l'épique ou légendaire tenue ("" = aucune). En prendre une autre retire l'effet de
-- l'ancienne (BonusRules.replacedJoker) ; l'ancienne reste comptée et ne revient pas de la manche.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local BonusData = require(ReplicatedStorage.Shared.BonusData)
local Check = require(ReplicatedStorage.Shared.Util.Check)
local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local Types = require(ReplicatedStorage.Shared.Types)
local BonusRules = require(script.BonusRules)
local Dash = require(script.Parent.Dash)
local Lives = require(script.Parent.Lives)
local Round = require(script.Parent.Round)
local RoundRules = require(script.Parent.Round.RoundRules)

local CARDS = 3

local Bonuses = {
	Place = "Match", -- partie seulement (Shared/Bootstrap)
	cardTaken = Signal.new() :: Signal.Signal<Player, string, number>,
}

local owned: { [Player]: BonusRules.Owned } = {}
local offers: { [Player]: { string } } = {}
local connections: { [Player]: RBXScriptConnection } = {}
local rng = Random.new()

local function count(player: Player, id: string): number
	local mine = owned[player]
	return mine and mine[id] or 0
end

local function applySpeed(player: Player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.WalkSpeed = StarterPlayer.CharacterWalkSpeed * (1 + 0.1 * count(player, "LightFeet"))
	end
end

local function applyCoins(player: Player)
	-- Tirelire +20 % par carte, Roi de l'arène ×2 tant qu'il est le joker : les deux se multiplient.
	player:SetAttribute(
		"CoinMultiplier",
		(1 + 0.2 * count(player, "PiggyBank")) * (if player:GetAttribute("Joker") == "ArenaKing" then 2 else 1)
	)
end

-- Retire l'effet d'une carte joker remplacée.
local function removeJoker(player: Player, id: string)
	if id == "Ghost" or id == "Phoenix" or id == "ArenaKing" or id == "Recovery" or id == "EternalShield" then
		player:SetAttribute(id, false)
	end
	if id == "ArenaKing" then
		applyCoins(player)
	end
end

local function publish(player: Player)
	player:SetAttribute("Bonuses", HttpService:JSONEncode(owned[player] or {}))
end

local function apply(player: Player, id: string)
	local mine = owned[player] or {}
	owned[player] = mine
	mine[id] = (mine[id] or 0) + 1
	local bonus = BonusData.byId[id]
	if bonus and BonusData.isJoker(bonus) then
		local current = player:GetAttribute("Joker")
		local replaced = BonusRules.replacedJoker(if typeof(current) == "string" then current else "", id)
		player:SetAttribute("Joker", id) -- avant de retirer l'ancienne : le client sait que ce n'est pas une renaissance
		if replaced then
			removeJoker(player, replaced)
		end
	end
	if id == "LightFeet" then
		applySpeed(player)
	elseif id == "FastDash" then
		Dash.freeze(player)
		player:SetAttribute("DashCooldown", math.max(Config.Dash.MinCooldown, Config.Dash.Cooldown - 0.5 * mine[id]))
	elseif id == "LongDash" then
		-- lu par Controllers/Dash (glissement) et Systems/Movement (anti-triche)
		player:SetAttribute("DashDistance", Config.Dash.Distance + 3 * mine[id])
	elseif id == "Spring" then
		-- lu par Controllers/Jump (saut et double saut) et Systems/Movement (anti-triche)
		player:SetAttribute("JumpBonus", 2 * mine[id])
	elseif id == "DoubleDash" then
		Dash.freeze(player)
		player:SetAttribute("DashCharges", 2) -- lu par Systems/Dash
	elseif id == "PiggyBank" or id == "ArenaKing" then
		applyCoins(player)
		if id == "ArenaKing" then
			player:SetAttribute("ArenaKing", true) -- aura dorée et annonce, côté client
		end
	elseif id == "Reflexes" then
		player:SetAttribute("InvincibleBonus", Config.Lives.ReflexesTime * mine[id])
	elseif id == "Ghost" then
		player:SetAttribute("Ghost", true)
	elseif id == "LongBreath" or id == "Grazer" then
		player:SetAttribute(id, mine[id]) -- lus par Systems/Combo
	elseif id == "Lynx" then
		player:SetAttribute("Lynx", true) -- lu par Systems/Cannons
	elseif id == "Phoenix" then
		player:SetAttribute("Phoenix", true)
	elseif id == "Recovery" then
		player:SetAttribute("Recovery", true) -- lu par Systems/Lives
	elseif id == "EternalShield" then
		player:SetAttribute("EternalShield", true) -- lu par Systems/Lives (retour de la bulle) et CharacterFx (annonce)
		Lives.giveShield(player)
	elseif id == "ExtraLife" then
		Lives.addLife(player)
	elseif id == "BubbleShield" then
		Lives.giveShield(player)
	end
	publish(player)
	Bonuses.cardTaken.fire(player, id, mine[id])
end

-- Bonus de la manche effacés (Lives remet lui-même ses attributs Shield et CoinMultiplier à zéro).
local function reset(player: Player)
	owned[player] = nil
	offers[player] = nil
	player:SetAttribute("Joker", "")
	Dash.freeze(player)
	player:SetAttribute("DashCooldown", Config.Dash.Cooldown)
	player:SetAttribute("DashDistance", Config.Dash.Distance)
	player:SetAttribute("JumpBonus", 0)
	player:SetAttribute("DashCharges", 1)
	player:SetAttribute("InvincibleBonus", 0)
	player:SetAttribute("Ghost", false)
	player:SetAttribute("Phoenix", false)
	player:SetAttribute("Recovery", false)
	player:SetAttribute("EternalShield", false)
	player:SetAttribute("ArenaKing", false)
	player:SetAttribute("LongBreath", 0)
	player:SetAttribute("Grazer", 0)
	player:SetAttribute("Lynx", false)
	applySpeed(player)
	publish(player)
end

local function onPhaseChanged(previous: RoundRules.State, state: RoundRules.State)
	if state.phase == "Starting" then
		for _, player in Players:GetPlayers() do
			reset(player)
		end
	elseif state.phase == "Pause" then
		for _, player in Players:GetPlayers() do
			if Round.isPlaying(player) then
				local lives = player:GetAttribute("Lives")
				local ids = BonusRules.draw(
					owned[player] or {},
					if typeof(lives) == "number" then lives else 0,
					CARDS,
					rng,
					state.wave
				)
				if #ids > 0 then
					offers[player] = ids
					local offer: Types.BonusOffer = { ids = ids, endsAt = state.endsAt }
					Net.fireClient("BonusOffer", player, offer)
				end
			end
		end
	elseif previous.phase == "Pause" then
		-- Pas de choix à temps : une des cartes au hasard (même si le joueur a été éliminé entre-temps, rien à
		-- craindre : ses bonus seront effacés au départ suivant).
		for player, ids in offers do
			offers[player] = nil
			if player.Parent then -- parti pendant la pause : rien à donner (ni annonce de légendaire)
				apply(player, ids[rng:NextInteger(1, #ids)])
			end
		end
	end
end

local function onChoose(player: Player, id: string)
	if not Round.isPlaying(player) then
		offers[player] = nil
		return
	end
	if Round.getState().phase ~= "Pause" or not BonusRules.isValidChoice(offers[player], id) then
		return
	end
	offers[player] = nil -- avant l'effet : un deuxième message ne peut plus rien choisir
	apply(player, id)
	if next(offers) == nil then
		Round.endPauseSoon()
	end
end

function Bonuses.init()
	local function onPlayerAdded(player: Player)
		connections[player] = player.CharacterAdded:Connect(function()
			applySpeed(player) -- Pieds légers survit à la réapparition
		end)
		reset(player) -- attributs des bonus présents dès l'arrivée
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		owned[player] = nil
		offers[player] = nil
		local connection = connections[player]
		if connection then
			connection:Disconnect()
			connections[player] = nil
		end
	end)
	Round.onPhaseChanged(onPhaseChanged)
	Net.on("ChooseBonus", function(id)
		return Check.string(id, 32)
	end, onChoose)
end

return Bonuses
