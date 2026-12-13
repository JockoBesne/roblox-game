--!strict
-- Sauvegarde des joueurs avec ProfileStore (verrou de session : un seul serveur écrit la sauvegarde d'un joueur,
-- donc ni perte ni duplication). Sauvegarde automatique, au départ du joueur et à l'arrêt du serveur : ProfileStore
-- s'en charge. Les autres systèmes ne touchent jamais au DataStore : ils passent par PlayerData.addCoins, etc.
-- - Sauvegarde impossible à charger : le joueur est renvoyé (jouer avec une sauvegarde vide écraserait la vraie).
-- - Attributs sur le Player, pour l'affichage (hub et partie) : Wallet (porte-monnaie), BestArena (arènes atteintes),
--   Owned (JSON : liste des ids possédés), Equipped (JSON : catégorie → id équipé).
-- - Studio sans accès aux API : ProfileStore travaille en mémoire, rien n'est écrit.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local ProfileStore = require(ServerStorage.Packages.ProfileStore)
local Texts = require(ReplicatedStorage.Shared.Texts)
local Round = require(script.Parent.Round)
local RoundRules = require(script.Parent.Round.RoundRules)
local PlayerDataRules = require(script.PlayerDataRules)

local PlayerData = {}

-- Seulement ce qu'on utilise de ProfileStore (ses propres types génériques gênent le vérificateur).
type Profile = {
	Data: PlayerDataRules.Data,
	OnSessionEnd: RBXScriptSignal,
	AddUserId: (Profile, number) -> (),
	Reconcile: (Profile) -> (),
	EndSession: (Profile) -> (),
}

local store = (ProfileStore :: any).New("PlayerData", PlayerDataRules.template())
local profiles: { [Player]: Profile } = {}
local waveReached: { [Player]: number } = {} -- joueurs de la manche en cours → vague atteinte
-- Changements arrivés avant la fin du chargement (ex. : sauvegarde encore verrouillée par l'ancien serveur).
local pending: { [Player]: { (PlayerDataRules.Data) -> () } } = {}

local function publish(player: Player, profile: Profile)
	player:SetAttribute("Wallet", profile.Data.Coins)
	player:SetAttribute("BestArena", profile.Data.BestArena)
	local owned = {}
	for id in profile.Data.Owned do
		table.insert(owned, id)
	end
	table.sort(owned)
	player:SetAttribute("Owned", HttpService:JSONEncode(owned))
	player:SetAttribute("Equipped", HttpService:JSONEncode(profile.Data.Equipped))
end

local function onPlayerAdded(player: Player)
	local profile: Profile? = store:StartSessionAsync(`Player_{player.UserId}`, {
		Cancel = function()
			return player.Parent ~= Players
		end,
	})
	if profile == nil then
		if player.Parent == Players then
			player:Kick(Texts.DataLoadFailed)
		end
		return
	end
	profile:AddUserId(player.UserId) -- RGPD : permet d'effacer les données d'un joueur sur demande
	profile:Reconcile()
	PlayerDataRules.sanitize(profile.Data)
	profile.OnSessionEnd:Connect(function()
		-- Départ normal : PlayerRemoving a déjà retiré le profil. Sinon, un autre serveur a repris la sauvegarde.
		if profiles[player] == profile then
			profiles[player] = nil
			player:Kick(Texts.DataLoadFailed)
		end
	end)
	if player.Parent ~= Players then
		pending[player] = nil
		profile:EndSession() -- parti pendant le chargement
		return
	end
	profiles[player] = profile
	local waiting = pending[player]
	pending[player] = nil
	if waiting then
		for _, apply in waiting do
			apply(profile.Data)
		end
	end
	publish(player, profile)
end

-- Applique un changement à la sauvegarde, ou le garde pour la fin du chargement.
local function change(player: Player, apply: (PlayerDataRules.Data) -> ())
	local profile = profiles[player]
	if profile then
		apply(profile.Data)
		publish(player, profile)
	elseif player.Parent == Players then
		pending[player] = pending[player] or {}
		table.insert(pending[player], apply)
	end
end

local function onPhaseChanged(previous: RoundRules.State, state: RoundRules.State)
	if state.phase == "Starting" then
		table.clear(waveReached)
	end
	local arenaChanged = state.arena ~= previous.arena or state.phase == "Starting"
	for _, player in Players:GetPlayers() do
		if Round.isPlaying(player) then
			waveReached[player] = state.wave
			if arenaChanged then
				change(player, function(data)
					PlayerDataRules.recordArena(data, state.arena)
				end)
			end
		end
	end
	if state.phase == "End" then
		for player, wave in waveReached do
			local won = state.won and Round.isPlaying(player)
			change(player, function(data)
				PlayerDataRules.recordRound(data, wave, won)
			end)
		end
		table.clear(waveReached)
	end
end

-- Pièces versées pendant la manche (en plus de l'attribut Coins de la manche, géré par Lives).
function PlayerData.addCoins(player: Player, amount: number)
	change(player, function(data)
		PlayerDataRules.addCoins(data, amount)
	end)
end

-- Modification demandée par le joueur (boutique) : seulement sur une sauvegarde chargée, jamais mise en attente
-- (le joueur ne doit pas dépenser des pièces qu'on ne voit pas encore). `transform` renvoie vrai s'il a changé
-- quelque chose (on republie alors les attributs).
function PlayerData.apply(player: Player, transform: (PlayerDataRules.Data) -> boolean)
	local profile = profiles[player]
	if profile and transform(profile.Data) then
		publish(player, profile)
	end
end

function PlayerData.init()
	Players.PlayerRemoving:Connect(function(player)
		-- Éliminé puis parti (« Rejouer ») : sa Coupe compte. Parti en jouant encore : elle ne compte pas.
		local wave = waveReached[player]
		if wave and player:GetAttribute("Alive") == false then
			change(player, function(data)
				PlayerDataRules.recordRound(data, wave, false)
			end)
		end
		waveReached[player] = nil
		pending[player] = nil
		local profile = profiles[player]
		profiles[player] = nil
		if profile then
			profile:EndSession()
		end
	end)
	Round.onPhaseChanged(onPhaseChanged)
end

function PlayerData.start()
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
end

return PlayerData
