--!strict
-- Sauvegarde des joueurs avec ProfileStore (verrou de session : un seul serveur écrit la sauvegarde d'un joueur,
-- donc ni perte ni duplication). Sauvegarde automatique, au départ du joueur et à l'arrêt du serveur : ProfileStore
-- s'en charge. Les autres systèmes ne touchent jamais au DataStore : ils passent par PlayerData.addCoins, etc.
-- - Sauvegarde impossible à charger : le joueur est renvoyé (jouer avec une sauvegarde vide écraserait la vraie).
-- - Attributs sur le Player, pour l'affichage (hub et partie) : Wallet (porte-monnaie), BestArena (arènes atteintes),
--   Owned (JSON : liste des ids possédés), Equipped (JSON : catégorie → id équipé), EmoteSlots, XP, Level, BestScore, Settings
--   (JSON : touches et volume, Systems/Settings) ; et le
--   niveau dans le classement Roblox (leaderstats), à côté du pseudo. En mode admin (Systems/Admin), XP et Level montrent
--   le niveau maximum, et PlayerLevel le vrai : la sauvegarde ne change pas.
-- - Fin de Coupe (partie) : records, XP et récap (LastRun), envoyés aussi aux classements mondiaux (Leaderboards).
--   Au hub, le récap pas encore vu est publié une fois dans l'attribut LastRun (JSON, Controllers/HubRecap) puis
--   marqué vu.
-- - Signal PlayerData.changed(player) : la sauvegarde chargée vient de changer (et à l'arrivée), après la
--   publication des attributs. PlayerData.update la modifie sans republier (compteurs des succès, Systems/Achievements).
-- - Studio sans accès aux API : ProfileStore travaille en mémoire, rien n'est écrit.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local AdminState = require(script.Parent.Parent.AdminState)
local ProfileStore = require(ServerStorage.Packages.ProfileStore)
local Leaderboard = require(ReplicatedStorage.Shared.Util.Leaderboard)
local Level = require(ReplicatedStorage.Shared.Util.Level)
local Analytics = require(script.Parent.Parent.Analytics)
local Catalog = require(ReplicatedStorage.Shared.Catalog)
local Config = require(ReplicatedStorage.Shared.Config)
local Place = require(ReplicatedStorage.Shared.Place)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local Texts = require(ReplicatedStorage.Shared.Texts)
local Leaderboards = require(script.Parent.Leaderboards)
local Round = require(script.Parent.Round)
local RoundRules = require(script.Parent.Round.RoundRules)
local PassRules = require(script.Parent.Pass.PassRules)
local PlayerDataRules = require(script.PlayerDataRules)
local Testers = require(script.Parent.Parent.Testers)
local RunStatsRules = require(script.Parent.RunStats.RunStatsRules)

local PlayerData = {
	changed = Signal.new() :: Signal.Signal<Player>,
}

-- Seulement ce qu'on utilise de ProfileStore (ses propres types génériques gênent le vérificateur).
type Profile = {
	Data: PlayerDataRules.Data,
	LastSavedData: PlayerDataRules.Data,
	Save: (Profile) -> (),
	OnSessionEnd: RBXScriptSignal,
	AddUserId: (Profile, number) -> (),
	Reconcile: (Profile) -> (),
	EndSession: (Profile) -> (),
}

local store = (ProfileStore :: any).New("PlayerData", PlayerDataRules.template())
-- Essais de la boutique en Studio (Shared/Catalog) : sauvegarde en mémoire seulement, pour que les pièces offertes et
-- les objets à 10 pièces ne restent jamais dans les vraies sauvegardes.
local saves = if Catalog.studioTest then store.Mock else store
local SAVE_WAIT = 30 -- secondes
local profiles: { [Player]: Profile } = {}
local waveReached: { [Player]: number } = {} -- joueurs de la manche en cours → vague atteinte
local newArena: { [Player]: true } = {} -- joueurs qui ont atteint une arène nouvelle pour eux pendant la Coupe
-- Changements arrivés avant la fin du chargement (ex. : sauvegarde encore verrouillée par l'ancien serveur).
local pending: { [Player]: { (PlayerDataRules.Data) -> () } } = {}

local function publish(player: Player, profile: Profile)
	local admin = AdminState.admin[player] == true
	local xp = if admin then Level.xpAt(Config.Level.Max) else profile.Data.XP
	player:SetAttribute("Wallet", profile.Data.Coins)
	player:SetAttribute("BestArena", profile.Data.BestArena)
	local owned = {}
	for id in profile.Data.Owned do
		table.insert(owned, id)
	end
	table.sort(owned)
	player:SetAttribute("Owned", HttpService:JSONEncode(owned))
	player:SetAttribute("Equipped", HttpService:JSONEncode(profile.Data.Equipped))
	player:SetAttribute("FirstSeen", profile.Data.FirstSeen)
	player:SetAttribute("Tutorial", profile.Data.Tutorial)
	player:SetAttribute("EmoteSlots", PlayerDataRules.emoteSlots(profile.Data))
	player:SetAttribute("XP", xp)
	player:SetAttribute("Level", Level.of(xp))
	player:SetAttribute("PlayerLevel", if admin then Level.of(profile.Data.XP) else nil)
	player:SetAttribute("BestScore", profile.Data.BestScore)
	player:SetAttribute("BestWave", profile.Data.BestWave)
	player:SetAttribute("CardBorder", profile.Data.CardBorder)
	player:SetAttribute("BarBorder", profile.Data.BarBorder)
	player:SetAttribute("AvatarBorder", profile.Data.AvatarBorder)
	if Place == "Hub" then
		player:SetAttribute("Crown", profile.Data.Crown) -- en partie : Systems/Crown
		player:SetAttribute("WaveBest", HttpService:JSONEncode(profile.Data.Training.Best))
		player:SetAttribute("Totals", HttpService:JSONEncode(profile.Data.Totals))
	end
	player:SetAttribute("GoldPass", PassRules.gold(profile.Data))
	player:SetAttribute("Settings", HttpService:JSONEncode(profile.Data.Settings))

	local stats = player:FindFirstChild("leaderstats")
	if not stats then
		local folder = Instance.new("Folder")
		folder.Name = "leaderstats"
		folder.Parent = player
		stats = folder
	end
	local level = (stats :: Instance):FindFirstChild(Texts.LeaderstatLevel)
	if not (level and level:IsA("IntValue")) then
		local value = Instance.new("IntValue")
		value.Name = Texts.LeaderstatLevel
		value.Parent = stats
		level = value
	end
	if level and level:IsA("IntValue") then
		level.Value = Level.of(xp)
	end
	PlayerData.changed.fire(player)
end

local function number(player: Player, name: string): number
	local value = player:GetAttribute(name)
	return if typeof(value) == "number" then value else 0
end

local function onPlayerAdded(player: Player)
	if Place == "Hub" then
		Analytics.onboarding(player, "ArriveeHub")
	end
	local profile: Profile? = saves:StartSessionAsync(`Player_{player.UserId}`, {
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
	if profile.Data.FirstSeen == 0 then
		profile.Data.FirstSeen = os.time()
	end
	profiles[player] = profile
	local waiting = pending[player]
	pending[player] = nil
	if waiting then
		for _, apply in waiting do
			apply(profile.Data)
		end
	end
	local test = Catalog.studioTest
	if test then
		profile.Data.Coins = math.max(profile.Data.Coins, test.coins) -- essais de la boutique (Shared/Catalog)
	elseif Testers[player.UserId] then -- jeu publié seulement : en Studio, on essaie les achats
		PlayerDataRules.unlockAll(profile.Data)
	end
	-- Numéro de compte rangé dans la place (StringValue de CENTRE) : le dépôt est public. Absent : personne ne reçoit rien.
	local owner = ServerStorage:FindFirstChild("UnbreakableOwner")
	PlayerDataRules.giveGift(
		profile.Data,
		player.UserId,
		if owner and owner:IsA("StringValue") then owner.Value else nil
	)
	publish(player, profile)
	-- Hub : récap de la dernière Coupe, montré une seule fois.
	if Place == "Hub" and not profile.Data.LastRun.Seen then
		player:SetAttribute("LastRun", HttpService:JSONEncode(profile.Data.LastRun))
		profile.Data.LastRun.Seen = true
	end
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

-- Statistiques de la Coupe (attribut RunStats, Systems/RunStats : écrit à l'élimination, ou à la fin de Coupe avant
-- l'appel différé de finishCup).
local function runStats(player: Player): RunStatsRules.Counts
	local raw = player:GetAttribute("RunStats")
	if typeof(raw) ~= "string" then
		return RunStatsRules.empty()
	end
	local ok, decoded = pcall(HttpService.JSONDecode, HttpService, raw)
	return RunStatsRules.clean(if ok and typeof(decoded) == "table" then decoded.Stats else nil)
end

-- Fin de Coupe pour un joueur : score, pièces et statistiques de la Coupe lus sur ses attributs (Systems/Score,
-- Systems/Lives, Systems/RunStats).
local function finishCup(player: Player, wave: number, won: boolean)
	if AdminState.used[player] or AdminState.jumped then
		return -- pouvoir admin utilisé : cette Coupe ne compte pas
	end
	local score, coins, stats = number(player, "Score"), number(player, "Coins"), runStats(player)
	change(player, function(data)
		local cup = {
			wave = wave,
			won = won,
			score = score,
			coins = coins,
			newArena = newArena[player] == true,
			stats = stats,
			crown = player:GetAttribute("Crown") == true,
			friend = player:GetAttribute("FriendBoost") == true,
		}
		newArena[player] = nil
		PlayerDataRules.finishCup(data, cup)
		Analytics.cupFinished(player, wave, won)
		Analytics.onboarding(player, "FinDeCoupe")
		Leaderboards.submit(player.UserId, score, won, data.BestScore, data.Wins)
	end)
end

local function onPhaseChanged(previous: RoundRules.State, state: RoundRules.State)
	if state.training then
		return -- entraînement : ni Coupe finie, ni arène débloquée (Systems/Training verse l'XP)
	end
	if state.phase == "Starting" then
		table.clear(waveReached)
		table.clear(newArena)
	end
	local arenaChanged = state.arena ~= previous.arena or state.phase == "Starting"
	for _, player in Players:GetPlayers() do
		if Round.isPlaying(player) then
			waveReached[player] = state.wave
			if state.phase == "Wave" and previous.phase ~= "Wave" then
				if state.wave == 1 then
					Analytics.onboarding(player, "PremiereVague")
					PlayerData.update(player, function(data)
						if data.RoundsPlayed > 0 then -- déjà une Coupe finie : il en relance une
							Analytics.onboarding(player, "DeuxiemeCoupe")
						end
					end)
				elseif state.wave == 5 then
					Analytics.onboarding(player, "Vague5")
				end
			end
			if arenaChanged and not AdminState.used[player] and not AdminState.jumped then
				change(player, function(data)
					-- La 1re arène est ouverte d'office : l'atteindre n'est pas une nouveauté.
					if PlayerDataRules.recordArena(data, state.arena) and state.arena > 1 then
						newArena[player] = true
						Analytics.arenaReached(player, state.arena, Config.Arena.Order[state.arena] or "?")
					end
				end)
			end
		end
	end
	if state.phase == "End" then
		local finished: { [Player]: number } = table.clone(waveReached)
		local winners: { [Player]: boolean } = {}
		for player in finished do
			winners[player] = state.won and Round.isPlaying(player)
		end
		table.clear(waveReached)
		-- Différé : les autres systèmes prévenus de la fin (Score, Lives) ont d'abord compté la dernière vague.
		task.defer(function()
			for player, wave in finished do
				finishCup(player, wave, winners[player])
			end
		end)
	end
end

-- Vrai si le joueur a atteint pendant cette Coupe une arène nouvelle pour lui (récap, Systems/RunStats).
function PlayerData.reachedNewArena(player: Player): boolean
	return newArena[player] == true
end

-- Pièces versées pendant la manche (en plus de l'attribut Coins de la manche, géré par Lives). `source` : d'où elles
-- viennent, pour les statistiques ("Vague", "Combo").
function PlayerData.addCoins(player: Player, amount: number, source: string)
	change(player, function(data)
		local before = data.Coins
		PlayerDataRules.addCoins(data, amount)
		local gained = data.Coins - before -- ce que la sauvegarde a vraiment accepté (arrondi, valeurs refusées)
		if gained > 0 then
			Analytics.coinsEarned(player, gained, data.Coins, source)
		end
	end)
end

-- Modification par un autre système, sans republier les attributs (pour les changements fréquents : chacun publie
-- ce qu'il montre). Sauvegarde pas encore chargée : appliquée à la fin du chargement.
function PlayerData.update(player: Player, apply: (PlayerDataRules.Data) -> ())
	local profile = profiles[player]
	if profile then
		apply(profile.Data)
	elseif player.Parent == Players then
		pending[player] = pending[player] or {}
		table.insert(pending[player], apply)
	end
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

-- Republie les attributs sans rien changer (mode admin). Sauvegarde pas encore chargée : elle sera publiée à la fin.
function PlayerData.republish(player: Player)
	PlayerData.apply(player, function()
		return true
	end)
end

-- Attend que la sauvegarde du joueur soit chargée. Faux s'il part ou si ça dure plus de `limit` secondes.
function PlayerData.waitLoaded(player: Player, limit: number): boolean
	local stop = os.clock() + limit
	while not profiles[player] do
		if player.Parent ~= Players or os.clock() > stop then
			return false
		end
		task.wait(0.5)
	end
	return true
end

-- Écrit la sauvegarde tout de suite et attend que `test` soit vrai dans ce qui est vraiment enregistré (reçus Roblox).
-- Faux si le joueur part ou si l'écriture tarde trop.
function PlayerData.waitSaved(player: Player, test: (PlayerDataRules.Data) -> boolean): boolean
	local profile = profiles[player]
	if not profile or not test(profile.Data) then
		return false
	end
	if not test(profile.LastSavedData) then
		profile:Save()
	end
	local limit = os.clock() + SAVE_WAIT
	while not test(profile.LastSavedData) do
		if profiles[player] ~= profile or os.clock() > limit then
			return false
		end
		task.wait(0.5)
	end
	return true
end

-- Carte publique d'un joueur pour le podium du hub, même s'il n'est pas là : lecture seule de sa sauvegarde, sans
-- prendre le verrou. nil : jamais sauvegardé. Peut attendre (appel réseau).
local function publicCard(userId: number): Leaderboard.Card?
	local player = Players:GetPlayerByUserId(userId)
	local online: Profile? = if player then profiles[player] else nil
	if online then
		return PlayerDataRules.card(online.Data)
	end
	local saved = saves:GetAsync(`Player_{userId}`)
	if not saved then
		return nil
	end
	PlayerDataRules.sanitize(saved.Data) -- une copie : rien n'est réécrit
	return PlayerDataRules.card(saved.Data)
end

function PlayerData.init()
	Leaderboards.setCardReader(publicCard)
	Players.PlayerRemoving:Connect(function(player)
		-- Éliminé (ou à terre, Systems/Revive) puis parti (« Rejouer ») : sa Coupe compte. Parti en jouant encore : elle ne compte pas.
		local wave = waveReached[player]
		if wave and (player:GetAttribute("Alive") == false or player:GetAttribute("Lives") == 0) then
			finishCup(player, wave, false)
		end
		waveReached[player] = nil
		newArena[player] = nil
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
