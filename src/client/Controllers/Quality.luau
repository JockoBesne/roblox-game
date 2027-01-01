--!strict
-- Réglage « Effets » du joueur : Auto, Haute ou Basse (menu Réglages, Shared/Util/Settings). En Basse, moins de particules,
-- de lumières et de post-traitement, pour les petits téléphones. Affichage seulement, chez ce joueur seulement.
-- - Effets continus : traités ici d'un coup, sans rien demander aux modules qui les créent. Les particules des autres joueurs
--   (auras, traînées, emotes…) et du décor sont réduites, les lumières des autres éteintes, celles du décor sans ombres,
--   et les effets coûteux de Lighting coupés. La valeur d'origine attend dans un attribut (Quality_…) : Haute la remet.
-- - Effets ponctuels (Emit, copies du corps) : le module qui les lance demande combien.
--     Quality.count(n, personnage) : particules à émettre ; moins pour un autre joueur, tout pour soi et les mannequins.
--     Quality.count(n) : décor et fêtes, moins pour tout le monde.
--     Quality.spares(personnage) : vrai en Basse pour le personnage d'un autre joueur.
--     Quality.low() : vrai en Basse.
--     Quality.setRate(émetteur, débit) : changer le débit d'un émetteur continu déjà posé.
-- - Jamais touché, car ça sert à jouer : balles, leurs ombres et leurs éclatements (Workspace.Balls), canons
--   (Workspace.Arena.Cannons), tribune (Workspace.Tribune), interface. Tout ce qui n'est pas cité plus haut reste entier.
-- Auto passe en Basse si le jeu rame longtemps (Shared/Util/Quality), et y reste jusqu'à la fin de la visite, d'une place à
-- l'autre aussi : pas d'aller-retour entre les deux.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")
local UserInputService = game:GetService("UserInputService")

local Rules = require(ReplicatedStorage.Shared.Util.Quality)
local Settings = require(script.Parent.Settings)

local Quality = {}

local MEMORY = "QualitySlow" -- TeleportService : Auto a déjà choisi Basse pendant cette visite
local PREFIX = "Quality_" -- attribut qui garde la valeur d'origine d'une propriété
local CHANGED = { "Rate", "Enabled", "Shadows" }
local HEAVY = { "BloomEffect", "BlurEffect", "DepthOfFieldEffect", "SunRaysEffect" } -- pas les couleurs : elles font l'ambiance

local player = Players.LocalPlayer
local mode = "auto" -- Shared/Util/Settings.effects
local slow = false -- Auto a choisi Basse
local low = false

function Quality.low(): boolean
	return low
end

local function isOther(character: Instance): boolean
	local owner = if character:IsA("Model") then Players:GetPlayerFromCharacter(character) else nil
	return owner ~= nil and owner ~= player
end

function Quality.spares(character: Instance): boolean
	return low and isOther(character)
end

function Quality.count(count: number, character: Instance?): number
	return if low and (character == nil or isOther(character)) then Rules.count(count) else count
end

local function change(item: Instance, property: string, value: any)
	local name = PREFIX .. property
	if item:GetAttribute(name) == nil then
		local object = item :: any
		item:SetAttribute(name, object[property])
		object[property] = value
	end
end

local function restore(item: Instance)
	for _, property in CHANGED do
		local name = PREFIX .. property
		local value = item:GetAttribute(name)
		if value ~= nil then
			local object = item :: any
			object[property] = value
			item:SetAttribute(name, nil)
		end
	end
end

-- À qui est cet effet du monde : au décor, à un autre joueur, ou nil (à soi, ou à ne pas toucher).
local function ownerOf(item: Instance): string?
	local top, below = item, item
	while top.Parent ~= workspace do
		local parent = top.Parent
		if not parent then
			return nil -- retiré entre-temps
		end
		top, below = parent, top
	end
	if top.Name == "Hub" or (top.Name == "Arena" and below.Name ~= "Cannons") then
		return "decor"
	end
	return if isOther(top) then "other" else nil
end

local function treat(item: Instance)
	if not low then
		restore(item)
	elseif item:IsA("ParticleEmitter") then
		-- Rate à 0 : il n'émet que par éclats, ou son module ne l'a pas encore réglé.
		if item.Rate > 0 and ownerOf(item) then
			change(item, "Rate", Rules.rate(item.Rate, item.Lifetime.Min))
		end
	elseif item:IsA("Light") then
		local owner = ownerOf(item)
		if owner == "other" and item.Enabled then
			change(item, "Enabled", false)
		elseif owner == "decor" and (item :: any).Shadows then
			change(item, "Shadows", false)
		end
	end
end

-- Pour un module qui change le débit d'un émetteur déjà posé sur un joueur (combo, course) : sans ça, la réduction serait
-- perdue, et Haute remettrait un vieux débit.
function Quality.setRate(emitter: ParticleEmitter, rate: number)
	emitter:SetAttribute(PREFIX .. "Rate", nil)
	emitter.Rate = rate
	if low then
		treat(emitter)
	end
end

local function treatLighting(item: Instance)
	if not low then
		restore(item)
	elseif table.find(HEAVY, item.ClassName) and (item :: any).Enabled then
		change(item, "Enabled", false)
	end
end

local function update()
	local wanted = mode == "low" or (mode == "auto" and slow)
	if wanted == low then
		return
	end
	low = wanted
	for _, item in Lighting:GetChildren() do
		treatLighting(item)
	end
	local roots: { Instance } = {}
	for _, name in { "Hub", "Arena" } do
		local root = workspace:FindFirstChild(name)
		if root then
			table.insert(roots, root)
		end
	end
	for _, other in Players:GetPlayers() do
		if other ~= player and other.Character then
			table.insert(roots, other.Character)
		end
	end
	for _, root in roots do
		for _, item in root:GetDescendants() do
			if item:IsA("ParticleEmitter") or item:IsA("Light") then
				treat(item)
			end
		end
	end
end

-- Choix du menu Réglages, tout de suite (la sauvegarde ne part qu'à sa fermeture).
function Quality.preview(wanted: string)
	mode = wanted
	update()
end

function Quality.start()
	slow = TeleportService:GetTeleportSetting(MEMORY) == true
	Settings.changed.connect(function()
		Quality.preview(Settings.get().Effects)
	end)
	Quality.preview(Settings.get().Effects)

	-- Ce qui arrive ensuite : aura d'un joueur qui entre, arène suivante et son ambiance.
	workspace.DescendantAdded:Connect(function(item)
		if low and (item:IsA("ParticleEmitter") or item:IsA("Light")) then
			task.defer(treat, item) -- certains modules règlent leur émetteur juste après l'avoir posé
		end
	end)
	Lighting.ChildAdded:Connect(function(item)
		if low then
			treatLighting(item)
		end
	end)

	local watch = Rules.watch()
	local away = false -- fenêtre en arrière-plan
	UserInputService.WindowFocusReleased:Connect(function()
		away = true
	end)
	UserInputService.WindowFocused:Connect(function()
		away = false
	end)
	player.OnTeleport:Connect(function()
		watch = Rules.watch() -- départ, ou départ raté : la mesure reprend après un moment
	end)
	RunService.Heartbeat:Connect(function(dt)
		if mode ~= "auto" or slow then
			return
		end
		if Rules.step(watch, dt, away or not game:IsLoaded()) then
			slow = true
			TeleportService:SetTeleportSetting(MEMORY, true)
			update()
		end
	end)
end

return Quality
