--!strict
-- Statistiques joueurs (AnalyticsService), lues dans le Creator Hub › Analytics : économie (pièces gagnées et
-- dépensées), parcours d'un nouveau joueur, arènes atteintes, vague atteinte en fin de Coupe.
-- Serveur seulement. Roblox ne les enregistre que dans le jeu publié : dans Studio, rien n'est envoyé.
-- Un envoi raté ne doit jamais gêner le jeu : chaque appel est protégé.
-- Noms courts et en nombre limité (pas de texte libre, pas d'identifiant de joueur) : les tableaux les regroupent.

local AnalyticsService = game:GetService("AnalyticsService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local CURRENCY = "Pieces"

-- Parcours d'un nouveau joueur, dans l'ordre (Roblox ne garde que la première fois de chaque étape).
local ONBOARDING = { "ArriveeHub", "FileAttente", "PremiereVague", "Vague5", "FinDeCoupe", "DeuxiemeCoupe" }

local Analytics = {}

local enabled = not RunService:IsStudio()
local stepsSent: { [Player]: { [number]: true } } = {}

local function send(what: string, fn: () -> ())
	if not enabled then
		return
	end
	local ok, err = pcall(fn :: () -> any)
	if not ok then
		warn(`[Analytics] {what} : {err}`)
	end
end

-- Pièces gagnées (`source` : "Vague", "Bonus"…), `balance` : pièces après le gain.
function Analytics.coinsEarned(player: Player, amount: number, balance: number, source: string)
	send("gain", function()
		AnalyticsService:LogEconomyEvent(
			player,
			Enum.AnalyticsEconomyFlowType.Source,
			CURRENCY,
			amount,
			balance,
			Enum.AnalyticsEconomyTransactionType.Gameplay.Name,
			source
		)
	end)
end

-- Pièces achetées en Robux (`offer` : id dans Shared/Robux), `balance` : pièces après l'achat.
function Analytics.coinsBought(player: Player, amount: number, balance: number, offer: string)
	send("achat", function()
		AnalyticsService:LogEconomyEvent(
			player,
			Enum.AnalyticsEconomyFlowType.Source,
			CURRENCY,
			amount,
			balance,
			Enum.AnalyticsEconomyTransactionType.IAP.Name,
			offer
		)
	end)
end

-- Pièces dépensées à la boutique pour l'objet `itemId`, `balance` : pièces après l'achat.
function Analytics.coinsSpent(player: Player, amount: number, balance: number, itemId: string)
	send("dépense", function()
		AnalyticsService:LogEconomyEvent(
			player,
			Enum.AnalyticsEconomyFlowType.Sink,
			CURRENCY,
			amount,
			balance,
			Enum.AnalyticsEconomyTransactionType.Shop.Name,
			itemId
		)
	end)
end

-- Étape du parcours d'un nouveau joueur (un nom de ONBOARDING). Une fois par joueur et par serveur au plus.
function Analytics.onboarding(player: Player, stepName: string)
	if player.Parent ~= Players then
		return -- déjà parti (fin de Coupe en partant…) : rien à garder pour lui
	end
	local step = table.find(ONBOARDING, stepName)
	if not step then
		warn(`[Analytics] étape inconnue : {stepName}`)
		return
	end
	local sent = stepsSent[player] or {}
	stepsSent[player] = sent
	if sent[step] then
		return
	end
	sent[step] = true
	send("parcours", function()
		AnalyticsService:LogOnboardingFunnelStepEvent(player, step, stepName)
	end)
end

-- Étape du tuto (Shared/Tutorial.steps), à part du parcours ci-dessus : ses étapes sont déjà numérotées en ligne.
-- « 2 » : depuis les étapes Look et Double. Nouveau nom à chaque fois que la liste change, sinon les chiffres se mélangent.
function Analytics.tutorial(player: Player, session: string, step: number, stepName: string)
	send("tuto", function()
		AnalyticsService:LogFunnelStepEvent(player, "Tutoriel2", session, step, stepName)
	end)
end

-- Tuto passé avec le bouton : `done` = gestes réussis avant.
function Analytics.tutorialSkipped(player: Player, done: number)
	send("tuto passé", function()
		AnalyticsService:LogCustomEvent(player, "TutorielPasse2", done)
	end)
end

-- Le joueur atteint l'arène de rang `arena` (Config.Arena.Order) pour la première fois.
function Analytics.arenaReached(player: Player, arena: number, arenaName: string)
	send("arène", function()
		AnalyticsService:LogProgressionCompleteEvent(player, "Arenes", arena, arenaName)
	end)
end

-- Fin de Coupe : vague atteinte (pour voir où les joueurs s'arrêtent), découpée par victoire ou non.
function Analytics.cupFinished(player: Player, wave: number, won: boolean)
	send("fin de Coupe", function()
		AnalyticsService:LogCustomEvent(player, "VagueAtteinte", wave, {
			[Enum.AnalyticsCustomFieldKeys.CustomField01.Name] = if won then "Victoire" else "Defaite",
		})
	end)
end

Players.PlayerRemoving:Connect(function(player)
	stepsSent[player] = nil
end)

return Analytics
