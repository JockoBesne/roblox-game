--!strict
-- Boutons tactiles : saut (celui de Roblox), dash et figure (ContextActionService). Placés à partir du bouton de saut,
-- en multiples de sa taille : il change de taille et de place selon l'écran (70 px sur petit téléphone, 120 sur
-- tablette), une position fixe en pixels finissait par le recouvrir.
-- Le joueur peut les déplacer et changer leur taille (menu Réglages sur téléphone, TouchButtons.edit) : Settings.Touch
-- garde le décalage de chaque bouton, dans la même unité, et sa taille (1 : celle d'origine).

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Cartoon = require(script.Parent.Cartoon)
local Settings = require(script.Parent.Settings)
local SettingsRules = require(ReplicatedStorage.Shared.Util.Settings)
local Texts = require(ReplicatedStorage.Shared.Texts)

local TouchButtons = {}

type Offsets = { [string]: { number } }
-- Place d'origine : décalage du coin haut gauche (dx, dy) et taille, en fractions de la taille du bouton de saut.
local spots: { [string]: { number } } = { Jump = { 0, 0, 1 } }
local NONE = { 0, 0 }

local function jumpButton(): GuiObject?
	local gui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local touchGui = gui and gui:FindFirstChild("TouchGui")
	local frame = touchGui and touchGui:FindFirstChild("TouchControlFrame")
	local jump = frame and frame:FindFirstChild("JumpButton")
	return if jump and jump:IsA("GuiObject") then jump else nil
end

-- Coin haut gauche du saut à sa place d'origine, et sa taille d'origine.
local function origin(jump: GuiObject): (Vector2, number)
	local moved = jump:GetAttribute("Moved")
	local placed = jump:GetAttribute("Placed")
	local ours = typeof(moved) == "Vector2" and placed == jump.Position -- sinon Roblox l'a replacé
	local unit = jump:GetAttribute("Unit")
	local sized = typeof(unit) == "number" and (jump:GetAttribute("PlacedSize") :: any) == jump.Size -- idem
	return jump.AbsolutePosition - (if ours then moved :: Vector2 else Vector2.zero),
		if sized then unit :: number else jump.AbsoluteSize.X
end

-- Un bouton déplacé sur un grand écran reste à l'écran sur un petit (ou en portrait).
local function inside(corner: Vector2, size: number, area: GuiObject): Vector2
	local low = area.AbsolutePosition
	return corner:Max(low):Min(low + area.AbsoluteSize - Vector2.one * size)
end

local SKINS: { [string]: Cartoon.Pair } =
	{ Jump = Cartoon.GREEN, Dash = Cartoon.BLUE, Figure = Cartoon.VIOLET, Emote = Cartoon.YELLOW }

-- Habille un bouton de Roblox : son image grise est cachée, un disque en relief avec son texte prend sa place.
local function dress(button: GuiObject, action: string, size: number)
	local skin = button:FindFirstChild("Skin") :: Frame?
	if not skin then
		local disk = Instance.new("Frame")
		disk.Name = "Skin"
		disk.AnchorPoint = Vector2.new(0.5, 0.5)
		disk.Position = UDim2.fromScale(0.5, 0.5)
		disk.Size = UDim2.fromScale(0.94, 0.94)
		disk.BorderSizePixel = 0
		disk.BackgroundTransparency = 0.12 -- on devine le jeu derrière
		disk.Parent = button
		Cartoon.paint(disk, SKINS[action], true)
		Cartoon.corner(disk, UDim.new(0.5, 0))
		Cartoon.outline(disk, 3)
		local text = if action == "Jump" then "▲" else (Texts.Settings.Actions :: any)[action]
		local label = Cartoon.label(disk, "Label", text, 60, nil, 2)
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.Position = UDim2.fromScale(0.5, 0.45)
		label.Size = UDim2.fromScale(0.74, if action == "Jump" then 0.46 else 0.32)
		local press = Instance.new("UIScale")
		press.Parent = disk
		button.InputBegan:Connect(function(input)
			press.Scale = 0.88
			input
				:GetPropertyChangedSignal("UserInputState")
				:Connect(function() -- même si le doigt glisse hors du bouton
					if
						input.UserInputState == Enum.UserInputState.End
						or input.UserInputState == Enum.UserInputState.Cancel
					then
						press.Scale = 1
					end
				end)
		end)
		button.InputEnded:Connect(function()
			press.Scale = 1
		end)
		skin = disk
	end
	if button:IsA("ImageButton") then
		button.ImageTransparency = 1
	end
	for _, child in button:GetChildren() do -- titre et icône de ContextActionService
		if child ~= skin and child:IsA("GuiObject") then
			child.Visible = false
		end
	end
	local edge = (skin :: Frame):FindFirstChildOfClass("UIStroke")
	if edge then
		edge.Thickness = math.clamp(size / 28, 2, 4)
	end
end

local layout: () -> ()
function layout()
	local jump = jumpButton()
	if not jump then
		return
	end
	-- Roblox replace parfois le saut après nous (rotation) : on repasse derrière lui.
	if not jump:GetAttribute("Watched") then
		jump:SetAttribute("Watched", true)
		for _, property in { "Position", "Size" } do
			jump:GetPropertyChangedSignal(property):Connect(function()
				task.defer(function()
					local ours = (jump.Position :: any) == jump:GetAttribute("Placed")
						and (jump.Size :: any) == jump:GetAttribute("PlacedSize")
					if jump.Parent and not ours then
						layout()
					end
				end)
			end)
		end
	end
	local offsets = Settings.get().Touch
	local at, j = origin(jump)
	local o = offsets.Jump or NONE
	local jumpSize = j * (o[3] or 1)
	local area = jump.Parent :: GuiObject
	local moved = Vector2.new(o[1] * j, o[2] * j)
	if o ~= NONE then
		moved = inside(at + moved, jumpSize, area) - at
	end
	local base = jump:GetAttribute("Base")
	if jump:GetAttribute("Placed") ~= jump.Position or typeof(base) ~= "UDim2" then
		base = jump.Position
		jump:SetAttribute("Base", base)
	end
	jump.Position = (base :: UDim2) + UDim2.fromOffset(moved.X, moved.Y)
	jump:SetAttribute("Moved", moved)
	jump:SetAttribute("Placed", jump.Position)
	jump.Size = UDim2.fromOffset(jumpSize, jumpSize)
	jump:SetAttribute("Unit", j)
	jump:SetAttribute("PlacedSize", jump.Size)
	dress(jump, "Jump", jumpSize)

	for action, spot in spots do
		local button = action ~= "Jump" and ContextActionService:GetButton(action)
		local parent = button and button.Parent
		if button and parent and parent:IsA("GuiObject") then
			-- Le cadre des boutons bouge après le saut quand l'écran tourne : sans ça, ils restaient hors de l'écran.
			if not parent:GetAttribute("Watched") then
				parent:SetAttribute("Watched", true)
				parent:GetPropertyChangedSignal("AbsolutePosition"):Connect(layout)
			end
			local offset = offsets[action] or NONE
			local size = spot[3] * j * (offset[3] or 1)
			local corner = at + Vector2.new(spot[1] + offset[1], spot[2] + offset[2]) * j
			if offset ~= NONE then
				corner = inside(corner, size, area)
			end
			corner -= parent.AbsolutePosition
			button.AnchorPoint = Vector2.zero
			button.Position = UDim2.fromOffset(corner.X, corner.Y)
			button.Size = UDim2.fromOffset(size, size)
			dress(button, action, size)
		end
	end
end

-- `dx`, `dy`, `size` : place d'origine, en fractions de la taille du bouton de saut.
function TouchButtons.place(action: string, dx: number, dy: number, size: number)
	spots[action] = { dx, dy, size }
	task.defer(layout)
end

-- Tuto : met un bouton en avant (plus gros) et assombrit les autres ; nil remet tout. Renvoie le bouton, s'il existe.
function TouchButtons.highlight(action: string?): GuiObject?
	local found: GuiObject? = nil
	for name in spots do
		local button = if name == "Jump" then jumpButton() else ContextActionService:GetButton(name) :: GuiObject?
		local skin = button and button:FindFirstChild("Skin")
		if button and skin and skin:IsA("Frame") then
			local size = if name == action then 1.14 else 0.94
			skin.Size = UDim2.fromScale(size, size)
			local dark = action ~= nil and name ~= action
			skin.BackgroundTransparency = if dark then 0.75 else 0.12
			local label = skin:FindFirstChild("Label") :: TextLabel?
			if label then
				label.TextTransparency = if dark then 0.6 else 0
			end
			if name == action then
				found = button
			end
		end
	end
	return found
end

-- Écran de placement : un rond par bouton, à faire glisser ; - et + changent la taille du dernier touché. `done` reçoit
-- les nouveaux décalages et tailles.
function TouchButtons.edit(current: Offsets, done: (Offsets) -> ())
	local jump = jumpButton()
	if not jump then
		done(current)
		return
	end
	local offsets = table.clone(current)
	local at, j = origin(jump)

	local gui = Instance.new("ScreenGui")
	gui.Name = "TouchEditor"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 50
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local root = Instance.new("Frame")
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundColor3 = Color3.new(0, 0, 0)
	root.BackgroundTransparency = 0.45
	root.Active = true
	root.Parent = gui

	local title = Cartoon.label(root, "Title", Texts.Settings.DragButtons, 24, Cartoon.YELLOW[1], 2)
	title.Position = UDim2.fromScale(0, 0.08)
	title.Size = UDim2.new(1, 0, 0, 34)

	local dots: { [string]: GuiObject } = {}
	local selected = "Jump"
	local sizeText = Cartoon.label(root, "Size", "", 24, nil, 2)
	sizeText.AnchorPoint = Vector2.new(0.5, 0)
	sizeText.Position = UDim2.new(0.5, 0, 0.08, 98)
	sizeText.Size = UDim2.fromOffset(190, 46)
	-- Décalage affiché : le rond reste entier à l'écran, même placé sur un écran plus large (ou couché) que celui-ci.
	local function fit(action: string, x: number, y: number, size: number): { number }
		local spot = spots[action]
		local low = (root.AbsolutePosition - at) / j - Vector2.new(spot[1], spot[2])
		local high = (low + root.AbsoluteSize / j - Vector2.one * spot[3] * size):Max(low)
		return { math.clamp(x, low.X, high.X), math.clamp(y, low.Y, high.Y), size }
	end
	local function shown(action: string): { number }
		local offset = offsets[action] or NONE
		return fit(action, offset[1], offset[2], offset[3] or 1)
	end
	local function show(action: string)
		local spot, offset = spots[action], shown(action)
		local corner = at + Vector2.new(spot[1] + offset[1], spot[2] + offset[2]) * j - root.AbsolutePosition
		local size = spot[3] * j * offset[3]
		dots[action].Position = UDim2.fromOffset(corner.X, corner.Y)
		dots[action].Size = UDim2.fromOffset(size, size)
		local edge = dots[action]:FindFirstChildOfClass("UIStroke")
		if edge then
			edge.Color = if action == selected then Cartoon.YELLOW[1] else Cartoon.INK
			edge.Thickness = if action == selected then 5 else 3
		end
		if action == selected then
			sizeText.Text = `{(Texts.Settings.Actions :: any)[action]}  {math.round(offset[3] * 100)}%`
		end
	end

	local dragged: { action: string, input: InputObject, from: Vector3, offset: { number } }? = nil
	for _, action in SettingsRules.touchButtons do
		local spot = spots[action]
		if spot then
			local dot = Instance.new("TextLabel")
			dot.Name = action
			dot.ZIndex = 2 -- au-dessus de - et + : un petit rond posé dessous ne pourrait plus être repris
			dot.BackgroundColor3 = SKINS[action][1]
			dot.BackgroundTransparency = 0.15
			dot.FontFace = Cartoon.FONT
			dot.Text = (Texts.Settings.Actions :: any)[action]
			dot.TextColor3 = Color3.new(1, 1, 1)
			dot.TextScaled = true
			dot.Active = true
			dot.Parent = root
			Cartoon.corner(dot, UDim.new(0.5, 0))
			Cartoon.outline(dot, 3)
			dots[action] = dot
			show(action)
			dot.InputBegan:Connect(function(input: InputObject)
				local kind = input.UserInputType
				if kind == Enum.UserInputType.Touch or kind == Enum.UserInputType.MouseButton1 then
					dragged = { action = action, input = input, from = input.Position, offset = shown(action) }
					local before = selected
					selected = action
					show(before)
					show(action)
				end
			end)
		end
	end

	local moves = UserInputService.InputChanged:Connect(function(input: InputObject)
		local d = dragged
		if not d or (input ~= d.input and input.UserInputType ~= Enum.UserInputType.MouseMovement) then
			return
		end
		local delta = input.Position - d.from
		offsets[d.action] = fit(d.action, d.offset[1] + delta.X / j, d.offset[2] + delta.Y / j, d.offset[3])
		show(d.action)
	end)
	local ends = UserInputService.InputEnded:Connect(function(input: InputObject)
		if dragged and input.UserInputType == dragged.input.UserInputType then
			dragged = nil
		end
	end)

	local function button(
		name: string,
		text: string,
		pair: Cartoon.Pair,
		x: number,
		y: number,
		width: number
	): TextButton
		local b = Cartoon.button(root, name, text, pair, 22)
		b.AnchorPoint = Vector2.new(0.5, 0)
		b.Position = UDim2.new(0.5, x, 0.08, y) -- en pixels du centre : ne se touchent pas en portrait
		b.Size = UDim2.fromOffset(width, 46)
		return b
	end
	button("Reset", Texts.Settings.Reset, Cartoon.BLUE, -86, 44, 160).Activated:Connect(function()
		table.clear(offsets)
		for action in dots do
			show(action)
		end
	end)
	for _, step in { -0.1, 0.1 } do
		local name = if step < 0 then "Smaller" else "Bigger"
		local text = if step < 0 then "-" else "+"
		button(name, text, Cartoon.VIOLET, step * 1300, 98, 52).Activated:Connect(function()
			local offset = shown(selected)
			local old = offset[3]
			local size = math.round((old + step) * 10) / 10
			size = math.clamp(size, SettingsRules.TOUCH_SIZE_MIN, SettingsRules.TOUCH_SIZE_MAX)
			local grow = (size - old) * spots[selected][3] / 2 -- grossit autour de son centre
			offsets[selected] = fit(selected, offset[1] - grow, offset[2] - grow, size)
			show(selected)
		end)
	end
	local turned: RBXScriptConnection
	local function finish()
		moves:Disconnect()
		ends:Disconnect()
		turned:Disconnect()
		gui:Destroy()
		done(offsets)
	end
	-- Téléphone tourné pendant le déplacement : les ronds ne seraient plus à leur place, on garde ce qui est fait.
	turned = workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(finish)
	button("Done", Texts.Settings.Done, Cartoon.GREEN, 86, 44, 160).Activated:Connect(finish)
end

function TouchButtons.start()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local touchGui = playerGui:WaitForChild("TouchGui", 30) -- absent sur ordinateur
	local frame = touchGui and touchGui:WaitForChild("TouchControlFrame", 30)
	if not frame then
		return
	end
	frame:WaitForChild("JumpButton", 30)
	layout()
	-- Roblox recrée le bouton de saut quand l'écran change de taille.
	frame.ChildAdded:Connect(function()
		task.defer(layout)
	end)
	if frame:IsA("GuiObject") then
		frame:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
	end
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
		task.defer(layout)
	end)
	Settings.changed.connect(layout)
end

return TouchButtons
