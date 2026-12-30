local function neutral(character)
	local h = character:WaitForChild("Humanoid")
	local d = Instance.new("HumanoidDescription")
	local skin, dark = Color3.fromHex("f0e9ff"), Color3.fromHex("4b3f86")
	d.HeadColor, d.LeftArmColor, d.RightArmColor = skin, skin, skin
	d.TorsoColor, d.LeftLegColor, d.RightLegColor = Color3.fromHex("ffffff"), dark, dark
	task.wait(1)
	h:ApplyDescription(d)
	character:SetAttribute("Pret", true)
end
game.Players.PlayerAdded:Connect(function(p)
	p.CharacterAdded:Connect(neutral)
	if p.Character then neutral(p.Character) end
end)
