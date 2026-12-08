--!strict
-- Affiche les balles envoyées par le serveur (BallFired) : même trajectoire que le serveur (Shared.Util.Ballistics),
-- à partir de l'heure de tir. Affichage seulement : c'est le serveur qui décide des touches.
-- - BallPopped : la balle a touché un joueur, elle éclate.
-- - Sortie de l'arène : la balle disparaît (même règle que le serveur).
-- - Fin de vague : toutes les balles éclatent.
-- Modèles : ReplicatedStorage.Assets.BallNormal / BallRolling / BallBurst (issue #25), sinon sphères colorées.

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Ballistics = require(ReplicatedStorage.Shared.Util.Ballistics)
local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Types = require(ReplicatedStorage.Shared.Types)

type Shown = { part: BasePart, data: Types.BallFired, center: Vector3, radius: number }

local Balls = {}

local shown: { [number]: Shown } = {}
local folder: Folder? = nil

local function asset(name: string): Instance?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	return assets and assets:FindFirstChild(name)
end

local function makePart(kind: Types.BallKind): BasePart
	local template = asset("Ball" .. kind)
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
	local template = asset("BallBurst")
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

local function remove(id: number, explode: boolean)
	local ball = shown[id]
	if not ball then
		return
	end
	shown[id] = nil
	if explode then
		burst(ball.part.Position)
	end
	ball.part:Destroy()
end

local function onFired(data: Types.BallFired)
	local part = makePart(data.kind)
	local center, radius = Ballistics.arena()
	part.Position = data.origin
	part.Parent = folder
	shown[data.id] = { part = part, data = data, center = center, radius = radius }
end

local function update()
	local now = workspace:GetServerTimeNow()
	for id, ball in shown do
		local d = ball.data
		local position = Ballistics.position(d.origin, d.direction, d.speed, d.firedAt, now)
		if Ballistics.isOut(position, d.direction, ball.center, ball.radius) then
			remove(id, false)
		else
			ball.part.Position = position
		end
	end
end

function Balls.start()
	local newFolder = Instance.new("Folder")
	newFolder.Name = "Balls"
	newFolder.Parent = workspace
	folder = newFolder

	Net.onClient("BallFired", onFired)
	Net.onClient("BallPopped", function(id: number)
		remove(id, true)
	end)
	ReplicatedStorage:GetAttributeChangedSignal("Phase"):Connect(function()
		if ReplicatedStorage:GetAttribute("Phase") ~= "Wave" then
			for id in shown do
				remove(id, true)
			end
		end
	end)
	RunService.RenderStepped:Connect(update)
end

return Balls
