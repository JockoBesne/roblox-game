--!strict
-- Affichage des combos (GAME.md, section 5) : « Combo xN » au-dessus de la tête de chaque joueur, couleur selon le
-- palier, petit rebond à chaque figure ; annonces à tout le serveur aux paliers x5, x10 et x15 ; « Combo brisé ! »
-- quand une balle casse mon gros combo. Lit les attributs Combo et ComboUntil écrits par le serveur (Systems/Combo).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Announcer = require(script.Parent.Announcer)
local Texts = require(ReplicatedStorage.Shared.Texts)

local Combo = {}

local POP = TweenInfo.new(0.15, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local BIG = 5 -- à partir de là, perdre son combo sur une touche est annoncé

local function colorFor(combo: number): Color3
	if combo >= 15 then
		return Color3.fromRGB(255, 70, 70)
	elseif combo >= 10 then
		return Color3.fromRGB(255, 195, 40)
	elseif combo >= 5 then
		return Color3.fromRGB(170, 80, 255)
	end
	return Color3.fromRGB(120, 220, 255)
end

local function number(player: Player, name: string): number
	local value = player:GetAttribute(name)
	return if typeof(value) == "number" then value else 0
end

local function label(player: Player): TextLabel?
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	if not (head and head:IsA("BasePart")) then
		return nil
	end
	local gui = head:FindFirstChild("ComboGui")
	if not gui then
		local billboard = Instance.new("BillboardGui")
		billboard.Name = "ComboGui"
		billboard.Size = UDim2.fromScale(4, 1)
		billboard.StudsOffset = Vector3.new(0, 2.2, 0)
		billboard.AlwaysOnTop = true
		billboard.MaxDistance = 80
		local text = Instance.new("TextLabel")
		text.Name = "Text"
		text.BackgroundTransparency = 1
		text.Size = UDim2.fromScale(1, 1)
		text.AnchorPoint = Vector2.new(0.5, 0.5)
		text.Position = UDim2.fromScale(0.5, 0.5)
		text.Font = Enum.Font.GothamBlack
		text.TextScaled = true
		text.TextStrokeTransparency = 0.2
		text.Parent = billboard
		billboard.Parent = head
		gui = billboard
	end
	local text = (gui :: Instance):FindFirstChild("Text")
	return if text and text:IsA("TextLabel") then text else nil
end

local function show(player: Player, pop: boolean)
	local combo = number(player, "Combo")
	local text = label(player)
	if text then
		text.Visible = combo > 0
		if combo > 0 then
			text.Text = string.format(Texts.ComboCounter, combo)
			text.TextColor3 = colorFor(combo)
			if pop then
				text.Size = UDim2.fromScale(0.6, 0.6)
				TweenService:Create(text, POP, { Size = UDim2.fromScale(1, 1) }):Play()
			end
		end
	end
end

local function watch(player: Player)
	local previous = number(player, "Combo")
	local endsAt = 0
	local announced = 0 -- plus haut palier déjà annoncé pour ce joueur dans la manche
	ReplicatedStorage:GetAttributeChangedSignal("Phase"):Connect(function()
		if ReplicatedStorage:GetAttribute("Phase") == "Starting" then
			announced = 0
		end
	end)
	player.CharacterAdded:Connect(function(character)
		character:WaitForChild("Head", 5)
		show(player, false) -- réapparition : le compteur revient sur la nouvelle tête
	end)
	player:GetAttributeChangedSignal("Combo"):Connect(function()
		local combo = number(player, "Combo")
		show(player, true)
		if combo > previous then
			endsAt = number(player, "ComboUntil")
			-- Plus haut palier franchi (deux figures dans la même image peuvent sauter le palier exact).
			for milestone, streak in Texts.ComboStreaks do
				if milestone > announced and milestone > previous and milestone <= combo then
					announced = milestone
					Announcer.show(string.format(streak, player.DisplayName))
				end
			end
		elseif combo == 0 and previous >= BIG and player == Players.LocalPlayer then
			-- Remis à zéro bien avant la fin du délai : c'est une touche, pas le temps écoulé.
			if workspace:GetServerTimeNow() < endsAt - 0.3 then
				Announcer.show(Texts.ComboBroken)
			end
		end
		previous = combo
	end)
end

function Combo.start()
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
end

return Combo
