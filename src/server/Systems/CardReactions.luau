--!strict
-- Cartes bonus qui réagissent à ce qui se passe pendant la vague (#227). Les effets permanents sont dans
-- Systems/Bonuses, les règles pures dans BonusRules.
-- - Élan : une esquive en figure accélère le joueur un moment (attribut MomentumUntil, lu par Bonuses.refresh).
-- - Bulle d'aura, Tempête d'aura : à chaque palier de combo, une fois par vague.
-- - Onde de choc : un cœur perdu fait éclater les balles proches.
-- - Sans-faute : pièces en plus si aucune balle n'a touché pendant la vague (une bulle qui bloque compte comme touché).
-- Attributs pour les effets côté client (temps serveur du dernier effet) : ShockwaveAt, AuraStormAt, FlawlessAt.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Bonuses = require(script.Parent.Bonuses)
local BonusRules = require(script.Parent.Bonuses.BonusRules)
local Cannons = require(script.Parent.Cannons)
local Combo = require(script.Parent.Combo)
local Lives = require(script.Parent.Lives)
local Round = require(script.Parent.Round)
local RoundRules = require(script.Parent.Round.RoundRules)

local CardReactions = { Place = "Match" } -- partie seulement (Shared/Bootstrap)

-- Depuis le début de la vague : joueurs touchés, et ceux qui ont déjà eu leur bulle ou leur tempête.
local touched: { [Player]: true } = {}
local bubbled: { [Player]: true } = {}
local stormed: { [Player]: true } = {}

local function onGrazed(player: Player, combo: number, points: number)
	local now = workspace:GetServerTimeNow()
	local previous = combo - points
	if points >= Config.Combo.TrickPoints and Bonuses.count(player, "Momentum") > 0 then
		player:SetAttribute("MomentumUntil", now + Config.Bonuses.MomentumTime)
		Bonuses.refresh(player)
		task.delay(Config.Bonuses.MomentumTime + 0.05, function()
			if player.Parent then
				Bonuses.refresh(player) -- sans effet si une autre esquive a prolongé l'élan
			end
		end)
	end
	if
		player:GetAttribute("AuraBubble") == true
		and not bubbled[player]
		and player:GetAttribute("Shield") ~= true -- déjà une bulle : on garde celle-ci pour le palier suivant
		and BonusRules.crossed(previous, combo, Config.Bonuses.AuraBubbleEvery)
	then
		bubbled[player] = true
		Lives.giveShield(player)
	end
	if
		player:GetAttribute("AuraStorm") == true
		and not stormed[player]
		and BonusRules.crossed(previous, combo, Config.Bonuses.AuraStormEvery)
	then
		stormed[player] = true
		player:SetAttribute("AuraStormAt", now)
		task.defer(Cannons.burst)
	end
end

local function onHit(player: Player, outcome: Lives.HitOutcome)
	touched[player] = true
	if outcome == "Shield" or Bonuses.count(player, "Shockwave") == 0 then
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		player:SetAttribute("ShockwaveAt", workspace:GetServerTimeNow())
		task.defer(Cannons.burst, root.Position, Config.Bonuses.ShockwaveRadius)
	end
end

local function onPhaseChanged(previous: RoundRules.State, state: RoundRules.State)
	if state.phase == "Wave" and previous.phase ~= "Wave" then
		table.clear(touched)
		table.clear(bubbled)
		table.clear(stormed)
	elseif previous.phase == "Wave" and (state.phase == "Pause" or (state.phase == "End" and state.won)) then
		for _, player in Players:GetPlayers() do
			local cards = Bonuses.count(player, "Flawless")
			if cards > 0 and not touched[player] and Round.isPlaying(player) then
				Lives.addCoins(player, Config.Bonuses.FlawlessCoins * cards, "Sans-faute")
				player:SetAttribute("FlawlessAt", workspace:GetServerTimeNow())
			end
		end
	end
end

function CardReactions.init()
	Combo.grazed.connect(onGrazed)
	Lives.hitTaken.connect(onHit)
	Round.onPhaseChanged(onPhaseChanged)
	Players.PlayerRemoving:Connect(function(player)
		touched[player] = nil
		bubbled[player] = nil
		stormed[player] = nil
	end)
end

return CardReactions
