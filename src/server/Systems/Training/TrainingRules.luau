--!strict
-- Règles pures de l'entraînement (#224) : XP versée, limite par jour, record de vagues par arène.
-- Réglages : Config.Training. Testé dans tests/Cases/TrainingRules_Test.luau.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Level = require(ReplicatedStorage.Shared.Util.Level)
local Pass = require(ReplicatedStorage.Shared.Pass)
local PassRules = require(script.Parent.Parent.Pass.PassRules)

export type Kind = "Play" | "Afk"
export type Data = {
	Day: number, -- jour (Daily.day) des secondes ci-dessous
	Play: number, -- secondes d'entraînement déjà payées ce jour-là, en jeu…
	Afk: number, -- …et en AFK
	Best: { [string]: number }, -- meilleure vague atteinte, par Theme d'arène
	Reps: { [string]: number }, -- répétitions de l'arène libre, par Theme d'arène
}

local TrainingRules = {}

function TrainingRules.empty(): Data
	return { Day = 0, Play = 0, Afk = 0, Best = {}, Reps = {} }
end

local function count(value: any): number
	return if typeof(value) == "number" and value >= 0 and value < math.huge then math.floor(value) else 0
end

-- Champ Training d'une sauvegarde : absent ou abîmé, il repart de ses valeurs de départ, champ par champ.
function TrainingRules.sanitize(raw: any)
	local old = if typeof(raw.Training) == "table" then raw.Training else {}
	local clean = { Day = count(old.Day), Play = count(old.Play), Afk = count(old.Afk), Best = {}, Reps = {} }
	for _, field in { "Best", "Reps" } do
		local saved = if typeof(old[field]) == "table" then old[field] else {}
		for _, theme in Config.Arena.Order do
			local value = count(saved[theme])
			if value > 0 then
				(clean :: any)[field][theme] = value
			end
		end
	end
	raw.Training = clean
end

-- Vrai si la limite du jour est atteinte pour cette activité.
function TrainingRules.limited(training: Data, kind: Kind, today: number): boolean
	local c = Config.Training
	return training.Day == today and training[kind] + c.StepSeconds > c.DailySeconds
end

-- Répétitions de l'arène libre (mouvement ou orbes cliqués), sans limite par jour : elles ne donnent que du décor.
function TrainingRules.addReps(data: { Training: Data }, theme: string, reps: number)
	local training = data.Training
	training.Reps[theme] = (training.Reps[theme] or 0) + reps
end

-- Compte Config.Training.StepSeconds secondes de plus aujourd'hui. Faux si la limite du jour est déjà atteinte.
-- `today` : Daily.day(os.time()).
function TrainingRules.spend(training: Data, kind: Kind, today: number): boolean
	if training.Day ~= today then
		training.Day, training.Play, training.Afk = today, 0, 0
	end
	if TrainingRules.limited(training, kind, today) then
		return false
	end
	training[kind] += Config.Training.StepSeconds
	return true
end

-- Arène libre : verse l'XP de Config.Training.StepSeconds secondes, multipliée avec le passe Or (Pass.perks.Afk).
-- Renvoie l'XP ajoutée, 0 une fois la limite atteinte.
function TrainingRules.afk(
	data: { XP: number, Coins: number, Training: Data, Pass: Pass.State },
	theme: string,
	today: number
): number
	local rate = Config.Training.AfkPerMinute[theme]
	if not rate or not TrainingRules.spend(data.Training, "Afk", today) then
		return 0
	end
	local xp = math.floor(rate * Config.Training.StepSeconds / 60)
		* (if PassRules.gold(data) then Pass.perks.Afk else 1)
	Level.gain(data, xp)
	return xp
end

-- Vagues infinies : XP de `points` marqués pendant la vague `wave`, dans l'arène de rang `arena`. Comme en Coupe
-- (PlayerDataRules.cupXP) : score × arène, et davantage après la vague Endless.FromWave.
function TrainingRules.waveXP(arena: number, wave: number, points: number): number
	local c = Config.Training
	local multiplier = Config.Level.ArenaMultiplier[arena] + (if wave > c.Endless.FromWave then c.EndlessBonus else 0)
	return math.max(math.floor(points), 0) * multiplier
end

-- Vague atteinte dans l'arène `theme` : vrai si le record est battu.
function TrainingRules.record(training: Data, theme: string, wave: number): boolean
	if wave <= (training.Best[theme] or 0) then
		return false
	end
	training.Best[theme] = wave
	return true
end

return TrainingRules
