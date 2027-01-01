-- Tests de Server.Systems.Movement.MovementRules : budget de distance et position dans l'arène.
return function(t)
	local MovementRules = require(game:GetService("ServerScriptService").Server.Systems.Movement.MovementRules)
	local expect = t.expect

	-- Joue une suite de vérifications de 0,5 s ; renvoie le nombre de refus.
	-- `dashes` : longueur du dash accepté à la vérification i (absent = pas de dash).
	local function run(moves, walkSpeed, dashes)
		local budget, refused = MovementRules.startBudget(), 0
		for i, moved in moves do
			local ok
			ok, budget = MovementRules.step(budget, moved, 0.5, walkSpeed, (dashes or {})[i] or 0)
			if not ok then
				refused += 1
			end
		end
		return refused
	end

	t.test("vitesse : la marche normale passe, longtemps", function()
		expect.equal(run(table.create(40, 8), 16), 0)
	end)

	t.test("vitesse : Pieds légers ×3 passe aussi", function()
		expect.equal(run(table.create(40, 10.4), 20.8), 0)
	end)

	t.test("vitesse : un dash passe seulement si le serveur l'a accepté", function()
		expect.equal(run({ 8, 8, 20, 8 }, 16, { [3] = 12 }), 0)
		expect.equal(run({ 8, 8, 20, 30, 8 }, 16), 1)
	end)

	t.test("vitesse : Dash long ×3 (21 studs) passe, mais pas sans la carte", function()
		-- 10 vérifications de marche : budget au plafond (42), puis un pas de 60 studs pendant le dash.
		local moves = table.create(10, 8)
		table.insert(moves, 60)
		expect.equal(run(moves, 16, { [11] = 21 }), 0) -- 42 + 21 = 63
		expect.equal(run(moves, 16, { [11] = 12 }), 1) -- 42 + 12 = 54 : trop rapide
	end)

	t.test("vitesse : une téléportation est refusée", function()
		expect.equal(run({ 8, 50 }, 16), 1)
	end)

	t.test("vitesse : figé 1,5 s par le lag puis rattrapage, pas de refus", function()
		expect.equal(run({ 8, 0, 0, 0, 32, 8 }, 16), 0)
	end)

	t.test("vitesse : un tricheur à 2 fois la vitesse finit refusé", function()
		expect.truthy(run(table.create(20, 16), 16) > 0)
	end)

	t.test("arène : dedans, au bord, dehors, trop haut, sous le sol", function()
		local center, radius = Vector3.zero, 60
		expect.truthy(MovementRules.inside(Vector3.new(30, 3, 0), center, radius, 0))
		expect.truthy(MovementRules.inside(Vector3.new(61, 3, 0), center, radius, 0)) -- marge
		expect.falsy(MovementRules.inside(Vector3.new(80, 3, 0), center, radius, 0))
		expect.truthy(MovementRules.inside(Vector3.new(0, 6.5, 0), center, radius, 0)) -- sommet du bond
		expect.falsy(MovementRules.inside(Vector3.new(0, 30, 0), center, radius, 0)) -- vol
		expect.falsy(MovementRules.inside(Vector3.new(0, -8, 0), center, radius, 0)) -- sous le sol
	end)

	t.test("terrain strict : dedans oui ; au bord, dans la marge, trop haut ou dessous non", function()
		local center = Vector3.new(0, 10, 0)
		expect.truthy(MovementRules.onField(Vector3.new(5, 13, 0), center, 30))
		expect.falsy(MovementRules.onField(Vector3.new(30, 13, 0), center, 30)) -- sur le mur
		expect.falsy(MovementRules.onField(Vector3.new(33, 13, 0), center, 30)) -- tribune proche, dans la marge
		expect.falsy(MovementRules.onField(Vector3.new(5, 50, 0), center, 30)) -- gradins hauts au-dessus du terrain
		expect.falsy(MovementRules.onField(Vector3.new(5, 5, 0), center, 30))
	end)

	t.test(
		"éliminé sur le terrain : laissé sur place tant que le serveur le fige, renvoyé en tribune ensuite",
		function()
			local root = Instance.new("Part")
			root.Position = Vector3.new(5, 3, 0)
			root.Anchored = true
			expect.falsy(MovementRules.trespassing(root, Vector3.zero, 30))
			root.Anchored = false
			expect.truthy(MovementRules.trespassing(root, Vector3.zero, 30))
			root:Destroy()
		end
	)

	t.test("arène : Ressort ×3 permet de monter plus haut, pas sans la carte", function()
		local center, radius = Vector3.zero, 60
		-- 3 + (6,5 + 6) + (8,5 + 6) + 1,5 = 31,5 : saut, double saut et dash en l'air avec JumpBonus = 6
		expect.truthy(MovementRules.inside(Vector3.new(0, 31.5, 0), center, radius, 12))
		expect.falsy(MovementRules.inside(Vector3.new(0, 31.5, 0), center, radius, 0))
		expect.falsy(MovementRules.inside(Vector3.new(0, 40, 0), center, radius, 12)) -- vol, même avec la carte
	end)

	t.test("hauteur en plus : Ressort sur les deux bonds, puis niveau du joueur en proportion", function()
		t.expect.equal(MovementRules.extraHeight(0, 0), 0)
		t.expect.equal(MovementRules.extraHeight(2, 0), 4)
		t.expect.truthy(math.abs(MovementRules.extraHeight(2, 0.15) - (4 + 0.15 * 19)) < 1e-9)
	end)
end
