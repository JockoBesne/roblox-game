-- Tests de Shared.Util.Quality : passage automatique en Basse et particules gardées (réglage « Effets »).
return function(t)
	local Quality = require(game:GetService("ReplicatedStorage").Shared.Util.Quality)
	local expect = t.expect

	-- Joue `seconds` secondes à `fps` images par seconde ; vrai dès que la Basse est demandée.
	local function run(watch, fps, seconds)
		for _ = 1, math.ceil(fps * seconds) do
			if Quality.step(watch, 1 / fps, false) then
				return true
			end
		end
		return false
	end

	local function warm() -- arrivée déjà passée
		local watch = Quality.watch()
		run(watch, 60, Quality.WARMUP + 1)
		return watch
	end

	t.test("jeu fluide, ou bloqué à 30 images par seconde : jamais Basse", function()
		expect.equal(run(warm(), 60, 120), false)
		expect.equal(run(warm(), 30, 120), false)
	end)

	t.test("jeu qui rame longtemps : Basse, pas avant le délai", function()
		local watch = warm()
		expect.equal(run(watch, 20, Quality.SECONDS - 2), false)
		expect.equal(run(watch, 20, 5), true)
	end)

	t.test("une bonne seconde au milieu remet le compte à zéro", function()
		local watch = warm()
		run(watch, 20, Quality.SECONDS - 2)
		run(watch, 60, 3)
		expect.equal(run(watch, 20, Quality.SECONDS - 2), false)
	end)

	t.test("entre les deux seuils : ne déclenche rien, n'efface rien", function()
		local watch = warm()
		expect.equal(run(watch, 27.5, 60), false)
		run(watch, 20, Quality.SECONDS - 2)
		run(watch, 27.5, 5)
		expect.equal(run(watch, 20, 5), true)
	end)

	t.test("arrivée, chargement et arrière-plan : pas comptés, puis on attend de nouveau", function()
		expect.equal(run(Quality.watch(), 10, Quality.WARMUP), false)
		for _, interrupt in { { dt = 0.05, ignore = true }, { dt = Quality.GAP + 4, ignore = false } } do
			local watch = warm()
			run(watch, 20, Quality.SECONDS - 2)
			expect.equal(Quality.step(watch, interrupt.dt, interrupt.ignore), false)
			expect.equal(run(watch, 20, Quality.WARMUP + Quality.SECONDS - 2), false)
			expect.equal(run(watch, 20, 5), true)
		end
	end)

	t.test("débit : allégé, sans faire clignoter une grande image continue", function()
		expect.equal(Quality.rate(50, 1), 20)
		expect.equal(Quality.rate(0.25, 4.6), 0.25) -- une seule à la fois : intacte
		expect.equal(Quality.rate(3, 1), 1.5)
		expect.equal(Quality.rate(0, 1), 0)
		expect.equal(Quality.rate(5, 0), 5)
	end)

	t.test("éclat : allégé, les grandes images restent", function()
		expect.equal(Quality.count(30), 12)
		expect.equal(Quality.count(5), 3)
		expect.equal(Quality.count(2), 2)
		expect.equal(Quality.count(0), 0)
	end)
end
