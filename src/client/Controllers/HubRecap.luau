--!strict
-- Hub : récap de la dernière Coupe au retour (GAME.md, section 4, « Le hub », #163). Le serveur publie l'attribut
-- LastRun (JSON, Systems/PlayerData) une seule fois, depuis la sauvegarde ; on l'affiche quand il arrive.
-- Statistiques de la Coupe (grille de Controllers/RunSummary : temps, vague, arène, score, XP, pièces, combo,
-- esquives…), nouveautés (record, arène) et barre d'XP de Controllers/XPBar.
-- « PLAY AGAIN » entre dans la file (remote PlayAgain), « Fermer » cache le panneau.

local AvatarEditorService = game:GetService("AvatarEditorService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Cartoon = require(script.Parent.Cartoon)
local Freeze = require(script.Parent.Freeze)
local Juice = require(script.Parent.Juice)
local Level = require(ReplicatedStorage.Shared.Util.Level)
local Net = require(ReplicatedStorage.Shared.Net)
local Texts = require(ReplicatedStorage.Shared.Texts)
local RunSummary = require(script.Parent.RunSummary)
local XPBar = require(script.Parent.XPBar)
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)

local HubRecap = { Place = "Hub" } -- hub seulement (Shared/Bootstrap)

local count = RunSummary.count
local askedFavorite = false

local function show(run: any)
	local player = Players.LocalPlayer
	local playerGui = player:WaitForChild("PlayerGui")
	local old = playerGui:FindFirstChild("HubRecap")
	if old then
		Freeze.freeStick(old)
		old:Destroy()
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "HubRecap"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 20 -- au-dessus du porte-monnaie et de la file
	gui.Parent = playerGui

	-- Fenêtre au centre : les coins bas restent libres (joystick et boutons sur téléphone).
	local _, content, scale = RunSummary.window(gui, Texts.HubRecapTitle, Cartoon.YELLOW)
	local compact = gui.AbsoluteSize.Y < 500 -- téléphone : barre plus haute, pour rester lisible
	-- La grille rétrécit d'autant que les nouveautés et le « presque ! » prennent de place.
	local lines = RunSummary.news(content, run, 2)
	RunSummary.grid(content, run, 1, (if compact then 0.52 else 0.56) - 0.05 * lines)

	-- Barre de niveau du joueur (la même qu'au hub), qui se remplit de l'XP de cette Coupe.
	local xp = count(player:GetAttribute("XP"))
	local before = math.max(0, xp - count(run.XP))
	local levelUp = Level.of(before) < Level.of(xp)
	if levelUp then
		local text = Cartoon.upper(Texts.HubRecapLevelUp)
		local level = Cartoon.label(content, "Level", text, 26, Cartoon.YELLOW[1], 2)
		level.LayoutOrder = 5
		level.Size = UDim2.fromScale(0.9, 0.04)
	end
	local box = Instance.new("Frame")
	box.Name = "XPBar"
	box.LayoutOrder = 6
	box.BackgroundTransparency = 1
	box.Size = UDim2.fromScale(0.5, if compact then 0.24 else 0.19)
	box.Parent = content
	XPBar.gain(box, before, xp, 0.6, scale)

	local row = Instance.new("Frame")
	row.Name = "Buttons"
	row.LayoutOrder = 7
	row.BackgroundTransparency = 1
	row.Size = UDim2.fromScale(0.8, 0.1)
	row.Parent = content
	local rowLayout = Instance.new("UIListLayout")
	rowLayout.FillDirection = Enum.FillDirection.Horizontal
	rowLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	rowLayout.Padding = UDim.new(0.04, 0)
	rowLayout.Parent = row

	local closed = false -- double clic : une seule fermeture, une seule entrée dans la file
	local function close()
		closed = true
		Freeze.freeStick(gui)
		local tween = TweenService:Create(scale, TweenInfo.new(0.15), { Scale = 0 })
		tween.Completed:Connect(function()
			gui:Destroy()
			if levelUp then
				XPBar.celebrate()
			end
		end)
		tween:Play()
		-- Bon moment pour proposer les favoris : arène atteinte pour la première fois, ce qui n'arrive que quelques fois.
		if not askedFavorite and run.NewArena then
			askedFavorite = true
			task.delay(1, function()
				local ok, err = pcall(function()
					AvatarEditorService:PromptSetFavorite(Config.Places.Hub, Enum.AvatarItemType.Asset, true)
				end)
				if not ok then
					warn(`[HubRecap] favoris : {err}`)
				end
			end)
		end
	end
	local again = Cartoon.button(row, "PlayAgain", Cartoon.upper(Texts.PlayAgain), Cartoon.GREEN, 30)
	again.Size = UDim2.fromScale(0.48, 1)
	Juice.shine(again, true)
	again.Modal = true -- libère la souris (caméra libre, première personne) tant que le récap est là
	again.Activated:Connect(function()
		if closed then
			return
		end
		Net.fireServer("PlayAgain")
		close()
	end)
	local closeButton = Cartoon.button(row, "Close", Cartoon.upper(Texts.Close), Cartoon.BLUE, 30)
	closeButton.Size = UDim2.fromScale(0.38, 1)
	closeButton.Activated:Connect(function()
		if not closed then
			close()
		end
	end)

	-- Manette : pas plus tôt, un saut appuierait dessus ; « Fermer », pour qu'un saut ne lance pas une partie.
	Freeze.select(closeButton, Config.Round.RecapGuard, function()
		return not closed and gui.Parent ~= nil and not Freeze.held()
	end)
	Juice.say("UiOpen")
	TweenService:Create(scale, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
		:Play()
end

function HubRecap.start()
	local player = Players.LocalPlayer
	local function onLastRun()
		local raw = player:GetAttribute("LastRun")
		if typeof(raw) ~= "string" then
			return
		end
		local ok, run = pcall(HttpService.JSONDecode, HttpService, raw)
		if ok and typeof(run) == "table" then
			show(run)
		end
	end
	player:GetAttributeChangedSignal("LastRun"):Connect(onLastRun)
	onLastRun()
end

return HubRecap
