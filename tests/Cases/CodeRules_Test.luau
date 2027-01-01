-- Tests de Server.Systems.Codes.CodeRules.
return function(t)
	local Systems = game:GetService("ServerScriptService").Server.Systems
	local Catalog = require(game:GetService("ReplicatedStorage").Shared.Catalog)
	local CodeRules = require(Systems.Codes.CodeRules)
	local PlayerDataRules = require(Systems.PlayerData.PlayerDataRules)
	local expect = t.expect

	t.test("un code : payé une seule fois, inconnu = rien, montant borné", function()
		local data = PlayerDataRules.template()
		local before = data.Coins
		expect.equal(CodeRules.normalize("  bien venue "), "BIENVENUE")
		expect.equal(CodeRules.redeem(data, "X", nil), "Unknown")
		expect.equal(CodeRules.prize(0, nil), nil)
		expect.equal(CodeRules.redeem(data, "BIENVENUE", CodeRules.prize(500, nil)), "Ok")
		expect.equal(CodeRules.redeem(data, "BIENVENUE", CodeRules.prize(500, nil)), "Used")
		expect.equal(data.Coins, before + 500)
		expect.equal((CodeRules.prize(1e9, nil) :: any).coins, 100000)
	end)

	t.test("cosmétique : donné une fois ; déjà possédé, le code n'est pas consommé", function()
		local data = PlayerDataRules.template()
		local prize = CodeRules.prize("FrostAura", nil)
		expect.equal(CodeRules.redeem(data, "AURA", prize), "Ok")
		expect.equal(data.Owned.FrostAura, true)
		expect.equal(CodeRules.redeem(data, "AURA", prize), "Used")
		expect.equal(CodeRules.redeem(data, "AUTRE", prize), "Owned")
		expect.equal(data.Codes.AUTRE, nil)
	end)

	t.test("places : un seul joueur pour un objet, tous pour des pièces, sinon Uses ; mal rempli = rien", function()
		expect.equal((CodeRules.prize("FrostAura", nil) :: any).uses, 1)
		expect.equal((CodeRules.prize("FrostAura", 0) :: any).uses, nil)
		expect.equal((CodeRules.prize("FrostAura", 20) :: any).uses, 20)
		expect.equal((CodeRules.prize(500, nil) :: any).uses, nil)
		expect.equal((CodeRules.prize(500, 3) :: any).uses, 3)
		for _, uses in { -1, 1.5, 0 / 0, "1" } do
			expect.equal(CodeRules.prize("FrostAura", uses), nil)
		end
		expect.equal(CodeRules.prize("PasUnObjet", nil), nil)
		expect.equal(CodeRules.prize(Catalog.gift, nil), nil) -- réservée à une seule joueuse
	end)

	t.test("code limité : refusé quand il est plein, sauf à qui l'a déjà pris", function()
		local list = CodeRules.claim({}, 1, 1) :: { number }
		expect.equal(#list, 1)
		expect.equal(CodeRules.claim(list, 2, 1), nil)
		expect.equal(#(CodeRules.claim(list, 1, 1) :: any), 1)
		expect.equal(#(CodeRules.claim(list, 2, 2) :: any), 2)
	end)
end
