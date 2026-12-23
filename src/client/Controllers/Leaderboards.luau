--!strict
-- Hub : classements mondiaux sur les 2 panneaux (GAME.md, section 4, #162). Workspace.Hub.Leaderboards.BestScore.Screen
-- et .Wins.Screen (Parts, face avant vers la place) : titre, période (alterne semaine / tous les temps toutes les
-- Config.Leaderboards.SwapSeconds), top 10, et en bas le rang du joueur qui regarde.
-- Sous le pseudo, le titre porté ; à côté, les succès mis en vitrine sur sa carte (Controllers/ProfileCard).
-- Données : attributs Leaderboards (ReplicatedStorage) et Ranks (Player), écrits par Systems/Leaderboards.
-- Un panneau absent de la carte est ignoré ; un classement indisponible (Studio sans API) affiche des tirets.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local AchievementList = require(ReplicatedStorage.Shared.Achievements)
local Badge = require(script.Parent.Badge)
local Config = require(ReplicatedStorage.Shared.Config)
local Leaderboard = require(ReplicatedStorage.Shared.Util.Leaderboard)
local Texts = require(ReplicatedStorage.Shared.Texts)

local Leaderboards = { Place = "Hub" } -- hub seulement (Shared/Bootstrap)

local GOLD = Color3.fromRGB(255, 210, 70)
local WHITE = Color3.new(1, 1, 1)

type Row = { name: TextLabel, title: TextLabel, medals: Frame, shown: string, value: TextLabel }
type Panel = { gui: SurfaceGui, period: TextLabel, rows: { Row }, you: TextLabel }

local function label(parent: Instance, y: number, height: number, x: number, width: number, color: Color3): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Position = UDim2.fromScale(x, y)
	l.Size = UDim2.fromScale(width, height)
	l.Font = Enum.Font.FredokaOne
	l.TextScaled = true
	l.TextColor3 = color
	l.Text = Texts.LeaderboardEmpty
	l.Parent = parent
	return l
end

local function build(board: Leaderboard.Board, playerGui: Instance): Panel
	local gui = Instance.new("SurfaceGui")
	gui.Name = `Leaderboard{board}`
	gui.ResetOnSpawn = false
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.LightInfluence = 0
	gui.Parent = playerGui

	label(gui, 0.02, 0.12, 0.05, 0.9, GOLD).Text = Texts.LeaderboardTitles[board]
	local period = label(gui, 0.14, 0.07, 0.05, 0.9, WHITE)
	local rows = {}
	for i = 1, Config.Leaderboards.Shown do
		local y = 0.23 + (i - 1) * 0.063
		local name = label(gui, y, 0.033, 0.05, 0.42, WHITE)
		name.TextXAlignment = Enum.TextXAlignment.Left
		local value = label(gui, y, 0.055, 0.73, 0.22, GOLD)
		value.TextXAlignment = Enum.TextXAlignment.Right
		local title = label(gui, y + 0.032, 0.027, 0.05, 0.42, GOLD)
		title.TextXAlignment = Enum.TextXAlignment.Left
		title.Text = ""
		local medals = Instance.new("Frame")
		medals.Name = "Medals"
		medals.BackgroundTransparency = 1
		medals.Position = UDim2.fromScale(0.48, y)
		medals.Size = UDim2.fromScale(0.24, 0.055)
		medals.Parent = gui
		local list = Instance.new("UIListLayout")
		list.FillDirection = Enum.FillDirection.Horizontal
		list.SortOrder = Enum.SortOrder.LayoutOrder -- l'ordre choisi par le joueur
		list.Padding = UDim.new(0.04, 0)
		list.Parent = medals
		rows[i] = { name = name, title = title, medals = medals, shown = "", value = value }
	end
	local you = label(gui, 0.88, 0.09, 0.05, 0.9, GOLD)
	return { gui = gui, period = period, rows = rows, you = you }
end

-- Titre et succès en vitrine d'un joueur classé ; les médaillons ne sont refaits que s'ils changent. Sans animation :
-- jusqu'à 60 médaillons restent affichés en permanence dans le hub.
local function showCard(row: Row, titleId: any, showcase: any)
	local title = if typeof(titleId) == "string" then AchievementList.byId[titleId] else nil
	row.title.Text = if title and title.title then title.name else ""
	local ids = {}
	for _, id in if typeof(showcase) == "table" then showcase else {} do
		if typeof(id) == "string" and AchievementList.byId[id] and #ids < 3 then
			table.insert(ids, id)
		end
	end
	local key = table.concat(ids, ",")
	if key == row.shown then
		return
	end
	row.shown = key
	for _, child in row.medals:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	for order, id in ids do
		local medal = Badge.new(row.medals, AchievementList.byId[id], true, false, true)
		medal.LayoutOrder = order
		medal.Size = UDim2.fromScale(0.3, 1)
	end
end

local function decode(value: any): any
	if typeof(value) ~= "string" then
		return nil
	end
	local ok, result = pcall(HttpService.JSONDecode, HttpService, value)
	return if ok and typeof(result) == "table" then result else nil
end

function Leaderboards.start()
	task.spawn(function()
		local player = Players.LocalPlayer
		local playerGui = player:WaitForChild("PlayerGui")
		local panels: { [Leaderboard.Board]: Panel } = {}
		for _, board: Leaderboard.Board in Leaderboard.boards do
			panels[board] = build(board, playerGui)
		end
		local periodIndex = 1

		local function render()
			local tops = decode(ReplicatedStorage:GetAttribute("Leaderboards")) or {}
			local ranks = decode(player:GetAttribute("Ranks")) or {}
			local period = Leaderboard.periods[periodIndex]
			for board, panel in panels do
				-- Retrouvé à chaque fois : le panneau peut arriver tard, sortir puis revenir (streaming) ou manquer.
				local hub = Workspace:FindFirstChild("Hub")
				local boards = hub and hub:FindFirstChild("Leaderboards")
				local holder = boards and boards:FindFirstChild(board)
				local screen = holder and holder:FindFirstChild("Screen")
				panel.gui.Adornee = if screen and screen:IsA("BasePart") then screen else nil
				panel.period.Text = Texts.LeaderboardPeriods[period]
				local rows = tops[board] and tops[board][period]
				for i, row in panel.rows do
					local entry = typeof(rows) == "table" and rows[i]
					local ok = typeof(entry) == "table" and typeof(entry.n) == "string" and typeof(entry.v) == "number"
					row.name.Text = if ok
						then string.format(Texts.LeaderboardRow, i, entry.n)
						else Texts.LeaderboardEmpty
					showCard(row, if ok then entry.t else nil, if ok then entry.s else nil)
					row.value.Text = if ok then tostring(math.floor(entry.v)) else ""
				end
				local rank = ranks[board] and ranks[board][period]
				panel.you.Text = Leaderboard.rankText(if typeof(rank) == "number" then rank else nil)
			end
		end

		ReplicatedStorage:GetAttributeChangedSignal("Leaderboards"):Connect(render)
		player:GetAttributeChangedSignal("Ranks"):Connect(render)
		while true do
			render()
			task.wait(Config.Leaderboards.SwapSeconds)
			periodIndex = periodIndex % #Leaderboard.periods + 1
		end
	end)
end

return Leaderboards
