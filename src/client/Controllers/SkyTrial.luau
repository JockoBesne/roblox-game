--!strict
-- Hub : parcours du ciel (Workspace.Hub.SkyTrial, carte : blender/parcours_ciel.luau). Absent de la carte : ignoré.
-- Une chute ramène toujours sur la place : dès qu'on passe FALL studs sous son dernier appui, les objets ne portent plus
-- (chez ce joueur seulement), jusqu'à ce qu'il se pose. Tombé dans le vide ou sur un toit, il est ramené au point d'arrivée.

-- Essais : avec l'attribut Checkpoints sur SkyTrial (éteint par défaut), une chute ramène au dernier objet touché.
-- Le coffre du sommet : Controllers/SkyChest.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local SkyTrial = { Place = "Hub" } -- hub seulement (Shared/Bootstrap)

local FALL = 8 -- studs
local ROOF = 10 -- studs : atterrir plus haut que ça après une chute du parcours, c'est être sur un toit
local HIGH = 45 -- studs : au-dessus de la boutique et de la colonne de l'Inferno, on est forcément sur le parcours

local player = Players.LocalPlayer

-- Objet du parcours sous les pieds, s'il y en a un.
local function stepUnder(root: BasePart, steps: Instance): Instance?
	for _, part in Workspace:GetPartBoundsInBox(root.CFrame * CFrame.new(0, -3.2, 0), Vector3.new(3, 2, 3)) do
		if part.Parent and part.Parent.Parent == steps then
			return part.Parent
		end
	end
	return nil
end

function SkyTrial.start()
	local hub = Workspace:WaitForChild("Hub", 10)
	local trial = hub and hub:WaitForChild("SkyTrial", 10)
	local steps = trial and trial:WaitForChild("Steps", 10)
	if not steps then
		return
	end

	local function toSpawn(character: Model, root: BasePart)
		local spawn = hub:FindFirstChild("Spawn")
		if spawn and spawn:IsA("BasePart") then
			root.AssemblyLinearVelocity = Vector3.zero
			character:PivotTo(spawn.CFrame + Vector3.new(0, 4, 0))
		end
	end

	local bottom = tonumber(trial:GetAttribute("Bottom")) or -100 -- plus bas : le vide
	local support = 0 -- hauteur du dernier appui
	local falling = false
	local checkpoint: Vector3? = nil -- essais seulement
	local function testing(): boolean
		return trial:GetAttribute("Checkpoints") == true
	end
	local function setFalling(on: boolean)
		falling = on
		for _, step in steps:GetDescendants() do
			if step:IsA("BasePart") then
				step.CanCollide = not on
			end
		end
	end

	RunService.Heartbeat:Connect(function()
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not (humanoid and root and root:IsA("BasePart")) then
			return
		end
		if humanoid.FloorMaterial ~= Enum.Material.Air then
			if falling then
				setFalling(false)
				if support > HIGH and root.Position.Y > ROOF then
					toSpawn(character, root)
				end
			end
			support = root.Position.Y
			local step = if testing() then stepUnder(root, steps) else nil
			local out = step and step:GetAttribute("Out")
			if typeof(out) == "Vector3" then
				checkpoint = out
			end
		elseif testing() and checkpoint and root.Position.Y < support - FALL then
			root.AssemblyLinearVelocity = Vector3.zero
			character:PivotTo(CFrame.new(checkpoint + Vector3.new(0, 4, 0)))
			support = checkpoint.Y
		elseif root.Position.Y < bottom then
			toSpawn(character, root)
		elseif not falling and root.Position.Y < support - FALL then
			setFalling(true)
		end
	end)
end

return SkyTrial
