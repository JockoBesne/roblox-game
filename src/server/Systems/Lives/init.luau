--!strict
-- Vies, invincibilité et pièces de la manche (GAME.md, sections 5 et 7).
-- Attributs écrits sur chaque Player (voir Types.luau) : Lives, MaxLives, Coins, InvincibleUntil (temps serveur).
-- - Départ de manche : 3 vies et 0 pièce pour chaque joueur de la manche.
-- - Lives.hit(player) (appelé par les canons) retire une vie, sauf pendant 1,5 s d'invincibilité ; à 0 vie, seconde
--   chance proposée (Systems/Revive), sinon Round.eliminate(player).
-- - Signal Lives.hitTaken(player, outcome) : une touche a compté, après l'élimination ou la seconde chance. outcome : "Shield"
--   (la bulle l'a bloquée), "Life" (un cœur perdu) ou "Phoenix" (dernier cœur perdu, renaissance avec Phénix).
-- - Signal Lives.downed(player) : à terre, seconde chance proposée ; hitTaken part quand c'est décidé.
-- - Signal Lives.ghostPassed(player) : une balle traverse le joueur en dash avec Fantôme (à chaque contrôle tant
--   qu'elle le traverse : plusieurs fois pour une même balle).
-- - Fin de vague survécue : pièces versées aux joueurs encore en jeu, et ajoutées à leur sauvegarde (PlayerData).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local AdminState = require(script.Parent.Parent.AdminState)
local Config = require(ReplicatedStorage.Shared.Config)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local PlayerData = require(script.Parent.PlayerData)
local Revive = require(script.Parent.Revive)
local Round = require(script.Parent.Round)
local LivesRules = require(script.LivesRules)
local RoundRules = require(script.Parent.Round.RoundRules)

local GROUP_TRIES = 4 -- appels à Roblox avant d'abandonner (réseau)

export type HitOutcome = "Shield" | "Life" | "Phoenix"

local Lives = {
	Place = "Match", -- partie seulement (Shared/Bootstrap)
	hitTaken = Signal.new() :: Signal.Signal<Player, HitOutcome>,
	downed = Signal.new() :: Signal.Signal<Player>,
	ghostPassed = Signal.new() :: Signal.Signal<Player>,
}

-- Personnage mort sans balle pendant une vague, jusqu'à ce qu'il réapparaisse (LivesRules.spared).
local paidBody: { [Player]: Model } = {}

local function number(player: Player, name: string): number
	local value = player:GetAttribute(name)
	return if typeof(value) == "number" then value else 0
end

-- Multiplicateur de pièces au moment de payer : cartes de la manche, game pass (Systems/Purchases) et groupe.
local function multiplier(player: Player): number
	local pass, group = player:GetAttribute("CoinPass") == true, player:GetAttribute("GroupMember") == true
	return LivesRules.withPerks(number(player, "CoinMultiplier"), pass, group)
end

-- Demande à Roblox si le joueur est dans le groupe propriétaire du jeu, à chaque arrivée en partie : qui rejoint le
-- groupe a le bonus dès sa Coupe suivante. Place locale (sans groupe) : pas de bonus.
local function checkGroup(player: Player)
	if game.CreatorType ~= Enum.CreatorType.Group then
		return
	end
	for try = 1, GROUP_TRIES do
		local ok, member = pcall(player.IsInGroupAsync, player, game.CreatorId)
		if ok then
			player:SetAttribute("GroupMember", member)
			return
		end
		warn(`[Lives] groupe de {player.UserId} : {member}`)
		task.wait(5 * try)
		if player.Parent ~= Players then
			return
		end
	end
end

local function resetForRound(player: Player)
	player:SetAttribute("Lives", Config.Lives.Start)
	player:SetAttribute("MaxLives", Config.Lives.Start)
	player:SetAttribute("Coins", 0)
	player:SetAttribute("InvincibleUntil", 0)
	player:SetAttribute("Shield", false)
	player:SetAttribute("CoinMultiplier", 1)
	player:SetAttribute("RecoveryAt", 0)
	player:SetAttribute("ShieldAt", 0)
end

-- Bonus Récupération : une perte de cœur (re)lance le compte avant qu'un cœur revienne.
local function startRecovery(player: Player, now: number)
	if player:GetAttribute("Recovery") == true then
		player:SetAttribute("RecoveryAt", now + Config.Lives.RecoveryTime)
	end
end

local function onPhaseChanged(previous: RoundRules.State, state: RoundRules.State)
	if state.phase == "Starting" then
		for _, player in Players:GetPlayers() do
			if Round.isPlaying(player) then
				resetForRound(player)
			end
		end
	elseif
		previous.phase == "Wave"
		and (state.phase == "Pause" or (state.phase == "End" and state.won))
		and not state.training -- entraînement : pas de pièces
	then
		-- Vague survécue : seuls les joueurs encore en jeu sont payés.
		for _, player in Players:GetPlayers() do
			if Round.isPlaying(player) and not AdminState.used[player] then
				local coins = LivesRules.coinsForWave(state.wave, multiplier(player))
				player:SetAttribute("Coins", number(player, "Coins") + coins)
				PlayerData.addCoins(player, coins, "Vague") -- versées à chaque vague : rien de perdu si le joueur quitte
			end
		end
	end
end

-- Dernier cœur perdu, décision prise : il s'est relevé avec 1 cœur (Revive), ou il est éliminé.
local function settle(player: Player, revived: boolean)
	if revived then
		local now = workspace:GetServerTimeNow()
		player:SetAttribute("InvincibleUntil", now + Config.Lives.PhoenixInvincibleTime)
		startRecovery(player, now)
		if player:GetAttribute("EternalShield") == true then
			player:SetAttribute("ShieldAt", now + Config.Lives.EternalShieldTime) -- compte arrêté à terre (tickShield)
		end
	else
		Round.eliminate(player)
	end
	Lives.hitTaken.fire(player, "Life")
end

-- Une balle touche le joueur. Renvoie ce que la touche a fait, nil si elle n'a pas compté (voir Lives.hit). "Down" : à
-- terre, hitTaken part plus tard (settle).
local function hit(player: Player): (HitOutcome | "Down")?
	local state, now = Round.getState(), workspace:GetServerTimeNow()
	if not LivesRules.exposed(state.phase, now, state.endsAt) or not Round.isPlaying(player) then
		return nil -- on ne perd de vie que pendant une vague
	end
	if AdminState.god[player] or now < number(player, "InvincibleUntil") then
		return nil
	end
	if LivesRules.spared(paidBody[player], player.Character) then
		return nil -- mort sans balle pendant une vague (forfeit) : son corps ne perd pas d'autre cœur
	end
	-- Bonus Fantôme : les balles traversent pendant le dash (seule invincibilité de dash, GAME.md section 5).
	if player:GetAttribute("Ghost") == true and now < number(player, "DashingUntil") then
		Lives.ghostPassed.fire(player)
		return nil
	end
	local extra = number(player, "InvincibleBonus") -- bonus Réflexes
	if player:GetAttribute("Shield") == true then
		player:SetAttribute("Shield", false) -- Bouclier bulle : la balle éclate, pas de vie perdue…
		if player:GetAttribute("EternalShield") == true then
			player:SetAttribute("ShieldAt", now + Config.Lives.EternalShieldTime) -- Bouclier éternel : elle reviendra
		end
		player:SetAttribute("InvincibleUntil", now + Config.Lives.InvincibleTime + extra) -- …ni à la balle suivante
		return "Shield"
	end
	local counted, lives, invincibleUntil =
		LivesRules.hit(number(player, "Lives"), number(player, "InvincibleUntil"), now)
	if not counted then
		return nil
	end
	if lives <= 0 and player:GetAttribute("Phoenix") == true then
		-- Bonus Phénix : renaît une fois avec 1 cœur, invincible un moment (le client montre la renaissance).
		player:SetAttribute("Phoenix", false)
		player:SetAttribute("Lives", 1)
		player:SetAttribute("InvincibleUntil", now + Config.Lives.PhoenixInvincibleTime)
		startRecovery(player, now)
		return "Phoenix"
	end
	player:SetAttribute("Lives", lives)
	if lives <= 0 then
		local offered = Revive.offer(player, function(revived)
			settle(player, revived)
		end)
		if offered then
			player:SetAttribute("InvincibleUntil", invincibleUntil) -- les clients montrent la touche
			Lives.downed.fire(player)
			return "Down"
		end
		Round.eliminate(player)
	else
		player:SetAttribute("InvincibleUntil", invincibleUntil + extra)
		startRecovery(player, now)
	end
	return "Life"
end

-- Une balle touche le joueur. Renvoie vrai si la touche a compté (pour l'éclatement, les effets…).
function Lives.hit(player: Player): boolean
	local outcome = hit(player)
	if outcome and outcome ~= "Down" then
		Lives.hitTaken.fire(player, outcome :: HitOutcome)
	end
	return outcome ~= nil
end

-- Bonus Vie en plus : +1 cœur, jamais au-dessus de Config.Lives.Max.
-- Mort sans balle (réinitialisation du personnage) pendant une vague : un cœur de moins, sinon c'est une échappatoire.
-- Ni bouclier, ni invincibilité, ni seconde chance : le joueur l'a choisi.
local function forfeit(player: Player, character: Model)
	local state = Round.getState()
	if not LivesRules.exposed(state.phase, workspace:GetServerTimeNow(), state.endsAt) then
		return
	end
	paidBody[player] = character
	if not Round.isPlaying(player) or AdminState.god[player] then
		return
	end
	local lives = math.max(number(player, "Lives") - 1, 0)
	player:SetAttribute("Lives", lives)
	if lives == 0 then
		Round.eliminate(player)
	else
		startRecovery(player, workspace:GetServerTimeNow())
	end
	Lives.hitTaken.fire(player, "Life")
end

local function watchDeath(player: Player)
	local function onCharacter(character: Model)
		local humanoid = character:WaitForChild("Humanoid", 10)
		if humanoid and humanoid:IsA("Humanoid") then
			humanoid.Died:Connect(function()
				forfeit(player, character)
			end)
		end
	end
	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		task.spawn(onCharacter, player.Character)
	end
end

function Lives.addLife(player: Player)
	local lives = math.min(number(player, "Lives") + 1, Config.Lives.Max)
	player:SetAttribute("Lives", lives)
	player:SetAttribute("MaxLives", math.max(number(player, "MaxLives"), lives))
end

-- Pacte du vampire : un cœur en moins, jamais le dernier. Ce n'est pas une touche (ni invincibilité, ni combo perdu).
function Lives.loseHeart(player: Player)
	local lives = number(player, "Lives")
	if lives > 1 then
		player:SetAttribute("Lives", lives - 1)
	end
end

-- Pièces gagnées en plus de la paie des vagues (combos, frôlements, cartes) : multipliées pareil, versées tout de
-- suite. `source` : pour les statistiques (PlayerData.addCoins), "Combo" par défaut.
function Lives.addCoins(player: Player, coins: number, source: string?)
	if Round.isTraining() or AdminState.used[player] then
		return -- entraînement ou pouvoir admin utilisé : pas de pièces
	end
	local total = math.floor(coins * multiplier(player) + 0.5)
	if total > 0 then
		player:SetAttribute("Coins", number(player, "Coins") + total)
		PlayerData.addCoins(player, total, source or "Combo")
	end
end

-- Bonus Bouclier bulle : bloque la prochaine balle (le reprendre le recharge).
function Lives.giveShield(player: Player)
	player:SetAttribute("Shield", true)
end

function Lives.init()
	local function onPlayerAdded(player: Player)
		resetForRound(player)
		player:SetAttribute("Lives", 0) -- pas encore dans une manche
		task.spawn(checkGroup, player)
		watchDeath(player)
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		paidBody[player] = nil
	end)
	Round.onPhaseChanged(onPhaseChanged)

	-- Studio seulement : permet de simuler une touche pendant les tests (MCP execute_luau côté serveur :
	-- game.ServerStorage.DebugHit:Invoke(joueur)). Invisible des clients et absent du jeu publié.
	if RunService:IsStudio() then
		local debugHit = Instance.new("BindableFunction")
		debugHit.Name = "DebugHit"
		debugHit.OnInvoke = Lives.hit
		debugHit.Parent = ServerStorage
	end
end

-- Bonus Bouclier éternel : la bulle revient quand ShieldAt est passé.
local function tickShield(player: Player, now: number)
	local shieldAt = number(player, "ShieldAt")
	if shieldAt <= 0 then
		return
	end
	local active = player:GetAttribute("EternalShield") == true and Round.isPlaying(player)
	if not active then
		player:SetAttribute("ShieldAt", 0) -- joueur éliminé ou carte remplacée : plus rien à attendre
	elseif now >= shieldAt then
		player:SetAttribute("ShieldAt", 0)
		Lives.giveShield(player)
	end
end

-- Récupération et Bouclier éternel ne comptent que le temps de jeu effectif (décision de Paul) : hors vague (choix
-- des cartes, pauses, trou noir), leurs échéances reculent d'autant, sinon on récupérerait sans risque en attendant.
local function holdOutsideWaves(player: Player, elapsed: number, inWave: boolean)
	for _, name in { "RecoveryAt", "ShieldAt" } do
		local at = number(player, name)
		local held = LivesRules.hold(at, elapsed, inWave)
		if held ~= at then
			player:SetAttribute(name, held)
		end
	end
end

-- Toutes les 0,5 s : retour de la bulle (Bouclier éternel) et d'un cœur (Récupération).
local lastTick = workspace:GetServerTimeNow()
local function tickRecovery()
	local now = workspace:GetServerTimeNow()
	local elapsed = now - lastTick
	lastTick = now
	local inWave = Round.getState().phase == "Wave"
	for _, player in Players:GetPlayers() do
		holdOutsideWaves(player, elapsed, inWave)
		tickShield(player, now)
		local recoveryAt = number(player, "RecoveryAt")
		if player:GetAttribute("Recovery") ~= true or not Round.isPlaying(player) then
			if recoveryAt ~= 0 then
				player:SetAttribute("RecoveryAt", 0) -- carte remplacée par un autre joker, ou joueur éliminé
			end
			continue
		end
		-- Aussi quand la carte vient d'être prise avec des cœurs déjà perdus : le compte démarre (LivesRules.recover).
		local lives, nextAt = LivesRules.recover(number(player, "Lives"), number(player, "MaxLives"), recoveryAt, now)
		player:SetAttribute("Lives", lives)
		player:SetAttribute("RecoveryAt", nextAt)
	end
end

function Lives.start()
	while true do
		task.wait(0.5)
		local ok, err = pcall(function()
			tickRecovery()
		end)
		if not ok then
			warn(`[Lives] {err}`)
		end
	end
end

return Lives
