--!strict
-- Liste unique des RemoteEvents du jeu, avec leur sens.
-- Ajouter un remote = une ligne ici + le type de son message dans Types.luau. Seul le chef technique y touche.
-- Ce qui doit toujours être connu (phase de la manche, vies, pièces) passe par des attributs, pas par un remote :
-- voir Types.luau.

export type Name = "BallFired" | "BallPopped" | "BonusOffer" | "Dash" | "ChooseBonus"
export type Direction = "ToClient" | "ToServer"

local directions: { [Name]: Direction } = {
	BallFired = "ToClient", -- une balle part, à tous
	BallPopped = "ToClient", -- une balle a touché un joueur et éclate, à tous (id, position)
	BonusOffer = "ToClient", -- les 3 cartes proposées, au joueur concerné
	Dash = "ToServer", -- le joueur dashe
	ChooseBonus = "ToServer", -- le joueur choisit une carte
}

return directions
