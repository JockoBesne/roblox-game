--!strict
-- Récompense qu'on vient de prendre (cadeau du jour, défis, passe) : elle surgit au milieu de la fenêtre sur des rayons,
-- le montant défile, puis elle éclate en pièces qui volent jusqu'au compteur, et le compteur grossit à chaque arrivée.
--   local purse = Reward.purse(cadre, texte, lire) ; purse.sync() à chaque changement du solde.
--   Reward.show(layer, from, purse, { coins = 250 }) : `layer` couvre toute la fenêtre, `from` est la case touchée.
-- Le serveur a déjà versé : purse retient seulement l'affichage. Fenêtre fermée au milieu : le vrai solde revient aussitôt.
-- Pas de init/start : une boîte à outils.

local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Cartoon = require(script.Parent.Cartoon)
local Juice = require(script.Parent.Juice)
local PassArt = require(script.Parent.PassArt)
local Sounds = require(script.Parent.Sounds)
local Sparkles = require(script.Parent.Sparkles)
local XPBar = require(script.Parent.XPBar)

local Reward = {}

-- Temps, en secondes depuis le début. RAIN, COINS et l'exposant 0,9 sont aussi dans art/sons/interface.py : une note par pièce.
local GROW, COUNT = 0.24, 0.4 -- elle surgit ; le montant défile
local BURST, FLIGHT, RAIN = 0.72, 0.4, 0.55 -- elle éclate ; vol de la première pièce ; de la première à la dernière arrivée
local LATER = 0.35 -- étoiles et pièces à la fois : les pièces partent après
local STAY = 1.3 -- objet, qui ne vole nulle part : il reste jusque-là
local TAIL = 0.35 -- le compteur finit de briller
local COINS, STARS = 14, 11 -- morceaux qui volent

local WHITE = Color3.new(1, 1, 1)

export type Purse = {
	panel: GuiObject,
	sync: (now: boolean?) -> (), -- affiche le solde ; `now` : sans défiler
	hold: (coins: number) -> (),
	give: (coins: number, seconds: number) -> (),
}
type Gain = {
	coins: number?,
	stars: number?,
	starGoal: GuiObject?, -- où vont les étoiles
	item: { name: string, sprite: { number }, colors: Cartoon.Pair }?,
}
type Piece = { image: ImageLabel, side: Vector2, arrive: number }
type Part = {
	holder: Frame,
	icon: ImageLabel,
	rays: ImageLabel,
	glow: ImageLabel,
	label: TextLabel,
	place: Vector2,
	sprite: { number }?, -- nil : la pièce
	colors: Cartoon.Pair,
	amount: number,
	count: number,
	goal: GuiObject?,
	burst: number,
	pieces: { Piece },
}

local function part(t: number, from: number, to: number): number
	return math.clamp((t - from) / (to - from), 0, 1)
end

local function back(x: number): number -- dépasse un peu, puis revient
	return TweenService:GetValue(x, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
end

local function out(x: number): number
	return 1 - (1 - x) ^ 3
end

function Reward.purse(panel: GuiObject, label: TextLabel, read: () -> number?): Purse
	local value = Instance.new("NumberValue")
	local owed = 0 -- pièces versées, mais encore en vol à l'écran
	local tween: Tween? = nil
	local function draw()
		label.Text = if read() then XPBar.spaced(math.floor(value.Value + 0.5)) else "…"
	end
	value.Changed:Connect(draw)
	local function go(seconds: number)
		if tween then
			tween:Cancel()
			tween = nil
		end
		local goal = math.max((read() or 0) - owed, 0)
		if seconds <= 0 or goal == value.Value then
			value.Value = goal
			draw()
			return
		end
		local count = TweenService:Create(value, TweenInfo.new(seconds, Enum.EasingStyle.Linear), { Value = goal })
		tween = count
		count:Play()
	end
	go(0)
	return {
		panel = panel,
		sync = function(now)
			go(if now then 0 else 0.35)
		end,
		hold = function(coins)
			owed += coins
			go(0)
		end,
		give = function(coins, seconds)
			owed = math.max(owed - coins, 0)
			go(seconds)
		end,
	}
end

local function drawing(
	parent: Instance,
	sprite: { number }?,
	at: Vector2,
	size: number,
	zindex: number,
	colors: Cartoon.Pair
)
	if sprite then
		return (XPBar.picture(parent, sprite, at, size, zindex, colors))
	end
	local coin = Cartoon.coin(parent, zindex)
	coin.Position, coin.Size = UDim2.fromOffset(at.X, at.Y), UDim2.fromOffset(size, size)
	return coin
end

local finishLast: (() -> ())? = nil -- une seule à la fois : la suivante termine celle d'avant

function Reward.show(layer: GuiObject, from: GuiObject, purse: Purse, gain: Gain)
	if finishLast then
		finishLast()
	end
	local coins, stars, item = gain.coins or 0, gain.stars or 0, gain.item
	local corner, size = layer.AbsolutePosition, layer.AbsoluteSize
	local start = from.AbsolutePosition + from.AbsoluteSize / 2 - corner
	local big = size.Y * 0.3

	local root = Instance.new("Frame")
	root.Name = "Reward"
	root.BackgroundTransparency = 1
	root.Size = UDim2.fromScale(1, 1)
	root.Parent = layer
	local veil = PassArt.box(root, "Veil")
	veil.BackgroundColor3 = Color3.fromHex("0b0820")
	veil.Size = UDim2.fromScale(1, 1)
	local window = layer.Parent
	local round = window and window:FindFirstChildOfClass("UICorner")
	if round then
		round:Clone().Parent = veil
	end

	local parts: { Part } = {}
	local function add(
		sprite: { number }?,
		colors: Cartoon.Pair,
		amount: number,
		count: number,
		goal: GuiObject?,
		burst: number
	)
		local holder = PassArt.box(root, "Part")
		local glow = XPBar.picture(holder, XPBar.GLOW, Vector2.zero, big * 2.1, 1, colors)
		local rays = XPBar.picture(holder, XPBar.RAYS, Vector2.zero, big * 2.5, 2, colors)
		local icon = drawing(holder, sprite, Vector2.zero, big, 3, colors)
		local label = Cartoon.label(holder, "Amount", "", 72, if goal then Cartoon.YELLOW[1] else WHITE, 4)
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.Position = UDim2.fromOffset(0, big * 0.62)
		label.Size = UDim2.fromOffset(big * 1.7, big * 0.42)
		label.Rotation = -4
		label.ZIndex = 4
		table.insert(parts, {
			holder = holder,
			icon = icon,
			rays = rays,
			glow = glow,
			label = label,
			place = Vector2.zero,
			sprite = sprite,
			colors = colors,
			amount = amount,
			count = count,
			goal = goal,
			burst = burst,
			pieces = {},
		})
	end
	if item then
		add(item.sprite, item.colors, 0, 0, nil, STAY)
	end
	if stars > 0 then
		add(XPBar.STAR, Cartoon.YELLOW, stars, STARS, gain.starGoal, BURST)
	end
	if coins > 0 then
		add(nil, Cartoon.YELLOW, coins, COINS, purse.panel, if stars > 0 then BURST + LATER else BURST)
		purse.hold(coins)
	end
	local last = 0
	for i, p in parts do
		p.place = Vector2.new(size.X / 2 + (i - (#parts + 1) / 2) * big * 1.7, size.Y * 0.44)
		last = math.max(last, p.burst + if p.goal then FLIGHT + RAIN else 0.2)
	end

	-- Le compteur : il grossit et s'éclaire à chaque arrivée.
	local flashes: { [GuiObject]: { flash: Frame, scale: UIScale, at: number } } = {}
	local function arrive(goal: GuiObject, t: number)
		local target = flashes[goal]
		if not target then
			local flash = PassArt.box(root, "Flash")
			flash.BackgroundColor3 = Cartoon.YELLOW[1]
			local shape = goal:FindFirstChildOfClass("UICorner")
			if shape then
				shape:Clone().Parent = flash
			end
			local scale = goal:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
			scale.Parent = goal
			target = { flash = flash, scale = scale, at = t }
			flashes[goal] = target
		end
		target.at = t
	end

	local function split(p: Part)
		for i = 1, p.count do
			local image = drawing(root, p.sprite, p.place, big * 0.3, 5, p.colors)
			local angle = i * 2.4 -- angle d'or : réparties sans se coller
			table.insert(p.pieces, {
				image = image,
				side = p.place + Vector2.new(math.cos(angle), math.sin(angle)) * big * (0.45 + i * 0.37 % 0.6),
				arrive = p.burst + FLIGHT + RAIN * ((i - 1) / (p.count - 1)) ^ 0.9,
			})
		end
	end

	local function pose(t: number)
		veil.BackgroundTransparency = 1 - 0.5 * part(t, 0, 0.15) * (1 - part(t, last - 0.4, last))
		for i, p in parts do
			local grown = part(t, (i - 1) * 0.08, (i - 1) * 0.08 + GROW)
			local gone = part(t, p.burst, p.burst + 0.14)
			local at = start:Lerp(p.place, out(grown))
			p.holder.Position = UDim2.fromOffset(at.X, at.Y)
			local s = big * back(grown) * (1 + 0.25 * math.sin(math.min(gone * 2, 1) * math.pi / 2)) * (1 - gone ^ 2)
			p.icon.Size = UDim2.fromOffset(s, s)
			p.icon.Rotation = -8 * (1 - back(grown))
			local r = big * 2.5 * out(grown) * (1 + 0.3 * gone)
			p.rays.Size = UDim2.fromOffset(r, r)
			p.rays.Rotation = t * 45
			p.rays.ImageTransparency = 0.25 + 0.75 * gone
			p.glow.Size = UDim2.fromOffset(r * 0.85, r * 0.85)
			p.glow.ImageTransparency = 0.35 + 0.65 * gone
			local shown = part(t, 0.1, 0.22) * (1 - part(t, p.burst + 0.15, p.burst + 0.35))
			p.label.Visible = shown > 0
			p.label.Size = UDim2.fromOffset(big * 1.7 * back(shown), big * 0.42 * back(shown))
			p.label.Text = if p.goal
				then "+" .. XPBar.spaced(math.floor(p.amount * out(part(t, 0.1, 0.1 + COUNT)) + 0.5))
				elseif item then Cartoon.upper(item.name)
				else ""

			local goal = p.goal
			if goal and t >= p.burst then
				if #p.pieces == 0 then
					split(p)
				end
				local target = goal.AbsolutePosition + goal.AbsoluteSize / 2 - corner
				for n, piece in p.pieces do
					local image = piece.image
					if not image.Visible then
						continue
					end
					local go = part(t, p.burst + 0.14, piece.arrive) ^ 2.4
					local place = p.place:Lerp(piece.side, out(part(t, p.burst, p.burst + 0.2))):Lerp(target, go)
					local side = big * 0.3 * (1 - 0.35 * go)
					image.Position = UDim2.fromOffset(place.X, place.Y)
					image.Size = UDim2.fromOffset(side, side)
					image.Rotation = (n % 2 * 2 - 1) * go * 160
					if t >= piece.arrive then
						image.Visible = false
						arrive(goal, t)
						if n == 1 then
							Sounds.play(if goal == purse.panel then "UiCoins" else "UiStars")
							if goal == purse.panel then
								purse.give(coins, RAIN)
								coins = 0
							end
						elseif n == p.count then
							local middle = target / size
							Sparkles.burst(root, middle, p.colors, 6)
						end
					end
				end
			end
		end
		for goal, target in flashes do
			local heat = math.exp(-(t - target.at) / 0.08)
			target.scale.Scale = 1 + 0.16 * heat
			target.flash.BackgroundTransparency = 1 - 0.3 * heat
			local at, box = goal.AbsolutePosition - corner, goal.AbsoluteSize
			target.flash.Position = UDim2.fromOffset(at.X, at.Y)
			target.flash.Size = UDim2.fromOffset(box.X, box.Y)
		end
	end

	local loop: RBXScriptConnection? = nil
	local clock = 0
	local function finish()
		if not loop then
			return
		end
		loop:Disconnect()
		loop = nil
		finishLast = nil
		for _, target in flashes do
			target.scale.Scale = 1
		end
		if coins > 0 then
			purse.give(coins, 0)
		end
		root:Destroy()
	end
	finishLast = finish
	loop = RunService.RenderStepped:Connect(function(dt)
		clock += math.min(dt, 1 / 15) -- une saccade ne saute pas un moment
		if not root.Parent or clock > last + TAIL then
			finish()
			return
		end
		pose(clock)
	end)
	pose(0)
	Juice.say("UiReward")
end

return Reward
