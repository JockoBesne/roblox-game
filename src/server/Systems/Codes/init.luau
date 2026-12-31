--!strict
-- Codes cadeaux (hub) : des pièces contre un code, annoncé au groupe.
-- Les codes ne sont PAS dans le dépôt (il est public) : ils sont dans la place du hub, sous ServerStorage.GiftCodes,
-- un IntValue par code (nom = le code en majuscules sans espaces, valeur = les pièces). Retirer l'objet ferme le code.
-- Les joueurs ne voient jamais ServerStorage.
-- RedeemCode(texte) : réponse dans l'attribut CodeResult du Player (JSON { S = statut, C = pièces, N = numéro }).

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Check = require(ReplicatedStorage.Shared.Util.Check)
local Net = require(ReplicatedStorage.Shared.Net)
local Place = require(ReplicatedStorage.Shared.Place)
local Analytics = require(script.Parent.Parent.Analytics)
local PlayerData = require(script.Parent.PlayerData)
local CodeRules = require(script.CodeRules)

local MAX_LENGTH = 32

local Codes = {}

local function valueOf(code: string): unknown
	local folder = ServerStorage:FindFirstChild("GiftCodes")
	local found = folder and folder:FindFirstChild(code)
	return if found and found:IsA("IntValue") then found.Value else nil
end

function Codes.init()
	if Place ~= "Hub" then
		return
	end
	-- Un code mal saisi répondrait « inconnu » sans rien dire : le signaler au démarrage.
	local folder = ServerStorage:FindFirstChild("GiftCodes")
	for _, child in if folder then folder:GetChildren() else {} do
		if not child:IsA("IntValue") or CodeRules.normalize(child.Name) ~= child.Name or #child.Name > MAX_LENGTH then
			warn(`[Codes] « {child.Name} » ignoré : il faut un IntValue, en majuscules sans espaces`)
		end
	end
	local answers = 0
	Net.on("RedeemCode", function(text: unknown): boolean
		return Check.string(text, MAX_LENGTH)
	end, function(player, text: string)
		local code = CodeRules.normalize(text)
		PlayerData.apply(player, function(data)
			local status, coins = CodeRules.redeem(data, code, valueOf(code))
			answers += 1
			player:SetAttribute("CodeResult", HttpService:JSONEncode({ S = status, C = coins, N = answers }))
			if status ~= "Ok" then
				return false
			end
			Analytics.coinsEarned(player, coins, data.Coins, "Code")
			return true
		end)
	end, { rate = 0.5, burst = 3 }) -- lent : pas de devinette à la chaîne
end

return Codes
