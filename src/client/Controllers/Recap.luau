--!strict
-- Récap de fin de manche (GAME.md, section 4, « La fin de manche » : au prototype, vague atteinte et pièces gagnées).
-- Affichage seulement : c'est le serveur qui envoie le résultat.
--   Recap.show({ wave = 8, coins = 130 }) : affiche le panneau après RecapDelay, qui se cache seul à EndDuration.
--   Recap.hide()                          : le cache tout de suite.
-- L'interface est créée à la première utilisation.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Texts = require(ReplicatedStorage.Shared.Texts)

local OPEN = TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local CLOSE = TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.In)

export type Result = { wave: number, coins: number }

local Recap = { Place = "Match" } -- partie seulement (Shared/Bootstrap)

type Ui = { panel: Frame, scale: UIScale, wave: TextLabel, coins: TextLabel }
local ui: Ui? = nil
local shownCount = 0 -- chaque affichage a son numéro : un vieux minuteur ne cache pas un récap plus récent
local liveTween: Tween? = nil

local function makeLabel(
	parent: Instance,
	name: string,
	order: number,
	heightScale: number,
	maxTextSize: number
): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.LayoutOrder = order
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextScaled = true
	label.Size = UDim2.fromScale(0.9, heightScale)
	label.Parent = parent

	local sizeLimit = Instance.new("UITextSizeConstraint")
	sizeLimit.MaxTextSize = maxTextSize
	sizeLimit.Parent = label
	return label
end

local function ensureGui(): Ui
	if ui then
		return ui
	end
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	-- Un autre appel a pu créer l'interface pendant l'attente ci-dessus : pas de doublon.
	local existing = ui
	if existing then
		return existing
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "Recap"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 20 -- au-dessus du HUD, sous les annonces
	gui.Parent = playerGui

	-- Panneau au centre : les coins bas gauche et bas droit restent libres (joystick et boutons sur téléphone).
	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	-- Sous la zone des annonces (Announcer, 23 % à 37 % de la hauteur) pour qu'« Arène vaincue ! » reste lisible.
	panel.Position = UDim2.fromScale(0.5, 0.62)
	panel.Size = UDim2.fromScale(0.5, 0.48)
	panel.BackgroundColor3 = Color3.fromRGB(20, 24, 40)
	panel.BackgroundTransparency = 0.15
	panel.Visible = false
	panel.Parent = gui

	local ratio = Instance.new("UIAspectRatioConstraint")
	ratio.AspectRatio = 1.6
	ratio.Parent = panel

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.08, 0)
	corner.Parent = panel

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Vertical
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0.04, 0)
	layout.Parent = panel

	local scale = Instance.new("UIScale")
	scale.Parent = panel

	local title = makeLabel(panel, "Title", 1, 0.26, 60)
	title.Text = Texts.RecapTitle
	title.TextColor3 = Color3.fromRGB(255, 210, 70)

	local created: Ui = {
		panel = panel,
		scale = scale,
		wave = makeLabel(panel, "Wave", 2, 0.18, 40),
		coins = makeLabel(panel, "Coins", 3, 0.18, 40),
	}
	ui = created
	return created
end

local function playTween(tween: Tween)
	if liveTween then
		liveTween:Cancel()
	end
	liveTween = tween
	tween:Play()
end

local MAX_COUNT = 1e9 -- au-delà, c'est forcément une erreur

-- Nombre entier positif ou nul pour string.format("%d"), même si on reçoit 8.5, -3, NaN ou l'infini.
local function toCount(value: number): number
	if typeof(value) ~= "number" or value ~= value or value > MAX_COUNT then
		return 0
	end
	return math.max(0, math.floor(value))
end

function Recap.show(result: Result)
	local view = ensureGui()
	view.wave.Text = string.format(Texts.RecapWave, toCount(result.wave))
	view.coins.Text = string.format(Texts.RecapCoins, toCount(result.coins))

	shownCount += 1
	local myNumber = shownCount
	-- Apparaît après RecapDelay : on voit d'abord la victoire ou l'élimination (animations et effets).
	task.delay(Config.Round.RecapDelay, function()
		if shownCount ~= myNumber then
			return
		end
		view.scale.Scale = 0.5
		view.panel.Visible = true
		playTween(TweenService:Create(view.scale, OPEN, { Scale = 1 }))
	end)
	task.delay(Config.Round.EndDuration, function()
		if shownCount == myNumber then
			Recap.hide()
		end
	end)
end

function Recap.hide()
	local view = ui
	shownCount += 1 -- annule l'apparition et le minuteur en cours
	if not view or not view.panel.Visible then
		return
	end
	local tween = TweenService:Create(view.scale, CLOSE, { Scale = 0 })
	playTween(tween)
	tween.Completed:Connect(function(state)
		if state == Enum.PlaybackState.Completed then
			view.panel.Visible = false
		end
	end)
end

return Recap
