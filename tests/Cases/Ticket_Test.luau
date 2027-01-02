-- Tests de Server.Systems.Queue.Ticket : ticket de départ commun aux serveurs du hub.
return function(t)
	local Ticket = require(game:GetService("ServerScriptService").Server.Systems.Queue.Ticket)
	local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
	local expect = t.expect
	local q = Config.Queue

	t.test("le premier ouvre un ticket et lance le compte à rebours, les suivants le rejoignent", function()
		local a = Ticket.join(nil, 100, "A")
		expect.deepEqual(a, { id = "A", endsAt = 100 + q.Duration, count = 1, prev = nil })
		local b = Ticket.join(a, 102, "B") -- un autre serveur du hub
		expect.deepEqual(b, { id = "A", endsAt = 100 + q.Duration, count = 2 })
	end)

	t.test("gel avant le départ : le suivant ouvre un ticket neuf, qui garde l'ancien jusqu'à son départ", function()
		local a = Ticket.join(nil, 0, "A")
		local gel = q.Duration - Ticket.FREEZE
		expect.truthy(Ticket.open(a, gel - 0.1))
		expect.falsy(Ticket.open(a, gel))
		local b = Ticket.join(a, gel, "B")
		expect.equal(b.id, "B")
		expect.equal(b.endsAt, gel + q.Duration)
		expect.deepEqual(b.prev, { id = "A", endsAt = q.Duration, count = 1 })
		expect.equal(Ticket.join(a, q.Duration, "C").prev, nil) -- A est parti
	end)

	t.test("première Coupe : rejoint la file ouverte, sinon départ rapide que personne ne rejoint", function()
		local a = Ticket.join(nil, 0, "A")
		expect.equal(Ticket.join(a, 1, "B", q.FirstDuration).id, "A")
		local seul = Ticket.join(nil, 0, "B", q.FirstDuration)
		expect.equal(seul.endsAt, q.FirstDuration)
		expect.truthy(q.FirstDuration < q.Duration)
		expect.falsy(Ticket.open(seul, 0))
	end)

	t.test("file entre amis : plus longue, l'ami peut encore entrer, l'heure de départ ne bouge pas", function()
		local a = Ticket.join(nil, 0, "A", q.FriendDuration)
		local b = Ticket.join(a, q.Duration, "B", q.FriendDuration) -- la file normale serait déjà partie
		expect.deepEqual(b, { id = "A", endsAt = q.FriendDuration, count = 2, prev = nil })
	end)

	t.test("plein : départ tout de suite, le suivant ouvre un ticket neuf", function()
		local s = nil
		for _ = 1, q.MaxPlayers do
			s = Ticket.join(s, 10, "A")
		end
		expect.equal(s.id, "A")
		expect.equal(s.endsAt, 10 + Ticket.FREEZE)
		expect.equal(Ticket.join(s, 10, "B").id, "B")
	end)

	t.test("quitter pendant le gel : un de moins, même heure de départ, toujours fermé", function()
		local s = Ticket.join(Ticket.join(nil, 0, "A"), 1, "x")
		local gel = q.Duration - Ticket.FREEZE
		s = Ticket.leave(s, gel + 1, "A")
		expect.deepEqual(s, { id = "A", endsAt = q.Duration, count = 1, prev = nil })
		expect.falsy(Ticket.open(s, gel + 1))
		expect.equal(Ticket.leave(s, q.Duration, "A"), nil) -- parti
	end)

	t.test("quitter : un de moins ; vidé = fermé ; ticket remplacé = rien à changer", function()
		local s = Ticket.join(Ticket.join(nil, 0, "A"), 1, "x")
		s = Ticket.leave(s, 2, "A")
		expect.deepEqual(s, { id = "A", endsAt = q.Duration, count = 1, prev = nil })
		s = Ticket.leave(s, 2.5, "A")
		expect.equal(s.count, 0)
		expect.falsy(Ticket.open(s, 3))
		expect.equal(Ticket.leave(s, 3, "A"), nil)
		expect.equal(Ticket.leave(Ticket.join(nil, 0, "C"), 1, "A"), nil)
	end)
end
