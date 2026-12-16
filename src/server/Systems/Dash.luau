--!strict
-- Dash côté serveur (GAME.md, section 2). Le client glisse tout de suite (Controllers/Dash.luau) puis envoie
-- Dash(direction) ; le serveur vérifie qu'il reste une charge (Shared/Util/DashCharge) et publie l'état.
-- Attributs écrits sur chaque Player (temps serveur) :
--   DashCooldown (recharge d'une charge en s, le bonus Dash rapide la baisse), DashCharges (1, ou 2 avec Double dash,
--   écrit par Systems/Bonuses), DashStored et DashSince (état des charges, voir DashCharge), DashingUntil (« en
--   dash » : Fantôme, figures).
-- Signal Dash.dashed(player) : dash accepté (Systems/RunStats).
-- ponytail: pas de contrôle de distance par dash. Le client simule son personnage : un tricheur peut se déplacer
-- sans passer par le dash. La parade est la vérification générale de vitesse et de sortie d'arène (Systems/Movement).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Check = require(ReplicatedStorage.Shared.Util.Check)
local Config = require(ReplicatedStorage.Shared.Config)
local DashCharge = require(ReplicatedStorage.Shared.Util.DashCharge)
local Net = require(ReplicatedStorage.Shared.Net)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)

local Dash = { dashed = Signal.new() :: Signal.Signal<Player> }

local function number(player: Player, name: string, default: number): number
	local value = player:GetAttribute(name)
	return if typeof(value) == "number" and value == value then value else default
end

local function cooldownOf(player: Player): number
	return math.max(Config.Dash.MinCooldown, number(player, "DashCooldown", Config.Dash.Cooldown))
end

local function stateOf(player: Player): DashCharge.State
	return { stored = number(player, "DashStored", 1), since = number(player, "DashSince", 0) }
end

local function publish(player: Player, state: DashCharge.State)
	player:SetAttribute("DashStored", state.stored)
	player:SetAttribute("DashSince", state.since)
end

-- À appeler AVANT de changer DashCooldown ou DashCharges (Systems/Bonuses) : la recharge déjà faite est comptée avec
-- les anciennes règles, sinon la nouvelle recharge ou la 2e charge s'appliqueraient au temps déjà passé.
function Dash.freeze(player: Player)
	local now = workspace:GetServerTimeNow()
	publish(player, DashCharge.settle(stateOf(player), now, cooldownOf(player), number(player, "DashCharges", 1)))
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
	local charges = number(player, "DashCharges", 1)
	local state = stateOf(player)
	if not DashCharge.canDash(state, now, cooldown, charges) then
		return
	end
	publish(player, DashCharge.use(state, now, cooldown, charges))
	player:SetAttribute("DashingUntil", now + Config.Dash.Duration)
	Dash.dashed.fire(player)
end

function Dash.init()
	local function onPlayerAdded(player: Player)
		player:SetAttribute("DashCooldown", Config.Dash.Cooldown)
		player:SetAttribute("DashStored", 1)
		player:SetAttribute("DashSince", 0)
		player:SetAttribute("DashingUntil", 0)
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
	-- 2/s : assez pour Double dash + Dash rapide (Config.Dash.MinCooldown).
	Net.on("Dash", Check.direction, onDash, { rate = 2, burst = 3 })
end

return Dash
