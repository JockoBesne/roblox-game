--!strict
-- Canons et balles (GAME.md, section 3). Le serveur choisit les tirs, calcule les trajectoires et décide des
-- touches ; les clients ne font qu'afficher (Controllers/Balls.luau).
-- - Pendant une vague, un tir toutes les `interval` secondes (Shared.Util.Difficulty) ; tir double
--   possible (2 canons différents), et en Inferno salve de 3 balles en éventail d'un même canon.
-- - Types : normale, roulante, rapide, grosse (Config.Balls.Kinds), rebond (repart une fois du muret).
-- - Un tir : un canon au hasard s'allume 0,5 s (part `Light` de la couleur de la balle), puis tire tout droit vers
--   l'endroit où se trouve un joueur en jeu choisi au hasard.
-- - Touche : distance balle ↔ joueur à chaque Heartbeat (Shared.Util.Ballistics) ; Lives.hit retire la vie. La balle
--   éclate si la touche compte, sinon (invincible) elle continue.
-- - Nombre de canons : attribut CannonCount de Workspace.Arena (4 par défaut, +1 par arène) ; s'il y a plus de canons
--   sur la carte, on en garde ce nombre, répartis régulièrement, et on enlève les autres pendant la partie.
-- - On passe à travers les canons (CanCollide coupé) : impossible de monter dessus pour échapper aux balles.
-- - Hauteur : roulante au sol ; les autres partent de la bouche du canon et visent le joueur hauteur comprise (issue
--   #59), ou montent au-dessus de lui (Balls.HighChance) : elles touchent qui saute.
-- - Signal Cannons.rollingJumped(player) : une balle roulante esquivée en l'air (saut ou figure, pas en dash).
--   ponytail: « en l'air près de la balle », pas « juste au-dessus » ; vérifier le passage sous les pieds si un succès
--   doit être plus strict.
-- Sans Workspace.Arena.Cannons (issue #16), canons provisoires invisibles en cercle autour du centre.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AdminState = require(script.Parent.Parent.AdminState)
local BallAssets = require(ReplicatedStorage.Shared.Util.BallAssets)
local Ballistics = require(ReplicatedStorage.Shared.Util.Ballistics)
local Config = require(ReplicatedStorage.Shared.Config)
local Difficulty = require(ReplicatedStorage.Shared.Util.Difficulty)
local Net = require(ReplicatedStorage.Shared.Net)
local Types = require(ReplicatedStorage.Shared.Types)
local Combo = require(script.Parent.Combo)
local Figures = require(script.Parent.Figures)
local Lives = require(script.Parent.Lives)
local Round = require(script.Parent.Round)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)

type Cannon = { muzzle: Vector3, light: BasePart? }
-- graze : par joueur, "near" = la balle est tout près, "figure" = tout près pendant un saut ou un dash du joueur,
-- "trick" = tout près pendant une figure (clic gauche ou E, compte double),
-- "touched" = elle l'a touché sans que ça compte (invincible, Fantôme) : on reteste la touche, jamais un frôlement,
-- "done" = frôlement compté.
type Graze = "near" | "figure" | "trick" | "touched" | "done"
-- jumped : joueurs qui étaient en l'air (sans dasher) quand la balle est passée tout près.
type Ball = {
	data: Types.BallFired,
	last: Vector3,
	graze: { [Player]: Graze },
	jumped: { [Player]: true },
	bounce: boolean?, -- rebondira au bord de l'arène
	thrower: Player?, -- éclat d'une balle de tribune (Systems/Tribune)
}

local TICK = 0.05

local Cannons = {
	Place = "Match", -- partie seulement (Shared/Bootstrap)
	rollingJumped = Signal.new() :: Signal.Signal<Player>,
	-- Un éclat lancé depuis la tribune a touché : (lanceur).
	thrownHit = Signal.new() :: Signal.Signal<Player>,
}

local balls: { [number]: Ball } = {}
local ballCount = 0
local nextId = 0
local warning: { [BasePart]: Color3 } = {} -- Light de canon en cours d'avertissement → sa couleur au repos

-- Couleur du canon avant le tir : l'attribut WarningColor du modèle (balle trop sombre pour l'allumer), sinon sa couleur.
local function ballColor(kind: Types.BallKind): Color3
	local template = BallAssets.find("Ball" .. kind)
	if template and template:IsA("BasePart") then
		local color = template:GetAttribute("WarningColor")
		return if typeof(color) == "Color3" then color else template.Color
	end
	return Config.Balls.Colors[kind]
end

local function cannonCount(): number
	local arena = workspace:FindFirstChild("Arena")
	local value = arena and arena:GetAttribute("CannonCount")
	return if typeof(value) == "number" and value >= 1 then math.floor(value) else Config.Arena.CannonCount
end

-- Indices de `keep` éléments répartis régulièrement parmi `total` (tous si keep >= total).
function Cannons.spread(total: number, keep: number): { number }
	local picked = {}
	for i = 0, math.min(keep, total) - 1 do
		table.insert(picked, math.floor(i * total / math.min(keep, total)) + 1)
	end
	return picked
end

local function angleOf(position: Vector3, center: Vector3): number
	return math.atan2(position.Z - center.Z, position.X - center.X)
end

-- Au démarrage et à chaque changement d'arène : canons de la carte triés par angle, on garde CannonCount canons, on enlève le reste,
-- et on coupe la collision de ceux qui restent.
local function prepareMap()
	local arena = workspace:FindFirstChild("Arena")
	local folder = arena and arena:FindFirstChild("Cannons")
	if not folder then
		return
	end
	local center = Ballistics.arena()
	local models = {}
	for _, model in folder:GetChildren() do
		local muzzle = model:FindFirstChild("Muzzle")
		if muzzle and muzzle:IsA("BasePart") then
			table.insert(models, model)
		end
	end
	table.sort(models, function(a, b)
		return angleOf((a :: any).Muzzle.Position, center) < angleOf((b :: any).Muzzle.Position, center)
	end)
	local kept = {}
	for _, index in Cannons.spread(#models, cannonCount()) do
		kept[models[index]] = true
	end
	for _, model in models do
		if not kept[model] then
			model:Destroy()
		else
			for _, part in model:GetDescendants() do
				if part:IsA("BasePart") then
					part.CanCollide = false
				end
			end
		end
	end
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
	-- Triés par angle : pour le tir double, « en face » est bien le canon opposé.
	table.sort(list, function(a, b)
		return angleOf(a.muzzle, center) < angleOf(b.muzzle, center)
	end)
	if #list == 0 then
		local count = cannonCount()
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

local function launch(
	kind: Types.BallKind,
	origin: Vector3,
	direction: Vector3,
	speed: number,
	floorY: number?,
	bounce: boolean?
)
	local center, radius = Ballistics.arena()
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
		floorY = floorY,
	}
	balls[nextId] = { data = message, last = origin, graze = {}, jumped = {}, bounce = bounce }
	Net.fireAllClients("BallFired", message)
end

-- Un tir complet : cible choisie, avertissement, puis départ de la balle vers la position de la cible à ce moment-là.
-- Bonus Œil de lynx : la cible voit le canon s'allumer Balls.LynxTime plus tôt, pour elle seule (remote CannonWarning).
local function shoot(cannon: Cannon, kind: Types.BallKind, speed: number, salvo: boolean)
	local targets = playingPlayers()
	if #targets == 0 then
		return
	end
	local target = targets[math.random(#targets)]
	local light = cannon.light
	if light then
		warning[light] = light.Color -- réservé dès maintenant : pas de 2e tir de ce canon pendant l'avertissement
	end
	if target:GetAttribute("Lynx") == true and ballCount < Config.Balls.MaxInAir then
		Net.fireClient("CannonWarning", target, cannon.muzzle, ballColor(kind))
		task.wait(Config.Balls.LynxTime)
	end
	if light then
		light.Color = ballColor(kind)
	end
	task.wait(Config.Balls.WarningTime)
	if light then
		light.Color = warning[light]
		warning[light] = nil
	end

	if not inWave() or ballCount >= Config.Balls.MaxInAir then
		return
	end
	if not (target.Parent and Round.isPlaying(target)) then -- cible éliminée ou partie entre-temps : une autre
		targets = playingPlayers()
		if #targets == 0 then
			return
		end
		target = targets[math.random(#targets)]
	end
	local root = rootOf(target)
	if not root then
		return
	end
	local center = Ballistics.arena()
	-- Départ fixé par le code, quelle que soit la hauteur du Muzzle : toutes à la bouche du canon (hauteur de
	-- poitrine). Cible (issues #59 et #70) :
	-- - roulante : tombe au sol en RollingDrop studs, puis roule à plat ;
	-- - normale : là où est le joueur au moment du tir, hauteur comprise (sans anticiper) : sauter juste avant le tir
	--   puis retomber la fait passer au-dessus de la tête ;
	-- - grosse et rebond : toujours à plat, à hauteur de poitrine (elles se sautent) ;
	-- - en l'air (Balls.HighChance) : monte vers HighHeight au-dessus du joueur, pour toucher celui qui saute.
	local b = Config.Balls
	local aimAt = root.Position
	local origin
	local floorY: number? = nil
	if kind == "Rolling" then
		-- Part de la bouche, touche le sol RollingDrop studs plus loin vers le joueur, puis roule à plat.
		origin = Vector3.new(cannon.muzzle.X, center.Y + b.ChestHeight, cannon.muzzle.Z)
		floorY = center.Y + b.Radius
		local flat = Vector3.new(aimAt.X - origin.X, 0, aimAt.Z - origin.Z)
		if flat.Magnitude < 1e-3 then
			return
		end
		local landing = origin + flat.Unit * b.RollingDrop
		aimAt = Vector3.new(landing.X, floorY :: number, landing.Z)
	else
		origin = Vector3.new(cannon.muzzle.X, center.Y + b.ChestHeight, cannon.muzzle.Z)
		if kind == "Big" or kind == "Bounce" then
			aimAt = Vector3.new(aimAt.X, origin.Y, aimAt.Z)
		else
			local lowest = if math.random() < b.HighChance then b.HighHeight else b.ChestHeight
			aimAt = Vector3.new(aimAt.X, math.max(aimAt.Y, center.Y + lowest), aimAt.Z)
		end
	end
	local direction = Ballistics.aim(origin, aimAt)
	if not direction then
		return
	end

	local special = b.Kinds[kind]
	if special then
		speed *= special.Speed
	end
	local angles: { number } = if salvo then { 0, -b.SalvoAngle, b.SalvoAngle } else { 0 }
	for _, angle in angles do
		if ballCount < b.MaxInAir then
			local turned = CFrame.Angles(0, math.rad(angle), 0):VectorToWorldSpace(direction)
			launch(kind, origin, turned, speed, floorY, kind == "Bounce")
		end
	end
end

local function removeBall(id: number)
	if balls[id] then
		balls[id] = nil
		ballCount -= 1
	end
end

-- Balle lancée par un admin (Systems/Admin), dans la limite des balles en l'air.
function Cannons.spawn(kind: Types.BallKind, origin: Vector3, direction: Vector3, speed: number, floorY: number?)
	if ballCount < Config.Balls.MaxInAir then
		local special = Config.Balls.Kinds[kind]
		launch(kind, origin, direction, speed * (if special then special.Speed else 1), floorY, kind == "Bounce")
	end
end

-- Balle à fragmentation de la tribune : `count` balles partent de `at` dans toutes les directions.
function Cannons.scatter(at: Vector3, count: number, speed: number, thrower: Player)
	local center = Ballistics.arena()
	local origin = Vector3.new(at.X, center.Y + Config.Balls.ChestHeight, at.Z)
	for i = 1, count do
		if ballCount >= Config.Balls.MaxInAir then
			return
		end
		local angle = i / count * math.pi * 2
		launch("Normal", origin, Vector3.new(math.cos(angle), 0, math.sin(angle)), speed)
		balls[nextId].thrower = thrower
	end
end

-- Fait éclater les balles à moins de `radius` studs de `center` (toutes sans ces arguments) : cartes Onde de choc et
-- Tempête d'aura. À appeler hors de step (task.defer) : elle parcourt les mêmes balles.
function Cannons.burst(center: Vector3?, radius: number?)
	for id, ball in balls do
		if not (center and radius) or (ball.last - center).Magnitude <= radius then
			removeBall(id)
			Net.fireAllClients("BallPopped", id, ball.last)
		end
	end
end

-- Avance les balles et vérifie les touches.
local function step()
	if ballCount == 0 then
		return
	end
	local now = workspace:GetServerTimeNow()
	local players, roots, frames = {}, {}, {}
	-- Hors vague (balles du menu admin) : ni touche, ni esquive comptée.
	local playing: { Player } = if inWave() then playingPlayers() else {}
	for _, player in playing do
		local root = rootOf(player)
		if root then
			table.insert(players, player)
			-- Géant ou minuscule (menu admin) : le corps compté garde sa taille, posé au sol.
			local scale = (player.Character :: Model):GetScale()
			local frame = root.CFrame - Vector3.new(0, 3 * (scale - 1), 0)
			table.insert(roots, frame.Position)
			table.insert(frames, frame)
		end
	end
	local center = Ballistics.arena()
	local floorY = center.Y
	local bounces: { { ball: Ball, at: Vector3 } } = {}
	for id, ball in balls do
		local d = ball.data
		local extra = Ballistics.radius(d.kind) - Config.Balls.Radius
		local position =
			Ballistics.position(d.origin, d.direction, d.speed, d.firedAt, math.min(now, d.expiresAt), d.floorY)
		for i, player in players do
			-- Frôlement (Systems/Combo) : la balle passe tout près, puis s'éloigne sans avoir touché.
			local graze = ball.graze[player]
			-- Figure en l'air : les balles touchent le corps de l'animation, membre par membre (Systems/Figures).
			local trick = Combo.trick(player, roots[i].Y, floorY)
			local magnet = Combo.margin(player)
			local pose = if trick then Figures.pose(player) else nil
			if
				if pose
					then Ballistics.hitsPose(ball.last, position, frames[i], pose, extra)
					else Ballistics.hits(ball.last, position, roots[i], extra)
			then
				ball.graze[player] = "touched"
				if Lives.hit(player) then
					Combo.hit(player)
					if ball.thrower then
						Cannons.thrownHit.fire(ball.thrower)
					end
					removeBall(id)
					Net.fireAllClients("BallPopped", id, position)
					break
				end
			elseif graze == "touched" or graze == "done" then
				continue -- frôlement déjà compté (ou perdu) : la balle peut encore toucher, plus rien d'autre
			elseif
				Ballistics.hits(
					ball.last,
					position,
					roots[i],
					extra
						+ magnet
						+ (if trick or Combo.dashing(player) then Config.Combo.FarMargin else Config.Combo.FigureMargin)
				)
			then
				-- Esquive : au sol il faut passer à NearMargin ; en sautant, FigureMargin suffit ; en dash ou pendant
				-- une figure (clic gauche ou E), FarMargin, et la figure compte double.
				if trick or (not Combo.dashing(player) and Combo.performing(player, roots[i].Y, floorY)) then
					ball.jumped[player] = true
				end
				if graze == "trick" or trick then
					ball.graze[player] = "trick"
				elseif graze == "figure" or Combo.performing(player, roots[i].Y, floorY) then
					ball.graze[player] = "figure"
				elseif
					graze == nil
					and Ballistics.hits(ball.last, position, roots[i], extra + Config.Combo.NearMargin + magnet)
				then
					ball.graze[player] = "near"
				end
			elseif graze ~= nil then
				ball.graze[player] = "done"
				Combo.graze(player, graze == "trick")
				if d.kind == "Rolling" and ball.jumped[player] then
					Cannons.rollingJumped.fire(player)
				end
			end
		end
		ball.last = position
		if now >= d.expiresAt then
			if ball.bounce and balls[id] then -- balles[id] : elle n'a pas déjà éclaté sur un joueur
				table.insert(bounces, { ball = ball, at = position })
			end
			removeBall(id)
		end
	end
	-- Après la boucle : on n'ajoute pas de balle dans la table qu'on parcourt. La balle repartie est une nouvelle
	-- balle, qui ne rebondit plus : les clients n'ont rien à calculer.
	for _, b in bounces do
		local d = b.ball.data
		launch(d.kind, b.at, Ballistics.reflect(d.direction, b.at, center), d.speed, nil, false)
		balls[nextId].graze, balls[nextId].jumped = b.ball.graze, b.ball.jumped
	end
end

local function fireOnce(state: { wave: number, arena: number })
	local center, radius = Ballistics.arena()
	local list = cannons(center, radius)
	local alive = #playingPlayers()
	local d = if Round.isTraining()
		then Difficulty.forTraining(state.wave, state.arena)
		else Difficulty.forWave(state.wave, alive)
	if alive == 0 or ballCount >= Config.Balls.MaxInAir then
		return d.interval -- pas d'avertissement pour un tir qui ne partirait pas
	end
	local shots = if math.random() < d.doubleShotChance and #list >= 2 then 2 else 1
	local first = math.random(#list)
	for i = 1, shots do
		local cannon = list[(first + (i - 1) * (#list // 2) - 1) % #list + 1] -- 2e canon : en face du 1er
		if not (cannon.light and warning[cannon.light]) then -- un canon déjà allumé ne se superpose pas
			-- Salve : tirée avant le type, pour sortir à la fréquence réglée. Toujours en balles normales, et jamais avec
			-- un tir double (6 balles d'un coup).
			local salvo = shots == 1 and math.random() < d.salvoChance
			local kind: Types.BallKind = if salvo then "Normal" else Difficulty.kind(d, math.random())
			task.spawn(shoot, cannon, kind, d.speed, salvo)
		end
	end
	return d.interval
end

function Cannons.init()
	prepareMap()
	Round.onPhaseChanged(function(previous, current)
		if current.phase == "Starting" or current.phase == "Reveal" then
			prepareMap() -- Round a peut-être changé d'arène (sans effet sinon)
		end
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
		if state.phase ~= "Wave" or AdminState.cannonsStopped or now >= state.endsAt then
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
