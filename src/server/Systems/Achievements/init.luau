--!strict
-- Succès (GAME.md section 7, liste dans Shared/Achievements) : le serveur compte, débloque et publie ; le client affiche.
-- - Compteurs dans la sauvegarde (Progress, AchievementRules), alimentés en partie par les signaux des autres
--   systèmes : vague et arène atteintes (Round), esquives et combo (Combo.grazed), envols (Combo.tookOff), figures
--   (Score.figureScored), cartes (Bonuses.cardTaken), touches et Fantôme (Lives), dashs (Dash.dashed), balles
--   roulantes sautées (Cannons.rollingJumped), cœurs (attribut Lives). Ce qui dépend de toute la Coupe (sans perdre
--   de vie, sans dasher, figures alternées…) est suivi en mémoire par CupRules. Victoires, Coupes, niveau et
--   cosmétiques viennent de la sauvegarde.
-- - Vérifié à chaque changement de compteur et de sauvegarde (PlayerData.changed) : un succès se débloque tout de
--   suite, y compris à l'arrivée pour ce que la sauvegarde contenait déjà.
-- - Attributs sur le Player (hub et partie) :
--   Achievements (JSON : id → date du déblocage, os.time ; "[]" si aucun) : l'interface repère les nouveaux pour
--   l'annonce « Succès débloqué ! » ;
--   AchievementProgress (JSON : compteur → valeur, pour les barres d'avancée) : à l'arrivée, à chaque déblocage et,
--   au hub, à chaque changement de la sauvegarde ;
--   Title (string : id du succès dont le titre est porté, "" = aucun), lu par tous les clients ;
--   Showcase (JSON : ids des 3 succès en vitrine sur sa carte, "" = emplacement vide).
-- - EquipTitle(id) : hub seulement, porter le titre d'un succès débloqué ("" = aucun).
-- - SetShowcase(slot, id) : hub seulement, mettre un succès débloqué en vitrine ("" = vider l'emplacement).
-- - Badges Roblox (BadgeIds) : donnés à chaque publication pour les succès débloqués, donc aussi à l'arrivée.
-- Ajouter un succès : une ligne dans Shared/Achievements ; un nouveau compteur : l'alimenter ici avec
-- AchievementRules.add ou record.

local BadgeService = game:GetService("BadgeService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AdminState = require(script.Parent.Parent.AdminState)
local AchievementList = require(ReplicatedStorage.Shared.Achievements)
local BonusData = require(ReplicatedStorage.Shared.BonusData)
local Check = require(ReplicatedStorage.Shared.Util.Check)
local Net = require(ReplicatedStorage.Shared.Net)
local Place = require(ReplicatedStorage.Shared.Place)
local Bonuses = require(script.Parent.Bonuses)
local Cannons = require(script.Parent.Cannons)
local Combo = require(script.Parent.Combo)
local Dash = require(script.Parent.Dash)
local Lives = require(script.Parent.Lives)
local PlayerData = require(script.Parent.PlayerData)
local PlayerDataRules = require(script.Parent.PlayerData.PlayerDataRules)
local Round = require(script.Parent.Round)
local RoundRules = require(script.Parent.Round.RoundRules)
local Score = require(script.Parent.Score)
local Tribune = require(script.Parent.Tribune)
local AchievementRules = require(script.AchievementRules)
local BadgeIds = require(script.BadgeIds)
local CupRules = require(script.CupRules)

local MAX_ID = 40 -- octets : plus long que tous les ids de la liste
-- Meilleur combo par arène (rang dans Config.Arena.Order) : seules celles d'un trophée caché sont comptées.
local COMBO_IN_ARENA: { [number]: AchievementList.Stat } =
	{ [1] = "ComboSport", [2] = "ComboForest", [3] = "ComboNeon", [5] = "ComboInferno" }
local GLADIATOR_ARENA = 4 -- Colosseum (Last Gladiator)
local GLADIATOR_PLAYERS = 12
local TRIPLE_JUMP = 3 -- balles roulantes en un seul saut

local Achievements = {}

local published: { [Player]: true } = {} -- joueurs dont les attributs ont été publiés une première fois
local cups: { [Player]: CupRules.Cup } = {} -- joueurs de la Coupe en cours (éliminés compris)
local triedBadges: { [Player]: { [number]: boolean } } = {} -- badges déjà demandés à Roblox
local cupSize = 0 -- joueurs au départ de la Coupe
local watching: { [Player]: { RBXScriptConnection } } = {} -- attributs suivis (cœurs, combo)

local function awardBadges(player: Player, unlocked: { [string]: number })
	local tried = triedBadges[player] or {}
	triedBadges[player] = tried
	for _, badge in AchievementRules.badges(unlocked, BadgeIds, tried) do
		task.spawn(function()
			local ok, result = pcall(BadgeService.AwardBadgeAsync, BadgeService, player.UserId, badge)
			if not ok then
				tried[badge] = nil -- panne de Roblox : retenté à la prochaine publication
			end
			if not ok or result == false then -- false : badge désactivé ou d'un autre jeu
				warn(`[Achievements] badge {badge} non donné : {result}`)
			end
		end)
	end
end

local function publish(player: Player, data: PlayerDataRules.Data)
	if player.Parent ~= Players then
		return -- parti (sa Coupe se compte à son départ) : rien à montrer, et rien à garder dans `published`
	end
	published[player] = true
	player:SetAttribute("Achievements", HttpService:JSONEncode(data.Achievements))
	player:SetAttribute("AchievementProgress", HttpService:JSONEncode(AchievementRules.progress(data)))
	player:SetAttribute("Title", data.Title)
	player:SetAttribute("Showcase", HttpService:JSONEncode(data.Showcase))
	awardBadges(player, data.Achievements)
end

-- Change des compteurs (`apply`, facultatif), débloque ce qui est atteint, et publie si besoin (`refresh` : publier
-- l'avancée même sans déblocage).
local function progress(player: Player, apply: ((PlayerDataRules.Data) -> ())?, refresh: boolean?)
	if apply and (Round.isTraining() or AdminState.used[player] or AdminState.jumped) then
		return -- entraînement ou pouvoir admin utilisé : rien ne compte pour les succès
	end
	PlayerData.update(player, function(data)
		if apply then
			apply(data)
		end
		local unlocked = AchievementRules.unlock(data, os.time())
		if #unlocked > 0 or refresh or not published[player] then
			publish(player, data)
		end
	end)
end

-- Compteurs d'un joueur qui joue la Coupe en cours (pas un éliminé ni un spectateur).
local function whilePlaying(player: Player, apply: (PlayerDataRules.Data) -> ())
	if Round.isPlaying(player) then
		progress(player, apply)
	end
end

-- Suivi de la Coupe d'un joueur qui la joue encore, nil sinon.
local function cupOf(player: Player): CupRules.Cup?
	return if Round.isPlaying(player) then cups[player] else nil
end

-- Compteurs « réussi une fois » (trophées cachés) : mis à 1.
local function earn(player: Player, stats: { AchievementList.Stat })
	if #stats > 0 then
		progress(player, function(data)
			for _, stat in stats do
				AchievementRules.record(data, stat, 1)
			end
		end)
	end
end

-- Squad Up : un ami Roblox joue la même Coupe. Appels web, à part pour ne pas bloquer le départ : chaque paire une
-- seule fois (l'amitié va dans les deux sens), et un joueur déjà crédité n'est plus testé.
local function checkFriends(playing: { Player })
	local credited: { [Player]: true } = {}
	for i, player in playing do
		for j = i + 1, #playing do
			local other = playing[j]
			if credited[player] and credited[other] then
				continue
			end
			local ok, friends = pcall(player.IsFriendsWithAsync, player, other.UserId)
			if ok and friends then
				for _, friend in { player, other } do
					if not credited[friend] then
						credited[friend] = true
						progress(friend, function(data)
							AchievementRules.add(data, "FriendCups", 1)
						end)
					end
				end
			end
		end
	end
end

local function startCup()
	table.clear(cups)
	local playing = {}
	for _, player in Players:GetPlayers() do
		if Round.isPlaying(player) then
			cups[player] = CupRules.new()
			table.insert(playing, player)
			progress(player, AchievementRules.startCup)
		end
	end
	cupSize = 0
	for _, player in playing do
		cupSize += if AdminState.used[player] then 0 else 1 -- comme `alive` (waveSurvived) : un admin n'est pas un adversaire
	end
	task.spawn(checkFriends, playing)
end

-- Vague survécue (et Coupe gagnée après la vague finale), pour les joueurs encore en jeu.
local function waveSurvived(state: RoundRules.State)
	local alive = 0
	for player in cups do
		alive += if Round.isAlive(player) and not AdminState.used[player] then 1 else 0
	end
	for _, player in Players:GetPlayers() do
		local cup = cupOf(player)
		if not cup then
			continue
		end
		earn(player, CupRules.waveSurvived(cup, state.wave, state.arena))
		local survivorWaves = CupRules.survivorWave(cup, alive, cupSize)
		if survivorWaves > 0 then
			progress(player, function(data)
				AchievementRules.record(data, "LastSurvivorWaves", survivorWaves)
			end)
		end
		if state.phase == "End" then
			local lives = player:GetAttribute("Lives")
			local wins = CupRules.won(
				if typeof(lives) == "number" then lives else 0,
				player:GetAttribute("ArenaKing") == true,
				cupSize
			)
			progress(player, function(data)
				for _, stat in wins do
					AchievementRules.add(data, stat, 1)
				end
			end)
		end
	end
end

-- Une vague commence : vague et arène atteintes, sans perdre de vie, sans dasher.
local function waveStarted(state: RoundRules.State)
	for _, player in Players:GetPlayers() do
		local cup = cupOf(player)
		if not cup then
			continue
		end
		local noHit, noDash = CupRules.waveStarted(cup, state.wave)
		progress(player, function(data)
			AchievementRules.record(data, "Wave", state.wave)
			AchievementRules.record(data, "Arena", state.arena)
			AchievementRules.record(data, "NoHitWave", noHit)
			AchievementRules.record(data, "NoDashWave", noDash)
		end)
	end
end

local function onPhaseChanged(previous: RoundRules.State, state: RoundRules.State)
	if state.phase == "Starting" then
		startCup()
		return
	end
	if state.arena ~= previous.arena then
		for _, cup in cups do
			CupRules.arenaStarted(cup)
		end
	end
	if previous.phase == "Wave" and (state.phase == "Pause" or (state.phase == "End" and state.won)) then
		waveSurvived(state)
	elseif state.phase == "Wave" and previous.phase ~= "Wave" then
		waveStarted(state)
	end
end

-- Last Gladiator : dans le Colosseum, à 12 au départ, le dernier encore en jeu quand les autres sont éliminés.
local function checkLastGladiator()
	if Round.getState().arena ~= GLADIATOR_ARENA or cupSize < GLADIATOR_PLAYERS then
		return
	end
	local survivor: Player? = nil
	for player in cups do
		if Round.isAlive(player) and not AdminState.used[player] then
			if survivor then
				return -- encore au moins deux
			end
			survivor = player
		end
	end
	if survivor then
		earn(survivor, { "LastGladiator" })
	end
end

-- Une touche a compté.
local function onHit(player: Player, outcome: Lives.HitOutcome)
	local cup = cups[player]
	if not cup then
		return
	end
	if outcome == "Shield" then
		-- Close Call : la bulle bloque la balle qui aurait pris le dernier cœur (avec Phénix, elle n'aurait pas éliminé).
		if player:GetAttribute("Lives") == 1 and player:GetAttribute("Phoenix") ~= true then
			earn(player, { "CloseCall" })
		end
		return
	end
	CupRules.lifeLost(cup)
	if outcome == "Phoenix" then
		progress(player, function(data)
			AchievementRules.add(data, "PhoenixRebirths", 1)
		end)
	elseif player:GetAttribute("Alive") == false then
		checkLastGladiator()
	end
end

-- Cœurs en même temps (Full House : vie en plus, Récupération…) et fin du combo (Mixtape : toute retombée du combo
-- passe par l'attribut Combo à 0, touche comme délai écoulé ; avec Filet de sécurité, une touche ne finit pas le combo).
local function watch(player: Player)
	watching[player] = {
		player:GetAttributeChangedSignal("Lives"):Connect(function()
			local lives = player:GetAttribute("Lives")
			if typeof(lives) == "number" and cupOf(player) then
				progress(player, function(data)
					AchievementRules.record(data, "MaxHearts", lives)
				end)
			end
		end),
		player:GetAttributeChangedSignal("Combo"):Connect(function()
			local cup = cups[player]
			if cup and player:GetAttribute("Combo") == 0 then
				CupRules.comboEnded(cup)
			end
		end),
	}
end

local function validTitle(id: unknown): boolean
	return Check.string(id, MAX_ID)
end

local function validShowcase(slot: unknown, id: unknown): boolean
	return typeof(slot) == "number"
		and slot % 1 == 0 -- faux pour NaN et l'infini
		and slot >= 1
		and slot <= AchievementRules.SHOWCASE
		and Check.string(id, MAX_ID)
end

function Achievements.init()
	Players.PlayerRemoving:Connect(function(player)
		published[player] = nil
		triedBadges[player] = nil
		local connections = watching[player]
		if connections then
			for _, connection in connections do
				connection:Disconnect()
			end
			watching[player] = nil
		end
		if cups[player] then
			cups[player] = nil
			checkLastGladiator() -- l'avant-dernier peut partir au lieu d'être éliminé
		end
	end)
	-- Au hub, l'avancée suit la sauvegarde (achats de cosmétiques…) ; en partie, seuls les déblocages comptent.
	PlayerData.changed.connect(function(player)
		progress(player, nil, Place == "Hub")
	end)

	if Place == "Hub" then
		Net.on("EquipTitle", validTitle, function(player, id: string)
			PlayerData.apply(player, function(data)
				if not AchievementRules.equipTitle(data, id) then
					return false
				end
				player:SetAttribute("Title", data.Title)
				return true
			end)
		end, { rate = 4, burst = 6 })
		Net.on("SetShowcase", validShowcase, function(player, slot: number, id: string)
			PlayerData.update(player, function(data)
				if AchievementRules.setShowcase(data, slot, id) then
					player:SetAttribute("Showcase", HttpService:JSONEncode(data.Showcase))
				end
			end)
		end, { rate = 4, burst = 8 })
		return
	end

	Round.onPhaseChanged(onPhaseChanged)
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	Combo.grazed.connect(function(player, combo)
		local arena = Round.getState().arena
		local wave = Round.getState().wave
		local cup = cupOf(player)
		whilePlaying(player, function(data)
			AchievementRules.add(data, "Grazes", 1)
			AchievementRules.record(data, "BestCombo", combo)
			local arenaStat: AchievementList.Stat? = COMBO_IN_ARENA[arena]
			if arenaStat then
				AchievementRules.record(data, arenaStat, combo)
			end
			if cup then
				AchievementRules.record(data, "GrandSlam", CupRules.combo(cup, arena, combo))
			end
			if wave == 1 then
				AchievementRules.record(data, "ComboWave1", combo)
			end
		end)
	end)
	Combo.tookOff.connect(function(player)
		local cup = cupOf(player)
		if cup then
			CupRules.tookOff(cup)
		end
	end)
	Score.figureScored.connect(function(player, name)
		local cup = cupOf(player)
		if not cup then
			return
		end
		local kinds, alternations = CupRules.figure(cup, name)
		progress(player, function(data)
			AchievementRules.add(data, "Figures", 1)
			AchievementRules.record(data, "FigureKinds", kinds)
			AchievementRules.record(data, "Alternations", alternations)
		end)
	end)
	Bonuses.cardTaken.connect(function(player, id, count)
		local bonus = BonusData.byId[id]
		if not bonus then
			return
		end
		whilePlaying(player, function(data)
			if bonus.rarity == "Legendary" then
				AchievementRules.add(data, "LegendaryCards", 1)
			elseif bonus.rarity == "Common" then
				AchievementRules.record(data, "SameCommon", count)
			end
		end)
	end)
	Lives.hitTaken.connect(onHit)
	Lives.ghostPassed.connect(function(player)
		if Round.isPlaying(player) then
			earn(player, { "GhostPasses" }) -- réussi une fois (le signal part à chaque contrôle tant que la balle traverse)
		end
	end)
	-- Tribune : le lanceur et le parieur ne jouent plus, on compte sans passer par whilePlaying.
	Tribune.hit.connect(function(player)
		progress(player, function(data)
			AchievementRules.add(data, "TribuneHits", 1)
		end)
	end)
	Tribune.predicted.connect(function(player)
		progress(player, function(data)
			AchievementRules.add(data, "Predictions", 1)
		end)
	end)
	Dash.dashed.connect(function(player)
		local cup = cupOf(player)
		if cup then
			CupRules.dashed(cup)
		end
	end)
	Cannons.rollingJumped.connect(function(player)
		local cup = cupOf(player)
		if not cup then
			return
		end
		local inThisJump = CupRules.rollingJumped(cup, workspace:GetServerTimeNow())
		progress(player, function(data)
			AchievementRules.add(data, "RollingJumps", 1)
			if inThisJump >= TRIPLE_JUMP then
				AchievementRules.record(data, "TripleJump", 1)
			end
		end)
	end)
end

return Achievements
