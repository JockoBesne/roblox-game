--!strict
-- Sons du joueur (Config.Sounds), entendus par lui seul, sauf ceux des cartes légendaires (Sounds.moment) : esquive, figure, palier (appelés par Controllers/Combo),
-- gestes (Sounds.move, appelé par Controllers/MoveFx, Jump et Footsteps), saut avec la carte Ressort
-- (Controllers/SpringFx), fin de l'Inferno (Controllers/Mogged), trou noir (Controllers/BlackHole), ouverture d'un
-- coffre (Controllers/ChestOpening), touché et éliminé (attributs InvincibleUntil et Alive écrits par le serveur).
--   Sounds.play(name, speedFactor?) : rejoue le son depuis le début (ou depuis Start) ; speedFactor multiplie sa vitesse.
--   Sounds.burst(name, pitch?) : sons serrés (tirs), sans se couper. Sounds.loop(name, gain, seconds) : boucle qui monte ou s'éteint.
--   Sounds.preview(data, mix?) : menu Réglages ouvert, fait entendre des réglages pas encore sauvegardés.
-- Volumes du menu Réglages : le général, fois celui de la famille du son (Shared/Util/Settings.mixes). Les sons
-- classiques (Sound) suivent aussi : emotes, et bruits que Roblox ajoute aux autres personnages (saut, course, chute).
-- Sur son propre personnage, ces bruits-là sont muets : nos sons de gestes les remplacent.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Equipped = require(ReplicatedStorage.Shared.Util.Equipped)
local Settings = require(script.Parent.Settings)
local SettingsRules = require(ReplicatedStorage.Shared.Util.Settings)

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
	| "ShowStart1"
	| "ShowStart2"
	| "ShowStart3"
	| "ShowPop"
	| "ShowMiddle"
	| "ShowConfetti"
	| "ShowFountain"
	| "ShowEnd"
	| "ShowCheerStade"
	| "ShowCheerForet"
	| "ShowCheerNeon"
	| "ShowCheerColisee"
	| "ShowCheerInferno"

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
local songs = 0 -- numéro de la musique d'arène libre demandée
local LOADING = 10 -- s : au-delà, elle part même si une couche n'est pas chargée
local effects = Instance.new("SoundGroup")
effects.Name = "Effets"
local characters = Instance.new("SoundGroup") -- dans Effets : le volume général s'y ajoute
characters.Name = "Personnages"
characters.Parent = effects
local muted = Instance.new("SoundGroup") -- sons de Roblox remplacés par les nôtres
muted.Name = "Muet"
muted.Volume = 0
local REPLACED: { [string]: boolean } = { Running = true, Jumping = true, Landing = true, FreeFalling = true }
local cuts: { [string]: Tween } = {} -- gestes en train de s'éteindre
local fades: { [string]: Tween } = {} -- volumes en train de changer (fade)
-- Sons qui se suivent de très près : plusieurs lecteurs à tour de rôle, pour ne pas couper le précédent.
local VOICES: { [string]: number } =
	{ CannonFire = 4, CannonFast = 3, CannonBig = 2, BallBounce = 3, BallPop = 2, ShowPop = 4 }
local turns: { [string]: number } = {}
local fired: { [string]: number } = {} -- os.clock() du dernier de ces sons
local CROWDED, QUIETEST = 0.6, 0.4 -- plus rapprochés que ça (s), ils baissent, jusqu'à cette part de leur volume
local speaker: AudioDeviceOutput

-- Famille de chaque son dans le menu Réglages : celle de son groupe dans Config.Sounds (Sounds.init), sauf ceux-ci.
local FAMILIES: { [string]: string } = {
	Music = "Music",
	MusicHot = "Music",
	CannonFire = "Balls",
	CannonFast = "Balls",
	CannonBig = "Balls",
	BallBounce = "Balls",
	BallPop = "Balls",
	BallsClear = "Balls",
	ShieldBlock = "Hits",
	CardsDeal = "Cards",
	CardPick = "Cards",
	MatchFound = "Menus",
	PortalEnter = "Menus",
}
local families: { [string]: string } = {}
-- Son joué quand on règle une famille ; les autres s'entendent déjà (musique, menus) ou n'ont pas d'exemple.
local SAMPLES: { [string]: string } = {
	Combo = "ComboHit1",
	Balls = "CannonFire",
	Hits = "Hit",
	Rounds = "WaveStart",
	Cards = "CardPick",
	Tribune = "TribuneUp1",
	Scenes = "HoleWhoosh",
	Character = "MoveDash",
	Chests = "ChestKnock",
	Training = "Orb1",
}
local current: SettingsRules.Data = SettingsRules.default()

-- Part du volume d'un son laissée par le menu Réglages.
local function level(name: string): number
	return current.Volume * (current.Mix[families[name]] or 1)
end

local function make(output: AudioDeviceOutput, name: Name, setting: Setting, family: string, start: number?)
	if setting.Id == "" then
		return -- son pas encore importé : Sounds.play ne joue rien
	end
	local player = Instance.new("AudioPlayer")
	player.Name = name
	player.Asset = setting.Id
	families[name] = FAMILIES[string.match(name, "^(.-)_%d+$") or name] or family
	player.Volume = setting.Volume * level(name) * (gains[name] or 1)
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

-- `steady` : même volume, même très rapprochés.
function Sounds.burst(name: Name, pitch: number?, steady: boolean?)
	local turn = (turns[name] or 0) % (VOICES[name] or 1) + 1
	turns[name] = turn
	local voice: Name = (if turn == 1 then name else `{name}_{turn}`) :: any
	local player = players[voice]
	if player then
		-- Dernières vagues : les tirs s'enchaînent, chacun plus doux, pour ne pas couvrir le reste.
		local now = os.clock()
		gains[voice] = if steady then 1 else math.clamp((now - (fired[name] or 0)) / CROWDED, QUIETEST, 1)
		fired[name] = now
		player.Volume = settings[voice].Volume * level(voice) * gains[voice]
		Sounds.play(voice, pitch)
	end
end

function Sounds.stop(name: Name)
	for i = 1, VOICES[name] or 1 do
		local player = players[(if i == 1 then name else `{name}_{i}`) :: any]
		if player then
			player:Stop()
		end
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
	player.Volume = settings[name].Volume * level(name) * gains[name]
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
		player.Volume = settings[name].Volume * level(name) * gains[name]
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
		local volume = settings[name].Volume * level(name) * gain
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
		make(speaker, name, background, if any:sub(1, 7) == "Musique" then "Music" else "Ambience")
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
-- `theme` : arène, pour sa propre musique (Config.Sounds.Afk) ; la musique commune tant qu'elle n'est pas publiée.
function Sounds.music(on: boolean, theme: string?)
	if on then
		local song = `Afk{Config.Sounds.Themes[theme or ""] or ""}`
		local base, hot = Config.Sounds.Afk[song], Config.Sounds.Afk[`{song}Hot`]
		local own = base ~= nil and hot ~= nil and base.Id ~= "" and hot.Id ~= ""
		for name: Name, setting in
			{
				Music = if own then base else Config.Sounds.Exercise.Music,
				MusicHot = if own then hot else Config.Sounds.Exercise.MusicHot,
			} :: { [any]: Setting }
		do
			local player = players[name]
			if player and settings[name] ~= setting then
				settings[name] = setting
				player.Asset = setting.Id
				player.Volume = setting.Volume * level(name) * (gains[name] or 1)
			end
		end
	end
	songs += 1
	local mine = songs
	local base, hot = players["Music" :: Name], players["MusicHot" :: Name]
	for _, player in { base, hot } :: { AudioPlayer } do
		player:Stop()
		player.Looping = true
	end
	if on then
		task.spawn(function()
			-- Lancées ensemble une fois chargées : les recaler en route laisserait 0,05 s d'écart, qui s'entend.
			local giveUp = os.clock() + LOADING
			while (base and not base.IsReady or hot and not hot.IsReady) and os.clock() < giveUp do
				task.wait()
			end
			if songs == mine then
				Sounds.play("Music", tempo)
				Sounds.play("MusicHot", tempo)
			end
		end)
	end
	Sounds.heat(false)
end

-- Bonus ou furie : la seconde couche s'ajoute (batterie serrée, basse saturée, arpèges).
function Sounds.heat(on: boolean)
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

-- Son accordé à la musique ; renvoie la vitesse de celle-ci. `loud` : elle s'efface un instant pour lui laisser la place.
function Sounds.tuned(name: Name, speedFactor: number?, loud: boolean?): number
	Sounds.play(name, (speedFactor or 1) * tempo)
	if loud then
		fade("Music", 0.4, 0.03)
		task.delay(0.25, function()
			fade("Music", 1, 0.6)
		end)
	end
	return tempo
end

-- Son de l'arène libre à la force de l'haltère n° `tier` (Config.Sounds.Exercise).
function Sounds.exercise(name: "Orb" | "Perfect" | "Fury", tier: number, speedFactor: number?)
	local force = 1 + math.min(2, tier * 3 // (#Config.Training.Free.Tiers + 1))
	Sounds.play((name .. force) :: any, speedFactor)
end

-- Volumes du menu Réglages, fois celui de chaque son (Config.Sounds).
local function applyVolumes(data: SettingsRules.Data)
	local before = current
	current = data
	for key, player in players do
		local name: any = key
		local family = families[name]
		if data.Volume ~= before.Volume or data.Mix[family] ~= before.Mix[family] then -- sinon, ne pas couper les fondus
			if fades[name] then
				fades[name]:Cancel() -- il finirait à l'ancien volume
				fades[name] = nil
			end
			player.Volume = settings[name].Volume * level(name) * (gains[name] or 1)
		end
	end
	effects.Volume = data.Volume
	characters.Volume = data.Mix.Character
end

function Sounds.preview(data: SettingsRules.Data, mix: string?)
	local copy = table.clone(data) -- le menu continue de changer le sien
	copy.Mix = table.clone(data.Mix)
	applyVolumes(copy)
	local sample = mix and SAMPLES[mix]
	if sample then
		Sounds.play(sample :: any)
	end
end

function Sounds.init()
	local output = Instance.new("AudioDeviceOutput")
	output.Name = "JeuSons"
	output.Parent = SoundService
	speaker = output
	applyVolumes(Settings.get())
	local sounds = Config.Sounds
	make(output, "Milestone", sounds.Milestone, "Tribune")
	make(output, "Hit", sounds.Hit, "Hits")
	make(output, "Eliminated", sounds.Eliminated, "Hits")
	make(output, "Spring", sounds.Spring, "Character", sounds.Spring.Start)
	make(output, "Growl", sounds.Growl, "Scenes")
	make(output, "AuraBoom", sounds.AuraBoom, "Scenes")
	make(output, "MoggedTitle", sounds.MoggedTitle, "Scenes")
	make(output, "Flop", sounds.Flop, "Scenes")
	make(output, "Glug", sounds.Glug, "Scenes")
	make(output, "HoleRumble", sounds.HoleRumble, "Scenes")
	make(output, "HoleWhoosh", sounds.HoleWhoosh, "Scenes")
	make(output, "HoleBoom", sounds.HoleBoom, "Scenes")
	local groups: { [string]: { [string]: Setting } } = {
		Combo = sounds.Combo,
		Chests = sounds.Chest,
		Menus = sounds.Ui,
		Rounds = sounds.Round,
		Tribune = sounds.Tribune,
		Training = sounds.Exercise,
		Show = sounds.Show, -- réglé avec Training
	}
	for key, group in groups do
		local family = if key == "Show" then "Training" else key
		for name, setting in group do
			make(output, name :: any, setting, family)
			for i = 2, VOICES[name] or 1 do
				make(output, `{name}_{i}` :: any, setting, family)
			end
		end
	end
	for name, setting in sounds.Legendary do
		make(output, name :: any, { Id = setting.Id, Volume = setting.Volume, Speed = setting.Speed }, "Cards")
	end
	for move, setting in sounds.Moves do
		make(output, `Move{move}` :: any, setting, "Character")
	end
	for style, setting in sounds.FigureStyles do
		make(output, `Figure{style}` :: any, setting, "Character")
	end
end

-- Sons classiques (Sound) du jeu : dans un de nos groupes, sauf s'ils ont déjà le leur. Ceux que nos gestes
-- remplacent se taisent.
local function adopt(instance: Instance)
	local mine = Players.LocalPlayer.Character
	local emote = instance:GetAttribute("Quand") ~= nil -- une de ses couches (Controllers/EmoteFx)
	local group = if emote
		then characters
		elseif not REPLACED[instance.Name] then effects
		elseif mine and instance:IsDescendantOf(mine) then muted
		else characters
	if instance:IsA("Sound") and instance.SoundGroup == nil then
		instance.SoundGroup = group
	end
end

function Sounds.start()
	effects.Parent = SoundService
	muted.Parent = SoundService
	Settings.changed.connect(function()
		applyVolumes(Settings.get())
	end)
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
