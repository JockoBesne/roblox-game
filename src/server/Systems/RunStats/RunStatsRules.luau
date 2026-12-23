--!strict
-- Statistiques d'une Coupe pour un joueur (récap de fin, #récap complet) : règles pures, sans le jeu.
-- Les noms des champs sont ceux de la sauvegarde (PlayerDataRules.Run.Stats) et du JSON lu par le client
-- (Controllers/RunSummary) : jamais de renommage sans migration.

export type Counts = {
	Time: number, -- durée en secondes, du début de la 1re vague à l'élimination ou à la fin (pauses comprises)
	BestCombo: number, -- plus grand combo atteint
	Grazes: number, -- esquives (frôlements comptés par Systems/Combo)
	Figures: number, -- figures validées (une esquive pendant la figure, Systems/Score)
	Dashes: number,
	Jumps: number, -- envols vus par le serveur (le double saut ne se distingue pas : il n'est pas compté à part)
	Hits: number, -- touches encaissées (bouclier compris)
	Cards: number, -- cartes bonus prises
}

local RunStatsRules = {}

local MAX = 1e9 -- au-delà, c'est forcément une erreur

function RunStatsRules.empty(): Counts
	return { Time = 0, BestCombo = 0, Grazes = 0, Figures = 0, Dashes = 0, Jumps = 0, Hits = 0, Cards = 0 }
end

-- Compteurs lus d'une source douteuse (vieille sauvegarde, JSON) : chaque champ entier, fini, positif ou nul,
-- sinon 0. Les clés inconnues sont jetées.
function RunStatsRules.clean(raw: any): Counts
	local counts = RunStatsRules.empty()
	if typeof(raw) ~= "table" then
		return counts
	end
	for key in counts :: any do
		local value = raw[key]
		if typeof(value) == "number" and value == value and value >= 0 and value <= MAX then
			(counts :: any)[key] = math.floor(value)
		end
	end
	return counts
end

-- Une esquive : une de plus, et le meilleur combo gardé.
function RunStatsRules.graze(counts: Counts, combo: number)
	counts.Grazes += 1
	if combo == combo and combo <= MAX then
		counts.BestCombo = math.max(counts.BestCombo, math.floor(combo))
	end
end

-- Ajoute une Coupe finie aux totaux de carrière (sauvegarde, PlayerDataRules.Totals) ; le meilleur combo est un record.
function RunStatsRules.addTo(totals: Counts, cup: Counts)
	local all = totals :: any
	for key, value in cup :: any do
		all[key] = if key == "BestCombo" then math.max(all[key], value) else math.min(all[key] + value, MAX)
	end
end

return RunStatsRules
