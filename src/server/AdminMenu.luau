--!strict
-- Menu admin, exécuté chez l'admin : Systems/Admin copie ce module dans le PlayerGui des comptes de Testers seulement, et
-- Controllers/Admin le lance. Il reste côté serveur pour que les autres joueurs ne le reçoivent jamais. Textes en
-- français, sans traduction : seule l'équipe le voit.
-- Il ne fait que demander (kit.ask), sauf le vol, simulé ici comme tout déplacement, et la caméra qui suit un joueur.
-- Mode joueur : seulement le bouton pour passer en mode admin (attributs AdminMode et AdminCancelled du joueur,
-- écrits par le serveur). Mode admin, les onglets : Moi (pouvoirs), Test, Partie (en partie seulement), Joueurs (modération), Tous (pièces, message, ambiance).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

type Kit = {
	Cartoon: any,
	parent: Instance,
	match: boolean,
	ask: (name: string, value: any) -> (),
	replay: (stage: number?) -> (), -- début du jeu rejoué (hub)
}

local FLY_SPEED = 70 -- studs/s
local MESSAGE_DELAY = 60 -- comme le serveur
local MAX_COINS = 10000 -- comme le serveur (AdminRules)
local MAX_LEVEL = 500 -- Config.Level.Max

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
	local function isAdmin(): boolean
		return me:GetAttribute("AdminMode") == true
	end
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
	window.BorderSizePixel = 0
	window.Visible = false
	window.Parent = gui
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(370, 540)
	limit.Parent = window
	Cartoon.paint(window, Cartoon.WINDOW)
	Cartoon.corner(window, UDim.new(0, 14))
	Cartoon.outline(window, 3)

	local mode = Cartoon.button(window, "Mode", "", Cartoon.GREEN, 20)
	mode.Position = UDim2.fromOffset(10, 10)
	mode.Size = UDim2.new(1, -66, 0, 38)
	local note = Cartoon.label(window, "Note", "", 15)
	note.Position = UDim2.fromOffset(12, 56)
	note.Size = UDim2.new(1, -24, 0, 36)
	local close = Cartoon.button(window, "Close", "X", Cartoon.RED, 20)
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.new(1, -10, 0, 10)
	close.Size = UDim2.fromOffset(38, 38)

	-- Onglets : une page défilante chacun. title, grid… remplissent la dernière page ouverte par `tab`.
	local tabs = Instance.new("Frame")
	tabs.Name = "Tabs"
	tabs.BackgroundTransparency = 1
	tabs.Position = UDim2.fromOffset(10, 56)
	tabs.Size = UDim2.new(1, -20, 0, 34)
	tabs.Parent = window
	local tabOrder = Instance.new("UIListLayout")
	tabOrder.FillDirection = Enum.FillDirection.Horizontal
	tabOrder.HorizontalFlex = Enum.UIFlexAlignment.Fill
	tabOrder.SortOrder = Enum.SortOrder.LayoutOrder
	tabOrder.Padding = UDim.new(0, 5)
	tabOrder.Parent = tabs
	local shown = "Moi"
	local page: ScrollingFrame
	local function tab(name: string)
		local list = Instance.new("ScrollingFrame")
		list.Name = name
		list.BackgroundTransparency = 1
		list.BorderSizePixel = 0
		list.Position = UDim2.fromOffset(10, 96)
		list.Size = UDim2.new(1, -16, 1, -104)
		list.ScrollBarThickness = 5
		list.CanvasSize = UDim2.new()
		list.AutomaticCanvasSize = Enum.AutomaticSize.Y
		list.ScrollingDirection = Enum.ScrollingDirection.Y
		list.Parent = window
		local order = Instance.new("UIListLayout")
		order.SortOrder = Enum.SortOrder.LayoutOrder
		order.Padding = UDim.new(0, 6)
		order.Parent = list
		page = list

		local b = Cartoon.button(tabs, name, name, Cartoon.BLUE, 16)
		b.LayoutOrder = #tabs:GetChildren()
		b.Size = UDim2.fromScale(0.1, 1)
		b.Activated:Connect(function()
			shown = name
			update()
		end)
		table.insert(refresh, function()
			list.Visible = shown == name and isAdmin()
			Cartoon.paint(b, if shown == name then Cartoon.YELLOW else Cartoon.BLUE, true)
		end)
	end

	local function place(item: GuiObject)
		item.LayoutOrder = #page:GetChildren()
		item.Parent = page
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
	local function grid(columns: number, parent: Instance?): Frame
		local holder = Instance.new("Frame")
		holder.BackgroundTransparency = 1
		holder.Size = UDim2.new(1, -10, 0, 0)
		holder.AutomaticSize = Enum.AutomaticSize.Y
		local cells = Instance.new("UIGridLayout")
		cells.SortOrder = Enum.SortOrder.LayoutOrder
		cells.CellPadding = UDim2.fromOffset(6, 6)
		cells.CellSize = UDim2.new(1 / columns, -6, 0, 38)
		cells.Parent = holder
		if parent then
			holder.Parent = parent
		else
			place(holder)
		end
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
	-- Un 2e appui dans les 3 secondes confirme. `question` : texte affiché entre les deux, nil = rien à confirmer.
	local function sure(parent: Instance, text: string, pair: any, question: () -> string?, act: (TextButton) -> ())
		local asked: string? = nil
		return button(parent, text, pair, function(b)
			local ask = question()
			if ask == nil or ask == asked then
				asked = nil
				Cartoon.setText(b, text)
				act(b)
				return
			end
			asked = ask
			Cartoon.setText(b, ask)
			task.delay(3, function()
				if asked == ask then
					asked = nil
					Cartoon.setText(b, text)
				end
			end)
		end)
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
	local function once(parent: Instance, text: string, name: string, value: any, pair: any)
		button(parent, text, pair or Cartoon.VIOLET, function()
			kit.ask(name, value)
		end)
	end
	local function input(name: string, hint: string): TextBox
		local box = Instance.new("TextBox")
		box.Name = name
		box.Size = UDim2.new(1, -16, 0, 38)
		box.BackgroundColor3 = Color3.new(1, 1, 1)
		box.TextColor3 = Cartoon.INK
		box.PlaceholderText = hint
		box.Text = ""
		box.FontFace = Cartoon.FONT
		box.TextSize = 16
		box.TextWrapped = true
		box.ClearTextOnFocus = false
		Cartoon.corner(box, UDim.new(0, 8))
		place(box)
		return box
	end
	local function onlyDigits(box: TextBox, max: number)
		box:GetPropertyChangedSignal("Text"):Connect(function()
			local digits = box.Text:gsub("%D", "")
			local wanted = if digits == "" then "" else tostring(math.min(tonumber(digits) :: number, max))
			if box.Text ~= wanted then
				box.Text = wanted
			end
		end)
	end
	local function number(player: Player, name: string): number
		local value = player:GetAttribute(name)
		return if typeof(value) == "number" then value else 0
	end

	tab("Moi")
	title("POUVOIRS")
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
	title("MA TAILLE")
	local sizes = grid(4)
	for index, text in { "Mini", "Normal", "Grand", "Géant" } do
		once(sizes, text, "size", index)
	end
	title("MON NIVEAU EN MODE JOUEUR")
	local wantedLevel = input("PlayerLevel", `De 1 à {MAX_LEVEL}`)
	onlyDigits(wantedLevel, MAX_LEVEL)
	local setLevel = button(grid(1), "Choisir ce niveau", Cartoon.YELLOW, function()
		local value = tonumber(wantedLevel.Text)
		if value and value >= 1 then
			kit.ask("level", value)
			wantedLevel.Text = ""
		end
	end)
	table.insert(refresh, function()
		Cartoon.setText(setLevel, `Choisir ce niveau (actuel : {number(me, "PlayerLevel")})`)
	end)
	me:GetAttributeChangedSignal("PlayerLevel"):Connect(update)

	tab("Test")
	local showStats = false
	if kit.match then
		title("MES CŒURS")
		local hearts = grid(2)
		once(hearts, "+1 vie", "life", me.UserId, Cartoon.GREEN)
		once(hearts, "Prendre une balle", "hit", nil, Cartoon.RED)
		title("PRENDRE UNE CARTE")
		local BonusData = require(ReplicatedStorage.Shared.BonusData) :: any
		local pairs_ =
			{ Common = Cartoon.BLUE, Rare = Cartoon.GREEN, Epic = Cartoon.VIOLET, Legendary = Cartoon.YELLOW }
		local cards = grid(2)
		for _, rarity in { "Legendary", "Epic", "Rare", "Common" } do
			for _, bonus in BonusData.list do
				if bonus.rarity == rarity then
					once(cards, bonus.name, "card", bonus.id, pairs_[rarity])
				end
			end
		end
		once(grid(1), "Retirer toutes mes cartes", "nocards", nil, Cartoon.RED)
	else
		title("DÉBUT DU JEU")
		local start = grid(1)
		local function again(text: string, stage: number?)
			button(start, text, Cartoon.VIOLET, function()
				window.Visible = false
				task.spawn(kit.replay, stage)
			end)
		end
		again("Rejouer le tuto")
		again("Refaire l'arrivée d'un nouveau joueur", 0)
		again("Revoir la visite des portails", 2)
		title("CADEAUX")
		once(grid(1), "Remettre le cadeau et les défis du jour", "daily")
	end
	title("ÉCRAN")
	switch(grid(1), "Afficher images/s et ping", function()
		return showStats
	end, function(on)
		showStats = on
	end)

	if kit.match then
		tab("Partie")
		title("DÉROULÉ")
		local flow = grid(2)
		once(flow, "Passer l'étape", "skip")
		shared(flow, "Canons arrêtés", "cannons", "AdminCannons")
		once(flow, "Effacer les balles", "clear")
		title("ALLER À LA VAGUE")
		local waves = grid(3)
		local arenas =
			{ [5] = "Sport", [6] = "Forêt", [11] = "Néon", [16] = "Gladiator", [21] = "Inferno", [25] = "Fin" }
		for _, wave in { 5, 6, 11, 16, 21, 25 } do
			sure(waves, `{wave} {arenas[wave]}`, Cartoon.VIOLET, function()
				return if #Players:GetPlayers() > 1 then "Coupe annulée ?" else nil
			end, function()
				kit.ask("jump", wave)
			end)
		end
		title("BALLES")
		local balls = grid(3)
		local names = { Normal = "Normale", Rolling = "Roulante", Fast = "Rapide", Big = "Grosse", Bounce = "Rebond" }
		for _, kind in { "Normal", "Rolling", "Fast", "Big", "Bounce" } do
			once(balls, names[kind], "ball", kind)
		end
		once(balls, "Pluie", "rain")
	end

	tab("Joueurs")
	title("TOUCHE UN JOUEUR")
	local people = Instance.new("Frame")
	people.Name = "People"
	people.BackgroundTransparency = 1
	people.Size = UDim2.fromScale(1, 0)
	people.AutomaticSize = Enum.AutomaticSize.Y
	local rows = Instance.new("UIListLayout")
	rows.SortOrder = Enum.SortOrder.LayoutOrder
	rows.Padding = UDim.new(0, 6)
	rows.Parent = people
	place(people)
	local selected: Player? = nil
	local watched: Player? = nil
	local infos: { [Player]: TextLabel } = {}
	local function watch(player: Player?)
		watched = player
		local character = (player or me).Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			local camera = workspace.CurrentCamera :: Camera
			camera.CameraSubject = humanoid
		end
	end
	local function info(player: Player): string
		local parts = { `Niv. {number(player, "Level")}`, `{number(player, "Wallet")} pièces` }
		if kit.match then
			local playing = player:GetAttribute("Alive") == true
			table.insert(parts, 1, if playing then `{number(player, "Lives")} cœur(s)` else "Éliminé")
		end
		if player:GetAttribute("AdminMuted") == true then
			table.insert(parts, 1, "MUET")
		end
		return table.concat(parts, "  ·  ")
	end
	local function showPeople()
		table.clear(infos)
		for _, child in people:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		for _, player in Players:GetPlayers() do
			local open = selected == player
			local row = button(people, player.DisplayName, if open then Cartoon.YELLOW else Cartoon.BLUE, function()
				selected = if selected == player then nil else player
				showPeople()
			end)
			row.Size = UDim2.new(1, -16, 0, 46)
			local name = row:FindFirstChild("Label") :: TextLabel
			name.Position = UDim2.fromScale(0.5, 0.28)
			name.Size = UDim2.fromScale(0.92, 0.4)
			local detail = Cartoon.label(row, "Info", info(player), 13)
			detail.AnchorPoint = Vector2.new(0.5, 0.5)
			detail.Position = UDim2.fromScale(0.5, 0.66)
			detail.Size = UDim2.fromScale(0.92, 0.32)
			infos[player] = detail
			if not open then
				continue
			end
			local acts = grid(3, people)
			acts.LayoutOrder = #people:GetChildren()
			if kit.match then
				once(acts, "+1 vie", "life", player.UserId, Cartoon.GREEN)
			end
			if player ~= me then
				button(acts, if watched == player then "Ne plus regarder" else "Regarder", Cartoon.BLUE, function()
					watch(if watched == player then nil else player)
					showPeople()
				end)
				once(acts, "Aller le voir", "join", player.UserId, Cartoon.BLUE)
				once(acts, "Faire venir", "bring", player.UserId, Cartoon.BLUE)
				local muted = player:GetAttribute("AdminMuted") == true
				button(acts, if muted then "Rendre la parole" else "Rendre muet", Cartoon.VIOLET, function()
					kit.ask("mute", player.UserId)
					task.delay(0.5, showPeople)
				end)
				for _, action in { { "kick", "Exclure" }, { "ban", "Bannir 1 jour" } } do
					sure(acts, action[2], Cartoon.RED, function()
						return "Sûr ?"
					end, function()
						kit.ask(action[1], player.UserId)
					end)
				end
			end
		end
	end
	Players.PlayerAdded:Connect(showPeople)
	Players.PlayerRemoving:Connect(function(player)
		if watched == player then
			watch(nil)
		end
		if selected == player then
			selected = nil
		end
		task.defer(showPeople)
	end)
	showPeople()

	tab("Tous")
	title("DONNER DES PIÈCES À TOUS")
	local amount = input("Amount", `Pièces pour chacun, {MAX_COINS} au plus`)
	onlyDigits(amount, MAX_COINS)
	local quick = grid(5)
	for _, value in { 100, 500, 1000, 5000, MAX_COINS } do
		button(quick, tostring(value), Cartoon.BLUE, function()
			amount.Text = tostring(value)
		end)
	end
	local function coinsWait(): number
		local free = ReplicatedStorage:GetAttribute("AdminCoinsAt")
		return if typeof(free) == "number" then math.ceil(free - workspace:GetServerTimeNow()) else 0
	end
	local give = sure(grid(1), "Donner à tous", Cartoon.YELLOW, function()
		local value = tonumber(amount.Text)
		if not value or value < 1 then
			return "Choisis d'abord un montant"
		elseif coinsWait() > 0 then
			return `Encore {coinsWait()} s`
		end
		return `Sûr ? {value} pièces × {#Players:GetPlayers()} joueur(s)`
	end, function()
		local value = tonumber(amount.Text)
		if value and value >= 1 and coinsWait() <= 0 then
			kit.ask("coins", value)
			amount.Text = ""
		end
	end)
	give.Name = "Give"

	title("MESSAGE À TOUS")
	local box = input("Message", "Message à tout le serveur")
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
	title("AMBIANCE")
	local everyone = grid(2)
	shared(everyone, "Gravité réduite", "gravity", "AdminGravity")
	shared(everyone, "Joueurs géants", "giants", "AdminGiants")
	once(everyone, "Fête", "party")
	if kit.match then
		once(everyone, "Tempête d'aura", "storm")
		once(everyone, "Phénix", "phoenix")
	end

	-- Images/s et ping, à côté du bouton ADMIN : restent affichés menu fermé.
	local stats = Cartoon.label(bar, "Stats", "", 14)
	stats.TextXAlignment = Enum.TextXAlignment.Left
	stats.Position = UDim2.fromOffset(74, 0)
	stats.Size = UDim2.new(0, 130, 1, 0)
	table.insert(refresh, function()
		stats.Visible = showStats
	end)
	local frames = 0
	RunService.PreRender:Connect(function()
		frames += 1
	end)
	task.spawn(function()
		while true do
			frames = 0
			local passed = task.wait(1)
			stats.Text = `{math.round(frames / passed)} im/s  {math.round(me:GetNetworkPing() * 1000)} ms`
			if watched then
				watch(watched) -- il a pu réapparaître
			end
			if window.Visible then
				for player, label in infos do
					label.Text = info(player)
				end
			end
		end
	end)

	-- Passer en mode admin pendant sa partie l'annule : un 2e appui dans les 3 secondes confirme.
	local asked = 0
	mode.Activated:Connect(function()
		local admin = isAdmin()
		-- RunStats : éliminé, sa Coupe n'est enregistrée qu'à la fin ou à son départ.
		local inCup = me:GetAttribute("Alive") == true or me:GetAttribute("RunStats") ~= nil
		local playing = kit.match and inCup and me:GetAttribute("AdminCancelled") ~= true
		if not admin and playing and os.clock() - asked > 3 then
			asked = os.clock()
			Cartoon.setText(mode, "Annuler ma partie ?")
			task.delay(3, update)
			return
		end
		asked = 0
		kit.ask("mode", not admin)
	end)
	table.insert(refresh, function() -- le bouton dit le mode et si un pouvoir est allumé, même menu fermé
		local admin = isAdmin()
		Cartoon.setText(toggle, if admin then "ADMIN" else "JOUEUR")
		Cartoon.paint(
			toggle,
			if not admin then Cartoon.GREEN elseif next(own) then Cartoon.YELLOW else Cartoon.VIOLET,
			true
		)
		Cartoon.setText(mode, if admin then "Redevenir joueur normal" else "Passer en mode admin")
		Cartoon.paint(mode, if admin then Cartoon.GREEN else Cartoon.VIOLET, true)
		window.Size = if admin then UDim2.fromScale(0.9, 0.94) else UDim2.new(0.9, 0, 0, 102)
		tabs.Visible = admin
		note.Visible = not admin
		note.Text = if me:GetAttribute("AdminCancelled") == true
			then "Cette partie reste annulée. La prochaine comptera."
			else "Mode joueur : tes parties comptent, aucun pouvoir."
	end)
	me:GetAttributeChangedSignal("AdminCancelled"):Connect(update)
	me:GetAttributeChangedSignal("AdminMode"):Connect(function()
		if not isAdmin() then
			table.clear(own)
			if stopFlying then
				stopFlying()
			end
			if watched then
				watch(nil)
				showPeople()
			end
		end
		update()
	end)
	local function show()
		window.Visible = not window.Visible
	end
	toggle.Activated:Connect(show)
	close.Activated:Connect(show)
	me.CharacterAdded:Connect(function(character)
		if watched then
			watched = nil -- Roblox lui a rendu sa caméra
			showPeople()
		end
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
