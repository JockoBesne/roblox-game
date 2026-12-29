--!strict
-- Animations du personnage du joueur (issue #62) : course, dash, saut (un côté puis l'autre), salto du double saut,
-- chute, roulade et flexion des grandes réceptions, touché, élimination, victoire.
-- Jouées sur son propre personnage : Roblox les montre d'elles-mêmes aux autres joueurs, sans remote.
-- Déclencheurs : Dash appelle Animations.play ; le reste suit les attributs écrits par le serveur (Types.luau).

local KeyframeSequenceProvider = game:GetService("KeyframeSequenceProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Emotes = require(script.Parent.Emotes)
local Equipped = require(ReplicatedStorage.Shared.Util.Equipped)

export type Figure = "JumpOverCourt" | "RoueSautee" | "PasDAir"
export type Name =
	"Dash"
	| "Jump"
	| "JumpLeft"
	| "SaltoAvant"
	| "ReceptionSalto"
	| "Fall"
	| "Roll"
	| "Hit"
	| "Eliminated"
	| "Victory"
	| "Squat"
	| "Curl"
	| "Deadlift"
	| "PullUp"
	| "PushUp"
	| Figure

local FIGURES: { Name } = { "JumpOverCourt", "RoueSautee", "PasDAir" }
local PRELOADED: { Name } = {
	"JumpOverCourt",
	"RoueSautee",
	"PasDAir",
	"Dash",
	"Jump",
	"JumpLeft",
	"SaltoAvant",
	"Fall",
	"Roll",
	"ReceptionSalto",
}
local STYLED: { Name } = { "JumpOverCourt", "RoueSautee" } -- refaites par les styles de la boutique (Config.FigureStyles)

-- Gestes en l'air : ils ne coupent pas un touché, l'élimination ni la victoire.
local AIR: { [string]: boolean } = { Jump = true, JumpLeft = true, Fall = true }
local STRONG: { [string]: boolean } = { Hit = true, Eliminated = true, Victory = true }

local Animations = {}

local player = Players.LocalPlayer
-- Pistes chargées une fois par personnage (un Animator garde au plus 256 pistes).
local tracks: { [string]: AnimationTrack } = {}
local loadedFor: Animator? = nil

local function animator(): Animator?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return humanoid and humanoid:FindFirstChildOfClass("Animator")
end

-- Style de figures équipé, ou nil.
local function figureStyle(): string?
	return Equipped.decode(player:GetAttribute("Equipped")).Figures
end

-- Studio seulement : une animation pas encore publiée, rangée dans ReplicatedStorage.AnimationsAPublier
-- (copie locale de la place, hors git) sous le même nom, remplace celle de Config. Permet d'essayer une
-- animation avant de la publier.
function Animations.source(name: string, published: string): string
	local drafts = RunService:IsStudio() and ReplicatedStorage:FindFirstChild("AnimationsAPublier")
	local draft = drafts and drafts:FindFirstChild(name)
	return if draft and draft:IsA("KeyframeSequence")
		then KeyframeSequenceProvider:RegisterKeyframeSequence(draft)
		else published
end

local function track(name: Name): AnimationTrack?
	local current = animator()
	if not current then
		return nil
	end
	if current ~= loadedFor then
		tracks = {}
		loadedFor = current
	end
	local existing = tracks[name]
	if existing then
		return existing
	end
	local animation = Instance.new("Animation")
	-- Figure : la version du style équipé, si elle est publiée. Le nom `<Style>_<Figure>` sert aussi à FigureFx.
	local style = figureStyle()
	local styled = style and Config.FigureStyles[style] and Config.FigureStyles[style][name]
	if styled then
		animation.Name = `{style}_{name}`
		animation.AnimationId = Animations.source(animation.Name, styled)
	end
	if animation.AnimationId == "" then
		animation.Name = name
		animation.AnimationId = Animations.source(name, Config.Animations[name].Id)
	end
	if animation.AnimationId == "" then
		return nil -- pas encore publiée : on garde l'animation de Roblox
	end
	local ok, result = pcall(current.LoadAnimation, current, animation)
	if not ok or typeof(result) ~= "Instance" or not result:IsA("AnimationTrack") then
		warn(`[Animations] {name} : {tostring(result)}`)
		return nil
	end
	local loaded: AnimationTrack = result
	loaded.Looped = false -- publiées en boucle par l'outil de génération : chaque geste ne se joue qu'une fois
	loaded.Priority = Enum.AnimationPriority.Action
	tracks[name] = loaded
	return loaded
end

-- `speed` : remplace la vitesse de Config ; `from` : démarre l'animation à ce moment (secondes), par exemple juste
-- avant le repère de saut d'une figure.
function Animations.play(name: Name, speed: number?, from: number?)
	Emotes.stop() -- même priorité : touché en pleine emote, les deux gestes se mélangeraient
	if loadedFor == animator() then
		-- Même priorité (Action) : deux gestes se mélangeraient (salto en pleine figure, touché en plein saut).
		for other, t in tracks do
			if other ~= name and t.IsPlaying and not (AIR[name] and STRONG[other]) then
				t:Stop(0.06)
			end
		end
	end
	local t = track(name)
	if t then
		t:Play(if name == "Fall" then 0.18 else 0.05)
		if from then
			t.TimePosition = from
		end
		t:AdjustSpeed(speed or Config.Animations[name].Speed)
	end
end

-- Joue l'animation en boucle jusqu'à son Stop (exercices de l'arène libre) ; nil si elle n'est pas publiée.
function Animations.loop(name: Name): AnimationTrack?
	Animations.play(name)
	local t = tracks[name]
	if t then
		t.Looped = true
	end
	return t
end

-- Change la vitesse d'une animation en cours (sans la relancer).
function Animations.setSpeed(name: Name, speed: number)
	local t = tracks[name]
	if t and t.IsPlaying and loadedFor == animator() then
		t:AdjustSpeed(speed)
	end
end

-- Vrai si un de ces gestes est en cours (la course et l'attente, jouées par Roblox, ne comptent pas).
function Animations.busy(): boolean
	if loadedFor == animator() then
		for _, t in tracks do
			if t.IsPlaying then
				return true
			end
		end
	end
	return false
end

function Animations.figurePlaying(): boolean
	for _, name: Name in FIGURES do
		if Animations.isPlaying(name) then
			return true
		end
	end
	return false
end

-- `fade` : durée du fondu vers la suite (secondes).
function Animations.stop(name: Name, fade: number?)
	local t = tracks[name]
	if t and loadedFor == animator() then
		t:Stop(fade or 0.2)
	end
end

function Animations.isPlaying(name: Name): boolean
	local t: AnimationTrack? = tracks[name]
	if not t then
		return false
	end
	return loadedFor == animator() and t.IsPlaying
end

-- Nom du geste de base joué par une piste, sur n'importe quel personnage ; nil pour tout le reste (styles de figures,
-- emotes, animations de Roblox). Par numéro d'animation, ou par nom pour un brouillon pas encore publié (Studio).
local nameById: { [string]: Name } = {}
for name, entry in Config.Animations :: { [string]: { Id: string, Speed: number } } do
	local id = string.match(entry.Id, "%d+$")
	if id then
		nameById[id] = name :: any
	end
end
function Animations.nameOf(playing: AnimationTrack): Name?
	local animation = playing.Animation :: Animation?
	if not animation then
		return nil
	end
	local id = string.match(animation.AnimationId, "%d+$")
	local known = id and nameById[id]
	return known or (if (Config.Animations :: any)[animation.Name] then animation.Name :: any else nil)
end

local function phase(): unknown
	return ReplicatedStorage:GetAttribute("Phase")
end

-- Course (#91) : le script Animate de Roblox joue la course ; on remplace son animation « run ». Animate ne relit
-- ses animations que quand un enfant est ajouté ou retiré : on ajoute la nouvelle, puis on retire l'ancienne.
local runId: string? = nil
local function useRun(character: Model)
	local id = runId or Animations.source("Run", Config.Animations.Run.Id)
	runId = id
	local animate = character:WaitForChild("Animate", 10)
	local run = animate and animate:WaitForChild("run", 5)
	local old = run and run:FindFirstChildOfClass("Animation")
	if not (run and old) or id == "" or old.AnimationId == id then
		return
	end
	local new = old:Clone()
	new.AnimationId = id
	new.Parent = run
	old:Destroy()
end

-- Vrai si la piste est notre course (Controllers/Footsteps).
function Animations.isRun(playing: AnimationTrack): boolean
	local animation = playing.Animation :: Animation?
	return if animation then animation.AnimationId == runId else false
end

-- Les figures démarrent en cours d'animation (TimePosition) : Roblox l'ignore tant que l'animation n'est pas
-- téléchargée. Et un geste pas encore chargé ne se voit pas la première fois. On charge donc tout dès l'arrivée du
-- personnage, pas à la première touche.
local function preload(character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if humanoid and humanoid:WaitForChild("Animator", 10) and player.Character == character then
		for _, name: Name in PRELOADED do
			track(name)
		end
	end
end

function Animations.start()
	player.CharacterAdded:Connect(useRun)
	player.CharacterAdded:Connect(preload)
	if player.Character then
		task.spawn(useRun, player.Character)
		task.spawn(preload, player.Character)
	end

	-- Autre style de figures équipé : on oublie les pistes de l'ancien et on charge tout de suite les nouvelles.
	local worn = figureStyle()
	player:GetAttributeChangedSignal("Equipped"):Connect(function()
		local style = figureStyle()
		if style == worn then
			return
		end
		worn = style
		for _, name: Name in STYLED do
			local old = tracks[name]
			if old then
				old:Stop()
				old:Destroy()
				tracks[name] = nil
			end
			track(name)
		end
	end)

	-- Touché : le serveur relance l'invincibilité à chaque balle reçue (ou bouclier qui éclate).
	player:GetAttributeChangedSignal("InvincibleUntil"):Connect(function()
		local untilTime = player:GetAttribute("InvincibleUntil")
		if typeof(untilTime) == "number" and untilTime > workspace:GetServerTimeNow() then
			Animations.play("Hit")
		end
	end)

	-- Éliminé : Alive passe à false pendant la manche. En fin de manche (retour au lobby), Round remet Alive à
	-- false alors que la phase est encore End : pas d'animation.
	local wasAlive = player:GetAttribute("Alive") == true
	player:GetAttributeChangedSignal("Alive"):Connect(function()
		local alive = player:GetAttribute("Alive") == true
		local p = phase()
		if wasAlive and not alive and p ~= "End" and p ~= "Lobby" then
			Animations.stop("Hit")
			Animations.play("Eliminated")
		end
		wasAlive = alive
	end)

	-- Victoire : fin de manche gagnée et encore en vie. EndsAt est publié en dernier, Phase et Won sont à jour.
	ReplicatedStorage:GetAttributeChangedSignal("EndsAt"):Connect(function()
		local p = phase()
		if p == "End" and ReplicatedStorage:GetAttribute("Won") == true and player:GetAttribute("Alive") == true then
			Animations.play("Victory")
		elseif p ~= "End" then
			Animations.stop("Victory")
		end
	end)
end

return Animations
