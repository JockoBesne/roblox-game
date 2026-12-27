-- Tests de ReplicatedStorage.Shared.Util.Localization : clés, emplacements des %d/%s et repli sur la source.
return function(t)
	local L = require(game:GetService("ReplicatedStorage").Shared.Util.Localization)
	local expect = t.expect

	t.test("rows : une ligne par texte, clé en chemin, %d et %% en emplacements", function()
		local rows = L.rows({ Wave = "Vague %d", Shop = { Bonus = "+%d %%" }, Streaks = { [5] = "OK" } })
		expect.deepEqual(rows, {
			{ key = "Shop.Bonus", source = "+{1} {2}" },
			{ key = "Streaks.5", source = "OK" },
			{ key = "Wave", source = "Vague {1}" },
		})
	end)

	t.test("apply : remplace par la traduction et garde les %d", function()
		local texts = { Wave = "Wave %d", List = { "A", "B" } }
		L.apply(texts, function(key, args)
			if key == "Wave" then
				return `{args[1]}. Welle`
			end
			return if key == "List.2" then "Zwei" else nil
		end)
		expect.equal(string.format(texts.Wave, 3), "3. Welle")
		expect.deepEqual(texts.List, { "A", "Zwei" })
	end)

	t.test("apply : traduction absente, en erreur ou aux %d cassés : on garde la source", function()
		local texts = { A = "%s got %d", B = "%d%%", C = "Hi", D = "x %d" }
		L.apply(texts, function(key, args)
			if key == "A" then
				return `{args[2]} {args[1]}` -- ordre inversé : string.format planterait
			elseif key == "B" then
				return `{args[1]}{args[2]} 100%` -- % en trop
			elseif key == "C" then
				error("clé inconnue")
			end
			return "" -- D : case vide
		end)
		expect.deepEqual(texts, { A = "%s got %d", B = "%d%%", C = "Hi", D = "x %d" })
	end)

	t.test("pseudo : allonge et garde string.format utilisable", function()
		local long = L.pseudo("long", "Wave %d")
		expect.truthy(#long > #"Wave %d")
		expect.truthy(string.find(string.format(long, 3), "Wave 3", 1, true))
		for _, kind in { "ar", "ja", "th" } do
			expect.truthy(string.find(L.pseudo(kind, "Hi"), "Hi", 1, true))
		end
	end)
end
