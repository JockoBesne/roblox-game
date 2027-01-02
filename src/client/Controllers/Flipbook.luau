--!strict
-- Effets dessinés image par image, pour les écrans (les ParticleEmitter ne s'y dessinent pas) : planches blanches de
-- 16 cases, déjà publiées pour les auras et les traînées (art/auras, art/trainees/images.json), teintées ici.
-- Pas de init/start : une boîte à outils (Controllers/CardFace, Controllers/CardReveal).

local Cartoon = require(script.Parent.Cartoon)

local Flipbook = {}

local CELL, COUNT = 256, 16

export type Sheet = "Wind" | "Tornado" | "Slash" | "Ice" | "Bolt" | "Arcs" | "Flame" | "Smoke"
local SHEETS: { [Sheet]: string } = {
	Wind = "rbxassetid://101704439358361", -- énergie qui tourne, en boucle
	Tornado = "rbxassetid://130674164643249",
	Slash = "rbxassetid://79579085276751",
	Ice = "rbxassetid://78411584396654", -- les cristaux poussent (0 à 6), puis éclatent
	Bolt = "rbxassetid://126844500956339", -- foudre qui tombe
	Arcs = "rbxassetid://112122252599735", -- 16 petits éclairs différents
	Flame = "rbxassetid://93882541118871",
	Smoke = "rbxassetid://74900053434998", -- en boucle
}
-- Souffle d'énergie (image seule, 1024 px).
local BLAST = "rbxassetid://76123947574253"

Flipbook.FLAME = SHEETS["Flame" :: Sheet] -- aussi pour les particules de Controllers/TutorialWorlds
Flipbook.IMAGES = { BLAST } -- à charger d'avance
for _, image in SHEETS do
	table.insert(Flipbook.IMAGES, image)
end

local function image(
	parent: Instance,
	id: string,
	x: number,
	y: number,
	size: number,
	z: number,
	colors: Cartoon.Pair
): ImageLabel
	local label = Instance.new("ImageLabel")
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.BackgroundTransparency = 1
	label.Image = id
	label.Position = UDim2.fromScale(x, y)
	label.Size = UDim2.fromScale(size, size)
	label.SizeConstraint = Enum.SizeConstraint.RelativeXX
	label.ZIndex = z
	label.Parent = parent
	local tint = Instance.new("UIGradient")
	tint.Rotation = 90
	tint.Color = ColorSequence.new(colors[1], colors[2])
	tint.Parent = label
	return label
end

local function show(label: ImageLabel, step: number)
	label.ImageRectOffset = Vector2.new(step % 4, step // 4) * CELL
end

-- Joue une planche centrée en (x, y), de côté `size` × la largeur du parent. Une fois (puis détruite) ou en boucle
-- jusqu'à la destruction du parent.
function Flipbook.play(
	parent: Instance,
	sheet: Sheet,
	x: number,
	y: number,
	size: number,
	z: number,
	colors: Cartoon.Pair,
	rate: number,
	loop: boolean?
): ImageLabel
	local label = image(parent, SHEETS[sheet], x, y, size, z, colors)
	label.ImageRectSize = Vector2.new(CELL, CELL)
	local first = if loop then math.random(0, COUNT - 1) else 0
	show(label, first)
	task.spawn(function()
		local start = os.clock()
		while label.Parent do -- pas IsDescendantOf(game) : la carte est dessinée avant d'être posée à l'écran
			local step = math.floor((os.clock() - start) * rate)
			if step >= COUNT and not loop then
				label:Destroy()
				return
			end
			show(label, (first + step) % COUNT)
			task.wait(1 / rate)
		end
	end)
	return label
end

-- Un petit éclair au hasard, visible `time` secondes.
function Flipbook.arc(parent: Instance, x: number, y: number, size: number, colors: Cartoon.Pair, time: number)
	local label = image(parent, SHEETS["Arcs" :: Sheet], x, y, size, 1, colors)
	label.ImageRectSize = Vector2.new(CELL, CELL)
	label.Rotation = math.random(0, 360)
	show(label, math.random(0, COUNT - 1))
	task.delay(time, label.Destroy, label)
end

function Flipbook.blast(parent: Instance, size: number, colors: Cartoon.Pair): ImageLabel
	return image(parent, BLAST, 0.5, 0.5, size, 1, colors)
end

return Flipbook
