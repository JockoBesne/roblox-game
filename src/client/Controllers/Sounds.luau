--!strict
-- Sons du joueur (Config.Sounds), entendus par lui seul : esquive, figure, palier (appelés par Controllers/Combo),
-- appui sur l'air du double saut (Controllers/Jump), pas d'air (Controllers/Dash), saut avec la carte Ressort
-- (Controllers/SpringFx), fin de l'Inferno (Controllers/Mogged), trou noir (Controllers/BlackHole), ouverture
-- d'un coffre (Controllers/ChestOpening), touché et éliminé (attributs InvincibleUntil et Alive écrits par le serveur).
--   Sounds.play(name, speedFactor?) : rejoue le son depuis le début (ou depuis Start) ; speedFactor multiplie sa vitesse.
-- Le volume des effets (menu Réglages) règle aussi tous les autres sons du décor et des personnages, dont ceux que
-- Roblox ajoute à chaque personnage (saut, atterrissage, course, chute) : groupe « Effets ».

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Equipped = require(ReplicatedStorage.Shared.Util.Equipped)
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
	| "HoleRumble"
	| "HoleWhoosh"
	| "HoleBoom"
	| "Lift"
	| "Pop"
	| "Blast"
	| "Level"
	| "Music"
	| "MusicHot"
	| "ChestLand"
	| "ChestKnock"
	| "ChestNote"
	| "ChestEvolve"
	| "ChestDawn"
	| "ChestEclipse"
	| "ChestHush"
	| "ChestOpen1"
	| "ChestOpen2"
	| "ChestOpen3"
	| "ChestOpen4"
	| "ChestOpen5"
	| "ChestCard"
type Setting = { Id: string, Volume: number, Speed: number }

local Sounds = {}

local players: { [Name]: AudioPlayer } = {}
local settings: { [Name]: Setting } = {}
local starts: { [Name]: number } = {} -- départ dans le fichier (s), si le son commence par un blanc
local gains: { [Name]: number } = { MusicHot = 0 } -- part du volume, si ce n'est pas 1
local tempo = 1 -- vitesse de la musique, donc sa hauteur : les notes jouées par-dessus la suivent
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

function Sounds.stop(name: Name)
	local player = players[name]
	if player then
		player:Stop()
	end
end

-- Esquive en figure : le son du style équipé (Config.Sounds.FigureStyles), sinon celui de base.
function Sounds.figure()
	local style = Equipped.decode(Players.LocalPlayer:GetAttribute("Equipped")).Figures
	local name = `Figure{style or ""}`
	Sounds.play((if players[name :: any] then name else "Figure") :: any)
end

local function fade(name: Name, gain: number, seconds: number)
	gains[name] = gain
	local player = players[name]
	if player then
		local volume = settings[name].Volume * Settings.get().Volume * gain
		TweenService:Create(player, TweenInfo.new(seconds), { Volume = volume }):Play()
	end
end

-- Musique de l'arène libre, en boucle tant que l'exercice dure : deux couches jouées ensemble, la seconde muette hors bonus.
function Sounds.music(on: boolean)
	for _, name: Name in { "Music", "MusicHot" } :: { Name } do
		local player = players[name]
		if player then
			player.Looping = true
			if on then
				Sounds.play(name, tempo)
			else
				player:Stop()
			end
		end
	end
	Sounds.heat(false)
end

-- Bonus ou furie : la seconde couche s'ajoute (batterie serrée, basse saturée, arpèges).
function Sounds.heat(on: boolean)
	local base, hot = players["Music" :: Name], players["MusicHot" :: Name]
	if on and base and hot and math.abs(base.TimePosition - hot.TimePosition) > 0.01 then
		hot.TimePosition = base.TimePosition
	end
	fade("MusicHot", if on then 1 else 0, if on then 0.08 else 0.5)
end

function Sounds.setTempo(value: number)
	tempo = value
	for _, name: Name in { "Music", "MusicHot" } :: { Name } do
		local player = players[name]
		if player then
			player.PlaybackSpeed = value
		end
	end
end

-- Temps joués depuis le début de la boucle, ou nil sans musique.
function Sounds.beat(): number?
	local player = players["Music" :: Name]
	return if player
			and player.IsPlaying
			and player.IsReady
		then player.TimePosition / Config.Training.Free.Beat
		else nil
end

-- Son accordé à la musique. `loud` : elle s'efface un instant pour lui laisser la place.
function Sounds.tuned(name: Name, speedFactor: number?, loud: boolean?)
	Sounds.play(name, (speedFactor or 1) * tempo)
	if loud then
		fade("Music", 0.4, 0.03)
		task.delay(0.25, function()
			fade("Music", 1, 0.6)
		end)
	end
end

-- Son de l'arène libre à la force de l'haltère n° `tier` (Config.Sounds.Exercise).
function Sounds.exercise(name: "Orb" | "Perfect" | "Fury", tier: number, speedFactor: number?)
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
	make(output, "HoleRumble", Config.Sounds.HoleRumble)
	make(output, "HoleWhoosh", Config.Sounds.HoleWhoosh)
	make(output, "HoleBoom", Config.Sounds.HoleBoom)
	for _, group in { Config.Sounds.Exercise, Config.Sounds.Chest } do
		for name, setting in group do
			make(output, name :: any, setting)
		end
	end
	for style, setting in Config.Sounds.FigureStyles do
		make(output, `Figure{style}` :: any, setting)
	end
end

-- Volume des effets du menu Réglages (0 à 1), multiplié par le volume de chaque son (Config.Sounds).
local function applyVolume()
	local volume = Settings.get().Volume
	for name, player in players do
		player.Volume = settings[name :: Name].Volume * volume * (gains[name :: Name] or 1)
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
