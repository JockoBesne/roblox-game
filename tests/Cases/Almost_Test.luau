-- Tests de ReplicatedStorage.Shared.Util.Almost : l'objectif montré après une Coupe perdue.
return function(t)
	local Almost = require(game:GetService("ReplicatedStorage").Shared.Util.Almost)

	local function goal(wave, won, best)
		local kind, count = Almost.goal(wave, won, best)
		return `{kind} {count}`
	end

	t.test("record proche, puis arène proche, puis vague suivante ; rien après une victoire", function()
		t.expect.equal(goal(7, false, 9), "Record 2")
		t.expect.equal(goal(9, false, 20), "Arena 2")
		t.expect.equal(goal(5, false, 8), "Arena 1")
		t.expect.equal(goal(6, false, 6), "Next 7")
		t.expect.equal(goal(24, false, 24), "Next 25")
		t.expect.equal(goal(25, true, 25), "nil 0")
	end)
end
