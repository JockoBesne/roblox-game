--!strict
-- Comptes testeurs du jeu publié : tout le jeu est ouvert à chaque connexion (PlayerDataRules.unlockAll). En mode joueur,
-- leurs parties entrent dans les classements mondiaux comme celles des autres. Le niveau maximum, offert, leur donne ses
-- points de combo (demande de Paul, 31/12/2026) mais pas ses 15 % de vitesse, saut et dash (Systems/Bonuses), et leurs
-- anciens records n'y sont pas envoyés (Leaderboards).
-- Ce sont aussi les seuls admins : menu et pouvoirs en jeu (Systems/Admin). N'ajouter personne sans l'accord de Paul.
-- Par UserId, donné par Roblox : un joueur ne peut pas se faire passer pour un autre. Côté serveur, invisible des joueurs.
local Testers: { [number]: true } = {
	[10707637734] = true, -- Paul (JockoBesne)
	[10707676904] = true, -- Gwendal (gwendalheliez-tech)
	[12150519682] = true, -- BBCypher (BBcypher2)
}

return Testers
