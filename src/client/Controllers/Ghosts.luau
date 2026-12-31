--!strict
-- Copies fantômes d'un personnage (traînée Phantom Step, #160) : silhouettes figées dans la pose du moment, laissées sur
-- le trajet du dash, qui rejoignent le joueur à l'arrivée. Affichage seulement, lancé par Controllers/Cosmetics.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Quality = require(script.Parent.Quality)

-- ForceField n'éclaire que les contours : on voit les balles à travers. Sous 0, il est plus lumineux.
local TRANSPARENCY = -1
local JOIN = 0.16 -- secondes pour rejoindre le joueur
-- Comme Controllers/FigureFx : toujours pour soi, sinon pour quelques joueurs proches à la fois (environ 60 pièces par dash).
local RANGE = 60 -- studs
local MAX_OTHERS = 2

local Ghosts = {}

local others = 0 -- autres joueurs qui ont des copies en ce moment

-- Une copie sur place, dans la pose du moment. Accessoires compris, sauf les vêtements en couches (sans le corps, ils se
-- déforment).
local function leave(character: Model, root: BasePart, color: Color3, holder: Model)
	local ghost = Instance.new("Model")
	ghost.WorldPivot = root.CFrame
	for _, child in character:GetChildren() do
		local part = if child:IsA("Accessory") then child:FindFirstChild("Handle") else child
		if
			not (part and part:IsA("BasePart"))
			or part.Transparency > 0.9
			or part.LocalTransparencyModifier > 0.9 -- caché en première personne
			or part:FindFirstChildWhichIsA("WrapLayer")
		then
			continue
		end
		local copy = part:Clone()
		for _, extra in copy:GetChildren() do
			if not extra:IsA("DataModelMesh") then
				extra:Destroy()
			elseif extra:IsA("SpecialMesh") then
				extra.TextureId = ""
			end
		end
		copy.Anchored, copy.CanCollide, copy.CanTouch, copy.CanQuery, copy.CastShadow = true, false, false, false, false
		if copy:IsA("MeshPart") then
			copy.TextureID = ""
		end
		copy.Material, copy.MaterialVariant, copy.Color = Enum.Material.ForceField, "", color
		copy.Transparency = TRANSPARENCY
		copy.Parent = ghost
	end
	ghost.Parent = holder
end

-- Laisse `count` copies pendant les `duration` secondes du dash, puis les ramène au joueur en les effaçant.
function Ghosts.play(character: Model, root: BasePart, color: Color3, count: number, duration: number)
	local own = character == Players.LocalPlayer.Character
	if not own then
		local camera = workspace.CurrentCamera
		if others >= MAX_OTHERS or not camera or Quality.spares(character) then
			return
		elseif character.Name ~= "CosmeticDemo" and (camera.CFrame.Position - root.Position).Magnitude > RANGE then
			return -- l'aperçu de la boutique, filmé de loin sur un grand écran, garde ses copies
		end
		others += 1
	end
	local holder = Instance.new("Model")
	holder.Name = "Ghosts"
	holder.Parent = workspace
	for i = 0, count - 1 do
		task.delay(duration * i / count, function()
			if root:IsDescendantOf(workspace) then
				leave(character, root, color, holder)
			end
		end)
	end
	task.delay(duration, function()
		local from: { [Model]: CFrame } = {}
		for _, ghost in holder:GetChildren() do
			if ghost:IsA("Model") then
				from[ghost] = ghost:GetPivot()
			end
		end
		local start = os.clock()
		local connection: RBXScriptConnection
		connection = RunService.PreRender:Connect(function()
			local t = (os.clock() - start) / JOIN
			if t >= 1 or not root:IsDescendantOf(workspace) then
				connection:Disconnect()
				holder:Destroy()
				if not own then
					others -= 1
				end
				return
			end
			for ghost, cframe in from do
				ghost:PivotTo(cframe:Lerp(root.CFrame, t * t))
				for _, part in ghost:GetChildren() do
					(part :: BasePart).Transparency = TRANSPARENCY + (1 - TRANSPARENCY) * t * t
				end
			end
		end)
	end)
end

return Ghosts
