--!strict
-- Menu admin, exécuté chez l'admin : Systems/Admin copie ce module dans le PlayerGui des comptes de Testers seulement, et
-- Controllers/Admin le lance. Il reste côté serveur pour que les autres joueurs ne le reçoivent jamais. Textes en
-- français, sans traduction : seule l'équipe le voit.
-- Il ne fait que demander (kit.ask), sauf le vol, simulé ici comme tout déplacement.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

type Kit = { Cartoon: any, parent: Instance, match: boolean, ask: (name: string, value: any) -> () }

local FLY_SPEED = 70 -- studs/s
local MESSAGE_DELAY = 60 -- comme le serveur

local me = Players.LocalPlayer
local stopFlying: (() -> ())? = nil

-- Vol : on avance là où regarde la caméra (stick, doigt ou clavier), à travers les murs. Espace monte, Ctrl descend.
local function fly()
	local character = me.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if stopFlying or not (character and root and humanoid) then
		return
	end
	local at = Instance.new("Attachment")
	at.Name = "AdminFly"
	at.Parent = root
	local push = Instance.new("LinearVelocity")
	push.Attachment0 = at
	push.MaxForce = math.huge
	push.VectorVelocity = Vector3.zero
	push.Parent = at
	local turn = Instance.new("AlignOrientation")
	turn.Mode = Enum.OrientationAlignmentMode.OneAttachment
	turn.Attachment0 = at
	turn.RigidityEnabled = true
	turn.Parent = at
	humanoid.PlatformStand = true
	local solid: { [BasePart]: true } = {}
	local link = RunService.PreSimulation:Connect(function()
		for _, part in character:GetDescendants() do
			if part:IsA("BasePart") and part.CanCollide then
				solid[part] = true
				part.CanCollide = false
			end
		end
		local look = workspace.CurrentCamera.CFrame.LookVector
		local flat = Vector3.new(look.X, 0, look.Z)
		flat = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.zAxis
		local move = humanoid.MoveDirection
		local ahead = move:Dot(flat)
		local up = 0
		if not UserInputService:GetFocusedTextBox() then
			up = (if UserInputService:IsKeyDown(Enum.KeyCode.Space) then 1 else 0)
				- (if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then 1 else 0)
		end
		local wanted = move - flat * ahead + look * ahead + Vector3.yAxis * up
		push.VectorVelocity = wanted * FLY_SPEED
		turn.CFrame = CFrame.lookAt(Vector3.zero, flat)
	end)
	stopFlying = function()
		stopFlying = nil
		link:Disconnect()
		at:Destroy()
		for part in solid do
			part.CanCollide = true
		end
		if humanoid.Parent then
			humanoid.PlatformStand = false
			humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
		end
	end
end

return function(kit: Kit)
	local Cartoon = kit.Cartoon
	local own: { [string]: boolean } = {} -- pouvoirs sur soi allumés
	local refresh: { () -> () } = {}
	local function update()
		for _, each in refresh do
			each()
		end
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "Admin"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 60
	gui.Parent = kit.parent

	-- Dans la barre du haut, à droite des icônes de Roblox : libre au hub comme en partie, sur téléphone aussi.
	local bar = Instance.new("ScreenGui")
	bar.Name = "AdminBar"
	bar.ResetOnSpawn = false
	bar.ScreenInsets = Enum.ScreenInsets.TopbarSafeInsets
	bar.DisplayOrder = 60
	bar.Parent = kit.parent
	local toggle = Cartoon.button(bar, "Open", "ADMIN", Cartoon.VIOLET, 16)
	toggle.AnchorPoint = Vector2.new(0, 0.5)
	toggle.Position = UDim2.new(0, 6, 0.5, 0)
	toggle.Size = UDim2.fromOffset(60, 32)

	local window = Instance.new("Frame")
	window.Name = "Window"
	window.AnchorPoint = Vector2.new(0, 0.5)
	window.Position = UDim2.new(0, 8, 0.5, 0)
	window.Size = UDim2.fromScale(0.9, 0.94)
	window.BorderSizePixel = 0
	window.Visible = false
	window.Parent = gui
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(330, 520)
	limit.Parent = window
	Cartoon.paint(window, Cartoon.WINDOW)
	Cartoon.corner(window, UDim.new(0, 14))
	Cartoon.outline(window, 3)

	local normal = Cartoon.button(window, "Normal", "Redevenir joueur normal", Cartoon.GREEN, 20)
	normal.Position = UDim2.fromOffset(10, 10)
	normal.Size = UDim2.new(1, -66, 0, 40)
	local close = Cartoon.button(window, "Close", "X", Cartoon.RED, 20)
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.new(1, -10, 0, 10)
	close.Size = UDim2.fromOffset(40, 40)

	local list = Instance.new("ScrollingFrame")
	list.Name = "List"
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.Position = UDim2.fromOffset(10, 58)
	list.Size = UDim2.new(1, -16, 1, -66)
	list.ScrollBarThickness = 5
	list.CanvasSize = UDim2.new()
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.ScrollingDirection = Enum.ScrollingDirection.Y
	list.Parent = window
	local order = Instance.new("UIListLayout")
	order.SortOrder = Enum.SortOrder.LayoutOrder
	order.Padding = UDim.new(0, 6)
	order.Parent = list

	local count = 0
	local function place(item: GuiObject)
		count += 1
		item.LayoutOrder = count
		item.Parent = list
	end
	local function title(text: string)
		local holder = Instance.new("Frame")
		holder.Name = text
		holder.BackgroundTransparency = 1
		holder.Size = UDim2.new(1, -10, 0, 22)
		local label = Cartoon.label(holder, "Text", text, 17, Cartoon.YELLOW[1])
		label.TextXAlignment = Enum.TextXAlignment.Left
		place(holder)
	end
	local function grid(columns: number): Frame
		local holder = Instance.new("Frame")
		holder.BackgroundTransparency = 1
		holder.Size = UDim2.new(1, -10, 0, 0)
		holder.AutomaticSize = Enum.AutomaticSize.Y
		local cells = Instance.new("UIGridLayout")
		cells.SortOrder = Enum.SortOrder.LayoutOrder
		cells.CellPadding = UDim2.fromOffset(6, 6)
		cells.CellSize = UDim2.new(1 / columns, -6, 0, 38)
		cells.Parent = holder
		place(holder)
		return holder
	end
	local function button(parent: Instance, text: string, pair: any, act: (TextButton) -> ()): TextButton
		local b = Cartoon.button(parent, text, text, pair, 16)
		b.LayoutOrder = #parent:GetChildren()
		b.Activated:Connect(function()
			act(b)
		end)
		return b
	end
	-- Interrupteur : vert quand c'est allumé.
	local function switch(parent: Instance, text: string, isOn: () -> boolean, set: (boolean) -> ())
		local b = button(parent, text, Cartoon.BLUE, function()
			set(not isOn())
			update()
		end)
		table.insert(refresh, function()
			Cartoon.paint(b, if isOn() then Cartoon.GREEN else Cartoon.BLUE, true)
		end)
	end
	local function power(parent: Instance, text: string, name: string, changed: ((boolean) -> ())?)
		switch(parent, text, function()
			return own[name] == true
		end, function(on)
			own[name] = on
			kit.ask(name, on)
			if changed then
				changed(on)
			end
		end)
	end
	local function shared(parent: Instance, text: string, name: string, attribute: string)
		switch(parent, text, function()
			return ReplicatedStorage:GetAttribute(attribute) == true
		end, function(on)
			kit.ask(name, on)
		end)
		ReplicatedStorage:GetAttributeChangedSignal(attribute):Connect(update)
	end
	local function once(parent: Instance, text: string, name: string, value: any)
		button(parent, text, Cartoon.VIOLET, function()
			kit.ask(name, value)
		end)
	end

	title("MOI")
	local mine = grid(2)
	power(mine, "Mode dieu", "god")
	power(mine, "Voler", "fly", function(on)
		if on then
			fly()
		elseif stopFlying then
			stopFlying()
		end
	end)
	power(mine, "Super vitesse", "speed")
	power(mine, "Invisible", "hide")
	local sizes = grid(4)
	for index, text in { "Mini", "Normal", "Grand", "Géant" } do
		once(sizes, text, "size", index)
	end

	title("FAIRE APPARAÎTRE")
	if kit.match then
		local effects = grid(2)
		once(effects, "Pluie de balles", "rain")
		once(effects, "Tempête d'aura", "storm")
		once(effects, "Phénix", "phoenix")
		once(effects, "Fête", "party")
		local balls = grid(3)
		local names = { Normal = "Normale", Rolling = "Roulante", Fast = "Rapide", Big = "Grosse", Bounce = "Rebond" }
		for _, kind in { "Normal", "Rolling", "Fast", "Big", "Bounce" } do
			once(balls, names[kind], "ball", kind)
		end
	else
		once(grid(2), "Fête", "party")
	end

	title("POUR TOUT LE MONDE")
	local everyone = grid(2)
	shared(everyone, "Gravité réduite", "gravity", "AdminGravity")
	shared(everyone, "Joueurs géants", "giants", "AdminGiants")
	local box = Instance.new("TextBox")
	box.Name = "Message"
	box.Size = UDim2.new(1, -16, 0, 38)
	box.BackgroundColor3 = Color3.new(1, 1, 1)
	box.TextColor3 = Cartoon.INK
	box.PlaceholderText = "Message à tout le serveur"
	box.Text = ""
	box.FontFace = Cartoon.FONT
	box.TextSize = 16
	box.TextWrapped = true
	box.ClearTextOnFocus = false
	Cartoon.corner(box, UDim.new(0, 8))
	place(box)
	local lastMessage = -MESSAGE_DELAY
	local send = button(grid(1), "Envoyer le message", Cartoon.VIOLET, function(b)
		local wait = math.ceil(MESSAGE_DELAY - (os.clock() - lastMessage))
		if wait > 0 then
			Cartoon.setText(b, `Encore {wait} s`)
			task.delay(1.5, Cartoon.setText, b, "Envoyer le message")
		elseif box.Text ~= "" then
			lastMessage = os.clock()
			kit.ask("message", box.Text)
			box.Text = ""
		end
	end)
	send.Name = "Send"
	box:GetPropertyChangedSignal("Text"):Connect(function()
		local size = utf8.len(box.Text)
		if #box.Text > 120 then -- limite du serveur, en octets : on coupe entre deux lettres
			local cut = if size then utf8.offset(box.Text, 0, 121) else 121
			box.Text = box.Text:sub(1, (cut or 121) - 1)
		end
	end)

	if kit.match then
		title("PARTIE")
		local game_ = grid(2)
		once(game_, "Passer l'étape", "skip")
		shared(game_, "Canons arrêtés", "cannons", "AdminCannons")
		once(game_, "Effacer les balles", "clear")
	end

	title("JOUEURS")
	local people = Instance.new("Frame")
	people.Name = "People"
	people.BackgroundTransparency = 1
	people.Size = UDim2.new(1, -10, 0, 0)
	people.AutomaticSize = Enum.AutomaticSize.Y
	local rows = Instance.new("UIListLayout")
	rows.Padding = UDim.new(0, 6)
	rows.Parent = people
	place(people)
	local function showPeople()
		for _, child in people:GetChildren() do
			if child:IsA("Frame") then
				child:Destroy()
			end
		end
		for _, player in Players:GetPlayers() do
			local row = Instance.new("Frame")
			row.Name = player.Name
			row.BackgroundTransparency = 1
			row.Size = UDim2.new(1, 0, 0, 38)
			local name = Cartoon.label(row, "Name", player.DisplayName, 15)
			name.TextXAlignment = Enum.TextXAlignment.Left
			name.Size = UDim2.fromScale(0.34, 1)
			local x = 0.35
			local function act(text: string, pair: any, run: (TextButton) -> ())
				local b = button(row, text, pair, run)
				b.Position = UDim2.fromScale(x, 0)
				b.Size = UDim2.new(0.21, -4, 1, 0)
				x += 0.21
			end
			if kit.match then
				act("+1 vie", Cartoon.GREEN, function()
					kit.ask("life", player.UserId)
				end)
			end
			if player ~= me then
				act("Aller", Cartoon.BLUE, function()
					kit.ask("join", player.UserId)
				end)
				local sure = false
				act("Exclure", Cartoon.RED, function(b)
					if sure then
						kit.ask("kick", player.UserId)
						return
					end
					sure = true -- un 2e appui confirme
					Cartoon.setText(b, "Sûr ?")
					task.delay(3, function()
						sure = false
						Cartoon.setText(b, "Exclure")
					end)
				end)
			end
			row.Parent = people
		end
	end
	Players.PlayerAdded:Connect(showPeople)
	Players.PlayerRemoving:Connect(function()
		task.defer(showPeople)
	end)
	showPeople()

	normal.Activated:Connect(function()
		table.clear(own)
		if stopFlying then
			stopFlying()
		end
		kit.ask("normal", nil)
		update()
	end)
	table.insert(refresh, function() -- le bouton dit si un pouvoir est allumé, même menu fermé
		Cartoon.paint(toggle, if next(own) then Cartoon.YELLOW else Cartoon.VIOLET, true)
	end)
	local function show()
		window.Visible = not window.Visible
	end
	toggle.Activated:Connect(show)
	close.Activated:Connect(show)
	me.CharacterAdded:Connect(function(character)
		if stopFlying then
			stopFlying()
		end
		if own.fly then
			character:WaitForChild("HumanoidRootPart")
			character:WaitForChild("Humanoid")
			if own.fly then -- coupé pendant l'attente ?
				fly()
			end
		end
	end)
	update()
end
