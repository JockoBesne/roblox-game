--!strict
-- Hub : bouton « rejoindre le groupe, +10 % de pièces », sous le cadeau, montré seulement à qui n'est pas membre.
-- Il ouvre la fenêtre de Roblox. Affichage seulement : le bonus est vérifié et donné par le serveur (Systems/Lives).

local GroupService = game:GetService("GroupService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Cartoon = require(script.Parent.Cartoon)
local Config = require(ReplicatedStorage.Shared.Config)
local HubButtons = require(script.Parent.HubButtons)
local Texts = require(ReplicatedStorage.Shared.Texts)

local T = Texts.Group

local GroupButton = { Place = "Hub" } -- hub seulement (Shared/Bootstrap)

function GroupButton.start()
	if game.CreatorType ~= Enum.CreatorType.Group then
		return -- copie locale : pas de groupe
	end
	local player = Players.LocalPlayer
	while workspace.CurrentCamera.ViewportSize.Y <= 1 do -- les premières images, la taille vaut 1 × 1
		task.wait()
	end
	local ok, member = pcall(player.IsInGroupAsync, player, game.CreatorId)
	if not ok then
		warn(`[GroupButton] {member}`)
		return
	elseif member then
		return
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "GroupButton"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 11 -- sous les menus du hub : leur voile le couvre
	gui.Parent = player:WaitForChild("PlayerGui")

	local button = HubButtons.new(gui, "Group", T.Join, Cartoon.BLUE, workspace.CurrentCamera.ViewportSize.Y < 500)
	button.SizeConstraint = Enum.SizeConstraint.RelativeXY
	button.AnchorPoint, button.Position = Vector2.new(0, 0.5), UDim2.fromScale(1.08, 0.5)
	button.Size = UDim2.fromScale(1.1, 1)
	local join = button:FindFirstChild("Label") :: TextLabel
	join.Position, join.Size = UDim2.fromScale(0.5, 0.27), UDim2.fromScale(0.92, 0.38)
	local bonus =
		Cartoon.label(button, "Bonus", string.format(T.Bonus, Config.Coins.Group * 100), 48, Cartoon.YELLOW[1])
	bonus.AnchorPoint = Vector2.new(0.5, 0.5)
	bonus.Position, bonus.Size = UDim2.fromScale(0.5, 0.64), UDim2.fromScale(0.92, 0.4)

	local asking = false
	button.Activated:Connect(function()
		if asking then
			return
		end
		asking = true
		local answered, status = pcall(GroupService.PromptJoinAsync, GroupService, game.CreatorId)
		asking = false
		if answered and status ~= Enum.GroupMembershipStatus.None then
			gui:Destroy() -- membre, ou demande envoyée
		end
	end)
end

return GroupButton
