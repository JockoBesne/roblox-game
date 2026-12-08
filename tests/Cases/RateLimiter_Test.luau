-- Tests de Shared.Util.RateLimiter : rafale, recharge dans le temps, clés indépendantes.
return function(t)
	local RateLimiter = require(game:GetService("ReplicatedStorage").Shared.Util.RateLimiter)
	local expect = t.expect

	-- Horloge factice qu'on avance à la main.
	local function fakeClock()
		local clock = { now = 0 }
		return clock, function()
			return clock.now
		end
	end

	t.test("accepte une rafale puis refuse", function()
		local _, now = fakeClock()
		local limiter = RateLimiter.new(1, 3, now)
		expect.truthy(limiter.allow("a"))
		expect.truthy(limiter.allow("a"))
		expect.truthy(limiter.allow("a"))
		expect.falsy(limiter.allow("a"))
	end)

	t.test("se recharge avec le temps, sans dépasser la rafale", function()
		local clock, now = fakeClock()
		local limiter = RateLimiter.new(2, 2, now)
		limiter.allow("a")
		limiter.allow("a")
		expect.falsy(limiter.allow("a"))
		clock.now = 0.5 -- 2 par seconde : 1 jeton de plus
		expect.truthy(limiter.allow("a"))
		expect.falsy(limiter.allow("a"))
		clock.now = 100 -- longue pause : la rafale reste plafonnée à 2
		expect.truthy(limiter.allow("a"))
		expect.truthy(limiter.allow("a"))
		expect.falsy(limiter.allow("a"))
	end)

	t.test("chaque clé a son propre seau", function()
		local _, now = fakeClock()
		local limiter = RateLimiter.new(1, 1, now)
		expect.truthy(limiter.allow("a"))
		expect.falsy(limiter.allow("a"))
		expect.truthy(limiter.allow("b"))
	end)

	t.test("forget remet une clé à neuf", function()
		local _, now = fakeClock()
		local limiter = RateLimiter.new(1, 1, now)
		limiter.allow("a")
		limiter.forget("a")
		expect.truthy(limiter.allow("a"))
	end)
end
