--!strict
-- Sons du joueur (Config.Sounds), entendus par lui seul, sauf ceux des cartes légendaires (Sounds.moment) : esquive, figure, palier (appelés par Controllers/Combo),
-- gestes (Sounds.move, appelé par Controllers/MoveFx, Jump et Footsteps), saut avec la carte Ressort
-- (Controllers/SpringFx), fin de l'Inferno (Controllers/Mogged), trou noir (Controllers/BlackHole), ouverture d'un
-- coffre (Controllers/ChestOpening), touché et éliminé (attributs InvincibleUntil et Alive écrits par le serveur).
--   Sounds.play(name, speedFactor?) : rejoue le son depuis le début (ou depuis Start) ; speedFactor multiplie sa vitesse.
-- Le volume des effets (menu Réglages) règle aussi tous les autres sons du décor et des personnages, dont ceux que
-- Roblox ajoute aux autres personnages (saut, atterrissage, course, chute) : groupe « Effets ». Sur son propre
-- personnage, ceux-là sont muets : nos sons de gestes les remplacent.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Equipped = require(ReplicatedStorage.Shared.Util.Equipped)
local Settings = require(script.Parent.Settings)

export type Name =
	"Graze"
	| "UiPress"
	| "UiTab"
	| "UiOpen"
	| "UiClose"
	| "UiNope"
	| "UiEquip"
	| "UiBuy"
	| "UiReward"
	| "UiCoins"
	| "UiStars"
	| "Milestone"
	| "ComboTrick"
	| "ComboBreak"
	| "ComboEnd"
	| "Hit"
	| "Eliminated"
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
	| "Phoenix"
	| "EternalShield"
	| "EternalBreak"
	| "ArenaKing"
	| "AuraStorm"

export type Move =
	"Jump"
	| "Salto"
	| "AirDash"
	| "Dash"
	| "Roll"
	| "Land"
	| "Step"
	| "Dive"
	| "DiveLand"
	| "Wheel"
	| "WheelLand"
type Setting = { Id: string, Volume: number, Speed: number }

local Sounds = {}

local players: { [Name]: AudioPlayer } = {}
local settings: { [Name]: Setting } = {}
local starts: { [Name]: number } = {} -- départ dans le fichier (s), si le son commence par un blanc
local gains: { [Name]: number } = { MusicHot = 0 } -- part du volume, si ce n'est pas 1
local tempo = 1 -- vitesse de la musique, donc sa hauteur : les notes jouées par-dessus la suivent
local effects = Instance.new("SoundGroup")
effects.Name = "Effets"
local muted = Instance.new("SoundGroup") -- sons de Roblox remplacés par les nôtres
muted.Name = "Muet"
muted.Volume = 0
local REPLACED: { [string]: boolean } = { Running = true, Jumping = true, Landing = true, FreeFalling = true }
local cuts: { [string]: Tween } = {} -- gestes en train de s'éteindre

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

-- Son d'un geste (Config.Sounds.Moves). `loud` : volume en plus ou en moins ; `pitch` : hauteur. Elle change un peu à
-- chaque fois : moins lassant.
function Sounds.move(move: Move, loud: number?, pitch: number?)
	local name: Name = `Move{move}` :: any
	local player = players[name]
	if not player then
		return
	end
	if cuts[move] then
		cuts[move]:Cancel()
		cuts[move] = nil
	end
	local spread = if move == "Step" then 0.07 else 0.03
	gains[name] = loud or 1
	player.Volume = settings[name].Volume * Settings.get().Volume * gains[name]
	Sounds.play(name, (pitch or 1) * (1 + (math.random() * 2 - 1) * spread))
end

-- Grand moment d'une carte légendaire (Config.Sounds.Legendary) : tout le serveur l'entend, moins fort si ce n'est pas le sien.
function Sounds.moment(name: Name, mine: boolean)
	local player = players[name]
	if player then
		if not mine and player.IsPlaying and gains[name] == 1 then
			return -- celui d'un autre ne coupe pas le mien
		end
		gains[name] = if mine then 1 else Config.Sounds.Legendary[name].Others
		player.Volume = settings[name].Volume * Settings.get().Volume * gains[name]
		Sounds.play(name)
	end
end

-- Geste interrompu : son bruit s'éteint en `seconds`.
function Sounds.cut(move: Move, seconds: number)
	local player = players[`Move{move}` :: any]
	if not (player and player.IsPlaying) then
		return
	end
	local tween = TweenService:Create(player, TweenInfo.new(seconds, Enum.EasingStyle.Linear), { Volume = 0 })
	cuts[move] = tween
	tween.Completed:Once(function(state)
		if state == Enum.PlaybackState.Completed then
			player:Stop()
		end
	end)
	tween:Play()
end

-- Esquive en figure : le son du style équipé (Config.Sounds.FigureStyles), sinon deux coups collés, le second plus haut,
-- dans l'ambiance du combo (`rank`, ComboSteps.rank).
function Sounds.figure(pitch: number, rank: number)
	local style = Equipped.decode(Players.LocalPlayer:GetAttribute("Equipped")).Figures
	local name: Name = `Figure{style or ""}` :: any
	if players[name] then
		Sounds.play(name)
	elseif rank < 3 then
		Sounds.play("ComboTrick", pitch)
	else
		local hit: Name = `ComboHit{rank}` :: any
		Sounds.play(hit, pitch)
		task.delay(0.1, Sounds.play, hit, pitch * 2 ^ (5 / 12))
	end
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
	make(output, "Milestone", Config.Sounds.Milestone)
	make(output, "Hit", Config.Sounds.Hit)
	make(output, "Eliminated", Config.Sounds.Eliminated)
	make(output, "Spring", Config.Sounds.Spring, Config.Sounds.Spring.Start)
	make(output, "Growl", Config.Sounds.Growl)
	make(output, "AuraBoom", Config.Sounds.AuraBoom)
	make(output, "Flop", Config.Sounds.Flop)
	make(output, "Glug", Config.Sounds.Glug)
	make(output, "HoleRumble", Config.Sounds.HoleRumble)
	make(output, "HoleWhoosh", Config.Sounds.HoleWhoosh)
	make(output, "HoleBoom", Config.Sounds.HoleBoom)
	for _, group in { Config.Sounds.Combo, Config.Sounds.Exercise, Config.Sounds.Chest, Config.Sounds.Ui } do
		for name, setting in group do
			make(output, name :: any, setting)
		end
	end
	for name, setting in Config.Sounds.Legendary do
		make(output, name :: any, { Id = setting.Id, Volume = setting.Volume, Speed = setting.Speed })
	end
	for move, setting in Config.Sounds.Moves do
		make(output, `Move{move}` :: any, setting)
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

-- Sons classiques (Sound) du jeu : dans le groupe Effets, sauf s'ils ont déjà le leur, et ceux que nos gestes remplacent.
local function adopt(instance: Instance)
	if instance:IsA("Sound") and instance.SoundGroup == nil then
		local mine = Players.LocalPlayer.Character
		local replaced = REPLACED[instance.Name] and mine ~= nil and instance:IsDescendantOf(mine)
		instance.SoundGroup = if replaced then muted else effects
	end
end

function Sounds.start()
	effects.Parent = SoundService
	muted.Parent = SoundService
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
