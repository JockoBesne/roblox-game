--!strict
-- Combos et frôlements (GAME.md, sections 5 et 7). Chaque esquive compte (#107) : une balle qui passe tout près sans
-- toucher, au sol, en sautant ou en dashant (le serveur le voit avec le même calcul que les touches, dans
-- Systems/Cannons ; en l'air ou en dash, la zone est plus large : Config.Combo.FigureMargin).
-- Attributs écrits sur chaque Player : Combo (number), ComboUntil (number, temps serveur : le combo retombe à zéro
-- après). Le client affiche « Combo xN » et les annonces.
-- Hors vague (cartes, annonce, changement d'arène, manche suivante), le combo est en pause : il reste, et le délai
-- repart à plein quand la vague suivante commence (#116). Il ne se perd que sur une touche, le délai écoulé en
-- pleine vague, ou le retour à la salle d'attente.
-- - Combo.graze(player, trick) : une balle vient de frôler le joueur sans le toucher (appelé par Cannons, qui demande
--   à Combo.performing si le joueur saute ou dashe, pour élargir la zone, et à Combo.trick s'il fait une figure :
--   corps plus petit et esquive qui compte double).
-- - Combo.hit(player) : le joueur est touché, le combo est perdu (à moitié avec Filet de sécurité).
-- - Signaux (Systems/RunStats) : Combo.grazed(player, combo, points, trick) après chaque esquive comptée,
--   Combo.tookOff(player) quand le serveur voit le joueur quitter le sol pendant une vague (relevé toutes les 0,25 s).
-- - Bonus : Souffle long (attribut LongBreath = cartes) allonge le combo, Frôleur (Grazer = cartes) paie les frôlements,
--   Aimant à frissons (StyleMagnet = cartes) élargit la zone d'esquive (Combo.margin), Artiste (Artist) augmente les
--   points d'une esquive en figure.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ballistics = require(ReplicatedStorage.Shared.Util.Ballistics)
local Config = require(ReplicatedStorage.Shared.Config)
local Lives = require(script.Parent.Lives)
local Round = require(script.Parent.Round)
local Score = require(script.Parent.Score)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local Testers = require(script.Parent.Parent.Testers)
local ComboRules = require(script.ComboRules)
local RoundRules = require(script.Parent.Round.RoundRules)

local Combo = {
	Place = "Match", -- partie seulement (Shared/Bootstrap)
	grazed = Signal.new() :: Signal.Signal<Player, number, number, boolean>,
	tookOff = Signal.new() :: Signal.Signal<Player>,
}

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

-- Le joueur vient d'être touché.
function Combo.hit(player: Player)
	local left = ComboRules.afterHit(number(player, "Combo"), player:GetAttribute("SafetyNet") == true)
	if left > 0 and Round.isAlive(player) then
		player:SetAttribute("Combo", left)
	else
		Combo.reset(player)
	end
end

-- Studs en plus autour du joueur pour compter une esquive (Aimant à frissons).
function Combo.margin(player: Player): number
	return Config.Bonuses.MagnetMargin * number(player, "StyleMagnet")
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
-- Vrai pendant un dash accepté par le serveur (Systems/Dash).
function Combo.dashing(player: Player): boolean
	return workspace:GetServerTimeNow() < number(player, "DashingUntil")
end

function Combo.performing(player: Player, rootY: number, floorY: number): boolean
	local now = workspace:GetServerTimeNow()
	if now < number(player, "DashingUntil") then
		return true
	end
	local since = airSince[player]
	return airborne(player, rootY, floorY) and (since == nil or now - since < Config.Combo.MaxAirTime)
end

-- Vrai si le joueur fait une figure (clic gauche ou E, Systems/Figures) et est vraiment en l'air : balles testées sur le
-- corps de l'animation (Figures.pose) et esquives qui comptent double.
function Combo.trick(player: Player, rootY: number, floorY: number): boolean
	local now = workspace:GetServerTimeNow()
	local since = airSince[player]
	return now < number(player, "FigureUntil")
		and airborne(player, rootY, floorY)
		and (since == nil or now - since < Config.Combo.MaxAirTime) -- pas de petit corps pour qui flotte
end

-- Une balle vient de frôler le joueur sans le toucher : le combo monte (ComboRules.points).
function Combo.graze(player: Player, trick: boolean)
	if Round.getState().phase ~= "Wave" or not Round.isPlaying(player) then
		return
	end
	local level = if Testers[player.UserId] then 1 else number(player, "Level") -- niveau offert : pas d'avantage
	local points = ComboRules.points(trick, player:GetAttribute("Artist") == true, level)
	local mine = paidFor(player)
	local grazer = number(player, "Grazer")
	if grazer > 0 then
		local coins = ComboRules.grazeCoins(grazer, mine.grazes)
		mine.grazes += coins
		Lives.addCoins(player, coins)
	end
	local now = workspace:GetServerTimeNow()
	local previous = number(player, "Combo")
	local combo = previous + points
	player:SetAttribute("ComboUntil", now + ComboRules.duration(number(player, "LongBreath")))
	if trick then
		player:SetAttribute("LastTrickAt", now) -- avant Combo : le client affiche « FIGURE ! »
	end
	player:SetAttribute("Combo", combo) -- après ComboUntil : le client lit les deux quand Combo change
	Combo.grazed.fire(player, combo, points, trick)
	if trick then
		Score.figure(player, combo) -- esquive en figure : la figure est validée
	end
	local coins = ComboRules.milestoneCoins(previous, combo, mine.milestones)
	mine.milestones += coins
	Lives.addCoins(player, coins)
end

local function onPhaseChanged(previous: RoundRules.State, state: RoundRules.State)
	if state.phase == "Starting" then -- début de Coupe : combo et paliers à zéro
		table.clear(paid)
		for _, player in Players:GetPlayers() do
			Combo.reset(player)
		end
	elseif state.phase == "Wave" and previous.phase ~= "Wave" then
		-- Reprise après une pause : le délai repart à plein pour enchaîner la prochaine esquive.
		local now = workspace:GetServerTimeNow()
		for _, player in Players:GetPlayers() do
			if number(player, "Combo") > 0 then
				player:SetAttribute("ComboUntil", now + ComboRules.duration(number(player, "LongBreath")))
			end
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
		local wave = Round.getState().phase == "Wave" -- hors vague, le combo est en pause
		for _, player in Players:GetPlayers() do
			if wave and number(player, "Combo") > 0 and now >= number(player, "ComboUntil") then
				Combo.reset(player)
			end
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") and airborne(player, root.Position.Y, floorY) then
				if airSince[player] == nil and wave and Round.isPlaying(player) then
					Combo.tookOff.fire(player)
				end
				airSince[player] = airSince[player] or now
			else
				airSince[player] = nil
			end
		end
	end
end

return Combo
