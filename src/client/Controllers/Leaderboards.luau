--!strict
-- Hub : classements mondiaux sur les 2 panneaux (GAME.md, section 4, #162). Workspace.Hub.Leaderboards.BestScore.Screen
-- et .Wins.Screen (Parts, face avant vers la place) : titre, période (alterne semaine / tous les temps toutes les
-- Config.Leaderboards.SwapSeconds), top 10, et en bas le rang du joueur qui regarde. Dessin : LeaderboardScreen.
-- Données : attributs Leaderboards (ReplicatedStorage) et Ranks (Player), écrits par Systems/Leaderboards.
-- Un panneau absent de la carte est ignoré ; un classement indisponible (Studio sans API) affiche des tirets.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Leaderboard = require(ReplicatedStorage.Shared.Util.Leaderboard)
local LeaderboardScreen = require(script.Parent.LeaderboardScreen)
local Texts = require(ReplicatedStorage.Shared.Texts)

local Leaderboards = { Place = "Hub" } -- hub seulement (Shared/Bootstrap)

-- Ligne reçue du serveur → ce que l'écran affiche ; nil si elle est mal formée.
local function entryOf(row: any): LeaderboardScreen.Entry?
	if typeof(row) ~= "table" or typeof(row.n) ~= "string" or typeof(row.v) ~= "number" then
		return nil
	end
	return {
		name = row.n,
		userId = if typeof(row.u) == "number" then row.u else nil,
		value = row.v,
		border = if typeof(row.b) == "number" then row.b else nil,
	}
end

local function decode(value: any): any
	if typeof(value) ~= "string" then
		return nil
	end
	local ok, result = pcall(HttpService.JSONDecode, HttpService, value)
	return if ok and typeof(result) == "table" then result else nil
end

-- Face avant du panneau tournée vers la caméra, assez près et à l'écran.
local function seen(gui: SurfaceGui): boolean
	local part, camera = gui.Adornee, Workspace.CurrentCamera
	if not part or not part:IsA("BasePart") or not camera then
		return false
	end
	local eye = part.CFrame:PointToObjectSpace(camera.CFrame.Position)
	if eye.Z > 0 or eye.Magnitude > LeaderboardScreen.FAR + part.Size.Y then
		return false
	end
	-- Un coin suffit : de près, le centre peut être hors de l'écran.
	if eye.Magnitude < part.Size.Y * 1.5 then
		return true
	end
	for _, x in { -0.5, 0, 0.5 } do
		for _, y in { -0.5, 0, 0.5 } do
			local corner = part.CFrame * Vector3.new(x * part.Size.X, y * part.Size.Y, 0)
			local _, onScreen = camera:WorldToViewportPoint(corner)
			if onScreen then
				return true
			end
		end
	end
	return false
end

function Leaderboards.start()
	task.spawn(function()
		local player = Players.LocalPlayer
		local playerGui = player:WaitForChild("PlayerGui")
		local screens: { [Leaderboard.Board]: LeaderboardScreen.Screen } = {}
		for _, board: Leaderboard.Board in Leaderboard.boards do
			screens[board] = LeaderboardScreen.new(board, playerGui)
		end
		local periodIndex = 1

		local function render(replay: boolean)
			local tops = decode(ReplicatedStorage:GetAttribute("Leaderboards")) or {}
			local ranks = decode(player:GetAttribute("Ranks")) or {}
			local period = Leaderboard.periods[periodIndex]
			for board, view in screens do
				-- Retrouvé à chaque fois : le panneau peut arriver tard, sortir puis revenir (streaming) ou manquer.
				local hub = Workspace:FindFirstChild("Hub")
				local boards = hub and hub:FindFirstChild("Leaderboards")
				local holder = boards and boards:FindFirstChild(board)
				local part = holder and holder:FindFirstChild("Screen")
				view.gui.Adornee = if part and part:IsA("BasePart") then part else nil
				local rows = tops[board] and tops[board][period]
				local entries: { LeaderboardScreen.Entry }? = nil
				if typeof(rows) == "table" then
					local list = {}
					for _, row in rows do
						local entry = entryOf(row)
						if entry then
							table.insert(list, entry)
						end
					end
					entries = list
				end
				local rank = ranks[board] and ranks[board][period]
				local you = Leaderboard.rankText(if typeof(rank) == "number" then rank else nil)
				LeaderboardScreen.show(view, Texts.LeaderboardPeriods[period], entries, you, replay)
			end
		end
		local function refresh()
			render(false)
		end

		ReplicatedStorage:GetAttributeChangedSignal("Leaderboards"):Connect(refresh)
		player:GetAttributeChangedSignal("Ranks"):Connect(refresh)
		RunService.RenderStepped:Connect(function()
			for _, view in screens do
				if seen(view.gui) then
					LeaderboardScreen.update(view)
				end
			end
		end)
		while true do
			render(true)
			task.wait(Config.Leaderboards.SwapSeconds)
			periodIndex = periodIndex % #Leaderboard.periods + 1
		end
	end)
end

return Leaderboards
