--!strict
-- Seconde chance (idée de Gwendal) : au dernier cœur perdu, le joueur est à terre (Round.knockDown) et peut payer en
-- Robux (Shared/Robux.revive) pour se relever avec 1 cœur. Une seule offre par Coupe, jamais à l'entraînement.
-- - Revive.offer(player, done) (Systems/Lives) : propose ; done(relevé ?) est appelé une fois, sauf si le joueur part.
-- - Revive.grant(player) (Systems/Purchases, sur le reçu Roblox seulement) : le relève. Faux si l'offre est finie.
-- - Attribut ReviveUntil sur le Player : fin de l'offre, 0 = aucune (fenêtre : Controllers/ReviveOffer).

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local AdminState = require(script.Parent.Parent.AdminState)
local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Robux = require(ReplicatedStorage.Shared.Robux)
local Round = require(script.Parent.Round)

local TICK = 0.1

local Revive = { Place = "Match" } -- partie seulement (Shared/Bootstrap)

type Offer = { endsAt: number, paying: boolean, confirmed: boolean, done: (revived: boolean) -> () }
local offers: { [Player]: Offer } = {}
local used: { [Player]: true } = {} -- offre déjà faite pendant cette Coupe

local function setEnd(player: Player, offer: Offer, seconds: number)
	offer.endsAt = workspace:GetServerTimeNow() + seconds
	player:SetAttribute("ReviveUntil", offer.endsAt)
end

local function finish(player: Player, revived: boolean): boolean
	local offer = offers[player]
	if not offer then
		return false
	end
	offers[player] = nil
	if revived then
		Round.standUp(player)
		player:SetAttribute("Lives", 1) -- avant ReviveUntil : le client y lit s'il s'est relevé
	end
	player:SetAttribute("ReviveUntil", 0) -- avant l'invincibilité (done) : il montre la renaissance, pas une touche
	offer.done(revived)
	return true
end

function Revive.offer(player: Player, done: (revived: boolean) -> ()): boolean
	if Robux.revive.product == 0 or Round.isTraining() or used[player] then
		return false
	end
	-- Pouvoir admin utilisé : il ne compte plus parmi les vivants (RoundRules.aliveCount), les autres ne l'attendent pas.
	if AdminState.used[player] or not Round.knockDown(player) then
		return false
	end
	used[player] = true
	local offer: Offer = { endsAt = 0, paying = false, confirmed = false, done = done }
	offers[player] = offer
	setEnd(player, offer, Config.Revive.OfferTime)
	return true
end

function Revive.grant(player: Player): boolean
	return finish(player, true)
end

function Revive.init()
	Net.on("Revive", function(pay: unknown)
		return type(pay) == "boolean"
	end, function(player, pay: boolean)
		local offer = offers[player]
		if not offer or offer.paying then
			return
		end
		if not pay then
			finish(player, false)
			return
		end
		offer.paying = true
		setEnd(player, offer, Config.Revive.PayTime)
		MarketplaceService:PromptProductPurchase(player, Robux.revive.product)
	end)
	-- Vient du client : ne donne rien (le reçu seul relève) et ne règle l'attente qu'une fois, sinon un tricheur la
	-- prolongerait sans fin et bloquerait la Coupe.
	MarketplaceService.PromptProductPurchaseFinished:Connect(function(userId, product, bought)
		local player = Players:GetPlayerByUserId(userId)
		local offer = player and offers[player]
		if not (player and offer and offer.paying) or offer.confirmed or product ~= Robux.revive.product then
			return
		end
		if bought then
			offer.confirmed = true
			setEnd(player, offer, Config.Revive.ReceiptTime)
		else
			finish(player, false)
		end
	end)
	Round.onPhaseChanged(function(_, state)
		if state.phase == "Starting" then
			table.clear(used)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		offers[player] = nil
		used[player] = nil
	end)

	-- Studio seulement, comme DebugHit (Systems/Lives) : se relever sans passer par un achat.
	if RunService:IsStudio() then
		local debugRevive = Instance.new("BindableFunction")
		debugRevive.Name = "DebugRevive"
		debugRevive.OnInvoke = Revive.grant
		debugRevive.Parent = ServerStorage
	end
end

function Revive.start()
	while true do
		task.wait(TICK)
		local now = workspace:GetServerTimeNow()
		for player, offer in table.clone(offers) do
			if now >= offer.endsAt then
				local ok, err = pcall(finish, player, false)
				if not ok then
					warn(`[Revive] {err}`)
				end
			end
		end
	end
end

return Revive
