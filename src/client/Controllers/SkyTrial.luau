--!strict
-- Hub : parcours du ciel (Workspace.Hub.SkyTrial, carte : blender/parcours_ciel.luau). Absent de la carte : ignoré.
-- Une chute ramène sur la place : FALL studs sous son dernier appui sur le parcours, le saut est perdu (aucun objet
-- n'est aussi bas sous le précédent) ; on le laisse tomber encore WAIT secondes, même s'il se rattrape plus bas.
-- Tombé dans le vide depuis la place : ramené aussi (attribut Bottom).
-- Le coffre du sommet : Controllers/SkyChest.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local SkyTrial = { Place = "Hub" } -- hub seulement (Shared/Bootstrap)

local FALL = 8 -- studs
local WAIT = 0.65 -- secondes : avec le début de la chute, environ une seconde en tout
local HIGH = 45 -- studs : au-dessus de la boutique et de la colonne de l'Inferno, on est forcément sur le parcours

local player = Players.LocalPlayer

function SkyTrial.start()
	local hub = Workspace:WaitForChild("Hub", 10)
	local trial = hub and hub:WaitForChild("SkyTrial", 10)
	local steps = trial and trial:WaitForChild("Steps", 10)
	if not steps then
		return
	end

	local bottom = tonumber(trial:GetAttribute("Bottom")) or -100 -- plus bas : le vide
	local objects = OverlapParams.new()
	objects.FilterType = Enum.RaycastFilterType.Include
	objects.FilterDescendantsInstances = { steps }
	local support = 0 -- hauteur du dernier appui
	local climbing = false -- ce dernier appui est un objet du parcours
	local lostAt: number? = nil -- saut perdu : heure

	local function toSpawn(character: Model, root: BasePart)
		local spawn = hub:FindFirstChild("Spawn")
		if spawn and spawn:IsA("BasePart") then
			climbing, lostAt = false, nil
			root.AssemblyLinearVelocity = Vector3.zero
			character:PivotTo(spawn.CFrame + Vector3.new(0, 4, 0))
		end
	end

	RunService.Heartbeat:Connect(function()
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not (humanoid and root and root:IsA("BasePart")) then
			return
		end
		local height = root.Position.Y
		if lostAt then
			if os.clock() - lostAt > WAIT then
				toSpawn(character, root)
			end
		elseif humanoid.FloorMaterial ~= Enum.Material.Air then
			support = height
			local feet = root.CFrame * CFrame.new(0, -3.2, 0)
			climbing = height > HIGH or #Workspace:GetPartBoundsInBox(feet, Vector3.new(4, 3, 4), objects) > 0
		elseif climbing and height < support - FALL then
			lostAt = os.clock()
		elseif height < bottom then
			toSpawn(character, root)
		end
	end)
end

return SkyTrial
