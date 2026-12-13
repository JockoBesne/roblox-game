-- Tests de Shared.Util.DashCharge : charges du dash, rechargées l'une après l'autre.
return function(t)
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local DashCharge = require(ReplicatedStorage.Shared.Util.DashCharge)
	local Config = require(ReplicatedStorage.Shared.Config)
	local expect = t.expect
	local CD = 3
	local tol = Config.Dash.Tolerance

	t.test("1 charge : dash, puis attendre la recharge (tolérance réseau comprise)", function()
		local s = { stored = 1, since = 0 }
		expect.truthy(DashCharge.canDash(s, 10, CD, 1))
		s = DashCharge.use(s, 10, CD, 1)
		expect.deepEqual(s, { stored = 0, since = 10 })
		expect.falsy(DashCharge.canDash(s, 10 + CD / 2, CD, 1))
		expect.falsy(DashCharge.canDash(s, 10 + CD - 2 * tol, CD, 1))
		expect.truthy(DashCharge.canDash(s, 10 + CD - tol / 2, CD, 1))
	end)

	t.test("Double dash : 2 dashs d'affilée, puis la 1re charge, puis la 2e, l'une après l'autre", function()
		local s = { stored = 0, since = -100 } -- tout est plein depuis longtemps
		s = DashCharge.use(s, 10, CD, 2)
		expect.equal(s.stored, 1)
		expect.truthy(DashCharge.canDash(s, 10.5, CD, 2))
		s = DashCharge.use(s, 10.5, CD, 2)
		expect.equal(s.stored, 0)
		expect.falsy(DashCharge.canDash(s, 11, CD, 2))
		local stored, fill = DashCharge.progress(s, 10.5 + CD, CD, 2) -- 1re pleine, la 2e commence
		expect.equal(stored, 1)
		expect.equal(fill, 0)
		stored, fill = DashCharge.progress(s, 10.5 + 1.5 * CD, CD, 2)
		expect.equal(stored, 1)
		expect.equal(fill, 0.5)
		stored, fill = DashCharge.progress(s, 10.5 + 2 * CD, CD, 2)
		expect.equal(stored, 2)
		expect.equal(fill, 1)
	end)

	t.test("dash pendant la recharge de la 2e charge : on repart de la recharge de la 1re", function()
		local s = { stored = 1, since = 20 } -- 1 charge, la 2e se recharge depuis 20
		s = DashCharge.use(s, 20 + CD / 2, CD, 2)
		expect.deepEqual(s, { stored = 0, since = 20 + CD / 2 })
		local stored, fill = DashCharge.progress(s, 20 + CD / 2, CD, 2)
		expect.equal(stored, 0)
		expect.equal(fill, 0)
	end)

	t.test("charges abîmées ou retirées : jamais de dash illimité", function()
		expect.equal(DashCharge.limit(1.5), 1)
		expect.equal(DashCharge.limit(0 / 0), 1)
		expect.equal(DashCharge.limit(99), Config.Dash.MaxCharges)
		expect.equal(DashCharge.limit(-3), 1)
		-- bonus perdu (2 → 1) : la charge en trop disparaît
		expect.equal(DashCharge.settle({ stored = 2, since = 0 }, 1, CD, 1).stored, 1)
		expect.equal(DashCharge.nextAt({ stored = 0, since = 5 }, 6, CD, 1), 5 + CD)
		expect.equal(DashCharge.nextAt({ stored = 1, since = 5 }, 6, CD, 1), nil)
	end)
end
