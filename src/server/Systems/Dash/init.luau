--!strict
-- Dash côté serveur (GAME.md, section 2). Le client glisse tout de suite (Controllers/Dash.luau) puis envoie
-- Dash(direction) ; le serveur vérifie la recharge et publie l'état.
-- Attributs écrits sur chaque Player (temps serveur) :
--   DashCooldown (recharge en s, le bonus Dash rapide la baisse), DashReadyAt, DashingUntil (« en dash » : Fantôme,
--   figures).
-- ponytail: pas de contrôle de distance par dash. Le client simule son personnage : un tricheur peut se déplacer
-- sans passer par le dash. La vraie parade sera une vérification générale de vitesse et de sortie d'arène.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Check = require(ReplicatedStorage.Shared.Util.Check)
local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local DashRules = require(script.DashRules)

local Dash = {}

local lastDashAt: { [Player]: number } = {}

local function cooldownOf(player: Player): number
	local value = player:GetAttribute("DashCooldown")
	return if typeof(value) == "number" then value else Config.Dash.Cooldown
end

-- Vrai si le joueur est en train de dasher (pour les bonus et les figures).
function Dash.isDashing(player: Player): boolean
	local until_ = player:GetAttribute("DashingUntil")
	return typeof(until_) == "number" and workspace:GetServerTimeNow() < until_
end

local function onDash(player: Player, _direction: Vector3)
	-- la direction est validée (Check.direction) ; elle servira aux figures, le glissement est fait par le client
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 or humanoid.Sit then
		return -- mort, en réapparition ou assis : pas de dash
	end
	local now = workspace:GetServerTimeNow()
	local cooldown = cooldownOf(player)
	if not DashRules.allowed(lastDashAt[player] or -math.huge, now, cooldown) then
		return
	end
	lastDashAt[player] = now
	player:SetAttribute("DashingUntil", now + Config.Dash.Duration)
	player:SetAttribute("DashReadyAt", now + cooldown)
end

function Dash.init()
	local function onPlayerAdded(player: Player)
		player:SetAttribute("DashCooldown", Config.Dash.Cooldown)
		player:SetAttribute("DashReadyAt", 0)
		player:SetAttribute("DashingUntil", 0)
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		lastDashAt[player] = nil
	end)
	-- Le bonus Dash rapide ne doit pas descendre la recharge sous 1 / rate (0,5 s), sinon la limite coupe des dashs.
	Net.on("Dash", Check.direction, onDash, { rate = 2, burst = 3 })
end

return Dash
