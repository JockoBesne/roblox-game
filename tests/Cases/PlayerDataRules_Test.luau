local ServerScriptService = game:GetService("ServerScriptService")
local Daily = require(game:GetService("ReplicatedStorage").Shared.Daily)
local Level = require(game:GetService("ReplicatedStorage").Shared.Util.Level)
local DailyRules = require(ServerScriptService.Server.Systems.Daily.DailyRules)
local PlayerDataRules = require(ServerScriptService.Server.Systems.PlayerData.PlayerDataRules)
local RunStatsRules = require(ServerScriptService.Server.Systems.RunStats.RunStatsRules)

return function(t)
	t.test("une nouvelle sauvegarde part de zéro et chaque copie est indépendante", function()
		local a, b = PlayerDataRules.template(), PlayerDataRules.template()
		a.Coins = 10
		t.expect.equal(b.Coins, 0)
		t.expect.equal(b.RoundsPlayed + b.Wins + b.BestWave, 0)
	end)

	t.test("reçus : chacun une seule fois, les plus vieux oubliés, valeurs abîmées retirées", function()
		local data = PlayerDataRules.template()
		t.expect.equal(PlayerDataRules.receive(data, "a"), true)
		t.expect.equal(PlayerDataRules.receive(data, "a"), false)
		for i = 1, 100 do
			PlayerDataRules.receive(data, "r" .. i)
		end
		t.expect.equal(#data.Receipts, 100)
		t.expect.equal(PlayerDataRules.receive(data, "r1"), false);
		(data :: any).Receipts = { "x", 3, "y" }
		PlayerDataRules.sanitize(data)
		t.expect.equal(#data.Receipts, 2)
	end)

	t.test("pièces : seuls les montants positifs et finis comptent", function()
		local data = PlayerDataRules.template()
		PlayerDataRules.addCoins(data, 12)
		PlayerDataRules.addCoins(data, -50)
		PlayerDataRules.addCoins(data, 0 / 0)
		PlayerDataRules.addCoins(data, math.huge)
		PlayerDataRules.addCoins(data, 2.9)
		t.expect.equal(data.Coins, 14)
	end)

	t.test("fin de manche : manches, meilleure vague gardée, victoires", function()
		local data = PlayerDataRules.template()
		PlayerDataRules.recordRound(data, 8, false)
		PlayerDataRules.recordRound(data, 3, false)
		PlayerDataRules.recordRound(data, 25, true)
		t.expect.equal(data.RoundsPlayed, 3)
		t.expect.equal(data.BestWave, 25)
		t.expect.equal(data.Wins, 1)
	end)

	t.test("reconnexion : une vraie sauvegarde revient identique, succès, titre et vitrine compris", function()
		local HttpService = game:GetService("HttpService")
		local now = os.time() -- vraies dates : plus d'un milliard de secondes
		local data = PlayerDataRules.template()
		data.XPVersion = 1
		data.XP = 5e6
		data.Tutorial = 2 -- a déjà joué
		data.Coins = 12345
		data.Achievements = { NPC = now - 86400, LockedIn = now, Wave5 = now }
		data.Progress = { Wave = 12, Grazes = 340, Streak = 2 }
		data.Title = "LockedIn"
		data.Showcase = { "Wave5", "", "NPC" }
		data.CardBorder = 90
		data.BarBorder = 10
		data.AvatarBorder = 30
		data.Owned = { InkStroke = true }
		data.Equipped = { Trails = "InkStroke" }
		data.Settings.Volume = 0.3
		PlayerDataRules.finishCup(data, { wave = 12, won = false, score = 900, coins = 40, newArena = true }, now)
		DailyRules.claimGift(data, Daily.day(now))
		local saved = HttpService:JSONEncode(data)
		for _ = 1, 3 do
			data = HttpService:JSONDecode(HttpService:JSONEncode(data))
			PlayerDataRules.sanitize(data)
		end
		t.expect.deepEqual(data, HttpService:JSONDecode(saved))
		t.expect.equal(data.Title, "LockedIn")
	end)

	t.test("sauvegarde abîmée : les champs du mauvais type repartent de zéro, les autres sont gardés", function()
		local data = PlayerDataRules.template() :: any
		data.Coins = "beaucoup"
		data.Wins = 0 / 0
		data.BestWave = 7
		PlayerDataRules.sanitize(data)
		t.expect.equal(data.Coins, 0)
		t.expect.equal(data.Wins, 0)
		t.expect.equal(data.BestWave, 7)
	end)

	t.test(
		"bordures : débloquées seulement, carte et barre séparées ; abîmées, elles suivent le niveau",
		function()
			local data = PlayerDataRules.template()
			data.XPVersion = 1
			data.XP = Level.xpAt(110)
			t.expect.truthy(PlayerDataRules.setBorder(data, "CardBorder", 90))
			t.expect.falsy(PlayerDataRules.setBorder(data, "CardBorder", 90)) -- rien ne change
			t.expect.truthy(PlayerDataRules.setBorder(data, "AvatarBorder", 100))
			t.expect.falsy(PlayerDataRules.setBorder(data, "AvatarBorder", 105)) -- pas une bordure
			t.expect.falsy(PlayerDataRules.setBorder(data, "BarBorder", 150)) -- pas atteinte
			t.expect.falsy(PlayerDataRules.setBorder(data, "BarBorder", 0 / 0))
			t.expect.falsy(PlayerDataRules.setBorder(data, "Coins", 100)) -- un autre champ de la sauvegarde
			t.expect.equal(data.Coins, 0)
			PlayerDataRules.sanitize(data)
			t.expect.equal(data.CardBorder, 90)
			t.expect.equal(data.BarBorder, 0)
			t.expect.equal(data.AvatarBorder, 100)
			data.BarBorder, data.AvatarBorder = 500, 450
			PlayerDataRules.sanitize(data)
			t.expect.equal(data.BarBorder, 0)
			t.expect.equal(data.AvatarBorder, 0)
		end
	)

	t.test("arène atteinte : on garde la plus loin, valeurs absurdes ignorées", function()
		local data = PlayerDataRules.template()
		PlayerDataRules.recordArena(data, 3)
		PlayerDataRules.recordArena(data, 1)
		PlayerDataRules.recordArena(data, 0 / 0)
		PlayerDataRules.recordArena(data, -2)
		t.expect.equal(data.BestArena, 3)
	end)

	t.test("sauvegarde abîmée : objets possédés et équipés nettoyés", function()
		local data: any = PlayerDataRules.template()
		data.Owned = { InkStroke = true, Bad = 5, [3] = true }
		data.Equipped = { Trails = "InkStroke", Auras = 7 }
		data.BestArena = "x"
		PlayerDataRules.sanitize(data)
		t.expect.deepEqual(data.Owned, { InkStroke = true })
		t.expect.deepEqual(data.Equipped, { Trails = "InkStroke" })
		t.expect.equal(data.BestArena, 0)
		t.expect.falsy(PlayerDataRules.template().Owned == PlayerDataRules.template().Owned)
	end)

	t.test("arène atteinte : vrai seulement pour une arène nouvelle", function()
		local data = PlayerDataRules.template()
		t.expect.truthy(PlayerDataRules.recordArena(data, 2))
		t.expect.falsy(PlayerDataRules.recordArena(data, 2))
		t.expect.falsy(PlayerDataRules.recordArena(data, 1))
	end)

	t.test("fin de Coupe, éliminé : XP = score × arène atteinte, record et récap à montrer", function()
		local data = PlayerDataRules.template()
		PlayerDataRules.finishCup(data, { wave = 8, won = false, score = 7300, coins = 95, newArena = true })
		t.expect.equal(data.XP, 7300 * 2)
		t.expect.equal(data.BestScore, 7300)
		t.expect.equal(data.RoundsPlayed, 1)
		t.expect.deepEqual(data.LastRun, {
			Arena = 2,
			Wave = 8,
			Won = false,
			Score = 7300,
			Coins = 95,
			XP = 14600,
			NewRecord = true,
			NewArena = true,
			Stats = RunStatsRules.empty(), -- pas de statistiques reçues : tout à zéro
			Seen = false,
		})
	end)

	t.test("fin de Coupe : les statistiques de la partie vont dans le récap, nettoyées", function()
		local data = PlayerDataRules.template()
		local stats = RunStatsRules.empty()
		stats.Time = 312
		stats.BestCombo = 14
		stats.Grazes = 58
		stats.Dashes = 0 / 0 -- abîmé : 0
		PlayerDataRules.finishCup(
			data,
			{ wave = 8, won = false, score = 10, coins = 5, newArena = false, stats = stats }
		)
		t.expect.equal(data.LastRun.Stats.Time, 312)
		t.expect.equal(data.LastRun.Stats.BestCombo, 14)
		t.expect.equal(data.LastRun.Stats.Grazes, 58)
		t.expect.equal(data.LastRun.Stats.Dashes, 0)
		t.expect.equal(PlayerDataRules.cupXP(8, false, 10), data.LastRun.XP)
	end)

	t.test("vieille sauvegarde sans statistiques : récap gardé, statistiques à zéro", function()
		local data: any = PlayerDataRules.template()
		data.LastRun = {
			Arena = 2,
			Wave = 8,
			Won = false,
			Score = 7300,
			Coins = 95,
			XP = 90,
			NewRecord = true,
			NewArena = false,
			Seen = false,
		}
		PlayerDataRules.sanitize(data)
		t.expect.equal(data.LastRun.Wave, 8)
		t.expect.equal(data.LastRun.Score, 7300)
		t.expect.falsy(data.LastRun.Seen) -- toujours à montrer
		t.expect.deepEqual(data.LastRun.Stats, RunStatsRules.empty())
	end)

	t.test("sauvegarde abîmée : statistiques du récap nettoyées une par une", function()
		local data: any = PlayerDataRules.template()
		data.LastRun.Stats = { Time = -1, Jumps = 12, Hits = "x" }
		PlayerDataRules.sanitize(data)
		t.expect.equal(data.LastRun.Stats.Time, 0)
		t.expect.equal(data.LastRun.Stats.Jumps, 12)
		t.expect.equal(data.LastRun.Stats.Hits, 0)
		t.expect.equal(data.LastRun.Stats.Cards, 0)
	end)

	t.test("fin de Coupe gagnée : XP = score × 6 ; score plus bas : pas de record", function()
		local data = PlayerDataRules.template()
		data.BestScore = 99999
		PlayerDataRules.finishCup(data, { wave = 25, won = true, score = 28000, coins = 900, newArena = false })
		t.expect.equal(data.XP, 28000 * 6)
		t.expect.equal(data.BestScore, 99999)
		t.expect.equal(data.Wins, 1)
		t.expect.equal(data.LastRun.Arena, 5)
		t.expect.falsy(data.LastRun.NewRecord)
		t.expect.equal(data.LastRun.XP, 28000 * 6)
	end)

	t.test("ancienne courbe d'XP : le joueur garde son niveau, converti une seule fois", function()
		local data = PlayerDataRules.template()
		data.XP = 1620 -- niveau 10 sur l'ancienne courbe
		PlayerDataRules.sanitize(data)
		t.expect.equal(Level.of(data.XP), 10)
		local converted = data.XP
		PlayerDataRules.sanitize(data)
		t.expect.equal(data.XP, converted)
	end)

	t.test("éliminé à la vague 1 = 0 XP (pas de Coupe payée sans vague survécue)", function()
		local data = PlayerDataRules.template()
		PlayerDataRules.finishCup(data, { wave = 1, won = false, score = 0, coins = 0, newArena = false })
		t.expect.equal(PlayerDataRules.cupXP(1, false, 900), 0) -- même avec des figures
		t.expect.equal(data.XP, 0)
		t.expect.equal(data.LastRun.XP, 0)
		t.expect.equal(data.LastRun.Arena, 1)
		t.expect.falsy(data.LastRun.NewRecord)
	end)

	t.test("sauvegarde abîmée : récap illisible remplacé par un récap vide déjà vu", function()
		local data: any = PlayerDataRules.template()
		data.LastRun = { Arena = 2, Wave = "x" }
		data.XP = 0 / 0
		data.Coins = math.huge
		data.BestScore = -500
		data.Wins = 4
		PlayerDataRules.sanitize(data)
		t.expect.equal(data.XP, 0)
		t.expect.equal(data.Coins, 0)
		t.expect.equal(data.BestScore, 0)
		t.expect.equal(data.Wins, 4)
		t.expect.equal(data.LastRun.Wave, 0)
		t.expect.truthy(data.LastRun.Seen)
	end)

	t.test("couronne : gardée après une Coupe gagnée, retirée après la suivante", function()
		local data = PlayerDataRules.template()
		local cup = { wave = 8, won = false, score = 0, coins = 0, newArena = false, crown = true }
		PlayerDataRules.finishCup(data, cup)
		t.expect.truthy(data.Crown)
		cup.crown = false
		PlayerDataRules.finishCup(data, cup)
		t.expect.falsy(data.Crown)
	end)

	t.test(
		"carte publique : niveau, bordure, titre, vitrine et chiffres ; sauvegarde vide ou abîmée comprise",
		function()
			local data = PlayerDataRules.template()
			data.XPVersion = 1
			data.XP = Level.xpAt(20)
			data.CardBorder = 10
			data.AvatarBorder = 20
			data.Wins, data.BestWave = 3, 12
			data.Progress.BestCombo = 40
			PlayerDataRules.sanitize(data)
			local card = PlayerDataRules.card(data)
			t.expect.equal(card.l, 20)
			t.expect.equal(card.b, 10)
			t.expect.equal(card.a, 20)
			t.expect.equal(table.concat(card.k, " "), "3 40 12")
			card.s[1] = "x"
			t.expect.equal(data.Showcase[1], "") -- une copie : la sauvegarde ne bouge pas

			local broken: any = { XP = "beaucoup", Title = 5, Showcase = "rien" }
			PlayerDataRules.sanitize(broken)
			local empty = PlayerDataRules.card(broken)
			t.expect.equal(empty.l, 1)
			t.expect.equal(empty.t, "")
			t.expect.equal(table.concat(empty.k, " "), "0 0 0")
		end
	)

	t.test("un ami sur le serveur : +10 % d'XP, à l'entier", function()
		t.expect.equal(PlayerDataRules.withBonus(105, true), 115)
		t.expect.equal(PlayerDataRules.withBonus(105, false), 105)
	end)

	t.test("passe Or : +20 % d'XP en fin de Coupe, ajoutés au bonus ami ; rien sans vague survécue", function()
		local Pass = require(game:GetService("ReplicatedStorage").Shared.Pass)
		t.expect.equal(PlayerDataRules.withBonus(105, false, true), 126)
		t.expect.equal(PlayerDataRules.withBonus(1000, true, true), 1300)
		local data = PlayerDataRules.template()
		data.Pass.Season, data.Pass.Gold = Pass.season, true
		PlayerDataRules.finishCup(data, { wave = 8, won = false, score = 1000, coins = 0, newArena = false })
		t.expect.equal(data.XP, 2400)
		t.expect.equal(data.LastRun.XP, 2400)
		t.expect.equal(PlayerDataRules.cupXP(1, false, 500, false, true), 0)
	end)
end
