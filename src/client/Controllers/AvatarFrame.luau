--!strict
-- Portrait rond du joueur dans la petite bordure de son rang : anneau, ornements serrés contre lui, gemme (50 et plus)
-- ou couronne (100 et plus), flammes et particules, niveau au pied. Les mêmes 19 rangs, couleurs et dessins que la barre
-- d'XP (Controllers/XPBar), en miniature : elle reste affichée pendant toute la manche, donc rien ne dépasse de plus
-- d'une vingtaine de px, et le visage n'est jamais couvert.
-- Sert à Controllers/HUD (en partie) et à « Ma carte » (Controllers/Profile). Bordure choisie : attribut AvatarBorder.
-- Pas de init/start : une boîte à outils.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Cartoon = require(script.Parent.Cartoon)
local Flipbook = require(script.Parent.Flipbook)
local Level = require(ReplicatedStorage.Shared.Util.Level)
local XPBar = require(script.Parent.XPBar)

local AvatarFrame = {}

local SIZE = 82 -- px, diamètre de l'anneau
AvatarFrame.SIZE = SIZE
local CENTER = Vector2.new(SIZE / 2, SIZE / 2)
local ROUND = UDim.new(0.5, 0)
local ROOT = Vector2.new(0.1, 0.72) -- attache d'un ornement dans son dessin, en parts (Controllers/XPBar)
local SPARKS = 5

type Mode = "Full" | "Lite" | "Still" | "Mini" | "Ring"

-- Écran affiché, et case dans la partie visible de sa liste : ailleurs, pas de flammes pour rien.
function AvatarFrame.onScreen(gui: GuiObject): boolean
	local screen = gui:FindFirstAncestorOfClass("ScreenGui")
	local list = gui:FindFirstAncestorOfClass("ScrollingFrame")
	if not (screen and screen.Enabled) then
		return false
	end
	local from = if list then gui.AbsolutePosition.Y - list.AbsolutePosition.Y else 0
	return not list or (from + gui.AbsoluteSize.Y > 0 and from < list.AbsoluteSize.Y)
end

local function disk(parent: Instance, name: string, size: number, zindex: number): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.BorderSizePixel = 0
	f.Position = UDim2.fromOffset(CENTER.X, CENTER.Y)
	f.Size = UDim2.fromOffset(size, size)
	f.ZIndex = zindex
	f.Parent = parent
	Cartoon.corner(f, ROUND)
	return f
end

-- Point d'attache sans taille : c'est lui qui tourne.
local function pivotAt(parent: Instance, name: string, at: Vector2, turn: number, zindex: number): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundTransparency = 1
	f.Position = UDim2.fromOffset(at.X, at.Y)
	f.Size = UDim2.new()
	f.Rotation = turn
	f.ZIndex = zindex
	f.Parent = parent
	return f
end

-- `border` : niveau dont on montre la bordure ; `level` : niveau écrit au pied (nil = aucun).
-- `mode` : Full (par défaut) ; Lite, sans particules et avec moins de flammes (téléphone, cases débloquées de « Ma
-- carte ») ; Still, sans rien qui bouge (cases verrouillées) ; Mini, l'anneau et ses ornements seuls ; Ring,
-- l'anneau seul (AvatarFrame.mini).
function AvatarFrame.build(parent: Instance, border: number, level: number?, mode: Mode?, userId: number?): Frame
	local rank = Level.rank(border)
	local look = XPBar.look(border)
	local rim, accent, rainbow = XPBar.colors(border)
	local tweens: { Tween } = {}
	local function loop(target: Instance, seconds: number, goal: { [string]: any }, reverses: boolean, delay: number?)
		if mode == "Still" then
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

	-- ZIndex propre à chaque calque, même dans un autre : la fenêtre « Ma carte » est en ZIndexBehavior Global.
	local holder = Instance.new("Frame")
	holder.Name = "Avatar"
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.BackgroundTransparency = 1
	holder.Position = UDim2.fromScale(0.5, 0.5)
	holder.Size = UDim2.fromOffset(SIZE, SIZE)
	holder.Parent = parent

	local mini = mode == "Mini" or mode == "Ring"
	if rank >= 3 and not mini then
		local glow = XPBar.picture(holder, XPBar.GLOW, CENTER, 118 + rank * 2, 1, accent)
		glow.ImageTransparency = 0.6
		loop(glow, 1.4, { ImageTransparency = 0.3 }, true)
	end

	-- Flammes qui naissent une à une derrière le haut de l'anneau et s'échappent vers l'extérieur.
	if look.fire and mode ~= "Still" and not mini then
		local hearth = Instance.new("Frame")
		hearth.Name = "Fire"
		hearth.BackgroundTransparency = 1
		hearth.Size = UDim2.fromScale(1, 1)
		hearth.ZIndex = 2
		hearth.Parent = holder
		local size = 0.4 + look.fire * 0.004 -- part du diamètre
		local pause = if mode == "Lite" then 0.3 else 0.13
		task.spawn(function()
			local i = math.random(1, 9)
			while hearth.Parent do
				task.wait(pause)
				if not AvatarFrame.onScreen(hearth) then
					continue
				end
				i += 1
				local share = i * 0.618 % 1 -- bien réparties, jamais deux de suite au même endroit
				local angle = 200 + 140 * share
				local out = Vector2.new(math.cos(math.rad(angle)), math.sin(math.rad(angle)))
				local at = Vector2.one * 0.5 + out * (0.46 + size * 0.24)
				local hue = Color3.fromHSV(share, 0.7, 1)
				local colors: Cartoon.Pair = if rainbow
					then { hue, hue:Lerp(Color3.new(1, 1, 1), 0.5) }
					else { accent[2], accent[1] }
				Flipbook.play(hearth, "Flame", at.X, at.Y, size, 2, colors, 22).Rotation = (angle - 270) * 0.7
			end
		end)
	end

	-- Ornements en miroir, derrière l'anneau, redressés pour l'épouser.
	for _, side in { -1, 1 } do
		for i, wing in look.wings do
			if mode == "Ring" then
				break
			end
			local size = 46 + rank * 0.5 + (if #look.wings > 1 and i == 1 then 4 else 0)
			local turn = 24 + wing.turn * 0.6
			local pivot = pivotAt(holder, "Pivot", CENTER + Vector2.new(side * 25, 14), -side * turn, 2 + i)
			local middle = Vector2.new(side * (0.5 - ROOT.X), 0.5 - ROOT.Y) * size
			local colors = if wing.accent then accent else rim
			local _, tint = XPBar.picture(pivot, wing.sprite, middle, size, 2 + i, colors, side < 0)
			spin(tint)
			loop(pivot, 1.6 + 0.2 * i, { Rotation = -side * (turn + 3 + rank * 0.15) }, true)
		end
	end

	-- Anneau en relief, filet de la couleur d'accent, puis visage.
	local ring = disk(holder, "Ring", SIZE, 5)
	Cartoon.outline(ring, 3.5)
	spin(Cartoon.paint(ring, rim, true))
	if rank >= 2 then
		local inner = disk(holder, "Inner", SIZE - 10, 6)
		Cartoon.outline(inner, 1.5)
		Cartoon.paint(inner, accent)
	end
	local face = Instance.new("ImageLabel")
	face.Name = "Face"
	face.AnchorPoint = Vector2.new(0.5, 0.5)
	face.BackgroundColor3 = Cartoon.BLUE[1]
	face.BorderSizePixel = 0
	face.Image = `rbxthumb://type=AvatarHeadShot&id={userId or Players.LocalPlayer.UserId}&w=150&h=150`
	face.Position = UDim2.fromScale(0.5, 0.5)
	face.Size = UDim2.fromOffset(SIZE - 17, SIZE - 17)
	face.ZIndex = 7
	face.Parent = holder
	Cartoon.corner(face, ROUND)
	Cartoon.outline(face, 2.5)

	if rank >= 5 and not mini then -- en classement, la couronne est pour le premier
		local crowned = rank >= 10
		local top = Vector2.new(CENTER.X, if crowned then -4 else 1)
		local size = if crowned then 30 + (rank - 10) * 0.5 else 21
		local colors = if crowned then Cartoon.YELLOW else accent
		local crest = XPBar.picture(holder, if crowned then XPBar.CROWN else XPBar.GEM, top, size, 9, colors)
		loop(crest, 1, { Position = UDim2.fromOffset(top.X, top.Y - 2) }, true)
	end

	-- Quelques particules lentes qui s'éloignent de l'anneau, vers le haut : cœurs et niveau restent nets.
	local spark = look.spark
	if spark and (mode or "Full") == "Full" then
		for i = 1, SPARKS do
			local angle = math.rad(200 + (i - 1) * 140 / (SPARKS - 1))
			local out = Vector2.new(math.cos(angle), math.sin(angle))
			local from, to = CENTER + out * 38, CENTER + out * 58
			local grain, tint = XPBar.picture(holder, spark, from, 11 + rank * 0.25, 8, accent)
			if rainbow then
				tint.Color = XPBar.RAINBOW
			end
			loop(grain, 1.8 + i * 3 % 4 * 0.35, {
				Position = UDim2.fromOffset(to.X, to.Y),
				ImageTransparency = 1,
				Rotation = 40 * (i % 3 - 1),
			}, false, i * 0.4)
		end
	end
	-- Ronde sur l'anneau : 2 dessins (350) à 4 (500), qui restent droits.
	if look.orbit and not mini then
		local count = math.min(rank - 13, 4)
		for i = 1, count do
			local turn = i / count * 360 + 45
			local pivot = pivotAt(holder, "Orbit", CENTER, turn, 8)
			local moon = XPBar.picture(pivot, look.orbit, Vector2.new(0, -SIZE / 2 + 1), 17, 8, accent)
			moon.Rotation = -turn
			loop(pivot, 9, { Rotation = turn + 360 }, false)
			loop(moon, 9, { Rotation = -turn - 360 }, false)
		end
	end

	if level then
		local badge = disk(holder, "Level", 0, 10)
		badge.Position = UDim2.fromOffset(CENTER.X, SIZE - 5)
		badge.Size = UDim2.fromOffset(44, 24)
		Cartoon.outline(badge, 2.5)
		Cartoon.paint(badge, accent, true)
		local label = Cartoon.label(badge, "Label", tostring(level), 18, nil, 2)
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.Position = UDim2.fromScale(0.5, 0.44)
		label.Size = UDim2.new(1, -10, 0, 18)
		label.ZIndex = 11
	end

	holder.Destroying:Connect(function()
		for _, tween in tweens do
			tween:Cancel()
		end
	end)
	return holder
end

-- Tête d'un joueur dans sa bordure, à la taille de `parent` (carré), pour les classements : TopCombos, LeaderboardScreen,
-- WaveBoard. `ringOnly` : sans ornements, pour une toute petite tête ; sinon ils dépassent d'un cinquième de la taille
-- de chaque côté, à prévoir par l'appelant. Rappelée à chaque mise à jour, elle ne redessine que si le joueur ou sa bordure ont changé.
function AvatarFrame.mini(parent: GuiObject, userId: number, border: number, ringOnly: boolean?)
	local key = `{userId} {Level.rank(border)}`
	if parent:GetAttribute("Avatar") == key then
		return
	end
	parent:SetAttribute("Avatar", key)
	local old = parent:FindFirstChild("Avatar")
	if old then
		old:Destroy()
	end
	local avatar = AvatarFrame.build(parent, border, nil, if ringOnly then "Ring" else "Mini", userId)
	local fit = Instance.new("UIScale")
	fit.Parent = avatar
	local function resize()
		-- AbsoluteSize compte déjà les zooms des cadres autour, qui s'appliquent aussi à `fit`.
		local zoom = 1
		local above: Instance? = parent
		while above and above:IsA("GuiObject") do
			local scale = above:FindFirstChildOfClass("UIScale")
			zoom *= if scale then math.max(scale.Scale, 0.01) else 1
			above = above.Parent
		end
		fit.Scale = parent.AbsoluteSize.X / zoom / SIZE
	end
	resize()
	local link = parent:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
	avatar.Destroying:Once(function()
		link:Disconnect()
	end)
end

return AvatarFrame
