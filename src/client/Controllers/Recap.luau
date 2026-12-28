--!strict
-- Récap de la Coupe dans la partie (GAME.md, section 4, « La fin de manche ») : tout ce que le joueur a fait.
-- Affichage seulement : le serveur compte et publie l'attribut RunStats (Systems/RunStats), relié par RoundView.
--   Recap.show(run) : affiche le panneau après RecapDelay (on voit d'abord l'élimination), ou après la scène de victoire
--     contre le vampire (VictoryRecapDelay, Controllers/Mogged).
--     Il reste jusqu'à « Fermer », Recap.hide() ou le retour au hub ; le bouton « Rejouer » (Controllers/Replay,
--     en haut à droite) reste libre et utilisable.
--   Recap.hide() : le cache tout de suite.
--   Recap.isOpen() : affiché ou sur le point de l'être (les Tribunes attendent sa fermeture).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Cartoon = require(script.Parent.Cartoon)
local Config = require(ReplicatedStorage.Shared.Config)
local Texts = require(ReplicatedStorage.Shared.Texts)
local Replay = require(script.Parent.Replay)
local RunSummary = require(script.Parent.RunSummary)
local XPBar = require(script.Parent.XPBar)

local OPEN = TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local CLOSE = TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.In)

local Recap = { Place = "Match" } -- partie seulement (Shared/Bootstrap)

local current: ScreenGui? = nil
local shownCount = 0 -- chaque affichage a son numéro : une apparition en attente n'écrase pas un récap plus récent
local open = false

function Recap.isOpen(): boolean
	return open
end

local function build(run: any): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = "Recap"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 20 -- au-dessus du HUD, sous les annonces
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	-- Victoire : bandeau jaune ; Coupe finie avant la fin : bandeau violet. Les coins bas restent libres (joystick et
	-- boutons sur téléphone), le coin haut droit aussi (bouton « Rejouer »).
	local won = run.Won == true
	local _, content, scale = RunSummary.window(
		gui,
		if won then Texts.RecapTitle else Texts.RecapOver,
		if won then Cartoon.YELLOW else Cartoon.VIOLET
	)
	local compact = gui.AbsoluteSize.Y < 500 -- téléphone : barre d'XP plus haute, pour rester lisible
	RunSummary.grid(content, run, 1, if compact then 0.58 else 0.64)
	RunSummary.news(content, run, 2)

	-- En bas : la barre d'XP du joueur, qui se remplit de l'XP de cette Coupe, puis le choix : repartir tout de suite
	-- (« Rejouer ») ou rester (« Rester » en tribune, « Fermer » en fin de Coupe).
	local bottom = Instance.new("Frame")
	bottom.Name = "Bottom"
	bottom.LayoutOrder = 9
	bottom.BackgroundTransparency = 1
	bottom.Size = UDim2.fromScale(0.94, if compact then 0.27 else 0.2)
	bottom.Parent = content
	local before = run.XPBefore
	local hasBar = typeof(before) == "number" -- absent tant que la sauvegarde n'est pas chargée
	if hasBar then
		local box = Instance.new("Frame")
		box.Name = "XPBar"
		box.BackgroundTransparency = 1
		box.Size = UDim2.fromScale(0.4, 1)
		box.Parent = bottom
		XPBar.gain(box, before, before + RunSummary.count(run.XP), 1.6, scale)
	end

	local again = Cartoon.button(bottom, "Replay", Cartoon.upper(Texts.Replay), Cartoon.GREEN, 30)
	again.AnchorPoint = Vector2.new(0.5, 0.5)
	again.Position = UDim2.fromScale(if hasBar then 0.57 else 0.3, 0.55)
	again.Size = UDim2.fromScale(0.28, 0.55)
	local shownAt = os.clock()
	again.Activated:Connect(function()
		if os.clock() - shownAt < Config.Round.RecapGuard then
			return
		end
		Recap.hide()
		Replay.go()
	end)

	local over = ReplicatedStorage:GetAttribute("Phase") == "End"
	local label = Cartoon.upper(if over then Texts.Close else Texts.Stay)
	local close = Cartoon.button(bottom, "Close", label, Cartoon.BLUE, 30)
	close.AnchorPoint = Vector2.new(0.5, 0.5)
	close.Position = UDim2.fromScale(if hasBar then 0.86 else 0.7, 0.55)
	close.Modal = true -- libère la souris (caméra libre, première personne) tant que le récap est là
	close.Size = UDim2.fromScale(0.28, 0.55)
	close.Activated:Connect(function()
		Recap.hide()
	end)

	TweenService:Create(scale, OPEN, { Scale = 1 }):Play()
	return gui
end

function Recap.show(run: any)
	Recap.hide()
	open = true
	local myNumber = shownCount
	local wait = if run.Won == true then Config.Round.VictoryRecapDelay else Config.Round.RecapDelay
	task.delay(wait, function()
		if shownCount == myNumber then
			current = build(run)
		end
	end)
end

function Recap.hide()
	shownCount += 1 -- annule une apparition en attente
	open = false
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
