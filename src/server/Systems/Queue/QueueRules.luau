--!strict
-- Règles de la file d'attente du hub (#130), sans rien toucher au jeu. Testé dans tests/Cases/QueueRules_Test.luau.
-- Le premier arrivé lance le compte à rebours (Config.Queue.Duration) ; les suivants ne le relancent pas. Départ à
-- la fin du compte à rebours, ou tout de suite quand la file est pleine (Config.Queue.MaxPlayers). File vidée :
-- plus de compte à rebours.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)

export type State = { members: { any }, endsAt: number? }

local QueueRules = {}

function QueueRules.new(): State
	return { members = {}, endsAt = nil }
end

-- Ajoute `who` ; faux s'il y est déjà ou si la file est pleine.
function QueueRules.join(state: State, who: any, now: number): boolean
	if table.find(state.members, who) or #state.members >= Config.Queue.MaxPlayers then
		return false
	end
	table.insert(state.members, who)
	if not state.endsAt then
		state.endsAt = now + Config.Queue.Duration
	end
	return true
end

-- Retire `who` ; faux s'il n'y était pas.
function QueueRules.leave(state: State, who: any): boolean
	local index = table.find(state.members, who)
	if not index then
		return false
	end
	table.remove(state.members, index)
	if #state.members == 0 then
		state.endsAt = nil
	end
	return true
end

-- Vrai quand le groupe doit partir.
function QueueRules.due(state: State, now: number): boolean
	local count = #state.members
	return count >= Config.Queue.MaxPlayers or (count > 0 and state.endsAt ~= nil and now >= state.endsAt)
end

-- Sort le groupe de la file (qui repart à vide) et le renvoie.
function QueueRules.take(state: State): { any }
	local group = state.members
	state.members = {}
	state.endsAt = nil
	return group
end

return QueueRules
