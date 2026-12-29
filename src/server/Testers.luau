--!strict
-- Comptes testeurs du jeu publié : tout le jeu est ouvert à chaque connexion (PlayerDataRules.unlockAll) et leurs parties
-- n'entrent pas dans les classements mondiaux (Leaderboards), car le niveau maximum donne des bonus de score.
-- Ce sont aussi les seuls admins : menu et pouvoirs en jeu (Systems/Admin). N'ajouter personne sans l'accord de Paul.
-- Par UserId, donné par Roblox : un joueur ne peut pas se faire passer pour un autre. Côté serveur, invisible des joueurs.
local Testers: { [number]: true } = {
	[10707637734] = true, -- Paul (JockoBesne)
	[10707676904] = true, -- Gwendal (gwendalheliez-tech)
	[12150519682] = true, -- BBCypher (BBcypher2)
}

return Testers
