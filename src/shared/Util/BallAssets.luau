--!strict
-- Modèles des balles de l'arène en cours (contrat de #26) : ReplicatedStorage.Assets.Arenas.<Theme>.<nom>,
-- où Theme est l'attribut de Workspace.Arena (Sport, Forest, Neon, Gladiator, Inferno).
-- Repli : Assets.<nom>, puis nil (l'appelant dessine alors une sphère colorée).
-- Noms : BallNormal, BallRolling, BallBounce (BasePart de 3 studs), BallFast (2 studs), BallBig (4 studs), BallBurst (Attachment), BallShadow (Part à plat, ombre au sol).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BallAssets = {}

function BallAssets.find(name: string): Instance?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	if not assets then
		return nil
	end
	local arena = workspace:FindFirstChild("Arena")
	local theme = arena and arena:GetAttribute("Theme")
	local arenas = assets:FindFirstChild("Arenas")
	local themed = if typeof(theme) == "string" and arenas then arenas:FindFirstChild(theme) else nil
	return (themed and themed:FindFirstChild(name)) or assets:FindFirstChild(name)
end

return BallAssets
