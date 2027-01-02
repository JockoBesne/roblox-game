--!strict
-- Cosmétiques équipés, vus sur tous les personnages, dans le hub et en partie (#160). Affichage seulement : le
-- serveur publie l'attribut Equipped de chaque joueur (Shared/Util/Equipped le lit). Contrat des effets (issue #160,
-- « Contrat des effets pour BBCypher »), dans ReplicatedStorage.Assets.Cosmetics.<Catégorie>.<Id> :
-- - Trails : Folder avec un Trail nommé Trail, accroché à TrailTop (0, 1, 0) et TrailBottom (0, -1, 0) sur le
--   HumanoidRootPart, allumé seulement pendant le dash. Attachments optionnels Start et Arrival (un ou plusieurs) :
--   leurs ParticleEmitter émettent une fois (attribut EmitCount) au départ et à l'arrivée du dash ; leur CFrame est leur
--   place par rapport au HumanoidRootPart (sol à -3). Avec l'attribut Follow, ils restent accrochés au joueur (ses
--   ParticleEmitter en LockedToPart le suivent s'il court encore après le dash).
--   Attachments optionnels Along (un ou plusieurs) : accrochés au HumanoidRootPart, ils émettent pendant le dash.
--   Attributs optionnels du Folder : Ghosts (nombre de copies fantômes laissées pendant le dash) et GhostColor.
--   Avec Along, le Trail est facultatif.
--   Attribut optionnel Grounded sur Start, Along ou Arrival : effet qui sort du sol, muet si le dash part en l'air.
--   Model optionnel Leap : objets 3D qui bondissent sous les pieds pendant un dash en l'air (Controllers/TrailLeap).
-- - Auras : Folder d'Attachments, chacun accroché à la partie R15 de son attribut Part (UpperTorso par défaut),
--   ses ParticleEmitter émettent en continu, ou seulement les pieds au sol avec l'attribut Grounded (sol fissuré…) :
--   ils s'effacent dès que le joueur saute. Un Model dedans : des objets animés (Controllers/AuraFx).
-- Effet absent des Assets (pas encore fait) : rien ne s'affiche, sans erreur.
-- Le dash des autres suit l'attribut DashingUntil (serveur) ; le sien part à l'appui (Controllers/Dash).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Equipped = require(ReplicatedStorage.Shared.Util.Equipped)
local AuraFx = require(script.Parent.AuraFx)
local Ghosts = require(script.Parent.Ghosts)
local Images = require(script.Parent.Images)
local Quality = require(script.Parent.Quality)
local TrailLeap = require(script.Parent.TrailLeap)

local DEFAULT_EMIT = 8 -- particules par émetteur Start/Arrival sans attribut EmitCount
local MAX_GHOSTS = 5
local FLOOR_CHECK = 0.05 -- secondes entre deux regards sous les pieds (attribut Grounded)
local AIR_CHECKS = 2 -- regards de suite sans sol avant d'effacer : une marche ne fait pas clignoter
local FLOOR_REACH = 0.5 -- studs sous les pieds encore comptés comme « au sol » (pentes, marches)
local WAIT_PART = 10 -- secondes d'attente des parties du personnage

type Burst = { point: Attachment, offset: CFrame, grounded: boolean }

export type Look = {
	created: { Instance }, -- tout ce qu'on a créé, détruit au changement, à la réapparition ou au départ
	removeObjects: (() -> ())?, -- objets animés de l'aura (Controllers/AuraFx)
	root: BasePart?,
	trail: Trail?,
	start: { Burst },
	arrival: { Burst },
	ghosts: number,
	ghostColor: Color3,
	along: { ParticleEmitter }, -- allumés seulement pendant le dash
	leap: Model?, -- modèle qui bondit pendant un dash en l'air
	inAir: boolean, -- le dash en cours est parti en l'air : ce qui sort du sol se tait
	ground: { ParticleEmitter }, -- couches d'aura visibles seulement les pieds au sol
	onFloor: boolean,
	airChecks: number, -- regards de suite sans sol
	dashes: number, -- numéro du dernier dash : un dash plus récent garde la traînée allumée
}

local Cosmetics = {}

local player = Players.LocalPlayer
local looks: { [Player]: Look } = {}
local versions: { [Player]: number } = {} -- une nouvelle application annule celle encore en attente des parties
local connections: { [Player]: { RBXScriptConnection } } = {}

local function asset(category: string, id: string?): Instance?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local folder = assets and assets:FindFirstChild("Cosmetics")
	folder = folder and folder:FindFirstChild(category)
	return if folder and id then folder:FindFirstChild(id) else nil
end

function Cosmetics.undress(look: Look?)
	if look then
		if look.removeObjects then
			look.removeObjects()
		end
		for _, instance in look.created do
			instance:Destroy()
		end
		look.root = nil -- un dash en cours s'arrête là
	end
end

local function clear(target: Player)
	Cosmetics.undress(looks[target])
	looks[target] = nil
end

local function emit(bursts: { Burst }, cframe: CFrame, character: Model, inAir: boolean)
	for _, burst in bursts do
		if burst.grounded and inAir then
			continue
		end
		burst.point.WorldCFrame = cframe * burst.offset
		for _, child in burst.point:GetChildren() do
			if child:IsA("ParticleEmitter") then
				local count = child:GetAttribute("EmitCount")
				local full = if typeof(count) == "number" and count == count
					then math.clamp(count, 0, 100)
					else DEFAULT_EMIT
				child:Emit(Quality.count(full, character))
			end
		end
	end
end

-- Attachments Start ou Arrival copiés sous le Terrain (position libre, en coordonnées du monde) ou sur le joueur (Follow),
-- réutilisés à chaque dash.
local function burstPoints(folder: Instance, name: string, root: BasePart, look: Look): { Burst }
	local bursts = {}
	for _, source in folder:GetChildren() do
		if source.Name == name and source:IsA("Attachment") then
			local copy = source:Clone()
			copy.Parent = if source:GetAttribute("Follow") then root else workspace.Terrain
			table.insert(look.created, copy)
			table.insert(bursts, {
				point = copy,
				offset = source.CFrame,
				grounded = source:GetAttribute("Grounded") == true,
			})
		end
	end
	return bursts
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
		trail.Name = "DashPath" -- Controllers/Mogged ne rallume pas ce nom (« DashTrail » est la traînée blanche de CharacterFx)
		trail.Enabled = false
		trail.Attachment0 = top
		trail.Attachment1 = bottom
		trail.Parent = root
		table.insert(look.created, top)
		table.insert(look.created, bottom)
		table.insert(look.created, trail)
		look.trail = trail
	end
	look.start = burstPoints(folder, "Start", root, look)
	look.arrival = burstPoints(folder, "Arrival", root, look)
	local leap = folder:FindFirstChild("Leap")
	look.leap = if leap and leap:IsA("Model") then leap else nil
	local ghosts, ghostColor = folder:GetAttribute("Ghosts"), folder:GetAttribute("GhostColor")
	if typeof(ghosts) == "number" and ghosts == ghosts then
		look.ghosts = math.clamp(ghosts, 0, MAX_GHOSTS)
	end
	if typeof(ghostColor) == "Color3" then
		look.ghostColor = ghostColor
	end
	for _, child in folder:GetChildren() do
		if child.Name == "Along" and child:IsA("Attachment") then
			local copy = child:Clone()
			for _, emitter in copy:GetChildren() do
				if emitter:IsA("ParticleEmitter") then
					emitter.Enabled = false
					emitter.Name = "DashTrail" -- Controllers/Mogged ne rallume pas ce nom : un dash peut finir pendant sa scène
					table.insert(look.along, emitter)
				end
			end
			copy.Parent = root
			table.insert(look.created, copy)
		end
	end
end

-- Allume ou éteint la traînée posée : son Trail et ses particules Along.
function Cosmetics.setTrail(look: Look, on: boolean)
	if look.trail then
		look.trail.Enabled = on
	end
	for _, emitter in look.along do
		local point = emitter.Parent
		emitter.Enabled = on and not (look.inAir and point ~= nil and point:GetAttribute("Grounded") == true)
	end
end

local function partName(attachment: Instance): string
	local name = attachment:GetAttribute("Part")
	return if typeof(name) == "string" then name else "UpperTorso"
end

-- Pose les effets `equipped` (catégorie → id) sur un personnage R15 déjà chargé : celui d'un joueur, un mannequin de
-- la boutique (Controllers/Mannequins) ou le sosie de l'aperçu (Controllers/CosmeticDemo). Nil si aucun effet n'existe. À retirer avec Cosmetics.undress.
function Cosmetics.dress(character: Model, equipped: { [string]: string? }): Look?
	local trailFolder = asset("Trails", equipped.Trails)
	local auraFolder = asset("Auras", equipped.Auras)
	if not (trailFolder or auraFolder) then
		return nil
	end
	local look: Look = {
		created = {},
		root = nil,
		along = {},
		leap = nil,
		inAir = false,
		ground = {},
		onFloor = true,
		airChecks = 0,
		start = {},
		arrival = {},
		ghosts = 0,
		ghostColor = Color3.new(1, 1, 1),
		dashes = 0,
	}
	local root = character:FindFirstChild("HumanoidRootPart")
	if trailFolder and root and root:IsA("BasePart") then
		look.root = root
		addTrail(trailFolder, root, look)
		-- Une particule vit moins d'une seconde : sans ça, le premier dash finit avant l'arrivée de ses images.
		task.spawn(Images.load, { trailFolder })
	end
	if auraFolder then
		local points: { Attachment } = {}
		for _, source in auraFolder:GetChildren() do
			local part = character:FindFirstChild(partName(source))
			if source:IsA("Attachment") and part and part:IsA("BasePart") then
				local copy = source:Clone()
				copy.Parent = part
				table.insert(look.created, copy)
				table.insert(points, copy)
				if source:GetAttribute("Grounded") then
					for _, emitter in copy:GetChildren() do
						if emitter:IsA("ParticleEmitter") then
							table.insert(look.ground, emitter)
						end
					end
				end
			end
		end
		look.removeObjects = AuraFx.wear(character, auraFolder.Name, points)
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
	local auraFolder = asset("Auras", equipped.Auras)
	if not (auraFolder or asset("Trails", equipped.Trails)) then
		return
	end
	task.spawn(function()
		character:WaitForChild("HumanoidRootPart", WAIT_PART)
		if auraFolder then
			-- À l'apparition, les parties arrivent une par une, après la racine : les attendre toutes.
			character:WaitForChild("Humanoid", WAIT_PART)
			character:WaitForChild("Head", WAIT_PART)
			character:WaitForChild("UpperTorso", WAIT_PART)
			for _, child in auraFolder:GetChildren() do
				if child:IsA("Attachment") then
					character:WaitForChild(partName(child), WAIT_PART)
				end
			end
		end
		if versions[target] ~= version or not character.Parent then
			return -- changé, réapparu ou parti pendant l'attente
		end
		local look = Cosmetics.dress(character, equipped)
		if look then
			looks[target] = look
		end
	end)
end

-- Vrai si le joueur a une traînée achetée posée sur son personnage (CharacterFx cache alors la blanche).
function Cosmetics.hasTrail(target: Player): boolean
	local look = looks[target]
	return look ~= nil and look.root ~= nil
end

-- Vrai si le personnage a un sol sous les pieds. Un rayon plutôt que FloorMaterial : il vaut aussi pour les autres joueurs.
local function onFloor(character: Model): boolean
	local root = character:FindFirstChild("HumanoidRootPart")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not (humanoid and root and root:IsA("BasePart")) then
		return true
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.CollisionGroup = Config.PlayersGroup
	params.FilterDescendantsInstances = { character }
	params.RespectCanCollide = true -- une zone invisible n'est pas un sol
	local reach = humanoid.HipHeight + root.Size.Y / 2 + FLOOR_REACH
	return workspace:Raycast(root.Position, Vector3.new(0, -reach, 0), params) ~= nil
end

-- Un dash de `duration` s avec la traînée de `look` : allumée, éclat au départ puis à l'arrivée.
-- `ground` : au sol ou non, si on le sait déjà (l'aperçu de la boutique n'a pas de sol) ; sinon on regarde sous ses pieds.
function Cosmetics.play(look: Look, character: Model, duration: number, ground: boolean?)
	local root = look.root
	if not root then
		return
	end
	look.dashes += 1
	local id = look.dashes
	local inAir = if ground == nil then not onFloor(character) else not ground
	look.inAir = inAir
	Cosmetics.setTrail(look, true)
	emit(look.start, root.CFrame, character, inAir)
	if look.leap and inAir then
		TrailLeap.play(look.leap, character, root, Config.Dash.Duration) -- pas `duration` : chez les autres, c'est le temps restant
	end
	if look.ghosts > 0 then
		Ghosts.play(character, root, look.ghostColor, look.ghosts, duration)
	end
	task.delay(duration, function()
		if look.root ~= root then
			return -- effets retirés entre-temps
		end
		-- Dash au sol fini au-dessus du vide : rien ne sort du sol à l'arrivée (sauf le sosie de la boutique, sans sol).
		local leftFloor = Players:GetPlayerFromCharacter(character) ~= nil and not onFloor(character)
		emit(look.arrival, root.CFrame, character, inAir or leftFloor)
		if look.dashes == id then
			Cosmetics.setTrail(look, false)
		end
	end)
end

function Cosmetics.dash(target: Player, duration: number, ground: boolean?)
	local look, character = looks[target], target.Character
	if look and character then
		Cosmetics.play(look, character, duration, ground)
	end
end

-- Efface les couches Grounded en l'air, les ramène à l'atterrissage.
local function updateGround()
	if ReplicatedStorage:GetAttribute("Phase") == "End" and ReplicatedStorage:GetAttribute("Won") == true then
		return -- Controllers/Mogged éteint les personnages pendant sa scène, puis remet ce qu'il a trouvé
	end
	for target, look in looks do
		local character = target.Character
		if #look.ground > 0 and character then
			look.airChecks = if onFloor(character) then 0 else look.airChecks + 1
			local grounded = look.airChecks < AIR_CHECKS
			if grounded ~= look.onFloor then
				look.onFloor = grounded
				for _, emitter in look.ground do
					emitter.Enabled = grounded
					if grounded then
						emitter:Emit(1) -- sans attendre la prochaine naissance (jusqu'à 4 s)
					else
						emitter:Clear()
					end
				end
			end
		end
	end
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
	local waited = 0
	RunService.Heartbeat:Connect(function(dt)
		waited += dt
		if waited >= FLOOR_CHECK then
			waited = 0
			updateGround()
		end
	end)
end

return Cosmetics
