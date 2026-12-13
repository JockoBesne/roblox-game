--!strict
-- Place un bouton mobile de ContextActionService à côté du bouton de saut de Roblox, en multiples de sa taille :
-- le saut change de taille et de place selon l'écran (70 px sur petit téléphone, 120 sur tablette), une position
-- fixe en pixels finissait par le recouvrir.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")

local TouchButtons = {}

-- `dx`, `dy` : décalage du coin haut gauche, `size` : taille, tout en fractions de la taille du bouton de saut.
function TouchButtons.place(action: string, dx: number, dy: number, size: number)
	local button = ContextActionService:GetButton(action)
	if not button then
		return -- pas d'écran tactile
	end
	task.spawn(function()
		local touchGui = Players.LocalPlayer:WaitForChild("PlayerGui"):WaitForChild("TouchGui", 30)
		local frame = touchGui and touchGui:WaitForChild("TouchControlFrame", 30)
		if not frame then
			return
		end
		frame:WaitForChild("JumpButton", 30)
		-- Lu à chaque fois : Roblox recrée le bouton de saut quand l'écran change de taille.
		local function layout()
			local parent = button.Parent
			local jump = frame:FindFirstChild("JumpButton")
			if not (parent and parent:IsA("GuiObject") and jump and jump:IsA("GuiObject")) then
				return
			end
			local j = jump.AbsoluteSize.X
			local at = jump.AbsolutePosition + Vector2.new(dx * j, dy * j) - parent.AbsolutePosition
			button.AnchorPoint = Vector2.zero
			button.Position = UDim2.fromOffset(at.X, at.Y)
			button.Size = UDim2.fromOffset(size * j, size * j)
		end
		layout()
		frame.ChildAdded:Connect(function()
			task.defer(layout)
		end)
		if frame:IsA("GuiObject") then
			frame:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
		end
		workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
			task.defer(layout)
		end)
	end)
end

return TouchButtons
