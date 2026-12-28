--!strict
-- Textes qui brillent (Controllers/ChestOpening) : les lettres tombent une à une, puis ondulent ; les couleurs coulent d'une
-- lettre à l'autre et un reflet blanc traverse le mot. Tout est calculé à partir du temps t, sans Tween.
--   local word = ShinyText.word(parent, "Title", "LEGENDARY !", 14)
--   ShinyText.draw(word, t, born, look, size) à chaque image ; born : heure où tombe la première lettre, size : hauteur en px.
--   local band = ShinyText.gleam(label) ; ShinyText.sweep(band, t) : le reflet seul, sur un texte ordinaire.
-- Pas de init/start : une boîte à outils pour les écrans, comme Cartoon.

local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")

local Cartoon = require(script.Parent.Cartoon)

local ShinyText = {}

-- colors : les couleurs qui coulent, en boucle ; wave : hauteur de la vague (en parts de lettre) ; shake : tremblement (degrés).
export type Look = { colors: { Color3 }, wave: number, shake: number }
type Letter = { label: TextLabel, scale: UIScale, band: UIGradient, x: number, cell: number }
export type Word = { frame: Frame, scale: UIScale, width: number, letters: { Letter } }

local LETTER = 90 -- taille des lettres avant mise à l'échelle (px ; Roblox ne dépasse pas 100)
local CELL = LETTER * 1.4 -- cadre d'une lettre
local STAGGER = 0.045 -- s entre deux lettres
local DROP = 0.24 -- s : chute d'une lettre
local EVERY, CROSS = 1.9, 0.65 -- le reflet passe toutes les EVERY s, en CROSS s
local SHADE = ColorSequence.new({ -- relief : clair en haut de la lettre, plus sombre en bas
	ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
	ColorSequenceKeypoint.new(0.42, Color3.new(1, 1, 1)),
	ColorSequenceKeypoint.new(0.7, Color3.new(0.86, 0.78, 0.86)),
	ColorSequenceKeypoint.new(1, Color3.new(0.86, 0.78, 0.86)),
})
local BAND = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.34, 1),
	NumberSequenceKeypoint.new(0.5, 0),
	NumberSequenceKeypoint.new(0.66, 1),
	NumberSequenceKeypoint.new(1, 1),
})

-- Couleur à la place u de la boucle (0 à 1, puis ça recommence).
function ShinyText.tint(colors: { Color3 }, u: number): Color3
	local k = u % 1 * #colors
	local i = math.floor(k)
	return colors[i % #colors + 1]:Lerp(colors[(i + 1) % #colors + 1], k - i)
end

-- Ajoute sur un texte sa copie blanche, visible seulement dans une bande en biais : le reflet.
function ShinyText.gleam(label: TextLabel): UIGradient
	local copy = label:Clone()
	copy:ClearAllChildren()
	local limit = label:FindFirstChildOfClass("UITextSizeConstraint")
	if limit then
		limit:Clone().Parent = copy
	end
	copy.Name = "Gleam"
	copy.AnchorPoint, copy.Position, copy.Size = Vector2.zero, UDim2.new(), UDim2.fromScale(1, 1)
	copy.TextColor3 = Color3.new(1, 1, 1)
	copy.Visible = true
	local band = Instance.new("UIGradient")
	band.Rotation = 25
	band.Transparency = BAND
	band.Offset = Vector2.new(-1, 0)
	band.Parent = copy
	copy.Parent = label
	return band
end

-- Place du reflet, de 0 (début du texte) à 1 (fin) ; au-delà, il attend son prochain passage.
local function passing(t: number): number
	return if t < 0 then -1 else t % EVERY / CROSS * 1.6 - 0.3
end

function ShinyText.sweep(band: UIGradient, t: number)
	band.Offset = Vector2.new(passing(t) - 0.5, 0)
end

function ShinyText.word(parent: Instance, name: string, value: string, zindex: number): Word
	local function span(piece: string): number
		return TextService:GetTextSize(piece, LETTER, Enum.Font.FredokaOne, Vector2.new(1e5, 1e5)).X
	end
	local width = math.max(span(value), 1)
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.BackgroundTransparency = 1
	frame.Size = UDim2.fromOffset(width, LETTER)
	frame.ZIndex = zindex
	frame.Visible = false
	local scale = Instance.new("UIScale")
	scale.Parent = frame
	local letters: { Letter } = {}
	local pieces: { { number } } = {}
	if value:find("[\214-\225]") then -- arabe… : les lettres se lient, on garde le mot entier (comme ArenaTitle)
		pieces[1] = { 1, #value }
	else
		for first, last in utf8.graphemes(value) do
			table.insert(pieces, { first, last })
		end
	end
	for _, piece in pieces do
		local first, last = piece[1], piece[2]
		local char = value:sub(first, last)
		if char ~= " " then
			local cell = math.max(CELL, span(char) + CELL - LETTER)
			local label = Cartoon.label(frame, "Letter", char, LETTER, nil, 7)
			label.AutoLocalize = false -- sinon Roblox traduirait chaque lettre comme un mot
			label.TextScaled = false
			label.TextSize = LETTER
			label.AnchorPoint, label.Size = Vector2.new(0.5, 0.5), UDim2.fromOffset(cell, CELL)
			label.ZIndex = #letters + 1
			local shade = Instance.new("UIGradient")
			shade.Rotation = 90
			shade.Color = SHADE
			shade.Parent = label
			local pop = Instance.new("UIScale")
			pop.Parent = label
			table.insert(letters, {
				label = label,
				scale = pop,
				band = ShinyText.gleam(label),
				x = (span(value:sub(1, last)) - span(char) / 2) / width,
				cell = cell,
			})
		end
	end
	frame.Parent = parent
	return { frame = frame, scale = scale, width = width, letters = letters }
end

-- hop : élan donné aux lettres (parts de lettre), par exemple après un appui.
function ShinyText.draw(word: Word, t: number, born: number, look: Look, size: number, hop: ((number) -> number)?)
	local age = t - born
	word.frame.Visible = age > 0
	if age <= 0 then
		return
	end
	word.scale.Scale = math.max(size / LETTER, 0.01)
	local settled = age - #word.letters * STAGGER - DROP
	local light = passing(settled)
	local calm = math.clamp(settled / 0.4, 0, 1) -- la vague ne commence qu'une fois le mot écrit
	for i, letter in word.letters do
		local since = age - (i - 1) * STAGGER
		local fall = math.clamp(since / DROP, 0, 1)
		local near = math.exp(-(((letter.x - light) / 0.13) ^ 2)) -- la lettre se soulève quand le reflet passe
		letter.label.Visible = since > 0
		letter.scale.Scale = 2.3
			- 1.3 * TweenService:GetValue(fall, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
			+ 0.12 * near
		local lift = look.wave * calm * math.sin(t * 4.6 - i * 0.75) - 0.07 * near - (if hop then hop(i) else 0)
		letter.label.Position = UDim2.fromScale(letter.x, 0.5 + lift)
		letter.label.Rotation = 26 * (1 - fall) * (if i % 2 == 0 then 1 else -1)
			+ look.shake * math.sin(t * 47 + i * 2.1) * math.sin(t * 5.3 + i)
		letter.label.TextColor3 = ShinyText.tint(look.colors, letter.x * 0.75 - t * 0.45)
		letter.band.Offset = Vector2.new((light - letter.x) * word.width / letter.cell, 0)
	end
end

-- Largeur du mot à l'écran pour des lettres d'un pixel de haut : sert à le faire tenir dans une largeur donnée.
function ShinyText.ratio(word: Word): number
	return word.width / LETTER
end

return ShinyText
