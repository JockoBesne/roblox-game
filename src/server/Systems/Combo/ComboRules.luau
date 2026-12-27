--!strict
-- Règles pures des combos et des frôlements (GAME.md, sections 5 et 7). Testé dans tests/Cases/ComboRules_Test.luau.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Level = require(ReplicatedStorage.Shared.Util.Level)

local ComboRules = {}

-- Points de combo d'une esquive : 1, ou TrickPoints en figure (ArtistPoints avec Artiste), plus le bonus du niveau.
function ComboRules.points(trick: boolean, artist: boolean, level: number): number
	local base = if not trick then 1 elseif artist then Config.Combo.ArtistPoints else Config.Combo.TrickPoints
	return base + Level.combo(level)
end

-- Secondes pendant lesquelles le combo tient sans nouvelle figure (bonus Souffle long : +2 s par carte).
function ComboRules.duration(longBreath: number): number
	return Config.Combo.Time + Config.Combo.LongBreathTime * longBreath
end

-- Combo qui reste après une touche : rien, ou la moitié (arrondie en dessous) avec Filet de sécurité.
function ComboRules.afterHit(combo: number, safetyNet: boolean): number
	return if safetyNet then combo // 2 else 0
end

-- Pièces d'un palier de combo atteint, sans dépasser le plafond de la manche (`paid` = déjà versé).
function ComboRules.milestoneCoins(previous: number, combo: number, paid: number): number
	-- Paliers franchis entre `previous` (exclu) et `combo` (inclus) : une esquive en figure ajoute 2 d'un coup.
	local coins = 0
	for milestone, reward in Config.Combo.Milestones do
		if milestone > previous and milestone <= combo then
			coins += reward
		end
	end
	return math.max(0, math.min(coins, Config.Combo.MilestoneCap - paid))
end

-- Pièces d'un frôlement avec `cards` cartes Frôleur (1 par carte), sans dépasser le plafond de la manche.
function ComboRules.grazeCoins(cards: number, paid: number): number
	return math.max(0, math.min(cards, Config.Combo.GrazeCap - paid))
end

return ComboRules
