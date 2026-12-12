--!strict
-- Règles du déroulé d'une manche, sans rien toucher au jeu : un état + l'heure + le nombre de joueurs
-- donnent l'état suivant. Testé dans tests/Cases/RoundRules_Test.luau.
--
-- Lobby (15 s dès qu'il y a 1 joueur, seulement au début) → Starting (3 s) → Intro de la vague N (2 s)
-- → Wave (30 s) → Pause (10 s) → Intro N+1 → … → End (8 s) → manche suivante dans la même arène (Starting),
-- ou après RoundsPerArena manches : Transition (trou noir) → Reveal (nouvelle arène) → Starting.
-- Fin de manche : plus aucun joueur vivant, ou vague finale survécue. Plus aucun joueur : retour au Lobby.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)

-- won : vrai seulement en End après la vague finale survécue (« Arène vaincue ! »).
-- round : manche en cours dans l'arène (1 à RoundsPerArena) ; arena : rang dans Config.Arena.Order.
export type State = { phase: Types.Phase, wave: number, endsAt: number, won: boolean, round: number, arena: number }
export type Counts = { players: number, alive: number }

local WAITING = math.huge -- endsAt d'une salle d'attente sans joueur : pas de compte à rebours

local RoundRules = {}

-- États gelés : un autre système qui lit Round.getState() ne peut pas les modifier par erreur.
-- `from` : état précédent, dont on garde la manche et l'arène.
local function phase(from: State?, name: Types.Phase, wave: number, endsAt: number, won: boolean?): State
	return table.freeze({
		phase = name,
		wave = wave,
		endsAt = endsAt,
		won = won == true,
		round = if from then from.round else 1,
		arena = if from then from.arena else 1,
	})
end

local function moved(state: State, round: number, arena: number): State
	local copy = table.clone(state)
	copy.round = round
	copy.arena = arena
	return table.freeze(copy)
end

-- Salle d'attente vide, en attente du premier joueur (on repart de la 1re arène).
function RoundRules.initial(): State
	return phase(nil, "Lobby", 0, WAITING)
end

-- Renvoie l'état suivant, ou `state` lui-même s'il ne change pas.
function RoundRules.step(state: State, now: number, counts: Counts): State
	local c = Config.Round

	if state.phase == "Lobby" then
		if counts.players == 0 then
			return if state.endsAt == WAITING then state else RoundRules.initial()
		end
		if state.endsAt == WAITING then
			return phase(state, "Lobby", 0, now + c.LobbyDuration)
		end
		return if now >= state.endsAt then phase(state, "Starting", 0, now + c.StartingDuration) else state
	end

	-- Entre deux manches : tout le monde est parti → salle d'attente ; sinon on attend la fin de l'étape.
	if state.phase == "End" or state.phase == "Transition" or state.phase == "Reveal" then
		if counts.players == 0 then
			return RoundRules.initial()
		end
		if now < state.endsAt then
			return state
		end
		if state.phase == "Transition" then
			-- Arène suivante, en boucle après la dernière.
			local nextArena = state.arena % #Config.Arena.Order + 1
			return moved(phase(state, "Reveal", 0, now + c.RevealDuration), 1, nextArena)
		elseif state.phase == "Reveal" or state.round < c.RoundsPerArena then
			local round = if state.phase == "Reveal" then 1 else state.round + 1
			return moved(phase(state, "Starting", 0, now + c.StartingDuration), round, state.arena)
		end
		return phase(state, "Transition", 0, now + c.TransitionDuration)
	end

	-- Manche en cours
	if counts.alive == 0 then
		return phase(state, "End", state.wave, now + c.EndDuration)
	end
	if now < state.endsAt then
		return state
	end
	if state.phase == "Starting" then
		return phase(state, "Intro", 1, now + c.IntroDuration)
	elseif state.phase == "Intro" then
		return phase(state, "Wave", state.wave, now + c.WaveDuration)
	elseif state.phase == "Wave" then
		if state.wave >= c.FinalWave then
			return phase(state, "End", state.wave, now + c.EndDuration, true)
		end
		return phase(state, "Pause", state.wave, now + c.PauseDuration)
	end
	return phase(state, "Intro", state.wave + 1, now + c.IntroDuration) -- fin de la pause
end

-- Tout le monde a choisi sa carte : la pause finit dans `delay` secondes (jamais plus tard que prévu).
function RoundRules.shortenPause(state: State, now: number, delay: number): State
	if state.phase ~= "Pause" or state.endsAt <= now + delay then
		return state
	end
	local copy = table.clone(state)
	copy.endsAt = now + delay
	return table.freeze(copy)
end

-- Vrai pendant une manche (des joueurs sont dans l'arène).
function RoundRules.isRunning(name: Types.Phase): boolean
	return name == "Starting" or name == "Intro" or name == "Wave" or name == "Pause"
end

return RoundRules
