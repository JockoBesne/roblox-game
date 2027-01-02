--!strict
-- Objets animés des emotes épiques et légendaire (#160) : ce que des particules ne savent pas faire. Appelé par EmoteFx.
-- Une scène reçoit le personnage et rend update(t), appelé à chaque image avec la seconde de l'emote, et un nettoyage facultatif.
-- Tout est calculé à partir de t : la scène reste juste au ralenti, en boucle ou après une image sautée.
-- Repère : celui de la HumanoidRootPart, avant = -Z, sol à -3 ; les moments sont les `reperes` de art/emotes/gestes.py.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AuraFx = require(script.Parent.AuraFx)
local Kit = require(script.Parent.Auras.Kit)

type Stage = Kit.Stage
export type Scene = (stage: Stage) -> ((time: number) -> (), (() -> ())?)

-- 0 avant a, 1 après b, tout droit entre les deux.
local function ramp(t: number, a: number, b: number): number
	return math.clamp((t - a) / (b - a), 0, 1)
end

local function smooth(k: number): number
	return k * k * (3 - 2 * k)
end

local function origin(stage: Stage): CFrame
	return stage.root.CFrame * CFrame.new(0, stage.ground, 0)
end

local function along(position: Vector3, direction: Vector3, hint: Vector3): CFrame
	local x = (hint - direction * hint:Dot(direction)).Unit
	return CFrame.fromMatrix(position, x, direction, x:Cross(direction))
end

local scenes: { [string]: Scene } = {}

-- Les emotes des grandes auras : une par module du dossier Auras.
for id, aura in AuraFx.auras do
	scenes[id] = function(stage)
		return aura.emote(stage, AuraFx.worns)
	end
end

-- ------------------------------------------------------------------ Untouchable : six balles du jeu se figent autour de lui
-- Mêmes places que BALLES dans art/emotes/effets.py (la première est au bout de son doigt).
local STOPS = {
	{ at = 0.95, place = Vector3.new(2.96, 1.03, -1.85), from = Vector3.new(26, 5, -26) },
	{ at = 1.13, place = Vector3.new(-2.7, 2.2, -0.6), from = Vector3.new(-34, 12, -10) },
	{ at = 1.28, place = Vector3.new(2.7, -1.6, -0.4), from = Vector3.new(36, 8, 4) },
	{ at = 1.4, place = Vector3.new(-2.2, -1.1, -2), from = Vector3.new(-26, 6, -26) },
	{ at = 1.5, place = Vector3.new(2.2, 3.2, 0.4), from = Vector3.new(24, 24, 8) },
	{ at = 1.58, place = Vector3.new(-0.3, 3.9, 1.6), from = Vector3.new(-4, 26, 26) },
}
local TOUCH = 4.2
local FLIGHT = 0.42 -- secondes d'approche d'une balle
local BALL = 1.7 -- studs

function scenes.Untouchable(stage)
	local source = ReplicatedStorage.Assets.Arenas.Sport.BallNormal :: BasePart
	local balls: { BasePart } = {}
	for _ in STOPS do
		local ball = source:Clone()
		for _, piece in { ball :: Instance, table.unpack(ball:GetDescendants()) } do -- la balle et ses coutures
			if piece:IsA("BasePart") then
				piece.Size *= BALL / source.Size.X
				piece.Anchored, piece.CanCollide, piece.CanTouch, piece.CanQuery = piece == ball, false, false, false
			end
		end
		ball.Parent = stage.folder
		table.insert(balls, ball)
	end
	local function fade(ball: BasePart, transparency: number)
		for _, piece in { ball :: Instance, table.unpack(ball:GetChildren()) } do
			if piece:IsA("BasePart") then
				piece.Transparency = transparency
			end
		end
	end
	return function(t)
		local base = origin(stage)
		for i, stop in STOPS do
			local ball = balls[i]
			local offset, spin
			if t < TOUCH then
				local left = math.clamp((stop.at - t) / FLIGHT, 0, 1)
				offset = stop.from * left ^ 1.6
				-- figée, elle pousse encore : un tremblement, de plus en plus faible
				local push = math.exp(-(t - stop.at) * 2) * 0.05 + 0.012
				offset += if left == 0
					then Vector3.new(math.sin(t * 71 + i), math.sin(t * 83 + i * 2), math.sin(t * 67 + i * 3)) * push
					else Vector3.zero
				spin = i + (stop.at - math.min(t, stop.at)) * 22 - math.max(t - stop.at, 0) * 0.25
				fade(ball, if t < stop.at - FLIGHT then 1 else 0)
			else
				local away = if i == 1
					then Vector3.new(0.72, 0.22, -0.66)
					else (stop.place + Vector3.new(0, 0.6, 0)).Unit
				offset = away * (t - TOUCH) * 95
				spin = i - (t - TOUCH) * 30
				fade(ball, ramp(t, TOUCH + 0.25, TOUCH + 0.5))
			end
			ball.CFrame = base * CFrame.new(stop.place + offset) * CFrame.Angles(spin, spin * 0.6, 0)
		end
	end
end

-- ------------------------------------------------------------------ DontLookBack : l'étincelle vole, puis la lueur du feu
local FLICK, LANDED, BLAST, BLAST2 = 0.62, 1.5, 2.05, 4.3

function scenes.DontLookBack(stage)
	local spark, glow = stage.places.Mecheron, stage.places.Lueur
	local light = glow and glow:FindFirstChildOfClass("PointLight")
	local from, to = Vector3.new(1.5, 1.3 + stage.ground, 0.2), Vector3.new(0.4, -2.6 + stage.ground, 10.5)
	return function(t)
		if spark then
			local k = ramp(t, FLICK, LANDED)
			spark.Position = from:Lerp(to, k) + Vector3.new(0, 4 * 3.4 * k * (1 - k), 0)
		end
		if light then
			local flash = math.exp(-math.max(t - BLAST, 0) * 2.2)
				+ (if t > BLAST2 then math.exp(-(t - BLAST2) * 3) * 0.6 else 0)
			light.Brightness = 0.3 + 1.1 * flash + 0.07 * math.sin(t * 23) + 0.05 * math.sin(t * 37)
		end
	end
end

-- ------------------------------------------------------------------ Checkmate : quatre pions, le roi renversé, son trône
-- Mêmes places que PIONS, ROI et CHUTE dans art/emotes/effets.py.
local PAWNS = {
	{ at = 1.6, place = Vector3.new(-3.5, 0, -1.9) },
	{ at = 1.6, place = Vector3.new(-4.4, 0, 1.9) },
	{ at = 1.6, place = Vector3.new(4.6, 0, -1.7) },
	{ at = 1.6, place = Vector3.new(-1.5, 0, 4.4) },
}
local KING_LANDS, KING_PUSHED, KING_BREAKS = 2.42, 4.12, 5
local KING, TOPPLE = Vector3.new(2.9, 0, 2), Vector3.new(0.823, 0, 0.568).Unit
local KING_FOOT = 1.9 -- rayon du socle : il bascule sur son bord
local HINGE = Vector3.new(0, 1, 0):Cross(TOPPLE)
-- `middle` : hauteur du milieu du morceau dans le roi debout ; `rest`, `axis` : où il finit et dans quel sens il est couché
local CHUNKS = {
	{
		name = "RoiSocle",
		middle = 1,
		rest = Vector3.new(6.6, 1.6, 3.4),
		axis = Vector3.new(0.5, 0.35, 0.8),
		time = 0.7,
	},
	{
		name = "RoiFut",
		middle = 3,
		rest = Vector3.new(4.6, 0.85, 6.4),
		axis = Vector3.new(-0.9, 0.05, 0.4),
		time = 0.85,
	},
	{
		name = "RoiCol",
		middle = 4.9,
		rest = Vector3.new(-4.6, 1.1, 5.2),
		axis = Vector3.new(0.7, 0.15, -0.7),
		time = 1.15,
	},
	{
		name = "RoiTete",
		middle = 6.6,
		rest = Vector3.new(0.35, 0.98, 0.9),
		axis = Vector3.new(1, 0.04, -0.14),
		time = 1.15,
	},
}

function scenes.Checkmate(stage)
	local folder = stage.folder
	local model = folder:FindFirstChild("Pion") :: BasePart
	local pawns = { model }
	for _ = 2, #PAWNS do
		local pawn = model:Clone()
		pawn.Parent = folder
		table.insert(pawns, pawn)
	end
	local chunks: { BasePart } = {}
	for i, chunk in CHUNKS do
		chunks[i] = folder:FindFirstChild(chunk.name) :: BasePart
	end
	local headOffset = (chunks[#CHUNKS]:FindFirstChildOfClass("SpecialMesh") :: SpecialMesh).Offset
	local function fall(
		t: number,
		lands: number,
		height: number
	): number -- il tombe en accélérant, puis rebondit à peine
		local left = math.clamp((lands - t) / 0.42, 0, 1)
		local after = math.max(t - lands, 0)
		return height * (1 - (1 - left) ^ 2) + math.abs(math.sin(after * 24)) * math.exp(-after * 9) * 0.22
	end
	return function(t)
		local floor = origin(stage) * CFrame.new(0, -3, 0)
		for i, pawn in pawns do
			local at = PAWNS[i]
			local gone = t < at.at - 0.42 or t > KING_BREAKS
			pawn.Transparency = if gone then 1 else 0
			local tremble = math.exp(-math.abs(t - KING_LANDS) * 6) * (if t > KING_LANDS then 0.12 else 0)
			pawn.CFrame = floor
				* CFrame.new(at.place + Vector3.new(0, fall(t, at.at, 26), 0))
				* CFrame.Angles(math.sin(t * 60 + i) * tremble, i * 1.3, math.sin(t * 53) * tremble)
		end

		-- Debout : il vacille sous le doigt, puis s'abat de plus en plus vite.
		local k = ramp(t, KING_PUSHED, KING_BREAKS)
		local angle = math.pi / 2 * (0.1 * math.sin(math.min(k * 3, 1) * math.pi / 2) + 0.9 * k ^ 3)
		local edge = KING + TOPPLE * KING_FOOT
		local king = CFrame.new(edge)
			* CFrame.fromAxisAngle(HINGE, angle)
			* CFrame.new(KING - edge + Vector3.new(0, fall(t, KING_LANDS, 40), 0))
		for i, part in chunks do
			local chunk = CHUNKS[i]
			local pose = king
			if t >= KING_BREAKS then
				local move = ramp(t, KING_BREAKS, KING_BREAKS + chunk.time)
				local ease = 1 - (1 - move) ^ 2
				local start = king * CFrame.new(0, chunk.middle, 0)
				local travel = chunk.rest - start.Position
				local place = start.Position:Lerp(chunk.rest, ease)
					+ Vector3.new(0, 2.6 * math.abs(math.sin(move * math.pi * 2)) * (1 - move) ^ 1.5, 0)
				local roll = Vector3.new(0, 1, 0):Cross(travel).Unit
				local turned = start.Rotation:Lerp(
					along(Vector3.zero, chunk.axis.Unit, Vector3.yAxis),
					smooth(math.min(ease * 1.6, 1))
				)
				pose = CFrame.new(place)
					* CFrame.fromAxisAngle(roll, -(1 - ease) * Vector3.new(travel.X, 0, travel.Z).Magnitude * 0.9)
					* turned
					* CFrame.new(0, -chunk.middle, 0)
			end
			part.CFrame = floor * pose
			if chunk.name == "RoiTete" then -- en roulant, elle rapetisse un peu : la hauteur d'un trône
				local size = 1 - 0.2 * smooth(ramp(t, KING_BREAKS, KING_BREAKS + chunk.time))
				local mesh = part:FindFirstChildOfClass("SpecialMesh") :: SpecialMesh
				mesh.Scale = Vector3.one * size
				mesh.Offset = (headOffset - Vector3.yAxis * chunk.middle) * size + Vector3.yAxis * chunk.middle
			end
			part.Transparency = if t < KING_LANDS - 0.42 then 1 else 0
		end
	end
end

-- ------------------------------------------------------------------ CleanCut : la balle géante, le sabre
local FALL, CUT, CLICK, OPEN, PETALS = 0.9, 2.3, 6.44, 6.75, 8.3
local CENTER = Vector3.new(0, 6.5, 9)
local SLOPE = math.rad(30) -- pente de la coupe, vue de face
local ALONG, ACROSS =
	Vector3.new(math.cos(SLOPE), math.sin(SLOPE), 0), Vector3.new(-math.sin(SLOPE), math.cos(SLOPE), 0)
local HALVES = {
	-- `face` : là où regarde la face coupée une fois au sol ; `sign` : le côté de la coupe
	{
		name = "TemariHaut",
		sign = 1,
		land = 7.4,
		rest = Vector3.new(-6.4, 2.5, 8),
		face = Vector3.new(0.22, 0.24, -1).Unit,
	},
	{
		name = "TemariBas",
		sign = -1,
		land = 7.46,
		rest = Vector3.new(6.4, 2.5, 8),
		face = Vector3.new(-0.22, 0.24, -1).Unit,
	},
}
-- Le sabre, dans le repère du buste : l'entrée du fourreau et la direction où sort la lame (BOUCHE et SORTIE de gestes.py).
local MOUTH, DRAW = Vector3.new(-0.25, -0.4, -0.85), Vector3.new(0.77, 0.31, -0.56).Unit
local HIP, HANG = Vector3.new(-1.02, -0.62, -0.5), Vector3.new(0.22, 0.4, -0.89).Unit -- à la hanche gauche, une fois rangé
local GRIP = 0.38 -- de la garde au milieu de la main
local BLADE = { -- où pointe la lame quand elle est sortie
	{ 2.24, -DRAW },
	{ 2.3, Vector3.new(0.2, 0.3, -0.93) },
	{ 2.37, Vector3.new(0.9, 0.42, -0.1) },
	{ 2.5, Vector3.new(0.86, 0.4, 0.3) },
	{ 3.2, Vector3.new(0.86, 0.4, 0.3) },
	{ 3.7, Vector3.new(0.5, 0.6, -0.62) },
	{ 3.88, Vector3.new(0.42, 0.72, -0.55) },
	{ 4, Vector3.new(0.5, -0.7, -0.5) },
	{ 4.3, Vector3.new(0.5, -0.68, -0.54) },
	{ 4.56, Vector3.new(-0.7, 0.05, -0.71) },
	{ 4.75, -DRAW },
} :: { { any } }

local function bladeAt(t: number): Vector3
	for i = #BLADE - 1, 1, -1 do
		local a, b = BLADE[i], BLADE[i + 1]
		if t >= a[1] then
			return (a[2] :: Vector3):Lerp(b[2], smooth(ramp(t, a[1], b[1]))).Unit
		end
	end
	return -DRAW
end

function scenes.CleanCut(stage)
	local folder = stage.folder
	local torso, hand =
		stage.character:FindFirstChild("UpperTorso") :: BasePart?,
		stage.character:FindFirstChild("RightHand") :: BasePart?
	local sword, sheath = folder:FindFirstChild("Katana") :: BasePart, folder:FindFirstChild("Fourreau") :: BasePart
	local shadow = Instance.new("Part")
	shadow.Name, shadow.Shape = "Ombre", Enum.PartType.Cylinder
	shadow.Anchored, shadow.CanCollide, shadow.CanTouch, shadow.CanQuery, shadow.CastShadow =
		true, false, false, false, false
	shadow.Color, shadow.Material, shadow.Transparency = Color3.new(), Enum.Material.SmoothPlastic, 1
	shadow.Parent = folder
	-- L'image d'impact : une fraction de seconde en silhouettes noires, puis tout redevient normal.
	local silhouette = Instance.new("Highlight")
	silhouette.FillColor, silhouette.FillTransparency = Color3.new(), 0
	silhouette.OutlineColor, silhouette.Enabled = Color3.new(1, 1, 1), false
	silhouette.Adornee = stage.character
	silhouette.Parent = stage.character -- le contour blanc de Controllers/MoveFx le voit et s'efface
	folder.Destroying:Once(function()
		silhouette:Destroy()
	end)
	local grey: ColorCorrectionEffect? = nil
	local own = stage.character == (Players.LocalPlayer :: Player).Character
	if own or stage.character.Name == "CosmeticDemo" then -- soi ou l'aperçu ; l'écran des autres ne change pas
		local effect = Instance.new("ColorCorrectionEffect")
		effect.Saturation, effect.Contrast, effect.Enabled = -1, 0.5, false
		effect.Parent = workspace.CurrentCamera
		grey = effect
	end

	local function drawSword(t: number)
		if not (torso and hand) then
			return
		end
		local shown = 1 - ramp(t, 0.36, 0.46)
		sword.Transparency, sheath.Transparency = shown, shown
		local body = torso.CFrame
		local palm = body:PointToObjectSpace(hand.Position)
		local out = math.max((palm - MOUTH):Dot(DRAW) - GRIP, 0) -- longueur de lame hors du fourreau
		if t < 2.24 or t > CLICK then
			out = 0
		end
		local hung = smooth(ramp(t, 7.5, 8.4)) -- la main gauche le ramène à la hanche avant de le lâcher
		local axis = DRAW:Lerp(HANG, hung).Unit
		local mouth = MOUTH:Lerp(HIP, hung)
		sheath.CFrame = body * along(mouth, -axis, Vector3.yAxis)
		local sheathed = along(mouth + axis * out, -axis, Vector3.yAxis)
		if t < 2.24 or t >= 4.75 then
			sword.CFrame = body * sheathed
		else
			local direction = bladeAt(t)
			local free = along(palm + direction * GRIP, direction, Vector3.yAxis)
			sword.CFrame = body * sheathed:Lerp(free, math.min(ramp(t, 2.24, 2.28), 1 - ramp(t, 4.66, 4.75)))
		end
	end

	local function drawBall(t: number)
		local base = origin(stage)
		local fall = ramp(t, FALL, CUT)
		local whole = CFrame.fromMatrix(Vector3.zero, ALONG, ACROSS)
		-- elle tombe en accélérant, puis la coupe la suspend en l'air
		local height = if t < CUT then 1.1 + 40 * (1 - fall ^ 1.8) else 1.1 * math.exp(-(t - CUT) * 7)
		local tumble = (1 - fall) * 5
		local center = CENTER + Vector3.new(0, height, (1 - fall) * 9)
		local shake = if t >= CLICK and t < OPEN then 0.09 else 0
		for _, half in HALVES do
			local part = folder:FindFirstChild(half.name) :: BasePart
			local slip = smooth(ramp(t, CLICK, CLICK + 0.1)) * 0.35 -- au « clic », les moitiés glissent d'un cran
			local start = whole * CFrame.Angles(tumble, 0, tumble * 0.4)
				+ center
				- ALONG * slip * half.sign
				+ ACROSS * slip * 0.15 * half.sign
			local pose = start
			if t >= OPEN then
				local k = ramp(t, OPEN, half.land)
				local landed = along(half.rest, -half.face * half.sign, Vector3.xAxis)
				local settle = math.exp(-(t - half.land) * 7) * math.sin((t - half.land) * 26)
				local place = start.Position:Lerp(half.rest, k)
				-- un petit saut d'abord, puis la chute
				place = Vector3.new(
					place.X,
					start.Position.Y + (half.rest.Y - start.Position.Y) * k * k + 3 * k * (1 - k),
					place.Z
				)
				pose = start.Rotation:Lerp(landed.Rotation, smooth(k)) + place
				if t > half.land then
					pose = CFrame.Angles(0, 0, settle * 0.1 * half.sign) * landed.Rotation
						+ half.rest
						+ Vector3.new(0, math.abs(settle) * 0.35, 0)
				end
			end
			pose += Vector3.new(math.sin(t * 90), math.sin(t * 77 + 1), 0) * shake
			part.CFrame = base * pose
			part.Transparency = if t >= PETALS then 1 else 1 - ramp(t, FALL, FALL + 0.12)
		end
		local width = 11 * (0.25 + 0.75 * fall)
		shadow.Size = Vector3.new(0.06, width, width)
		shadow.CFrame = base * CFrame.new(CENTER.X, -2.96, CENTER.Z) * CFrame.Angles(0, 0, math.pi / 2)
		shadow.Transparency = if t < OPEN then 1 - 0.5 * fall else 0.5 + 0.5 * ramp(t, OPEN, OPEN + 0.3)
	end

	return function(t)
		drawSword(t)
		drawBall(t)
		local impact = t >= CUT + 0.02 and t < CUT + 0.12
		silhouette.Enabled = impact
		if grey then
			grey.Enabled = impact
		end
	end, function()
		if grey then
			grey:Destroy()
		end
	end
end

return scenes
