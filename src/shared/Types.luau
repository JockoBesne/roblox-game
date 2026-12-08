--!strict
-- Contenu des messages et de l'état partagé entre serveur et clients.
-- Les heures (`endsAt`, `firedAt`) sont en temps serveur : workspace:GetServerTimeNow().

export type Phase = "Lobby" | "Starting" | "Wave" | "Pause" | "End"
export type BallKind = "Normal" | "Rolling"

-- État durable : des attributs écrits par le serveur seul, qui arrivent d'eux-mêmes chez tous les joueurs,
-- y compris ceux qui rejoignent en cours de manche. Côté client : GetAttribute + GetAttributeChangedSignal.
--   Manche, sur ReplicatedStorage : Phase (Phase), Wave (number), EndsAt (number)
--   Joueur, sur chaque Player :      Lives (number), MaxLives (number), Coins (number), Alive (boolean)

-- Événements ponctuels, serveur → clients (voir Remotes.luau)
export type BallFired = {
	id: number,
	kind: BallKind,
	origin: Vector3,
	direction: Vector3, -- vecteur unitaire
	speed: number, -- studs par seconde
	firedAt: number,
}
export type BonusOffer = { ids: { string }, endsAt: number }

-- Clients → serveur : arguments simples, jamais de table (plus facile à valider).
-- Dash(direction: Vector3)  -- valider avec Check.direction
-- ChooseBonus(id: string)   -- valider avec Check.string, puis vérifier que l'id fait partie de l'offre du joueur

return {}
