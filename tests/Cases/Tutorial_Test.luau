-- Tests de ReplicatedStorage.Shared.Tutorial : étapes dans l'ordre, bouton Passer.
local ServerScriptService = game:GetService("ServerScriptService")
local PlayerDataRules = require(ServerScriptService.Server.Systems.PlayerData.PlayerDataRules)
local Tutorial = require(game:GetService("ReplicatedStorage").Shared.Tutorial)

return function(t)
	t.test("les étapes se suivent, sans en sauter ni en refaire", function()
		local done = 0
		for _, step in Tutorial.steps do
			t.expect.equal(Tutorial.advance(done, "Done") == nil, step ~= "Done")
			done = Tutorial.advance(done, step)
		end
		t.expect.equal(done, #Tutorial.steps)
		t.expect.equal(Tutorial.advance(done, "Done"), nil)
		t.expect.equal(Tutorial.advance(1, "Start"), nil)
		t.expect.equal(Tutorial.advance(0, "nimporte"), nil)
	end)

	t.test("Passer termine le tuto une fois commencé", function()
		t.expect.equal(Tutorial.advance(0, "Skip"), nil)
		t.expect.equal(Tutorial.advance(1, "Skip"), #Tutorial.steps)
		t.expect.equal(Tutorial.advance(3, "Skip"), #Tutorial.steps)
	end)

	t.test("défi final : la note récompense tous les gestes et aucune touche", function()
		t.expect.equal(Tutorial.grade(0, 4), "S")
		t.expect.equal(Tutorial.grade(1, 4), "A")
		t.expect.equal(Tutorial.grade(0, 3), "A")
		t.expect.equal(Tutorial.grade(3, 2), "B")
		t.expect.equal(Tutorial.grade(0, 1), "C")
		t.expect.equal(Tutorial.grade(9, 4), "C")
	end)

	t.test("sauvegarde : tuto pour un nouveau joueur, jamais pour celui qui a déjà joué", function()
		local new, old = PlayerDataRules.template(), PlayerDataRules.template()
		old.RoundsPlayed = 3
		PlayerDataRules.sanitize(new)
		PlayerDataRules.sanitize(old)
		t.expect.equal(new.Tutorial, 0)
		t.expect.equal(old.Tutorial, 2)
	end)

	t.test("sauvegarde : un passage à l'AFK FARM finit la visite des portails", function()
		local toured, waiting, early =
			PlayerDataRules.template(), PlayerDataRules.template(), PlayerDataRules.template()
		toured.Tutorial, waiting.Tutorial, early.Tutorial = 2, 2, 1
		toured.Training.Reps = { Sport = 5 }
		early.Training.Reps = { Sport = 5 }
		PlayerDataRules.sanitize(toured)
		PlayerDataRules.sanitize(waiting)
		PlayerDataRules.sanitize(early)
		t.expect.equal(toured.Tutorial, 3)
		t.expect.equal(waiting.Tutorial, 2)
		t.expect.equal(early.Tutorial, 1)
	end)
end
