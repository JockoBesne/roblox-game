--!strict
-- Cadre de la carte du joueur, de la même famille que la barre d'XP (Controllers/XPBar) et la bordure du portrait
-- (Controllers/AvatarFrame) : les 19 rangs, leurs couleurs et leurs dessins. Ailes aux coins du haut, ornements aux coins du
-- bas, gemme (50 et plus) ou couronne (100 et plus) au sommet, flammes derrière le bord haut, particules sur les côtés,
-- dessins qui font le tour du cadre (350 et plus).
-- CardFrame.build(stage, niveau, mode) remplit `stage` (aux proportions de la carte) et rend le pourtour, à remplir ; les
-- ornements dépassent de `stage` d'un quart de sa largeur environ, à prévoir par l'appelant.
-- Tout est en parts de la largeur : la grande carte (ProfileCard) et les cases du choix (Profile) sont identiques.
-- Pas de init/start : une boîte à outils.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local AvatarFrame = require(script.Parent.AvatarFrame)
local Cartoon = require(script.Parent.Cartoon)
local Level = require(ReplicatedStorage.Shared.Util.Level)
local XPBar = require(script.Parent.XPBar)

local CardFrame = {}

local ROOT = Vector2.new(0.1, 0.72) -- attache d'un ornement dans son dessin, en parts (Controllers/XPBar)
local FRONT = 5 -- devant la carte et son reflet
local LAP = 14 -- s, tour complet du cadre
local GRAINS = 5 -- particules par côté

-- Full : la grande carte ; Lite : sans particules (téléphone, cases débloquées) ; Still : rien ne bouge (verrouillées).
export type Mode = "Full" | "Lite" | "Still"

-- Point du pourtour, en parts de la carte ; share : 0 à 1, depuis le coin en haut à gauche, dans le sens des aiguilles.
local function around(share: number): UDim2
	local d = share % 1 * 2 * (0.7 + 1) -- largeur 0,7, hauteur 1
	if d < 0.7 then
		return UDim2.fromScale(d / 0.7, 0)
	elseif d < 1.7 then
		return UDim2.fromScale(1, d - 0.7)
	elseif d < 2.4 then
		return UDim2.fromScale(1 - (d - 1.7) / 0.7, 1)
	end
	return UDim2.fromScale(0, 1 - (d - 2.4))
end

-- `bold` : ornements grossis, pour une petite carte (cases du choix).
function CardFrame.build(stage: GuiObject, level: number, mode: Mode, bold: boolean?): Frame
	local big = if bold then 1.7 else 1
	local rank = Level.rank(level)
	local look = XPBar.look(level)
	local rim, accent, rainbow = XPBar.colors(level)
	local still = mode == "Still" or GuiService.ReducedMotionEnabled
	local tweens: { Tween } = {}
	local function loop(target: Instance, seconds: number, goal: { [string]: any }, reverses: boolean, delay: number?)
		if still then
			return
		end
		local style = if reverses then Enum.EasingStyle.Sine else Enum.EasingStyle.Linear
		local info = TweenInfo.new(seconds, style, Enum.EasingDirection.InOut, -1, reverses, delay or 0)
		local tween = TweenService:Create(target, info, goal)
		tween:Play()
		table.insert(tweens, tween)
	end
	local function spin(paint: UIGradient)
		if rainbow then
			paint.Color = XPBar.RAINBOW
			loop(paint, 4, { Rotation = paint.Rotation + 360 }, false)
		end
	end
	local function box(parent: Instance, name: string, zindex: number): Frame
		local f = Instance.new("Frame")
		f.Name = name
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.BackgroundTransparency = 1
		f.BorderSizePixel = 0
		f.Position = UDim2.fromScale(0.5, 0.5)
		f.Size = UDim2.fromScale(1, 1)
		f.ZIndex = zindex
		f.Parent = parent
		return f
	end
	-- Dessin carré ; x, y en parts de la carte, size en part de sa largeur.
	local function draw(
		parent: Instance,
		sprite: { number },
		x: number,
		y: number,
		size: number,
		zindex: number,
		colors: Cartoon.Pair,
		flip: boolean?
	): (ImageLabel, UIGradient)
		local image, tint = XPBar.picture(parent, sprite, Vector2.zero, 0, zindex, colors, flip)
		image.SizeConstraint = Enum.SizeConstraint.RelativeXX
		image.Position = UDim2.fromScale(x, y)
		image.Size = UDim2.fromScale(size, size)
		return image, tint
	end
	-- Ornement qui part du point x, y vers l'extérieur ; turn : degrés vers le haut, flap : battement.
	local function ornament(
		parent: Instance,
		sprite: { number },
		x: number,
		y: number,
		size: number,
		turn: number,
		colors: Cartoon.Pair,
		side: number,
		zindex: number,
		flap: number
	)
		local pivot = box(parent, "Pivot", zindex)
		pivot.SizeConstraint = Enum.SizeConstraint.RelativeXX
		pivot.Position = UDim2.fromScale(0.5 + side * x, y)
		pivot.Size = UDim2.fromScale(size, size)
		pivot.Rotation = -side * turn
		local _, tint = draw(pivot, sprite, 0.5 + side * (0.5 - ROOT.X), 1 - ROOT.Y, 1, zindex, colors, side < 0)
		spin(tint)
		if flap > 0 then
			loop(pivot, 1.5 + rank * 0.02, { Rotation = -side * (turn + flap) }, true)
		end
	end

	-- Derrière la carte : créé avant elle, donc dessous (même ZIndex, fenêtres en Global comme en Sibling).
	local back = box(stage, "FrameBack", 1)
	if rank >= 3 then
		local glow = draw(back, XPBar.GLOW, 0.5, 0.42, 1.7 + rank * 0.02, 1, accent)
		glow.ImageTransparency = 0.55
		loop(glow, 1.6, { ImageTransparency = 0.25 }, true)
	end
	local flames: { ImageLabel } = {}
	if look.fire then
		local white = Color3.new(1, 1, 1)
		for i, colors in { { accent[2], accent[1] }, { accent[1], accent[1]:Lerp(white, 0.2) } } do
			local fire = XPBar.fire(back, { colors[1], colors[2] })
			fire.AnchorPoint = Vector2.new(0.5, 1)
			fire.Position = UDim2.fromScale(0.5, 0.03)
			fire.Size = UDim2.fromScale(0.94, (look.fire * (if i == 1 then 1.25 else 0.5) + 14) / 420 * big)
			if rainbow then
				(fire:FindFirstChildOfClass("UIGradient") :: UIGradient).Color = XPBar.RAINBOW;
				(fire:FindFirstChildOfClass("UIGradient") :: UIGradient).Rotation = 0
			end
			flames[i] = fire
		end
	end
	for _, side in { -1, 1 } do
		if look.tip then
			ornament(back, look.tip, 0.42, 0.95, (0.24 + rank * 0.004) * big, -62, rim, side, 1, 0)
		end
		for _, wing in look.wings do
			local colors = if wing.accent then accent else rim
			local size = (0.21 + wing.size * 0.0011) * big
			ornament(back, wing.sprite, 0.4, 0.07, size, 14 + wing.turn, colors, side, 1, 2 + rank * 0.25)
		end
	end

	-- Le pourtour : métal du rang en biais, filet de la couleur d'accent.
	local body = box(stage, "Body", 1)
	body.BackgroundTransparency = 0
	body.BackgroundColor3 = Color3.new(1, 1, 1)
	local paint = Cartoon.paint(body, rim, false)
	paint.Rotation = 60
	spin(paint)
	Cartoon.corner(body, UDim.new(0.07, 0))
	Cartoon.outline(body, if bold then 2.5 else 4)
	if rank >= 2 then
		local fillet = box(body, "Fillet", 1)
		fillet.BackgroundTransparency = 0
		fillet.BackgroundColor3 = Color3.new(1, 1, 1)
		fillet.Size = UDim2.fromScale(0.935, 0.9545)
		Cartoon.paint(fillet, accent)
		Cartoon.corner(fillet, UDim.new(0.062, 0))
		Cartoon.outline(fillet, if bold then 1 else 2)
	end

	-- Devant : gemme ou couronne au sommet, petite gemme au pied.
	if rank >= 5 then
		local crowned = rank >= 10
		local y = if crowned then -0.055 * big else -0.005
		local size = (if crowned then 0.25 + (rank - 10) * 0.005 else 0.15) * big
		local crest = draw(
			stage,
			if crowned then XPBar.CROWN else XPBar.GEM,
			0.5,
			y,
			size,
			FRONT,
			if crowned then Cartoon.YELLOW else accent
		)
		loop(crest, 1, { Position = UDim2.fromScale(0.5, y - 0.012) }, true)
		draw(stage, XPBar.GEM, 0.5, 0.995, 0.11 * big, FRONT, accent)
	end

	-- Particules qui montent le long des côtés, hors de la carte.
	if look.spark and mode == "Full" and not still then
		for i = 1, GRAINS * 2 do
			local side = if i % 2 == 0 then 1 else -1
			local x = 0.5 + side * (0.55 + i * 3 % 5 * 0.025)
			local y = 0.35 + i * 0.618 % 1 * 0.55
			local grain, tint = draw(stage, look.spark, x, y, 0.07 + rank * 0.002, FRONT, accent)
			if rainbow then
				tint.Color = XPBar.RAINBOW
			end
			loop(grain, 2.2 + i * 3 % 4 * 0.4, {
				Position = UDim2.fromScale(x + side * 0.05, y - 0.22),
				ImageTransparency = 1,
				Rotation = 40 * (i % 3 - 1),
			}, false, i * 0.3)
		end
	end

	-- Ronde : 2 dessins (350) à 4 (500) qui suivent le bord.
	local moons: { ImageLabel } = {}
	if look.orbit then
		for i = 1, math.min(rank - 13, 4) do
			moons[i] = draw(stage, look.orbit, 0, 0, 0.15 * big, FRONT, accent)
		end
	end
	local clock, last = 0, -1
	local function step(dt: number)
		clock += dt
		for i, moon in moons do
			moon.Position = around(clock / LAP + (i - 0.5) / #moons)
		end
		local now = math.floor(clock * XPBar.FIRE_RATE)
		if now ~= last then
			last = now
			for i, fire in flames do
				XPBar.fireStep(fire, now + (i - 1) * 7, i == 2)
			end
		end
	end
	step(0)
	local beat: RBXScriptConnection? = nil
	if not still and (#flames > 0 or #moons > 0) then
		beat = RunService.Heartbeat:Connect(function(dt)
			if AvatarFrame.onScreen(stage) then
				step(dt)
			end
		end)
	end

	body.Destroying:Once(function()
		if beat then
			beat:Disconnect()
		end
		for _, tween in tweens do
			tween:Cancel()
		end
	end)
	return body
end

return CardFrame
