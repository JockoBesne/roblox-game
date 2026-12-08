--!strict
-- Vies, invincibilité et pièces de la manche (GAME.md, sections 5 et 7).
-- Attributs écrits sur chaque Player (voir Types.luau) : Lives, MaxLives, Coins, InvincibleUntil (temps serveur).
-- - Départ de manche : 3 vies et 0 pièce pour chaque joueur de la manche.
-- - Lives.hit(player) (appelé par les canons) retire une vie, sauf pendant 1,5 s d'invincibilité ; à 0 vie,
--   Round.eliminate(player).
-- - Fin de vague survécue : pièces versées aux joueurs encore en jeu (rien n'est sauvegardé au prototype).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Round = require(script.Parent.Round)
local LivesRules = require(script.LivesRules)
local RoundRules = require(script.Parent.Round.RoundRules)

local Lives = {}

local function number(player: Player, name: string): number
	local value = player:GetAttribute(name)
	return if typeof(value) == "number" then value else 0
end

local function resetForRound(player: Player)
	player:SetAttribute("Lives", Config.Lives.Start)
	player:SetAttribute("MaxLives", Config.Lives.Start)
	player:SetAttribute("Coins", 0)
	player:SetAttribute("InvincibleUntil", 0)
end

local function onPhaseChanged(previous: RoundRules.State, state: RoundRules.State)
	if state.phase == "Starting" then
		for _, player in Players:GetPlayers() do
			if Round.isPlaying(player) then
				resetForRound(player)
			end
		end
	elseif state.phase == "Lobby" then
		for _, player in Players:GetPlayers() do
			player:SetAttribute("Lives", 0) -- plus dans une manche
		end
	elseif previous.phase == "Wave" and (state.phase == "Pause" or (state.phase == "End" and state.won)) then
		-- Vague survécue : seuls les joueurs encore en jeu sont payés.
		local coins = LivesRules.coinsForWave(state.wave)
		for _, player in Players:GetPlayers() do
			if Round.isPlaying(player) then
				player:SetAttribute("Coins", number(player, "Coins") + coins)
			end
		end
	end
end

-- Une balle touche le joueur. Renvoie vrai si la touche a compté (pour l'éclatement, les effets…).
function Lives.hit(player: Player): boolean
	if Round.getState().phase ~= "Wave" or not Round.isPlaying(player) then
		return false -- on ne perd de vie que pendant une vague
	end
	local counted, lives, invincibleUntil =
		LivesRules.hit(number(player, "Lives"), number(player, "InvincibleUntil"), workspace:GetServerTimeNow())
	if not counted then
		return false
	end
	player:SetAttribute("Lives", lives)
	if lives <= 0 then
		Round.eliminate(player)
	else
		player:SetAttribute("InvincibleUntil", invincibleUntil)
	end
	return true
end

function Lives.init()
	local function onPlayerAdded(player: Player)
		resetForRound(player)
		player:SetAttribute("Lives", 0) -- pas encore dans une manche
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
	Round.onPhaseChanged(onPhaseChanged)

	-- Studio seulement : permet de simuler une touche pendant les tests (MCP execute_luau côté serveur :
	-- game.ServerStorage.DebugHit:Invoke(joueur)). Invisible des clients et absent du jeu publié.
	if RunService:IsStudio() then
		local debugHit = Instance.new("BindableFunction")
		debugHit.Name = "DebugHit"
		debugHit.OnInvoke = Lives.hit
		debugHit.Parent = ServerStorage
	end
end

return Lives
