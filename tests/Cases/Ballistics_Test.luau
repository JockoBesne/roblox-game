-- Tests de Shared.Util.Ballistics : trajectoire, touches, sortie d'arène, visée.
return function(t)
	local Ballistics = require(game:GetService("ReplicatedStorage").Shared.Util.Ballistics)
	local expect = t.expect

	local root = Vector3.new(0, 3, 0) -- HumanoidRootPart d'un joueur debout sur un sol à y = 0

	t.test("position : une roulante descend jusqu'au sol puis roule à plat", function()
		local down = Vector3.new(6, -1.5, 0).Unit
		local landing = Ballistics.position(Vector3.new(0, 3, 0), down, 40, 0, 0.1, 1.5)
		local later = Ballistics.position(Vector3.new(0, 3, 0), down, 40, 0, 1, 1.5)
		expect.near(landing.Y, 2, 0.1) -- encore en train de tomber
		expect.near(later.Y, 1.5, 1e-6) -- posée au sol
		expect.equal(later.X > landing.X, true) -- et elle avance toujours
	end)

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

	t.test("indulgence : la balle normale mord sur le corps à l'écran sans toucher", function()
		expect.falsy(Ballistics.hits(Vector3.new(1.7, 3, 0), Vector3.new(1.7, 3, 0), root))
	end)

	t.test("tous les types de balles touchent encore de plein fouet", function()
		local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
		for kind in Config.Balls.Kinds do
			expect.truthy(Ballistics.radius(kind) > Config.Balls.HitTolerance)
			local extra = Ballistics.radius(kind) - Config.Balls.Radius
			expect.truthy(Ballistics.hits(Vector3.new(0.9, 3, 0), Vector3.new(0.9, 3, 0), root, extra))
		end
	end)

	t.test("frôlement : la même balle est tout près avec la marge, pas une balle lointaine", function()
		expect.truthy(Ballistics.hits(Vector3.new(2.5, 3, 0), Vector3.new(2.5, 3, 0), root, 2.5))
		expect.falsy(Ballistics.hits(Vector3.new(8, 3, 0), Vector3.new(8, 3, 0), root, 2.5))
	end)

	t.test("pas de touche : balle roulante sautée (joueur en l'air)", function()
		local jumping = Vector3.new(0, 6, 0) -- sommet du petit bond de 3 studs : pieds à 3
		expect.falsy(Ballistics.hits(Vector3.new(0, 1.5, 0), Vector3.new(0, 1.5, 0), jumping))
	end)

	t.test("figure : la balle touche un membre de l'animation, pas le vide à côté", function()
		local pose = { 0, 1, 0, 0, 2, 0, 0.5 } -- un seul membre, vertical, au-dessus de la HumanoidRootPart
		local frame = CFrame.new(root)
		local onLimb = root + Vector3.new(0, 1.5, 0)
		expect.truthy(Ballistics.hitsPose(onLimb, onLimb, frame, pose))
		local below = root + Vector3.new(0, -1.5, 0) -- là où seraient les jambes d'un joueur debout
		expect.truthy(Ballistics.hits(below, below, root))
		expect.falsy(Ballistics.hitsPose(below, below, frame, pose))
		-- Le membre suit la rotation du joueur : couché sur le côté, il est à gauche.
		local tilted = CFrame.new(root) * CFrame.Angles(0, 0, math.rad(90))
		local left = root + Vector3.new(-1.5, 0, 0)
		expect.truthy(Ballistics.hitsPose(left, left, tilted, pose))
		expect.falsy(Ballistics.hitsPose(onLimb, onLimb, tilted, pose))
	end)

	t.test("figure : roue tête en bas, une balle sous le joueur passe (debout, elle toucherait)", function()
		local roue = require(game:GetService("ReplicatedStorage").Shared.FigurePoses).RoueSautee
		local upsideDown = roue.Frames[6] -- 1,1 s d'animation : pieds en haut, tête en bas
		local under = root + Vector3.new(0, -3, 0)
		expect.truthy(Ballistics.hits(under, under, root))
		expect.falsy(Ballistics.hitsPose(under, under, CFrame.new(root), upsideDown))
		local feet = root + Vector3.new(0.4, 3.3, -0.6) -- son pied droit, en l'air
		expect.truthy(Ballistics.hitsPose(feet, feet, CFrame.new(root), upsideDown))
	end)

	t.test("figure : une balle rapide qui traverse un membre entre deux images touche", function()
		local pose = { 0, 1, 0, 0, 2, 0, 0.5 }
		local y = root.Y + 1.5
		expect.truthy(Ballistics.hitsPose(Vector3.new(-5, y, 0), Vector3.new(5, y, 0), CFrame.new(root), pose))
		expect.falsy(Ballistics.hitsPose(Vector3.new(-5, y, 3), Vector3.new(5, y, 3), CFrame.new(root), pose))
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
		-- balle qui monte : même trajet vu de dessus (60 studs), donc un chemin plus long en 3D
		local up = Vector3.new(-3, 1, 0).Unit
		local distance = Ballistics.exitDistance(Vector3.new(30, 3, 0), up, center, radius)
		local exit = Vector3.new(30, 3, 0) + up * distance
		expect.near(exit.X, -30, 1e-4)
		expect.near(exit.Y, 23, 1e-4)
		-- tir vertical : ne sort jamais vu de dessus, on le coupe tout de suite
		expect.equal(Ballistics.exitDistance(Vector3.new(0, 3, 0), Vector3.yAxis, center, radius), 0)
	end)

	t.test("touche : une balle visée sur un joueur en l'air passe au-dessus de lui une fois retombé", function()
		local origin = Vector3.new(30, 3, 0)
		local inAir = Vector3.new(0, 8, 0) -- HumanoidRootPart au sommet du saut
		local d = Ballistics.aim(origin, inAir) :: Vector3
		local from = origin + d * 25
		local to = origin + d * 35
		expect.truthy(Ballistics.hits(from, to, inAir)) -- toujours en l'air : touché
		expect.falsy(Ballistics.hits(from, to, root)) -- retombé (debout) : la balle passe au-dessus
	end)

	t.test("arène : centre et rayon lus sur le sol, rond ou carré", function()
		-- cylindre couché de Studio : 1 d'épaisseur, 120 de diamètre, dessus à y = 0
		local center, radius = Ballistics.fromFloor(Vector3.new(0, -0.5, 0), Vector3.new(1, 120, 120))
		expect.near(center.Y, 0, 1e-6)
		expect.equal(radius, 60)
		local _, boxRadius = Ballistics.fromFloor(Vector3.new(10, 1, 5), Vector3.new(80, 2, 80))
		expect.equal(boxRadius, 40)
	end)

	t.test("visée : unitaire, hauteur comprise, nil si l'un au-dessus de l'autre", function()
		local d = Ballistics.aim(Vector3.new(30, 3, 0), Vector3.new(0, 8, 0)) :: Vector3
		expect.near(d.Magnitude, 1, 1e-6)
		expect.truthy(d.X < 0 and d.Y > 0) -- vers le joueur, en montant
		expect.near(d.Y / -d.X, 5 / 30, 1e-6)
		local flat = Ballistics.aim(Vector3.new(30, 3, 0), Vector3.new(0, 3, 0)) :: Vector3
		expect.near(flat.Y, 0, 1e-6)
		expect.equal(Ballistics.aim(Vector3.new(1, 0, 1), Vector3.new(1, 5, 1)), nil)
		-- joueur collé au canon : à plat, jamais presque vertical
		local close = Ballistics.aim(Vector3.new(30, 3, 0), Vector3.new(30.01, 7.5, 0)) :: Vector3
		expect.near(close.Y, 0, 1e-6)
	end)
end
