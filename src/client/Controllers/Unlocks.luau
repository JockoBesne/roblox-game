--!strict
-- « SUCCÈS DÉBLOQUÉ ! » : un bandeau avec la médaille, le nom et la condition, à chaque succès obtenu, au hub et en partie.
-- Rien pendant une vague ni pendant le choix des cartes : les succès attendent leur tour, un par un. Si la vague suivante
-- arrive, le bandeau s'en va et celui qu'on n'a pas eu le temps de lire repassera.
-- Données : Controllers/Achievements (signal unlocked). Il ne bloque aucun clic.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local AchievementList = require(ReplicatedStorage.Shared.Achievements)
local Achievements = require(script.Parent.Achievements)
local Badge = require(script.Parent.Badge)
local Cartoon = require(script.Parent.Cartoon)
local Juice = require(script.Parent.Juice)
local PassArt = require(script.Parent.PassArt)
local Place = require(ReplicatedStorage.Shared.Place)
local Sparkles = require(script.Parent.Sparkles)
local Texts = require(ReplicatedStorage.Shared.Texts)

local T = Texts.Achievements
local box, place = PassArt.box, PassArt.place

local STAY, RUSHED = 2.8, 1.7 -- s à l'écran ; plus court quand plusieurs attendent
local CROWD = 2 -- à partir de combien en attente on se presse
local WIDTH, HEIGHT = 0.74, 0.15 -- en part de la hauteur de l'écran
local COMPACT = 1.3 -- téléphone en paysage : plus gros
local ARRIVE = TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local LEAVE = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
local MEDAL_POP = TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, false, 0.15)

local Unlocks = {}

local waiting: { AchievementList.Achievement } = {}
local showing = false

local function inWave(): boolean
	return ReplicatedStorage:GetAttribute("Phase") == "Wave"
end

local function busy(playerGui: Instance): boolean
	return inWave() or playerGui:FindFirstChild("BonusCards") ~= nil or playerGui:FindFirstChild("ChestOpening") ~= nil -- son voile cacherait le bandeau
end

-- Milieu du bandeau : en haut au hub et sur le récap ; en partie, sous le personnage (les annonces sont au-dessus).
local function height(playerGui: Instance): number
	if playerGui:FindFirstChild("Recap") then
		return 0.12
	end
	return if Place == "Hub" then 0.2 else 0.7
end

-- Renvoie false s'il a dû partir avant qu'on ait pu le lire.
local function show(playerGui: Instance, achievement: AchievementList.Achievement): boolean
	local colors = Badge.LOOKS[achievement.tier].ring
	local gui = Instance.new("ScreenGui")
	gui.Name = "Unlock"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 32 -- au-dessus des menus, des récaps (20) et des annonces (30), sous la seconde chance (35)
	gui.Parent = playerGui

	local zoom = if workspace.CurrentCamera.ViewportSize.Y < 500 then COMPACT else 1
	local banner = box(gui, "Banner")
	banner.AnchorPoint = Vector2.new(0.5, 0.5)
	banner.SizeConstraint = Enum.SizeConstraint.RelativeYY
	banner.Size = UDim2.fromScale(WIDTH * zoom, HEIGHT * zoom)
	banner.Position = UDim2.fromScale(0.5, height(playerGui))
	local scale = Instance.new("UIScale")
	scale.Scale = 0
	scale.Parent = banner

	local panel = box(banner, "Panel")
	panel.BackgroundTransparency = 0
	place(panel, 0.08, 0.06, 0.92, 0.88)
	Cartoon.corner(panel, UDim.new(0.28, 0))
	Cartoon.outline(panel, 4)
	Cartoon.glass(panel)
	Cartoon.paint(panel, Cartoon.VIOLET, true)
	local function line(name: string, text: string, size: number, color: Color3?, y: number, h: number)
		local label = Cartoon.label(panel, name, text, size, color, 2.5)
		label.TextXAlignment = Enum.TextXAlignment.Left
		place(label, 0.15, y, 0.81, h)
	end
	line("Title", T.Unlocked, 26, Cartoon.YELLOW[1], 0.08, 0.26)
	line("Name", Cartoon.upper(achievement.name), 44, nil, 0.33, 0.35)
	line("Condition", achievement.description, 20, Cartoon.WHITE[2], 0.67, 0.19)

	local rays = PassArt.sprite(banner, "Rays", { Cartoon.WHITE[1], colors[1] }, 0.1, 0.5, 2)
	rays.ImageTransparency = 0.2
	Juice.spin(rays, 10)
	local holder = box(banner, "Medal")
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.SizeConstraint = Enum.SizeConstraint.RelativeYY
	place(holder, 0.1, 0.5, 1.2, 1.2)
	holder.Rotation = -40
	local pop = Instance.new("UIScale")
	pop.Scale = 0
	pop.Parent = holder
	Badge.new(holder, achievement, true, false).Size = UDim2.fromScale(1, 1)

	TweenService:Create(scale, ARRIVE, { Scale = 1 }):Play()
	TweenService:Create(pop, MEDAL_POP, { Scale = 1 }):Play()
	TweenService:Create(holder, MEDAL_POP, { Rotation = 0 }):Play()
	Juice.say("UiReward")
	task.delay(0.4, function()
		if gui.Parent then
			Sparkles.burst(banner, Vector2.new(0.1, 0.5), colors, 3)
			Sparkles.burst(banner, Vector2.new(0.1, 0.5), Cartoon.YELLOW, 3)
		end
	end)

	local stay = if #waiting >= CROWD then RUSHED else STAY
	local started = os.clock()
	while os.clock() - started < stay and not busy(playerGui) do
		task.wait(0.1)
	end
	local read = os.clock() - started >= math.min(stay, RUSHED)
	local gone = TweenService:Create(scale, LEAVE, { Scale = 0 })
	gone:Play()
	gone.Completed:Wait()
	gui:Destroy()
	return read
end

local function run(playerGui: Instance)
	showing = true
	while #waiting > 0 do
		if busy(playerGui) then
			task.wait(0.25)
			continue
		end
		local achievement = table.remove(waiting, 1) :: AchievementList.Achievement
		if not show(playerGui, achievement) then
			table.insert(waiting, 1, achievement)
		end
	end
	showing = false
end

function Unlocks.init()
	Achievements.unlocked.connect(function(achievement)
		table.insert(waiting, achievement)
		if not showing then
			showing = true
			task.spawn(run, Players.LocalPlayer:WaitForChild("PlayerGui"))
		end
	end)
end

return Unlocks
