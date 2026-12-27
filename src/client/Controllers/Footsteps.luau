--!strict
-- Bruit des pas de son propre personnage (Gwendal, 27/12) : lu dans l'animation de course (Config.Animations.Run), un son
-- à chaque pose de pied. Toujours calé, quelle que soit la vitesse. Remplace la course de Roblox, muette (Sounds.adopt).

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Animations = require(script.Parent.Animations)
local Sounds = require(script.Parent.Sounds)

local STEPS = { 0.35, 0.85 } -- part de la boucle où un pied touche le sol

local Footsteps = {}

local player = Players.LocalPlayer

-- Avancement de la course (0 à 1), ou nil si le personnage ne court pas au sol.
local function phase(): number?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	if
		not (humanoid and animator)
		or humanoid.MoveDirection.Magnitude < 0.1
		or humanoid.FloorMaterial == Enum.Material.Air
		or Animations.busy()
	then
		return nil
	end
	for _, track in animator:GetPlayingAnimationTracks() do
		if track.Length > 0 and track.WeightCurrent > 0.5 and Animations.isRun(track) then
			return track.TimePosition / track.Length % 1
		end
	end
	return nil
end

function Footsteps.start()
	local last: number? = nil
	RunService.Heartbeat:Connect(function()
		local now = phase()
		if now and last then
			local moved = (now - last) % 1
			for _, step in STEPS do
				if (step - last) % 1 < moved and moved < 0.4 then
					Sounds.move("Step")
				end
			end
		end
		last = now
	end)
end

return Footsteps
