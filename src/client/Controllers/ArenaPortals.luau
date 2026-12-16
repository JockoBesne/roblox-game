--!strict
-- Hub : les portails d'arène montrent la progression (attribut BestArena, écrit par Systems/PlayerData).
-- Workspace.Hub.ArenaPortals.<Thème>, dans l'ordre de Config.Arena.Order. Arène n° i atteinte ⇔ BestArena >= i (la 1re, celle du départ, est toujours ouverte).
-- Enfant « Lit » : ParticleEmitter, Light, Beam, SurfaceGui (Enabled) allumés si atteinte.
-- Enfant « Locked » : pièces et décals (Transparency 0 verrouillé, 1 ouvert), SurfaceGui (Enabled) si verrouillée.
-- Un portail ou un enfant absent de la carte est ignoré.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)

local ArenaPortals = { Place = "Hub" } -- hub seulement (Shared/Bootstrap)

local function setLit(root: Instance, on: boolean)
	for _, d in root:GetDescendants() do
		if d:IsA("ParticleEmitter") or d:IsA("Light") or d:IsA("Beam") or d:IsA("SurfaceGui") then
			(d :: any).Enabled = on
		end
	end
end

local function setLocked(root: Instance, locked: boolean)
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") or d:IsA("Decal") or d:IsA("Texture") then
			(d :: any).Transparency = if locked then 0 else 1
		elseif d:IsA("SurfaceGui") then
			(d :: any).Enabled = locked
		end
	end
end

function ArenaPortals.start()
	task.spawn(function()
		local player = Players.LocalPlayer
		local hub = Workspace:WaitForChild("Hub", 30)
		local portals = hub and hub:WaitForChild("ArenaPortals", 30)
		if not portals then
			return -- carte du hub sans portails (copie locale incomplète)
		end
		local pending = false

		local function refresh()
			pending = false
			local best = player:GetAttribute("BestArena")
			for i, theme in Config.Arena.Order do
				local portal = portals:FindFirstChild(theme)
				if portal then
					-- La 1re arène est celle du départ : toujours ouverte.
					local reached = i == 1 or (typeof(best) == "number" and best >= i)
					local lit, locked = portal:FindFirstChild("Lit"), portal:FindFirstChild("Locked")
					if lit then
						setLit(lit, reached)
					end
					if locked then
						setLocked(locked, not reached)
					end
				end
			end
		end

		player:GetAttributeChangedSignal("BestArena"):Connect(refresh)
		-- Pièces ajoutées après coup (streaming, ou graphiste en direct) : une seule mise à jour par image.
		portals.DescendantAdded:Connect(function()
			if not pending then
				pending = true
				task.defer(refresh)
			end
		end)
		refresh()
	end)
end

return ArenaPortals
