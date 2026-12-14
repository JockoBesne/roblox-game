--!strict
-- Contenu de la sauvegarde d'un joueur (GAME.md, section 8) et règles pures qui la modifient.
-- Ajouter un champ = l'ajouter à template() : ProfileStore le complète dans les anciennes sauvegardes (Reconcile).
-- Jamais de renommage ni de suppression d'un champ sans migration.

local Catalog = require(game:GetService("ReplicatedStorage").Shared.Catalog)

local PlayerDataRules = {}

export type Data = {
	Coins: number, -- porte-monnaie (les pièces de la manche en cours sont l'attribut Coins du Player)
	RoundsPlayed: number, -- manches jouées jusqu'au bout, même éliminé
	Wins: number, -- arènes vaincues
	BestWave: number, -- meilleure vague atteinte
	BestArena: number, -- arènes atteintes, 0 à #Config.Arena.Order (portails du hub, #157)
	Owned: { [string]: boolean }, -- objets du catalogue possédés (id → true), boutique #158
	Equipped: { [string]: string }, -- objet équipé par catégorie (catégorie → id)
}

function PlayerDataRules.template(): Data
	return { Coins = 0, RoundsPlayed = 0, Wins = 0, BestWave = 0, BestArena = 0, Owned = {}, Equipped = {} }
end

-- Sauvegarde abîmée (champ du mauvais type) : le champ repart de sa valeur de départ plutôt que de tout bloquer.
function PlayerDataRules.sanitize(data: Data)
	local raw = data :: any
	for key, value in PlayerDataRules.template() :: any do
		if typeof(raw[key]) ~= typeof(value) or raw[key] ~= raw[key] then
			raw[key] = value
		end
	end
	-- Tables : seulement des clés et valeurs du bon type.
	for id, owned in raw.Owned do
		if typeof(id) ~= "string" or owned ~= true then
			raw.Owned[id] = nil
		end
	end
	-- Équipé : un objet du catalogue, de cette catégorie, possédé (un id retiré du catalogue est déséquipé,
	-- mais reste dans Owned : on ne reprend jamais un achat).
	for category, id in raw.Equipped do
		local entry = if typeof(id) == "string" then Catalog.byId[id] else nil
		if not entry or entry.category ~= category or not raw.Owned[id] then
			raw.Equipped[category] = nil
		end
	end
end

-- Pièces gagnées : seulement un entier positif (jamais de retrait par cette voie).
function PlayerDataRules.addCoins(data: Data, amount: number)
	if amount == amount and amount > 0 and amount < math.huge then
		data.Coins += math.floor(amount)
	end
end

-- Arène n° `arena` atteinte (rang dans Config.Arena.Order) : on garde la plus loin.
function PlayerDataRules.recordArena(data: Data, arena: number)
	if arena == arena and arena >= 1 and arena < math.huge then
		data.BestArena = math.max(data.BestArena, math.floor(arena))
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
