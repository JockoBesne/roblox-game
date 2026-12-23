--!strict
-- Sons du joueur (Config.Sounds), entendus par lui seul : esquive, figure, palier (appelés par Controllers/Combo),
-- appui sur l'air du double saut (Controllers/Jump), pas d'air et dash au sol (Controllers/Dash), saut avec la carte Ressort
-- (Controllers/SpringFx), fin de l'Inferno (Controllers/Mogged), touché et éliminé (attributs InvincibleUntil et Alive écrits par le serveur).
--   Sounds.play(name, speedFactor?) : rejoue le son depuis le début (ou depuis Start) ; speedFactor multiplie sa vitesse.
--   Sounds.fade(name, duration) : éteint un son en cours. Un son avec Hold et Fade s'éteint tout seul : Hold secondes
--   à plein volume, puis fondu de Fade secondes (pour ne garder que le début d'un long enregistrement).
-- Le volume des effets (menu Réglages) règle aussi tous les autres sons du décor et des personnages, dont ceux que
-- Roblox ajoute à chaque personnage (saut, atterrissage, course, chute) : groupe « Effets ».

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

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
	| "DashBurst"
	| "DashRush"
	| "DashSkid"
	| "Spring"
	| "Growl"
	| "AuraBoom"
	| "Flop"
	| "Glug"
-- Start : départ dans le fichier (s), si le son commence par un blanc.
type Setting = { Id: string, Volume: number, Speed: number, Start: number?, Hold: number?, Fade: number? }

local Sounds = {}

local players: { [Name]: AudioPlayer } = {}
local settings: { [Name]: Setting } = {}
local fades: { [Name]: Tween } = {}
local effects = Instance.new("SoundGroup")
effects.Name = "Effets"

-- `setting` : une ligne de Config.Sounds (any : Start, Hold et Fade y manquent souvent, le vérificateur refuserait).
local function make(output: AudioDeviceOutput, name: Name, setting: any)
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

local function fadeOut(name: Name, duration: number, delay: number)
	local player = players[name]
	if fades[name] then
		fades[name]:Cancel()
	end
	local info = TweenInfo.new(duration, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, 0, false, delay)
	local tween = TweenService:Create(player, info, { Volume = 0 })
	fades[name] = tween
	tween.Completed:Connect(function(state)
		if state == Enum.PlaybackState.Completed then
			player:Stop()
		end
	end)
	tween:Play()
end

function Sounds.play(name: Name, speedFactor: number?)
	local player = players[name]
	if not player then
		return
	end
	local setting = settings[name]
	if fades[name] then
		fades[name]:Cancel()
	end
	player:Stop()
	player.Volume = setting.Volume * Settings.get().Volume -- un fondu a pu le baisser
	player.TimePosition = setting.Start or 0
	player.PlaybackSpeed = setting.Speed * (speedFactor or 1)
	player:Play()
	if setting.Hold and setting.Fade then
		fadeOut(name, setting.Fade, setting.Hold)
	end
end

function Sounds.fade(name: Name, duration: number)
	local player = players[name]
	if player and player.IsPlaying then
		fadeOut(name, duration, 0)
	end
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
	make(output, "AirDash", Config.Sounds.AirDash)
	make(output, "DashBurst", Config.Sounds.DashBurst)
	make(output, "DashRush", Config.Sounds.DashRush)
	make(output, "DashSkid", Config.Sounds.DashSkid)
	make(output, "Spring", Config.Sounds.Spring)
	make(output, "Growl", Config.Sounds.Growl)
	make(output, "AuraBoom", Config.Sounds.AuraBoom)
	make(output, "Flop", Config.Sounds.Flop)
	make(output, "Glug", Config.Sounds.Glug)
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
