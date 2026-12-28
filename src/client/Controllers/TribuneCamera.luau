--!strict
-- Partie : en tribune, la vue est à la première personne et on ne peut pas dézoomer (demande de BBCypher).
-- - Elle commence une fois l'animation d'élimination finie, et s'arrête pour le trou noir, la découverte de l'arène et
--   la fin de la Coupe : ces scènes ont leur propre caméra.
-- - PC : en passant à la première personne, Roblox bloque la souris au centre, or les boutons de la tribune se
--   cliquent. On la laisse comme elle était ; le clic droit passe de l'une à l'autre, comme en jeu.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Ballistics = require(ReplicatedStorage.Shared.Util.Ballistics)
local Camera = require(script.Parent.Camera)
local Config = require(ReplicatedStorage.Shared.Config)

local TribuneCamera = { Place = "Match" } -- partie seulement (Shared/Bootstrap)

local ARRIVAL = Config.Round.EliminationDelay + 0.3 -- le serveur vient de déplacer le joueur : le temps que ça arrive ici

local RUNNING: { [string]: boolean } = { Starting = true, Intro = true, Wave = true, Pause = true }

-- `outFor` : secondes depuis l'élimination (math.huge si arrivé en cours de Coupe).
local function wanted(phase: unknown, alive: unknown, training: unknown, outFor: number): boolean
	return alive == false
		and training ~= true -- entraînement : seul, pas de tribune
		and type(phase) == "string"
		and RUNNING[phase] == true
		and outFor >= ARRIVAL
end

function TribuneCamera.start()
	local player = Players.LocalPlayer
	-- Module de Roblox qui retient l'état du clic droit (CameraToggle). S'il change un jour : souris bloquée au centre,
	-- et le clic droit la libère toujours.
	local found, input: any = pcall(function()
		local module = player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule", 10)
		return (require :: any)((module :: any).CameraModule.CameraInput)
	end)
	if not (found and type(input) == "table" and input.getTogglePan and input.setTogglePan) then
		input = nil
	end

	local on = false
	local outAt = -math.huge

	-- Regard vers le terrain, sinon on peut arriver face à un mur. La caméra de Roblox repart de cette direction.
	local function faceField()
		local camera = workspace.CurrentCamera
		if on and camera then
			camera.CFrame = CFrame.lookAt(camera.Focus.Position, (Ballistics.arena()))
		end
	end

	local function refresh()
		local now = wanted(
			ReplicatedStorage:GetAttribute("Phase"),
			player:GetAttribute("Alive"),
			ReplicatedStorage:GetAttribute("Training"),
			os.clock() - outAt
		)
		if now == on then
			return
		end
		on = now
		local free = input ~= nil and not input.getTogglePan()
		Camera.firstPerson(on)
		faceField()
		if on and free then
			-- La caméra se rapproche en quelques images, puis Roblox bloque la souris : on la relibère à ce moment-là.
			local limit = os.clock() + 2
			while on and not input.getTogglePan() and os.clock() < limit do
				RunService.RenderStepped:Wait()
			end
			if on then
				input.setTogglePan(false)
			end
		end
	end

	player:GetAttributeChangedSignal("Alive"):Connect(function()
		if player:GetAttribute("Alive") == false then
			outAt = os.clock()
			task.delay(ARRIVAL + 0.05, refresh)
		end
		refresh()
	end)
	-- Arrivé en cours de Coupe, ou réapparu en tribune : le personnage n'est en place qu'un instant plus tard.
	player.CharacterAdded:Connect(function()
		task.delay(0.3, faceField)
	end)
	ReplicatedStorage:GetAttributeChangedSignal("Phase"):Connect(refresh)
	ReplicatedStorage:GetAttributeChangedSignal("Training"):Connect(refresh)
	refresh()
end

return TribuneCamera
