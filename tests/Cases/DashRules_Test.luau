--!strict
-- Tests de Server.Systems.Dash.DashRules : recharge et charges du dash.
return function(t)
	local DashRules = require(game:GetService("ServerScriptService").Server.Systems.Dash.DashRules)
	local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
	local expect = t.expect
	local cooldown = Config.Dash.Cooldown

	t.test("premier dash : toujours accepté", function()
		expect.truthy(DashRules.allowed({}, 0, cooldown, 1))
	end)

	t.test("dash avant la fin de la recharge : refusé", function()
		expect.falsy(DashRules.allowed({ 10 }, 10 + cooldown / 2, cooldown, 1))
	end)

	t.test("dash un peu en avance (délai réseau) : accepté", function()
		expect.truthy(DashRules.allowed({ 10 }, 10 + cooldown - Config.Dash.Tolerance / 2, cooldown, 1))
	end)

	t.test("recharge raccourcie par un bonus", function()
		expect.truthy(DashRules.allowed({ 10 }, 12.5, 2.5, 1))
		expect.falsy(DashRules.allowed({ 10 }, 12.5, 3, 1))
	end)

	t.test("Double dash : 2e dash tout de suite, 3e seulement après la recharge du 1er", function()
		expect.truthy(DashRules.allowed({ 10 }, 10.5, cooldown, 2)) -- 2e dash
		expect.falsy(DashRules.allowed({ 10.5, 10 }, 11, cooldown, 2)) -- 3e : plus de charge
		expect.truthy(DashRules.allowed({ 10.5, 10 }, 10 + cooldown, cooldown, 2)) -- le 1er est rechargé
	end)

	t.test("prochain dash possible : tout de suite s'il reste une charge", function()
		expect.equal(DashRules.readyAt({ 10 }, cooldown, 2), -math.huge)
		expect.equal(DashRules.readyAt({ 10.5, 10 }, cooldown, 2), 10 + cooldown)
		expect.equal(DashRules.readyAt({ 10 }, cooldown, 1), 10 + cooldown)
	end)
end
