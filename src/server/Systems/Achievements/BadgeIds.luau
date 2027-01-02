--!strict
-- Badge Roblox de chaque succès : id du succès (Shared/Achievements) → id du badge (Creator Dashboard › Badges).
-- Un succès absent d'ici n'a pas de badge. Créer le badge puis ajouter sa ligne suffit : les joueurs qui ont déjà le
-- succès reçoivent le badge à leur prochaine arrivée. 5 badges gratuits par jour, puis 100 Robux chacun.
-- Prévus, dans l'ordre de création (#249) :
--   jour 1 (fait le 02/01/2027) : NPC, LockedIn, FinalBoss, MainCharacter, VampireSlayer
--   jour 2 : IntoTheWoods, CityLights, Gladiator, IntoTheFire, FirstFigure
--   jour 3 : OnFire, AuraFarmer, Combo100, Jackpot, Wins10

local ids: { [string]: number } = {
	NPC = 886478224957926,
	LockedIn = 2600151644945034,
	FinalBoss = 15843948179032,
	MainCharacter = 328762311288546,
	VampireSlayer = 4044566497582343,
}

return ids
