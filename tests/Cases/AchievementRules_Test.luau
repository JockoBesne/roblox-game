-- Tests de Shared.Achievements et de Server.Systems.Achievements.AchievementRules : liste, compteurs, déblocage,
-- titres et sauvegarde abîmée.
return function(t)
	local ServerScriptService = game:GetService("ServerScriptService")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local AchievementList = require(ReplicatedStorage.Shared.Achievements)
	local Level = require(ReplicatedStorage.Shared.Util.Level)
	local AchievementRules = require(ServerScriptService.Server.Systems.Achievements.AchievementRules)
	local PlayerDataRules = require(ServerScriptService.Server.Systems.PlayerData.PlayerDataRules)
	local expect = t.expect

	local function has(list, id)
		return table.find(list, id) ~= nil
	end

	t.test("liste : 81 succès, ids uniques, familles connues, 14 titres, cachés dans leur famille", function()
		expect.equal(#AchievementList.list, 81)
		local families = {}
		for _, family in AchievementList.families do
			families[family.id] = true
		end
		local seen, titles = {}, 0
		for _, achievement in AchievementList.list do
			expect.falsy(seen[achievement.id])
			seen[achievement.id] = true
			expect.truthy(families[achievement.family])
			expect.truthy(achievement.goal > 0)
			expect.equal(achievement.tier == "Hidden", achievement.family == "Hidden")
			expect.truthy(#achievement.id <= 40) -- MAX_ID de Systems/Achievements
			if achievement.title then
				titles += 1
			end
		end
		expect.equal(titles, 14)
	end)

	t.test("trésors : un par arène, compté une fois, trophée au cinquième, gardés par le nettoyage", function()
		local order = require(ReplicatedStorage.Shared.Config).Arena.Order
		local data = PlayerDataRules.template()
		expect.falsy(AchievementRules.findTreasure(data, "Inconnue"))
		for i, theme in order do
			expect.falsy(has(AchievementRules.unlock(data, 1), "TreasureHunter"))
			expect.truthy(AchievementRules.findTreasure(data, theme))
			expect.falsy(AchievementRules.findTreasure(data, theme)) -- déjà trouvé
			PlayerDataRules.sanitize(data)
			expect.truthy(AchievementRules.hasTreasure(data, theme))
			expect.equal(AchievementRules.stat(data, "TreasureHunter"), i)
		end
		expect.truthy(has(AchievementRules.unlock(data, 1), "TreasureHunter"))
	end)

	t.test("vitrine : succès débloqués seulement, sans doublon, échange de place, vider", function()
		local data = PlayerDataRules.template()
		data.Achievements = { NPC = 1, Wave5 = 1 }
		expect.falsy(AchievementRules.setShowcase(data, 1, "LockedIn")) -- pas débloqué
		expect.falsy(AchievementRules.setShowcase(data, 1, "Inconnu"))
		expect.falsy(AchievementRules.setShowcase(data, 4, "NPC")) -- pas d'emplacement 4
		expect.truthy(AchievementRules.setShowcase(data, 1, "NPC"))
		expect.truthy(AchievementRules.setShowcase(data, 2, "Wave5"))
		expect.falsy(AchievementRules.setShowcase(data, 1, "NPC")) -- rien ne change
		expect.truthy(AchievementRules.setShowcase(data, 2, "NPC")) -- déjà en 1 : les deux s'échangent
		expect.deepEqual(data.Showcase, { "Wave5", "NPC", "" })
		expect.truthy(AchievementRules.setShowcase(data, 1, ""))
		expect.deepEqual(data.Showcase, { "", "NPC", "" })
	end)

	t.test("vitrine abîmée ou absente : toujours 3 emplacements valides", function()
		local data = PlayerDataRules.template()
		data.Achievements = { NPC = 1 }
		data.Showcase = { "NPC", "NPC", "Wave5", "NPC" }
		AchievementRules.sanitize(data)
		expect.deepEqual(data.Showcase, { "NPC", "", "" })
		data.Showcase = { 12, {} } :: any
		AchievementRules.sanitize(data)
		expect.deepEqual(data.Showcase, { "", "", "" })
	end)

	t.test("nouveau joueur : rien de débloqué ; 1re vague → NPC, porté d'office", function()
		local data = PlayerDataRules.template()
		expect.equal(#AchievementRules.unlock(data, 100), 0)
		AchievementRules.record(data, "Wave", 1)
		local unlocked = AchievementRules.unlock(data, 100)
		expect.equal(#unlocked, 1)
		expect.equal(unlocked[1], "NPC")
		expect.equal(data.Achievements.NPC, 100)
		expect.equal(data.Title, "NPC")
	end)

	t.test(
		"un succès se débloque une seule fois et garde sa date ; le titre porté ne change pas tout seul",
		function()
			local data = PlayerDataRules.template()
			AchievementRules.record(data, "Wave", 1)
			AchievementRules.unlock(data, 100)
			AchievementRules.record(data, "Wave", 10)
			local unlocked = AchievementRules.unlock(data, 200)
			expect.truthy(has(unlocked, "LockedIn"))
			expect.truthy(has(unlocked, "Wave5"))
			expect.falsy(has(unlocked, "NPC"))
			expect.equal(data.Achievements.NPC, 100)
			expect.equal(data.Title, "NPC")
			expect.equal(#AchievementRules.unlock(data, 300), 0)
		end
	)

	t.test("ancien joueur : débloque à l'arrivée ce que sa sauvegarde contient déjà", function()
		local data = PlayerDataRules.template()
		data.Wins = 1
		data.RoundsPlayed = 100
		data.BestWave = 25
		data.BestArena = 5
		data.XP = Level.xpAt(50)
		data.Owned = { A = true }
		local unlocked = AchievementRules.unlock(data, 1)
		for _, id in { "FinalBoss", "MainCharacter", "Veteran", "IntoTheFire", "Level50", "FirstDrip", "NPC" } do
			expect.truthy(has(unlocked, id))
		end
		expect.falsy(has(unlocked, "InfiniteAura"))
		expect.falsy(has(unlocked, "Collector"))
	end)

	t.test("compteurs : cumul et record ; NaN, négatif, infini et compteur inconnu ignorés", function()
		local data = PlayerDataRules.template()
		AchievementRules.add(data, "Grazes", 3)
		AchievementRules.add(data, "Grazes", 0 / 0)
		AchievementRules.add(data, "Grazes", -5)
		AchievementRules.add(data, "Grazes", math.huge)
		expect.equal(AchievementRules.stat(data, "Grazes"), 3)
		AchievementRules.record(data, "BestCombo", 12)
		AchievementRules.record(data, "BestCombo", 4)
		expect.equal(AchievementRules.stat(data, "BestCombo"), 12)
		AchievementRules.add(data, "Inconnu" :: any, 1)
		expect.equal(data.Progress.Inconnu, nil)
	end)

	t.test("combos : chaque palier de x35 à x400 à son chiffre exact ; x500 est un trophée caché", function()
		local data = PlayerDataRules.template()
		for _, goal in { 35, 50, 75, 80, 100, 150, 200, 250, 300, 350, 400, 450, 500 } do
			local id = "Combo" .. goal
			AchievementRules.record(data, "BestCombo", goal - 1)
			expect.falsy(has(AchievementRules.unlock(data, 1), id))
			AchievementRules.record(data, "BestCombo", goal)
			expect.truthy(has(AchievementRules.unlock(data, 1), id))
			expect.equal(AchievementList.byId[id].tier == "Hidden", goal == 500)
		end
	end)

	t.test("série de victoires : Dynasty après 3 de suite, une défaite remet la série à zéro", function()
		local data = PlayerDataRules.template()
		for _, won in { true, true, false, true, true } do
			AchievementRules.finishCup(data, won, 20000)
		end
		expect.equal(AchievementRules.stat(data, "BestStreak"), 2)
		expect.falsy(has(AchievementRules.unlock(data, 1), "Dynasty"))
		AchievementRules.finishCup(data, true, 20000)
		expect.truthy(has(AchievementRules.unlock(data, 1), "Dynasty"))
	end)

	t.test("Marathon : 5 Coupes le même jour ; un nouveau jour repart de 1, le record reste", function()
		local data = PlayerDataRules.template()
		for _ = 1, 4 do
			AchievementRules.finishCup(data, false, 20000)
		end
		AchievementRules.finishCup(data, false, 20001)
		expect.equal(data.Progress.DayCups, 1)
		expect.equal(AchievementRules.stat(data, "Marathon"), 4)
		AchievementRules.sanitize(data) -- reconnexion : le compte du jour est gardé
		for _ = 1, 3 do
			AchievementRules.finishCup(data, false, 20001)
		end
		expect.falsy(has(AchievementRules.unlock(data, 1), "Marathon"))
		AchievementRules.finishCup(data, false, 20001)
		expect.truthy(has(AchievementRules.unlock(data, 1), "Marathon"))
	end)

	t.test("Marathon : une Coupe perdue dès la vague 1 ne compte pas", function()
		local data = PlayerDataRules.template()
		for _, wave in { 1, 1, 2 } do
			PlayerDataRules.finishCup(data, { wave = wave, won = false, score = 0, coins = 0, newArena = false })
		end
		expect.equal(AchievementRules.stat(data, "Marathon"), 1)
		expect.equal(data.RoundsPlayed, 3)
	end)

	t.test("niveaux : 50, 100, 250 et 500 ; seul le niveau maximum donne un titre", function()
		for id, level in { Level50 = 50, TripleDigits = 100, BigLeagues = 250, InfiniteAura = 500 } do
			local data = PlayerDataRules.template()
			data.XP = Level.xpAt(level) - 1
			expect.falsy(has(AchievementRules.unlock(data, 1), id))
			data.XP = Level.xpAt(level)
			expect.truthy(has(AchievementRules.unlock(data, 1), id))
			expect.equal(AchievementList.byId[id].title == true, level == 500)
		end
	end)

	t.test("partir en cours de Coupe casse la série de victoires", function()
		local data = PlayerDataRules.template()
		for _ = 1, 2 do
			AchievementRules.startCup(data)
			AchievementRules.finishCup(data, true, 20000)
		end
		AchievementRules.startCup(data) -- parti avant la fin : pas de finishCup
		AchievementRules.startCup(data)
		AchievementRules.finishCup(data, true, 20000)
		expect.equal(data.Progress.Streak, 1)
		expect.equal(data.Progress.InCup, 0)
		expect.equal(AchievementRules.stat(data, "BestStreak"), 2)
	end)

	t.test("titre retiré : un nouveau succès à titre ne le remet pas d'office", function()
		local data = PlayerDataRules.template()
		AchievementRules.record(data, "Wave", 1)
		AchievementRules.unlock(data, 1)
		expect.truthy(AchievementRules.equipTitle(data, ""))
		AchievementRules.record(data, "Wave", 10)
		expect.truthy(has(AchievementRules.unlock(data, 2), "LockedIn"))
		expect.equal(data.Title, "")
	end)

	t.test("fin de Coupe comptée par la sauvegarde : victoire et série", function()
		local data = PlayerDataRules.template()
		local cup = { wave = 25, won = true, score = 10, coins = 0, newArena = false }
		PlayerDataRules.finishCup(data, cup)
		PlayerDataRules.finishCup(data, cup)
		expect.equal(data.Progress.Streak, 2)
		expect.truthy(has(AchievementRules.unlock(data, 1), "MainCharacter"))
	end)

	t.test('titre : seulement un succès débloqué qui en donne un ; "" retire ; redemander ne change rien', function()
		local data = PlayerDataRules.template()
		expect.falsy(AchievementRules.equipTitle(data, "LockedIn")) -- pas débloqué
		data.Achievements.Wave5 = 1
		data.Achievements.LockedIn = 1
		expect.falsy(AchievementRules.equipTitle(data, "Wave5")) -- pas de titre
		expect.falsy(AchievementRules.equipTitle(data, "Inconnu"))
		expect.truthy(AchievementRules.equipTitle(data, "LockedIn"))
		expect.equal(data.Title, "LockedIn")
		expect.falsy(AchievementRules.equipTitle(data, "LockedIn"))
		expect.truthy(AchievementRules.equipTitle(data, ""))
		expect.equal(data.Title, "")
	end)

	t.test(
		"sauvegarde abîmée : entrées invalides retirées, succès retiré de la liste gardé, titre vérifié",
		function()
			local data = PlayerDataRules.template() :: any
			data.Achievements = { NPC = 5, Retire = 7, Mauvais = "x", [3] = 1 }
			data.Progress = { Grazes = 10, Streak = 2, Inconnu = 4, BestCombo = 0 / 0, Wave = -1 }
			data.Title = "LockedIn" -- pas débloqué
			PlayerDataRules.sanitize(data)
			expect.equal(data.Achievements.NPC, 5)
			expect.equal(data.Achievements.Retire, 7)
			expect.equal(data.Achievements.Mauvais, nil)
			expect.equal(data.Achievements[3], nil)
			expect.equal(data.Progress.Grazes, 10)
			expect.equal(data.Progress.Streak, 2)
			expect.equal(data.Progress.Inconnu, nil)
			expect.equal(data.Progress.BestCombo, nil)
			expect.equal(data.Progress.Wave, nil)
			expect.equal(data.Title, "")
			data.Title = "NPC"
			PlayerDataRules.sanitize(data)
			expect.equal(data.Title, "NPC")
		end
	)

	t.test("avancée : un compteur par succès, plafonné nulle part (l'interface plafonne)", function()
		local data = PlayerDataRules.template()
		AchievementRules.add(data, "Grazes", 2500)
		local values = AchievementRules.progress(data)
		expect.equal(values.Grazes, 2500)
		expect.equal(values.Level, 1)
		expect.equal(values.Wins, 0)
	end)

	t.test("badges : chacun demandé une fois, seulement pour les succès débloqués qui en ont un", function()
		local ids = { NPC = 11, Wave5 = 22 }
		local tried = {}
		local first = AchievementRules.badges({ NPC = 1, OnFire = 1 }, ids, tried)
		expect.equal(#first, 1)
		expect.equal(first[1], 11)
		expect.equal(#AchievementRules.badges({ NPC = 1 }, ids, tried), 0)
		expect.equal(AchievementRules.badges({ NPC = 1, Wave5 = 2 }, ids, tried)[1], 22)
		local BadgeIds = require(ServerScriptService.Server.Systems.Achievements.BadgeIds)
		for id in BadgeIds do
			expect.truthy(AchievementList.byId[id]) -- faute de frappe dans BadgeIds
		end
	end)
end
