--!strict
-- Limite de fréquence « seau de jetons » : `burst` appels d'un coup, puis `ratePerSecond` en continu.
-- Une clé par émetteur (en pratique : le Player). `clock` est remplaçable pour les tests.

export type RateLimiter = {
	allow: (key: any) -> boolean,
	forget: (key: any) -> (),
}

local RateLimiter = {}

function RateLimiter.new(ratePerSecond: number, burst: number, clock: (() -> number)?): RateLimiter
	local now = clock or os.clock
	local buckets: { [any]: { tokens: number, last: number } } = {}

	local function allow(key: any): boolean
		local t = now()
		local bucket = buckets[key]
		if not bucket then
			bucket = { tokens = burst, last = t }
			buckets[key] = bucket
		end
		bucket.tokens = math.min(burst, bucket.tokens + (t - bucket.last) * ratePerSecond)
		bucket.last = t
		if bucket.tokens < 1 then
			return false
		end
		bucket.tokens -= 1
		return true
	end

	local function forget(key: any)
		buckets[key] = nil
	end

	return { allow = allow, forget = forget }
end

return RateLimiter
