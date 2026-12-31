-- Tests de Server.Systems.Daily.DailyRules : cadeau de connexion et défis du jour.
return function(t)
	local ServerScriptService = game:GetService("ServerScriptService")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local Daily = require(ReplicatedStorage.Shared.Daily)
	local Systems = ServerScriptService.Server.Systems
	local DailyRules = require(Systems.Daily.DailyRules)
	local PlayerDataRules = require(Systems.PlayerData.PlayerDataRules)
	local Level = require(game:GetService("ReplicatedStorage").Shared.Util.Level)
	local expect = t.expect

	local DAY = 20000 -- un jour quelconque (Daily.day)

	-- Défis tirés, puis remplacés par ceux voulus (un par difficulté).
	local function withChallenges(ids: { string })
		local data = PlayerDataRules.template()
		DailyRules.refresh(data, DAY, Random.new(1))
		data.Challenges.Ids = ids
		return data
	end

	-- Les pièces du défi, plus celles des niveaux que son XP fait gagner.
	local function weeklyCoins()
		local other = PlayerDataRules.template()
		Level.gain(other, Daily.weeklyReward.xp)
		return Daily.weeklyReward.coins + other.Coins
	end

	t.test("semaine : avance avec les Coupes, payée une fois, repart le lundi", function()
		local data = PlayerDataRules.template()
		DailyRules.refreshWeek(data, DAY)
		local wanted = Daily.weekOf(data.Weekly.Week)
		expect.equal(DailyRules.claimWeekly(data, DAY), false) -- pas fini
		data.Weekly.Progress = wanted.goal
		expect.equal(DailyRules.claimWeekly(data, DAY), true)
		expect.equal(data.Coins, weeklyCoins())
		expect.equal(DailyRules.claimWeekly(data, DAY), false) -- déjà payé
		expect.equal(data.Progress.Weeklies, 1)
		expect.equal(DailyRules.refreshWeek(data, DAY + 7), true)
		expect.equal(data.Weekly.Progress, 0)
	end)

	t.test("semaine réussie mais pas récupérée : payée au changement de semaine", function()
		local data = PlayerDataRules.template()
		DailyRules.refreshWeek(data, DAY)
		data.Weekly.Progress = Daily.weekOf(data.Weekly.Week).goal
		DailyRules.refreshWeek(data, DAY + 7)
		expect.equal(data.Coins, weeklyCoins())
	end)

	t.test("jour : change à minuit UTC", function()
		expect.equal(Daily.day(86400 * DAY + 86399), DAY)
		expect.equal(Daily.day(86400 * (DAY + 1)), DAY + 1)
	end)

	t.test("cadeau : un par jour ; jour raté = on reprend où on en était ; après le 7e, retour au 1er", function()
		local data = PlayerDataRules.template()
		expect.equal(DailyRules.claimGift(data, DAY), Daily.gift[1])
		expect.equal(DailyRules.claimGift(data, DAY), 0) -- déjà récupéré aujourd'hui
		expect.equal(DailyRules.claimGift(data, DAY + 5), Daily.gift[2]) -- 4 jours ratés : jour 2 quand même
		for day = 3, 7 do
			expect.equal(DailyRules.claimGift(data, DAY + 5 + day), Daily.gift[day])
		end
		expect.equal(data.Progress.DailyGift, 7) -- succès Day 7
		expect.equal(DailyRules.claimGift(data, DAY + 20), Daily.gift[1])
		local total = 0
		for day = 1, 7 do
			total += Daily.gift[day]
		end
		expect.equal(data.Coins, total + Daily.gift[1])
	end)

	t.test(
		"cadeau, état affiché : jours pris et cadeau prêt ; cycle fini = tout pris, puis vide le lendemain",
		function()
			local function state(streak: number, last: number)
				return { Daily.giftState(streak, last, DAY) }
			end
			expect.deepEqual(state(0, 0), { 0, true } :: { any })
			expect.deepEqual(state(3, DAY - 1), { 3, true } :: { any })
			expect.deepEqual(state(3, DAY), { 3, false } :: { any })
			expect.deepEqual(state(7, DAY), { 7, false } :: { any })
			expect.deepEqual(state(7, DAY - 1), { 0, true } :: { any })
		end
	)

	t.test("défis : un par difficulté, tirés une fois par jour", function()
		local data = PlayerDataRules.template()
		expect.truthy(DailyRules.refresh(data, DAY, Random.new(7)))
		for slot, difficulty in Daily.difficulties do
			expect.equal(Daily.byId[data.Challenges.Ids[slot]].difficulty, difficulty)
		end
		local ids = table.clone(data.Challenges.Ids)
		expect.falsy(DailyRules.refresh(data, DAY, Random.new(99)))
		expect.deepEqual(data.Challenges.Ids, ids)
		expect.truthy(DailyRules.refresh(data, DAY + 1, Random.new(99)))
	end)

	t.test("défis : cumul sur les Coupes du jour, record pour vague et combo", function()
		local data = withChallenges({ "Grazes30", "Combo15", "Wave20" })
		local stats = { Time = 0, BestCombo = 10, Grazes = 20, Figures = 0, Dashes = 0, Jumps = 0, Hits = 0, Cards = 0 }
		DailyRules.addCup(data, { wave = 12, won = false, stats = stats }, DAY, Random.new(1))
		stats.BestCombo = 8
		DailyRules.addCup(data, { wave = 6, won = false, stats = stats }, DAY, Random.new(1))
		expect.deepEqual(data.Challenges.Progress, { 40, 10, 12 })
		expect.equal(data.Progress.DailyChallenges, 1) -- seul Grazes30 est réussi
	end)

	t.test("défis : récompense une seule fois, défi réussi et du jour seulement", function()
		local data = withChallenges({ "Cups2", "Combo15", "Win1" })
		local cup = { wave = 25, won = true, stats = nil }
		DailyRules.addCup(data, cup, DAY, Random.new(1))
		expect.falsy(DailyRules.claimChallenge(data, 1, DAY)) -- 1 Coupe sur 2
		expect.falsy(DailyRules.claimChallenge(data, 2, DAY)) -- combo 0
		expect.truthy(DailyRules.claimChallenge(data, 3, DAY))
		expect.falsy(DailyRules.claimChallenge(data, 3, DAY)) -- déjà récupéré
		expect.equal(data.Coins, (Daily.rewards :: any).Hard.coins)
		expect.equal(data.XP, (Daily.rewards :: any).Hard.xp)
		DailyRules.addCup(data, cup, DAY, Random.new(1))
		expect.falsy(DailyRules.claimChallenge(data, 4, DAY))
		expect.falsy(DailyRules.claimChallenge(data, 0.5, DAY))
		-- Minuit passe sans que Cups2 (réussi) soit récupéré : payé au tirage des nouveaux défis, rien de perdu
		DailyRules.refresh(data, DAY + 1, Random.new(1))
		local levels = Level.gain({ XP = 0, Coins = 0 }, data.XP) -- paquets des niveaux franchis en route
		expect.equal(data.Coins, (Daily.rewards :: any).Hard.coins + (Daily.rewards :: any).Easy.coins + levels)
		expect.equal(data.Challenges.Day, DAY + 1)
	end)

	t.test("défis : une Coupe sans vague survécue ne compte pas pour « Jouer 2 Coupes »", function()
		local data = withChallenges({ "Cups2", "Combo15", "Win1" })
		DailyRules.addCup(data, { wave = 1, won = false, stats = nil }, DAY, Random.new(1))
		expect.equal(data.Challenges.Progress[1], 0)
	end)

	t.test("fin de Coupe : les défis du jour avancent", function()
		local data = PlayerDataRules.template()
		PlayerDataRules.finishCup(
			data,
			{ wave = 3, won = false, score = 0, coins = 0, newArena = false },
			86400 * DAY,
			Random.new(1)
		)
		expect.equal(data.Challenges.Day, DAY)
		expect.equal(#data.Challenges.Ids, 3)
	end)

	t.test("sauvegarde abîmée : cadeau et défis illisibles repartent de zéro", function()
		local data: any = PlayerDataRules.template()
		data.Gift = { Streak = 0 / 0, Last = 3 }
		data.Challenges = { Day = 4, Ids = { "Inconnu" }, Progress = { 1 }, Claimed = { false } }
		PlayerDataRules.sanitize(data)
		expect.deepEqual(data.Gift, DailyRules.emptyGift())
		expect.equal(data.Challenges.Day, 0)
		local swapped: any = withChallenges({ "Combo15", "Grazes30", "Win1" }) -- difficultés dans le désordre
		PlayerDataRules.sanitize(swapped)
		expect.equal(swapped.Challenges.Day, 0)
		local good = withChallenges({ "Grazes30", "Combo15", "Win1" })
		PlayerDataRules.sanitize(good)
		expect.equal(good.Challenges.Day, DAY)
	end)
end
