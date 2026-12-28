--!strict
-- Règles pures de l'entraînement (#224) : XP versée, limite par jour, record de vagues par arène.
-- Réglages : Config.Training. Testé dans tests/Cases/TrainingRules_Test.luau.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Level = require(ReplicatedStorage.Shared.Util.Level)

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

-- Verse l'XP de Config.Training.StepSeconds secondes dans l'arène `theme`. Renvoie l'XP ajoutée, 0 une fois la limite
-- du jour atteinte. `today` : Daily.day(os.time()).
function TrainingRules.earn(
	data: { XP: number, Coins: number, Training: Data },
	theme: string,
	kind: Kind,
	today: number
): number
	local c = Config.Training
	local rates = c.XPPerMinute[theme]
	if not rates then
		return 0
	end
	local training = data.Training
	if training.Day ~= today then
		training.Day, training.Play, training.Afk = today, 0, 0
	end
	if TrainingRules.limited(training, kind, today) then
		return 0
	end
	training[kind] += c.StepSeconds
	local xp = math.floor(rates[kind] * c.StepSeconds / 60)
	Level.gain(data, xp)
	return xp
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
