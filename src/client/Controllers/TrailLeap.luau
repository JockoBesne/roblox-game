--!strict
-- Dash en l'air avec une traînée qui a un Model Leap (Boneyard, le Léviathan) : le monstre sort du sol derrière le
-- joueur, bondit sous ses pieds et replonge, comme une baleine. Affichage seulement, lancé par Controllers/Cosmetics.
-- Contrat du modèle : chaque Part porte Back (distance derrière le museau, en studs), et au choix Offset (décalage dans
-- son repère) et Jaw (s'ouvre puis claque) ; l'avant regarde -Z. Folder Splash : effets au sol, à la sortie et au plongeon.
-- Attribut Length du Model : longueur du museau à la queue.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local Quality = require(script.Parent.Quality)

-- Comme Controllers/Ghosts : toujours pour soi, sinon pour quelques joueurs proches à la fois.
local RANGE = 60 -- studs
local MAX_OTHERS = 2

local TIME = 2.1 -- durée du bond de la tête, en durées de dash
local BEHIND = 5 -- studs derrière le départ où il sort
local SHORT = 1 -- studs avant l'arrivée où il replonge
local DEPTH = 2.8 -- studs sous le sol au début et à la fin
local CLEARANCE = 1.9 -- studs entre son axe et les pieds
local MIN_RISE, MAX_RISE = 1.4, 8
local FLOOR_REACH = 40 -- au-delà, il sort du vide sous les pieds
local VOID = 9
local JAW, SNAP = math.rad(34), 0.62 -- ouverture de la mâchoire ; part du bond où elle claque
local STEPS = 40
local SPLASH_TIME = 1.5 -- secondes, plus long que la plus longue particule de Splash

local TrailLeap = {}

local others = 0

local function floorBelow(character: Model, from: Vector3): number?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.CollisionGroup = Config.PlayersGroup
	params.FilterDescendantsInstances = { character }
	params.RespectCanCollide = true
	local hit = workspace:Raycast(from, Vector3.new(0, -FLOOR_REACH, 0), params)
	return hit and hit.Position.Y
end

local function splash(source: Instance?, position: Vector3)
	if not source then
		return
	end
	local point = Instance.new("Part")
	point.Anchored, point.CanCollide, point.CanTouch, point.CanQuery = true, false, false, false
	point.Transparency, point.Size, point.Position = 1, Vector3.one * 0.1, position
	point.Parent = workspace.Terrain -- pas dans le modèle du bond : l'éclat du plongeon lui survit
	task.delay(SPLASH_TIME, point.Destroy, point)
	for _, child in source:GetChildren() do
		if child:IsA("ParticleEmitter") then
			local emitter = child:Clone()
			emitter.Parent = point
			local count = child:GetAttribute("EmitCount")
			emitter:Emit(if typeof(count) == "number" then math.clamp(count, 0, 30) else 8)
		end
	end
end

function TrailLeap.play(source: Model, character: Model, root: BasePart, duration: number)
	local own = character == Players.LocalPlayer.Character
	local camera = workspace.CurrentCamera
	if not own then
		if
			others >= MAX_OTHERS
			or Quality.spares(character)
			or not camera
			or (camera.CFrame.Position - root.Position).Magnitude > RANGE
		then
			return
		end
		others += 1
	end

	-- Direction du dash : la course pour soi, la vitesse réelle pour les autres ; à l'arrêt, devant lui.
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local move = if own and humanoid then humanoid.MoveDirection else root.AssemblyLinearVelocity
	local flat = Vector3.new(move.X, 0, move.Z)
	if flat.Magnitude < 0.1 then
		flat = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	end
	local way = if flat.Magnitude > 0.01 then flat.Unit else -Vector3.zAxis
	local owner = Players:GetPlayerFromCharacter(character)
	local distance = owner and owner:GetAttribute("DashDistance")
	local reach = if typeof(distance) == "number" then distance else Config.Dash.Distance

	local feet = root.Position.Y - root.Size.Y / 2 - (if humanoid then humanoid.HipHeight else 2)
	local floor = floorBelow(character, root.Position)
	local level = floor or feet - VOID
	local rise = math.clamp(feet - level - CLEARANCE, MIN_RISE, MAX_RISE) + DEPTH
	local first = Vector3.new(root.Position.X, level - DEPTH, root.Position.Z) - way * BEHIND
	local span = BEHIND + reach - SHORT

	-- Parabole découpée en petits pas de longueur connue : le corps garde sa longueur dans les virages.
	local points, lengths = { first }, { 0 }
	for i = 1, STEPS do
		local u = i / STEPS
		points[i + 1] = first + way * (span * u) + Vector3.yAxis * (rise * 4 * u * (1 - u))
		lengths[i + 1] = lengths[i] + (points[i + 1] - points[i]).Magnitude
	end
	local total = lengths[STEPS + 1]
	local function at(s: number): CFrame
		local i = 1
		while i < STEPS and lengths[i + 1] < s do
			i += 1
		end
		local a, b = points[i], points[i + 1]
		return CFrame.lookAlong(a + (b - a).Unit * (s - lengths[i]), b - a)
	end

	local holder = Instance.new("Model")
	holder.Name = "TrailLeap"
	local pieces: { { part: BasePart, back: number, offset: CFrame, jaw: boolean } } = {}
	for _, child in source:GetChildren() do
		local back = child:GetAttribute("Back")
		if child:IsA("BasePart") and typeof(back) == "number" then
			local part = child:Clone()
			local offset = child:GetAttribute("Offset")
			table.insert(pieces, {
				part = part,
				back = back,
				offset = if typeof(offset) == "Vector3" then CFrame.new(offset) else CFrame.identity,
				jaw = child:GetAttribute("Jaw") == true,
			})
			part.Parent = holder
		end
	end
	local length = source:GetAttribute("Length")
	local body = if typeof(length) == "number" then length else 10
	local speed = total / (duration * TIME)
	local splashes = source:FindFirstChild("Splash")
	local out, back = false, false
	local lift = Vector3.yAxis * (DEPTH + 0.05)
	-- Où la tête perce le sol, en longueur parcourue.
	local pierce = 0
	for i, point in points do
		if point.Y >= level then
			pierce = lengths[i]
			break
		end
	end

	local start = os.clock()
	local connection: RBXScriptConnection
	local function update()
		local head = (os.clock() - start) * speed
		if head > total + body then
			connection:Disconnect()
			holder:Destroy()
			if not own then
				others -= 1
			end
			return
		end
		if floor and not out and head >= pierce then
			out = true
			splash(splashes, first + lift + way * (pierce * 0.6))
		end
		if floor and not back and head >= total - pierce then
			back = true
			splash(splashes, first + lift + way * (span - pierce * 0.6))
		end
		local u = math.clamp(head / total, 0, 1)
		local open = if u < SNAP then JAW * math.sin(math.min(u / SNAP * 1.15, 1) * math.pi / 2) else 0
		for _, piece in pieces do
			local s = head - piece.back
			local shown = s > 0 and s < total
			piece.part.Transparency = if shown then 0 else 1
			if shown then
				-- Le corps ondule un peu : une bête, pas un train.
				local sway = CFrame.Angles(0, 0, math.sin(s * 0.55 + head * 0.12) * 0.22)
				local pose = at(s) * sway
				piece.part.CFrame = if piece.jaw
					then pose * CFrame.Angles(-open, 0, 0) * piece.offset
					else pose * piece.offset
			end
		end
	end
	connection = RunService.PreRender:Connect(update)
	update()
	holder.Parent = workspace
end

return TrailLeap
