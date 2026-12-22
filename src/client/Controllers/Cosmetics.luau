--!strict
-- Cosmétiques équipés, vus sur tous les personnages, dans le hub et en partie (#160). Affichage seulement : le
-- serveur publie l'attribut Equipped de chaque joueur (Shared/Util/Equipped le lit). Contrat des effets (issue #160,
-- « Contrat des effets pour BBCypher »), dans ReplicatedStorage.Assets.Cosmetics.<Catégorie>.<Id> :
-- - Trails : Folder avec un Trail nommé Trail, accroché à TrailTop (0, 1, 0) et TrailBottom (0, -1, 0) sur le
--   HumanoidRootPart, allumé seulement pendant le dash. Attachments optionnels Start et Arrival : leurs
--   ParticleEmitter émettent une fois (attribut EmitCount) au départ et à l'arrivée du dash.
-- - Auras : Folder d'Attachments, chacun accroché à la partie R15 de son attribut Part (UpperTorso par défaut),
--   ses ParticleEmitter émettent en continu.
-- Effet absent des Assets (pas encore fait) : rien ne s'affiche, sans erreur.
-- Le dash des autres suit l'attribut DashingUntil (serveur) ; le sien part à l'appui (Controllers/Dash).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Equipped = require(ReplicatedStorage.Shared.Util.Equipped)

local DEFAULT_EMIT = 8 -- particules par émetteur Start/Arrival sans attribut EmitCount
local WAIT_PART = 10 -- secondes d'attente des parties du personnage

export type Look = {
	created: { Instance }, -- tout ce qu'on a créé, détruit au changement, à la réapparition ou au départ
	root: BasePart?,
	trail: Trail?,
	start: Attachment?,
	arrival: Attachment?,
	dashes: number, -- numéro du dernier dash : un dash plus récent garde la traînée allumée
}

local Cosmetics = {}

local player = Players.LocalPlayer
local looks: { [Player]: Look } = {}
local versions: { [Player]: number } = {} -- une nouvelle application annule celle encore en attente des parties
local connections: { [Player]: { RBXScriptConnection } } = {}
local trying: { category: string, id: string }? = nil -- essayage dans la boutique, vu par soi seulement

local function asset(category: string, id: string?): Instance?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local folder = assets and assets:FindFirstChild("Cosmetics")
	folder = folder and folder:FindFirstChild(category)
	return if folder and id then folder:FindFirstChild(id) else nil
end

function Cosmetics.undress(look: Look?)
	if look then
		for _, instance in look.created do
			instance:Destroy()
		end
	end
end

local function clear(target: Player)
	Cosmetics.undress(looks[target])
	looks[target] = nil
end

local function emit(attachment: Attachment?, position: Vector3)
	if not attachment then
		return
	end
	attachment.WorldPosition = position
	for _, child in attachment:GetChildren() do
		if child:IsA("ParticleEmitter") then
			local count = child:GetAttribute("EmitCount")
			child:Emit(if typeof(count) == "number" and count == count then math.clamp(count, 0, 100) else DEFAULT_EMIT)
		end
	end
end

-- Attachment Start ou Arrival copié sous le Terrain (position libre, en coordonnées du monde), réutilisé à chaque dash.
local function burstPoint(folder: Instance, name: string, look: Look): Attachment?
	local source = folder:FindFirstChild(name)
	if not (source and source:IsA("Attachment")) then
		return nil
	end
	local copy = source:Clone()
	copy.Parent = workspace.Terrain
	table.insert(look.created, copy)
	return copy
end

local function addTrail(folder: Instance, root: BasePart, look: Look)
	local source = folder:FindFirstChild("Trail")
	if source and source:IsA("Trail") then
		local top = Instance.new("Attachment")
		top.Name = "TrailTop"
		top.Position = Vector3.new(0, 1, 0)
		top.Parent = root
		local bottom = Instance.new("Attachment")
		bottom.Name = "TrailBottom"
		bottom.Position = Vector3.new(0, -1, 0)
		bottom.Parent = root
		local trail = source:Clone()
		trail.Enabled = false
		trail.Attachment0 = top
		trail.Attachment1 = bottom
		trail.Parent = root
		table.insert(look.created, top)
		table.insert(look.created, bottom)
		table.insert(look.created, trail)
		look.trail = trail
	end
	look.start = burstPoint(folder, "Start", look)
	look.arrival = burstPoint(folder, "Arrival", look)
end

local function partName(attachment: Instance): string
	local name = attachment:GetAttribute("Part")
	return if typeof(name) == "string" then name else "UpperTorso"
end

-- Pose les effets `equipped` (catégorie → id) sur un personnage R15 déjà chargé : celui d'un joueur, ou un mannequin
-- de la boutique (Controllers/Mannequins). Nil si aucun effet n'existe. À retirer avec Cosmetics.undress.
function Cosmetics.dress(character: Model, equipped: { [string]: string? }): Look?
	local trailFolder = asset("Trails", equipped.Trails)
	local auraFolder = asset("Auras", equipped.Auras)
	if not (trailFolder or auraFolder) then
		return nil
	end
	local look: Look = { created = {}, root = nil, dashes = 0 }
	local root = character:FindFirstChild("HumanoidRootPart")
	if trailFolder and root and root:IsA("BasePart") then
		look.root = root
		addTrail(trailFolder, root, look)
	end
	if auraFolder then
		for _, source in auraFolder:GetChildren() do
			local part = if source:IsA("Attachment") then character:FindFirstChild(partName(source)) else nil
			if part and part:IsA("BasePart") then
				local copy = source:Clone()
				copy.Parent = part
				table.insert(look.created, copy)
			end
		end
	end
	return look
end

-- Applique les cosmétiques équipés au personnage actuel (attend ses parties, puis crée tout d'un coup).
local function refresh(target: Player)
	local version = (versions[target] or 0) + 1
	versions[target] = version
	clear(target)
	local character = target.Character
	if not character then
		return
	end
	local equipped = Equipped.decode(target:GetAttribute("Equipped"))
	if target == player and trying then
		equipped[trying.category] = trying.id
	end
	if not (asset("Trails", equipped.Trails) or asset("Auras", equipped.Auras)) then
		return
	end
	task.spawn(function()
		character:WaitForChild("HumanoidRootPart", WAIT_PART) -- les autres parties arrivent avec la racine
		if versions[target] ~= version or not character.Parent then
			return -- changé, réapparu ou parti pendant l'attente
		end
		local look = Cosmetics.dress(character, equipped)
		if look then
			looks[target] = look
		end
	end)
end

-- Essaie un objet sur son propre personnage (boutique), sur l'écran du joueur seulement ; nil : retour à l'équipé.
function Cosmetics.tryOn(category: string?, id: string?)
	local wanted = if category and id then { category = category, id = id } else nil
	local same = if wanted and trying
		then wanted.category == trying.category and wanted.id == trying.id
		else wanted == trying
	if same then
		return
	end
	trying = wanted
	refresh(player)
end

-- Dash de `target` pendant `duration` s : traînée allumée, éclat au départ puis à l'arrivée.
-- Vrai si le joueur a une traînée achetée posée sur son personnage (CharacterFx cache alors la blanche).
function Cosmetics.hasTrail(target: Player): boolean
	local look = looks[target]
	return look ~= nil and look.root ~= nil
end

function Cosmetics.dash(target: Player, duration: number)
	local look = looks[target]
	local root = look and look.root
	if not (look and root) then
		return
	end
	look.dashes += 1
	local id = look.dashes
	if look.trail then
		look.trail.Enabled = true
	end
	emit(look.start, root.Position)
	task.delay(duration, function()
		if looks[target] ~= look then
			return -- effets retirés entre-temps
		end
		emit(look.arrival, root.Position)
		if look.trail and look.dashes == id then
			look.trail.Enabled = false
		end
	end)
end

local function watch(target: Player): { RBXScriptConnection }
	refresh(target)
	return {
		target.CharacterAdded:Connect(function()
			refresh(target)
		end),
		target.CharacterRemoving:Connect(function()
			versions[target] = (versions[target] or 0) + 1
			clear(target)
		end),
		target:GetAttributeChangedSignal("Equipped"):Connect(function()
			refresh(target)
		end),
		target:GetAttributeChangedSignal("DashingUntil"):Connect(function()
			if target == player then
				return -- son propre dash est lancé à l'appui (Controllers/Dash)
			end
			local untilTime = target:GetAttribute("DashingUntil")
			local now = workspace:GetServerTimeNow()
			if typeof(untilTime) == "number" and untilTime > now then
				Cosmetics.dash(target, math.min(untilTime - now, Config.Dash.Duration))
			end
		end),
	}
end

function Cosmetics.start()
	local function add(target: Player)
		connections[target] = watch(target)
	end
	Players.PlayerAdded:Connect(add)
	Players.PlayerRemoving:Connect(function(target)
		local list = connections[target]
		if list then
			for _, connection in list do
				connection:Disconnect()
			end
		end
		connections[target] = nil
		versions[target] = nil
		clear(target)
	end)
	for _, target in Players:GetPlayers() do
		add(target)
	end
end

return Cosmetics
