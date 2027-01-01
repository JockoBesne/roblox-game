--!strict
-- Hub : parcours du ciel (Workspace.Hub.SkyTrial, carte : blender/parcours_ciel.luau). Absent de la carte : ignoré.
-- Une chute ramène sur la place : FALL studs sous son dernier appui sur le parcours, le joueur tombe ; il a WAIT secondes
-- pour se rattraper (se poser sur un objet, ou remonter d'un geste), sinon il est ramené. Retombé sur un toit : ramené.
-- Tombé dans le vide depuis la place : ramené aussi (attribut Bottom).
-- Le coffre du sommet : Controllers/SkyChest.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local SkyTrial = { Place = "Hub" } -- hub seulement (Shared/Bootstrap)

local FALL = 8 -- studs
local WAIT = 1 -- seconde de vraie chute, sans se rattraper
local SPEED = 10 -- studs par seconde : descendre moins vite (dash, saut), ce n'est pas tomber
local ROOF = 10 -- studs : se poser plus haut que ça hors du parcours, c'est être sur un toit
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
	local lostAt: number? = nil -- début de la chute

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
		local lost = climbing and height < support - FALL
		if humanoid.FloorMaterial ~= Enum.Material.Air then
			local feet = root.CFrame * CFrame.new(0, -3.2, 0)
			local onStep = #Workspace:GetPartBoundsInBox(feet, Vector3.new(4, 3, 4), objects) > 0
			if lost and not onStep and height > ROOF then
				toSpawn(character, root)
				return
			end
			support, climbing, lostAt = height, onStep or height > HIGH, nil
		elseif lost and root.AssemblyLinearVelocity.Y < -SPEED then
			local since = lostAt or os.clock()
			lostAt = since
			if os.clock() - since > WAIT then
				toSpawn(character, root)
			end
		elseif lost then
			lostAt = nil
		elseif height < bottom then
			toSpawn(character, root)
		end
	end)
end

return SkyTrial
