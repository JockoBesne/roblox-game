--!strict
-- Sons du joueur (Config.Sounds), entendus par lui seul : esquive, figure, palier (appelés par Controllers/Combo),
-- appui sur l'air du double saut (Controllers/Jump), pas d'air (Controllers/Dash), saut avec la carte Ressort
-- (Controllers/SpringFx), fin de l'Inferno (Controllers/Mogged), touché et éliminé (attributs InvincibleUntil et Alive écrits par le serveur).
--   Sounds.play(name, speedFactor?) : rejoue le son depuis le début (ou depuis Start) ; speedFactor multiplie sa vitesse.
-- Le volume des effets (menu Réglages) règle aussi tous les autres sons du décor et des personnages, dont ceux que
-- Roblox ajoute à chaque personnage (saut, atterrissage, course, chute) : groupe « Effets ».

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Config = require(ReplicatedStorage.Shared.Config)
local Settings = require(script.Parent.Settings)

export type Name =
	"Graze"
	| "Figure"
	| "Milestone"
	| "Hit"
	| "Eliminated"
	| "AirStep"
	| "AirDash"
	| "Spring"
	| "Growl"
	| "AuraBoom"
	| "Flop"
	| "Glug"
	| "Lift"
	| "Pop"
	| "Blast"
	| "Level"
	| "Music"
type Setting = { Id: string, Volume: number, Speed: number }

local Sounds = {}

local players: { [Name]: AudioPlayer } = {}
local settings: { [Name]: Setting } = {}
local starts: { [Name]: number } = {} -- départ dans le fichier (s), si le son commence par un blanc
local effects = Instance.new("SoundGroup")
effects.Name = "Effets"

local function make(output: AudioDeviceOutput, name: Name, setting: Setting, start: number?)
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
	starts[name] = start or 0
end

function Sounds.play(name: Name, speedFactor: number?)
	local player = players[name]
	if not player then
		return
	end
	player:Stop()
	player.TimePosition = starts[name]
	player.PlaybackSpeed = settings[name].Speed * (speedFactor or 1)
	player:Play()
end

-- Musique de l'arène libre, en boucle tant que l'exercice dure.
function Sounds.music(on: boolean)
	local player = players["Music" :: Name]
	if player then
		player.Looping = true
		if on then
			Sounds.play("Music")
		else
			player:Stop()
		end
	end
end

-- Son de l'arène libre à la force de l'haltère n° `tier` (Config.Sounds.Exercise).
function Sounds.exercise(name: "Orb" | "Perfect" | "Bass" | "Fury" | "NewGear", tier: number, speedFactor: number?)
	local force = 1 + math.min(2, tier * 3 // (#Config.Training.Free.Tiers + 1))
	Sounds.play((name .. force) :: any, speedFactor)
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
	make(output, "AirDash", Config.Sounds.AirDash, Config.Sounds.AirDash.Start)
	make(output, "Spring", Config.Sounds.Spring, Config.Sounds.Spring.Start)
	make(output, "Growl", Config.Sounds.Growl)
	make(output, "AuraBoom", Config.Sounds.AuraBoom)
	make(output, "Flop", Config.Sounds.Flop)
	make(output, "Glug", Config.Sounds.Glug)
	for name, setting in Config.Sounds.Exercise do
		make(output, name :: any, setting)
	end
end

-- Volume des effets du menu Réglages (0 à 1), multiplié par le volume de chaque son (Config.Sounds).
local function applyVolume()
	local volume = Settings.get().Volume
	for name, player in players do
		player.Volume = settings[name :: Name].Volume * volume
	end
	effects.Volume = volume
end

-- Sons classiques (Sound) du jeu : dans le groupe Effets, sauf s'ils ont déjà le leur.
local function adopt(instance: Instance)
	if instance:IsA("Sound") and instance.SoundGroup == nil then
		instance.SoundGroup = effects
	end
end

function Sounds.start()
	effects.Parent = SoundService
	applyVolume()
	Settings.changed.connect(applyVolume)
	for _, instance in workspace:GetDescendants() do
		adopt(instance)
	end
	workspace.DescendantAdded:Connect(adopt)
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
