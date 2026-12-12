--!strict
-- Règles du déroulé d'une manche, sans rien toucher au jeu : un état + l'heure + le nombre de joueurs
-- donnent l'état suivant. Testé dans tests/Cases/RoundRules_Test.luau.
--
-- Une Coupe = les vagues 1 à FinalWave (25), en changeant d'arène toutes les WavesPerArena (5) vagues, dans l'ordre
-- de Config.Arena.Order (Sport → Forêt → Néon → Gladiator → Inferno).
-- Lobby (15 s dès qu'il y a 1 joueur, seulement au début) → Starting (3 s) → Intro de la vague N (2 s)
-- → Wave (30 s) → Pause (cartes) → Intro N+1 → … Après la pause des vagues 5, 10, 15, 20 : Transition (trou noir)
-- → Reveal (arène suivante) → Intro de la vague suivante, sans remise à zéro (vies, cartes, combo gardés).
-- Fin de Coupe (End) : plus aucun joueur vivant, ou vague finale survécue. Ensuite (en attendant le hub, #130) :
-- nouvelle Coupe dans la 1re arène, par le trou noir si on n'y est pas. Plus aucun joueur : retour au Lobby.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)

-- won : vrai seulement en End après la vague finale survécue (« Arène vaincue ! »).
-- arena : rang dans Config.Arena.Order. En Transition et Reveal, wave > 0 : changement d'arène en pleine Coupe
-- (après cette vague) ; wave = 0 : retour à la 1re arène pour une nouvelle Coupe.
export type State = { phase: Types.Phase, wave: number, endsAt: number, won: boolean, arena: number }
export type Counts = { players: number, alive: number }

local WAITING = math.huge -- endsAt d'une salle d'attente sans joueur : pas de compte à rebours

local RoundRules = {}

-- États gelés : un autre système qui lit Round.getState() ne peut pas les modifier par erreur.
-- `from` : état précédent, dont on garde l'arène.
local function phase(from: State?, name: Types.Phase, wave: number, endsAt: number, won: boolean?): State
	return table.freeze({
		phase = name,
		wave = wave,
		endsAt = endsAt,
		won = won == true,
		arena = if from then from.arena else 1,
	})
end

local function moved(state: State, arena: number): State
	local copy = table.clone(state)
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

	-- Entre deux arènes ou deux Coupes : tout le monde est parti → salle d'attente ; sinon on attend la fin de l'étape.
	if state.phase == "End" or state.phase == "Transition" or state.phase == "Reveal" then
		if counts.players == 0 then
			return RoundRules.initial()
		end
		if state.wave > 0 and state.phase ~= "End" and counts.alive == 0 then
			return phase(state, "End", state.wave, now + c.EndDuration) -- le dernier en vie est parti pendant le trou noir
		end
		if now < state.endsAt then
			return state
		end
		if state.phase == "Transition" then
			local nextArena = if state.wave > 0 then math.min(state.arena + 1, #Config.Arena.Order) else 1
			return moved(phase(state, "Reveal", state.wave, now + c.RevealDuration), nextArena)
		elseif state.phase == "Reveal" then
			if state.wave > 0 then
				return phase(state, "Intro", state.wave + 1, now + c.IntroDuration) -- la Coupe continue
			end
			return phase(state, "Starting", 0, now + c.StartingDuration)
		end
		-- Fin de Coupe : on recommence dans la 1re arène.
		if state.arena == 1 then
			return phase(state, "Starting", 0, now + c.StartingDuration)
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
	-- Fin de la pause : arène suivante toutes les WavesPerArena vagues, sinon vague suivante.
	if state.wave % c.WavesPerArena == 0 and state.arena < #Config.Arena.Order then
		return phase(state, "Transition", state.wave, now + c.TransitionDuration)
	end
	return phase(state, "Intro", state.wave + 1, now + c.IntroDuration)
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
