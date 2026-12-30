--!strict
-- Arène libre (#224) : les mascottes des cinq arènes, copiées dans ReplicatedStorage.Mascots pour la fête des « Parfait »
-- d'affilée (Controllers/PerfectParty). Seule l'arène en cours est chez le joueur : les autres sont dans ServerStorage.
-- Un Model par personnage, au nom de son arène (Config.Arena.Order), plus « Diva » (la deuxième DJ du Néon). Pivot :
-- tourné vers l'avant du personnage. Une mascotte absente du décor manque à la fête, sans erreur.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Round = require(script.Parent.Round)

local Mascots = { Place = "Match" } -- partie seulement (Shared/Bootstrap)

-- Arène, puis chemin dans son décor. Le vampire de l'Inferno n'est pas un Model : voir vampire().
local PATHS = {
	Sport = { "Sport", "Mascotte", "Robaldo" },
	Forest = { "Forest", "Objets", "CerfEsprit" },
	Neon = { "Neon", "Objets", "RobotDJ" },
	Diva = { "Neon", "Objets", "RobotDJ2" },
	Gladiator = { "Gladiator", "Cesar" },
} :: { [string]: { string } }
local EXTRAS = { "Socle", "InitialPoses", "AnimSaves" } -- César : son socle et des restes de l'import

local function decorOf(theme: string): Instance?
	local current = workspace:FindFirstChild("Arena")
	local store = ServerStorage:FindFirstChild("Arenas")
	local arena = if current and current:GetAttribute("Theme") == theme
		then current
		else store and store:FindFirstChild(theme)
	return arena and arena:FindFirstChild("Decor")
end

-- Ses pièces, sans les ailes : trop larges à côté des autres.
local function vampire(): Model?
	local decor = decorOf("Inferno")
	if not decor then
		return nil
	end
	local model = Instance.new("Model")
	for _, part in decor:GetChildren() do
		if part:IsA("MeshPart") and part.Name:find("^Inferno_Vampire") and part.Name ~= "Inferno_VampireWings" then
			part:Clone().Parent = model
		end
	end
	local body = model:FindFirstChild("Inferno_VampireBody")
	if not (body and body:IsA("BasePart")) then
		return nil
	end
	model.WorldPivot = CFrame.new(body.Position) -- il regarde vers -Z, comme un pivot sans rotation
	return model
end

function Mascots.start()
	while not Round.isFree() do
		if Round.modeKnown() and not Round.isTraining() then
			return -- Coupe : personne n'en a besoin
		end
		task.wait(1)
	end
	local folder = Instance.new("Folder")
	folder.Name = "Mascots"
	for name, path in PATHS do
		local found = decorOf(path[1])
		for i = 2, #path do
			found = found and found:FindFirstChild(path[i])
		end
		if found and found:IsA("Model") then
			local copy = found:Clone()
			for _, extra in EXTRAS do
				local item = copy:FindFirstChild(extra)
				if item then
					item:Destroy()
				end
			end
			copy.Name = name
			copy.Parent = folder
		end
	end
	local count = vampire()
	if count then
		count.Name = "Inferno"
		count.Parent = folder
	end
	folder.Parent = ReplicatedStorage
end

return Mascots
