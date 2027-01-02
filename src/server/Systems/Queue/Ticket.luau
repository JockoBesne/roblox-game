--!strict
-- Ticket de départ commun à TOUS les serveurs du hub (#130) : sans lui, deux joueurs sur deux serveurs de hub
-- différents ne se retrouvaient jamais. Rangé dans une MemoryStore (Systems/Queue) ; ces fonctions ne font que
-- calculer le nouveau ticket, sans attendre (transformations d'UpdateAsync). Testé dans tests/Cases/Ticket_Test.luau.
-- - id : serveur réservé de la partie (TeleportOptions.ReservedServerId) ; chaque hub y envoie ses joueurs.
-- - Le premier arrivé lance le compte à rebours (Config.Queue.Duration) ; plein (Config.Queue.MaxPlayers) = départ
--   dans FREEZE secondes ; ticket parti, plein ou vidé : le suivant en ouvre un neuf.
-- - Gel : plus personne n'entre FREEZE secondes avant le départ, pour que chaque serveur relise le nombre final de
--   joueurs (envoyé à la partie) et pour absorber les petits écarts d'horloge entre serveurs.
-- - prev : le ticket remplacé, pour que les serveurs qui attendent encore son départ continuent de le voir.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)

export type Ticket = { id: string, endsAt: number, count: number, prev: Ticket? }

local Ticket = {}

Ticket.FREEZE = 3 -- secondes ; au moins 2 lectures (Systems/Queue POLL) avant le départ

-- Vrai si on peut encore entrer dans ce ticket.
function Ticket.open(ticket: Ticket?, now: number): boolean
	return ticket ~= nil and now < ticket.endsAt - Ticket.FREEZE and ticket.count < Config.Queue.MaxPlayers
end

-- Un joueur de plus : dans le ticket ouvert, sinon dans un ticket neuf d'identifiant `newId`, qui part au bout de
-- `duration` secondes (Config.Queue.Duration par défaut).
function Ticket.join(old: Ticket?, now: number, newId: string, duration: number?): Ticket
	if old and Ticket.open(old, now) then
		local count = old.count + 1
		local full = count >= Config.Queue.MaxPlayers
		return { id = old.id, endsAt = if full then now + Ticket.FREEZE else old.endsAt, count = count, prev = old.prev }
	end
	-- ponytail: un seul ticket précédent gardé ; il faudrait une liste si deux tickets se remplissaient en FREEZE s
	local prev = if old and now < old.endsAt then { id = old.id, endsAt = old.endsAt, count = old.count } else nil
	return { id = newId, endsAt = now + (duration or Config.Queue.Duration), count = 1, prev = prev }
end

-- Un joueur du ticket `id` quitte la file, même pendant le gel (sinon la partie l'attendrait) ; nil = rien à changer
-- (ticket parti ou remplacé : il reste compté, la partie l'attend au plus Config.Round.LobbyDuration).
function Ticket.leave(old: Ticket?, now: number, id: string): Ticket?
	if not old or old.id ~= id or now >= old.endsAt then
		return nil
	end
	local count = math.max(old.count - 1, 0)
	return { id = id, endsAt = if count == 0 then now else old.endsAt, count = count, prev = old.prev } -- vidé : fermé
end

return Ticket
