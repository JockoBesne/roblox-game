-- Tests de Shared.Util.JumpMath : temps en l'air du double saut (salto calé sur la réception).
return function(t)
	local JumpMath = require(game:GetService("ReplicatedStorage").Shared.Util.JumpMath)
	local expect = t.expect

	t.test("bond depuis le sol : montée + descente symétriques", function()
		-- 2 × racine(2h/g) : 8,5 studs avec la gravité de Roblox (196,2) ≈ 0,589 s
		expect.near(JumpMath.airtime(196.2, 8.5, 0), 2 * math.sqrt(2 * 8.5 / 196.2))
	end)

	t.test("bond lancé en l'air : plus long qu'au sol", function()
		-- 3 studs au-dessus du sol : la descente part de 11,5 studs
		local expected = math.sqrt(2 * 8.5 / 196.2) + math.sqrt(2 * 11.5 / 196.2)
		expect.near(JumpMath.airtime(196.2, 8.5, 3), expected)
		expect.truthy(JumpMath.airtime(196.2, 8.5, 3) > JumpMath.airtime(196.2, 8.5, 0))
	end)

	t.test("hauteur au-dessus du sol négative ou NaN : comme au sol", function()
		local ground = JumpMath.airtime(196.2, 8.5, 0)
		expect.near(JumpMath.airtime(196.2, 8.5, -2), ground)
		expect.near(JumpMath.airtime(196.2, 8.5, 0 / 0), ground)
	end)

	t.test("gravité ou hauteur invalide : 0", function()
		expect.equal(JumpMath.airtime(0, 8.5, 0), 0)
		expect.equal(JumpMath.airtime(-196.2, 8.5, 0), 0)
		expect.equal(JumpMath.airtime(196.2, -1, 0), 0)
		expect.equal(JumpMath.airtime(0 / 0, 8.5, 0), 0)
		expect.equal(JumpMath.airtime(math.huge, 8.5, 0), 0)
	end)
end
