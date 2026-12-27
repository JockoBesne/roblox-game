--!strict
-- Les joueurs se traversent, en partie et au hub (décision de Paul, #318) : personne ne peut en bloquer un autre ni lui
-- monter dessus. Ils touchent toujours le décor. En partie, ils deviennent translucides de près (Controllers/NearFade).
-- Écrit par le serveur : le groupe de collision de chaque pièce arrive tout seul chez tous les joueurs.

local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GROUP = require(ReplicatedStorage.Shared.Config).PlayersGroup

local Collisions = {}

local function onCharacter(character: Model)
	local function add(item: Instance)
		if item:IsA("BasePart") then
			item.CollisionGroup = GROUP
		end
	end
	character.DescendantAdded:Connect(add) -- l'avatar et ses accessoires arrivent après coup
	for _, item in character:GetDescendants() do
		add(item)
	end
end

local function onPlayer(player: Player)
	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		onCharacter(player.Character)
	end
end

function Collisions.init()
	PhysicsService:RegisterCollisionGroup(GROUP)
	PhysicsService:CollisionGroupSetCollidable(GROUP, GROUP, false)
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
end

return Collisions
