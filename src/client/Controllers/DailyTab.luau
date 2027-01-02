--!strict
-- Onglet DÉFIS de la fenêtre du passe (Controllers/PassMenu) : les 3 défis du jour (attribut Challenges,
-- Systems/Daily), leur avancée et leur récompense. Pas de init/start : construit par PassMenu.
-- Le client demande (ClaimChallenge), le serveur décide : une carte ne change qu'avec l'attribut.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Badge = require(script.Parent.Badge)
local Cartoon = require(script.Parent.Cartoon)
local Daily = require(ReplicatedStorage.Shared.Daily)
local Juice = require(script.Parent.Juice)
local Leaderboard = require(ReplicatedStorage.Shared.Util.Leaderboard)
local Net = require(ReplicatedStorage.Shared.Net)
local Pass = require(ReplicatedStorage.Shared.Pass)
local PassArt = require(script.Parent.PassArt)
local Texts = require(ReplicatedStorage.Shared.Texts)

local T = Texts.Daily
local box, place = PassArt.box, PassArt.place

local COLORS: { [string]: Cartoon.Pair } = {
	Easy = Cartoon.GREEN,
	Medium = { Color3.fromHex("ffc23d"), Color3.fromHex("ff7a1f") },
	Hard = { Color3.fromHex("ff6b8a"), Color3.fromHex("d1265c") },
}
-- Dessins de Controllers/Badge.
local ICONS: { [Daily.Stat]: string } = {
	Grazes = "CloseShave",
	Figures = "FirstFigure",
	Dashes = "FastStart",
	Jumps = "TripleJump",
	Cards = "Jackpot",
	BestCombo = "Unstoppable",
	Wave = "LockedIn",
	Cups = "Veteran",
	Wins = "MainCharacter",
}

type Slot = { challenge: Daily.Challenge, progress: number, claimed: boolean }
export type Tab = {
	update: () -> (), -- redessine d'après l'attribut
	tick: () -> (), -- temps restant avant minuit UTC
}

local DailyTab = {}

-- Défis du jour publiés par le serveur ; vide tant qu'ils ne sont pas chargés ou s'ils sont illisibles.
local function read(): { Slot }
	local raw = Players.LocalPlayer:GetAttribute("Challenges")
	local ok, data = pcall(HttpService.JSONDecode, HttpService, if typeof(raw) == "string" then raw else "[]")
	local slots = {}
	if ok and typeof(data) == "table" and typeof(data.Ids) == "table" then
		for i, id in data.Ids do
			local challenge = Daily.byId[id]
			if challenge then
				slots[i] = {
					challenge = challenge,
					progress = math.min(data.Progress[i] or 0, challenge.goal),
					claimed = data.Claimed[i] == true,
				}
			end
		end
	end
	return slots
end
DailyTab.read = read -- aussi pour le panneau de recherche (Controllers/QueuePanel)

local function ready(slot: Slot): boolean
	return not slot.claimed and slot.progress >= slot.challenge.goal
end

-- Défi de la semaine publié par le serveur ; nil tant qu'il n'est pas chargé.
local function readWeek(): Slot?
	local raw = Players.LocalPlayer:GetAttribute("Weekly")
	local ok, data = pcall(HttpService.JSONDecode, HttpService, if typeof(raw) == "string" then raw else "")
	if not ok or typeof(data) ~= "table" or typeof(data.Week) ~= "number" then
		return nil
	end
	local challenge = Daily.weekOf(data.Week)
	return {
		challenge = challenge,
		progress = math.min(data.Progress or 0, challenge.goal),
		claimed = data.Claimed == true,
	}
end

-- Défis réussis à récupérer (pastilles de notification).
function DailyTab.ready(): number
	local count = 0
	for _, slot in read() do
		if ready(slot) then
			count += 1
		end
	end
	local week = readWeek()
	if week and ready(week) then
		count += 1
	end
	return count
end

-- Jeton de récompense : dessin et texte sur fond sombre.
local function chip(parent: Instance, order: number, width: number, text: string): Frame
	local c = box(parent, "Reward", Cartoon.WINDOW)
	c.LayoutOrder = order
	c.Size = UDim2.fromScale(width, 1)
	Cartoon.corner(c, UDim.new(0.35, 0))
	Cartoon.outline(c, 2)
	local l = Cartoon.label(c, "Text", text, 22, nil, 1.5)
	place(l, 0.08, 0.2, 0.84, 0.6)
	return c
end

-- Saison du passe finie : les défis ne donnent plus d'étoiles.
local function seasonOver(): boolean
	return Daily.day(workspace:GetServerTimeNow()) >= Pass.endDay
end

-- `celebrate(depuis, pièces, étoiles)` : la récompense surgit et vole (Controllers/Reward, par PassMenu).
function DailyTab.build(page: Frame, compact: boolean, celebrate: (GuiObject, number, number) -> ()): Tab
	local timer = box(page, "Timer", Cartoon.ROW, true)
	place(timer, 0, 0, 0.36, 0.1)
	Cartoon.corner(timer, UDim.new(0.35, 0))
	Cartoon.outline(timer, 3)
	local timerText = Cartoon.label(timer, "Text", "", 22, Cartoon.YELLOW[1], 1.5)
	place(timerText, 0.15, 0.16, 0.81, 0.6)
	place(Badge.icon(timer, "Overtime"), 0.075, 0.46, 1.15, 1.15)
	local hint = Cartoon.label(page, "Hint", string.format(T.Hint, Pass.starsPerWave), 20, Cartoon.MUTED, 0)
	hint.TextXAlignment = Enum.TextXAlignment.Right
	place(hint, 0.38, 0.02, 0.61, 0.07)

	local line = if compact then 2.5 else 4
	local cards: { [number]: { frame: Frame, update: (Slot) -> () } } = {}
	for i, difficulty in Daily.difficulties do
		local pair = COLORS[difficulty]
		local card = box(page, difficulty, pair)
		place(card, (i - 1) * 0.3433, 0.15, 0.3134, 0.65)
		Cartoon.corner(card, UDim.new(0, if compact then 12 else 22))
		Cartoon.outline(card, line)
		card.Visible = false

		-- Haut coloré : rayons et pictogramme ; bas sombre : le défi.
		local top = box(card, "Top")
		top.ClipsDescendants = true
		-- Téléphone : moins de couleur en haut, pour un bouton assez haut pour un doigt.
		place(top, 0, 0, 1, if compact then 0.3 else 0.42)
		local rays = PassArt.sprite(top, "Rays", Cartoon.WHITE, 0.5, 0.55, 1.9)
		rays.ImageTransparency = 0.72
		Juice.spin(rays, 24)
		local medal = box(card, "Medal", Cartoon.WHITE, true)
		medal.AnchorPoint = Vector2.new(0.5, 0.5)
		medal.SizeConstraint = Enum.SizeConstraint.RelativeYY
		place(
			medal,
			0.5,
			if compact then 0.16 else 0.235,
			if compact then 0.24 else 0.29,
			if compact then 0.24 else 0.29
		)
		Cartoon.corner(medal, UDim.new(0.5, 0))
		Cartoon.outline(medal, line)
		local icon: ImageLabel? = nil

		local tag = box(card, "Difficulty", Cartoon.WHITE)
		tag.AnchorPoint = Vector2.new(0.5, 0.5)
		tag.Rotation = -4
		tag.ZIndex = 3
		place(tag, 0.24, 0.02, 0.44, 0.085)
		Cartoon.corner(tag, UDim.new(0.35, 0))
		Cartoon.outline(tag, 2.5)
		local tagText = Cartoon.label(tag, "Text", T.Difficulties[difficulty], 22, pair[2], 0)
		place(tagText, 0.08, 0.14, 0.84, 0.72)

		local body = box(card, "Body", Cartoon.ROW)
		place(body, 0.035, if compact then 0.3 else 0.42, 0.93, if compact then 0.68 else 0.56)
		Cartoon.corner(body, UDim.new(0, if compact then 9 else 16))
		Cartoon.outline(body, 2.5)
		local description = Cartoon.label(body, "Description", "", 30, nil, 2)
		description.TextWrapped = true
		place(description, 0.05, 0.04, 0.9, if compact then 0.21 else 0.24)

		local bar = box(body, "Progress", Cartoon.WINDOW)
		place(bar, 0.06, if compact then 0.28 else 0.34, 0.88, 0.12)
		Cartoon.corner(bar, UDim.new(0.5, 0))
		Cartoon.outline(bar, 2.5)
		local fill = box(bar, "Fill", pair, true)
		fill.Size = UDim2.fromScale(0, 1)
		Cartoon.corner(fill, UDim.new(0.5, 0))
		local count = Cartoon.label(bar, "Count", "", 20, nil, 2)
		place(count, 0, 0.12, 1, 0.76)

		local reward = (Daily.rewards :: any)[difficulty]
		local rewards = box(body, "Rewards")
		place(rewards, 0.05, if compact then 0.44 else 0.53, 0.9, 0.16)
		local list = Instance.new("UIListLayout")
		list.FillDirection = Enum.FillDirection.Horizontal
		list.HorizontalAlignment = Enum.HorizontalAlignment.Center
		list.SortOrder = Enum.SortOrder.LayoutOrder
		list.Padding = UDim.new(0.03, 0)
		list.Parent = rewards
		local coins = chip(rewards, 1, 0.27, tostring(reward.coins))
		place(coins:FindFirstChild("Text") :: TextLabel, 0.44, 0.2, 0.5, 0.6)
		PassArt.coin(coins, 0.25, 0.5, 0.72)
		local stars = chip(rewards, 2, 0.27, tostring(Pass.challengeStars[difficulty]))
		place(stars:FindFirstChild("Text") :: TextLabel, 0.44, 0.2, 0.5, 0.6)
		PassArt.sprite(stars, "Star", Cartoon.YELLOW, 0.24, 0.5, 0.95)
		local xp = chip(rewards, 3, 0.4, string.format(T.XP, reward.xp))
		place(xp:FindFirstChild("Text") :: TextLabel, 0.34, 0.2, 0.62, 0.6)
		place(Badge.icon(xp, "Level50"), 0.17, 0.48, 0.95, 0.95)

		local claim = Cartoon.button(body, "Claim", "", Cartoon.GREEN, 28)
		place(claim, 0.08, if compact then 0.65 else 0.76, 0.84, if compact then 0.31 else 0.2)
		claim.Activated:Connect(function()
			local slot = read()[i]
			if slot and ready(slot) then
				Net.fireServer("ClaimChallenge", i)
			end
		end)

		local shown: Slot? = nil
		local function update(slot: Slot)
			local before = shown
			shown = slot
			card.Visible = true
			stars.Visible = not seasonOver()
			local done = ready(slot)
			if not before or before.challenge ~= slot.challenge or ready(before) ~= done then
				if icon then
					icon:Destroy()
				end
				local new = Badge.icon(medal, ICONS[slot.challenge.stat], if done then "Often" else nil)
				place(new, 0.5, 0.46, 0.74, 0.74)
				icon = new
			end
			description.Text = slot.challenge.description
			count.Text = `{slot.progress} / {slot.challenge.goal}`
			local share = slot.progress / slot.challenge.goal
			fill.Visible = share > 0
			-- Jamais plus étroit que ses coins ronds.
			TweenService:Create(fill, TweenInfo.new(0.5), { Size = UDim2.fromScale(math.max(share, 0.06), 1) }):Play()
			local look = if done then Cartoon.GREEN elseif slot.claimed then Cartoon.ROW else Cartoon.GREY
			Cartoon.paint(claim, look, true)
			Cartoon.setText(claim, if done then T.Claim elseif slot.claimed then "✓ " .. T.Done else T.Running)
			Juice.enable(claim, done)
			Juice.shine(claim, done)
			if before and before.challenge == slot.challenge and slot.claimed and not before.claimed then
				celebrate(claim, reward.coins, if seasonOver() then 0 else Pass.challengeStars[difficulty])
			end
		end
		cards[i] = { frame = card, update = update }
	end

	-- Bandeau du défi de la semaine, sous les trois cartes.
	local week = box(page, "Week", Cartoon.VIOLET)
	place(week, 0, 0.82, 1, 0.175)
	Cartoon.corner(week, UDim.new(0, if compact then 12 else 20))
	Cartoon.outline(week, line)
	week.Visible = false
	local inner = box(week, "Body", Cartoon.ROW)
	place(inner, 0.01, 0.08, 0.98, 0.84)
	Cartoon.corner(inner, UDim.new(0, if compact then 9 else 15))
	local heading = Cartoon.label(inner, "Heading", T.Weekly, 24, Cartoon.YELLOW[1], 2)
	heading.TextXAlignment = Enum.TextXAlignment.Left
	place(heading, 0.02, 0.08, 0.27, 0.34)
	local left = Cartoon.label(inner, "Left", "", 18, Cartoon.MUTED, 0)
	left.TextXAlignment = Enum.TextXAlignment.Right
	place(left, 0.3, 0.1, 0.24, 0.3)
	local goalText = Cartoon.label(inner, "Description", "", 30, nil, 2)
	goalText.TextXAlignment = Enum.TextXAlignment.Left
	place(goalText, 0.02, 0.48, 0.27, 0.42)
	local weekBar = box(inner, "Progress", Cartoon.WINDOW)
	place(weekBar, 0.3, 0.52, 0.24, 0.34)
	Cartoon.corner(weekBar, UDim.new(0.5, 0))
	Cartoon.outline(weekBar, 2.5)
	local weekFill = box(weekBar, "Fill", Cartoon.VIOLET, true)
	Cartoon.corner(weekFill, UDim.new(0.5, 0))
	local weekCount = Cartoon.label(weekBar, "Count", "", 20, nil, 2)
	place(weekCount, 0, 0.1, 1, 0.8)
	local prize = chip(inner, 1, 0.1, tostring(Daily.weeklyReward.coins))
	place(prize, 0.56, 0.25, 0.1, 0.5)
	place(prize:FindFirstChild("Text") :: TextLabel, 0.44, 0.2, 0.5, 0.6)
	PassArt.coin(prize, 0.23, 0.5, 0.72)
	local prizeXp = chip(inner, 2, 0.12, string.format(T.XP, Daily.weeklyReward.xp))
	place(prizeXp, 0.67, 0.25, 0.12, 0.5)
	place(prizeXp:FindFirstChild("Text") :: TextLabel, 0.3, 0.2, 0.66, 0.6)
	place(Badge.icon(prizeXp, "Level50"), 0.15, 0.48, 0.95, 0.95)
	local weekClaim = Cartoon.button(inner, "Claim", "", Cartoon.GREEN, 28)
	place(weekClaim, 0.805, 0.16, 0.18, 0.66)
	weekClaim.Activated:Connect(function()
		local slot = readWeek()
		if slot and ready(slot) then
			Net.fireServer("ClaimChallenge", #Daily.difficulties + 1)
		end
	end)
	local lastWeek: Slot? = nil
	local function updateWeek()
		local slot = readWeek()
		week.Visible = slot ~= nil
		if not slot then
			return
		end
		local done = ready(slot)
		goalText.Text = slot.challenge.description
		weekCount.Text = `{slot.progress} / {slot.challenge.goal}`
		local share = slot.progress / slot.challenge.goal
		weekFill.Visible = share > 0
		TweenService:Create(weekFill, TweenInfo.new(0.5), { Size = UDim2.fromScale(math.max(share, 0.08), 1) }):Play()
		Cartoon.paint(
			weekClaim,
			if done then Cartoon.GREEN elseif slot.claimed then Cartoon.ROW else Cartoon.GREY,
			true
		)
		Cartoon.setText(weekClaim, if done then T.Claim elseif slot.claimed then "✓ " .. T.Done else T.Running)
		Juice.enable(weekClaim, done)
		Juice.shine(weekClaim, done)
		if lastWeek and lastWeek.challenge == slot.challenge and slot.claimed and not lastWeek.claimed then
			celebrate(weekClaim, Daily.weeklyReward.coins, 0)
		end
		lastWeek = slot
	end

	return {
		update = function()
			updateWeek()
			local slots = read()
			for i, card in cards do
				local slot = slots[i]
				if slot then
					card.update(slot)
				else
					card.frame.Visible = false
				end
			end
		end,
		tick = function()
			hint.Visible = not seasonOver()
			local now = workspace:GetServerTimeNow()
			local minutes = math.max(math.ceil((Daily.day(now) * 86400 + 86400 - now) / 60), 0)
			timerText.Text = string.format(T.Reset, minutes // 60, minutes % 60)
			local ends = ((Leaderboard.week(now) + 1) * 7 - 3) * 86400 -- lundi 0 h UTC
			local hours = math.max(math.ceil((ends - now) / 3600), 0)
			left.Text = string.format(T.WeeklyReset, hours // 24, hours % 24)
		end,
	}
end

return DailyTab
