--!strict
-- Dessins des cartes bonus (images Roblox), par id de BonusData. Utilisé par Controllers/BonusCards et le HUD
-- (case Joker).
-- Dessins des cartes (visuel « cartes-bonus-illustrees.pdf », PNG 600×400 à bords adoucis), par id de bonus.
-- Publiés par Paul : les anciens, sur le compte personnel du graphiste, ne s'affichaient pas dans la place du groupe.
-- Les cartes pas encore codées (#65 et idées) ont déjà leur dessin : il servira quand elles arriveront.
local CardArt: { [string]: string } = {
	LightFeet = "rbxassetid://80489939590180",
	FastDash = "rbxassetid://94890605402591",
	PiggyBank = "rbxassetid://135732074531644",
	Reflexes = "rbxassetid://108169229089877",
	LongBreath = "rbxassetid://74194600753446",
	Grazer = "rbxassetid://114290958735532",
	ExtraLife = "rbxassetid://82165272390508",
	BubbleShield = "rbxassetid://135024328343767",
	Lynx = "rbxassetid://111606376661180",
	Ghost = "rbxassetid://90075369301563",
	Phoenix = "rbxassetid://126598106476362",
	ArenaKing = "rbxassetid://126654251945668",
	-- Prévues (#65)
	LongDash = "rbxassetid://114287691541072",
	Spring = "rbxassetid://140639938714984",
	DoubleDash = "rbxassetid://120664048098423",
	Recovery = "rbxassetid://97189220588471",
	EternalShield = "rbxassetid://92183844455860",
	-- Cartes de #227
	Clover = "rbxassetid://132473984182227",
	Flawless = "rbxassetid://76276431961800",
	SafetyNet = "rbxassetid://99325840769332",
	Artist = "rbxassetid://132472480638626",
	AuraBubble = "rbxassetid://131156427000453",
	AuraStorm = "rbxassetid://99028067485078",
	Adrenaline = "rbxassetid://71104711116315",
	StyleMagnet = "rbxassetid://89595930518782",
	Momentum = "rbxassetid://115890842857560",
	Pact = "rbxassetid://106525416946939",
	Shockwave = "rbxassetid://88124942777802",
	-- Idées à valider
	Gravity = "rbxassetid://116707705334050",
	Decoy = "rbxassetid://76337584264797",
	BlackHole = "rbxassetid://93854323175402",
}

return CardArt
