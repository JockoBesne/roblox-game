--!strict
-- Bonus entre les vagues (GAME.md, section 5).
-- - Début de pause : 3 cartes tirées pour chaque joueur en jeu (BonusRules.draw), envoyées par BonusOffer.
-- - ChooseBonus(id, case) : accepté pendant la pause, une seule fois, si l'id fait partie de l'offre du joueur. `case`
--   (1 ou 2) : carte joker à remplacer quand les deux cases sont pleines. id "" : le joueur jette, il ne prend rien.
-- - Fin de pause sans choix : une carte au hasard, jamais une qui en remplacerait une autre.
-- - Effets : Pieds légers (vitesse), Dash rapide (recharge), Tirelire (pièces), Vie en plus, Bouclier bulle,
--   Réflexes (InvincibleBonus), Fantôme (Ghost), Phénix (Phoenix),
--   Roi de l'arène (ArenaKing, pièces +100 %)… Vitesse et recharge du dash : refresh. Cartes qui réagissent à une
--   esquive, une touche ou une fin de vague : Systems/CardReactions. Attributs lus par Lives et par les contrôleurs client.
--   Tout est remis à zéro au départ de la manche suivante et au retour en salle d'attente.
-- Signal Bonuses.cardTaken(player, id, count) : une carte est prise (count : combien de fois pendant la Coupe) (choisie, ou tirée au hasard faute de choix).
-- Attribut Bonuses sur chaque Player : JSON { id = cumul }, pour l'affichage.
-- Attributs Joker et Joker2 : ids des épiques et légendaires tenues ("" = case vide). En remplacer une retire son
-- effet ; elle reste comptée et ne revient pas de la manche.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local AdminState = require(script.Parent.Parent.AdminState)
local BonusData = require(ReplicatedStorage.Shared.BonusData)
local Check = require(ReplicatedStorage.Shared.Util.Check)
local Config = require(ReplicatedStorage.Shared.Config)
local Level = require(ReplicatedStorage.Shared.Util.Level)
local Net = require(ReplicatedStorage.Shared.Net)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local Testers = require(script.Parent.Parent.Testers)
local Types = require(ReplicatedStorage.Shared.Types)
local BonusRules = require(script.BonusRules)
local Dash = require(script.Parent.Dash)
local Lives = require(script.Parent.Lives)
local LivesRules = require(script.Parent.Lives.LivesRules)
local Round = require(script.Parent.Round)
local RoundRules = require(script.Parent.Round.RoundRules)

local CARDS = 3

local Bonuses = {
	Place = "Match", -- partie seulement (Shared/Bootstrap)
	cardTaken = Signal.new() :: Signal.Signal<Player, string, number>,
}

local owned: { [Player]: BonusRules.Owned } = {}
local offers: { [Player]: { string } } = {}
local connections: { [Player]: { RBXScriptConnection } } = {}
local rng = Random.new()

-- Combien de fois le joueur a pris cette carte pendant la Coupe.
function Bonuses.count(player: Player, id: string): number
	local mine = owned[player]
	return mine and mine[id] or 0
end

-- Petite amélioration due au niveau (0 à 0,15) ; 0 tant que la sauvegarde n'est pas chargée, et pour l'équipe (Testers).
local function levelBoost(player: Player): number
	local level = player:GetAttribute("Level")
	return if typeof(level) == "number" and not Testers[player.UserId] then Level.boost(level) else 0
end

-- Vitesse, longueur et recharge du dash d'après les cartes, le niveau, les cœurs (Dos au mur) et l'Élan en cours.
-- À rappeler quand l'un d'eux change. Le saut est fait par le client : il lit LevelBoost (Controllers/Jump).
function Bonuses.refresh(player: Player)
	local mine: BonusRules.Owned = owned[player] or {}
	local lives, momentumUntil = player:GetAttribute("Lives"), player:GetAttribute("MomentumUntil")
	local hearts = if typeof(lives) == "number" then lives else 0
	local boost = levelBoost(player)
	player:SetAttribute("LevelBoost", boost)
	-- lu par Controllers/Dash (glissement) et Systems/Movement (anti-triche)
	player:SetAttribute("DashDistance", (Config.Dash.Distance + 3 * (mine.LongDash or 0)) * (1 + boost))
	local cooldown = math.max(
		Config.Dash.MinCooldown,
		BonusRules.dashCooldown(mine, hearts, player:GetAttribute("Pact") == true) * (1 - boost)
	)
	if player:GetAttribute("DashCooldown") ~= cooldown then
		Dash.freeze(player)
		player:SetAttribute("DashCooldown", cooldown)
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		local momentum = typeof(momentumUntil) == "number" and workspace:GetServerTimeNow() < momentumUntil
		humanoid.WalkSpeed = StarterPlayer.CharacterWalkSpeed
			* BonusRules.speed(mine, hearts, momentum)
			* (1 + boost)
			* (AdminState.speed[player] or 1)
			* (if player:GetAttribute("Slowed") == true then Config.Tribune.SlowFactor else 1)
	end
end

local function applyCoins(player: Player)
	local king = table.find(BonusData.heldJokers(player), "ArenaKing") ~= nil -- tant qu'il est le joker
	player:SetAttribute("CoinMultiplier", LivesRules.coinMultiplier(Bonuses.count(player, "PiggyBank"), king))
end

-- Retire l'effet d'une carte joker remplacée.
local function removeJoker(player: Player, id: string)
	player:SetAttribute(id, false)
	if id == "ArenaKing" then
		applyCoins(player)
	end
	Bonuses.refresh(player) -- Pacte du vampire : le dash reprend sa recharge normale
end

local function publish(player: Player)
	player:SetAttribute("Bonuses", HttpService:JSONEncode(owned[player] or {}))
end

-- La carte peut-elle être prise sans demander quoi remplacer ?
local function fits(player: Player, id: string): boolean
	local bonus = BonusData.byId[id]
	return not (bonus and BonusData.isJoker(bonus)) or BonusRules.jokerSlot(BonusData.heldJokers(player), 0) ~= nil
end

-- `chosen` : case joker à remplacer, lue seulement quand les deux sont pleines (vérifié par l'appelant).
local function apply(player: Player, id: string, chosen: number)
	local mine = owned[player] or {}
	owned[player] = mine
	mine[id] = (mine[id] or 0) + 1
	local bonus = BonusData.byId[id]
	if bonus and BonusData.isJoker(bonus) then
		local held = BonusData.heldJokers(player)
		local slot = BonusRules.jokerSlot(held, chosen) :: number
		player:SetAttribute(BonusData.jokerSlots[slot], id) -- avant de retirer l'ancienne : pas une renaissance
		if held[slot] ~= "" then
			removeJoker(player, held[slot])
		end
	end
	if id == "LightFeet" or id == "FastDash" or id == "Adrenaline" or id == "LongDash" then
		Bonuses.refresh(player)
	elseif id == "Spring" then
		-- lu par Controllers/Jump (saut et double saut) et Systems/Movement (anti-triche)
		player:SetAttribute("JumpBonus", 2 * mine[id])
	elseif id == "DoubleDash" then
		Dash.freeze(player)
		player:SetAttribute("DashCharges", 2) -- lu par Systems/Dash
	elseif id == "PiggyBank" or id == "ArenaKing" then
		if id == "ArenaKing" then
			player:SetAttribute("ArenaKing", true) -- aura dorée et annonce, côté client
		end
		applyCoins(player) -- après : la carte compte comme tenue
	elseif id == "Reflexes" then
		player:SetAttribute("InvincibleBonus", Config.Lives.ReflexesTime * mine[id])
	elseif id == "Ghost" then
		player:SetAttribute("Ghost", true)
	elseif id == "LongBreath" or id == "Grazer" or id == "StyleMagnet" then
		player:SetAttribute(id, mine[id]) -- lus par Systems/Combo
	elseif id == "SafetyNet" or id == "Artist" or id == "AuraBubble" or id == "AuraStorm" then
		player:SetAttribute(id, true) -- lus par Systems/Combo et Systems/CardReactions
	elseif id == "Pact" then
		player:SetAttribute("Pact", true)
		Lives.loseHeart(player)
		Bonuses.refresh(player)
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
	for _, attribute in BonusData.jokerSlots do
		player:SetAttribute(attribute, "")
	end
	Dash.freeze(player) -- avant DashCharges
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
	player:SetAttribute("StyleMagnet", 0)
	player:SetAttribute("MomentumUntil", 0)
	for _, id in { "SafetyNet", "Artist", "AuraBubble", "Pact", "AuraStorm" } do
		player:SetAttribute(id, false)
	end
	Bonuses.refresh(player)
	publish(player)
end

-- Propose ses cartes de fin de vague au joueur.
local function offerCards(player: Player, state: RoundRules.State)
	local lives = player:GetAttribute("Lives")
	local ids = BonusRules.draw(
		owned[player] or {},
		if typeof(lives) == "number" then lives else 0,
		CARDS,
		rng,
		state.wave,
		levelBoost(player),
		state.training
	)
	if #ids > 0 then
		offers[player] = ids
		local offer: Types.BonusOffer = { ids = ids, endsAt = state.endsAt }
		Net.fireClient("BonusOffer", player, offer)
	end
end

local function onPhaseChanged(previous: RoundRules.State, state: RoundRules.State)
	if state.phase == "Starting" then
		for _, player in Players:GetPlayers() do
			reset(player)
		end
	elseif state.phase == "Pause" then
		for _, player in Players:GetPlayers() do
			if Round.isPlaying(player) then
				offerCards(player, state)
			end
		end
	elseif previous.phase == "Pause" then
		-- Pas de choix à temps : une des cartes au hasard (même si le joueur a été éliminé entre-temps, rien à
		-- craindre : ses bonus seront effacés au départ suivant).
		for player, ids in offers do
			offers[player] = nil
			if player.Parent then -- parti pendant la pause : rien à donner (ni annonce de légendaire)
				local safe = {}
				for _, id in ids do
					if fits(player, id) then
						table.insert(safe, id)
					end
				end
				if #safe > 0 then
					apply(player, safe[rng:NextInteger(1, #safe)], 0)
				end
			end
		end
	end
end

local function onChoose(player: Player, id: string, chosen: number)
	if not Round.isPlaying(player) then
		offers[player] = nil
		return
	end
	if Round.getState().phase ~= "Pause" or not offers[player] then
		return
	end
	local discard = id == ""
	if not discard then
		local bonus = BonusData.byId[id]
		if not BonusRules.isValidChoice(offers[player], id) then
			return
		end
		if bonus and BonusData.isJoker(bonus) and not BonusRules.jokerSlot(BonusData.heldJokers(player), chosen) then
			return
		end
	end
	offers[player] = nil -- avant l'effet : un deuxième message ne peut plus rien choisir
	if not discard then
		apply(player, id, chosen)
	end
	if next(offers) == nil then
		Round.endPauseSoon()
	end
end

-- Menu admin : une carte au choix, tout de suite. Sans effet hors jeu ou au cumul maximum. Cases joker pleines : la 1re
-- est remplacée.
function Bonuses.give(player: Player, id: string)
	local bonus = BonusData.byId[id]
	if bonus and Round.isPlaying(player) and Bonuses.count(player, id) < (bonus.max or math.huge) then
		apply(player, id, 1)
	end
end

-- Menu admin : toutes ses cartes retirées.
function Bonuses.clear(player: Player)
	if Round.isPlaying(player) then
		reset(player)
		player:SetAttribute("Shield", false)
		player:SetAttribute("ShieldAt", 0)
		player:SetAttribute("CoinMultiplier", 1)
	end
end

function Bonuses.init()
	local function onPlayerAdded(player: Player)
		connections[player] = {
			player.CharacterAdded:Connect(function()
				Bonuses.refresh(player) -- la vitesse survit à la réapparition
			end),
			player:GetAttributeChangedSignal("Lives"):Connect(function()
				Bonuses.refresh(player) -- Dos au mur : actif à 1 cœur seulement
			end),
			player:GetAttributeChangedSignal("Level"):Connect(function()
				Bonuses.refresh(player) -- sauvegarde chargée, ou niveau gagné
			end),
		}
		reset(player) -- attributs des bonus présents dès l'arrivée
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		owned[player] = nil
		offers[player] = nil
		local list = connections[player]
		if list then
			for _, connection in list do
				connection:Disconnect()
			end
		end
		connections[player] = nil
	end)
	Round.onPhaseChanged(onPhaseChanged)
	-- Relevé pendant la pause (seconde chance, Systems/Revive) : il a ses cartes aussi.
	Lives.hitTaken.connect(function(player)
		local state = Round.getState()
		if state.phase == "Pause" and Round.isPlaying(player) then
			offerCards(player, state)
		end
	end)
	Net.on("ChooseBonus", function(id, slot)
		return Check.string(id, 32) and (slot == 0 or slot == 1 or slot == 2)
	end, onChoose)
end

return Bonuses
