--!strict
-- Comptes testeurs du jeu publié : tout le jeu est ouvert à chaque connexion (PlayerDataRules.unlockAll). En mode joueur,
-- leurs parties entrent dans les classements mondiaux comme celles des autres, avec les avantages de leur niveau : 150 au
-- départ, puis il monte normalement ou se choisit dans le menu admin (demande de Paul, 01/01/2027). En mode admin : 500.
-- Leurs anciens records, faits avec le niveau 500 offert, ne sont pas envoyés aux classements (Leaderboards).
-- Ce sont aussi les seuls admins : menu et pouvoirs en jeu (Systems/Admin). N'ajouter personne sans l'accord de Paul.
-- Par UserId, donné par Roblox : un joueur ne peut pas se faire passer pour un autre. Côté serveur, invisible des joueurs.
local Testers: { [number]: true } = {
	[10707637734] = true, -- Paul (JockoBesne)
	[10707676904] = true, -- Gwendal (gwendalheliez-tech)
	[12150519682] = true, -- BBCypher (BBcypher2)
}

return Testers
