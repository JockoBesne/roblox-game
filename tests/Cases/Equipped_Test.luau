-- Tests de Shared.Util.Equipped : lecture de l'attribut Equipped (cosmétiques affichés en jeu).
return function(t)
	local Equipped = require(game:GetService("ReplicatedStorage").Shared.Util.Equipped)
	local expect = t.expect

	t.test("objets équipés du catalogue, dans leur catégorie", function()
		expect.deepEqual(
			Equipped.decode('{"Trails":"InkStroke","Auras":"SpiritGlow","Emotes":"Clap"}'),
			{ Trails = "InkStroke", Auras = "SpiritGlow", Emotes = "Clap" }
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
end
