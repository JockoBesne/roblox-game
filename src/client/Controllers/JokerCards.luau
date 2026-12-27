--!strict
-- Les deux cartes Joker tenues, sous les cœurs : versions miniatures des cartes bonus (couleurs et effets de
-- Controllers/CardFace). Épique : éclairs ; légendaire : flammes. Case libre : emplacement sombre avec une étoile.
-- Lit les attributs Joker, Joker2 et ceux des cartes (Phoenix…) du joueur (BonusData.heldJokers).
-- Pas de init/start : une boîte à outils pour Controllers/HUD.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local BonusData = require(ReplicatedStorage.Shared.BonusData)
local CardArt = require(ReplicatedStorage.Shared.CardArt)
local CardFace = require(script.Parent.CardFace)
local Cartoon = require(script.Parent.Cartoon)
local Texts = require(ReplicatedStorage.Shared.Texts)
local Flipbook = require(script.Parent.Flipbook)
local Sparkles = require(script.Parent.Sparkles)
local XPBar = require(script.Parent.XPBar)

local JokerCards = {}

local WIDTH, HEIGHT = 96, 72 -- px
local GAP = 14
local FIRE: Cartoon.Pair = { Color3.fromHex("ff4a1f"), Color3.fromHex("ffe98a") }

type Slot = { frame: Frame, scale: UIScale, content: Frame?, id: string, light: Cartoon.Pair }

local function box(parent: Instance, name: string, zindex: number): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BorderSizePixel = 0
	f.Size = UDim2.fromScale(1, 1)
	f.ZIndex = zindex
	f.Parent = parent
	return f
end

-- Case libre, toujours dessous : la carte se pose dessus.
local function makeSlot(row: Frame, index: number): Slot
	local holder = box(row, "Joker" .. index, 1)
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.BackgroundTransparency = 1
	holder.Position = UDim2.fromOffset(WIDTH / 2 + (index - 1) * (WIDTH + GAP), HEIGHT / 2)
	holder.Size = UDim2.fromOffset(WIDTH, HEIGHT)
	holder.Rotation = if index == 1 then -2 else 2 -- posées à la main
	local empty = box(holder, "Empty", 1)
	Cartoon.paint(empty, Cartoon.WINDOW)
	empty.BackgroundTransparency = 0.45
	Cartoon.corner(empty, UDim.new(0, 12))
	Cartoon.outline(empty, 2.5).Transparency = 0.35
	local star = XPBar.picture(empty, XPBar.STAR, Vector2.new(WIDTH / 2, 27), 26, 2, Cartoon.VIOLET)
	star.ImageTransparency = 0.35
	local tag = Cartoon.label(empty, "Tag", Texts.Joker, 14, Cartoon.MUTED, 0)
	tag.Position = UDim2.fromOffset(0, 45)
	tag.Size = UDim2.new(1, 0, 0, 15)
	tag.TextTransparency = 0.25
	tag.ZIndex = 2
	local scale = Instance.new("UIScale")
	scale.Parent = holder
	return { frame = holder, scale = scale, content = nil, id = "", light = Cartoon.VIOLET }
end

-- Effets autour de la carte tenue, jusqu'à ce qu'elle s'en aille.
local function aura(content: Frame, legendary: boolean, light: Cartoon.Pair, shown: () -> boolean)
	local around = box(content, "Aura", if legendary then 1 else 6)
	around.BackgroundTransparency = 1
	task.spawn(function()
		while around.Parent do
			if not shown() then
				task.wait(0.5)
				continue
			end
			local side = if math.random() < 0.5 then 0 else 1
			if legendary then
				Flipbook.play(around, "Flame", side, 0.15 + math.random() * 0.7, 0.42, 1, FIRE, 20)
				task.wait(0.22 + math.random() * 0.2)
			else
				Flipbook.arc(around, side, math.random(), 0.36, light, 0.09)
				task.wait(0.5 + math.random() * 0.9)
			end
		end
	end)
end

local function makeCard(slot: Slot, bonus: BonusData.Bonus, shown: () -> boolean): Frame
	local look = CardFace.LOOKS[bonus.rarity]
	local content = box(slot.frame, "Card", 2)
	content.BackgroundTransparency = 1
	local body = box(content, "Body", 2)
	Cartoon.paint(body, look.rim, true)
	Cartoon.corner(body, UDim.new(0, 12))
	Cartoon.outline(body, 3)
	local scene = box(body, "Scene", 1)
	scene.Position = UDim2.fromOffset(5, 5)
	scene.Size = UDim2.new(1, -10, 1, -15)
	Cartoon.paint(scene, look.scene)
	Cartoon.corner(scene, UDim.new(0, 8))
	Cartoon.outline(scene, 1.5)
	local art = Instance.new("ImageLabel")
	art.Name = "Art"
	art.BackgroundTransparency = 1
	art.Image = CardArt[bonus.id] or ""
	art.ScaleType = Enum.ScaleType.Crop
	art.Size = UDim2.fromScale(1, 1)
	art.ZIndex = 2
	art.Parent = scene
	Cartoon.corner(art, UDim.new(0, 8))

	local ribbon = box(body, "Ribbon", 4)
	ribbon.AnchorPoint = Vector2.new(0.5, 0.5)
	ribbon.Position = UDim2.new(0.5, 0, 1, -11)
	ribbon.Size = UDim2.new(1, 8, 0, 20)
	Cartoon.paint(ribbon, look.ribbon, true)
	Cartoon.corner(ribbon, UDim.new(0, 7))
	Cartoon.outline(ribbon, 2)
	local name = Cartoon.label(ribbon, "BonusName", bonus.name, 14, nil, 1.5)
	name.AnchorPoint = Vector2.new(0.5, 0.5)
	name.Position = UDim2.fromScale(0.5, 0.43)
	name.Size = UDim2.new(1, -8, 0, 15)

	aura(content, bonus.rarity == "Legendary", look.light, shown)
	return content
end

local function update(slot: Slot, id: string, shown: () -> boolean)
	local animated = shown()
	if slot.id == id then
		return
	end
	slot.id = id
	local old = slot.content
	slot.content = nil
	local bonus = BonusData.byId[id]
	if old then
		old:Destroy()
		if animated and not bonus then -- utilisée : son pouvoir se libère
			local colors = slot.light
			local blast = Flipbook.blast(slot.frame, 0.6, colors)
			TweenService:Create(blast, TweenInfo.new(0.6, Enum.EasingStyle.Quint), { Size = UDim2.fromScale(2.4, 2.4) })
				:Play()
			TweenService:Create(blast, TweenInfo.new(0.6), { ImageTransparency = 1 }):Play()
			task.delay(0.65, blast.Destroy, blast)
			Sparkles.burst(slot.frame, Vector2.new(0.5, 0.5), colors, 7)
		end
	end
	if bonus then
		local card = makeCard(slot, bonus, shown)
		slot.light = CardFace.LOOKS[bonus.rarity].light
		slot.content = card
		if animated then
			slot.scale.Scale = 2.1
			TweenService
				:Create(slot.scale, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
				:Play()
			task.delay(0.2, function()
				if card.Parent then
					Sparkles.burst(slot.frame, Vector2.new(0.5, 0.5), slot.light, 7)
				end
			end)
		end
	end
end

-- Pose les deux cases dans `row` et les tient à jour ; `shown` : dit si l'interface est à l'écran.
function JokerCards.build(row: Frame, shown: () -> boolean)
	local player = Players.LocalPlayer
	local slots = { makeSlot(row, 1), makeSlot(row, 2) }
	local function refresh()
		for index, id in BonusData.heldJokers(player) do
			update(slots[index], id, shown)
		end
	end
	for _, attribute in BonusData.jokerSlots do
		player:GetAttributeChangedSignal(attribute):Connect(refresh)
	end
	-- L'effet d'une carte peut s'éteindre sans que sa case change (Phénix consommé).
	for _, bonus in BonusData.list do
		if BonusData.isJoker(bonus) then
			player:GetAttributeChangedSignal(bonus.id):Connect(refresh)
		end
	end
	refresh()
end

return JokerCards
