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
type Ball = { data: Types.BallFired, last: Vector3 }

local TICK = 0.05

local Cannons = {}

local balls: { [number]: Ball } = {}
local ballCount = 0
local nextId = 0
local warning: { [BasePart]: Color3 } = {} -- Light de canon en cours d'avertissement → sa couleur au repos

-- Difficulté de l'issue #12 si elle est là ; sinon les valeurs de la vague 1.
-- ponytail: repli provisoire, à supprimer quand Shared.Util.Difficulty est fusionné.
local function difficulty(wave: number, alive: number): Difficulty
	local module = ReplicatedStorage.Shared.Util:FindFirstChild("Difficulty")
	local d: { [string]: unknown } = {}
	if module and module:IsA("ModuleScript") then
		d = (require :: any)(module).forWave(wave, alive)
	end
	-- Valeurs bornées : une erreur de réglage ne doit pas bloquer les canons ni en faire une mitrailleuse.
	local function pick(name: string, default: number, low: number, high: number): number
		local value = d[name]
		return if typeof(value) == "number" and value == value then math.clamp(value, low, high) else default
	end
	return {
		interval = pick("interval", 1.5, 0.2, 10),
		speed = pick("speed", 40, 5, 200),
		rollingChance = pick("rollingChance", 0, 0, 1),
		doubleShotChance = pick("doubleShotChance", 0, 0, 1),
	}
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
			table.insert(list, { muzzle = center + Vector3.new(math.cos(angle), 0, math.sin(angle)) * radius })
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
		warning[light] = light.Color
		light.Color = ballColor(kind)
	end
	task.wait(Config.Balls.WarningTime)
	if light then
		light.Color = warning[light]
		warning[light] = nil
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
	-- Hauteur fixée par le code, quelle que soit celle du Muzzle : poitrine, ou au sol pour une balle roulante.
	local height = if kind == "Rolling" then Config.Balls.Radius else Config.Balls.ChestHeight
	local origin = Vector3.new(cannon.muzzle.X, center.Y + height, cannon.muzzle.Z)
	local direction = Ballistics.aim(origin, root.Position)
	if not direction then
		return
	end

	nextId += 1
	ballCount += 1
	local firedAt = workspace:GetServerTimeNow()
	local message: Types.BallFired = {
		id = nextId,
		kind = kind,
		origin = origin,
		direction = direction,
		speed = speed,
		firedAt = firedAt,
		expiresAt = firedAt + Ballistics.exitDistance(origin, direction, center, radius) / speed,
	}
	balls[nextId] = { data = message, last = origin }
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
	if ballCount == 0 then
		return
	end
	local now = workspace:GetServerTimeNow()
	local players = playingPlayers()
	local roots = table.create(#players)
	for i, player in players do
		roots[i] = (rootOf(player) :: BasePart).Position
	end
	for id, ball in balls do
		local d = ball.data
		local position = Ballistics.position(d.origin, d.direction, d.speed, d.firedAt, math.min(now, d.expiresAt))
		for i, player in players do
			if Ballistics.hits(ball.last, position, roots[i]) and Lives.hit(player) then
				removeBall(id)
				Net.fireAllClients("BallPopped", id, position)
				break
			end
		end
		ball.last = position
		if now >= d.expiresAt then
			removeBall(id)
		end
	end
end

local function fireOnce(state: { wave: number })
	local center, radius = Ballistics.arena()
	local list = cannons(center, radius)
	local alive = #playingPlayers()
	local d = difficulty(state.wave, alive)
	if alive == 0 or ballCount >= Config.Balls.MaxInAir then
		return d.interval -- pas d'avertissement pour un tir qui ne partirait pas
	end
	local shots = if math.random() < d.doubleShotChance and #list >= 2 then 2 else 1
	local first = math.random(#list)
	for i = 1, shots do
		local cannon = list[(first + (i - 1) * (#list // 2) - 1) % #list + 1] -- 2e canon : en face du 1er
		if not (cannon.light and warning[cannon.light]) then -- un canon déjà allumé ne se superpose pas
			local kind: Types.BallKind = if math.random() < d.rollingChance then "Rolling" else "Normal"
			task.spawn(shoot, cannon, kind, d.speed)
		end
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
