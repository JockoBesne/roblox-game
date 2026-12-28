-- Tests de Server.Systems.Achievements.CupRules : ce que les succès suivent pendant une Coupe.
return function(t)
	local ServerScriptService = game:GetService("ServerScriptService")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local AchievementList = require(ReplicatedStorage.Shared.Achievements)
	local Config = require(ReplicatedStorage.Shared.Config)
	local FigurePoses = require(ReplicatedStorage.Shared.FigurePoses)
	local CupRules = require(ServerScriptService.Server.Systems.Achievements.CupRules)
	local expect = t.expect

	local function has(list, value)
		return table.find(list, value) ~= nil
	end

	t.test("vague atteinte sans perdre de vie et sans dasher ; une vie perdue ou un dash l'arrête", function()
		local cup = CupRules.new()
		local noHit, noDash = CupRules.waveStarted(cup, 4)
		expect.equal(noHit, 4)
		expect.equal(noDash, 4)
		CupRules.lifeLost(cup)
		noHit, noDash = CupRules.waveStarted(cup, 5)
		expect.equal(noHit, 0)
		expect.equal(noDash, 5)
		CupRules.dashed(cup)
		noHit, noDash = CupRules.waveStarted(cup, 6)
		expect.equal(noDash, 0)
	end)

	t.test(
		"Hat Trick : 3 vagues de suite sans perdre de vie dans le Stadium, la série repart après une vie perdue",
		function()
			local cup = CupRules.new()
			CupRules.waveStarted(cup, 1)
			expect.falsy(has(CupRules.waveSurvived(cup, 1, 1), "HatTrick"))
			CupRules.waveStarted(cup, 2)
			CupRules.lifeLost(cup)
			CupRules.waveSurvived(cup, 2, 1)
			for wave = 3, 4 do
				CupRules.waveStarted(cup, wave)
				expect.falsy(has(CupRules.waveSurvived(cup, wave, 1), "HatTrick"))
			end
			CupRules.waveStarted(cup, 5)
			expect.truthy(has(CupRules.waveSurvived(cup, 5, 1), "HatTrick"))
			-- Hors du Stadium : jamais
			local other = CupRules.new()
			for wave = 6, 8 do
				CupRules.waveStarted(other, wave)
				expect.falsy(has(CupRules.waveSurvived(other, wave, 2), "HatTrick"))
			end
		end
	)

	t.test(
		"arène traversée sans perdre de vie : Glitch (Neon), Thumbs Up (Colosseum), Bloodless (Inferno)",
		function()
			local cup = CupRules.new()
			CupRules.lifeLost(cup) -- dans une arène d'avant : ne compte pas
			CupRules.arenaStarted(cup)
			for wave = 11, 14 do
				CupRules.waveStarted(cup, wave)
				expect.falsy(has(CupRules.waveSurvived(cup, wave, 3), "Glitch"))
			end
			CupRules.waveStarted(cup, 15)
			expect.truthy(has(CupRules.waveSurvived(cup, 15, 3), "Glitch"))

			CupRules.arenaStarted(cup)
			CupRules.waveStarted(cup, 16)
			CupRules.lifeLost(cup)
			CupRules.waveSurvived(cup, 16, 4)
			CupRules.waveStarted(cup, 20)
			expect.falsy(has(CupRules.waveSurvived(cup, 20, 4), "ThumbsUp"))

			CupRules.arenaStarted(cup)
			CupRules.waveStarted(cup, 25)
			expect.truthy(has(CupRules.waveSurvived(cup, 25, 5), "Bloodless"))
		end
	)

	t.test("Clean Sheet et Light as a Leaf : les 5 vagues du Stadium, puis de la forêt, sans perdre de vie", function()
		local cup = CupRules.new()
		for wave = 1, 10 do
			if wave == 6 then
				CupRules.arenaStarted(cup)
			end
			CupRules.waveStarted(cup, wave)
			local earned = CupRules.waveSurvived(cup, wave, if wave <= 5 then 1 else 2)
			expect.equal(has(earned, "CleanSheet"), wave == 5)
			expect.equal(has(earned, "LightAsALeaf"), wave == 10)
		end
		local hit = CupRules.new()
		CupRules.waveStarted(hit, 1)
		CupRules.lifeLost(hit)
		CupRules.waveStarted(hit, 5)
		expect.falsy(has(CupRules.waveSurvived(hit, 5, 1), "CleanSheet"))
	end)

	t.test("Grand Slam : arènes différentes avec un combo x50, 5 pour le succès", function()
		local cup = CupRules.new()
		expect.equal(CupRules.combo(cup, 1, 49), 0)
		expect.equal(CupRules.combo(cup, 1, 50), 1)
		expect.equal(CupRules.combo(cup, 1, 80), 1)
		for arena = 2, 5 do
			expect.equal(CupRules.combo(cup, arena, 10), arena - 1)
			expect.equal(CupRules.combo(cup, arena, 50), arena)
		end
		expect.equal(AchievementList.byId.GrandSlam.goal, 5)
	end)

	t.test("figures : figures différentes de la Coupe, changements de figure dans un même combo", function()
		local cup = CupRules.new()
		local kinds, alternations = CupRules.figure(cup, "A")
		expect.equal(kinds, 1)
		expect.equal(alternations, 0)
		CupRules.figure(cup, "B")
		CupRules.figure(cup, "B") -- même figure : pas un changement
		kinds, alternations = CupRules.figure(cup, "A")
		expect.equal(kinds, 2)
		expect.equal(alternations, 2)
		-- Le combo retombe puis remonte : la figure suivante ouvre un nouveau combo, sans changement compté
		CupRules.comboEnded(cup)
		kinds, alternations = CupRules.figure(cup, "B")
		expect.equal(alternations, 0)
		expect.equal(kinds, 2)
	end)

	t.test("Freestyle King : l'objectif est le nombre de figures du jeu", function()
		local count = 0
		for _ in FigurePoses do
			count += 1
		end
		expect.equal(AchievementList.byId.FreestyleKing.goal, count)
	end)

	t.test("balles roulantes : comptées depuis le dernier envol", function()
		local cup = CupRules.new()
		expect.equal(CupRules.rollingJumped(cup, 10), 1)
		expect.equal(CupRules.rollingJumped(cup, 10.5), 2)
		CupRules.tookOff(cup)
		expect.equal(CupRules.rollingJumped(cup, 11), 1)
		-- Ressaut sans envol vu : plus de MaxAirTime après la première balle, c'est un autre saut
		CupRules.rollingJumped(cup, 11.5)
		expect.equal(CupRules.rollingJumped(cup, 11 + Config.Combo.MaxAirTime + 0.1), 1)
	end)

	t.test("victoire : 1 cœur, Roi de l'arène, 8 joueurs ou plus", function()
		expect.equal(#CupRules.won(3, false, 2), 0)
		local all = CupRules.won(1, true, 8)
		expect.truthy(has(all, "ClutchWins"))
		expect.truthy(has(all, "RoyalWins"))
		expect.truthy(has(all, "CrowdWins"))
		expect.falsy(has(CupRules.won(2, false, 7), "CrowdWins"))
	end)

	t.test("Overtime : vagues survécues en dernier survivant, jamais en solo", function()
		local cup = CupRules.new()
		expect.equal(CupRules.survivorWave(cup, 2, 4), 0)
		expect.equal(CupRules.survivorWave(cup, 1, 4), 1)
		expect.equal(CupRules.survivorWave(cup, 1, 4), 2)
		expect.equal(CupRules.survivorWave(CupRules.new(), 1, 1), 0)
	end)
end
