--!strict
-- Aperçu du vrai personnage dans une fenêtre du hub (boutique, vestiaire). Les particules ne se dessinent pas dans une
-- ViewportFrame : la fenêtre a donc un trou, et la caméra du jeu, fixe derrière le personnage (devant, elle passait
-- dans le décor), le place au centre de ce trou. Glisser dans le trou fait tourner le personnage, jamais la caméra
-- (une caméra qui tourne donnait le tournis).
-- - surround(window, hole, radius) : fond de la fenêtre et jeu assombri tout autour du trou.
-- - new(stage) : `stage` est le bouton invisible posé sur le trou ; start() quand la fenêtre s'ouvre, stop() ensuite.
-- Pas de init/start : une boîte à outils pour les écrans (Shop, Profile). ScreenGui en ZIndexBehavior.Global.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Cartoon = require(script.Parent.Cartoon)

local CharacterStage = {}

local HEIGHT = 14 -- studs visibles dans le trou : le personnage et son aura
local TURN = 0.015 -- radians par pixel glissé

export type Stage = { start: () -> (), stop: () -> () }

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
	local drag: InputObject? = nil -- doigt ou clic qui fait tourner le personnage
	local dragX = 0 -- dernière position du pointeur (InputObject.Delta reste à 0 tant que la souris est libre)

	local function rootPart(): BasePart?
		local character = Players.LocalPlayer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		return if root and root:IsA("BasePart") then root else nil
	end

	local function start()
		local cam = workspace.CurrentCamera
		local root = rootPart()
		if not (cam and root) or #connections > 0 then
			return
		end
		cam.CameraType = Enum.CameraType.Scriptable
		-- Côté d'où regardait la caméra du jeu à l'ouverture.
		local back = -cam.CFrame.LookVector * Vector3.new(1, 0, 1)
		local base = if back.Magnitude > 0.01 then back.Unit else -root.CFrame.LookVector
		table.insert(
			connections,
			RunService.RenderStepped:Connect(function()
				local target = root.Position + Vector3.new(0, 0.4, 0)
				-- Distance pour que HEIGHT studs de haut remplissent le trou.
				local holeHeight = math.max(stage.AbsoluteSize.Y, 1)
				local distance = HEIGHT
					* cam.ViewportSize.Y
					/ (holeHeight * 2 * math.tan(math.rad(cam.FieldOfView) / 2))
				cam.CFrame = CFrame.lookAt(target + base * distance + Vector3.new(0, distance * 0.08, 0), target)
				local center = stage.AbsolutePosition + stage.AbsoluteSize / 2
				local ray = cam:ScreenPointToRay(center.X, center.Y)
				cam.CFrame = cam.CFrame.Rotation + (target - ray.Direction.Unit * distance)
			end)
		)
		-- Un seul doigt ou le bouton gauche ; le relâcher n'importe où arrête.
		table.insert(
			connections,
			stage.InputBegan:Connect(function(input: InputObject)
				local kind = input.UserInputType
				if not drag and (kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch) then
					drag = input
					dragX = input.Position.X
				end
			end)
		)
		table.insert(
			connections,
			UserInputService.InputChanged:Connect(function(input: InputObject)
				local held, body = drag, rootPart()
				if not (held and body) then
					return
				end
				local follows = if held.UserInputType == Enum.UserInputType.Touch
					then input == held
					else input.UserInputType == Enum.UserInputType.MouseMovement
				if follows then
					local angle = (input.Position.X - dragX) * TURN
					dragX = input.Position.X
					body.CFrame = CFrame.new(body.Position) * CFrame.Angles(0, angle, 0) * body.CFrame.Rotation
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
		if #connections == 0 then
			return
		end
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
		drag = nil
		local cam = workspace.CurrentCamera
		if cam then
			cam.CameraType = Enum.CameraType.Custom
		end
	end

	return { start = start, stop = stop }
end

return CharacterStage
