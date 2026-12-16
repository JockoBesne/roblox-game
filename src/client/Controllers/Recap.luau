--!strict
-- Récap de la Coupe dans la partie (GAME.md, section 4, « La fin de manche ») : tout ce que le joueur a fait.
-- Affichage seulement : le serveur compte et publie l'attribut RunStats (Systems/RunStats), relié par RoundView.
--   Recap.show(run) : affiche le panneau après RecapDelay (on voit d'abord l'élimination ou la victoire).
--     Il reste jusqu'à « Fermer », Recap.hide() ou le retour au hub ; le bouton « Rejouer » (Controllers/Replay,
--     en haut à droite) reste libre et utilisable.
--   Recap.hide() : le cache tout de suite.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Texts = require(ReplicatedStorage.Shared.Texts)
local RunSummary = require(script.Parent.RunSummary)

local OPEN = TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local CLOSE = TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
local GOLD = Color3.fromRGB(255, 210, 70)
local DARK = Color3.fromRGB(20, 24, 40)

local Recap = { Place = "Match" } -- partie seulement (Shared/Bootstrap)

local current: ScreenGui? = nil
local shownCount = 0 -- chaque affichage a son numéro : une apparition en attente n'écrase pas un récap plus récent

local function label(parent: Instance, order: number, height: number, text: string, color: Color3): TextLabel
	local l = Instance.new("TextLabel")
	l.LayoutOrder = order
	l.BackgroundTransparency = 1
	l.Size = UDim2.fromScale(0.9, height)
	l.Font = Enum.Font.FredokaOne
	l.TextScaled = true
	l.TextColor3 = color
	l.Text = text
	l.Parent = parent
	return l
end

local function build(run: any): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = "Recap"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 20 -- au-dessus du HUD, sous les annonces
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	-- Panneau au centre : les coins bas gauche et bas droit restent libres (joystick et boutons sur téléphone),
	-- le coin haut droit aussi (bouton « Rejouer »).
	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromScale(0.62, 0.8)
	panel.BackgroundColor3 = DARK
	panel.BackgroundTransparency = 0.15
	panel.Parent = gui
	local ratio = Instance.new("UIAspectRatioConstraint")
	ratio.AspectRatio = 1.25
	ratio.AspectType = Enum.AspectType.ScaleWithParentSize -- tient dans l'écran d'un téléphone couché
	ratio.Parent = panel
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.06, 0)
	corner.Parent = panel
	local layout = Instance.new("UIListLayout")
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0.015, 0)
	layout.Parent = panel
	local scale = Instance.new("UIScale")
	scale.Scale = 0.5
	scale.Parent = panel

	label(panel, 1, 0.1, if run.Won == true then Texts.RecapTitle else Texts.RecapOver, GOLD)
	RunSummary.grid(panel, run, 2, 0.55)
	if run.NewRecord == true then
		label(panel, 3, 0.06, Texts.HubRecapNewRecord, GOLD)
	end
	if run.NewArena == true then
		label(panel, 4, 0.06, Texts.HubRecapNewArena, GOLD)
	end

	local close = Instance.new("TextButton")
	close.LayoutOrder = 5
	close.Modal = true -- libère la souris (caméra libre, première personne) tant que le récap est là
	close.Size = UDim2.fromScale(0.36, 0.08)
	close.BackgroundColor3 = Color3.fromRGB(200, 205, 220)
	close.Font = Enum.Font.FredokaOne
	close.TextScaled = true
	close.TextColor3 = DARK
	close.Text = Texts.Close
	close.Parent = panel
	local closeCorner = Instance.new("UICorner")
	closeCorner.CornerRadius = UDim.new(0.3, 0)
	closeCorner.Parent = close
	close.Activated:Connect(function()
		Recap.hide()
	end)

	TweenService:Create(scale, OPEN, { Scale = 1 }):Play()
	return gui
end

function Recap.show(run: any)
	Recap.hide()
	local myNumber = shownCount
	task.delay(Config.Round.RecapDelay, function()
		if shownCount == myNumber then
			current = build(run)
		end
	end)
end

function Recap.hide()
	shownCount += 1 -- annule une apparition en attente
	local gui = current
	current = nil
	if not gui then
		return
	end
	local panel = gui:FindFirstChild("Panel")
	local scale = panel and panel:FindFirstChildOfClass("UIScale")
	if not scale then
		gui:Destroy()
		return
	end
	local tween = TweenService:Create(scale, CLOSE, { Scale = 0 })
	tween.Completed:Connect(function()
		gui:Destroy()
	end)
	tween:Play()
end

return Recap
