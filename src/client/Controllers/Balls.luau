--!strict
-- Affiche les balles envoyées par le serveur (BallFired) : même trajectoire que le serveur (Shared.Util.Ballistics),
-- à partir de l'heure de tir. Affichage seulement : c'est le serveur qui décide des touches.
-- - BallPopped : la balle a touché un joueur, elle éclate. Tempête d'aura : elle attend d'abord son éclair (AuraStormFx).
-- - Bord de l'arène (expiresAt, calculé par le serveur) : la balle disparaît.
-- - Fin de vague : toutes les balles éclatent.
-- Modèles : ceux de l'arène en cours (Shared.Util.BallAssets, contrat de #26), sinon sphères colorées.
-- La roulante tourne sur elle-même dans le sens de la course (on voit ses rainures).
-- Ombre (Assets.BallShadow) : au sol, à la verticale de chaque balle, pour juger où elle passe (#146).

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BallAssets = require(ReplicatedStorage.Shared.Util.BallAssets)
local AuraStormFx = require(script.Parent.AuraStormFx)
local Sounds = require(script.Parent.Sounds)
local Ballistics = require(ReplicatedStorage.Shared.Util.Ballistics)
local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Types = require(ReplicatedStorage.Shared.Types)

type Shown = {
	part: BasePart,
	data: Types.BallFired,
	spin: CFrame?,
	shadow: BasePart?,
	floorY: number,
	still: boolean?, -- Tempête d'aura : figée, elle attend son éclair
	landed: boolean?, -- roulante : a touché le sol
}

local Balls = {} -- partie, et hub pour le tuto (Controllers/Tutorial)

local TRAIL_TIME = 1 -- secondes laissées aux particules et traînées pour finir après la balle
local SHADOW_HEIGHT = 0.1 -- au-dessus du sol et de ses taches de décor

local shown: { [number]: Shown } = {}
local folder: Folder? = nil

local function viewScale(kind: Types.BallKind): number
	local special = Config.Balls.Kinds[kind]
	return special and special.ViewScale or 1
end

local function makePart(kind: Types.BallKind): BasePart
	local template = BallAssets.find("Ball" .. kind)
	local part: BasePart
	if template and template:IsA("BasePart") then
		part = template:Clone()
	else
		local sphere = Instance.new("Part")
		sphere.Shape = Enum.PartType.Ball
		sphere.Size = Vector3.one * Ballistics.radius(kind) * 2
		sphere.Color = Config.Balls.Colors[kind]
		sphere.Material = if kind == "Bounce" then Enum.Material.Neon else Enum.Material.SmoothPlastic
		-- Reconnaissable autrement que par la couleur : la rapide est petite et laisse une traînée, la grosse est
		-- grosse, la rebond brille.
		if kind == "Fast" then
			local top, bottom = Instance.new("Attachment"), Instance.new("Attachment")
			top.Position = Vector3.new(0, Ballistics.radius(kind), 0)
			bottom.Position = -top.Position
			top.Parent, bottom.Parent = sphere, sphere
			local trail = Instance.new("Trail")
			trail.Attachment0, trail.Attachment1 = top, bottom
			trail.Color = ColorSequence.new(sphere.Color)
			trail.Transparency = NumberSequence.new(0.3, 1)
			trail.Lifetime = 0.2
			trail.Parent = sphere
		end
		part = sphere
	end
	local scale = viewScale(kind)
	if scale ~= 1 then
		-- Seul Model sait agrandir d'un coup la pièce, ses soudures, ses attaches et ses particules.
		local model = Instance.new("Model")
		part.Parent = model
		model.PrimaryPart = part
		model:ScaleTo(scale)
		part.Parent = nil
		model:Destroy()
	end
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	-- Ombres de Roblox aussi : ce sont elles qui creusent le relief (piquants, bandes) sur la balle.
	part.CastShadow = true
	for _, d in part:GetDescendants() do
		if d:IsA("BasePart") then
			d.CastShadow = true
		end
	end
	return part
end

local function burst(position: Vector3)
	local template = BallAssets.find("BallBurst")
	if not (template and template:IsA("Attachment")) then
		return
	end
	local holder = Instance.new("Part")
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanTouch = false
	holder.CanQuery = false
	holder.Transparency = 1
	holder.Size = Vector3.one
	holder.Position = position
	local attachment = template:Clone()
	attachment.Parent = holder
	holder.Parent = folder
	for _, emitter in attachment:GetChildren() do
		if emitter:IsA("ParticleEmitter") then
			local count = emitter:GetAttribute("EmitCount")
			emitter:Emit(if typeof(count) == "number" then count else 10)
		end
	end
	Debris:AddItem(holder, 2)
end

local function remove(id: number, burstAt: Vector3?)
	local ball = shown[id]
	if not ball then
		return
	end
	shown[id] = nil
	if burstAt then
		burst(burstAt)
	end
	if ball.shadow then
		ball.shadow:Destroy()
	end
	-- La balle s'efface tout de suite ; ce qu'elle a semé derrière elle finit de tomber.
	ball.part.Transparency = 1
	for _, d in ball.part:GetDescendants() do
		if d:IsA("BasePart") then
			d.Transparency = 1
		elseif d:IsA("ParticleEmitter") then
			d.Enabled = false
			if d.LockedToPart then
				d:Clear()
			end
		elseif d:IsA("Trail") then
			d.Enabled = false
		end
	end
	Debris:AddItem(ball.part, TRAIL_TIME)
end

local FIRED: { [string]: Sounds.Name } = { Fast = "CannonFast", Big = "CannonBig" }

local function onFired(data: Types.BallFired)
	if data.id >= 0 then -- la balle du tuto a déjà son son (Controllers/Tutorial)
		Sounds.burst(FIRED[data.kind] or "CannonFire", 0.94 + math.random() * 0.12)
	end
	local part = makePart(data.kind)
	-- Rangée avant d'être placée : hors du Workspace la soudure dort et la 2e couleur resterait en arrière.
	-- CFrame et non Position : une pièce soudée à la balle (sa 2e couleur) ne suit qu'un changement de CFrame.
	part.Parent = folder
	part.CFrame = part.CFrame.Rotation + data.origin
	local floorY = Ballistics.arena().Y + SHADOW_HEIGHT
	local template = BallAssets.find("BallShadow")
	local shadow = if template and template:IsA("BasePart") then template:Clone() else nil
	if shadow then
		local scale = Ballistics.radius(data.kind) * viewScale(data.kind) / Config.Balls.Radius
		shadow.Size = Vector3.new(shadow.Size.X * scale, shadow.Size.Y, shadow.Size.Z * scale)
		shadow.Position = Vector3.new(data.origin.X, floorY, data.origin.Z)
		shadow.Parent = folder
	end
	shown[data.id] = {
		part = part,
		data = data,
		-- Roulante : orientation de départ du modèle, gardée pour y ajouter la rotation.
		spin = if data.kind == "Rolling" then part.CFrame.Rotation else nil,
		shadow = shadow,
		floorY = floorY,
	}
end

local function update()
	local now = workspace:GetServerTimeNow()
	for id, ball in shown do
		local d = ball.data
		if ball.still then
			continue
		end
		if now >= d.expiresAt then
			remove(id, nil)
		else
			local position = Ballistics.position(d.origin, d.direction, d.speed, d.firedAt, now, d.floorY)
			if d.floorY and not ball.landed and position.Y <= d.floorY then
				ball.landed = true
				Sounds.burst("BallBounce", 0.94 + math.random() * 0.12)
			end
			if ball.shadow then
				ball.shadow.Position = Vector3.new(position.X, ball.floorY, position.Z)
			end
			if ball.spin then
				-- Roule sans glisser : angle = distance parcourue au sol / rayon, autour de l'axe (haut × direction).
				local axis = Vector3.new(d.direction.Z, 0, -d.direction.X) -- haut × direction
				local angle = Vector3.new(position.X - d.origin.X, 0, position.Z - d.origin.Z).Magnitude
					/ Config.Balls.Radius
				ball.part.CFrame = if axis.Magnitude > 1e-3
					then CFrame.new(position) * CFrame.fromAxisAngle(axis.Unit, angle) * ball.spin
					else CFrame.new(position) * ball.spin
			else
				ball.part.CFrame = ball.part.CFrame.Rotation + position
			end
		end
	end
end

-- Tuto : une balle qui n'existe que chez ce joueur (id négatif). `data` reste lu à chaque image : la changer guide la
-- balle.
Balls.show = onFired
Balls.remove = remove

function Balls.start()
	local newFolder = Instance.new("Folder")
	newFolder.Name = "Balls"
	newFolder.Parent = workspace
	folder = newFolder

	Net.onClient("BallFired", onFired)
	Net.onClient("BallPopped", function(id: number, position: Vector3)
		local ball = shown[id]
		local at = if ball then ball.part.Position else position -- là où on la voit : avec du ping, elle est plus loin
		local wait = if ball then AuraStormFx.catch(ball.part, at) else nil
		if ball and wait then
			ball.still = true
			task.delay(wait, remove, id, at)
		else
			if ball then
				Sounds.burst("BallPop")
			end
			remove(id, position)
		end
	end)
	-- Bonus Œil de lynx : un canon me vise, avant que tout le monde le voie s'allumer. Lueur sur sa bouche jusqu'au tir.
	Net.onClient("CannonWarning", function(muzzle: Vector3, color: Color3)
		local glow = Instance.new("Part")
		glow.Name = "LynxWarning"
		glow.Shape = Enum.PartType.Ball
		glow.Size = Vector3.one * 4
		glow.Material = Enum.Material.Neon
		glow.Color = color
		glow.Transparency = 0.3
		glow.Anchored = true
		glow.CanCollide = false
		glow.CanTouch = false
		glow.CanQuery = false
		glow.Position = muzzle
		glow.Parent = folder
		Debris:AddItem(glow, Config.Balls.LynxTime + Config.Balls.WarningTime)
	end)
	ReplicatedStorage:GetAttributeChangedSignal("Phase"):Connect(function()
		if ReplicatedStorage:GetAttribute("Phase") ~= "Wave" then
			if next(shown) then
				Sounds.play("BallsClear")
			end
			for id, ball in shown do
				remove(id, ball.part.Position)
			end
		end
	end)
	RunService.RenderStepped:Connect(update)
end

return Balls
