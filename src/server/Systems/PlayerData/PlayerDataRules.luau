--!strict
-- Contenu de la sauvegarde d'un joueur (GAME.md, section 8) et règles pures qui la modifient.
-- Ajouter un champ = l'ajouter à template() : ProfileStore le complète dans les anciennes sauvegardes (Reconcile).
-- Jamais de renommage ni de suppression d'un champ sans migration.

local PlayerDataRules = {}

export type Data = {
	Coins: number, -- porte-monnaie (les pièces de la manche en cours sont l'attribut Coins du Player)
	RoundsPlayed: number, -- manches jouées jusqu'au bout, même éliminé
	Wins: number, -- arènes vaincues
	BestWave: number, -- meilleure vague atteinte
}

function PlayerDataRules.template(): Data
	return { Coins = 0, RoundsPlayed = 0, Wins = 0, BestWave = 0 }
end

-- Sauvegarde abîmée (champ du mauvais type) : le champ repart de sa valeur de départ plutôt que de tout bloquer.
function PlayerDataRules.sanitize(data: Data)
	local raw = data :: any
	for key, value in PlayerDataRules.template() :: any do
		if typeof(raw[key]) ~= typeof(value) or raw[key] ~= raw[key] then
			raw[key] = value
		end
	end
end

-- Pièces gagnées : seulement un entier positif (jamais de retrait par cette voie).
function PlayerDataRules.addCoins(data: Data, amount: number)
	if amount == amount and amount > 0 and amount < math.huge then
		data.Coins += math.floor(amount)
	end
end

-- Fin de manche pour un joueur qui l'a jouée jusqu'au bout.
function PlayerDataRules.recordRound(data: Data, waveReached: number, won: boolean)
	data.RoundsPlayed += 1
	data.BestWave = math.max(data.BestWave, waveReached)
	if won then
		data.Wins += 1
	end
end

return PlayerDataRules
