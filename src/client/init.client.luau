--!strict
-- Seul LocalScript du jeu : démarre chaque contrôleur de Controllers/ (un ModuleScript par sujet).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Bootstrap = require(ReplicatedStorage.Shared.Bootstrap)
local Config = require(ReplicatedStorage.Shared.Config)
local Place = require(ReplicatedStorage.Shared.Place)

require(script:FindFirstChild("Localize"))() -- avant les contrôleurs
-- Téléphone : l'appli Roblox est en portrait et tourne en paysage pendant l'arrivée. Les contrôleurs choisissent leur
-- mise en page une seule fois : on attend que l'écran soit couché (5 s au plus).
local deadline = os.clock() + 5
while UserInputService.TouchEnabled and os.clock() < deadline do
	local screen = workspace.CurrentCamera.ViewportSize
	if screen.X > screen.Y then
		break
	end
	task.wait()
end
Bootstrap.run(script:FindFirstChild("Controllers"), Place)
print(`[Client] Bienvenue dans {Config.GameName}`)
