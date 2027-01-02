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
local Freeze = require(script.Parent.Freeze)
local Music = require(script.Parent.Music)
local Config = require(ReplicatedStorage.Shared.Config)
local Texts = require(ReplicatedStorage.Shared.Texts)
local Replay = require(script.Parent.Replay)
local RunSummary = require(script.Parent.RunSummary)
local Sounds = require(script.Parent.Sounds)
local TribuneBalls = require(script.Parent.TribuneBalls)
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

-- Bulle au-dessus de « Rester » : en tribune, on lance des balles (#387). Elle remplit la dernière case de la grille,
-- vide (nombre impair de lignes), et le haut de la bande des boutons. `x` : milieu du bouton à montrer.
local function tribuneHint(bottom: Frame, x: number): Frame
	local bubble = Instance.new("Frame")
	bubble.Name = "TribuneHint"
	bubble.BackgroundTransparency = 1
	bubble.AnchorPoint = Vector2.new(1, 1)
	bubble.Position = UDim2.fromScale(1, 0.15)
	bubble.Size = UDim2.fromScale(0.485, 0.52)
	bubble.Parent = bottom
	local arrow = Instance.new("Frame")
	arrow.Name = "Arrow"
	arrow.BackgroundColor3 = Cartoon.YELLOW[2]
	arrow.BorderSizePixel = 0
	arrow.AnchorPoint = Vector2.new(0.5, 0.5)
	arrow.Position = UDim2.fromScale(1 - (1 - x) / 0.485, 0.97)
	arrow.Size = UDim2.fromScale(0.3, 0.3)
	arrow.SizeConstraint = Enum.SizeConstraint.RelativeYY
	arrow.Rotation = 45
	arrow.Parent = bubble
	Cartoon.outline(arrow, 2)
	local plate = Instance.new("Frame")
	plate.Name = "Plate"
	plate.BorderSizePixel = 0
	plate.Size = UDim2.fromScale(1, 1)
	plate.Parent = bubble
	Cartoon.paint(plate, Cartoon.YELLOW)
	Cartoon.corner(plate, UDim.new(0.25, 0))
	Cartoon.outline(plate, 2)
	for i, kind in Config.Tribune.Order do
		local slot = Instance.new("Frame")
		slot.Name = kind
		slot.BackgroundTransparency = 1
		slot.AnchorPoint = Vector2.new(0.5, 0.5)
		slot.Position = UDim2.fromScale(0.09 + (i - 1) * 0.115, 0.5)
		slot.Size = UDim2.fromScale(0.13, 0.92)
		slot.Parent = plate
		TribuneBalls.view(slot, kind, 3)
	end
	local text = Cartoon.label(plate, "Text", Texts.TribuneHint, 30, Cartoon.INK, 0)
	text.TextXAlignment = Enum.TextXAlignment.Left
	text.AnchorPoint = Vector2.new(0, 0.5)
	text.Position = UDim2.fromScale(0.52, 0.5)
	text.Size = UDim2.fromScale(0.45, 0.84)

	-- Elle arrive après les lignes de la grille.
	local pop = Instance.new("UIScale")
	pop.Scale = 0
	pop.Parent = bubble
	local info = TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, false, 1.2)
	TweenService:Create(pop, info, { Scale = 1 }):Play()
	return bubble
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
	local over = ReplicatedStorage:GetAttribute("Phase") == "End"
	RunSummary.news(content, run, 2, not over)

	-- En bas : la barre d'XP du joueur, qui se remplit de l'XP de cette Coupe, puis le choix : repartir tout de suite
	-- (« Rejouer »), retourner au hub (« HUB ») ou rester (« Rester » en tribune, « Fermer » en fin de Coupe).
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
		box.Size = UDim2.fromScale(0.35, 1)
		box.Parent = bottom
		XPBar.gain(box, before, before + RunSummary.count(run.XP), 1.6, scale)
	end

	local function place(button: TextButton, x: number, width: number): number
		x -= if hasBar then 0 else 0.187 -- sans la barre : les trois boutons au milieu
		button.AnchorPoint = Vector2.new(0.5, 0.5)
		button.Position = UDim2.fromScale(x, 0.55)
		button.Size = UDim2.fromScale(width, 0.55)
		return x
	end
	local shownAt = os.clock()
	local function tooSoon(): boolean
		return os.clock() - shownAt < Config.Round.RecapGuard
	end
	local again = Cartoon.button(bottom, "Replay", Cartoon.upper(Texts.Replay), Cartoon.GREEN, 30)
	place(again, 0.4915, 0.235)
	again.Activated:Connect(function()
		if not tooSoon() then
			Recap.hide()
			Replay.go()
		end
	end)
	local hub = Replay.hubButton(bottom, 30)
	place(hub, 0.712, 0.17)
	hub.Activated:Connect(function()
		if not tooSoon() then
			Replay.hub() -- le récap reste ouvert : si le départ rate, on peut recommencer
		end
	end)

	local label = Cartoon.upper(if over then Texts.Close else Texts.Stay)
	local close = Cartoon.button(bottom, "Close", label, Cartoon.VIOLET, 30)
	local closeX = place(close, 0.9075, 0.185)
	close.Modal = true -- libère la souris (caméra libre, première personne) tant que le récap est là
	close.Activated:Connect(function()
		Recap.hide()
	end)
	if not over then
		local hint = tribuneHint(bottom, closeX)
		-- La Coupe finit pendant que le récap est ouvert : plus rien à lancer, « Rester » devient « Fermer ».
		local ended: RBXScriptConnection
		ended = ReplicatedStorage:GetAttributeChangedSignal("Phase"):Connect(function()
			if ReplicatedStorage:GetAttribute("Phase") == "End" then
				ended:Disconnect()
				hint:Destroy()
				Cartoon.setText(close, Cartoon.upper(Texts.Close))
			end
		end)
		gui.Destroying:Connect(function()
			ended:Disconnect()
		end)
	end

	-- Manette : pas plus tôt, un saut appuierait dessus ; « Rester », pour qu'un saut ne relance pas une partie.
	Freeze.select(close, Config.Round.RecapGuard, function()
		return current == gui and not Freeze.held()
	end)
	TweenService:Create(scale, OPEN, { Scale = 1 }):Play()
	Sounds.play(if won then "Victory" else "Defeat")
	Music.duck(4)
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
	Freeze.freeStick(gui)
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
