--!strict
-- Images toujours affichées. Roblox ne redemande jamais une image dont le téléchargement a raté : elle reste invisible
-- jusqu'à la fin de la visite. Ici, on la redemande sous une autre adresse jusqu'à ce qu'elle arrive, et on corrige tout
-- ce qui l'utilise déjà (interface, décor, effets, modèles de ReplicatedStorage.Assets).
--   Images.load(list) : télécharge d'avance (adresses, ou objets avec tout leur contenu). Attend le premier essai ; ce qui
--     a raté est redemandé ensuite tout seul. Remplace ContentProvider:PreloadAsync pour les images.
--   Images.wanted(image) : l'adresse à afficher en ce moment, pour qui change son image en continu (Controllers/ItemFilms).
--   Images.failed(image) : vrai tant que l'image est refusée.

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Images = {}

local FIRST, LONGEST = 0.5, 30 -- s avant le deuxième essai ; doublé à chaque échec, sans dépasser LONGEST
local EVERY = 0.5 -- s entre deux contrôles
local SWEEP = 2 -- s entre deux passages sur l'écran, seulement si une image a changé d'adresse
local MOST = 20 -- essais : au-delà (8 minutes), l'image est vraiment refusée
local PROPERTY: { [string]: string } = {
	ImageLabel = "Image",
	ImageButton = "Image",
	Decal = "Texture",
	Texture = "Texture",
	ParticleEmitter = "Texture",
	Beam = "Texture",
	Trail = "Texture",
}

local tries: { [string]: number } = {} -- par numéro d'image : essais en plus du premier
local retryAt: { [string]: number } = {}
local pending: { [string]: boolean } = {} -- images du jeu pas encore arrivées
local known: { [string]: boolean } = {} -- images déjà vues, arrivées ou non

local function numberOf(image: string): string?
	return string.match(image, "^rbxassetid://(%d+)$") or string.match(image, "[?&]id=(%d+)&try=%d+$")
end

local function address(image: string): string
	local id = numberOf(image)
	local try = id and tries[id]
	return if try then `https://www.roblox.com/asset/?id={id}&try={try}` else image
end

function Images.failed(image: string): boolean
	local status = ContentProvider:GetAssetFetchStatus(address(image))
	return status == Enum.AssetFetchStatus.Failure or status == Enum.AssetFetchStatus.TimedOut
end

function Images.wanted(image: string): string
	local id = numberOf(image)
	if id and (tries[id] or 0) < MOST and Images.failed(image) then
		local try, at = tries[id] or 0, retryAt[id]
		if not at then
			retryAt[id] = os.clock() + math.min(FIRST * 2 ^ try, LONGEST)
		elseif os.clock() >= at then
			retryAt[id] = nil
			tries[id] = try + 1
		end
	end
	return address(image)
end

-- Un effet peut remettre l'ancienne adresse à chaque image du jeu : il passe alors par Images.wanted (AuraStormFx).
-- Retient l'image d'un objet et lui donne la bonne adresse.
local function fix(object: Instance)
	local property = PROPERTY[object.ClassName]
	if not property then
		return
	end
	local image = (object :: any)[property]
	local id = numberOf(image)
	if not id then
		return
	end
	local right = address(image)
	if right ~= image then
		(object :: any)[property] = right
	end
	if not known[id] then
		known[id], pending[id] = true, true
	end
end

local function fixAll(root: Instance)
	for i, object in root:GetDescendants() do
		fix(object)
		if i % 2000 == 0 then
			task.wait() -- Assets : 13 000 objets
		end
	end
end

local function label(image: string): ImageLabel
	local holder = Instance.new("ImageLabel")
	holder.Image = image
	return holder
end

function Images.load(list: { any }) -- { string | Instance }
	local wanted: { Instance } = {}
	for _, entry in list do
		if typeof(entry) == "Instance" then
			fix(entry)
			for _, object in entry:GetDescendants() do
				fix(object)
			end
			table.insert(wanted, entry)
		elseif entry ~= "" then
			local holder = label(entry)
			fix(holder)
			table.insert(wanted, holder)
		end
	end
	ContentProvider:PreloadAsync(wanted)
end

function Images.start()
	local screen = Players.LocalPlayer:WaitForChild("PlayerGui")
	local assets = ReplicatedStorage:WaitForChild("Assets")
	for _, root in { screen, Workspace, assets } :: { Instance } do
		root.DescendantAdded:Connect(function(object)
			if PROPERTY[object.ClassName] then
				task.defer(fix, object) -- beaucoup reçoivent leur image juste après avoir été placés
			end
		end)
		fixAll(root)
	end
	local swept = 0
	while true do
		task.wait(EVERY)
		local again: { Instance } = {}
		for id in table.clone(pending) do
			local image = `rbxassetid://{id}`
			local now = Images.wanted(image)
			local status = ContentProvider:GetAssetFetchStatus(now)
			if status == Enum.AssetFetchStatus.Success then
				pending[id] = nil
			elseif status == Enum.AssetFetchStatus.None and (tries[id] or retryAt[id]) then
				table.insert(again, label(now)) -- nouvelle adresse, ou échec que Roblox a oublié entre-temps
			end
		end
		if #again > 0 then
			task.spawn(function()
				ContentProvider:PreloadAsync(again)
			end)
			fixAll(screen)
			fixAll(Workspace)
			fixAll(assets)
		elseif next(tries) and os.clock() - swept >= SWEEP then -- un écran a pu remettre l'ancienne adresse
			swept = os.clock()
			fixAll(screen)
		end
	end
end

return Images
