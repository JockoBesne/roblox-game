--!strict
-- Sons du joueur (Config.Sounds), entendus par lui seul : esquive, figure, palier (appelés par Controllers/Combo),
-- appui sur l'air du double saut (Controllers/Jump),
-- touché et éliminé (attributs InvincibleUntil et Alive écrits par le serveur).
--   Sounds.play(name, speedFactor?) : rejoue le son depuis le début ; speedFactor multiplie sa vitesse.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Config = require(ReplicatedStorage.Shared.Config)

export type Name = "Graze" | "Figure" | "Milestone" | "Hit" | "Eliminated" | "AirStep"
type Setting = { Id: string, Volume: number, Speed: number }

local Sounds = {}

local players: { [Name]: AudioPlayer } = {}
local settings: { [Name]: Setting } = {}

local function make(output: AudioDeviceOutput, name: Name, setting: Setting)
	if setting.Id == "" then
		return -- son pas encore importé : Sounds.play ne joue rien
	end
	local player = Instance.new("AudioPlayer")
	player.Name = name
	player.Asset = setting.Id
	player.Volume = setting.Volume
	player.Parent = output
	local wire = Instance.new("Wire")
	wire.SourceInstance = player
	wire.TargetInstance = output
	wire.Parent = player
	players[name] = player
	settings[name] = setting
end

function Sounds.play(name: Name, speedFactor: number?)
	local player = players[name]
	if not player then
		return
	end
	player:Stop()
	player.TimePosition = 0
	player.PlaybackSpeed = settings[name].Speed * (speedFactor or 1)
	player:Play()
end

function Sounds.init()
	local output = Instance.new("AudioDeviceOutput")
	output.Name = "JeuSons"
	output.Parent = SoundService
	make(output, "Graze", Config.Sounds.Graze)
	make(output, "Figure", Config.Sounds.Figure)
	make(output, "Milestone", Config.Sounds.Milestone)
	make(output, "Hit", Config.Sounds.Hit)
	make(output, "Eliminated", Config.Sounds.Eliminated)
	make(output, "AirStep", Config.Sounds.AirStep)
end

function Sounds.start()
	local me = Players.LocalPlayer
	-- Touché : le serveur relance l'invincibilité à chaque balle reçue (même règle que Controllers/Animations).
	me:GetAttributeChangedSignal("InvincibleUntil"):Connect(function()
		local untilTime = me:GetAttribute("InvincibleUntil")
		if typeof(untilTime) == "number" and untilTime > workspace:GetServerTimeNow() then
			Sounds.play("Hit")
		end
	end)
	-- Éliminé : Alive passe à false en pleine manche (pas au retour au lobby).
	local wasAlive = me:GetAttribute("Alive") == true
	me:GetAttributeChangedSignal("Alive"):Connect(function()
		local alive = me:GetAttribute("Alive") == true
		local phase = ReplicatedStorage:GetAttribute("Phase")
		if wasAlive and not alive and phase ~= "End" and phase ~= "Lobby" then
			Sounds.play("Eliminated")
		end
		wasAlive = alive
	end)
end

return Sounds
