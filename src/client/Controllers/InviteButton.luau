--!strict
-- Hub : bouton « inviter un ami » du menu de gauche, avec le bonus d'XP qu'il rapporte (coché quand un ami est là).
-- Il ouvre la fenêtre de Roblox.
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

local TURQUOISE: Cartoon.Pair = { Color3.fromHex("45e0d0"), Color3.fromHex("0f8fa8") } -- la seule couleur libre du menu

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

	local button = HubButtons.new(gui, "Invite", T.Button, TURQUOISE, workspace.CurrentCamera.ViewportSize.Y < 500)
	-- Deux lignes à la place d'une : le texte du bouton en haut, le bonus en dessous.
	local invite = button:FindFirstChild("Label") :: TextLabel
	invite.Position, invite.Size = UDim2.fromScale(0.64, 0.29), UDim2.fromScale(0.66, 0.4)
	local percent = math.round(Config.Level.FriendBonus * 100)
	local bonus = Cartoon.label(button, "Bonus", "", 48, Cartoon.YELLOW[1])
	bonus.AnchorPoint = Vector2.new(0.5, 0.5)
	bonus.Position, bonus.Size = UDim2.fromScale(0.64, 0.68), UDim2.fromScale(0.66, 0.4)
	-- Un ami est là (Systems/Friends) : le bonus compte, on le dit.
	local function refresh()
		local text = string.format(T.Bonus, percent)
		bonus.Text = if player:GetAttribute("FriendBoost") then `✓ {text}` else text
	end
	player:GetAttributeChangedSignal("FriendBoost"):Connect(refresh)
	refresh()
	Juice.shine(button, true)

	button.Activated:Connect(function()
		local sent, err = pcall(SocialService.PromptGameInvite, SocialService, player)
		if not sent then
			warn(`[InviteButton] {err}`)
		end
	end)
end

return InviteButton
