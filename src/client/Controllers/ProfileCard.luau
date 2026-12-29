--!strict
-- Carte du joueur (onglet CARTE de Controllers/Profile), comme une carte à collectionner : cadre orné (Controllers/CardFrame) du rang
-- de son niveau ou de celui qu'il a choisi (Controllers/XPBar, attribut CardBorder), portrait, titre porté, 3 succès en vitrine et ses 3 meilleurs chiffres.
-- Les cartes du top 3 de la semaine sont aussi en géant sur le podium du hub (Controllers/Podium).
-- - new(parent, player) : remplit `parent` (proportions gardées) ; ses animations s'arrêtent quand il est détruit.
--   Carte d'un autre joueur : non modifiable.
-- - draw(parent, read, rim?) : pareil pour n'importe quel joueur, même absent ; `read` donne ce qu'il faut afficher,
--   `rim` remplace les couleurs du pourtour (podium : or, argent, bronze) et rend la carte non modifiable.
--   refresh() redessine ce qui a changé ; select(slot) entoure un emplacement ; pressed(slot) : emplacement touché.
-- - ribbon(parent, achievement?, unlocked) : bandeau d'un titre, dans la couleur de son palier.
-- Pas de init/start : une boîte à outils pour les écrans.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local AchievementList = require(ReplicatedStorage.Shared.Achievements)
local Achievements = require(script.Parent.Achievements)
local Badge = require(script.Parent.Badge)
local CardFrame = require(script.Parent.CardFrame)
local Cartoon = require(script.Parent.Cartoon)
local Juice = require(script.Parent.Juice)
local Level = require(ReplicatedStorage.Shared.Util.Level)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local Sparkles = require(script.Parent.Sparkles)
local Texts = require(ReplicatedStorage.Shared.Texts)
local XPBar = require(script.Parent.XPBar)

local T = Texts.Profile

local ProfileCard = { RATIO = 0.7 } -- largeur / hauteur
local SECRET: Cartoon.Pair = { Color3.fromHex("8b7bff"), Color3.fromHex("33207d") } -- ruban des succès secrets
local FOOTER = { "MainCharacter", "Unstoppable", "LockedIn" } -- dessins des 3 chiffres (Controllers/Badge)

export type Info = {
	userId: number,
	name: string,
	level: number,
	border: number, -- niveau de la bordure choisie, 0 = celle de son niveau
	title: string, -- id de succès, "" = aucun
	showcase: { string }, -- ids de succès, "" = emplacement vide
	stats: { number }, -- victoires, meilleur combo, meilleure vague
}
export type Card = {
	frame: Frame,
	pressed: Signal.Signal<number>,
	refresh: () -> (),
	select: (slot: number) -> (),
}

local function place(gui: GuiObject, x: number, y: number, w: number, h: number)
	gui.Position = UDim2.fromScale(x, y)
	gui.Size = UDim2.fromScale(w, h)
end

local function box(parent: Instance, name: string): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BorderSizePixel = 0
	f.Parent = parent
	return f
end

-- Carte lue de loin (podium) : le texte remplit toute la place qu'on lui donne.
local function fill(label: TextLabel)
	local limit = label:FindFirstChildOfClass("UITextSizeConstraint")
	if limit then
		limit:Destroy()
	end
end

local function loop(target: Instance, seconds: number, goal: { [string]: any }, reverses: boolean?, delay: number?)
	local style = if reverses then Enum.EasingStyle.Sine else Enum.EasingStyle.Linear
	local info = TweenInfo.new(seconds, style, Enum.EasingDirection.InOut, -1, reverses or false, delay or 0)
	local tween = TweenService:Create(target, info, goal)
	tween:Play()
	target.Destroying:Connect(function()
		tween:Cancel()
	end)
end

function ProfileCard.ribbon(parent: Instance, achievement: AchievementList.Achievement?, unlocked: boolean): Frame
	local ribbon = box(parent, "Ribbon")
	local mythic = achievement ~= nil and achievement.tier == "Aura" and unlocked
	local colors = if achievement and unlocked then Badge.LOOKS[achievement.tier].ring else Cartoon.GREY
	if achievement and unlocked and achievement.tier == "Hidden" then
		colors = SECRET -- son anneau est gris : on le croirait verrouillé
	end
	Cartoon.corner(ribbon, UDim.new(0.3, 0))
	Cartoon.outline(ribbon, 3)
	if achievement and unlocked then
		Cartoon.glass(ribbon)
	end
	local paint = Cartoon.paint(ribbon, colors, not mythic)
	if mythic then
		paint.Color = Badge.RAINBOW
		paint.Rotation = 0
		paint.Offset = Vector2.new(-0.25, 0)
		loop(paint, 2, { Offset = Vector2.new(0.25, 0) }, true)
	end
	local text = Cartoon.label(ribbon, "Text", if achievement then Cartoon.upper(achievement.name) else T.NoTitle, 28)
	place(text, 0.05, 0.12, 0.9, 0.66)
	return ribbon
end

local function infoOf(player: Player): Info
	local level, border, title =
		player:GetAttribute("Level"), player:GetAttribute("CardBorder"), player:GetAttribute("Title")
	return {
		userId = player.UserId,
		name = player.DisplayName,
		level = if typeof(level) == "number" then level else 1,
		border = if typeof(border) == "number" then border else 0,
		title = if typeof(title) == "string" then title else "",
		showcase = Achievements.showcase(player),
		stats = {
			Achievements.value("Wins", player),
			Achievements.value("BestCombo", player),
			Achievements.value("Wave", player),
		},
	}
end

function ProfileCard.new(parent: GuiObject, player: Player): Card
	return ProfileCard.draw(parent, function()
		return infoOf(player)
	end, nil, player ~= Players.LocalPlayer)
end

function ProfileCard.draw(parent: GuiObject, read: () -> Info, podiumRim: Cartoon.Pair?, readOnly: boolean?): Card
	local locked = readOnly or podiumRim ~= nil
	local first = read()
	local rim, accent, rainbow = XPBar.colors(Level.border(first.border, first.level))

	local frame = box(parent, "Card")
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.BackgroundTransparency = 1
	if podiumRim then
		place(frame, 0.5, 0.5, 1, 1)
	else
		place(frame, 0.5, 0.535, 0.87, 0.87) -- autour : la place des ornements du cadre
	end
	local ratio = Instance.new("UIAspectRatioConstraint")
	ratio.AspectRatio = ProfileCard.RATIO
	ratio.Parent = frame
	local body: Frame
	if podiumRim then
		body = box(frame, "Body")
		body.Size = UDim2.fromScale(1, 1)
		Cartoon.paint(body, podiumRim, false).Rotation = 60
		Cartoon.corner(body, UDim.new(0.07, 0))
		Cartoon.outline(body, 4)
	else
		local small = workspace.CurrentCamera.ViewportSize.Y < 500
		body = CardFrame.build(frame, Level.border(first.border, first.level), if small then "Lite" else "Full")
	end

	local inner = box(body, "Inner")
	if podiumRim then
		place(inner, 0.035, 0.0245, 0.93, 0.951)
	else
		place(inner, 0.05, 0.035, 0.9, 0.93)
	end
	Cartoon.paint(inner, { accent[2]:Lerp(Cartoon.WINDOW[1], 0.35), Cartoon.WINDOW[2] })
	Cartoon.corner(inner, UDim.new(0.055, 0))
	Cartoon.outline(inner, 2.5)

	-- Pseudo et niveau.
	local name = Cartoon.label(inner, "Name", first.name, 34, nil, 3)
	name.TextXAlignment = Enum.TextXAlignment.Left
	place(name, 0.05, 0.022, 0.62, 0.075)
	local levelTag = box(inner, "Level")
	place(levelTag, 0.7, 0.025, 0.25, 0.07)
	local levelPaint = Cartoon.paint(levelTag, if rainbow then accent else rim, true) -- dernier rang : bord blanc, texte illisible
	if rainbow and podiumRim then -- le pourtour est pris par la place : l'arc-en-ciel passe sur le niveau
		levelPaint.Color = Badge.RAINBOW
		levelPaint.Rotation = 0
	end
	Cartoon.corner(levelTag, UDim.new(0.35, 0))
	Cartoon.outline(levelTag, 2.5)
	local levelText = Cartoon.label(levelTag, "Text", "", 22)
	place(levelText, 0.08, 0.14, 0.84, 0.62)

	-- Portrait : rayons qui tournent derrière le joueur.
	local art = box(inner, "Art")
	place(art, 0.05, 0.115, 0.9, 0.45)
	Cartoon.paint(art, accent)
	Cartoon.corner(art, UDim.new(0.07, 0))
	Cartoon.outline(art, 3)
	local rays = XPBar.picture(art, XPBar.RAYS, Vector2.zero, 0, 1, { Color3.new(1, 1, 1), accent[1] })
	rays.Position = UDim2.fromScale(0.5, 0.52)
	rays.SizeConstraint = Enum.SizeConstraint.RelativeYY
	rays.Size = UDim2.fromScale(0.98, 0.98)
	rays.ImageTransparency = 0.35
	loop(rays, 18, { Rotation = 360 })
	local portrait = Instance.new("ImageLabel")
	portrait.Name = "Portrait"
	portrait.BackgroundTransparency = 1
	portrait.AnchorPoint = Vector2.new(0.5, 1)
	portrait.Position = UDim2.fromScale(0.5, 1)
	portrait.SizeConstraint = Enum.SizeConstraint.RelativeYY
	portrait.Size = UDim2.fromScale(0.97, 0.97)
	portrait.Image = `rbxthumb://type=AvatarBust&id={first.userId}&w=420&h=420`
	portrait.Parent = art
	if not podiumRim then -- podium : déjà des étincelles autour, et trois cartes affichées en permanence
		Sparkles.twinkle(art, 9, { Color3.new(1, 1, 1), accent[1] }, 2)
	end

	-- Titre, à cheval sur le bas du portrait.
	local ribbonHolder = box(inner, "RibbonHolder")
	ribbonHolder.BackgroundTransparency = 1
	place(ribbonHolder, 0.12, 0.525, 0.76, 0.085)

	-- Vitrine : 3 emplacements.
	local pressed = Signal.new() :: Signal.Signal<number>
	local slots: { { button: TextButton, ring: UIStroke, shown: string? } } = {}
	for i = 1, 3 do
		local button = Instance.new("TextButton")
		button.Name = `Slot{i}`
		button.Text = ""
		button.Interactable = not locked
		button.BorderSizePixel = 0
		place(button, 0.05 + (i - 1) * 0.31, 0.635, 0.28, 0.2)
		button.Parent = inner
		Cartoon.paint(button, Cartoon.ROW)
		Cartoon.corner(button, UDim.new(0.16, 0))
		local ring = Cartoon.outline(button, 3)
		Juice.button(button)
		button.Activated:Connect(function()
			pressed.fire(i)
		end)
		slots[i] = { button = button, ring = ring, shown = nil }
	end

	-- Ses 3 meilleurs chiffres.
	local footer: { TextLabel } = {}
	for i = 1, 3 do
		local cell = box(inner, `Stat{i}`)
		place(cell, 0.05 + (i - 1) * 0.31, 0.865, 0.28, 0.095)
		Cartoon.paint(cell, Cartoon.WINDOW)
		Cartoon.corner(cell, UDim.new(0.3, 0))
		Cartoon.outline(cell, 2)
		local icon = Badge.icon(cell, FOOTER[i], if podiumRim then "Still" else nil)
		place(icon, 0.19, 0.48, 1.05, 1.05)
		footer[i] = Cartoon.label(cell, "Text", "", 22, Cartoon.YELLOW[1])
		place(footer[i], 0.37, 0.16, 0.59, 0.68)
	end

	if podiumRim then -- lu de loin : tout est plus gros, et les chiffres sont sous leur symbole
		place(name, 0.04, 0.004, 0.92, 0.116)
		name.TextXAlignment = Enum.TextXAlignment.Center
		fill(name)
		place(art, 0.04, 0.125, 0.92, 0.37)
		portrait.Position = UDim2.fromScale(0.32, 1)
		rays.Position = UDim2.fromScale(0.32, 0.52)
		place(levelTag, 0.6, 0.15, 0.33, 0.225)
		levelTag.ZIndex = 5
		place(levelText, 0.06, 0.05, 0.88, 0.82)
		fill(levelText)
		place(ribbonHolder, 0.03, 0.445, 0.94, 0.125)
		for i, slot in slots do
			place(slot.button, 0.04 + (i - 1) * 0.315, 0.59, 0.29, 0.195)
			local cell = footer[i].Parent :: Frame
			place(cell, 0.04 + (i - 1) * 0.315, 0.8, 0.29, 0.18)
			place(cell:FindFirstChild("Icon") :: ImageLabel, 0.5, 0.27, 0.6, 0.6)
			place(footer[i], 0.04, 0.5, 0.92, 0.46)
			fill(footer[i])
		end
	end

	-- Reflet qui traverse toute la carte, comme une carte brillante.
	local shine = box(body, "Shine")
	shine.Size = UDim2.fromScale(1, 1)
	shine.ZIndex = 3
	Cartoon.corner(shine, UDim.new(0.07, 0))
	local band = Instance.new("UIGradient")
	band.Rotation = 25
	band.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.4, 1),
		NumberSequenceKeypoint.new(0.5, 0.65),
		NumberSequenceKeypoint.new(0.6, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
	band.Offset = Vector2.new(-1, 0)
	band.Parent = shine
	loop(band, 1.6, { Offset = Vector2.new(1, 0) }, false, 2.2)

	local shownTitle: string? = nil
	local function refresh()
		local info = read()
		levelText.Text = string.format(T.Level, info.level)
		if podiumRim then
			levelText.Text = levelText.Text:gsub(" ", "\n")
		end
		local titleId = info.title
		if titleId ~= shownTitle then
			shownTitle = titleId
			ribbonHolder:ClearAllChildren()
			local ribbon = ProfileCard.ribbon(ribbonHolder, AchievementList.byId[titleId], true)
			ribbon.Size = UDim2.fromScale(1, 1)
			local text = ribbon:FindFirstChild("Text")
			if podiumRim and text and text:IsA("TextLabel") then
				fill(text)
			end
		end
		for i, slot in slots do
			local id = info.showcase[i] or ""
			if id ~= slot.shown then
				local old = slot.button:FindFirstChild("Holder")
				if old then
					old:Destroy()
				end
				local holder = box(slot.button, "Holder")
				holder.BackgroundTransparency = 1
				holder.AnchorPoint = Vector2.new(0.5, 0.5)
				place(holder, 0.5, 0.5, 0.82, 0.82)
				local achievement = AchievementList.byId[id]
				if achievement then
					local medal = Badge.new(holder, achievement, true, false, podiumRim ~= nil)
					medal.AnchorPoint = Vector2.new(0.5, 0.5)
					medal.Position = UDim2.fromScale(0.5, 0.5)
					medal.Size = UDim2.fromScale(1, 1)
					if slot.shown then -- pas à l'ouverture : seulement quand on vient de le choisir
						Sparkles.burst(slot.button, Vector2.new(0.5, 0.5), Cartoon.YELLOW, 4)
					end
				elseif not locked then
					Cartoon.label(holder, "Plus", "+", 48, Cartoon.MUTED)
				end
				slot.shown = id
			end
		end
		footer[1].Text = XPBar.spaced(info.stats[1] or 0)
		footer[2].Text = `x{XPBar.spaced(info.stats[2] or 0)}`
		footer[3].Text = XPBar.spaced(info.stats[3] or 0)
	end
	refresh()

	return {
		frame = frame,
		pressed = pressed,
		refresh = refresh,
		select = function(chosen: number)
			for i, slot in slots do
				slot.ring.Color = if i == chosen then Color3.new(1, 1, 1) else Cartoon.INK
				slot.ring.Thickness = if i == chosen then 4 else 3
			end
		end,
	}
end

return ProfileCard
