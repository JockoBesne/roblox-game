--!strict
-- Trophée caché Treasure Hunter (#209) : en arène libre, pose l'objet caché de l'arène (assets/TreasureHunter, attribut
-- Arena) tant que le joueur ne l'a pas trouvé. Un clic ou un doigt dessus, même de loin, le ramasse ; Systems/Treasure le
-- note, et l'objet s'envole. Aucun indice à l'écran.
-- Manette : pas de ramassage (aucun pointeur en arène libre).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Announcer = require(script.Parent.Announcer)
local Ballistics = require(ReplicatedStorage.Shared.Util.Ballistics)
local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Sounds = require(script.Parent.Sounds)
local Texts = require(ReplicatedStorage.Shared.Texts)

local REACH = 600 -- studs
local MOUSE, FINGER = 1.5, 4 -- studs : marge autour de l'objet, vu de loin
local FLY = 0.7 -- s

local Treasure = { Place = "Match" } -- partie seulement (Shared/Bootstrap)

local function template(theme: string): Model?
	for _, model in ReplicatedStorage.Assets.TreasureHunter:GetChildren() do
		if model:IsA("Model") and model:GetAttribute("Arena") == theme then
			return model
		end
	end
	return nil
end

-- L'objet monte en tournant et rapetisse.
local function fly(model: Model)
	local from = model:GetPivot()
	local time = 0
	while time < FLY do
		time += RunService.RenderStepped:Wait()
		local t = math.min(time / FLY, 1)
		model:ScaleTo(1 - 0.95 * t * t)
		model:PivotTo(from * CFrame.new(0, 5 * t, 0) * CFrame.Angles(0, t * 9, 0))
	end
	model:Destroy()
end

function Treasure.start()
	local player = Players.LocalPlayer
	local hidden: Model? = nil

	local function refresh()
		local here = player:GetAttribute("TreasureHere")
		if here == true and hidden then
			local found = hidden
			hidden = nil
			Sounds.play("ChestCard")
			Announcer.show(
				string.format(Texts.Training.Treasure, player:GetAttribute("Treasures"), #Config.Arena.Order)
			)
			fly(found)
		elseif here == false and not hidden and ReplicatedStorage:GetAttribute("Phase") == "Free" then
			local source = template(Config.Arena.Order[ReplicatedStorage:GetAttribute("Arena") :: number])
			local arena = workspace:WaitForChild("Arena", 30)
			if not (source and arena and arena:WaitForChild("Floor", 30)) or hidden then
				return
			end
			local model = source:Clone()
			for _, part in model:GetDescendants() do
				if part:IsA("BasePart") then
					part.CanQuery = true
				end
			end
			model:PivotTo(model:GetPivot() + Ballistics.arena()) -- rangé à sa place pour une arène centrée en (0, 0, 0)
			model.Parent = workspace
			hidden = model
		end
	end

	-- Le rayon ne voit que l'objet : le muret invisible (FieldBarrier) l'arrêterait.
	UserInputService.InputBegan:Connect(function(input, processed)
		local kind = input.UserInputType
		local camera = workspace.CurrentCamera
		if processed or not (hidden and camera) then
			return
		end
		if kind ~= Enum.UserInputType.MouseButton1 and kind ~= Enum.UserInputType.Touch then
			return
		end
		local ray = camera:ScreenPointToRay(input.Position.X, input.Position.Y)
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { hidden }
		local width = if kind == Enum.UserInputType.Touch then FINGER else MOUSE
		if workspace:Spherecast(ray.Origin, width, ray.Direction * REACH, params) then
			Net.fireServer("FindTreasure")
		end
	end)

	player:GetAttributeChangedSignal("TreasureHere"):Connect(refresh)
	ReplicatedStorage:GetAttributeChangedSignal("Phase"):Connect(refresh)
	refresh()
end

return Treasure
