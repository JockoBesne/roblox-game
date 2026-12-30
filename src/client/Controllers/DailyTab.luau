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

-- Défis réussis à récupérer (pastilles de notification).
function DailyTab.ready(): number
	local count = 0
	for _, slot in read() do
		if ready(slot) then
			count += 1
		end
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
		place(card, (i - 1) * 0.3433, 0.17, 0.3134, 0.82)
		Cartoon.corner(card, UDim.new(0, if compact then 12 else 22))
		Cartoon.outline(card, line)
		card.Visible = false

		-- Haut coloré : rayons et pictogramme ; bas sombre : le défi.
		local top = box(card, "Top")
		top.ClipsDescendants = true
		place(top, 0, 0, 1, 0.42)
		local rays = PassArt.sprite(top, "Rays", Cartoon.WHITE, 0.5, 0.55, 1.9)
		rays.ImageTransparency = 0.72
		Juice.spin(rays, 24)
		local medal = box(card, "Medal", Cartoon.WHITE, true)
		medal.AnchorPoint = Vector2.new(0.5, 0.5)
		medal.SizeConstraint = Enum.SizeConstraint.RelativeYY
		place(medal, 0.5, 0.235, 0.29, 0.29)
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
		place(body, 0.035, 0.42, 0.93, 0.56)
		Cartoon.corner(body, UDim.new(0, if compact then 9 else 16))
		Cartoon.outline(body, 2.5)
		local description = Cartoon.label(body, "Description", "", 30, nil, 2)
		description.TextWrapped = true
		place(description, 0.05, 0.05, 0.9, 0.24)

		local bar = box(body, "Progress", Cartoon.WINDOW)
		place(bar, 0.06, 0.34, 0.88, 0.12)
		Cartoon.corner(bar, UDim.new(0.5, 0))
		Cartoon.outline(bar, 2.5)
		local fill = box(bar, "Fill", pair, true)
		fill.Size = UDim2.fromScale(0, 1)
		Cartoon.corner(fill, UDim.new(0.5, 0))
		local count = Cartoon.label(bar, "Count", "", 20, nil, 2)
		place(count, 0, 0.12, 1, 0.76)

		local reward = (Daily.rewards :: any)[difficulty]
		local rewards = box(body, "Rewards")
		place(rewards, 0.05, 0.53, 0.9, 0.16)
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
		place(claim, 0.08, 0.76, 0.84, 0.2)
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

	return {
		update = function()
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
		end,
	}
end

return DailyTab
