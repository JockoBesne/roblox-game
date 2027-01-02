--!strict
-- Relie l'état de la manche (attributs écrits par le serveur, voir Types.luau) aux écrans : HUD, Announcer, Recap.
-- - Phase, Wave, Won, EndsAt sur ReplicatedStorage (EndsAt écrit en dernier : l'écouter suffit) ;
-- - Lives, MaxLives, Coins, Score, Alive, DashStored, DashSince, DashCooldown, DashCharges sur le joueur local ;
-- - RunStats sur le joueur local (récap de sa Coupe, écrit à son élimination ou à la fin) : Recap.
-- Un joueur qui arrive en cours de manche lit tout une fois au démarrage, sans rejouer les annonces passées.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local DashCharge = require(ReplicatedStorage.Shared.Util.DashCharge)
local Texts = require(ReplicatedStorage.Shared.Texts)
local Announcer = require(script.Parent.Announcer)
local Cartoon = require(script.Parent.Cartoon)
local HUD = require(script.Parent.HUD)
local Recap = require(script.Parent.Recap)
local Sounds = require(script.Parent.Sounds)
local TribuneDraw = require(script.Parent.TribuneDraw)

local RoundView = { Place = "Match" } -- partie seulement (Shared/Bootstrap)

local player = Players.LocalPlayer
local RUNNING = { Starting = true, Intro = true, Wave = true, Pause = true }
local TIMED = { Wave = true, Pause = true }

local lastPhase: string? = nil

local function number(instance: Instance, name: string): number
	local value = instance:GetAttribute(name)
	return if typeof(value) == "number" and value == value then value else 0
end

local function phase(): string
	local value = ReplicatedStorage:GetAttribute("Phase")
	return if typeof(value) == "string" then value else "Lobby"
end

local function playing(): boolean
	return player:GetAttribute("Alive") == true
end

-- Annonces de début d'étape (seulement quand la phase change devant le joueur).
local function announce(current: string)
	local wave = number(ReplicatedStorage, "Wave")
	if current == "Starting" then
		-- Les annonces ont leurs fondus : durées raccourcies pour finir avant l'étape suivante.
		Announcer.show(Texts.Ready, Config.Round.StartingDuration * 0.4)
		Announcer.show(Texts.Go, Config.Round.StartingDuration * 0.2, Cartoon.GREEN)
		-- Trois coups pendant « Prêt… », puis le départ avec « Partez ! » (après le fondu de 0,2 s de l'Announcer).
		local step = (Config.Round.StartingDuration * 0.4 + 0.2) / 3
		for i, name: Sounds.Name in { "CountTick3", "CountTick2", "CountTick1", "CountGo" } :: { Sounds.Name } do
			task.delay((i - 1) * step, Sounds.play, name)
		end
	elseif current == "Intro" then
		Announcer.show(string.format(Texts.Wave, wave), Config.Round.IntroDuration * 0.6)
		Sounds.play("WaveStart")
	elseif current == "Pause" then
		Sounds.play("WaveClear")
		if playing() and number(player, "Coins") > 0 then
			task.delay(1.5, Sounds.play, "Coins" :: Sounds.Name) -- pièces de la vague (Systems/Lives), après la fanfare
		end
	end -- End gagnée : « Arène vaincue ! » est dans la scène de Controllers/Mogged
	if current == "Starting" or current == "Lobby" then
		Recap.hide() -- nouvelle Coupe : le récap de la précédente part
	end
end

-- Récap de sa Coupe (Systems/RunStats) : à l'élimination, ou à la fin pour ceux encore en jeu.
local function onRunStats()
	local raw = player:GetAttribute("RunStats")
	if typeof(raw) ~= "string" or number(player, "ReviveUntil") > 0 then
		return -- à terre, seconde chance en cours (Systems/Revive) : sa Coupe n'est pas finie
	end
	local ok, run = pcall(HttpService.JSONDecode, HttpService, raw)
	if ok and typeof(run) == "table" then
		Recap.show(run)
	end
end

local function onRoundChanged()
	local current = phase()
	HUD.setVisible(RUNNING[current] == true)
	HUD.showCoins(ReplicatedStorage:GetAttribute("Training") ~= true)
	HUD.setWave(math.max(1, number(ReplicatedStorage, "Wave"))) -- pas de « Vague 0 » pendant le départ
	if lastPhase ~= nil and lastPhase ~= current then
		announce(current)
	end
	lastPhase = current
end

local livesShown = 0

local function onLivesChanged()
	-- Un cœur de plus. De 0 à 1 : Phénix ou seconde chance, qui ont leur son.
	local lives = number(player, "Lives")
	if livesShown > 0 and lives > livesShown and playing() and phase() ~= "Starting" and phase() ~= "Lobby" then
		Sounds.play("HeartUp")
	end
	livesShown = lives
	HUD.setLives(number(player, "Lives"), number(player, "MaxLives"))
end

local function onAliveChanged()
	HUD.showScore(playing()) -- éliminé : la ligne « Spectateur » (Announcer) prend cette place
	if not playing() and RUNNING[phase()] then
		Announcer.show(Texts.Eliminated, nil, Cartoon.RED)
	end
end

local recoveryShown: number? = nil

-- Minuteur, ligne d'état et jauge du dash : recalculés à chaque image depuis le temps serveur.
local function onFrame()
	local now = workspace:GetServerTimeNow()
	local current = phase()
	local endsAt = number(ReplicatedStorage, "EndsAt")
	local left = endsAt - now

	HUD.setTimer(if TIMED[current] then left else nil)

	-- Phase absente : le serveur cherche encore son mode (Systems/Round), rien à annoncer.
	if current == "Lobby" and ReplicatedStorage:GetAttribute("Phase") ~= nil then
		Announcer.setStatus(
			if endsAt == math.huge
				then Texts.WaitingForPlayers
				else string.format(Texts.NextRoundIn, math.max(0, math.ceil(left)))
		)
	elseif RUNNING[current] and not playing() and not Recap.isOpen() and not TribuneDraw.isOpen() then
		Announcer.setStatus(Texts.Spectating)
	else
		Announcer.setStatus(nil)
	end

	local charges = DashCharge.limit(number(player, "DashCharges"))
	local state = { stored = number(player, "DashStored"), since = number(player, "DashSince") }
	local stored, fill = DashCharge.progress(state, now, number(player, "DashCooldown"), charges)
	HUD.setDashCharge(stored, fill, charges)

	-- Bonus Récupération : barre tant qu'un cœur est en train de revenir. Le compte ne tourne qu'en vague
	-- (Systems/Lives) : ailleurs, la barre garde sa dernière valeur.
	local recoveryAt = number(player, "RecoveryAt")
	if recoveryAt <= 0 or not playing() then
		recoveryShown = nil
	elseif current == "Wave" or recoveryShown == nil then
		recoveryShown = 1 - (recoveryAt - now) / Config.Lives.RecoveryTime
	end
	HUD.setRecovery(recoveryShown)
end

function RoundView.start()
	ReplicatedStorage:GetAttributeChangedSignal("EndsAt"):Connect(onRoundChanged)
	player:GetAttributeChangedSignal("Lives"):Connect(onLivesChanged)
	player:GetAttributeChangedSignal("MaxLives"):Connect(onLivesChanged)
	player:GetAttributeChangedSignal("Coins"):Connect(function()
		HUD.setCoins(number(player, "Coins"))
	end)
	player:GetAttributeChangedSignal("Score"):Connect(function()
		HUD.setScore(number(player, "Score"))
	end)
	player:GetAttributeChangedSignal("Alive"):Connect(onAliveChanged)
	player:GetAttributeChangedSignal("RunStats"):Connect(onRunStats)

	-- Arrivée (éventuellement en cours de manche) : tout afficher une fois, sans annonce.
	onRoundChanged()
	onLivesChanged()
	onRunStats()
	HUD.setCoins(number(player, "Coins"))
	HUD.setScore(number(player, "Score"))
	HUD.showScore(playing())
	RunService.RenderStepped:Connect(onFrame)
end

return RoundView
