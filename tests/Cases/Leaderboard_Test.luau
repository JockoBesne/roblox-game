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

	t.test("vagues infinies : un classement par arène, distinct des autres", function()
		expect.equal(Leaderboard.waveStore("Sport"), "Leaderboard_Waves_Sport_All")
		expect.equal(Leaderboard.waveStore("Inferno"), "Leaderboard_Waves_Inferno_All")
	end)

	t.test("vagues infinies : place et record du joueur", function()
		local rows = { { n = "A", u = 11, v = 40 }, { n = "B", u = 22, v = 12 } }
		expect.equal(Leaderboard.waveText(rows, 22, 12), "TOI : N°2 · VAGUE 12")
		expect.equal(Leaderboard.waveText(rows, 22, 15), "TOI : N°2 · VAGUE 15") -- le classement a du retard
		expect.equal(Leaderboard.waveText(rows, 33, 9), "TON RECORD : VAGUE 9") -- pas encore relu
		expect.equal(Leaderboard.waveText(rows, 33, 0), "JOUE POUR ENTRER AU TOP !")
		expect.equal(Leaderboard.waveText(nil, 33, 9), "TON RECORD : VAGUE 9") -- classement indisponible
		local full = {}
		for i = 1, 100 do
			full[i] = { n = "X", u = 1000 + i, v = 50 }
		end
		expect.equal(Leaderboard.waveText(full, 33, 9), "VAGUE 9 · HORS DU TOP 100")
	end)

	t.test("combos en direct : les premiers, puis moi si je suis plus loin", function()
		local function text(me: number, top: number, combos: { [number]: number }): string
			local parts = {}
			for _, row in Leaderboard.live(combos, me, top) do
				table.insert(parts, `{row.rank}:{row.userId}`)
			end
			return table.concat(parts, " ")
		end
		local combos = { [11] = 4, [22] = 90, [33] = 0, [44] = 12 }
		expect.equal(text(33, 2, combos), "1:22 2:44 4:33") -- hors du top : ma ligne en plus, avec mon vrai rang
		expect.equal(text(22, 2, combos), "1:22 2:44") -- déjà dedans : pas de doublon
		expect.equal(text(99, 2, combos), "1:22 2:44") -- éliminé ou spectateur
		expect.equal(text(11, 5, combos), "1:22 2:44 3:11 4:33") -- moins de joueurs que de places
		expect.equal(text(1, 5, { [3] = 7, [1] = 7, [2] = 7 }), "1:1 2:2 3:3") -- égalité : ordre fixe
		expect.equal(text(1, 5, {}), "")
	end)
end
