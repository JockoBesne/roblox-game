--!strict
-- Seul LocalScript du jeu : démarre chaque contrôleur de Controllers/ (un ModuleScript par sujet).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Bootstrap = require(ReplicatedStorage.Shared.Bootstrap)
local Config = require(ReplicatedStorage.Shared.Config)

Bootstrap.run(script:FindFirstChild("Controllers"))
print(`[Client] Bienvenue dans {Config.GameName}`)
