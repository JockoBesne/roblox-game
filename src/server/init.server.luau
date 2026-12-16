--!strict
-- Seul Script serveur du jeu : démarre chaque système de Systems/ (un ModuleScript par système).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Bootstrap = require(ReplicatedStorage.Shared.Bootstrap)
local Config = require(ReplicatedStorage.Shared.Config)
local Place = require(ReplicatedStorage.Shared.Place)
local Net = require(ReplicatedStorage.Shared.Net)

-- Caméra (Controllers/Camera) : sur PC, un clic droit libère la caméra (elle suit la souris), un autre la fige.
-- Réglage réservé au serveur, copié sur chaque joueur qui arrive.
game:GetService("StarterPlayer").DevComputerCameraMovementMode = Enum.DevComputerCameraMovementMode.CameraToggle

Net.createRemotes() -- avant les systèmes : leurs init() branchent leurs handlers dessus
Bootstrap.run(script:FindFirstChild("Systems"), Place)
print(`[Serveur] {Config.GameName} démarré ({Place})`)
