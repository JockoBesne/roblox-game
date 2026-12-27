-- Tests de Shared.Util.Equipped : lecture de l'attribut Equipped (cosmétiques affichés en jeu).
return function(t)
	local Equipped = require(game:GetService("ReplicatedStorage").Shared.Util.Equipped)
	local expect = t.expect

	t.test("objets équipés du catalogue, dans leur catégorie", function()
		expect.deepEqual(
			Equipped.decode('{"Trails":"InkStroke","Figures":"Shinobi","Emotes":"Clap"}'),
			{ Trails = "InkStroke", Figures = "Shinobi", Emotes = "Clap" }
		)
	end)

	t.test("rien d'équipé : vide", function()
		expect.deepEqual(Equipped.decode("[]"), {})
		expect.deepEqual(Equipped.decode("{}"), {})
		expect.deepEqual(Equipped.decode(nil), {})
	end)

	t.test("id inconnu, mauvaise catégorie ou valeur abîmée : ignorés, sans erreur", function()
		expect.deepEqual(Equipped.decode('{"Trails":"Inconnu","Auras":"InkStroke","Figures":3}'), {})
		expect.deepEqual(Equipped.decode('{"Trails":"Static","Auras":"Static"}'), { Trails = "Static" })
		expect.deepEqual(Equipped.decode("pas du json"), {})
		expect.deepEqual(Equipped.decode('"InkStroke"'), {})
		expect.deepEqual(Equipped.decode(42), {})
	end)

	t.test("emplacements d'emotes : lus comme des emotes, clé inconnue ignorée", function()
		expect.deepEqual(
			Equipped.decode('{"Emotes2":"Clap","Emotes5":"PeaceSign","Emotes3":"Static","Emotes6":"Clap"}'),
			{ Emotes2 = "Clap", Emotes5 = "PeaceSign" }
		)
		expect.equal(Equipped.keyOf({ Trails = "Static", Emotes2 = "Clap" }, "Clap"), "Emotes2")
		expect.equal(Equipped.keyOf({ Trails = "Static" }, "Clap"), nil)
	end)

	t.test("roue : emotes dans l'ordre des emplacements, puis celle de l'aura", function()
		expect.deepEqual(
			Equipped.wheel({ Emotes4 = "Facepalm", Emotes = "Clap", Auras = "KingsAura" }),
			{ "Clap", "Facepalm", "KingsAura" }
		)
		expect.deepEqual(Equipped.wheel({ Auras = "Wildfire" }), {}) -- une aura sans emote
		expect.deepEqual(Equipped.wheel({}), {})
	end)

	t.test("roue : part visée, la 1re en haut puis dans le sens des aiguilles d'une montre", function()
		expect.equal(Equipped.sector(0, -10, 4), 1)
		expect.equal(Equipped.sector(10, 0, 4), 2)
		expect.equal(Equipped.sector(0, 10, 4), 3)
		expect.equal(Equipped.sector(-10, 0, 4), 4)
		expect.equal(Equipped.sector(-1, -10, 5), 1) -- juste à gauche du haut : encore la 1re
		expect.equal(Equipped.sector(3, 7, 1), 1)
	end)
end
