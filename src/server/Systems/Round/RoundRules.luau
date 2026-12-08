--!strict
-- Règles du déroulé d'une manche, sans rien toucher au jeu : un état + l'heure + le nombre de joueurs
-- donnent l'état suivant. Testé dans tests/Cases/RoundRules_Test.luau.
--
-- Lobby (15 s dès qu'il y a 1 joueur) → Starting (3 s) → Intro de la vague N (2 s) → Wave (30 s) → Pause (10 s)
-- → Intro N+1 → … → End (8 s) → Lobby.
-- Fin de manche : plus aucun joueur vivant, ou vague finale survécue.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)

-- won : vrai seulement en End après la vague finale survécue (« Arène vaincue ! »).
export type State = { phase: Types.Phase, wave: number, endsAt: number, won: boolean }
export type Counts = { players: number, alive: number }

local WAITING = math.huge -- endsAt d'une salle d'attente sans joueur : pas de compte à rebours

local RoundRules = {}

-- États gelés : un autre système qui lit Round.getState() ne peut pas les modifier par erreur.
local function phase(name: Types.Phase, wave: number, endsAt: number, won: boolean?): State
	return table.freeze({ phase = name, wave = wave, endsAt = endsAt, won = won == true })
end

-- Salle d'attente vide, en attente du premier joueur.
function RoundRules.initial(): State
	return phase("Lobby", 0, WAITING)
end

-- Renvoie l'état suivant, ou `state` lui-même s'il ne change pas.
function RoundRules.step(state: State, now: number, counts: Counts): State
	local c = Config.Round

	if state.phase == "Lobby" then
		if counts.players == 0 then
			return if state.endsAt == WAITING then state else RoundRules.initial()
		end
		if state.endsAt == WAITING then
			return phase("Lobby", 0, now + c.LobbyDuration)
		end
		return if now >= state.endsAt then phase("Starting", 0, now + c.StartingDuration) else state
	end

	if state.phase == "End" then
		return if now >= state.endsAt then RoundRules.initial() else state
	end

	-- Manche en cours
	if counts.alive == 0 then
		return phase("End", state.wave, now + c.EndDuration)
	end
	if now < state.endsAt then
		return state
	end
	if state.phase == "Starting" then
		return phase("Intro", 1, now + c.IntroDuration)
	elseif state.phase == "Intro" then
		return phase("Wave", state.wave, now + c.WaveDuration)
	elseif state.phase == "Wave" then
		if state.wave >= c.FinalWave then
			return phase("End", state.wave, now + c.EndDuration, true)
		end
		return phase("Pause", state.wave, now + c.PauseDuration)
	end
	return phase("Intro", state.wave + 1, now + c.IntroDuration) -- fin de la pause
end

-- Vrai pendant une manche (des joueurs sont dans l'arène).
function RoundRules.isRunning(name: Types.Phase): boolean
	return name ~= "Lobby" and name ~= "End"
end

return RoundRules
