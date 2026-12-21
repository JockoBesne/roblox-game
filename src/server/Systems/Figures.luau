--!strict
-- Figures côté serveur (#91) : le client fait le bond tout de suite (Controllers/Figures) puis envoie Figure(nom).
-- Le serveur vérifie le délai entre deux figures et publie FigureUntil (temps serveur) sur le Player : pendant ce
-- temps, et seulement si le joueur est vraiment en l'air (Combo.trick), les balles touchent le corps de l'animation
-- (Figures.pose, mesuré dans Shared/FigurePoses) et chaque esquive compte double au combo.
-- ponytail: le serveur ne voit pas l'animation : un tricheur peut envoyer Figure() pendant un simple saut et avoir
-- l'avantage sur ce saut-là (une fois par seconde au plus). Pour aller plus loin : vérifier l'élan horizontal.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ballistics = require(ReplicatedStorage.Shared.Util.Ballistics)
local Check = require(ReplicatedStorage.Shared.Util.Check)
local Config = require(ReplicatedStorage.Shared.Config)
local FigurePoses = require(ReplicatedStorage.Shared.FigurePoses)
local Net = require(ReplicatedStorage.Shared.Net)

local Figures = {}

local lastFigureAt: { [Player]: number } = {}
local lastFigure: { [Player]: string } = {}

-- Corps du joueur à cet instant de sa figure (membres de Shared/FigurePoses), ou nil hors figure.
-- Même déroulé que Controllers/Figures : l'animation part de Takeoff - 0,05 et atteint Impact à la fin du bond.
function Figures.pose(player: Player): { number }?
	local name, startedAt = lastFigure[player], lastFigureAt[player]
	local poses = name and FigurePoses[name]
	local timing = name and Config.Figures.Airborne[name]
	if not (poses and timing and startedAt) then
		return nil
	end
	local elapsed = workspace:GetServerTimeNow() - startedAt
	if elapsed > Config.Figures.Window then
		return nil
	end
	-- Dash en l'air pendant la figure : l'animation de figure s'arrête (Controllers/Dash), le corps redevient debout.
	-- Le client refuse une figure pendant un dash : un DashingUntil plus récent vient d'un dash lancé après.
	local dashingUntil = player:GetAttribute("DashingUntil")
	if typeof(dashingUntil) == "number" and dashingUntil > startedAt then
		return nil
	end
	local animTime = math.max(timing.Takeoff - 0.05, 0)
		+ elapsed * (timing.Impact - timing.Takeoff) / Ballistics.figureAirTime()
	local index = math.clamp(math.round((animTime - poses.From) / poses.Step) + 1, 1, #poses.Frames)
	return poses.Frames[index]
end

-- Nom de la dernière figure lancée par le joueur (une de Shared/FigurePoses), nil s'il n'en a jamais fait.
function Figures.current(player: Player): string?
	return lastFigure[player]
end

local function onFigure(player: Player, name: string)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 or humanoid.Sit then
		return
	end
	local now = workspace:GetServerTimeNow()
	-- Délai entre deux figures, un peu de tolérance pour le délai réseau, mais toujours plus long que Window : une
	-- suite de Figure() ne garde jamais FigureUntil actif sans trou. Une figure refusée reste faite, sans bonus.
	if now - (lastFigureAt[player] or -math.huge) < Config.Figures.Cooldown * 0.9 then
		return
	end
	lastFigureAt[player] = now
	lastFigure[player] = name
	player:SetAttribute("FigureUntil", now + Config.Figures.Window)
end

function Figures.init()
	local function onPlayerAdded(player: Player)
		player:SetAttribute("FigureUntil", 0)
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		lastFigureAt[player] = nil
		lastFigure[player] = nil
	end)
	Net.on("Figure", function(name)
		return Check.string(name, 32) and FigurePoses[name :: string] ~= nil
	end, onFigure, { rate = 2, burst = 3 })
end

return Figures
