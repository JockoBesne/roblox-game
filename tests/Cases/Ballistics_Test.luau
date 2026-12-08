-- Tests de Shared.Util.Ballistics : trajectoire, touches, sortie d'arène, visée.
return function(t)
	local Ballistics = require(game:GetService("ReplicatedStorage").Shared.Util.Ballistics)
	local expect = t.expect

	local root = Vector3.new(0, 3, 0) -- HumanoidRootPart d'un joueur debout sur un sol à y = 0

	t.test("position : avance en ligne droite à la bonne vitesse", function()
		local p = Ballistics.position(Vector3.new(0, 3, 0), Vector3.new(1, 0, 0), 40, 10, 10.5)
		expect.near(p.X, 20, 1e-6)
		expect.near(p.Y, 3, 1e-6)
	end)

	t.test("touche : balle normale à hauteur de poitrine", function()
		expect.truthy(Ballistics.hits(Vector3.new(1.5, 3, 0), Vector3.new(1.5, 3, 0), root))
	end)

	t.test("touche : balle roulante au sol, au niveau des pieds", function()
		expect.truthy(Ballistics.hits(Vector3.new(1, 1.5, 0), Vector3.new(1, 1.5, 0), root))
	end)

	t.test("pas de touche : balle qui passe à côté", function()
		expect.falsy(Ballistics.hits(Vector3.new(2.5, 3, 0), Vector3.new(2.5, 3, 0), root))
	end)

	t.test("pas de touche : balle roulante sautée (joueur en l'air)", function()
		local jumping = Vector3.new(0, 6, 0) -- sommet du petit bond de 3 studs : pieds à 3
		expect.falsy(Ballistics.hits(Vector3.new(0, 1.5, 0), Vector3.new(0, 1.5, 0), jumping))
	end)

	t.test("touche : balle rapide qui traverse le joueur entre deux images", function()
		expect.truthy(Ballistics.hits(Vector3.new(-5, 3, 0), Vector3.new(5, 3, 0), root))
		expect.falsy(Ballistics.hits(Vector3.new(-5, 3, 4), Vector3.new(5, 3, 4), root))
	end)

	t.test("sortie : distance jusqu'au bord de l'arène", function()
		local center, radius = Vector3.zero, 30
		-- canon sur le bord, tir vers le centre : traverse tout le diamètre
		expect.near(Ballistics.exitDistance(Vector3.new(30, 3, 0), Vector3.new(-1, 0, 0), center, radius), 60, 1e-6)
		expect.near(Ballistics.exitDistance(Vector3.new(10, 3, 0), Vector3.new(1, 0, 0), center, radius), 20, 1e-6)
		-- canon hors de l'arène qui la rate : sort tout de suite
		expect.equal(Ballistics.exitDistance(Vector3.new(40, 3, 0), Vector3.new(0, 0, 1), center, radius), 0)
	end)

	t.test("arène : centre et rayon lus sur le sol, rond ou carré", function()
		-- cylindre couché de Studio : 1 d'épaisseur, 120 de diamètre, dessus à y = 0
		local center, radius = Ballistics.fromFloor(Vector3.new(0, -0.5, 0), Vector3.new(1, 120, 120))
		expect.near(center.Y, 0, 1e-6)
		expect.equal(radius, 60)
		local _, boxRadius = Ballistics.fromFloor(Vector3.new(10, 1, 5), Vector3.new(80, 2, 80))
		expect.equal(boxRadius, 40)
	end)

	t.test("visée : horizontale et unitaire, nil si même point", function()
		local d = Ballistics.aim(Vector3.new(30, 3, 0), Vector3.new(0, 8, 0))
		expect.near(d.X, -1, 1e-6)
		expect.near(d.Y, 0, 1e-6)
		expect.equal(Ballistics.aim(Vector3.new(1, 0, 1), Vector3.new(1, 5, 1)), nil)
	end)
end
