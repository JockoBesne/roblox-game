--!strict
-- Seul Script serveur du jeu : démarre chaque système de Systems/ (un ModuleScript par système).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Bootstrap = require(ReplicatedStorage.Shared.Bootstrap)
local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)

Net.createRemotes() -- avant les systèmes : leurs init() branchent leurs handlers dessus
Bootstrap.run(script:FindFirstChild("Systems"))
print(`[Serveur] {Config.GameName} démarré`)
