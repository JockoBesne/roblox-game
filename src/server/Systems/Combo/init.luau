--!strict
-- Combos de style et frôlements (GAME.md, sections 5 et 7). Première version : la figure, c'est une balle qui passe
-- tout près sans toucher pendant un dash ou en l'air (le serveur le voit avec le même calcul que les touches, dans
-- Systems/Cannons). Pas encore de figures selon la direction ni de bonus de variété.
-- Attributs écrits sur chaque Player : Combo (number), ComboUntil (number, temps serveur : le combo retombe à zéro
-- après). Le client affiche « Combo xN » et les annonces.
-- - Combo.graze(player, figure) : une balle vient de frôler le joueur (appelé par Cannons, qui demande à
--   Combo.performing si le joueur faisait une figure pendant que la balle passait).
-- - Combo.reset(player) : le joueur est touché.
-- - Bonus : Souffle long (attribut LongBreath = cartes) allonge le combo, Frôleur (Grazer = cartes) paie les frôlements.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ballistics = require(ReplicatedStorage.Shared.Util.Ballistics)
local Config = require(ReplicatedStorage.Shared.Config)
local Lives = require(script.Parent.Lives)
local Round = require(script.Parent.Round)
local ComboRules = require(script.ComboRules)
local RoundRules = require(script.Parent.Round.RoundRules)

local Combo = {}

type Paid = { milestones: number, grazes: number }
local paid: { [Player]: Paid } = {}
local airSince: { [Player]: number } = {} -- depuis quand le joueur est en l'air (relevé par Combo.start)

local function number(player: Player, name: string): number
	local value = player:GetAttribute(name)
	return if typeof(value) == "number" then value else 0
end

local function paidFor(player: Player): Paid
	local mine = paid[player]
	if not mine then
		mine = { milestones = 0, grazes = 0 }
		paid[player] = mine
	end
	return mine
end

function Combo.reset(player: Player)
	player:SetAttribute("Combo", 0)
	player:SetAttribute("ComboUntil", 0)
end

-- En l'air : plus haut que debout, d'après la taille de son avatar.
local function airborne(player: Player, rootY: number, floorY: number): boolean
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local standing = if humanoid and root and root:IsA("BasePart") then humanoid.HipHeight + root.Size.Y / 2 else 3
	return rootY - floorY > standing + Config.Combo.AirAbove
end

-- Vrai si le joueur fait une figure en ce moment : il dashe, ou il est en l'air depuis moins de MaxAirTime (la
-- hauteur vient du client : un tricheur qui flotte ne farme pas les combos).
function Combo.performing(player: Player, rootY: number, floorY: number): boolean
	local now = workspace:GetServerTimeNow()
	if now < number(player, "DashingUntil") then
		return true
	end
	local since = airSince[player]
	return airborne(player, rootY, floorY) and (since == nil or now - since < Config.Combo.MaxAirTime)
end

-- Une balle vient de frôler le joueur ; `figure` : il faisait une figure pendant qu'elle passait (Combo.performing).
function Combo.graze(player: Player, figure: boolean)
	if Round.getState().phase ~= "Wave" or not Round.isPlaying(player) then
		return
	end
	local mine = paidFor(player)
	local grazer = number(player, "Grazer")
	if grazer > 0 then
		local coins = ComboRules.grazeCoins(grazer, mine.grazes)
		mine.grazes += coins
		Lives.addCoins(player, coins)
	end
	if not figure then
		return
	end
	local now = workspace:GetServerTimeNow()
	local combo = number(player, "Combo") + 1
	player:SetAttribute("ComboUntil", now + ComboRules.duration(number(player, "LongBreath")))
	player:SetAttribute("Combo", combo) -- après ComboUntil : le client lit les deux quand Combo change
	local coins = ComboRules.milestoneCoins(combo, mine.milestones)
	mine.milestones += coins
	Lives.addCoins(player, coins)
end

local function onPhaseChanged(previous: RoundRules.State, state: RoundRules.State)
	if state.phase == "Starting" or state.phase == "Lobby" then
		table.clear(paid)
	end
	if state.phase == "Starting" or state.phase == "Lobby" or previous.phase == "Wave" then
		for _, player in Players:GetPlayers() do
			Combo.reset(player) -- le combo ne traverse pas la pause entre deux vagues
		end
	end
end

function Combo.init()
	Players.PlayerAdded:Connect(Combo.reset)
	for _, player in Players:GetPlayers() do
		Combo.reset(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		paid[player] = nil
		airSince[player] = nil
	end)
	Round.onPhaseChanged(onPhaseChanged)
end

function Combo.start()
	while true do
		task.wait(0.25)
		local now = workspace:GetServerTimeNow()
		local floorY = Ballistics.arena().Y
		for _, player in Players:GetPlayers() do
			if number(player, "Combo") > 0 and now >= number(player, "ComboUntil") then
				Combo.reset(player)
			end
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") and airborne(player, root.Position.Y, floorY) then
				airSince[player] = airSince[player] or now
			else
				airSince[player] = nil
			end
		end
	end
end

return Combo
