--!strict
-- Hub : s'approcher d'un autre joueur propose de voir sa carte (invite de Roblox : touche « parler » des Réglages,
-- X à la manette, appui au doigt), puis Controllers/Profile l'ouvre. Affichage seulement : la carte se lit dans les
-- attributs du joueur, déjà publiés à tous par le serveur.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Profile = require(script.Parent.Profile)
local Settings = require(script.Parent.Settings)
local Texts = require(ReplicatedStorage.Shared.Texts)

local PlayerCards = { Place = "Hub" } -- hub seulement (Shared/Bootstrap)

local NAME = "ViewCard"
local DISTANCE = 8 -- studs. ponytail: collé à quelqu'un devant le vendeur, une seule des deux invites se voit ; reste le bouton SHOP

local function setKeys(prompt: ProximityPrompt)
	local interact = Settings.inputs("Interact")
	prompt.KeyboardKeyCode = interact[1]
	prompt.GamepadKeyCode = interact[#interact]
end

local function promptOf(target: Player): ProximityPrompt?
	local root = target.Character and target.Character:FindFirstChild("HumanoidRootPart")
	return root and root:FindFirstChild(NAME) :: ProximityPrompt?
end

local function attach(target: Player)
	local root = target.Character and target.Character:FindFirstChild("HumanoidRootPart")
	if not root or root:FindFirstChild(NAME) or target:GetAttribute("XP") == nil then
		return -- sauvegarde pas encore chargée : la carte serait vide
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = NAME
	prompt.ActionText = Texts.Profile.View
	prompt.ObjectText = target.DisplayName
	prompt.MaxActivationDistance = DISTANCE
	prompt.RequiresLineOfSight = false
	setKeys(prompt)
	prompt.Triggered:Connect(function()
		Profile.visit(target)
	end)
	prompt.Parent = root
end

local function watch(target: Player)
	if target == Players.LocalPlayer then
		return
	end
	local function onCharacter(character: Model)
		-- Le HumanoidRootPart arrive après le personnage, et revient s'il s'est éloigné (streaming).
		character.ChildAdded:Connect(function(child)
			if child.Name == "HumanoidRootPart" then
				attach(target)
			end
		end)
		attach(target)
	end
	target.CharacterAdded:Connect(onCharacter)
	if target.Character then
		onCharacter(target.Character)
	end
	target:GetAttributeChangedSignal("XP"):Connect(function()
		attach(target)
	end)
end

function PlayerCards.start()
	Players.PlayerAdded:Connect(watch)
	for _, target in Players:GetPlayers() do
		watch(target)
	end
	Settings.changed.connect(function()
		for _, target in Players:GetPlayers() do
			local prompt = promptOf(target)
			if prompt then
				setKeys(prompt)
			end
		end
	end)
end

return PlayerCards
