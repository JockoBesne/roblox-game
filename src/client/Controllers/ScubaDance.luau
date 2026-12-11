--!strict
-- Décor qui danse : César fait le « scuba » dans la loge de l'arène Gladiateur (posé par blender/cesar.luau).
-- Workspace.Arena.Decor.Cesar : pièces ancrées avec l'attribut Dance (Legs, Body, Head, Wave) et pivots en Attachments
-- (Hips, Neck, Elbow). Côté client seulement, rien à valider : on déplace les pièces à chaque image, peu de calculs.
-- Même mouvement que dance() dans blender/cesar.py : il rebondit sur les genoux en se balançant, hoche la tête (sa
-- main lui pince le nez) et ondule son bras tendu.

local RunService = game:GetService("RunService")

local BEAT = math.pi * 2 -- 2 temps par seconde (en radians par seconde, une demi-oscillation par temps)
local DIP = 0.09 -- moitié de la descente du rebond, en studs
local SWAY, NOD, WAVE = math.rad(5), math.rad(6), math.rad(28)

type Dancer = {
	model: Model,
	parts: { BasePart },
	groups: { string },
	bases: { CFrame },
	frame: CFrame,
	hips: Vector3,
	neck: Vector3,
	elbow: Vector3,
}

local ScubaDance = {}

local dancer: Dancer? = nil
local nextLook = 0
local moved: { CFrame } = {}

local function pivot(model: Model, name: string): CFrame?
	local a = model:FindFirstChild(name, true)
	return if a and a:IsA("Attachment") then a.WorldCFrame else nil
end

-- César de l'arène sortie, dans sa pose de repos (telle que le serveur l'a répliquée).
local function find(): Dancer?
	local arena = workspace:FindFirstChild("Arena")
	local decor = arena and arena:FindFirstChild("Decor")
	local model = decor and decor:FindFirstChild("Cesar")
	if not (model and model:IsA("Model")) then
		return nil
	end
	local hips, neck, elbow = pivot(model, "Hips"), pivot(model, "Neck"), pivot(model, "Elbow")
	if not (hips and neck and elbow) then
		return nil
	end
	local found: Dancer = {
		model = model,
		parts = {},
		groups = {},
		bases = {},
		frame = hips,
		hips = hips.Position,
		neck = neck.Position,
		elbow = elbow.Position,
	}
	for _, p in model:GetChildren() do
		local group = p:GetAttribute("Dance")
		if p:IsA("BasePart") and typeof(group) == "string" and group ~= "Legs" then
			table.insert(found.parts, p)
			table.insert(found.groups, group)
			table.insert(found.bases, p.CFrame)
		end
	end
	return if #found.parts > 0 then found else nil
end

local function around(p: Vector3, axis: Vector3, angle: number): CFrame
	return CFrame.new(p) * CFrame.fromAxisAngle(axis, angle) * CFrame.new(-p)
end

local function step()
	local now = os.clock()
	-- Arène rangée ou César parti avec le streaming (modèle Atomic : toutes ses pièces partent ensemble).
	if not (dancer and dancer.model:IsDescendantOf(workspace) and dancer.parts[1].Parent == dancer.model) then
		if dancer then
			-- Pose de repos rendue : si le streaming ramène les mêmes pièces, find() ne repart pas d'une pose déformée.
			for i, p in dancer.parts do
				p.CFrame = dancer.bases[i]
			end
		end
		dancer = nil
		if now < nextLook then
			return
		end
		nextLook = now + 1 -- l'arène change rarement : on la cherche une fois par seconde
		dancer = find()
		table.clear(moved)
	end
	local d = dancer
	if not d then
		return
	end
	local t = now * BEAT
	local f = d.frame
	-- Axes de Blender dans le monde : sa gauche = -XVector, son dos = ZVector, le haut = YVector.
	local sway = SWAY * math.sin(t / 2)
	local body = CFrame.new(f.YVector * (-DIP * (1 - math.cos(t)))) * around(d.hips, f.ZVector, sway)
	local head = body * around(d.neck, -f.XVector, NOD * math.sin(t)) * around(d.neck, f.ZVector, -0.6 * sway)
	local wave = body * around(d.elbow, f.YVector, WAVE * math.sin(t))
	for i, base in d.bases do
		local group = d.groups[i]
		moved[i] = (if group == "Head" then head elseif group == "Wave" then wave else body) * base
	end
	workspace:BulkMoveTo(d.parts, moved, Enum.BulkMoveMode.FireCFrameChanged)
end

function ScubaDance.start()
	RunService.Heartbeat:Connect(step)
end

return ScubaDance
