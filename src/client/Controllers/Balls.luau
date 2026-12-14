--!strict
-- Affiche les balles envoyées par le serveur (BallFired) : même trajectoire que le serveur (Shared.Util.Ballistics),
-- à partir de l'heure de tir. Affichage seulement : c'est le serveur qui décide des touches.
-- - BallPopped : la balle a touché un joueur, elle éclate.
-- - Bord de l'arène (expiresAt, calculé par le serveur) : la balle disparaît.
-- - Fin de vague : toutes les balles éclatent.
-- Modèles : ceux de l'arène en cours (Shared.Util.BallAssets, contrat de #26), sinon sphères colorées.
-- La roulante tourne sur elle-même dans le sens de la course (on voit ses rainures).

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BallAssets = require(ReplicatedStorage.Shared.Util.BallAssets)
local Ballistics = require(ReplicatedStorage.Shared.Util.Ballistics)
local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Types = require(ReplicatedStorage.Shared.Types)

type Shown = { part: BasePart, data: Types.BallFired, spin: CFrame? }

local Balls = { Place = "Match" } -- partie seulement (Shared/Bootstrap)

local shown: { [number]: Shown } = {}
local folder: Folder? = nil

local function makePart(kind: Types.BallKind): BasePart
	local template = BallAssets.find("Ball" .. kind)
	local part: BasePart
	if template and template:IsA("BasePart") then
		part = template:Clone()
	else
		local sphere = Instance.new("Part")
		sphere.Shape = Enum.PartType.Ball
		sphere.Size = Vector3.one * Config.Balls.Radius * 2
		sphere.Color = Config.Balls.Colors[kind]
		sphere.Material = Enum.Material.SmoothPlastic
		part = sphere
	end
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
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
	ball.part:Destroy()
end

local function onFired(data: Types.BallFired)
	local part = makePart(data.kind)
	-- Rangée avant d'être placée : hors du Workspace la soudure dort et la 2e couleur resterait en arrière.
	-- CFrame et non Position : une pièce soudée à la balle (sa 2e couleur) ne suit qu'un changement de CFrame.
	part.Parent = folder
	part.CFrame = part.CFrame.Rotation + data.origin
	-- Roulante : orientation de départ du modèle, gardée pour y ajouter la rotation.
	shown[data.id] = { part = part, data = data, spin = if data.kind == "Rolling" then part.CFrame.Rotation else nil }
end

local function update()
	local now = workspace:GetServerTimeNow()
	for id, ball in shown do
		local d = ball.data
		if now >= d.expiresAt then
			remove(id, nil)
		else
			local position = Ballistics.position(d.origin, d.direction, d.speed, d.firedAt, now, d.floorY)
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

function Balls.start()
	local newFolder = Instance.new("Folder")
	newFolder.Name = "Balls"
	newFolder.Parent = workspace
	folder = newFolder

	Net.onClient("BallFired", onFired)
	Net.onClient("BallPopped", function(id: number, position: Vector3)
		remove(id, position)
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
			for id, ball in shown do
				remove(id, ball.part.Position)
			end
		end
	end)
	RunService.RenderStepped:Connect(update)
end

return Balls
