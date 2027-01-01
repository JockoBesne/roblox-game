--!strict
-- Réglage « Effets » (menu Réglages), partie calcul : quand Auto passe en Basse, et combien de particules y restent.
-- Appliqué par Controllers/Quality. Testé dans tests/Cases/Quality_Test.

local Quality = {}

-- Auto. Un téléphone bloqué à 30 images par seconde (économie d'énergie) ne doit pas être pris pour un téléphone qui rame.
Quality.BAD = 26 -- images par seconde : en dessous, la seconde est mauvaise
Quality.GOOD = 29 -- à partir de là, on repart de zéro ; entre les deux, la seconde ne compte pas
Quality.SECONDS = 8 -- mauvaises secondes, sans une bonne au milieu, avant de passer en Basse
Quality.WARMUP = 10 -- s ignorées après une arrivée, un chargement, une téléportation ou un retour dans le jeu
Quality.GAP = 1 -- s : une image plus longue est une coupure (appli en arrière-plan), pas un jeu qui rame

-- Basse.
local SHARE = 0.4 -- part des particules gardée
local ALIVE = 1.5 -- particules en vie qui restent toujours, s'il y en avait autant : une grande image continue ne clignote pas
local BURST = 3 -- pareil pour un éclat : une gerbe de 1 à 3 est une grande image, pas de la poussière

export type Watch = { wait: number, time: number, frames: number, bad: number }

function Quality.watch(): Watch
	return { wait = Quality.WARMUP, time = 0, frames = 0, bad = 0 }
end

-- Une image de `dt` secondes vient de passer. Vrai : le jeu rame depuis assez longtemps pour passer en Basse.
-- `ignore` : chargement, fenêtre en arrière-plan.
function Quality.step(watch: Watch, dt: number, ignore: boolean): boolean
	if ignore or dt > Quality.GAP then
		watch.wait, watch.time, watch.frames, watch.bad = Quality.WARMUP, 0, 0, 0
		return false
	end
	if watch.wait > 0 then
		watch.wait -= dt
		return false
	end
	watch.time += dt
	watch.frames += 1
	if watch.time < 1 then
		return false
	end
	local fps = watch.frames / watch.time
	watch.time, watch.frames = 0, 0
	if fps < Quality.BAD then
		watch.bad += 1
	elseif fps >= Quality.GOOD then
		watch.bad = 0
	end
	return watch.bad >= Quality.SECONDS
end

-- Particules par seconde en Basse, pour un émetteur dont la particule la plus courte vit `life` secondes.
function Quality.rate(rate: number, life: number): number
	return math.max(rate * SHARE, math.min(rate, ALIVE / math.max(life, 0.01)))
end

-- Particules d'un éclat (ParticleEmitter:Emit) en Basse.
function Quality.count(count: number): number
	return math.max(math.ceil(count * SHARE), math.min(count, BURST))
end

return Quality
