--!strict
-- Grille des statistiques d'une Coupe, en 2 colonnes (lisible sur téléphone). Partagée par Controllers/Recap
-- (partie, attribut RunStats) et Controllers/HubRecap (hub, attribut LastRun) : même forme de JSON,
-- PlayerDataRules.Run (Systems/RunStats). Une simple bibliothèque : ni init ni start.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Texts = require(ReplicatedStorage.Shared.Texts)

local RunSummary = {}

-- Nombre entier positif ou nul lu dans le JSON (0 si absent ou absurde).
function RunSummary.count(value: any): number
	if typeof(value) ~= "number" or value ~= value or value < 0 or value > 1e12 then
		return 0
	end
	return math.floor(value)
end

local count = RunSummary.count

-- Textes des cases, dans l'ordre d'affichage.
local function cells(run: any): { string }
	local stats = if typeof(run.Stats) == "table" then run.Stats else {}
	local time = count(stats.Time)
	local theme = Config.Arena.Order[count(run.Arena)]
	return {
		string.format(Texts.RecapTime, string.format("%d:%02d", time // 60, time % 60)),
		string.format(Texts.RecapWave, count(run.Wave)),
		string.format(Texts.HubRecapArena, theme and Texts.ArenaNames[theme] or "?"),
		string.format(Texts.HubRecapScore, count(run.Score)),
		string.format(Texts.HubRecapXP, count(run.XP)),
		string.format(Texts.RecapCoins, count(run.Coins)),
		string.format(Texts.RecapBestCombo, count(stats.BestCombo)),
		string.format(Texts.RecapGrazes, count(stats.Grazes)),
		string.format(Texts.RecapFigures, count(stats.Figures)),
		string.format(Texts.RecapDashes, count(stats.Dashes)),
		string.format(Texts.RecapJumps, count(stats.Jumps)),
		string.format(Texts.RecapHits, count(stats.Hits)),
		string.format(Texts.RecapCards, count(stats.Cards)),
	}
end

-- Grille posée dans `parent` (rangée `order` d'un UIListLayout), hauteur `height` en part du parent.
function RunSummary.grid(parent: Instance, run: any, order: number, height: number): Frame
	local frame = Instance.new("Frame")
	frame.LayoutOrder = order
	frame.BackgroundTransparency = 1
	frame.Size = UDim2.fromScale(0.94, height)
	frame.Parent = parent

	local texts = cells(run)
	local rows = math.ceil(#texts / 2)
	local layout = Instance.new("UIGridLayout")
	layout.CellPadding = UDim2.fromScale(0.02, 0.02 / rows)
	layout.CellSize = UDim2.fromScale(0.49, 0.98 / rows)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = frame

	for index, text in texts do
		local cell = Instance.new("TextLabel")
		cell.LayoutOrder = index
		cell.BackgroundColor3 = Color3.fromRGB(40, 46, 70)
		cell.BackgroundTransparency = 0.3
		cell.Font = Enum.Font.FredokaOne
		cell.TextColor3 = Color3.new(1, 1, 1)
		cell.TextScaled = true
		cell.Text = text
		cell.Parent = frame
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.25, 0)
		corner.Parent = cell
		local padding = Instance.new("UIPadding")
		padding.PaddingTop = UDim.new(0.15, 0)
		padding.PaddingBottom = UDim.new(0.15, 0)
		padding.PaddingLeft = UDim.new(0.04, 0)
		padding.PaddingRight = UDim.new(0.04, 0)
		padding.Parent = cell
		local sizeLimit = Instance.new("UITextSizeConstraint")
		sizeLimit.MaxTextSize = 30
		sizeLimit.Parent = cell
	end
	return frame
end

return RunSummary
