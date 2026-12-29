--!strict
-- Côté joueur du menu admin (Systems/Admin). Affichage seulement, le serveur décide de tout.
-- - Chez tout le monde : les effets et messages lancés par un admin (remote AdminShow), et l'admin invisible (attribut
--   AdminHidden).
-- - Chez un admin seulement : le menu, un module que le serveur dépose dans son PlayerGui (src/server/AdminMenu). Les
--   autres joueurs ne le reçoivent jamais.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Announcer = require(script.Parent.Announcer)
local Cartoon = require(script.Parent.Cartoon)
local Net = require(ReplicatedStorage.Shared.Net)
local PhoenixFx = require(script.Parent.PhoenixFx)
local Place = require(ReplicatedStorage.Shared.Place)

local MESSAGE_TIME = 6 -- secondes à l'écran
local HIDE_EVERY = 0.2 -- secondes entre deux passages : aura ou accessoire arrivé après coup

local Admin = {}

-- Gerbe de fête (Assets.Celebrations), une au hasard, au-dessus de l'admin.
local function party(at: Vector3)
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local folder = assets and assets:FindFirstChild("Celebrations")
	local all = if folder then folder:GetChildren() else {}
	local template = all[math.random(math.max(#all, 1))]
	if not (template and template:IsA("Attachment")) then
		return
	end
	local spray = template:Clone()
	spray.CFrame = CFrame.new(at + Vector3.new(0, 3, 0))
	spray.Parent = workspace.Terrain
	for _, emitter in spray:GetChildren() do
		local count = emitter:GetAttribute("EmitCount")
		if emitter:IsA("ParticleEmitter") and typeof(count) == "number" then
			emitter:Emit(count)
		end
	end
	Debris:AddItem(spray, 4)
end

local function onShow(kind: string, value: any)
	if kind == "message" then
		Announcer.show(value, MESSAGE_TIME, Cartoon.VIOLET)
	elseif kind == "party" then
		party(value)
	elseif kind == "phoenix" and value and value.Character then
		PhoenixFx.play(value.Character, workspace:GetServerTimeNow() + 3)
	end
end

-- Interfaces éteintes par l'invisibilité : seules celles-là se rallument.
local dimmed: { [Instance]: true } = setmetatable({}, { __mode = "k" }) :: any

local function paint(character: Model, hidden: boolean)
	local amount = if hidden then 1 else 0
	for _, item in character:GetDescendants() do
		if
			item:IsA("BasePart")
			or item:IsA("Decal")
			or item:IsA("ParticleEmitter")
			or item:IsA("Beam")
			or item:IsA("Trail")
		then
			(item :: any).LocalTransparencyModifier = amount
		elseif item:IsA("BillboardGui") or item:IsA("Highlight") then
			local gui = item :: any
			if hidden and gui.Enabled then
				dimmed[item] = true
				gui.Enabled = false
			elseif not hidden and dimmed[item] then
				dimmed[item] = nil
				gui.Enabled = true
			end
		elseif item:IsA("Humanoid") then
			item.DisplayDistanceType = if hidden
				then Enum.HumanoidDisplayDistanceType.None
				else Enum.HumanoidDisplayDistanceType.Viewer
		end
	end
end

-- L'admin invisible disparaît chez tout le monde, chez lui compris.
local function hideAdmins()
	local hidden: { [Player]: true } = {}
	while true do
		for _, player in Players:GetPlayers() do
			local character = player.Character
			if player:GetAttribute("AdminHidden") == true then
				hidden[player] = true
				if character then
					paint(character, true)
				end
			elseif hidden[player] then
				hidden[player] = nil
				if character then
					paint(character, false)
				end
			end
		end
		task.wait(HIDE_EVERY)
	end
end

function Admin.start()
	Net.onClient("AdminShow", onShow)
	task.spawn(hideAdmins)

	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local opened = false
	local function open(module: Instance)
		if module.Name == "AdminMenu" and module:IsA("ModuleScript") and not opened then
			opened = true
			(require :: any)(module)({
				Cartoon = Cartoon,
				parent = playerGui,
				match = Place == "Match",
				ask = function(name: string, value: any)
					Net.fireServer("Admin", name, value)
				end,
			})
		end
	end
	playerGui.ChildAdded:Connect(open)
	for _, child in playerGui:GetChildren() do
		open(child)
	end
end

return Admin
