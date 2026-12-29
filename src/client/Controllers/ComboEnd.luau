--!strict
-- Fin de mon combo (issue #362), au-dessus de ma tête : le total défile façon machine à sous, puis le mot du meilleur palier
-- atteint claque avec des étincelles (« AURA FARMER! » et « x27 »). Si une balle l'a cassé, le chiffre se brise d'abord.
-- Affichage et son seulement, appelé par Controllers/Combo ; un nouveau combo ne l'arrête qu'à partir de x5 : une
-- balle frôle souvent le joueur juste après la touche, on ne verrait jamais la fin.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local CharacterFx = require(script.Parent.CharacterFx)
local ComboFx = require(script.Parent.ComboFx)
local ComboSteps = require(ReplicatedStorage.Shared.Util.ComboSteps)
local Sounds = require(script.Parent.Sounds)
local Texts = require(ReplicatedStorage.Shared.Texts)

local ComboEnd = {}

-- Mêmes valeurs que dans art/sons/combos.py (son « End ») : changer les deux ensemble.
local STEPS = 9 -- crans du total
local LAST_STEP = 0.53 -- secondes : dernier cran…
local WORD = 0.7 -- …puis le mot claque
local CURVE = 0.72 -- les crans sont de plus en plus serrés

local BREAK = 0.35 -- secondes : le chiffre se brise, avant le total
local STAY = 1.35 -- le mot reste jusque-là…
local FADE = 0.15 -- …puis s'efface

-- Couleurs du palier d'un combo : dégradé, contour, couleur des étincelles, effet autour.
export type Paint = (combo: number) -> (ColorSequence, Color3, Color3, ComboFx.Style?)

local token = 0
local current: BillboardGui? = nil

local function label(parent: Instance, name: string, y: number, height: number): TextLabel
	local text = Instance.new("TextLabel")
	text.Name = name
	text.BackgroundTransparency = 1
	text.AnchorPoint = Vector2.new(0.5, 0.5)
	text.Position = UDim2.fromScale(0.5, y)
	text.Size = UDim2.fromScale(1, height)
	text.Font = Enum.Font.GothamBlack
	text.TextScaled = true
	text.TextColor3 = Color3.new(1, 1, 1)
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Parent = text
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 90
	gradient.Parent = text
	text.Parent = parent
	return text
end

local function color(text: TextLabel, colors: ColorSequence, stroke: Color3)
	local gradient, outline = text:FindFirstChildOfClass("UIGradient"), text:FindFirstChildOfClass("UIStroke")
	if gradient and outline then
		gradient.Color = colors
		outline.Color = stroke
	end
end

-- Arrive en grand et retombe à sa taille.
local function slam(text: TextLabel, from: number, seconds: number, style: Enum.EasingStyle)
	local scale = text:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
	scale.Parent = text
	scale.Scale = from
	TweenService:Create(scale, TweenInfo.new(seconds, style, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end

-- Le chiffre se coupe en deux morceaux qui tombent chacun de leur côté.
local function shatter(gui: BillboardGui, combo: number, paint: Paint)
	local colors, stroke = paint(combo)
	for side = -1, 1, 2 do
		local half = Instance.new("Frame")
		half.Name = "Half"
		half.BackgroundTransparency = 1
		half.ClipsDescendants = true
		half.AnchorPoint = Vector2.new(0.5, 0.5)
		half.Position = UDim2.fromScale(0.5 + side * 0.25, 0.55)
		half.Size = UDim2.fromScale(0.5, 0.66)
		half.Parent = gui
		local text = label(half, "Count", 0.5, 1)
		text.Position = UDim2.fromScale(if side < 0 then 1 else 0, 0.5)
		text.Size = UDim2.fromScale(2, 1)
		text.Text = string.format(Texts.ComboMultiplier, combo)
		color(text, colors, stroke)
		TweenService:Create(half, TweenInfo.new(BREAK, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Position = UDim2.fromScale(0.5 + side * 0.4, 1.15),
		}):Play()
		local fade = TweenInfo.new(BREAK, Enum.EasingStyle.Quart, Enum.EasingDirection.In)
		TweenService:Create(text, fade, { TextTransparency = 1 }):Play() -- pas de rotation : ClipsDescendants ne couperait plus le chiffre
		local outline = text:FindFirstChildOfClass("UIStroke")
		if outline then
			TweenService:Create(outline, fade, { Transparency = 1 }):Play()
		end
	end
end

-- La fin est à l'écran : le compteur du nouveau combo attend.
function ComboEnd.playing(): boolean
	return current ~= nil and current.Parent ~= nil
end

function ComboEnd.stop()
	token += 1
	if current then
		current:Destroy()
		current = nil
		Sounds.stop("ComboEnd")
	end
end

-- `size` et `offset` : ceux du compteur au moment où il disparaît. `total` : false = trop petit, il se brise seulement.
-- `done` : appelé quand la fin est passée, pas si elle a été arrêtée.
function ComboEnd.play(
	head: BasePart,
	combo: number,
	size: UDim2,
	offset: Vector3,
	broken: boolean,
	total: boolean,
	paint: Paint,
	done: () -> ()
)
	ComboEnd.stop()
	local mine = token
	local gui = Instance.new("BillboardGui")
	gui.Name = "ComboEnd"
	gui.Size = size
	gui.StudsOffset = offset
	gui.AlwaysOnTop = true
	gui.Parent = head
	current = gui

	-- Attend l'instant `at` ; false si un nouveau combo a pris la place ou si le personnage a disparu.
	local start = os.clock()
	local function reach(at: number): boolean
		local left = start + at - os.clock()
		if left > 0 then
			task.wait(left)
		end
		return token == mine and gui.Parent ~= nil
	end

	task.spawn(function()
		if broken then
			Sounds.play("ComboBreak")
			shatter(gui, combo, paint)
			if not reach(BREAK) then
				return
			end
			gui:ClearAllChildren()
		end
		if total then
			start = os.clock()
			Sounds.play("ComboEnd")
			local count = label(gui, "Count", 0.55, 0.66)
			for step = 1, STEPS do
				if not reach(LAST_STEP * ((step - 1) / (STEPS - 1)) ^ CURVE) then
					return
				end
				local value = ComboSteps.count(combo, step, STEPS)
				local colors, stroke = paint(value)
				color(count, colors, stroke)
				count.Text = string.format(Texts.ComboMultiplier, value)
				slam(count, 1.25, 0.1, Enum.EasingStyle.Quad)
			end
			if not reach(WORD) then
				return
			end
			local colors, stroke, glow, style: ComboFx.Style? = paint(combo)
			local streak = ComboSteps.crossed(ComboSteps.sorted(Texts.ComboStreaks), 0, combo)
			local final = Instance.new("Frame") -- porte l'effet du palier, qui revient autour du mot
			final.Name = "Final"
			final.BackgroundTransparency = 1
			final.Size = UDim2.fromScale(1, 1)
			final.Parent = gui
			local word = label(final, "Word", 0.27, 0.5)
			word.Text = Texts.ComboStreaks[streak] or Texts.ComboStreaks[500]
			color(word, colors, stroke)
			word.Rotation = -4
			word.Position, word.Size = UDim2.fromScale(0.5, 0.2), UDim2.fromScale(1.5, 0.62)
			count.Position, count.Size = UDim2.fromScale(0.5, 0.75), UDim2.fromScale(1, 0.42)
			count.Parent = final
			ComboFx.set(final, style, glow)
			ComboFx.power(final, 0.5)
			slam(word, 2.2, 0.3, Enum.EasingStyle.Back)
			slam(count, 1.6, 0.3, Enum.EasingStyle.Back)
			CharacterFx.sparks(head.Position + offset, math.min(14 + combo // 5, 34), glow)
			if not reach(STAY) then
				return
			end
			local fade = TweenInfo.new(FADE)
			for _, text in { word, count } do
				TweenService:Create(text, fade, { TextTransparency = 1 }):Play()
				local outline = text:FindFirstChildOfClass("UIStroke")
				if outline then
					TweenService:Create(outline, fade, { Transparency = 1 }):Play()
				end
			end
			if not reach(STAY + FADE) then
				return
			end
		end
		gui:Destroy()
		current = nil
		done()
	end)
end

return ComboEnd
