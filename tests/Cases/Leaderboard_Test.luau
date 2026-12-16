-- Tests de Shared.Util.Leaderboard : règles des classements mondiaux (GAME.md, sections 4 et 7).
return function(t)
	local Leaderboard = require(game:GetService("ReplicatedStorage").Shared.Util.Leaderboard)
	local expect = t.expect

	local MONDAY = 1797206400 -- lundi 14 décembre 2026, 0 h UTC

	t.test("semaine : change le lundi à 0 h UTC, pas avant", function()
		expect.equal(Leaderboard.week(MONDAY), 2972)
		expect.equal(Leaderboard.week(MONDAY - 1), 2971)
		expect.equal(Leaderboard.week(MONDAY + 7 * 86400 - 1), 2972)
		expect.equal(Leaderboard.week(MONDAY + 7 * 86400), 2973)
	end)

	t.test("nom du classement : un pour tous les temps, un par semaine", function()
		expect.equal(Leaderboard.storeName("BestScore", "All", MONDAY), "Leaderboard_BestScore_All")
		expect.equal(Leaderboard.storeName("Wins", "Week", MONDAY), "Leaderboard_Wins_W2972")
		expect.equal(Leaderboard.storeName("Wins", "Week", MONDAY - 1), "Leaderboard_Wins_W2971")
	end)

	t.test("rangs d'après la page triée, clés invalides ignorées", function()
		local ranks = Leaderboard.ranks({
			{ key = "111", value = 900 },
			{ key = "abc", value = 800 },
			{ key = "222", value = 700 },
		})
		expect.equal(ranks[111], 1)
		expect.equal(ranks[222], 3)
		expect.equal(ranks[333], nil)
	end)

	t.test("ligne du bas : rang, hors top 100, ou indisponible", function()
		expect.equal(Leaderboard.rankText(57), "Toi : n°57")
		expect.equal(Leaderboard.rankText(0), "Pas encore dans le top 100")
		expect.equal(Leaderboard.rankText(nil), "—")
	end)
end
