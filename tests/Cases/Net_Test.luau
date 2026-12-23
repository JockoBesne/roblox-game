-- Tests de Shared.Net (garde des handlers serveur, remotes créés) et de Shared.Util.Check.
return function(t)
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local Net = require(ReplicatedStorage.Shared.Net)
	local Remotes = require(ReplicatedStorage.Shared.Remotes)
	local Check = require(ReplicatedStorage.Shared.Util.Check)
	local RateLimiter = require(ReplicatedStorage.Shared.Util.RateLimiter)
	local expect = t.expect

	local player = { Name = "Joueur", Parent = game } -- faux joueur encore en jeu : une table suffit à la garde

	local function alwaysAllow()
		return RateLimiter.new(1000, 1000)
	end

	local function recorder()
		local calls = {}
		return calls, function(...)
			table.insert(calls, table.pack(...))
		end
	end

	t.test("garde : un message valide atteint le handler avec ses arguments", function()
		local calls, handler = recorder()
		local guarded = Net.guard(function(x)
			return x == 42
		end, alwaysAllow(), handler)
		guarded(player, 42)
		expect.equal(#calls, 1)
		expect.equal(calls[1][1], player)
		expect.equal(calls[1][2], 42)
	end)

	t.test("garde : un message invalide est ignoré", function()
		local calls, handler = recorder()
		local guarded = Net.guard(function(x)
			return x == 42
		end, alwaysAllow(), handler)
		guarded(player, 41)
		expect.equal(#calls, 0)
	end)

	t.test("garde : une validation qui plante n'atteint pas le handler et ne propage rien", function()
		local calls, handler = recorder()
		local guarded = Net.guard(function(x)
			return x.champ == 1 -- plante si x n'est pas une table
		end, alwaysAllow(), handler)
		guarded(player, nil)
		expect.equal(#calls, 0)
	end)

	t.test("garde : seule la valeur true valide", function()
		local calls, handler = recorder()
		local guarded = Net.guard(function()
			return 1 :: any
		end, alwaysAllow(), handler)
		guarded(player)
		expect.equal(#calls, 0)
	end)

	t.test("garde : la limite de fréquence coupe l'excès", function()
		local calls, handler = recorder()
		local guarded = Net.guard(function()
			return true
		end, RateLimiter.new(0, 3), handler)
		for _ = 1, 10 do
			guarded(player)
		end
		expect.equal(#calls, 3)
	end)

	t.test("garde : un joueur déjà parti est ignoré", function()
		local calls, handler = recorder()
		local guarded = Net.guard(function()
			return true
		end, alwaysAllow(), handler)
		guarded({ Name = "Parti", Parent = nil })
		expect.equal(#calls, 0)
	end)

	t.test("tous les remotes de la liste existent", function()
		local folder = ReplicatedStorage:FindFirstChild("Remotes")
		expect.truthy(folder)
		for name in Remotes do
			local remote = folder:FindFirstChild(name)
			expect.truthy(remote and remote:IsA("RemoteEvent"))
		end
	end)

	t.test("check.vector3 refuse NaN, infini, trop long et mauvais type", function()
		expect.truthy(Check.vector3(Vector3.new(1, 0, 0), 1))
		expect.falsy(Check.vector3(Vector3.new(0 / 0, 0, 0), 1))
		expect.falsy(Check.vector3(Vector3.new(math.huge, 0, 0), math.huge))
		expect.falsy(Check.vector3(Vector3.new(2, 0, 0), 1))
		expect.falsy(Check.vector3({ X = 0, Y = 0, Z = 0 }, 1))
		expect.falsy(Check.vector3(nil, 1))
	end)

	t.test("check.direction refuse le vecteur nul et les longueurs absurdes", function()
		expect.truthy(Check.direction(Vector3.new(0, 0, -1)))
		expect.falsy(Check.direction(Vector3.zero))
		expect.falsy(Check.direction(Vector3.new(1e-30, 0, 0)))
		expect.falsy(Check.direction(Vector3.new(50, 0, 0)))
		expect.falsy(Check.direction("avant"))
	end)

	t.test("Check.integer : entier dans les bornes, rien d'autre", function()
		expect.truthy(Check.integer(1, 1, 5))
		expect.truthy(Check.integer(5, 1, 5))
		for _, bad in { 0, 6, 1.5, 0 / 0, math.huge, "1", true } :: { any } do
			expect.falsy(Check.integer(bad, 1, 5))
		end
		expect.falsy(Check.integer(nil, 1, 5))
	end)

	t.test("check.string refuse trop long et mauvais type", function()
		expect.truthy(Check.string("SwiftFeet", 32))
		expect.falsy(Check.string(string.rep("a", 33), 32))
		expect.falsy(Check.string(12, 32))
	end)
end
