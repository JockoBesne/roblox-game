--!strict
-- Hub : la file d'attente vue par le joueur (#130), tant qu'il y est (attribut InQueue).
-- - Il entre dans le portail : tourbillon et « LA COUPE T'ATTEND » (Controllers/QueuePortal), puis le panneau de recherche
--   (Controllers/QueuePanel) : joueurs trouvés, compte à rebours, de quoi patienter.
-- - Un menu ou la carte d'un portail est ouvert : le panneau laisse la place à un bandeau dans la barre du haut.
-- - Fin du compte à rebours : l'écran se referme sur la première arène, jusqu'à la partie.
-- - Départ raté (attribut TravelFailedAt) : l'écran se rouvre et le bandeau le dit quelques secondes.
-- La file elle-même est au serveur (Systems/Queue). Pendant le tuto, Controllers/Tutorial cache QueueView et QueueBanner.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Cartoon = require(script.Parent.Cartoon)
local Config = require(ReplicatedStorage.Shared.Config)
local Freeze = require(script.Parent.Freeze)
local Images = require(script.Parent.Images)
local Net = require(ReplicatedStorage.Shared.Net)
local PortalWindow = require(script.Parent.PortalWindow)
local QueuePanel = require(script.Parent.QueuePanel)
local QueuePortal = require(script.Parent.QueuePortal)
local Sounds = require(script.Parent.Sounds)
local Texts = require(ReplicatedStorage.Shared.Texts)

local TICK = 0.1 -- secondes entre deux mises à jour
local FAILED_SHOWN = 5 -- secondes
local INTRO = 1.5 -- secondes : le panneau arrive quand le titre du portail file vers lui
local CALLS: { Sounds.Name } = { "CountTick1", "CountTick2", "CountTick3" } -- par secondes restantes
local LATE = 0.6 -- secondes : sorti de la file si près de zéro, c'est le départ
local SHOWN = 1.6 -- secondes : l'écran de départ finit de se fermer avant de se rouvrir (échec immédiat)
local STUCK = 40 -- secondes : ni partie ni échec annoncé, on rend l'écran
local WIDTH = 360 -- pixels
local RIGHT = 205 -- pixels gardés à droite de la barre : pièces et roue dentée (Controllers/Wallet, SettingsMenu)

local QueueView = { Place = "Hub" } -- hub seulement (Shared/Bootstrap)

local function screen(name: string, order: number, insets: Enum.ScreenInsets): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.ResetOnSpawn = false
	gui.DisplayOrder = order
	gui.ScreenInsets = insets
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return gui
end

-- Bandeau dans la barre de Roblox, à droite de ses icônes : il ne recouvre pas les menus ouverts.
local function banner(onLeave: () -> ()): (Frame, TextLabel, TextButton)
	local gui = screen("QueueBanner", 15, Enum.ScreenInsets.TopbarSafeInsets)
	local bar = Instance.new("Frame")
	bar.AnchorPoint = Vector2.new(0.5, 0.5)
	bar.Active = true -- un appui à côté de « Quitter » ne traverse pas jusqu'au menu ouvert
	bar.Visible = false
	Cartoon.corner(bar, UDim.new(0.3, 0))
	Cartoon.outline(bar, 2.5)
	Cartoon.paint(bar, Cartoon.WINDOW)
	bar.Parent = gui
	-- Au centre de la barre ; sur un petit écran, décalé à gauche (et réduit s'il le faut) pour laisser les pièces.
	local function fit()
		local room = gui.AbsoluteSize.X
		local width = math.min(WIDTH, room - RIGHT)
		bar.Size = UDim2.new(0, width, 0.86, 0)
		bar.Position = UDim2.new(0.5, math.min(0, room / 2 - RIGHT - width / 2), 0.5, 0)
	end
	fit()
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	local text = Cartoon.label(bar, "Text", "", 22, nil, 2)
	text.TextXAlignment = Enum.TextXAlignment.Left
	text.Position = UDim2.fromScale(0.04, 0.15)
	local leave = Cartoon.button(bar, "Leave", Texts.QueueLeave, Cartoon.RED, 18)
	leave.AnchorPoint = Vector2.new(1, 0.5)
	leave.Position = UDim2.fromScale(0.97, 0.5)
	leave.Size = UDim2.fromScale(0.26, 0.72)
	leave.Activated:Connect(onLeave)
	return bar, text, leave
end

function QueueView.start()
	local player = Players.LocalPlayer
	local playerGui = player:WaitForChild("PlayerGui")
	local leaving = false -- « Quitter » : la sortie n'est pas un départ
	local endsAt = 0
	local function onLeave()
		if endsAt - workspace:GetServerTimeNow() < 0.5 then
			return -- trop tard : le groupe part
		end
		leaving = true
		Net.fireServer("LeaveQueue")
	end
	local gui = screen("QueueView", 8, Enum.ScreenInsets.CoreUISafeInsets) -- sous les menus et PortalCard
	local panel = QueuePanel.new(gui, onLeave)
	local bar, text, leave = banner(onLeave)
	task.spawn(Images.load, { PortalWindow.SHEET })

	local failedAt: unknown, failedUntil = nil, 0
	local wasQueued, entered = false, 0
	local called = 0
	local reopen: (() -> ())?, departed = nil, 0
	while true do
		local now = workspace:GetServerTimeNow()
		local inQueue = player:GetAttribute("InQueue") == true
		-- Lu en boucle : l'attribut peut être posé avant que ce contrôleur démarre (retour d'une partie).
		local latest = player:GetAttribute("TravelFailedAt")
		if latest ~= failedAt then
			failedAt, failedUntil = latest, os.clock() + (if reopen then SHOWN else 0) + FAILED_SHOWN
		end
		if inQueue and not wasQueued then
			entered, called, leaving = os.clock(), 0, false
			panel.reset()
			if gui.Enabled then
				Sounds.play("PortalEnter")
				QueuePortal.enter()
			end
		elseif wasQueued and not inQueue and not leaving and endsAt - now < LATE and not reopen then
			reopen, departed = QueuePortal.depart(), os.clock()
			Sounds.play("CountGo")
		end
		wasQueued = inQueue
		local failed = not inQueue and os.clock() < failedUntil
		local gone = os.clock() - departed
		if reopen and gone > SHOWN and (failed or inQueue or gone > STUCK) then
			reopen()
			reopen = nil
		end

		local card = playerGui:FindFirstChild("PortalCard")
		local busy = Freeze.held() or (card ~= nil and card:FindFirstChild("Card") ~= nil)
		panel.show(inQueue and not busy and os.clock() - entered >= INTRO)
		bar.Visible = gui.Enabled and (failed or (inQueue and busy))
		leave.Visible = inQueue
		text.Size = UDim2.fromScale(if inQueue then 0.64 else 0.92, 0.7)
		if failed then
			text.Text = Texts.TravelFailed
		elseif inQueue then
			local value = player:GetAttribute("QueueCount")
			local ends = player:GetAttribute("QueueEndsAt")
			local count = if typeof(value) == "number" then value else 1
			endsAt = if typeof(ends) == "number" then ends else endsAt
			local left = endsAt - now
			local second = math.max(0, math.ceil(left))
			text.Text = `{string.format(Texts.QueueStartsIn, second)} · {count}/{Config.Queue.MaxPlayers}`
			panel.update(count, left)
			-- Départ rapide (première Coupe) : laisse finir le son d'entrée avant « 3 ».
			if second ~= called and CALLS[second] and os.clock() - entered >= 0.5 then
				if second == #CALLS then
					Sounds.play("MatchFound")
				end
				called = second
				Sounds.play(CALLS[second])
				if gui.Enabled then
					QueuePortal.beat()
				end
			end
		end
		task.wait(TICK)
	end
end

return QueueView
