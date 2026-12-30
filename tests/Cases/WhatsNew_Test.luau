-- Tests de ReplicatedStorage.Shared.WhatsNew : ce qu'on y écrit à chaque mise à jour s'affiche sans erreur.
return function(t)
	local Shared = game:GetService("ReplicatedStorage").Shared
	local Catalog = require(Shared.Catalog)
	local Texts = require(Shared.Texts)
	local WhatsNew = require(Shared.WhatsNew)
	local expect = t.expect

	t.test("objets : au catalogue, en vente contre des pièces, sans doublon", function()
		local seen = {}
		expect.truthy(#WhatsNew.items >= 1 and #WhatsNew.items <= 7)
		for _, id in WhatsNew.items do
			local item = Catalog.byId[id]
			expect.truthy(item and item.price < math.huge and not seen[id])
			seen[id] = true
		end
	end)

	t.test("mises à jour : ids uniques, étiquettes connues, dates lisibles", function()
		local seen = {}
		expect.truthy(#WhatsNew.updates >= 1)
		for _, update in WhatsNew.updates do
			expect.falsy(seen[update.id])
			seen[update.id] = true
			expect.truthy(update.day == nil or DateTime.fromIsoDate(update.day .. "T12:00:00Z"))
			local lines = {}
			for _, line in update.lines do
				expect.truthy(Texts.WhatsNew.Kinds[line.kind] and not lines[line.id])
				lines[line.id] = true
			end
		end
	end)

	t.test("bientôt : trois au plus", function()
		expect.truthy(#WhatsNew.soon <= 3)
	end)
end
