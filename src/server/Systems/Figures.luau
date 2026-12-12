--!strict
-- Figures côté serveur (#91) : le client fait le bond tout de suite (Controllers/Figures) puis envoie Figure().
-- Le serveur vérifie le délai entre deux figures et publie FigureUntil (temps serveur) sur le Player : pendant ce
-- temps, et seulement si le joueur est vraiment en l'air (Combo.trick), son corps est plus petit pour les balles
-- (Config.Figures.Body) et chaque esquive compte double au combo.
-- ponytail: le serveur ne voit pas l'animation : un tricheur peut envoyer Figure() pendant un simple saut et avoir
-- l'avantage sur ce saut-là (une fois par seconde au plus). Pour aller plus loin : vérifier l'élan horizontal.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Check = require(ReplicatedStorage.Shared.Util.Check)
local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)

local Figures = {}

local lastFigureAt: { [Player]: number } = {}

local function onFigure(player: Player)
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
	end)
	Net.on("Figure", Check.none, onFigure, { rate = 2, burst = 3 })
end

return Figures
