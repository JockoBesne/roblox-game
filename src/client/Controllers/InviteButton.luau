--!strict
-- Hub : bouton « inviter un ami », à côté de SHOP, avec le bonus d'XP qu'il rapporte. Il ouvre la fenêtre de Roblox.
-- Affichage seulement : le bonus est donné par le serveur (Systems/Friends). Caché si Roblox refuse les invitations.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SocialService = game:GetService("SocialService")

local Cartoon = require(script.Parent.Cartoon)
local Config = require(ReplicatedStorage.Shared.Config)
local HubButtons = require(script.Parent.HubButtons)
local Juice = require(script.Parent.Juice)
local Texts = require(ReplicatedStorage.Shared.Texts)

local T = Texts.Invite

local InviteButton = { Place = "Hub" } -- hub seulement (Shared/Bootstrap)

function InviteButton.start()
	local player = Players.LocalPlayer
	while workspace.CurrentCamera.ViewportSize.Y <= 1 do -- les premières images, la taille vaut 1 × 1
		task.wait()
	end
	local ok, can = pcall(SocialService.CanSendGameInviteAsync, SocialService, player)
	if not (ok and can) then
		return
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "InviteButton"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 11 -- sous les menus du hub : leur voile le couvre
	gui.Parent = player:WaitForChild("PlayerGui")

	local button = HubButtons.new(gui, "Invite", T.Button, Cartoon.GREEN, workspace.CurrentCamera.ViewportSize.Y < 500)
	button.SizeConstraint = Enum.SizeConstraint.RelativeXY
	button.AnchorPoint, button.Position = Vector2.new(0, 0.5), UDim2.fromScale(1.08, 0.5)
	button.Size = UDim2.fromScale(1.3, 1)
	-- Comme les autres boutons du menu : le pictogramme à gauche, qui dépasse un peu, puis les deux lignes de texte.
	local invite = button:FindFirstChild("Label") :: TextLabel
	invite.Parent = nil
	local icon = HubButtons.icon(button, "Heart")
	icon.Position, icon.Size = UDim2.fromScale(0.11, 0.42), UDim2.fromScale(1.3, 1.3)
	invite.Parent = button -- après l'icône : le texte passe dessus
	invite.Position, invite.Size = UDim2.fromScale(0.6, 0.28), UDim2.fromScale(0.72, 0.4)
	local percent = math.round(Config.Level.FriendBonus * 100)
	local bonus = Cartoon.label(button, "Bonus", string.format(T.Bonus, percent), 48, Cartoon.YELLOW[1])
	bonus.AnchorPoint = Vector2.new(0.5, 0.5)
	bonus.Position, bonus.Size = UDim2.fromScale(0.6, 0.66), UDim2.fromScale(0.72, 0.42)
	Juice.shine(button, true)

	button.Activated:Connect(function()
		local sent, err = pcall(SocialService.PromptGameInvite, SocialService, player)
		if not sent then
			warn(`[InviteButton] {err}`)
		end
	end)
end

return InviteButton
