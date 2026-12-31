--!strict
-- Hub : menu de gauche. Cinq boutons l'un sous l'autre (PASS, MA CARTE, SHOP, SUCCÈS, INVITER), puis deux petites tuiles
-- côte à côte (AIDE, TON AVIS), chacun avec son pictogramme. Le cadeau est à droite de PASS.
-- Chaque fenêtre crée le sien : HubButtons.new(gui, "Shop", …).
-- Pas de init/start : une boîte à outils, comme Controllers/Cartoon.
-- Pictogrammes : une seule planche, faite par art/menu-hub/exporter.py.

local Cartoon = require(script.Parent.Cartoon)
local Juice = require(script.Parent.Juice)

local HubButtons = {}

local SHEET = "rbxassetid://123335073308502" -- art/menu-hub/pictogrammes.png
local CELL = 256 -- px
local COLUMNS = 4
local ICONS = { -- même ordre que ORDRE dans exporter.py
	"Pass",
	"Profile",
	"Shop",
	"Achievements",
	"Help",
	"Feedback",
	"Ball",
	"Heart",
	"Cards",
	"Flame",
	"Keys",
	"Star",
}

-- Leur mouvement (Juice.alive).
local MOVES: { [string]: Juice.Move } = {
	Pass = "Swing",
	Profile = "Swing",
	Shop = "Hop",
	Achievements = "Beat",
	Help = "Swing",
	Feedback = "Hop",
	Ball = "Hop",
	Heart = "Beat",
	Cards = "Swing",
	Flame = "Flame",
	Keys = "Hop",
	Star = "Turn",
}

-- Tailles en part de la hauteur de l'écran.
local WIDTH = 0.287
local PILL = 0.087 -- hauteur d'un bouton
local TILE = 0.113 -- hauteur d'une tuile
local COMPACT = 1.15 -- téléphone en paysage : plus gros, pour le doigt
local HEIGHT = 0.629 -- du haut de PASS au bas des tuiles
type Slot = { y: number, right: boolean?, tile: boolean?, beside: boolean? } -- y : milieu du bouton, 0 = haut du menu
local SLOTS: { [string]: Slot } = {
	Pass = { y = 0.044 },
	Gift = { y = 0.044, beside = true }, -- petit carré à droite de PASS ; son dessin est posé par Controllers/GiftMenu
	Profile = { y = 0.147 },
	Group = { y = 0.147, beside = true }, -- sous le cadeau ; élargi par Controllers/GroupButton
	Shop = { y = 0.25 },
	Achievements = { y = 0.353 },
	Invite = { y = 0.456 }, -- Controllers/InviteButton ; absent si Roblox refuse les invitations
	Help = { y = 0.572, tile = true },
	Feedback = { y = 0.572, tile = true, right = true },
}

-- Pictogramme de la planche, carré, à placer par celui qui l'appelle (taille en part de la hauteur du parent).
function HubButtons.icon(parent: Instance, name: string): ImageLabel
	local index = (table.find(ICONS, name) or 1) - 1
	local image = Instance.new("ImageLabel")
	image.Name = "Icon"
	image.BackgroundTransparency = 1
	image.Image = SHEET
	image.ImageRectSize = Vector2.new(CELL, CELL)
	image.ImageRectOffset = Vector2.new(index % COLUMNS, index // COLUMNS) * CELL
	image.AnchorPoint = Vector2.new(0.5, 0.5)
	image.SizeConstraint = Enum.SizeConstraint.RelativeYY
	image.Parent = parent
	Juice.alive(image, MOVES[name])
	return image
end

-- Titre d'une fenêtre, avec le pictogramme de son bouton ; `width` : jusqu'où il va, en part du bandeau.
function HubButtons.title(header: Instance, name: string, text: string, width: number): TextLabel
	local icon = HubButtons.icon(header, name)
	icon.Position = UDim2.fromScale(0.05, 0.5)
	icon.Size = UDim2.fromScale(1.12, 1.12)
	return Cartoon.title(header, text, 0.095, width - 0.095)
end

function HubButtons.new(gui: ScreenGui, slot: string, text: string, pair: Cartoon.Pair, compact: boolean): TextButton
	local at = SLOTS[slot]
	local zoom = if compact then COMPACT else 1
	local middle = if compact then 0.37 else 0.46 -- plus haut sur téléphone : le joystick est juste en dessous
	-- Une ligne du menu, large comme un bouton ; une tuile n'en prend qu'un côté.
	local line = Instance.new("Frame")
	line.Name = slot
	line.BackgroundTransparency = 1
	line.AnchorPoint = Vector2.new(0, 0.5)
	line.SizeConstraint = Enum.SizeConstraint.RelativeYY
	line.Size = UDim2.fromScale(WIDTH * zoom, (if at.tile then TILE else PILL) * zoom)
	line.Position = UDim2.new(0, 14, middle + (at.y - HEIGHT / 2) * zoom, 0)
	line.Parent = gui
	local b = Cartoon.button(line, "Open" .. slot, text, pair, if at.beside then 48 else 24)
	local x = if at.right then 1 else 0
	b.AnchorPoint = Vector2.new(x, 0)
	b.Position = UDim2.fromScale(x, 0)
	b.Size = UDim2.fromScale(if at.tile then 0.47 else 1, 1)

	if at.beside then
		b.SizeConstraint = Enum.SizeConstraint.RelativeYY
		b.AnchorPoint = Vector2.new(0.5, 0.5) -- grossit autour de son milieu
		b.Position = UDim2.fromScale(1.08 + PILL / WIDTH / 2, 0.5)
		local emoji = b:FindFirstChild("Label") :: TextLabel
		emoji.Size = UDim2.fromScale(0.9, 0.72)
		return b
	end

	local label = b:FindFirstChild("Label") :: TextLabel
	label.Parent = nil
	local icon = HubButtons.icon(b, if slot == "Invite" then "Heart" else slot)
	label.Parent = b -- après l'icône : le texte passe dessus
	if at.tile then
		icon.Position = UDim2.fromScale(0.5, 0.3)
		icon.Size = UDim2.fromScale(0.95, 0.95)
		label.Position = UDim2.fromScale(0.5, 0.74)
		label.Size = UDim2.fromScale(0.84, 0.32)
	else
		icon.Position = UDim2.fromScale(0.15, 0.42)
		icon.Size = UDim2.fromScale(1.5, 1.5)
		label.Position = UDim2.fromScale(0.65, 0.44)
		label.Size = UDim2.fromScale(0.6, 0.56)
	end
	return b
end

return HubButtons
