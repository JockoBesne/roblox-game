--!strict
-- Joue une emote de la boutique (#160) sur son propre personnage : Roblox la montre d'elle-même aux autres, sans remote.
-- Choisie dans la roue (Controllers/EmoteWheel), hors des manches.
--   Emotes.play(id) : le personnage se tourne vers la caméra et joue l'emote ; rend false si ce n'est pas possible.
--   Emotes.stop()   : l'arrête. Elle s'arrête aussi toute seule dès que le joueur bouge, saute, dashe ou entre dans l'arène.
-- L'entrée (Intro) se joue une fois, puis la boucle (Loop) prend le relais pendant OVERLAP secondes où les deux ont les
-- mêmes poses (art/emotes/exporter.py) : l'enchaînement ne se voit pas. Effets et sons : Controllers/EmoteFx.

local ContentProvider = game:GetService("ContentProvider")
local KeyframeSequenceProvider = game:GetService("KeyframeSequenceProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)

local COOLDOWN = 0.8 -- secondes entre deux lancements (Controllers/EmoteFx coupe les effets à 0,5 s)
local OVERLAP = 0.3 -- MARGE de art/emotes/exporter.py

type Current = { id: string, humanoid: Humanoid, intro: AnimationTrack?, loop: AnimationTrack }

local Emotes = {}

local player = Players.LocalPlayer
local current: Current? = nil
local lastPlayedAt = -math.huge
-- Pistes gardées par personnage (un Animator en garde au plus 256).
local tracks: { [string]: AnimationTrack } = {}
local loadedFor: Animator? = nil

local function load(animator: Animator, name: string, assetId: string?, looped: boolean): AnimationTrack?
	if animator ~= loadedFor then
		tracks, loadedFor = {}, animator
	end
	if tracks[name] then
		return tracks[name]
	end
	local animation = Instance.new("Animation")
	animation.Name = name
	animation.AnimationId = assetId or ""
	-- Studio seulement : une animation pas encore publiée (voir Controllers/Animations).
	local drafts = RunService:IsStudio() and ReplicatedStorage:FindFirstChild("AnimationsAPublier")
	local draft = drafts and drafts:FindFirstChild(name)
	if draft and draft:IsA("KeyframeSequence") then
		animation.AnimationId = KeyframeSequenceProvider:RegisterKeyframeSequence(draft)
	elseif animation.AnimationId == "" then
		return nil -- pas d'entrée, ou pas encore publiée
	end
	local ok, track = pcall(animator.LoadAnimation, animator, animation)
	if not ok then
		warn(`[Emotes] {name} : {tostring(track)}`) -- personnage en train d'être retiré, par exemple
		return nil
	end
	track.Looped = looped
	track.Priority = Enum.AnimationPriority.Action
	tracks[name] = track
	return track
end

local function allowed(humanoid: Humanoid): boolean
	local root = humanoid.RootPart
	return humanoid.Health > 0
		and root ~= nil
		and not root.Anchored -- exercice de l'arène libre, élimination : une autre animation joue
		and humanoid.Parent == player.Character
		and player:GetAttribute("Alive") ~= true -- jamais pendant une manche
		and humanoid.MoveDirection.Magnitude < 0.1
		and not humanoid.Jump
		and humanoid.FloorMaterial ~= Enum.Material.Air
end

function Emotes.stop()
	local playing = current
	current = nil
	if playing then
		playing.loop:Stop(0.2)
		if playing.intro then
			playing.intro:Stop(0.2)
		end
	end
end

function Emotes.play(id: string): boolean
	local entry = Config.Emotes[id]
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	local root = humanoid and humanoid.RootPart
	if not (entry and humanoid and animator and root) or not allowed(humanoid) then
		return false
	elseif os.clock() - lastPlayedAt < COOLDOWN then
		return false
	end
	local loop = load(animator, `{id}_Loop`, entry.Loop, true)
	if not loop then
		return false
	end
	Emotes.stop()
	lastPlayedAt = os.clock()
	local eye = workspace.CurrentCamera.CFrame.Position
	local toCamera = Vector3.new(eye.X - root.Position.X, 0, eye.Z - root.Position.Z)
	if toCamera.Magnitude > 0.5 then -- le spectacle se passe derrière lui : il fait face à la caméra
		root.CFrame = CFrame.lookAlong(root.Position, toCamera)
	end
	local intro = load(animator, `{id}_Intro`, entry.Intro, false)
	current = { id = id, humanoid = humanoid, intro = intro, loop = loop }
	local first = intro or loop
	first:Play(0.2)
	return true
end

-- L'entrée laisse la place à la boucle : à appeler à chaque image (aussi par l'aperçu, Controllers/CosmeticDemo).
function Emotes.follow(intro: AnimationTrack, loop: AnimationTrack)
	if loop.IsPlaying then
		return
	end
	local over = intro.TimePosition - (intro.Length - OVERLAP)
	if not intro.IsPlaying then
		loop:Play(0.1) -- image très longue : l'entrée est déjà finie
	elseif intro.Length > 0 and over >= 0 then
		loop:Play(OVERLAP / 2)
		loop.TimePosition = over
	end
end

local function step()
	local playing = current
	if not playing then
		return
	end
	if not allowed(playing.humanoid) then
		Emotes.stop()
		return
	end
	if playing.intro then
		Emotes.follow(playing.intro, playing.loop)
	end
end

-- Télécharge ces emotes d'avance : sinon, au premier lancement, le personnage reste figé le temps du chargement.
function Emotes.preload(ids: { string })
	local list = {}
	for _, id in ids do
		local entry = Config.Emotes[id] -- toujours là pour une emote de la roue
		for _, assetId in { entry.Loop, entry.Intro or entry.Loop } do
			local animation = Instance.new("Animation")
			animation.AnimationId = assetId
			table.insert(list, animation)
		end
	end
	task.spawn(ContentProvider.PreloadAsync, ContentProvider, list)
end

function Emotes.playing(): boolean
	return current ~= nil
end

function Emotes.start()
	RunService.Heartbeat:Connect(step)
end

return Emotes
