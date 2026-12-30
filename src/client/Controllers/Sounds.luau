--!strict
-- Sons du joueur (Config.Sounds), entendus par lui seul, sauf ceux des cartes légendaires (Sounds.moment) : esquive, figure, palier (appelés par Controllers/Combo),
-- gestes (Sounds.move, appelé par Controllers/MoveFx, Jump et Footsteps), saut avec la carte Ressort
-- (Controllers/SpringFx), fin de l'Inferno (Controllers/Mogged), trou noir (Controllers/BlackHole), ouverture d'un
-- coffre (Controllers/ChestOpening), touché et éliminé (attributs InvincibleUntil et Alive écrits par le serveur).
--   Sounds.play(name, speedFactor?) : rejoue le son depuis le début (ou depuis Start) ; speedFactor multiplie sa vitesse.
--   Sounds.burst(name, pitch?) : sons serrés (tirs), sans se couper. Sounds.loop(name, gain, seconds) : boucle qui monte ou s'éteint.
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
	"UiPress"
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
	| "MoggedTitle"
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
	| "CannonFire"
	| "CannonFast"
	| "CannonBig"
	| "BallBounce"
	| "BallPop"
	| "BallsClear"
	| "CountTick3"
	| "CountTick2"
	| "CountTick1"
	| "CountGo"
	| "WaveStart"
	| "WaveClear"
	| "Coins"
	| "HeartUp"
	| "ShieldBlock"
	| "CardsDeal"
	| "CardPick"
	| "LastOne"
	| "Victory"
	| "Defeat"
	| "LevelUp"
	| "ReviveHeart"
	| "ReviveYes"
	| "ArriveSport"
	| "ArriveForest"
	| "ArriveNeon"
	| "ArriveGladiator"
	| "ArriveInferno"
	| "MatchFound"
	| "PortalEnter"
	| "TribuneTick"
	| "TribuneUp1"
	| "TribuneUp2"
	| "TribuneUp3"
	| "TribuneUp4"
	| "TribuneThrowSlow"
	| "TribuneThrowIce"
	| "TribuneThrowFrag"
	| "TribuneThrowFire"
	| "ZoneSlow"
	| "ZoneIce"
	| "ZoneFrag"
	| "ZoneFire"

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
local fades: { [string]: Tween } = {} -- volumes en train de changer (fade)
-- Sons qui se suivent de très près : plusieurs lecteurs à tour de rôle, pour ne pas couper le précédent.
local VOICES: { [string]: number } = { CannonFire = 4, CannonFast = 3, CannonBig = 2, BallBounce = 3, BallPop = 2 }
local turns: { [string]: number } = {}
local speaker: AudioDeviceOutput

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

-- Faux tant que le son n'est pas publié (Id vide).
function Sounds.has(name: Name): boolean
	return if players[name] then true else false
end

function Sounds.burst(name: Name, pitch: number?)
	local turn = (turns[name] or 0) % (VOICES[name] or 1) + 1
	turns[name] = turn
	Sounds.play((if turn == 1 then name else `{name}_{turn}`) :: any, pitch)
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
		local tween = TweenService:Create(player, TweenInfo.new(seconds), { Volume = volume })
		fades[name] = tween
		tween:Play()
	end
end

-- Boucle qui monte à `gain` (part de son volume) en `seconds`, ou s'éteint (0). Les fonds sonores (Config.Sounds.Background,
-- plusieurs Mo chacun) ne sont chargés que le temps de servir.
function Sounds.loop(any: string, gain: number, seconds: number)
	local name: Name = any :: any
	local background = Config.Sounds.Background[any]
	if gain > 0 and not players[name] and background then
		make(speaker, name, background)
	end
	local player = players[name]
	if not player then
		return
	end
	if gain > 0 and not player.IsPlaying then
		player.Looping = true
		player.Volume = 0
		Sounds.play(name)
	end
	fade(name, gain, seconds)
	if gain == 0 then
		task.delay(seconds, function()
			if gains[name] ~= 0 or players[name] ~= player then
				return -- relancée entre-temps
			end
			player:Stop()
			if background then
				players[name] = nil
				player:Destroy()
			end
		end)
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

-- Volume des effets du menu Réglages (0 à 1), multiplié par le volume de chaque son (Config.Sounds).
local applied: number? = nil
local function applyVolume()
	local volume = Settings.get().Volume
	if volume == applied then
		return -- un autre réglage a changé : ne pas couper les fondus
	end
	applied = volume
	for _, tween in fades do
		tween:Cancel() -- il finirait à l'ancien volume
	end
	table.clear(fades)
	for name, player in players do
		player.Volume = settings[name :: Name].Volume * volume * (gains[name :: Name] or 1)
	end
	effects.Volume = volume
end

function Sounds.init()
	local output = Instance.new("AudioDeviceOutput")
	output.Name = "JeuSons"
	output.Parent = SoundService
	speaker = output
	make(output, "Milestone", Config.Sounds.Milestone)
	make(output, "Hit", Config.Sounds.Hit)
	make(output, "Eliminated", Config.Sounds.Eliminated)
	make(output, "Spring", Config.Sounds.Spring, Config.Sounds.Spring.Start)
	make(output, "Growl", Config.Sounds.Growl)
	make(output, "AuraBoom", Config.Sounds.AuraBoom)
	make(output, "MoggedTitle", Config.Sounds.MoggedTitle)
	make(output, "Flop", Config.Sounds.Flop)
	make(output, "Glug", Config.Sounds.Glug)
	make(output, "HoleRumble", Config.Sounds.HoleRumble)
	make(output, "HoleWhoosh", Config.Sounds.HoleWhoosh)
	make(output, "HoleBoom", Config.Sounds.HoleBoom)
	local sounds = Config.Sounds
	for _, group in { sounds.Combo, sounds.Exercise, sounds.Chest, sounds.Ui, sounds.Round, sounds.Tribune } do
		for name, setting in group do
			make(output, name :: any, setting)
			for i = 2, VOICES[name] or 1 do
				make(output, `{name}_{i}` :: any, setting)
			end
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
	applyVolume()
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
	Settings.changed.connect(applyVolume)
	for _, instance in workspace:GetDescendants() do
		adopt(instance)
	end
	workspace.DescendantAdded:Connect(adopt)
	local me = Players.LocalPlayer
	-- Touché : le serveur relance l'invincibilité à chaque balle reçue (même règle que Controllers/Animations).
	-- La bulle simple arrête la balle : son propre son, à la place de celui du coup. L'éternelle a le sien (EternalBreak).
	local bubble = me:GetAttribute("Shield") == true
	local quietAt = 0 -- invincibilité qui n'est pas un coup
	me:GetAttributeChangedSignal("Shield"):Connect(function()
		local on = me:GetAttribute("Shield") == true
		local blocked = bubble and not on and ReplicatedStorage:GetAttribute("Phase") == "Wave"
		bubble = on
		if blocked and me:GetAttribute("EternalShield") ~= true and players["ShieldBlock" :: Name] then
			quietAt = os.clock()
			Sounds.play("ShieldBlock")
		end
	end)
	-- Relevé par la seconde chance (Systems/Revive) : ReviveUntil revient à 0 juste avant l'invincibilité.
	me:GetAttributeChangedSignal("ReviveUntil"):Connect(function()
		if me:GetAttribute("ReviveUntil") == 0 then
			quietAt = os.clock()
		end
	end)
	me:GetAttributeChangedSignal("InvincibleUntil"):Connect(function()
		if os.clock() - quietAt < 0.1 then
			return
		end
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
