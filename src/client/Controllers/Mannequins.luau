--!strict
-- Hub : mannequins des vitrines de la boutique (#161), dans Workspace.Hub.Mannequins. Affichage seulement.
-- Effets posés par Controllers/Cosmetics (contrat de #160) :
-- - MannequinGolden, MannequinFire, MannequinElectric : une aura différente chacun (AURAS), en continu ; ils ne tournent
--   pas (la rotation donnait le tournis dans l'aperçu, #206) ;
-- - Trails : la traînée la plus rare, dash aller-retour le long de l'estrade, allumée pendant le dash (sans ses éclats
--   Start et Arrival). Tant qu'aucune traînée n'existe dans assets/Cosmetics/Trails, il dashe sans effet.
-- Counters reste immobile : son contrat d'effets n'existe pas encore (#160).
-- Téléphone : rien n'est créé ni calculé tant que le joueur est à plus de NEAR studs.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Catalog = require(ReplicatedStorage.Shared.Catalog)
local Config = require(ReplicatedStorage.Shared.Config)
local Cosmetics = require(script.Parent.Cosmetics)

-- Mannequin → id de l'aura dans assets/Cosmetics/Auras, trois de nos rares. Aura absente : mannequin sans effet.
local AURAS: { [string]: string } = {
	MannequinGolden = "Overcharged", -- fumée dorée, éclairs bleus
	MannequinFire = "Wildfire", -- fond orange-rouge, flammes jaunes
	MannequinElectric = "BattleAura", -- fumée violette, éclairs rouges
}
local NEAR = 40 -- studs
local MARGIN = 5 -- studs de plus pour éteindre : pas de clignotement quand un joueur reste à la limite
local CHECK = 0.25 -- secondes entre deux mesures de distance
local PAUSE = 1.2 -- secondes entre deux dashs
-- Bouts du dash, en studs vers la droite du mannequin (blender/hub.luau) : l'estrade finit à +4, le mannequin Counters
-- est à -7,5. Plus long, il sortirait de la vitrine ou traverserait l'autre mannequin.
local DASH_FROM, DASH_TO = 2.5, -3

local Mannequins = { Place = "Hub" } -- hub seulement (Shared/Bootstrap)

type Show = (model: Model, base: CFrame) -> () -> () -- anime le mannequin, renvoie de quoi tout arrêter

-- Objet le plus rare de la catégorie. Par rareté et pas par prix : les prix d'essai sont tous égaux.
local function best(category: Catalog.Category): string?
	local id: string?, top = nil, 0
	for _, item in Catalog.items do
		local rank = table.find(Catalog.rarities, item.rarity) or 0
		if item.category == category and rank > top then
			id, top = item.id, rank
		end
	end
	return id
end

local function showAura(id: string): Show
	return function(model)
		local look = Cosmetics.dress(model, { Auras = id })
		return function()
			Cosmetics.undress(look)
		end
	end
end

local function showTrail(model: Model, base: CFrame): () -> ()
	local look = Cosmetics.dress(model, { Trails = best("Trails") })
	local duration = Config.Dash.Duration
	local began = os.clock()
	local connection = RunService.Heartbeat:Connect(function()
		local elapsed = os.clock() - began
		local leg = elapsed // (duration + PAUSE) -- pair : aller, impair : retour
		local along = math.min(elapsed % (duration + PAUSE) / duration, 1)
		local from, to = DASH_FROM, DASH_TO
		if leg % 2 == 1 then
			from, to = to, from
		end
		-- De profil pendant le dash, face à la vitre pendant la pause.
		local turn = if along < 1 then math.sign(from - to) * math.pi / 2 else 0
		model:PivotTo(base * CFrame.new(from + (to - from) * along, 0, 0) * CFrame.Angles(0, turn, 0))
		if look and look.trail then
			look.trail.Enabled = along < 1
		end
	end)
	return function()
		connection:Disconnect()
		Cosmetics.undress(look)
		model:PivotTo(base)
	end
end

local function watch(folder: Instance, name: string, show: Show)
	local model = folder:WaitForChild(name, 30)
	if not (model and model:IsA("Model") and model:WaitForChild("HumanoidRootPart", 30)) then
		return -- mannequin absent de la carte, ou sans corps
	end
	local base = model:GetPivot() -- la distance se mesure d'ici : le dash ne doit pas l'allumer et l'éteindre
	local player = Players.LocalPlayer
	local stop: (() -> ())? = nil
	while model.Parent do
		local character = player.Character
		local limit = if stop then NEAR + MARGIN else NEAR
		local near = character ~= nil and (character:GetPivot().Position - base.Position).Magnitude < limit
		if near and not stop then
			stop = show(model, base)
		elseif stop and not near then
			stop()
			stop = nil
		end
		task.wait(CHECK)
	end
	if stop then
		stop()
	end
end

function Mannequins.start()
	local hub = Workspace:WaitForChild("Hub", 30)
	local folder = hub and hub:WaitForChild("Mannequins", 30)
	if not folder then
		return -- carte du hub sans mannequins (copie locale incomplète)
	end
	for name, id in AURAS do
		task.spawn(watch, folder, name, showAura(id))
	end
	task.spawn(watch, folder, "Trails", showTrail)
end

return Mannequins
