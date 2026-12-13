--!strict
-- Caméra (issue #96) : à chaque apparition, elle démarre dézoomée au maximum, pour voir toute l'arène ronde sans
-- la tourner sans arrêt (retour de Gwendal). Le joueur peut ensuite zoomer librement.
-- Le maximum est celui de la place (StarterPlayer.CameraMaxZoomDistance).

local Players = game:GetService("Players")

local Camera = {}

local player = Players.LocalPlayer
local minZoom = 0.5 -- relu dans start() : deux appels qui se chevauchent ne bloquent jamais le zoom

local function zoomOut()
	-- Plancher du zoom au maximum un court instant (la caméra du nouveau personnage a le temps de se brancher),
	-- la caméra recule, puis on rend la main.
	player.CameraMinZoomDistance = player.CameraMaxZoomDistance
	task.wait(0.2)
	player.CameraMinZoomDistance = minZoom
end

function Camera.start()
	minZoom = player.CameraMinZoomDistance
	player.CharacterAdded:Connect(zoomOut)
	if player.Character then
		task.spawn(zoomOut)
	end
end

return Camera
