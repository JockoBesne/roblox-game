--!strict
-- Partie : le tirage au sort des Tribunes (issue #248), en roulette. Des ombres de balles défilent, ralentissent
-- avec un « tic » par case, puis la balle gagnante prend ses couleurs : éclair, gerbe d'étoiles et de confettis,
-- nom et rareté. Plus elle est rare, plus c'est fort. Affichage seulement : le résultat vient du serveur.
-- Formes d'interface sans texture importée (comme CardReveal), style Controllers/Cartoon.
-- TribuneDraw.play(écran, balle) dure Config.Tribune.DrawTime, puis encore un instant d'affichage.

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Cartoon = require(script.Parent.Cartoon)
local Config = require(ReplicatedStorage.Shared.Config)
local Sounds = require(script.Parent.Sounds)
local Texts = require(ReplicatedStorage.Shared.Texts)

local TribuneDraw = {}

local CELL = 120
local WIDTH = 600
local TARGET = 30 -- case où s'arrête la roulette
local CELLS = TARGET + 4
local SPIN = 2.2 -- secondes de défilement ; le reste de DrawTime sert au dépassement et à la révélation
local SHADOW = Color3.fromRGB(12, 8, 24)
local WHITE = Color3.new(1, 1, 1)
-- Couleur du cadre selon l'arène en cours (rang dans Config.Arena.Order).
local ARENA_COLORS = {
	Color3.fromRGB(94, 227, 90),
	Color3.fromRGB(70, 200, 140),
	Color3.fromRGB(80, 200, 255),
	Color3.fromRGB(255, 190, 70),
	Color3.fromRGB(255, 90, 60),
}
-- Force de la révélation par rareté : étoiles, rayons, secousse.
local POWER: { [string]: { stars: number, rays: number, shake: number } } = {
	Common = { stars = 14, rays = 0, shake = 0 },
	Rare = { stars = 24, rays = 0, shake = 4 },
	Epic = { stars = 36, rays = 10, shake = 8 },
	Legendary = { stars = 60, rays = 16, shake = 16 },
}

local function tween(object: Instance, time: number, props: { [string]: any }, style: Enum.EasingStyle?)
	TweenService:Create(object, TweenInfo.new(time, style or Enum.EasingStyle.Quad), props):Play()
end

local function frame(parent: Instance, size: UDim2, position: UDim2, color: Color3, z: number): Frame
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Size = size
	f.Position = position
	f.BackgroundColor3 = color
	f.BorderSizePixel = 0
	f.ZIndex = z
	f.Parent = parent
	return f
end

local function disc(parent: Instance, size: number, x: number, y: number, color: Color3, z: number): Frame
	local f = frame(parent, UDim2.fromScale(size, size), UDim2.fromScale(x, y), color, z)
	Cartoon.corner(f, UDim.new(0.5, 0))
	return f
end

-- La silhouette d'une balle dans `parent` (carré) : un rond et ce qui la rend reconnaissable. `color` = SHADOW pour
-- l'ombre, la couleur de la balle pour la révélation (avec contour et reflet).
local function ball(parent: Instance, kind: string, color: Color3, z: number): Frame
	local holder = frame(parent, UDim2.fromScale(0.86, 0.86), UDim2.fromScale(0.5, 0.5), color, z)
	holder.BackgroundTransparency = 1
	local square = Instance.new("UIAspectRatioConstraint")
	square.Parent = holder
	local lit = color ~= SHADOW
	local function piece(size: number, x: number, y: number, layer: number, diamond: boolean?): Frame
		local f: Frame
		if diamond then
			f = frame(holder, UDim2.fromScale(size, size), UDim2.fromScale(x, y), color, z + layer)
			f.Rotation = 45
		else
			f = disc(holder, size, x, y, color, z + layer)
		end
		if lit then
			Cartoon.outline(f, 3)
		end
		return f
	end
	if kind == "Frag" then
		for i = 1, 8 do
			local angle = i / 8 * math.pi * 2
			piece(0.2, 0.5 + math.cos(angle) * 0.39, 0.5 + math.sin(angle) * 0.39, 1)
		end
	elseif kind == "Ice" then
		for i = 1, 6 do
			local angle = i / 6 * math.pi * 2
			piece(0.24, 0.5 + math.cos(angle) * 0.34, 0.5 + math.sin(angle) * 0.34, 1, true)
		end
	elseif kind == "Fire" then
		piece(0.34, 0.5, 0.25, 1, true)
		piece(0.22, 0.3, 0.3, 1, true)
		piece(0.22, 0.7, 0.3, 1, true)
	else
		piece(0.16, 0.3, 0.82, 1)
		piece(0.2, 0.52, 0.87, 1)
		piece(0.13, 0.72, 0.81, 1)
	end
	local body = piece(0.62, 0.5, 0.54, 2)
	if lit then
		disc(body, 0.24, 0.32, 0.28, WHITE, z + 3)
	end
	return holder
end

-- Étoiles rondes et confettis projetés depuis `at`, qui retombent.
local function confetti(parent: Instance, color: Color3, count: number)
	local palette = { color, color:Lerp(WHITE, 0.5), Color3.fromHex("ffe14d"), WHITE }
	for i = 1, count do
		local angle = math.random() * math.pi * 2
		local reach = 90 + math.random() * 260
		local size = 8 + math.random() * 14
		local bit =
			frame(parent, UDim2.fromOffset(size, size), UDim2.fromScale(0.5, 0.5), palette[i % #palette + 1], 40)
		Cartoon.corner(bit, UDim.new(if i % 3 == 0 then 0.15 else 0.5, 0))
		Cartoon.outline(bit, 2)
		local peak = UDim2.new(0.5, math.cos(angle) * reach, 0.5, math.sin(angle) * reach * 0.7)
		tween(bit, 0.45, { Position = peak, Rotation = math.random(-360, 360) }, Enum.EasingStyle.Quart)
		task.delay(0.45, function()
			TweenService:Create(bit, TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				Position = peak + UDim2.fromOffset(math.random(-30, 30), 90 + math.random(0, 90)),
				Size = UDim2.fromOffset(0, 0),
				Rotation = math.random(-720, 720),
			}):Play()
		end)
		Debris:AddItem(bit, 1.1)
	end
end

function TribuneDraw.play(screen: ScreenGui, kind: string)
	local t = Config.Tribune
	local data = (t.Balls :: any)[kind]
	local color: Color3 = data.Color
	local power = POWER[data.Rarity]
	local arena = ReplicatedStorage:GetAttribute("Arena")
	local accent = ARENA_COLORS[if typeof(arena) == "number" then arena else 1] or ARENA_COLORS[1]

	local root = frame(screen, UDim2.fromOffset(WIDTH, 340), UDim2.fromScale(0.5, 0.42), WHITE, 1)
	root.Name = "Draw"
	root.BackgroundTransparency = 1
	local scale = Instance.new("UIScale")
	local camera = workspace.CurrentCamera
	local fit = if camera then math.min(1, camera.ViewportSize.X / (WIDTH + 40), camera.ViewportSize.Y / 420) else 1
	scale.Scale = fit * 0.3
	scale.Parent = root
	tween(scale, 0.3, { Scale = fit }, Enum.EasingStyle.Back)

	local window = frame(root, UDim2.fromOffset(WIDTH, CELL + 24), UDim2.fromScale(0.5, 0.5), WHITE, 2)
	Cartoon.paint(window, Cartoon.WINDOW)
	Cartoon.corner(window, UDim.new(0, 22))
	Cartoon.outline(window, 6, accent)
	local clip = frame(window, UDim2.new(1, -20, 1, -20), UDim2.fromScale(0.5, 0.5), WHITE, 3)
	clip.BackgroundTransparency = 1
	clip.ClipsDescendants = true

	-- La bande : le gagnant en TARGET, le reste au hasard (à chances égales : on voit passer les rares).
	local strip = frame(clip, UDim2.fromOffset(CELLS * CELL, CELL), UDim2.fromOffset(0, 0), WHITE, 3)
	strip.AnchorPoint = Vector2.zero
	strip.BackgroundTransparency = 1
	local winner: Frame? = nil
	local winnerShadow: Frame? = nil
	for i = 1, CELLS do
		local cell =
			frame(strip, UDim2.fromOffset(CELL - 8, CELL - 8), UDim2.fromOffset((i - 0.5) * CELL, CELL / 2), WHITE, 4)
		cell.BackgroundTransparency = 0.82
		cell.BackgroundColor3 = accent
		Cartoon.corner(cell, UDim.new(0, 16))
		local shape = if i == TARGET then kind else t.Order[math.random(#t.Order)]
		local shadow = ball(cell, shape, SHADOW, 5)
		if i == TARGET then
			winner, winnerShadow = cell, shadow
		end
	end
	-- Le repère au milieu.
	for _, y in { -4, CELL + 28 } do
		local mark = frame(window, UDim2.fromOffset(26, 26), UDim2.new(0.5, 0, 0, y), Color3.fromHex("ffe14d"), 20)
		mark.Rotation = 45
		Cartoon.outline(mark, 4)
	end

	local view = WIDTH - 20
	local goal = view / 2 - (TARGET - 0.5) * CELL
	local overshoot = goal - math.random(30, 48)
	strip.Position = UDim2.fromOffset(view / 2 - 2.5 * CELL, 0)
	TweenService:Create(strip, TweenInfo.new(SPIN, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
		Position = UDim2.fromOffset(overshoot, 0),
	}):Play()

	local last = 0
	local ticks = RunService.RenderStepped:Connect(function()
		local index = math.floor((view / 2 - strip.Position.X.Offset) / CELL)
		if index ~= last then
			last = index
			Sounds.play("Graze", 0.8 + index / CELLS)
		end
	end)

	task.wait(SPIN)
	tween(strip, 0.3, { Position = UDim2.fromOffset(goal, 0) }, Enum.EasingStyle.Back)
	task.wait(0.3)
	ticks:Disconnect()
	if not (root.Parent and winner and winnerShadow) then
		return
	end

	-- Révélation.
	Sounds.play("Milestone", 1)
	winnerShadow:Destroy()
	local prize = frame(window, UDim2.fromOffset(CELL, CELL), UDim2.fromScale(0.5, 0.5), WHITE, 25)
	prize.BackgroundTransparency = 1
	ball(prize, kind, color, 26)
	winner.BackgroundColor3 = color
	winner.BackgroundTransparency = 0.2
	tween(prize, 0.35, { Size = UDim2.fromOffset(CELL * 1.8, CELL * 1.8) }, Enum.EasingStyle.Back)

	local flash = frame(screen, UDim2.fromScale(1.4, 1.4), UDim2.fromScale(0.5, 0.5), color:Lerp(WHITE, 0.6), 0)
	flash.BackgroundTransparency = if power.shake > 0 then 0.35 else 0.6
	tween(flash, 0.5, { BackgroundTransparency = 1 })
	Debris:AddItem(flash, 0.55)

	for i = 1, power.rays do
		local ray = frame(root, UDim2.fromOffset(30, 620), UDim2.fromScale(0.5, 0.5), color, 0)
		ray.Rotation = i * 180 / power.rays
		local fade = Instance.new("UIGradient")
		fade.Rotation = 90
		fade.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.5, 0.25),
			NumberSequenceKeypoint.new(1, 1),
		})
		fade.Parent = ray
		tween(ray, 1.4, { Rotation = ray.Rotation + 50 }, Enum.EasingStyle.Linear)
	end
	confetti(root, color, power.stars)
	for i = 1, 3 do
		local ring = disc(root, 0, 0.5, 0.5, WHITE, 1)
		ring.BackgroundTransparency = 1
		ring.Size = UDim2.fromOffset(CELL, CELL)
		local stroke = Cartoon.outline(ring, 10, color)
		task.delay((i - 1) * 0.1, function()
			tween(ring, 0.6, { Size = UDim2.fromOffset(520, 520) }, Enum.EasingStyle.Quart)
			tween(stroke, 0.6, { Transparency = 1, Thickness = 0 })
		end)
	end

	local name = Cartoon.label(root, "Name", Cartoon.upper((Texts.TribuneBalls :: any)[kind]), 52, color, 4)
	name.AnchorPoint = Vector2.new(0.5, 0.5)
	name.Position = UDim2.fromScale(0.5, 0.88)
	name.Size = UDim2.fromOffset(WIDTH, 60)
	name.ZIndex = 30
	local rarity =
		Cartoon.label(root, "Rarity", `{(Texts.TribuneRarities :: any)[data.Rarity]}  x{data.Throws}`, 34, WHITE, 3)
	rarity.AnchorPoint = Vector2.new(0.5, 0.5)
	rarity.Position = UDim2.fromScale(0.5, 0.12)
	rarity.Size = UDim2.fromOffset(WIDTH, 40)
	rarity.ZIndex = 30
	rarity.Rotation = -3

	local shaking = os.clock()
	while os.clock() - shaking < 0.35 and power.shake > 0 and root.Parent do
		local force = power.shake * (1 - (os.clock() - shaking) / 0.35)
		root.Position = UDim2.new(0.5, math.random(-1, 1) * force, 0.42, math.random(-1, 1) * force)
		RunService.RenderStepped:Wait()
	end
	root.Position = UDim2.fromScale(0.5, 0.42)

	task.wait(1.2)
	tween(scale, 0.25, { Scale = 0 }, Enum.EasingStyle.Quad)
	Debris:AddItem(root, 0.3)
end

return TribuneDraw
