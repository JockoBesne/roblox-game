--!strict
-- Niveau du joueur d'après son XP totale (GAME.md, section 7), de 1 à Config.Level.Max. Serveur et client.
-- Courbe : passer du niveau 1 au 2 coûte First XP, puis Step XP de plus à chaque niveau (5 000, 5 500, 6 000…). Elle
-- monte en ligne droite, jamais en doublant : le dernier niveau (499 → 500) coûte 254 000 XP, une à deux belles Coupes.

local Config = require(game:GetService("ReplicatedStorage").Shared.Config)

local Level = {}

-- XP totale pour atteindre ce niveau.
function Level.xpAt(level: number): number
	local n = level - 1
	return n * Config.Level.First + Config.Level.Step * n * (n - 1) / 2
end

-- Niveau atteint avec cette XP (1 au départ, Config.Level.Max au plus).
function Level.of(xp: number): number
	if xp ~= xp or xp <= 0 then
		return 1
	end
	-- xpAt inversée : (Step / 2) n² + b n = xp, avec n = niveau − 1.
	local step = Config.Level.Step
	local b = Config.Level.First - step / 2
	local level = math.min(math.floor((math.sqrt(b * b + 2 * step * xp) - b) / step) + 1, Config.Level.Max)
	-- Arrondi de la racine pile sur un seuil.
	if level < Config.Level.Max and xp >= Level.xpAt(level + 1) then
		level += 1
	elseif xp < Level.xpAt(level) then
		level -= 1
	end
	return level
end

-- Ajoute de l'XP à la sauvegarde, et les paquets de pièces des niveaux franchis (Config.Level.Coins). Seule façon de
-- donner de l'XP : un niveau ne se franchit qu'une fois, donc son paquet aussi. Renvoie les pièces des paquets.
function Level.gain(data: { XP: number, Coins: number }, xp: number): number
	local pack = Config.Level.Coins
	local before = Level.of(data.XP)
	data.XP += xp
	local coins = 0
	for n = before // pack.Every + 1, Level.of(data.XP) // pack.Every do
		coins += math.min(pack.First + pack.Step * (n - 1), pack.Max)
	end
	data.Coins += coins
	return coins
end

-- Avancée dans le niveau en cours, de 0 à 1 (1 au niveau maximum).
function Level.progress(xp: number): number
	local level = Level.of(xp)
	if level >= Config.Level.Max then
		return 1
	end
	local from = Level.xpAt(level)
	return math.clamp((xp - from) / (Level.xpAt(level + 1) - from), 0, 1)
end

-- Rang visuel de la bordure (Controllers/XPBar) : un tous les 10 niveaux jusqu'à 100, puis un tous les 50.
-- 0 (niveaux 1 à 9), 1 (10)… 10 (100), 11 (150)… 18 (500).
function Level.rank(level: number): number
	return if level < 100 then level // 10 else 10 + (level - 100) // 50
end

-- Premier niveau de chaque bordure : 1, 10, 20… 100, 150… 500.
Level.borders = { 1 }
for level = 2, Config.Level.Max do
	if Level.rank(level) > Level.rank(level - 1) then
		table.insert(Level.borders, level)
	end
end

-- Vrai si un joueur de ce niveau peut porter la bordure `border` (0 = celle de son niveau, sinon l'un de Level.borders).
function Level.canWear(border: unknown, level: number): boolean
	return border == 0 or (typeof(border) == "number" and border <= level and table.find(Level.borders, border) ~= nil)
end

-- Niveau dont on montre la bordure : celle que le joueur a choisie (attributs CardBorder, BarBorder, AvatarBorder), sinon la sienne.
function Level.border(choice: unknown, level: number): number
	return if typeof(choice) == "number" and choice ~= 0 and Level.canWear(choice, level) then choice else level
end

-- Petite amélioration du personnage : 0 au niveau 1, Config.Level.MaxBoost (0,15 = +15 %) au niveau maximum.
function Level.boost(level: number): number
	return Config.Level.MaxBoost * math.clamp((level - 1) / (Config.Level.Max - 1), 0, 1)
end

-- Points de combo en plus à chaque esquive : 0 avant le niveau 100, 4 au niveau 403, Level.maxCombo (5) au niveau 500.
function Level.combo(level: number): number
	return math.clamp(level, 0, Config.Level.Max) // Config.Level.ComboEvery
end

Level.maxCombo = Level.combo(Config.Level.Max)

return Level
