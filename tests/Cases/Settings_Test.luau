-- Tests de Shared.Util.Settings : touches permises et nettoyage des réglages (menu Réglages).
return function(t)
	local Settings = require(game:GetService("ReplicatedStorage").Shared.Util.Settings)
	local expect = t.expect

	t.test("réglages valides : deux touches permises et différentes, volume entre 0 et 1", function()
		expect.equal(Settings.valid("LeftShift", "E", 1), true)
		expect.equal(Settings.valid("Q", "R", 0), true)
		expect.equal(Settings.valid("One", "LeftControl", 0.5), true)
	end)

	t.test("touches interdites, en double ou inconnues : refusées", function()
		expect.equal(Settings.valid("W", "E", 1), false) -- déplacement
		expect.equal(Settings.valid("LeftShift", "F", 1), false) -- boutique
		expect.equal(Settings.valid("E", "E", 1), false)
		expect.equal(Settings.valid("Space", "E", 1), false)
		expect.equal(Settings.valid("Nimporte", "E", 1), false)
	end)

	t.test("volume ou types abîmés : refusés", function()
		expect.equal(Settings.valid("LeftShift", "E", 0 / 0), false)
		expect.equal(Settings.valid("LeftShift", "E", 1.5), false)
		expect.equal(Settings.valid("LeftShift", "E", -0.1), false)
		expect.equal(Settings.valid("LeftShift", "E", math.huge), false)
		expect.equal(Settings.valid("LeftShift", "E", "1"), false)
		expect.equal(Settings.valid(1, "E", 1), false)
		expect.equal(Settings.valid(nil, nil, nil), false)
	end)

	t.test("décodage de l'attribut : valeur gardée, sinon les réglages par défaut", function()
		expect.deepEqual(
			Settings.decode('{"Dash":"Q","Figure":"R","Volume":0.3}'),
			{ Dash = "Q", Figure = "R", Volume = 0.3 }
		)
		expect.deepEqual(Settings.decode(nil), Settings.default())
		expect.deepEqual(Settings.decode("pas du json"), Settings.default())
		expect.deepEqual(Settings.decode('{"Dash":"W","Figure":"R","Volume":0.3}'), Settings.default())
		expect.deepEqual(Settings.clean({ Dash = "Q" }), Settings.default())
	end)
end
