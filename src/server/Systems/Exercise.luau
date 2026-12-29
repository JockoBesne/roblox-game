--!strict
-- Arène libre (#224) : le joueur s'entraîne au centre de l'arène, son personnage répète le mouvement tout seul
-- (Controllers/ExerciseView). Le serveur mesure le temps : chaque répétition va tout de suite dans la sauvegarde (la barre
-- aussi, donc : son palier vient des répétitions), et l'XP AFK est versée toutes les Config.Training.StepSeconds
-- secondes (TrainingRules.earn), jusqu'à la limite du jour. Les répétitions, elles, comptent sans limite.
-- - L'exercice commence tout seul dès l'arrivée (décision de Paul, 29/12/2026 : se promener dans l'arène vide ne sert à
--   rien) : personnage posé au centre et figé (attribut ExerciseSince). Mort : il reprend à la réapparition, et le temps
--   pas encore payé est gardé. Pour sortir : bouton HUB (Controllers/Replay).
-- - ExerciseSince : début de la répétition en cours (Util/Reps.live).
-- - ExerciseHit : un orbe cliqué (Controllers/ExerciseGame) = des répétitions en plus, jamais d'XP. Le serveur ne voit
--   pas les orbes : il limite seulement leur fréquence ; tricher ne ferait gagner que du décor.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AdminState = require(script.Parent.Parent.AdminState)
local Check = require(ReplicatedStorage.Shared.Util.Check)
local Config = require(ReplicatedStorage.Shared.Config)
local Daily = require(ReplicatedStorage.Shared.Daily)
local Net = require(ReplicatedStorage.Shared.Net)
local PlayerData = require(script.Parent.PlayerData)
local Reps = require(ReplicatedStorage.Shared.Util.Reps)
local Round = require(script.Parent.Round)
local TrainingRules = require(script.Parent.Training.TrainingRules)

local TICK = 0.25 -- secondes
local APPEARANCE = 5 -- s d'attente au plus de l'avatar : posé avant, il aurait les pieds dans le sol ou en l'air

local Exercise = { Place = "Match" } -- partie seulement (Shared/Bootstrap)

local busy: { [Player]: Model } = {} -- joueurs à l'exercice, et leur personnage figé
local unpaid: { [Player]: number } = {} -- secondes d'exercice pas encore payées
local seen: { [Player]: { character: Model, at: number } } = {} -- personnage pas encore à l'exercice, et depuis quand
local moving: { [Player]: number } = {} -- secondes depuis la dernière répétition comptée
local games: { [Player]: Reps.Game } = {} -- jauge de furie

local function theme(): string
	return Config.Arena.Order[Round.getState().arena]
end

local function rootOf(character: Model): BasePart?
	local root = character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function alive(character: Model): Humanoid?
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	return if humanoid and humanoid.Health > 0 then humanoid else nil
end

local function total(player: Player): number
	local reps = player:GetAttribute("ExerciseReps")
	return if typeof(reps) == "number" then reps else 0
end

-- Répétitions sauvegardées et limite du jour ; `since` : le joueur est à l'exercice.
local function publish(player: Player)
	PlayerData.apply(player, function(data)
		player:SetAttribute("ExerciseReps", data.Training.Reps[theme()] or 0)
		player:SetAttribute("ExerciseLimit", TrainingRules.limited(data.Training, "Afk", Daily.day(os.time())))
		return false
	end)
	local since = workspace:GetServerTimeNow() - (moving[player] or 0)
	player:SetAttribute("ExerciseSince", if busy[player] then since else nil)
end

-- Au centre du sol, debout, tourné comme maintenant.
local function pose(character: Model, humanoid: Humanoid, root: BasePart)
	local arena = workspace:FindFirstChild("Arena")
	local floor = arena and arena:FindFirstChild("Floor")
	if not (floor and floor:IsA("BasePart")) then
		return
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { floor }
	local hit = workspace:Raycast(floor.Position + Vector3.new(0, 50, 0), Vector3.new(0, -100, 0), params)
	if hit then
		local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
		local at = hit.Position + Vector3.new(0, humanoid.HipHeight + root.Size.Y / 2, 0)
		character:PivotTo(CFrame.lookAlong(at, if look.Magnitude > 0.01 then look.Unit else Vector3.zAxis))
	end
end

local function stop(player: Player)
	local character = busy[player]
	if not character then
		return
	end
	busy[player] = nil
	games[player] = nil
	player:SetAttribute("ExerciseEnergy", 0)
	player:SetAttribute("ExerciseFury", 0)
	local root = rootOf(character)
	if root then
		root.Anchored = false
	end
	moving[player] = nil
	publish(player)
end

local function start(player: Player)
	local character = player.Character
	local humanoid = character and alive(character)
	local root = character and rootOf(character)
	if not Round.isFree() or busy[player] or not (character and humanoid and root) then
		return
	end
	if player:GetAttribute("XP") == nil or not Config.Training.Free.Arenas[theme()] then
		return -- sauvegarde pas encore chargée, ou exercice pas prêt
	end
	local waiting = seen[player]
	if not waiting or waiting.character ~= character then
		seen[player] = { character = character, at = os.clock() }
		return -- au tour suivant : Systems/Round vient de poser le personnage à son point de départ
	end
	if not player:HasAppearanceLoaded() and os.clock() - waiting.at < APPEARANCE then
		return
	end
	seen[player] = nil
	busy[player] = character
	games[player] = { energy = 0, furyUntil = 0, streak = 0 }
	pose(character, humanoid, root)
	root.Anchored = true
	publish(player)
end

local function pay(player: Player)
	if AdminState.used[player] then
		return
	end
	PlayerData.apply(player, function(data)
		local xp = TrainingRules.earn(data, theme(), "Afk", Daily.day(os.time()))
		local before = player:GetAttribute("ExerciseXP")
		player:SetAttribute("ExerciseXP", (if typeof(before) == "number" then before else 0) + xp)
		return xp > 0
	end)
end

local function addReps(player: Player, reps: number)
	if AdminState.used[player] then
		return
	end
	PlayerData.apply(player, function(data)
		TrainingRules.addReps(data, theme(), reps)
		return false
	end)
end

local function hit(player: Player, perfect: boolean)
	local run = games[player]
	if not run then
		return
	end
	addReps(player, Reps.hit(theme(), run, workspace:GetServerTimeNow(), perfect, total(player)))
	player:SetAttribute("ExerciseEnergy", run.energy)
	player:SetAttribute("ExerciseFury", run.furyUntil)
	publish(player)
end

function Exercise.init()
	Net.on("ExerciseHit", Check.boolean, hit, { rate = 1 / Config.Training.Free.HitEvery[1], burst = 2 })
	Players.PlayerRemoving:Connect(function(player)
		busy[player] = nil
		seen[player] = nil
		games[player] = nil
		unpaid[player] = nil
		moving[player] = nil
	end)
end

function Exercise.start()
	while true do
		local dt = task.wait(TICK)
		if Round.isFree() then
			for _, player in Players:GetPlayers() do
				if player:GetAttribute("ExerciseReps") == nil then
					publish(player) -- dès que la sauvegarde est chargée : l'écran montre le total et le matériel
				end
				start(player) -- sans effet s'il y est déjà
			end
			for player, character in table.clone(busy) do
				if player.Character ~= character or not alive(character) then
					stop(player)
					continue
				end
				unpaid[player] = (unpaid[player] or 0) + dt
				if unpaid[player] >= Config.Training.StepSeconds then
					unpaid[player] -= Config.Training.StepSeconds
					pay(player)
				end
				local time = (moving[player] or 0) + dt
				local seconds = Reps.seconds(theme(), total(player))
				local done = time // seconds
				moving[player] = time - done * seconds
				if done > 0 then
					addReps(player, done)
					publish(player)
				end
			end
		end
	end
end

return Exercise
