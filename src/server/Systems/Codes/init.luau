--!strict
-- Codes cadeaux (hub) : des pièces ou un cosmétique contre un code, annoncé au groupe ou envoyé à une seule personne.
-- Les codes ne sont PAS dans le dépôt (il est public) : ils sont dans la place du hub, sous ServerStorage.GiftCodes.
-- Nom de l'objet = le code, en majuscules sans espaces. Retirer l'objet ferme le code. Les joueurs ne voient jamais ServerStorage.
-- - IntValue : des pièces, pour tout le monde.
-- - StringValue : un cosmétique (id de Shared/Catalog, ex. FrostAura), pour UN SEUL joueur : le premier qui tape le code.
-- - Attribut Uses (nombre) sur l'un ou l'autre : combien de joueurs peuvent s'en servir ; 0 = tout le monde.
-- Codes limités : joueurs déjà servis dans le DataStore GiftCodes (clé = le code), commun à tous les serveurs. Ne pas
-- réutiliser le nom d'un ancien code : il est déjà épuisé. Joueur parti avant la réponse : sa place est gardée, il retape le code.
-- RedeemCode(texte) : réponse dans l'attribut CodeResult du Player (JSON { S = statut, C = pièces, I = objet, N = numéro }).

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Catalog = require(ReplicatedStorage.Shared.Catalog)
local Check = require(ReplicatedStorage.Shared.Util.Check)
local Net = require(ReplicatedStorage.Shared.Net)
local Place = require(ReplicatedStorage.Shared.Place)
local Analytics = require(script.Parent.Parent.Analytics)
local PlayerData = require(script.Parent.PlayerData)
local CodeRules = require(script.CodeRules)

local MAX_LENGTH = 32
local ATTEMPTS = 3
local MAX_TAGGED = 4 -- numéros de compte que Roblox accepte d'attacher à une clé (effacement sur demande)

local Codes = {}

-- Dernière liste connue de chaque code : un code épuisé répond sans déranger Roblox. En Studio, c'est la seule.
local known: { [string]: { number } } = {}
local busy: { [Player]: true } = {} -- demande en cours : un double clic ne prend pas deux places

local function prizeOf(object: Instance?): CodeRules.Prize?
	if not object then
		return nil
	end
	local value: unknown = if object:IsA("IntValue")
		then object.Value
		elseif object:IsA("StringValue") then object.Value
		else nil
	return CodeRules.prize(value, object:GetAttribute("Uses"))
end

-- Prend une des places d'un code limité. nil : Roblox n'a pas répondu. Peut attendre (appel réseau).
-- ponytail: tous les joueurs servis dans une seule clé ; au-delà de ~100 000 par code, compter autrement.
local function claim(code: string, userId: number, uses: number): boolean?
	local guess = CodeRules.claim(known[code] or {}, userId, uses)
	if not guess then
		return false
	elseif Catalog.studioTest then
		known[code] = guess
		return true
	end
	for attempt = 1, ATTEMPTS do
		local accepted = false
		local ok, err = pcall(function()
			DataStoreService:GetDataStore("GiftCodes"):UpdateAsync(code, function(old: any): (any, { number }?)
				local list = CodeRules.claim(if typeof(old) == "table" then old else {}, userId, uses)
				accepted = list ~= nil
				known[code] = list or old
				return list, if list and #list <= MAX_TAGGED then list else nil -- nil : rien n'est écrit
			end)
		end)
		if ok then
			return accepted
		end
		warn(`[Codes] essai {attempt}/{ATTEMPTS} : {err}`)
		if attempt < ATTEMPTS then
			task.wait(attempt)
		end
	end
	return nil
end

function Codes.init()
	if Place ~= "Hub" then
		return
	end
	-- Un code mal saisi répondrait « inconnu » sans rien dire : le signaler au démarrage.
	local folder = ServerStorage:FindFirstChild("GiftCodes")
	for _, child in if folder then folder:GetChildren() else {} do
		if not prizeOf(child) or CodeRules.normalize(child.Name) ~= child.Name or #child.Name > MAX_LENGTH then
			warn(
				`[Codes] « {child.Name} » ignoré : nom en majuscules sans espaces, IntValue (pièces) ou StringValue (id du catalogue), Uses entier`
			)
		end
	end
	local answers = 0
	local function answer(player: Player, status: CodeRules.Status, prize: CodeRules.Prize?)
		answers += 1
		local won = if status == "Ok" then prize else nil
		player:SetAttribute(
			"CodeResult",
			HttpService:JSONEncode({
				S = status,
				C = if won then won.coins else 0,
				I = if won then won.item else nil,
				N = answers,
			})
		)
	end
	Net.on("RedeemCode", function(text: unknown): boolean
		return Check.string(text, MAX_LENGTH)
	end, function(player, text: string)
		if busy[player] then
			return
		end
		local code = CodeRules.normalize(text)
		local codes = ServerStorage:FindFirstChild("GiftCodes")
		local prize = prizeOf(if codes then codes:FindFirstChild(code) else nil)
		-- D'abord sans rien changer : un code à une seule place ne doit pas être gâché par qui a déjà l'objet.
		local status: CodeRules.Status? = nil
		PlayerData.apply(player, function(data)
			status = CodeRules.check(data, code, prize)
			return false
		end)
		if not status then
			return -- sauvegarde pas encore chargée
		end
		if status == "Ok" and prize and prize.uses then
			busy[player] = true
			local accepted = claim(code, player.UserId, prize.uses)
			busy[player] = nil
			if not accepted then
				status = if accepted == nil then "Retry" else "Used"
			end
		end
		if status ~= "Ok" then
			answer(player, status :: CodeRules.Status, nil)
			return
		end
		PlayerData.apply(player, function(data)
			local result: CodeRules.Status = CodeRules.redeem(data, code, prize)
			answer(player, result, prize)
			if result ~= "Ok" then
				return false
			end
			if prize and prize.coins > 0 then
				Analytics.coinsEarned(player, prize.coins, data.Coins, "Code")
			end
			return true
		end)
	end, { rate = 0.5, burst = 3 }) -- lent : pas de devinette à la chaîne
end

return Codes
