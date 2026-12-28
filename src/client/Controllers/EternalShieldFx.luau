--!strict
-- Carte Bouclier éternel (appelé par Controllers/BonusFx, qui garde la bulle elle-même) : un médaillon de huit runes.
--   La bulle arrive : les runes montent du sol en tournant, se dressent autour du joueur et ferment la bulle (CLOSE).
--   Elle est là : bord doré et runes qui tournent lentement, face à la caméra de chacun. Jamais rien devant le joueur.
--   Elle bloque une balle : éclats de verre, les runes retombent au sol et s'éteignent.
--   Elle recharge (ShieldAt) : une rune se rallume tous les huitièmes de l'attente ; vu par le joueur seulement.
-- Une seule plaque par joueur, couchée au sol ou dressée. Affichage seulement. Images : art/cartes-bonus/effets/bouclier.py.

local ContentProvider = game:GetService("ContentProvider")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Ballistics = require(ReplicatedStorage.Shared.Util.Ballistics)
local Config = require(ReplicatedStorage.Shared.Config)
local Sounds = require(script.Parent.Sounds)

local EternalShieldFx = {}

-- Images d'art/cartes-bonus/effets, publiées au nom du groupe. Vide : rien ne s'affiche à cet endroit.
local IMAGES = {
	runes = "rbxassetid://76043023027772", -- runes.png : 4 x 4 cases de 128, huit éteintes puis huit allumées
	bubble = "rbxassetid://72522408189794", -- bulle.png
	ground = "rbxassetid://130117326879566", -- sol.png
	shard = "rbxassetid://83662887114773", -- eclat.png : 2 x 2
	star = "rbxassetid://92733641440728", -- etoile.png
}

-- Réglages visuels.
EternalShieldFx.COLOR = Color3.fromRGB(255, 190, 50) -- la bulle
EternalShieldFx.CLOSE = 0.6 -- secondes entre l'arrivée des runes et la bulle fermée
local RUNES = 8
local CELL = 128
local EDGE = 0.41 -- rayon du cercle dans les images, en part de leur côté
local SIDE_UP = 8.2 -- studs : côté de la plaque dressée, son cercle suit le bord de la bulle (6,5 studs)
local SIDE_GROUND = 6.2 -- pareil couchée au sol
local RUNE_UP, RUNE_GROUND = 0.17, 0.25 -- taille d'une rune, en part de la plaque
local SPIN = 14 -- degrés par seconde, une fois la bulle fermée
local FALL = 0.4 -- secondes : les runes retombent
local GONE = 0.2 -- secondes : tout s'efface (éliminé, carte remplacée)
local HOLD, HOLD_OTHERS = 0.2, 0.45 -- transparence du bord pendant que la bulle attend : la mienne, celle des autres

local me = Players.LocalPlayer

type State = "Up" | "Charge" | "Gone"
type Medal = {
	target: Player,
	plate: Part,
	bubble: BasePart?,
	rim: ImageLabel,
	flash: ImageLabel,
	ground: ImageLabel,
	runes: { ImageLabel },
	litAt: { number }, -- instant où chaque rune s'est allumée, 0 si éteinte
	state: State,
	since: number,
	fresh: boolean, -- arrivée sans recharge avant : les runes s'allument en montant
	turn: number, -- degrés
	seen: number, -- 0 à 1
}
local medals: { [Player]: Medal } = {}
local link: RBXScriptConnection? = nil

local function image(parent: Instance, id: string, zindex: number): ImageLabel
	local label = Instance.new("ImageLabel")
	label.BackgroundTransparency = 1
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.5)
	label.Size = UDim2.fromScale(1, 1)
	label.Image = id
	label.ZIndex = zindex
	label.Parent = parent
	return label
end

local function holder(size: Vector3): Part
	local part = Instance.new("Part")
	part.Name = "EternalShieldFx"
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = size
	return part
end

local function newMedal(target: Player): Medal
	local plate = holder(Vector3.new(SIDE_GROUND, SIDE_GROUND, 0.05))
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(512, 512)
	gui.LightInfluence = 0
	gui.Brightness = 1.9
	local ground, rim, flash = image(gui, IMAGES.ground, 1), image(gui, IMAGES.bubble, 2), image(gui, IMAGES.bubble, 3)
	flash.ImageTransparency = 1
	local runes, litAt = {}, {}
	for i = 1, RUNES do
		runes[i] = image(gui, IMAGES.runes, 4)
		runes[i].ImageRectSize = Vector2.new(CELL, CELL)
		litAt[i] = 0
	end
	gui.Parent = plate
	return {
		target = target,
		plate = plate,
		rim = rim,
		flash = flash,
		ground = ground,
		runes = runes,
		litAt = litAt,
		state = "Gone" :: State,
		since = 0,
		fresh = true,
		turn = 0,
		seen = 1,
	}
end

local function smooth(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

-- Runes allumées pendant la recharge ; nil si le serveur n'a pas (encore) donné l'heure du retour.
local function charged(target: Player): number?
	local at = target:GetAttribute("ShieldAt")
	if typeof(at) ~= "number" or at <= 0 then
		return nil
	end
	local left = (at - workspace:GetServerTimeNow()) / Config.Lives.EternalShieldTime
	return math.clamp(math.floor((1 - left) * RUNES + 0.001), 0, RUNES)
end

-- `up` : 0 couchée au sol, 1 dressée face à `eye`. `grow` : taille, 1 = normale.
local function place(medal: Medal, root: Vector3, eye: Vector3, up: number, grow: number)
	local flat = Vector3.new(eye.X - root.X, 0, eye.Z - root.Z)
	flat = if flat.Magnitude > 0.1 then flat.Unit else Vector3.zAxis
	local floor = Vector3.new(root.X, Ballistics.arena().Y + 0.28, root.Z)
	local center = floor:Lerp(root, up)
	local lying = CFrame.lookAlong(center, Vector3.yAxis, -flat)
	local side = (SIDE_GROUND + (SIDE_UP - SIDE_GROUND) * up) * grow
	local frame = lying:Lerp(CFrame.lookAt(center, eye), up)
	-- Dressée, la rune du bas entrerait dans le sol : la plaque avance vers la caméra, à l'écran elle reste au même endroit.
	local view = (eye - center).Unit
	local sunk = floor.Y + side * 0.5 * math.abs(frame.UpVector.Y) - center.Y
	frame += view * (up * math.clamp(sunk / math.max(view.Y, 0.2), 0, 2.5))
	medal.plate.CFrame = frame
	medal.plate.Size = Vector3.new(side, side, 0.05)
end

-- Dessine le médaillon à l'instant `now` ; `t` : secondes depuis le dernier changement d'état.
local function draw(medal: Medal, now: number, dt: number, root: Vector3, eye: Vector3)
	local t = now - medal.since
	local mine = medal.target == me
	local up, grow, spin = 0, 1, 0
	local rim, ground, flash, flashSize = 1, 1, 1, 1 -- transparences, puis taille de l'éclat
	local seen = 1

	if medal.state == "Up" then
		local close = EternalShieldFx.CLOSE
		local rise = math.clamp((t - 0.1) / (close - 0.1), 0, 1)
		up = rise * rise * (2.2 - 1.2 * rise) -- part doucement, claque à la fin
		if medal.fresh then
			grow = 0.3 + 0.7 * smooth(t / 0.18)
		end
		spin = if t < close then 420 * math.sin(math.pi * rise) + 60 else SPIN
		ground = 0.2 + 0.8 * smooth(rise * 1.6)
		if t >= close then
			local after = t - close
			grow *= 1 + 0.12 * math.max(0, 1 - after / 0.16)
			rim = (if mine then HOLD else HOLD_OTHERS) * smooth((after - 0.3) / 0.5)
			flash = 0.1 + 0.9 * math.min(after / 0.28, 1)
			flashSize = 1 + 0.22 * (1 - (1 - math.min(after / 0.28, 1)) ^ 2)
		end
	elseif medal.state == "Charge" then
		local fall = math.clamp(t / FALL, 0, 1)
		up = 1 - fall * fall
		grow = 1 + 0.1 * math.sin(math.pi * math.clamp((t - FALL) / 0.18, 0, 1)) -- petit rebond au sol
		spin = 0
		ground = 1 - 0.65 * fall
		flash = 0.15 + 0.85 * math.min(t / 0.25, 1)
		flashSize = 1 + 0.2 * math.min(t / 0.25, 1)
		if not mine then
			seen = 1 - math.clamp((t - 0.15) / 0.3, 0, 1)
		elseif ReplicatedStorage:GetAttribute("Phase") ~= "Wave" then
			seen = 0 -- hors vague, la recharge est arrêtée
		end
		local lit = charged(medal.target)
		if lit then
			for i = 1, RUNES do
				if i > lit then
					medal.litAt[i] = 0
				elseif medal.litAt[i] == 0 then
					medal.litAt[i] = now
				end
			end
		end
	else
		seen = 0
	end

	if seen <= 0 and medal.seen <= 0 then
		return -- déjà effacé (recharge chez les autres) : rien à redessiner
	end
	-- Toute la bulle s'efface ensemble : près de moi (Controllers/NearFade) ou pendant une scène (Controllers/Mogged).
	local bubble = medal.bubble
	local limit = if bubble and bubble.Parent then 1 - bubble.LocalTransparencyModifier else 1
	medal.seen += math.clamp(seen - medal.seen, -dt / GONE, dt / GONE)
	local alpha = math.min(medal.seen, limit)

	-- Au sol, la première rune revient en haut du cercle : elles s'allument dans le sens des aiguilles.
	medal.turn = if medal.state == "Charge" then medal.turn * math.exp(-6 * dt) else (medal.turn + spin * dt) % 360
	place(medal, root, eye, up, grow)
	medal.rim.ImageTransparency = 1 - (1 - rim) * alpha
	medal.ground.ImageTransparency = 1 - (1 - ground) * alpha
	medal.flash.ImageTransparency = 1 - (1 - flash) * alpha
	medal.flash.Size = UDim2.fromScale(flashSize, flashSize)
	local size = RUNE_GROUND + (RUNE_UP - RUNE_GROUND) * up
	for i, rune in medal.runes do
		if medal.state == "Up" and medal.litAt[i] == 0 and t > 0.05 * i then
			medal.litAt[i] = now
		end
		local at = medal.litAt[i]
		local lit = at > 0
		local pop = if lit then size * (1 + 0.5 * math.max(0, 1 - (now - at) / 0.22)) else size
		local angle = math.rad(medal.turn + (i - 1) * 360 / RUNES)
		rune.Position = UDim2.fromScale(0.5 + EDGE * math.sin(angle), 0.5 - EDGE * math.cos(angle))
		rune.Size = UDim2.fromScale(pop, pop)
		rune.ImageRectOffset = Vector2.new((i - 1) % 4, (i - 1) // 4 + (if lit then 2 else 0)) * CELL
		rune.ImageTransparency = 1 - (if lit then 0.95 else 0.7) * alpha
	end
end

local function step(dt: number)
	local now, eye = os.clock(), workspace.CurrentCamera.CFrame.Position
	for target, medal in medals do
		local character = target.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			draw(medal, now, dt, root.Position, eye)
		else
			medal.state = "Gone"
			medal.seen = 0
		end
		if medal.state == "Gone" and medal.seen <= 0 then
			medal.plate:Destroy()
			medals[target] = nil
		end
	end
	if not next(medals) and link then
		link:Disconnect()
		link = nil
	end
end

-- Particules qui partent de la surface de la bulle.
local function burst(at: Vector3, count: number, props: { [string]: any })
	local ball = holder(Vector3.one * 6)
	ball.Position = at
	local emitter = Instance.new("ParticleEmitter")
	emitter.Enabled = false
	emitter.Shape = Enum.ParticleEmitterShape.Sphere
	emitter.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	emitter.LightInfluence = 0
	emitter.Rotation = NumberRange.new(0, 360)
	for key, value in props do
		(emitter :: any)[key] = value
	end
	emitter.Parent = ball
	ball.Parent = workspace
	emitter:Emit(count)
	Debris:AddItem(ball, 1.5)
end

local function shatter(at: Vector3, mine: boolean)
	burst(at, if mine then 18 else 10, {
		Texture = IMAGES.shard,
		FlipbookLayout = Enum.ParticleFlipbookLayout.Grid2x2,
		FlipbookFramerate = NumberRange.new(0),
		FlipbookStartRandom = true,
		Brightness = 1.3,
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.75),
			NumberSequenceKeypoint.new(0.6, 0.6),
			NumberSequenceKeypoint.new(1, 0),
		}),
		Lifetime = NumberRange.new(0.5, 0.9),
		Speed = NumberRange.new(7, 14),
		Drag = 2,
		Acceleration = Vector3.new(0, -26, 0),
		RotSpeed = NumberRange.new(-260, 260),
	})
end

local function twinkle(at: Vector3, mine: boolean)
	burst(at, if mine then 9 else 5, {
		Texture = IMAGES.star,
		Brightness = 2,
		LightEmission = 0.4,
		Rotation = NumberRange.new(0),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.25, 0.8),
			NumberSequenceKeypoint.new(1, 0),
		}),
		Lifetime = NumberRange.new(0.35, 0.65),
		Speed = NumberRange.new(1, 3),
	})
end

-- Le joueur a la carte et joue : sa bulle est dorée.
function EternalShieldFx.active(target: Player): boolean
	return target:GetAttribute("EternalShield") == true and target:GetAttribute("Alive") == true
end

-- À appeler quand la bulle change. `bubble` : la bulle affichée, ou nil. `quiet` : déjà là quand on arrive, sans annonce.
function EternalShieldFx.update(target: Player, bubble: BasePart?, quiet: boolean)
	local medal = medals[target]
	local state: State = "Gone"
	if EternalShieldFx.active(target) then
		state = if bubble then "Up" else "Charge"
	end
	if medal then
		medal.bubble = bubble or medal.bubble
	end
	if (if medal then medal.state else "Gone") == state then
		return
	end
	if state == "Charge" and not medal and target ~= me then
		return -- la recharge ne se voit que chez soi
	end
	local now = os.clock()
	local current: Medal = medal or newMedal(target)
	current.bubble = bubble or current.bubble
	current.fresh = not medal
	current.state, current.since = state, now
	if quiet then
		current.since = now - 10
	elseif state == "Up" then
		Sounds.moment("EternalShield", target == me)
		task.delay(EternalShieldFx.CLOSE, function()
			local shown = medals[target]
			if shown and shown.state == "Up" and shown.since == now and shown.bubble then
				twinkle(shown.bubble.Position, target == me)
			end
		end)
	elseif state == "Charge" and medal then
		table.clear(current.litAt)
		for i = 1, RUNES do
			current.litAt[i] = 0
		end
		shatter(current.plate.Position, target == me)
		Sounds.moment("EternalBreak", target == me)
	end
	if not medal then
		medals[target] = current
		step(0)
		current.plate.Parent = workspace
	end
	if not link then
		link = RunService.PreRender:Connect(step)
	end
end

function EternalShieldFx.forget(target: Player)
	local medal = medals[target]
	if medal then
		medal.plate:Destroy()
		medals[target] = nil
	end
end

-- La bulle arrive à l'instant où la carte est prise : images chargées d'avance (petites, 1,5 Mo de mémoire en tout).
function EternalShieldFx.prepare()
	local list = {}
	for _, id in IMAGES do
		if id ~= "" then
			table.insert(list, id)
		end
	end
	task.spawn(function()
		ContentProvider:PreloadAsync(list)
	end)
end

return EternalShieldFx
