--!strict
-- Tests de Server.Systems.Dash.DashRules : recharge du dash.
return function(t)
	local DashRules = require(game:GetService("ServerScriptService").Server.Systems.Dash.DashRules)
	local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
	local expect = t.expect
	local cooldown = Config.Dash.Cooldown

	t.test("premier dash : toujours accepté", function()
		expect.truthy(DashRules.allowed(-math.huge, 0, cooldown))
	end)

	t.test("dash avant la fin de la recharge : refusé", function()
		expect.falsy(DashRules.allowed(10, 10 + cooldown / 2, cooldown))
	end)

	t.test("dash un peu en avance (délai réseau) : accepté", function()
		expect.truthy(DashRules.allowed(10, 10 + cooldown - Config.Dash.Tolerance / 2, cooldown))
	end)

	t.test("recharge raccourcie par un bonus", function()
		expect.truthy(DashRules.allowed(10, 12.5, 2.5))
		expect.falsy(DashRules.allowed(10, 12.5, 3))
	end)
end
