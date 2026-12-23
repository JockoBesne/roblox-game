--!strict
-- Arène libre (#224) : le joueur s'entraîne au centre de l'arène, son personnage répète le mouvement tout seul
-- (Controllers/ExerciseView). Le serveur mesure le temps ; toutes les Config.Training.StepSeconds secondes, il verse l'XP
-- AFK et les répétitions (TrainingRules.earn), jusqu'à la limite du jour.
-- - StartExercise : pose le personnage au centre et le fige (attribut ExerciseSince). StopExercise, mort ou
--   réapparition : il est libéré. Le temps pas encore payé est gardé pour l'exercice suivant sur ce serveur.
-- - ExerciseSince recule de ce temps-là : Util/Reps.live donne toujours le bon compte, sans message par répétition.
-- ponytail: moins de 15 répétitions perdues en quittant le serveur ; les sauvegarder à part si ça gêne.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Check = require(ReplicatedStorage.Shared.Util.Check)
local Config = require(ReplicatedStorage.Shared.Config)
local Daily = require(ReplicatedStorage.Shared.Daily)
local Net = require(ReplicatedStorage.Shared.Net)
local PlayerData = require(script.Parent.PlayerData)
local Reps = require(ReplicatedStorage.Shared.Util.Reps)
local Round = require(script.Parent.Round)
local TrainingRules = require(script.Parent.Training.TrainingRules)

local TICK = 0.25 -- secondes

local Exercise = { Place = "Match" } -- partie seulement (Shared/Bootstrap)

local busy: { [Player]: Model } = {} -- joueurs à l'exercice, et leur personnage figé
local unpaid: { [Player]: number } = {} -- secondes d'exercice pas encore payées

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

-- Répétitions sauvegardées et limite du jour ; `since` : le joueur est à l'exercice.
local function publish(player: Player)
	PlayerData.apply(player, function(data)
		player:SetAttribute("ExerciseReps", data.Training.Reps[theme()] or 0)
		player:SetAttribute("ExerciseLimit", TrainingRules.limited(data.Training, "Afk", Daily.day(os.time())))
		return false
	end)
	local since = workspace:GetServerTimeNow() - (unpaid[player] or 0)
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
	local root = rootOf(character)
	if root then
		root.Anchored = false
	end
	publish(player)
	local seconds = unpaid[player] or 0
	local saved = player:GetAttribute("ExerciseReps")
	if typeof(saved) == "number" and player:GetAttribute("ExerciseLimit") ~= true then
		player:SetAttribute("ExerciseReps", Reps.live(saved, 0, seconds)) -- le compte vu à l'écran ne recule pas
	end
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
	busy[player] = character
	pose(character, humanoid, root)
	root.Anchored = true
	publish(player)
end

local function pay(player: Player)
	PlayerData.apply(player, function(data)
		local xp = TrainingRules.earn(data, theme(), "Afk", Daily.day(os.time()))
		local total = player:GetAttribute("ExerciseXP")
		player:SetAttribute("ExerciseXP", (if typeof(total) == "number" then total else 0) + xp)
		return xp > 0
	end)
end

function Exercise.init()
	Net.on("StartExercise", Check.none, start, { rate = 2, burst = 4 })
	Net.on("StopExercise", Check.none, stop, { rate = 2, burst = 4 })
	Players.PlayerRemoving:Connect(function(player)
		busy[player] = nil
		unpaid[player] = nil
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
					publish(player)
				end
			end
		end
	end
end

return Exercise
