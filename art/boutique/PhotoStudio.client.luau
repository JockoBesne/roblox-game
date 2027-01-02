-- Studio photo : montre chaque objet, et écrit en haut à gauche (carrés noir/blanc) son numéro et celui de l'image.
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local player = game.Players.LocalPlayer
local controllers = player.PlayerScripts:WaitForChild("Client"):WaitForChild("Controllers")
local Demo = require(controllers.CosmeticDemo)
local Catalog = require(RS.Shared.Catalog)
local SHOT = { -- rate : images par seconde, wait : début de la prise après le choix, n : images
	Auras = { h = 9.5, up = 0.6, rate = 10, n = 32, wait = 3.5 },
	Trails = { h = 10.5, up = 0.4, fx = 0.45, fy = 0, rate = 30, n = 24, wait = 0 },
	Figures = { h = 12, up = 1.2, fx = 0.8, fy = 0.6, rate = 21, n = 24, wait = 0 },
	Emotes = { h = 10.5, up = 0.9, rate = 8, n = 26, wait = 1.2 },
}
while not (player.Character and player.Character:GetAttribute("Pret")) do task.wait(0.2) end
task.wait(3)
local gui = Instance.new("ScreenGui")
gui.Name, gui.IgnoreGuiInset, gui.DisplayOrder, gui.ResetOnSpawn = "PhotoStudio", true, 1000, false
gui.ScreenInsets = Enum.ScreenInsets.None
gui.Parent = player.PlayerGui
local function square(x, y, ax, ay, color)
	local f = Instance.new("Frame")
	f.BorderSizePixel, f.Size, f.BackgroundColor3 = 0, UDim2.fromOffset(12, 12), color
	f.AnchorPoint, f.Position, f.Parent = Vector2.new(ax, ay), UDim2.new(ax, x, ay, y), gui
	return f
end
local M = Color3.fromRGB(255, 0, 255)
square(0, 0, 0, 0, M) square(0, 0, 1, 1, M)
local bits = {}
for i = 1, 14 do bits[i] = square(12 * i, 0, 0, 0, Color3.new()) end
local function write(index, frame) -- 7 bits d'objet, 6 bits d'image, 1 bit « bon à prendre »
	local v = if index then index * 128 + frame * 2 + 1 else 0
	for i = 1, 14 do bits[i].BackgroundColor3 = if bit32.extract(v, i - 1) == 1 then Color3.new(1, 1, 1) else Color3.new() end
end
for _, g in player.PlayerGui:GetChildren() do if g:IsA("ScreenGui") and g ~= gui then g.Enabled = false end end
game:GetService("StarterGui"):SetCoreGuiEnabled(Enum.CoreGuiType.All, false)
player:SetAttribute("Equipped", nil)
local demo = Demo.new()
local cam = workspace.CurrentCamera
cam.CameraType, cam.FieldOfView = Enum.CameraType.Scriptable, 30
local shot = SHOT.Auras
RunService.RenderStepped:Connect(function()
	local at = workspace.CosmeticDemo:GetPivot().Position - demo.center
	local target = demo.center + Vector3.new(at.X * (shot.fx or 0), shot.up + at.Y * (shot.fy or 0), 0)
	cam.CameraType = Enum.CameraType.Scriptable
	cam.FieldOfView = 30
	for _, g in player.PlayerGui:GetChildren() do if g:IsA("ScreenGui") and g ~= gui then g.Enabled = false end end
	cam.CFrame = CFrame.lookAt(target + Vector3.new(0, 0.08, 1) * (shot.h / 2 / math.tan(math.rad(15))), target)
end)
local copy = workspace:WaitForChild("CosmeticDemo")
local function film(id)
	local index = 0
	for i, item in Catalog.all do if item.id == id then index = i end end
	local item = Catalog.byId[id]
	shot = SHOT[item.category]
	local late = ({ PowerUp = 2.4, VillainArc = 3, CleanCut = 2.4, AuraFarmer = 2.2 })[id]
	if late then shot = table.clone(shot) shot.wait = late end
	if id == "CleanCut" then shot.h, shot.up = 17, 2.6 end
	demo.show(item.category, id)
	if shot.wait > 0 then
		task.wait(shot.wait)
	else -- départ du geste : le premier déplacement vers la droite
		local x0 = copy:GetPivot().X
		task.wait(1.2)
		local limit = os.clock() + 8
		repeat x0 = copy:GetPivot().X RunService.Heartbeat:Wait() until (x0 < -1 and copy:GetPivot().X > x0 + 0.02) or os.clock() > limit
	end
	local t0 = os.clock()
	while true do
		local f = math.floor((os.clock() - t0) * shot.rate)
		if f >= shot.n then break end
		write(index, f)
		RunService.RenderStepped:Wait()
	end
	write(nil)
end
workspace:SetAttribute("Studio", "pret")
workspace:GetAttributeChangedSignal("Film"):Connect(function()
	workspace:SetAttribute("Studio", "tourne")
	task.wait(8) -- le temps de lancer film.py
	for id in string.gmatch(workspace:GetAttribute("Film"), "%w+") do film(id) end
	workspace:SetAttribute("Studio", "fini")
end)
