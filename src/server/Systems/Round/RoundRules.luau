--!strict
-- Règles du déroulé d'une manche, sans rien toucher au jeu : un état + l'heure + le nombre de joueurs
-- donnent l'état suivant. Testé dans tests/Cases/RoundRules_Test.luau.
--
-- Une Coupe = les vagues 1 à FinalWave (25), en changeant d'arène toutes les WavesPerArena (5) vagues, dans l'ordre
-- de Config.Arena.Order (Sport → Forêt → Néon → Gladiator → Inferno).
-- Lobby (survol de l'arène ; on attend que le groupe venu du hub ait chargé, LobbyDuration au plus) → Starting (3 s) → Intro de la vague N (2 s)
-- → Wave (30 s) → Pause (cartes) → Intro N+1 → … Après la pause des vagues 5, 10, 15, 20 : Transition (trou noir)
-- → Reveal (arène suivante) → Intro de la vague suivante, sans remise à zéro (vies, cartes, combo gardés).
-- Fin de Coupe (End) : plus aucun joueur vivant, ou vague finale survécue. End est la dernière étape : après le
-- récap, Systems/HubReturn renvoie tout le monde au hub et le serveur (réservé à ce groupe) s'éteint une fois vide.
-- Plus aucun joueur avant la fin : retour au Lobby.
-- Entraînement (#224, `training`) : mêmes étapes, mais des vagues sans fin dans la même arène (ni vague finale, ni
-- changement d'arène) ; après la fin, RoundRules.restart relance sur place.
-- Arène libre : la seule étape Free, sans fin (Systems/Exercise) ; `training` est vrai aussi, donc aucune récompense de Coupe.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)

-- won : vrai seulement en End après la vague finale survécue (« Arène vaincue ! »).
-- arena : rang dans Config.Arena.Order. En Transition et Reveal, wave : la vague qui vient de finir.
-- flyoverEndsAt : en Lobby, fin du survol garanti, compté du 1er joueur prêt (nil avant). Qui arrive après est un
-- retardataire : pas de cinématique (Controllers/Cinematic), et on part dès qu'il est prêt.
export type State = {
	phase: Types.Phase,
	wave: number,
	endsAt: number,
	won: boolean,
	arena: number,
	flyoverEndsAt: number?,
	training: boolean?, -- vagues infinies de l'entraînement
}
-- loaded : joueurs dont l'appareil a fini de charger le jeu (Player.Presence), parmi `players`.
-- expected : taille du groupe parti ensemble du hub (données de téléportation), nil si inconnue.
-- down : parmi `alive`, ceux à terre qui décident d'une seconde chance (Systems/Revive).
export type Counts = { players: number, loaded: number, alive: number, down: number?, expected: number? }

local WAITING = math.huge -- endsAt d'une salle d'attente sans joueur : pas de compte à rebours

local RoundRules = {}

-- États gelés : un autre système qui lit Round.getState() ne peut pas les modifier par erreur.
-- `from` : état précédent, dont on garde l'arène et le mode.
local function phase(from: State?, name: Types.Phase, wave: number, endsAt: number, won: boolean?): State
	return table.freeze({
		phase = name,
		wave = wave,
		endsAt = endsAt,
		won = won == true,
		arena = if from then from.arena else 1,
		training = if from then from.training else nil,
	})
end

local function moved(state: State, arena: number): State
	local copy = table.clone(state)
	copy.arena = arena
	return table.freeze(copy)
end

-- Même étape, mais qui finit au plus tard à `endsAt` (jamais plus tard que prévu).
local function shortened(state: State, endsAt: number): State
	if state.endsAt <= endsAt then
		return state
	end
	local copy = table.clone(state)
	copy.endsAt = endsAt
	return table.freeze(copy)
end

-- Salle d'attente vide, en attente du premier joueur : 1re arène, ou arène `trainingArena` de l'entraînement.
-- `free` : arène libre, pas de salle d'attente.
function RoundRules.initial(trainingArena: number?, free: boolean?): State
	local state = phase(nil, "Lobby", 0, WAITING)
	if trainingArena then
		local copy = table.clone(state)
		copy.arena = trainingArena
		copy.training = true
		if free then
			copy.phase = "Free"
		end
		return table.freeze(copy)
	end
	return state
end

-- Salle d'attente du même mode que `state`.
local function emptied(state: State): State
	return RoundRules.initial(if state.training then state.arena else nil)
end

-- Entraînement fini : nouvelle partie tout de suite, dans la même arène. Sinon, rien.
function RoundRules.restart(state: State, now: number): State
	if state.training and state.phase == "End" then
		return phase(state, "Starting", 0, now + Config.Round.StartingDuration)
	end
	return state
end

-- Renvoie l'état suivant, ou `state` lui-même s'il ne change pas.
function RoundRules.step(state: State, now: number, counts: Counts): State
	local c = Config.Round

	if state.phase == "Free" then
		return state
	end
	if state.phase == "Lobby" then
		if counts.players == 0 then
			return if state.endsAt == WAITING then state else emptied(state)
		end
		if state.endsAt == WAITING then
			state = phase(state, "Lobby", 0, now + c.LobbyDuration)
		end
		if now >= state.endsAt then
			return phase(state, "Starting", 0, now + c.StartingDuration)
		end
		if state.flyoverEndsAt == nil and counts.loaded > 0 then
			local copy = table.clone(state)
			copy.flyoverEndsAt = now + c.ArrivalDuration
			state = table.freeze(copy)
		end
		-- Tout le groupe a fini de charger : on part, une fois le survol fini (le délai reste le maximum).
		local everyone = counts.expected ~= nil and counts.loaded >= counts.expected
		return if everyone then shortened(state, math.max(now, state.flyoverEndsAt or now)) else state
	end

	-- Entre deux arènes, ou fin de Coupe : tout le monde est parti → salle d'attente ; sinon on attend la fin de l'étape.
	if state.phase == "End" or state.phase == "Transition" or state.phase == "Reveal" then
		if counts.players == 0 then
			return emptied(state)
		end
		if state.phase == "End" then
			return state -- dernière étape : le retour au hub est fait par Systems/HubReturn
		end
		if counts.alive == 0 then
			return phase(state, "End", state.wave, now + c.EndDuration) -- le dernier en vie est parti pendant le trou noir
		end
		if now < state.endsAt then
			return state
		end
		if state.phase == "Transition" then
			local nextArena = math.min(state.arena + 1, #Config.Arena.Order)
			local duration = Config.Arena.RevealDuration[Config.Arena.Order[nextArena]] or c.RevealDuration
			return moved(phase(state, "Reveal", state.wave, now + duration), nextArena)
		end
		return phase(state, "Intro", state.wave + 1, now + c.IntroDuration) -- fin du Reveal : la Coupe continue
	end

	-- Manche en cours
	if counts.alive == 0 then
		return phase(state, "End", state.wave, now + c.EndDuration)
	end
	if now < state.endsAt then
		return state
	end
	-- Un joueur à terre n'est jamais emmené dans l'arène suivante ni en fin de Coupe : on attend sa décision.
	local last = state.phase == "Wave" and state.wave >= c.FinalWave and not state.training
	if (counts.down or 0) > 0 and (state.phase == "Pause" or last) then
		return state
	end
	if state.phase == "Starting" then
		return phase(state, "Intro", 1, now + c.IntroDuration)
	elseif state.phase == "Intro" then
		return phase(state, "Wave", state.wave, now + c.WaveDuration)
	elseif state.phase == "Wave" then
		if state.wave >= c.FinalWave and not state.training then
			return phase(state, "End", state.wave, now + c.VictoryEndDuration, true)
		end
		return phase(state, "Pause", state.wave, now + c.PauseDuration)
	end
	-- Fin de la pause : arène suivante toutes les WavesPerArena vagues, sinon vague suivante.
	if not state.training and state.wave % c.WavesPerArena == 0 and state.arena < #Config.Arena.Order then
		return phase(state, "Transition", state.wave, now + c.TransitionDuration)
	end
	return phase(state, "Intro", state.wave + 1, now + c.IntroDuration)
end

-- Le temps s'arrête quand tous les joueurs en vie sont à terre : personne ne survit à une vague en réfléchissant.
function RoundRules.hold(state: State, elapsed: number, counts: Counts): State
	local down = counts.down or 0
	if down == 0 or down < counts.alive or elapsed <= 0 then
		return state
	end
	local copy = table.clone(state)
	copy.endsAt += elapsed
	return table.freeze(copy)
end

-- Tout le monde a choisi sa carte : la pause finit dans `delay` secondes (jamais plus tard que prévu).
function RoundRules.shortenPause(state: State, now: number, delay: number): State
	return if state.phase == "Pause" then shortened(state, now + delay) else state
end

-- Joueurs encore en vie. Un admin qui a utilisé un pouvoir ne retient pas la Coupe des autres : elle finit avec le
-- dernier vrai joueur. Sans autre joueur au départ, il compte comme d'habitude (il essaie le jeu seul).
function RoundRules.aliveCount(players: { { alive: boolean, admin: boolean } }): number
	local count, admins, others = 0, 0, false
	for _, player in players do
		local alive = if player.alive then 1 else 0
		if player.admin then
			admins += alive
		else
			others = true
			count += alive
		end
	end
	return if others then count else admins
end

-- Menu admin : l'étape en cours finit tout de suite (rien à passer avant le départ, après la fin ou en arène libre).
function RoundRules.skip(state: State, now: number): State
	local waiting = state.phase == "Lobby" or state.phase == "End" or state.phase == "Free"
	return if waiting then state else shortened(state, now)
end

-- Menu admin : aller à la vague `wave`, par le trou noir si elle se joue dans une autre arène. Sans effet à
-- l'entraînement, hors d'une manche, ou pour revenir dans la 1re arène (le trou noir mène toujours à une suivante).
function RoundRules.jump(state: State, now: number, wave: number): State
	local c = Config.Round
	if state.training or not RoundRules.isRunning(state.phase) then
		return state
	end
	local arena = math.ceil(wave / c.WavesPerArena)
	if arena == state.arena then
		return phase(state, "Intro", wave, now + c.IntroDuration)
	elseif arena < 2 or arena > #Config.Arena.Order then
		return state
	end
	return moved(phase(state, "Transition", wave - 1, now + c.TransitionDuration), arena - 1)
end

-- Vrai pendant une manche (des joueurs sont dans l'arène).
function RoundRules.isRunning(name: Types.Phase): boolean
	return name == "Starting" or name == "Intro" or name == "Wave" or name == "Pause"
end

return RoundRules
