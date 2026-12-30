--!strict
-- Hub : traverser le portail PLAY NOW, en plein écran (Controllers/QueueView décide quand).
--   QueuePortal.enter() : on vient d'y entrer. Le tourbillon s'ouvre depuis le centre et dépasse les bords, « LA COUPE
--     T'ATTEND » s'écrit, puis file vers le panneau de recherche. Le joueur garde la main : rien ne bloque l'écran.
--   QueuePortal.beat() : une seconde de moins avant le départ, un souffle au bord de l'écran.
--   QueuePortal.depart() : l'écran se referme en rond, la première arène apparaît au fond du vortex, et ça reste ainsi jusqu'à la
--     partie (écran de téléportation compris). Renvoie la fonction qui rouvre l'écran si le départ rate.
-- Mêmes dessins que l'intérieur des portails (Controllers/PortalWindow). Tout est calculé à partir du temps, sans Tween.
-- Mouvements réduits (réglage Roblox) : seulement les textes et l'arène. Pas de init/start : une boîte à outils.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")
local UserInputService = game:GetService("UserInputService")

local Arenas = require(script.Parent.Arenas)
local Camera = require(script.Parent.Camera)
local Cartoon = require(script.Parent.Cartoon)
local PortalWindow = require(script.Parent.PortalWindow)
local ShinyText = require(script.Parent.ShinyText)
local Texts = require(ReplicatedStorage.Shared.Texts)
local XPBar = require(script.Parent.XPBar)

local QueuePortal = {}

local WHITE = Color3.new(1, 1, 1)
local VIOLET, LIGHT, DEEP = Color3.fromHex("8b4dff"), Color3.fromHex("d9c2ff"), Color3.fromHex("2a1263")
local STARS: Cartoon.Pair = { WHITE, LIGHT }
local LOOK: ShinyText.Look =
	{ colors = { WHITE, Color3.fromHex("ffe14d"), Color3.fromHex("ff9df0"), LIGHT }, wave = 0.05, shake = 0 }

local ENTER = 2.1 -- secondes, texte compris
local SWALLOW = 1.1 -- secondes pour que le tourbillon dépasse les bords
local CLOSE, REOPEN = 0.75, 0.55 -- secondes : l'écran se referme, se rouvre
local BEAT = 0.7

local function ease(t: number): number -- part vite, finit en douceur
	return 1 - (1 - math.clamp(t, 0, 1)) ^ 3
end

local function smooth(t: number): number
	local k = math.clamp(t, 0, 1)
	return k * k * (3 - 2 * k)
end

local function screen(name: string, order: number): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.None
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = order
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return gui
end

-- Dessin centré, de diamètre `size` (px).
local function place(image: ImageLabel, size: number, turn: number, clear: number)
	image.Size = UDim2.fromOffset(size, size)
	image.Rotation = turn % 360
	image.ImageTransparency = math.clamp(clear, 0, 1)
end

local function layer(parent: Instance, which: Vector2, color: Color3, z: number): ImageLabel
	local image = PortalWindow.cell(parent, "Swirl", which, 0, color, z)
	image.Position = UDim2.fromScale(0.5, 0.5)
	return image
end

local function stars(parent: Instance, z: number): { ImageLabel }
	local list = {}
	for _ = 1, if UserInputService.TouchEnabled then 10 else 22 do
		table.insert(list, (XPBar.picture(parent, XPBar.STAR, Vector2.zero, 0, z, STARS)))
	end
	return list
end

-- Taille des lettres pour que le mot tienne à l'écran.
local function fit(word: ShinyText.Word, view: Vector2, height: number): number
	return math.min(view.Y * height, view.X * 0.8 / ShinyText.ratio(word))
end

-- Appelle draw(t, taille de l'écran) à chaque image pendant `seconds`, puis détruit l'écran.
local function play(gui: ScreenGui, seconds: number, draw: (t: number, view: Vector2) -> ())
	local born = os.clock()
	local link: RBXScriptConnection
	link = RunService.RenderStepped:Connect(function()
		local t = os.clock() - born
		if t >= seconds then
			link:Disconnect()
			gui:Destroy()
			return
		end
		draw(t, gui.AbsoluteSize)
	end)
	gui.Destroying:Once(function()
		link:Disconnect()
	end)
end

function QueuePortal.enter()
	local gui = screen("QueueEnter", 14)
	local still = GuiService.ReducedMotionEnabled
	local deep = layer(gui, PortalWindow.FULL, VIOLET, 1)
	local rim = layer(gui, PortalWindow.EDGE, LIGHT, 2)
	local rings = {}
	for i = 1, 3 do
		rings[i] = layer(gui, PortalWindow.RING, LIGHT, 3)
	end
	local flying = stars(gui, 4)
	local word = ShinyText.word(gui, "Title", Texts.Queue.Enter, 5)
	if not still then
		Camera.kick(18) -- l'image s'ouvre d'un coup, comme aspirée
	end

	play(gui, ENTER, function(t, view)
		local far = view.Magnitude
		if not still then
			local out = ease(t / SWALLOW)
			place(deep, far * (0.1 + 1.9 * out), t * 260, 0.15 + 0.85 * smooth(t / 0.75))
			place(rim, far * (0.2 + 1.5 * out), -t * 190, 0.05 + 0.95 * smooth((t - 0.35) / 1))
			for i, ring in rings do
				local k = math.clamp((t - (i - 1) * 0.16) / 0.9, 0, 1)
				place(ring, far * 1.9 * ease(k), i * 40 + t * 60, if k == 0 then 1 else 0.1 + 0.9 * k)
			end
			for i, star in flying do
				local k = math.clamp((t - i * 0.37 % 0.5) / 0.9, 0, 1)
				local angle = i * 2.4 + t * 0.9
				local away = far * 0.62 * k * k + far * 0.04
				star.Position = UDim2.new(0.5, math.cos(angle) * away, 0.5, math.sin(angle) * away)
				place(star, view.Y * (0.015 + 0.06 * k), t * 200, if k == 0 or k == 1 then 1 else 0.7 * k * k)
			end
		end
		-- Au-dessus du joueur ; à la fin, le titre rapetisse et file vers le panneau.
		local leave = smooth((t - ENTER + 0.35) / 0.35)
		word.frame.Position = UDim2.fromScale(0.5, 0.27 - 0.13 * leave)
		ShinyText.draw(word, t, if still then 0 else 0.2, LOOK, fit(word, view, 0.13) * (1 - leave))
	end)
end

function QueuePortal.beat()
	if GuiService.ReducedMotionEnabled then
		return
	end
	local gui = screen("QueueBeat", 13)
	local rim = layer(gui, PortalWindow.EDGE, VIOLET, 1)
	local ring = layer(gui, PortalWindow.RING, LIGHT, 2)
	Camera.kick(5)
	play(gui, BEAT, function(t, view)
		local k = t / BEAT
		local far = view.Magnitude
		place(rim, far * (1.35 - 0.12 * ease(k)), t * 70, 0.25 + 0.75 * k) -- se resserre : le portail nous rattrape
		place(ring, far * (1.4 - 0.5 * ease(k)), -t * 90, 0.35 + 0.65 * k)
	end)
end

function QueuePortal.depart(): () -> ()
	local gui = screen("QueueDepart", 40) -- par-dessus tout, même un menu ouvert
	local still = GuiService.ReducedMotionEnabled
	local shield = Instance.new("Frame") -- les appuis ne traversent pas jusqu'au hub
	shield.Active = true
	shield.BackgroundTransparency = 1
	shield.Size = UDim2.fromScale(1, 1)
	shield.Parent = gui

	-- Rond qui se referme : le foncé autour est son contour (comme l'arrivée dans une arène, Controllers/Transition).
	local iris = Instance.new("Frame")
	iris.AnchorPoint = Vector2.new(0.5, 0.5)
	iris.Position = UDim2.fromScale(0.5, 0.5)
	iris.BackgroundTransparency = 1
	Cartoon.corner(iris, UDim.new(0.5, 0))
	local dark = Cartoon.outline(iris, 1, DEEP:Lerp(Cartoon.INK, 0.55))
	iris.Parent = gui
	local ring = layer(gui, PortalWindow.RING, LIGHT, 2)

	local inside = Instance.new("Frame")
	inside.Name = "Inside"
	inside.BackgroundTransparency = 1
	inside.Size = UDim2.fromScale(1, 1)
	inside.ZIndex = 3
	inside.Parent = gui
	local deep = layer(inside, PortalWindow.FULL, DEEP, 1)
	local middle = layer(inside, PortalWindow.FULL, VIOLET, 2)
	local rim = layer(inside, PortalWindow.EDGE, LIGHT, 3)
	local glow = XPBar.picture(inside, XPBar.GLOW, Vector2.zero, 0, 4, { WHITE, VIOLET })
	glow.Position = UDim2.fromScale(0.5, 0.5)
	local flying = stars(inside, 5)

	-- La première arène, au fond du vortex.
	local window = Instance.new("Frame")
	window.Name = "Arena"
	window.AnchorPoint = Vector2.new(0.5, 0.5)
	window.Position = UDim2.fromScale(0.5, 0.52)
	window.BackgroundColor3 = VIOLET
	window.ZIndex = 7
	Cartoon.corner(window, UDim.new(0.5, 0))
	local ink = Cartoon.outline(window, 1)
	local frame = Instance.new("Frame") -- filet clair autour du contour foncé, comme les portails du hub
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = window.Position
	frame.BackgroundColor3 = LIGHT
	frame.ZIndex = 6
	Cartoon.corner(frame, UDim.new(0.5, 0))
	frame.Parent = inside
	local picture = Arenas.image(window, 1)
	if picture then
		Cartoon.corner(picture, UDim.new(0.5, 0))
	end
	window.Parent = inside
	local halo = layer(inside, PortalWindow.EDGE, WHITE, 5) -- derrière : l'arène reste nette
	halo.Position = window.Position

	local word = ShinyText.word(inside, "Title", Texts.Queue.Go, 9)
	word.frame.Position = UDim2.fromScale(0.5, 0.15)
	local stop =
		Cartoon.label(inside, "FirstStop", string.format(Texts.Queue.First, Texts.ArenaNames.Sport), 60, WHITE, 3)
	stop.AnchorPoint = Vector2.new(0.5, 0.5)
	stop.Position = UDim2.fromScale(0.5, 0.88)
	stop.Size = UDim2.fromScale(0.8, 0.075)
	stop.ZIndex = 9

	local born = os.clock()
	local opened: number? = nil
	local link: RBXScriptConnection
	local function draw()
		local t = os.clock() - born
		local view = gui.AbsoluteSize
		local far = view.Magnitude
		dark.Thickness = far
		if opened then
			local k = (os.clock() - opened) / REOPEN
			if k >= 1 then
				link:Disconnect()
				gui:Destroy()
				return
			end
			local size = far * 1.2 * smooth(k)
			iris.Size = UDim2.fromOffset(size + 2, size + 2)
			place(ring, size / 0.86, t * 80, 0)
			return
		end
		local close = smooth(t / CLOSE)
		local hole = far * 1.2 * (1 - close)
		iris.Size = UDim2.fromOffset(hole + 2, hole + 2) -- à 0, le contour ne serait pas dessiné
		place(ring, hole / 0.86, t * 120, if t < CLOSE then 0 else 1) -- 0,86 : diamètre de l'anneau dans sa case

		local turn = if still then 0 else t
		local clear = 1 - smooth((t - 0.15) / CLOSE)
		place(deep, far * (1.9 - 0.4 * close), turn * -14, clear)
		place(middle, far * (1.7 - 0.5 * close), turn * -32, 0.3 + 0.7 * clear)
		place(rim, far * (1.5 - 0.35 * close), turn * -55, 0.25 + 0.75 * clear)
		place(glow, view.Y * (1.25 + 0.06 * math.sin(turn * 2.4)), 0, 0.25 + 0.75 * clear)
		for i, star in flying do -- aspirées en spirale vers l'arène
			local k = (turn * (0.22 + i % 5 * 0.03) + i / #flying) % 1
			local angle = i * 2.4 + k * 4
			local away = far * 0.55 * (1 - k) ^ 0.8
			star.Position = UDim2.new(0.5, math.cos(angle) * away, 0.52, math.sin(angle) * away)
			place(star, view.Y * 0.06 * (1 - k * 0.7), t * 90, math.max(clear, 1 - 4 * k))
		end
		-- Elle surgit une fois l'écran fermé, puis s'approche lentement : on tombe dedans.
		local rise = ease((t - CLOSE) / 0.6)
		local size = view.Y * 0.5 * rise * (1 + 0.12 * (1 - math.exp(-t / 9)))
		window.Visible = rise > 0
		window.Size = UDim2.fromOffset(size, size)
		frame.Visible = window.Visible
		frame.Size = UDim2.fromOffset(size + view.Y * 0.045, size + view.Y * 0.045)
		ink.Thickness = view.Y * 0.012
		place(halo, size * 1.5, turn * -120, if rise > 0 then 0 else 1)
		ShinyText.draw(word, t, CLOSE + 0.15, LOOK, fit(word, view, 0.14))
		stop.TextTransparency = 1 - smooth((t - CLOSE - 0.5) / 0.4)
		local stroke = stop:FindFirstChildOfClass("UIStroke")
		if stroke then
			stroke.Transparency = stop.TextTransparency
		end
	end
	link = RunService.RenderStepped:Connect(draw)
	draw()

	-- Le même écran, figé, pendant la téléportation : sinon Roblox affiche le sien par-dessus.
	task.delay(CLOSE + 1.3, function()
		if gui.Parent and not opened then
			local copy = gui:Clone()
			copy.Parent = nil
			TeleportService:SetTeleportGui(copy)
		end
	end)

	return function()
		if not opened then
			opened = os.clock()
			pcall(TeleportService.SetTeleportGui, TeleportService, nil :: any) -- pas cet écran au prochain voyage
			inside.Visible = false
			shield.Active = false
		end
	end
end

return QueuePortal
