--!strict
-- Décor qui danse : César fait le « scuba » en boucle dans la loge de l'arène Gladiateur (posé par
-- blender/cesar_scuba.luau). Affichage seulement, sur l'écran du joueur.
-- Workspace.Arena.Decor.Cesar : AnimationController > Animator ; animation : Config.CesarAnimation.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Animations = require(script.Parent.Animations)
local Config = require(ReplicatedStorage.Shared.Config)

local ScubaDance = { Place = "Match" } -- partie seulement (Shared/Bootstrap)

-- Fait danser le César de l'arène sortie et renvoie son Animator ; nil s'il n'y en a pas (ou pas encore reçu).
local function dance(): Animator?
	local arena = workspace:FindFirstChild("Arena")
	local decor = arena and arena:FindFirstChild("Decor")
	local model = decor and decor:FindFirstChild("Cesar")
	local controller = model and model:FindFirstChildOfClass("AnimationController")
	local animator = controller and controller:FindFirstChildOfClass("Animator")
	if not animator then
		return nil
	end
	local clip = Instance.new("Animation")
	clip.AnimationId = Animations.source("CesarScuba", Config.CesarAnimation)
	if clip.AnimationId == "" then
		return nil -- pas encore publiée : il reste debout
	end
	local ok, track = pcall(animator.LoadAnimation, animator, clip)
	if not ok then
		warn(`[ScubaDance] danse de César non chargée : {track}`)
		return animator -- pas de nouvel essai avant la prochaine arène
	end
	track.Looped = true
	track.Priority = Enum.AnimationPriority.Action
	track:Play(0)
	return animator
end

function ScubaDance.start()
	local dancing: Animator? = nil
	while true do -- César arrive et repart avec son arène
		if not (dancing and dancing:IsDescendantOf(workspace)) then
			dancing = dance()
		end
		task.wait(1)
	end
end

return ScubaDance
