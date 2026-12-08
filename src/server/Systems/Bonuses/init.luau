--!strict
-- Bonus entre les vagues (GAME.md, section 5).
-- - Début de pause : 3 cartes tirées pour chaque joueur en jeu (BonusRules.draw), envoyées par BonusOffer.
-- - ChooseBonus(id) : accepté pendant la pause, une seule fois, si l'id fait partie de l'offre du joueur.
-- - Fin de pause sans choix : une des cartes au hasard.
-- - Effets : Pieds légers (vitesse), Dash rapide (recharge), Tirelire (pièces), Vie en plus, Bouclier bulle.
--   Tout est remis à zéro au départ de la manche suivante et au retour en salle d'attente.
-- Attribut Bonuses sur chaque Player : JSON { id = cumul }, pour l'affichage.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local Check = require(ReplicatedStorage.Shared.Util.Check)
local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Types = require(ReplicatedStorage.Shared.Types)
local BonusRules = require(script.BonusRules)
local Lives = require(script.Parent.Lives)
local Round = require(script.Parent.Round)
local RoundRules = require(script.Parent.Round.RoundRules)

local CARDS = 3

local Bonuses = {}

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

local function publish(player: Player)
	player:SetAttribute("Bonuses", HttpService:JSONEncode(owned[player] or {}))
end

local function apply(player: Player, id: string)
	local mine = owned[player] or {}
	owned[player] = mine
	mine[id] = (mine[id] or 0) + 1
	if id == "LightFeet" then
		applySpeed(player)
	elseif id == "FastDash" then
		-- jamais sous 0,5 s : la limite du remote Dash (2/s) couperait des dashs
		player:SetAttribute("DashCooldown", math.max(0.5, Config.Dash.Cooldown - 0.5 * mine[id]))
	elseif id == "PiggyBank" then
		player:SetAttribute("CoinMultiplier", 1 + 0.2 * mine[id])
	elseif id == "ExtraLife" then
		Lives.addLife(player)
	elseif id == "BubbleShield" then
		Lives.giveShield(player)
	end
	publish(player)
end

-- Bonus de la manche effacés (Lives remet lui-même ses attributs Shield et CoinMultiplier à zéro).
local function reset(player: Player)
	owned[player] = nil
	offers[player] = nil
	player:SetAttribute("DashCooldown", Config.Dash.Cooldown)
	applySpeed(player)
	publish(player)
end

local function onPhaseChanged(previous: RoundRules.State, state: RoundRules.State)
	if state.phase == "Starting" or state.phase == "Lobby" then
		for _, player in Players:GetPlayers() do
			reset(player)
		end
	elseif state.phase == "Pause" then
		for _, player in Players:GetPlayers() do
			if Round.isPlaying(player) then
				local lives = player:GetAttribute("Lives")
				local ids =
					BonusRules.draw(owned[player] or {}, if typeof(lives) == "number" then lives else 0, CARDS, rng)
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
			apply(player, ids[rng:NextInteger(1, #ids)])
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
end

function Bonuses.init()
	local function onPlayerAdded(player: Player)
		connections[player] = player.CharacterAdded:Connect(function()
			applySpeed(player) -- Pieds légers survit à la réapparition
		end)
		publish(player)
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
