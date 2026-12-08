--!strict
-- Canons et balles (GAME.md, section 3). Le serveur choisit les tirs, calcule les trajectoires et décide des
-- touches ; les clients ne font qu'afficher (Controllers/Balls.luau).
-- - Pendant une vague, un tir toutes les `interval` secondes (Shared.Util.Difficulty, issue #12) ; tir double
--   possible (2 canons différents).
-- - Un tir : un canon au hasard s'allume 0,5 s (part `Light` de la couleur de la balle), puis tire tout droit vers
--   l'endroit où se trouve un joueur en jeu choisi au hasard.
-- - Touche : distance balle ↔ joueur à chaque Heartbeat (Shared.Util.Ballistics) ; Lives.hit retire la vie. La balle
--   éclate si la touche compte, sinon (invincible) elle continue.
-- Sans Workspace.Arena.Cannons (issue #16), 8 canons provisoires invisibles en cercle autour du centre.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Ballistics = require(ReplicatedStorage.Shared.Util.Ballistics)
local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Types = require(ReplicatedStorage.Shared.Types)
local Lives = require(script.Parent.Lives)
local Round = require(script.Parent.Round)

type Difficulty = { interval: number, speed: number, rollingChance: number, doubleShotChance: number }
type Cannon = { muzzle: Vector3, light: BasePart? }
type Ball = {
	origin: Vector3,
	direction: Vector3,
	speed: number,
	firedAt: number,
	center: Vector3,
	radius: number,
}

local TICK = 0.05

local Cannons = {}

local balls: { [number]: Ball } = {}
local ballCount = 0
local nextId = 0
local restColors: { [BasePart]: Color3 } = {} -- couleur des Light de canon hors avertissement

-- Difficulté de l'issue #12 si elle est là ; sinon les valeurs de la vague 1.
-- ponytail: repli provisoire, à supprimer quand Shared.Util.Difficulty est fusionné.
local function difficulty(wave: number, alive: number): Difficulty
	local module = ReplicatedStorage.Shared.Util:FindFirstChild("Difficulty")
	if module and module:IsA("ModuleScript") then
		return (require :: any)(module).forWave(wave, alive)
	end
	return { interval = 1.5, speed = 40, rollingChance = 0, doubleShotChance = 0 }
end

local function ballColor(kind: Types.BallKind): Color3
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local template = assets and assets:FindFirstChild("Ball" .. kind)
	if template and template:IsA("BasePart") then
		return template.Color
	end
	return Config.Balls.Colors[kind]
end

-- Canons de la carte, ou canons provisoires en cercle.
local function cannons(center: Vector3, radius: number): { Cannon }
	local list: { Cannon } = {}
	local arena = workspace:FindFirstChild("Arena")
	local folder = arena and arena:FindFirstChild("Cannons")
	if folder then
		for _, model in folder:GetChildren() do
			local muzzle = model:FindFirstChild("Muzzle")
			local light = model:FindFirstChild("Light")
			if muzzle and muzzle:IsA("BasePart") then
				table.insert(
					list,
					{ muzzle = muzzle.Position, light = if light and light:IsA("BasePart") then light else nil }
				)
			end
		end
	end
	if #list == 0 then
		local count = Config.Arena.CannonCount
		for i = 1, count do
			local angle = (i - 1) * 2 * math.pi / count
			local offset = Vector3.new(math.cos(angle) * radius, Config.Balls.ChestHeight, math.sin(angle) * radius)
			table.insert(list, { muzzle = center + offset })
		end
	end
	return list
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function playingPlayers(): { Player }
	local list = {}
	for _, player in Players:GetPlayers() do
		if Round.isPlaying(player) and rootOf(player) then
			table.insert(list, player)
		end
	end
	return list
end

local function inWave(): boolean
	return Round.getState().phase == "Wave"
end

-- Un tir complet : avertissement, puis départ de la balle vers la position du joueur à ce moment-là.
local function shoot(cannon: Cannon, kind: Types.BallKind, speed: number)
	local light = cannon.light
	if light then
		restColors[light] = restColors[light] or light.Color -- couleur au repos, mémorisée une seule fois
		light.Color = ballColor(kind)
	end
	task.wait(Config.Balls.WarningTime)
	if light then
		light.Color = restColors[light]
	end

	local targets = playingPlayers()
	if not inWave() or #targets == 0 or ballCount >= Config.Balls.MaxInAir then
		return
	end
	local root = rootOf(targets[math.random(#targets)])
	if not root then
		return
	end
	local center, radius = Ballistics.arena()
	local origin = cannon.muzzle
	if kind == "Rolling" then
		origin = Vector3.new(origin.X, center.Y + Config.Balls.Radius, origin.Z)
	end
	local direction = Ballistics.aim(origin, root.Position)
	if not direction then
		return
	end

	nextId += 1
	ballCount += 1
	local firedAt = workspace:GetServerTimeNow()
	balls[nextId] = {
		origin = origin,
		direction = direction,
		speed = speed,
		firedAt = firedAt,
		center = center,
		radius = radius,
	}
	local message: Types.BallFired =
		{ id = nextId, kind = kind, origin = origin, direction = direction, speed = speed, firedAt = firedAt }
	Net.fireAllClients("BallFired", message)
end

local function removeBall(id: number)
	if balls[id] then
		balls[id] = nil
		ballCount -= 1
	end
end

-- Avance les balles et vérifie les touches.
local function step()
	local now = workspace:GetServerTimeNow()
	for id, ball in balls do
		local position = Ballistics.position(ball.origin, ball.direction, ball.speed, ball.firedAt, now)
		if Ballistics.isOut(position, ball.direction, ball.center, ball.radius) then
			removeBall(id)
			continue
		end
		for _, player in Players:GetPlayers() do
			local root = rootOf(player)
			if root and Round.isPlaying(player) and Ballistics.hits(position, root.Position) and Lives.hit(player) then
				removeBall(id)
				Net.fireAllClients("BallPopped", id, position)
				break
			end
		end
	end
end

local function fireOnce(state: { wave: number })
	local center, radius = Ballistics.arena()
	local list = cannons(center, radius)
	local d = difficulty(state.wave, #playingPlayers())
	local shots = if math.random() < d.doubleShotChance and #list >= 2 then 2 else 1
	local first = math.random(#list)
	for i = 1, shots do
		local cannon = list[(first + (i - 1) * (#list // 2) - 1) % #list + 1] -- 2e canon : en face du 1er
		local kind: Types.BallKind = if math.random() < d.rollingChance then "Rolling" else "Normal"
		task.spawn(shoot, cannon, kind, d.speed)
	end
	return d.interval
end

function Cannons.init()
	Round.onPhaseChanged(function(previous)
		if previous.phase == "Wave" then
			table.clear(balls) -- fin de vague : les balles éclatent (les clients les retirent aussi)
			ballCount = 0
		end
	end)
end

function Cannons.start()
	RunService.Heartbeat:Connect(step)
	local nextShot = 0
	while true do
		local state = Round.getState()
		local now = workspace:GetServerTimeNow()
		if state.phase ~= "Wave" then
			nextShot = 0
		elseif now >= nextShot then
			local ok, result = pcall(fireOnce, state)
			if ok then
				nextShot = now + result
			else
				warn(`[Cannons] {result}`)
				nextShot = now + 1
			end
		end
		task.wait(TICK)
	end
end

return Cannons
