--!strict
-- Aperçu d'un cosmétique dans une fenêtre du hub (boutique, vestiaire). Les particules ne se dessinent pas dans une
-- ViewportFrame : la fenêtre a donc un trou, et la caméra du jeu, fixe, y cadre un sosie du personnage qui rejoue l'objet
-- (Controllers/CosmeticDemo). Le bouton FULL VIEW cache tous les menus et le montre en plein écran. Glisser fait tourner
-- la scène, jamais la caméra (une caméra qui tourne donnait le tournis).
-- - surround(window, hole, radius) : fond de la fenêtre et jeu assombri tout autour du trou.
-- - new(stage) : `stage` est le bouton invisible posé sur le trou ; start() quand la fenêtre s'ouvre, stop() ensuite ;
--   show(catégorie, id) choisit l'objet montré (nil : seulement les objets équipés).
-- Pas de init/start : une boîte à outils pour les écrans (Shop, Profile). ScreenGui en ZIndexBehavior.Global.

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Cartoon = require(script.Parent.Cartoon)
local CosmeticDemo = require(script.Parent.CosmeticDemo)
local Texts = require(ReplicatedStorage.Shared.Texts)

local CharacterStage = {}

local FULL_FOV = 40 -- plein écran : caméra plus loin, sinon un dash tourné vers elle lui passerait au travers
local TURN = 0.015 -- radians par pixel glissé

export type Stage = { start: () -> (), stop: () -> (), show: (category: string?, id: string?) -> () }

-- `hole` : le trou, en parts de la fenêtre. Renvoie le cadre qui contient le fond (à cacher ou détruire d'un coup).
function CharacterStage.surround(window: GuiObject, hole: Rect, radius: number): Frame
	local group = Instance.new("Frame")
	group.Name = "Surround"
	group.BackgroundTransparency = 1
	group.Size = UDim2.fromScale(1, 1)
	group.ZIndex = 0
	group.Parent = window
	local function box(name: string, from: UDim2, to: UDim2, zindex: number): Frame
		local f = Instance.new("Frame")
		f.Name = name
		f.BorderSizePixel = 0
		f.Position = from
		f.Size = to - from
		f.ZIndex = zindex
		f.Parent = group
		return f
	end
	local x0, x1, y0, y1 = hole.Min.X, hole.Max.X, hole.Min.Y, hole.Max.Y

	-- Fond opaque en 4 morceaux qui se chevauchent autour du trou ; leurs coins arrondis intérieurs (chevauchement de
	-- 2 rayons) sont cachés par le morceau voisin, seuls les 4 coins extérieurs restent arrondis.
	local function piece(name: string, from: UDim2, to: UDim2)
		local p = box(name, from, to, 0)
		p.BackgroundColor3 = Cartoon.WINDOW[1]:Lerp(Cartoon.WINDOW[2], 0.5)
		Cartoon.corner(p, UDim.new(0, radius))
	end
	piece("BackTop", UDim2.fromScale(0, 0), UDim2.fromScale(1, y0))
	piece("BackLeft", UDim2.new(0, 0, y0, -2 * radius), UDim2.fromScale(x0, 1))
	piece("BackRight", UDim2.new(x1, 0, y0, -2 * radius), UDim2.new(1, 0, y1, 2 * radius))
	piece("BackBottom", UDim2.new(x0, -2 * radius, y1, 0), UDim2.fromScale(1, 1))

	-- Assombrit le jeu tout autour du trou, jamais dedans : le personnage garde ses vraies couleurs.
	local far = 4000 -- pixels : dépasse l'écran de tous les côtés
	local gui = window:FindFirstAncestorOfClass("ScreenGui")
	if gui then
		gui.ClipToDeviceSafeArea = false -- sinon les bandes à côté de l'encoche du téléphone restent claires
	end
	local function dim(from: UDim2, to: UDim2)
		local d = box("Dim", from, to, -1)
		d.BackgroundColor3 = Color3.fromHex("0b0820")
		d.BackgroundTransparency = 0.45
	end
	dim(UDim2.fromOffset(-far, -far), UDim2.new(x0, 0, 1, far)) -- gauche
	dim(UDim2.new(x1, 0, 0, -far), UDim2.new(1, far, 1, far)) -- droite
	dim(UDim2.new(x0, 0, 0, -far), UDim2.fromScale(x1, y0)) -- dessus
	dim(UDim2.fromScale(x0, y1), UDim2.new(x1, 0, 1, far)) -- dessous
	return group
end

function CharacterStage.new(stage: GuiObject): Stage
	local connections: { RBXScriptConnection } = {}
	local demo: CosmeticDemo.Demo? = nil
	local drag: InputObject? = nil -- doigt ou clic qui fait tourner la scène
	local dragX = 0 -- dernière position du pointeur (InputObject.Delta reste à 0 tant que la souris est libre)
	local full: ScreenGui? = nil -- plein écran ouvert
	local area = stage -- où se montre le sosie : le trou, ou tout l'écran
	local hidden: { ScreenGui } = {} -- menus cachés par le plein écran
	local before = CFrame.identity -- vue du joueur, rendue à la fermeture
	local fov = 70 -- champ de vision du joueur, rendu en quittant le plein écran

	-- Un seul doigt ou le bouton gauche ; le relâcher n'importe où arrête.
	local function grab(input: InputObject)
		local kind = input.UserInputType
		if not drag and (kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch) then
			drag = input
			dragX = input.Position.X
		end
	end

	local viewButton = Cartoon.button(stage, "View", Texts.StageView, Cartoon.BLUE, 18)
	viewButton.AnchorPoint = Vector2.new(1, 0)
	viewButton.Position = UDim2.fromScale(0.97, 0.03)
	viewButton.Size = UDim2.fromScale(0.46, 0.14)

	local function leaveFull()
		if not full then
			return
		end
		local selecting = GuiService.SelectedObject ~= nil -- manette ; lu avant de détruire le bouton choisi
		ContextActionService:UnbindAction("StageBack")
		full:Destroy()
		full = nil
		area = stage
		drag = nil
		for _, gui in hidden do
			gui.Enabled = true
		end
		table.clear(hidden)
		workspace.CurrentCamera.FieldOfView = fov
		if selecting then
			GuiService.SelectedObject = viewButton
		end
	end

	local function enterFull()
		local playerGui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
		if full or not (demo and playerGui) then
			return
		end
		local selecting = GuiService.SelectedObject ~= nil -- manette
		for _, gui in playerGui:GetChildren() do
			if gui:IsA("ScreenGui") and gui.Enabled then
				gui.Enabled = false
				table.insert(hidden, gui)
			end
		end
		local gui = Instance.new("ScreenGui")
		gui.Name = "StageView"
		gui.ResetOnSpawn = false
		gui.IgnoreGuiInset = true
		gui.DisplayOrder = 20
		local screen = Instance.new("TextButton")
		screen.Name = "Drag"
		screen.Text = ""
		screen.AutoButtonColor = false
		screen.Selectable = false
		screen.BackgroundTransparency = 1
		screen.Size = UDim2.fromScale(1, 1)
		screen.InputBegan:Connect(grab)
		screen.Parent = gui
		local hint = Cartoon.label(gui, "Hint", Texts.ShopDrag, 22)
		hint.AnchorPoint = Vector2.new(0.5, 1)
		hint.Position = UDim2.fromScale(0.5, 0.84)
		hint.Size = UDim2.fromScale(0.4, 0.05)
		local back = Cartoon.button(gui, "Back", Texts.StageBack, Cartoon.RED, 28)
		back.AnchorPoint = Vector2.new(0.5, 1)
		back.Position = UDim2.fromScale(0.5, 0.95)
		back.Size = UDim2.fromScale(0.18, 0.09)
		back.Modal = true -- souris libre, comme dans les menus
		back.Activated:Connect(leaveFull)
		gui.Parent = playerGui
		full, area, drag = gui, screen, nil
		if selecting then
			GuiService.SelectedObject = back
		end
		workspace.CurrentCamera.FieldOfView = FULL_FOV
		-- B à la manette : quitte le plein écran, pas le menu (au-dessus de Controllers/Freeze).
		ContextActionService:BindActionAtPriority("StageBack", function(_, state)
			if state == Enum.UserInputState.Begin then
				task.defer(leaveFull)
			end
			return Enum.ContextActionResult.Sink
		end, false, Enum.ContextActionPriority.High.Value + 2, Enum.KeyCode.ButtonB)
	end
	viewButton.Activated:Connect(enterFull)

	local function start()
		local cam = workspace.CurrentCamera
		if not cam or demo then
			return
		end
		local made = CosmeticDemo.new()
		if not made then
			return
		end
		demo = made
		fov, before = cam.FieldOfView, cam.CFrame
		cam.CameraType = Enum.CameraType.Scriptable
		table.insert(
			connections,
			RunService.RenderStepped:Connect(function()
				local frame = made.frame()
				local target = made.center + Vector3.new(0, frame.Up, 0)
				local size = area.AbsoluteSize
				local holeHeight = math.max(size.Y, 1)
				-- Distance pour que toute la démonstration tienne dans le trou, en largeur comme en hauteur.
				local height = math.max(frame.Height, frame.Width * holeHeight / math.max(size.X, 1))
				local distance = height
					* cam.ViewportSize.Y
					/ (holeHeight * 2 * math.tan(math.rad(cam.FieldOfView) / 2))
				cam.CFrame = CFrame.lookAt(target + Vector3.new(0, 0.08, 1) * distance, target)
				local center = area.AbsolutePosition + size / 2
				local ray = cam:ScreenPointToRay(center.X, center.Y)
				-- Distance mesurée droit devant la caméra : le trou est sur le côté, le rayon qui y mène est plus long.
				local along = ray.Direction / ray.Direction:Dot(cam.CFrame.LookVector)
				cam.CFrame = cam.CFrame.Rotation + (target - along * distance)
			end)
		)
		table.insert(connections, stage.InputBegan:Connect(grab))
		table.insert(
			connections,
			UserInputService.InputChanged:Connect(function(input: InputObject)
				local held = drag
				if not held then
					return
				end
				local follows = if held.UserInputType == Enum.UserInputType.Touch
					then input == held
					else input.UserInputType == Enum.UserInputType.MouseMovement
				if follows then
					made.turn((input.Position.X - dragX) * TURN)
					dragX = input.Position.X
				end
			end)
		)
		table.insert(
			connections,
			UserInputService.InputEnded:Connect(function(input: InputObject)
				if input == drag or input.UserInputType == Enum.UserInputType.MouseButton1 then
					drag = nil
				end
			end)
		)
	end

	local function stop()
		local current = demo
		if not current then
			return
		end
		leaveFull()
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
		drag = nil
		demo = nil
		current.destroy()
		local cam = workspace.CurrentCamera
		if cam then
			cam.CFrame = before
			cam.CameraType = Enum.CameraType.Custom
		end
	end

	local function show(category: string?, id: string?)
		if demo then
			demo.show(category, id)
		end
	end

	return { start = start, stop = stop, show = show }
end

return CharacterStage
