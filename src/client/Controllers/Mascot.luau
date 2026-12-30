--!strict
-- Mascotte du Stade : sourit sous les projecteurs, et ne refait sa célébration (course, saut, réception) qu'à l'arrivée
-- dans l'arène (avec Controllers/Cinematic : rien si « Effets de caméra » est à 0) et à la fin de chaque vague. Affichage seulement, sur l'écran du joueur.
-- Décor : Workspace.Arena.Decor.Mascotte (posé par blender/mascotte.luau), absent des autres arènes :
--   Robaldo : AnimationController > Animator ; os « Bassin » ; animation : Config.MascotAnimation ;
--   Cible : pièce invisible sur la mascotte, visée par les faisceaux ; Ombre : disque sous ses pieds ;
--   les pièces « Poursuite » se tournent vers elle ; toutes les lumières et tous les faisceaux du modèle sont réglés
--   ici, d'après leur Brightness (celle de la célébration).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Animations = require(script.Parent.Animations)
local Config = require(ReplicatedStorage.Shared.Config)

local Mascot = { Place = "Match" } -- partie seulement (Shared/Bootstrap)

local WAVE_END = 0.7 -- s entre la fin de la vague et sa course : les balles éclatent d'abord
local DARK = 0.35 -- s sans projecteurs avant la course : elle repart du bord de l'estrade dans le noir
local LANDING = 49 / 24 -- s : réception, bras ouverts (image 50 sur 100, à 24 images par seconde)
local REST = 0.45 -- force des projecteurs entre deux célébrations
local FLASH = 0.8 -- force en plus à la réception…
local FLASH_FOR = 0.8 -- … qui retombe en autant de secondes
local SPEED = 14 -- vitesse des changements de lumière
local SWAY, SWAY_EVERY = 0.35, 5 -- au repos, la fin du geste va et vient doucement : elle respire

type Lamp = { item: any, full: number }
type Scene = {
	model: Instance,
	track: AnimationTrack,
	hips: Bone,
	target: BasePart,
	shade: BasePart,
	followers: { BasePart },
	lamps: { Lamp },
}

local scene: Scene? = nil
local runAt = -100 -- début de la course (os.clock)
local restAt = 0 -- fin de la dernière célébration
local level = REST

local function light(now: Scene, new: number)
	level = new
	for _, lamp in now.lamps do
		lamp.item.Brightness = lamp.full * new
	end
end

local function find(): Scene?
	local arena = workspace:FindFirstChild("Arena")
	local decor = arena and arena:FindFirstChild("Decor")
	local model = decor and decor:FindFirstChild("Mascotte")
	local body = model and model:FindFirstChild("Robaldo")
	local controller = body and body:FindFirstChildOfClass("AnimationController")
	local animator = controller and controller:FindFirstChildOfClass("Animator")
	local hips = body and body:FindFirstChild("Bassin", true)
	local target = model and model:FindFirstChild("Cible")
	local shade = model and model:FindFirstChild("Ombre")
	if
		not (model and animator)
		or not (hips and hips:IsA("Bone") and target and target:IsA("BasePart") and shade and shade:IsA("BasePart"))
	then
		return nil
	end
	local clip = Instance.new("Animation")
	clip.AnimationId = Animations.source("RobaldoSiuuu", Config.MascotAnimation)
	if clip.AnimationId == "" then
		return nil -- pas encore publiée
	end
	local track = animator:LoadAnimation(clip)
	track.Priority = Enum.AnimationPriority.Action
	track:Play(0, 1, 0) -- à l'arrêt : c'est update() qui choisit l'image
	local new: Scene =
		{ model = model, track = track, hips = hips, target = target, shade = shade, followers = {}, lamps = {} }
	for _, item in model:GetDescendants() do
		if item:IsA("Light") or item:IsA("Beam") then
			table.insert(new.lamps, { item = item, full = item.Brightness })
		elseif item:IsA("BasePart") and item.Name == "Poursuite" then
			table.insert(new.followers, item)
		end
	end
	light(new, REST)
	return new
end

local function update(dt: number)
	local now = scene
	if not now or not now.model:IsDescendantOf(workspace) then
		return
	end
	local clock = os.clock()
	if now.track.Length == 0 then
		if runAt > 0 then
			runAt = math.max(runAt, clock) -- animation pas encore chargée : la célébration l'attend
		end
		return
	end
	local length = now.track.Length - 0.02 -- la toute fin arrêterait la piste
	local t = clock - runAt
	local wanted = REST
	if t >= 0 and t < length then
		restAt = clock
		now.track.TimePosition = t
		wanted = 1 + (if t > LANDING then FLASH * math.max(1 - (t - LANDING) / FLASH_FOR, 0) else 0)
	else
		now.track.TimePosition = length - SWAY * (1 - math.cos((clock - restAt) / SWAY_EVERY * math.pi * 2)) / 2
		if t < 0 and t > -DARK then
			wanted = 0
		end
	end

	-- Seulement quand ça change : bouger ou régler une lumière coûte cher sur téléphone.
	local at = now.hips.TransformedWorldCFrame.Position
	if (at - now.target.Position).Magnitude > 0.3 then
		now.target.Position = at
		now.shade.Position = Vector3.new(at.X, now.shade.Position.Y, at.Z)
		for _, part in now.followers do
			part.CFrame = CFrame.lookAt(part.Position, at)
		end
	end
	if level ~= wanted then
		local new = level + (wanted - level) * (1 - math.exp(-SPEED * dt))
		light(now, if math.abs(new - wanted) < 0.005 then wanted else new)
	end
end

-- Lance la célébration : la course part dans `delay` secondes. Sans effet dans une arène sans mascotte.
function Mascot.celebrate(delay: number)
	runAt = os.clock() + math.max(delay, 0)
end

function Mascot.start()
	local last = ReplicatedStorage:GetAttribute("Phase")
	ReplicatedStorage:GetAttributeChangedSignal("Phase"):Connect(function()
		local phase = ReplicatedStorage:GetAttribute("Phase")
		if last == "Wave" and phase == "Pause" then
			Mascot.celebrate(WAVE_END)
		end
		last = phase
	end)
	RunService.PreAnimation:Connect(update)
	while true do -- la mascotte arrive et repart avec son arène
		if not (scene and scene.model:IsDescendantOf(workspace)) then
			scene = find()
		end
		task.wait(1)
	end
end

return Mascot
