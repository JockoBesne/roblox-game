--!strict
-- Objets reçus mais pas encore regardés au vestiaire : boutique, coffre, pass ou achat Robux, tout passe par l'attribut
-- Owned du joueur. Aucun affichage ici : Controllers/Profile pose les pastilles (MA CARTE → VESTIAIRE → catégorie) et
-- l'étiquette « NOUVEAU » sur la case.
-- - NewItems.isNew(id), NewItems.count(catégorie?) ; see(ids) : le joueur vient de les voir ; changed : à recompter.
-- Gardé d'une place à l'autre (partie, puis hub), oublié quand il quitte le jeu, comme Controllers/Achievements.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TeleportService = game:GetService("TeleportService")

local Catalog = require(ReplicatedStorage.Shared.Catalog)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)

local NewItems = {
	changed = Signal.new() :: Signal.Signal<>,
}

local SETTING = "NewItems" -- réglage de téléportation : ids séparés par des virgules
local fresh: { [string]: boolean } = {}
local known: { [string]: boolean }? = nil -- nil : première liste pas encore reçue ; ce qu'elle contient était déjà à lui

local function update()
	local ids = {}
	for id in fresh do
		table.insert(ids, id)
	end
	TeleportService:SetTeleportSetting(SETTING, table.concat(ids, ","))
	NewItems.changed.fire()
end

local function read()
	local raw = Players.LocalPlayer:GetAttribute("Owned")
	if typeof(raw) ~= "string" then
		return -- sauvegarde pas encore chargée
	end
	local ok, ids = pcall(HttpService.JSONDecode, HttpService, raw)
	if not ok or typeof(ids) ~= "table" then
		return
	end
	local before = known
	local now: { [string]: boolean } = {}
	for _, id in ids do
		now[id] = true
		if before and not before[id] and Catalog.byId[id] then
			fresh[id] = true
		end
	end
	for id in fresh do
		if not now[id] then
			fresh[id] = nil
		end
	end
	known = now
	update()
end

function NewItems.isNew(id: string): boolean
	return fresh[id] == true
end

function NewItems.count(category: Catalog.Category?): number
	local count = 0
	for id in fresh do
		if category == nil or Catalog.byId[id].category == category then
			count += 1
		end
	end
	return count
end

function NewItems.see(ids: { string })
	for _, id in ids do
		fresh[id] = nil
	end
	update()
end

function NewItems.start()
	local kept = TeleportService:GetTeleportSetting(SETTING)
	if typeof(kept) == "string" then
		for _, id in kept:split(",") do
			if Catalog.byId[id] then
				fresh[id] = true
			end
		end
	end
	Players.LocalPlayer:GetAttributeChangedSignal("Owned"):Connect(read)
	read()
end

return NewItems
