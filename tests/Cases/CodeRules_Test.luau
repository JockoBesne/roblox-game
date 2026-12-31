-- Tests de Server.Systems.Codes.CodeRules.
return function(t)
	local Systems = game:GetService("ServerScriptService").Server.Systems
	local CodeRules = require(Systems.Codes.CodeRules)
	local PlayerDataRules = require(Systems.PlayerData.PlayerDataRules)
	local expect = t.expect

	t.test("un code : payé une seule fois, inconnu = rien, montant borné", function()
		local data = PlayerDataRules.template()
		local before = data.Coins
		expect.equal(CodeRules.normalize("  bien venue "), "BIENVENUE")
		expect.equal(CodeRules.redeem(data, "X", nil), "Unknown")
		expect.equal(CodeRules.redeem(data, "X", 0), "Unknown")
		expect.equal(CodeRules.redeem(data, "BIENVENUE", 500), "Ok")
		expect.equal(CodeRules.redeem(data, "BIENVENUE", 500), "Used")
		expect.equal(data.Coins, before + 500)
		local _, gain = CodeRules.redeem(data, "GROS", 1e9)
		expect.equal(gain, 100000)
	end)
end
