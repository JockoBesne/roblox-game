--!strict
-- Effets et sons des emotes de la boutique (#160), vus et entendus par tous. Affichage seulement, aucun remote.
-- Chaque client regarde les animations jouées par tous les personnages (Roblox les montre déjà à tout le monde) ; pour une
-- emote (Config.Emotes), il copie le modèle ReplicatedStorage.Assets.Cosmetics.Emotes.<Id> sur le personnage et suit la
-- position de l'animation : rien ne se décale, même au ralenti ou en boucle. Une emote sans modèle n'est qu'un geste.
-- Le contrat du modèle est en tête de art/emotes/effets.py ; les objets animés sont dans Controllers/EmoteScenes.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local EmoteScenes = require(script.Parent.EmoteScenes)
local Images = require(script.Parent.Images)
local Quality = require(script.Parent.Quality)

local MAX_DISTANCE = 120 -- studs de la caméra : au-delà, le geste seul
local MARGIN = 15 -- studs de plus avant de les retirer : pas de clignotement à la limite
local COOLDOWN = 0.5 -- secondes entre deux poses d'effets sur un personnage : un tricheur qui relance sans arrêt ne fait ramer personne
local MAX_SPEED = 1.5 -- vitesse d'animation au-delà de laquelle c'est de la triche : aucun effet
local GRACE = 0.3 -- secondes : trou permis entre l'entrée et la boucle (réseau)
local GROUND = -3 -- hauteur du sol dans les modèles, sous la HumanoidRootPart

type When = { salves: { { number } }, marches: { { number } } }
type Layer = { instance: Instance, when: When }
type Props = { -- ce qui est posé dans le décor, seulement quand la caméra est assez près
	layers: { Layer },
	attachments: { Instance },
	folder: Folder,
	update: ((time: number) -> ())?,
	cleanup: (() -> ())?,
}
type Show = {
	template: Instance,
	loopStart: number,
	intro: AnimationTrack?,
	loop: AnimationTrack?,
	last: number,
	idle: number,
	props: Props?,
}

local EmoteFx = {}

local shows: { [Model]: Show } = {}
local lastBuilt: { [Model]: number } = {}
local byAsset: { [string]: { id: string, part: string } } = {}

local function assetNumber(id: string): string
	return string.match(id, "%d+$") or id
end

local function fire(instance: Instance, count: number)
	if instance:IsA("ParticleEmitter") then
		instance:Emit(count)
	elseif instance:IsA("Sound") then
		instance.TimePosition = 0
		instance:Play()
	end
end

local function remove(props: Props)
	for _, layer in props.layers do
		local instance = layer.instance
		if instance:IsA("Sound") then
			TweenService:Create(instance, TweenInfo.new(0.3), { Volume = 0 }):Play()
		else
			(instance :: any).Enabled = false -- émetteur ou lumière
		end
	end
	for _, instance in props.folder:GetDescendants() do
		if instance:IsA("BasePart") then
			TweenService:Create(instance, TweenInfo.new(0.25), { Transparency = 1 }):Play()
		end
	end
	if props.cleanup then
		props.cleanup()
	end
	task.delay(0.35, props.folder.Destroy, props.folder)
	task.delay(4.5, function() -- le temps que les dernières particules s'éteignent
		for _, attachment in props.attachments do
			attachment:Destroy()
		end
	end)
end

local function finish(character: Model, show: Show)
	shows[character] = nil
	if show.props then
		remove(show.props)
	end
end

local function build(character: Model, show: Show)
	local template = show.template
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = humanoid and humanoid.RootPart
	if not (humanoid and root) then
		return
	end
	lastBuilt[character] = os.clock()
	-- Certaines couches vivent moins d'une seconde : sans ça, elles finissent avant l'arrivée de leurs images.
	task.spawn(Images.load, { template })
	local ground = -(humanoid.HipHeight + root.Size.Y / 2) - GROUND -- avatars plus grands ou plus petits
	local folder = Instance.new("Folder")
	folder.Name = `Emote_{template.Name}`
	local props: Props = { layers = {}, attachments = {}, folder = folder }
	show.props = props -- avant la scène : si elle plante, tout sera quand même retiré à la fin
	local places: { [string]: Attachment } = {}
	for _, child in template:GetChildren() do
		local copy = child:Clone()
		for _, layer in copy:GetDescendants() do
			local when = layer:GetAttribute("Quand")
			if typeof(when) == "string" then
				local read = HttpService:JSONDecode(when) -- une des deux listes peut manquer
				table.insert(props.layers, {
					instance = layer,
					when = { salves = read.salves or {}, marches = read.marches or {} },
				})
			end
		end
		if copy:IsA("Attachment") then
			local wanted = copy:GetAttribute("Part")
			local part = if typeof(wanted) == "string" then character:FindFirstChild(wanted) else nil
			if not part then
				part = root
				copy.Position += Vector3.new(0, ground, 0)
			end
			copy.Parent = part
			places[copy.Name] = copy
			table.insert(props.attachments, copy)
		else
			copy.Parent = folder
		end
	end
	folder.Parent = workspace
	local scene = EmoteScenes[template.Name]
	if scene then
		props.update, props.cleanup =
			scene({ character = character, root = root, ground = ground, folder = folder, places = places })
	end
end

-- Seconde de l'emote où on en est, ou nil si elle ne joue plus.
local function clock(show: Show): number?
	local track = if show.loop and show.loop.IsPlaying then show.loop else show.intro
	if not track or not track.IsPlaying or track.Speed > MAX_SPEED then
		return nil
	end
	return track.TimePosition + (if track == show.loop then show.loopStart else 0)
end

local function play(character: Model, props: Props, loopStart: number, last: number, now: number, wrapped: boolean)
	for _, layer in props.layers do
		for _, salve in layer.when.salves do
			local at = salve[1]
			local crossed = if wrapped then at > last or (at >= loopStart and at <= now) else at > last and at <= now
			if crossed then
				fire(layer.instance, Quality.count(salve[2], character))
			end
		end
		if #layer.when.marches > 0 then
			local on = false
			-- En Basse, les lumières des emotes des autres restent éteintes.
			local dark = layer.instance:IsA("Light") and Quality.spares(character)
			for _, march in layer.when.marches do
				on = on or (not dark and now >= march[1] and now < march[2])
			end
			if (layer.instance :: any).Enabled ~= on then
				(layer.instance :: any).Enabled = on
			end
		end
	end
	if props.update then
		local ok, problem = (pcall :: any)(props.update, now)
		if not ok then -- une scène abîmée ne bloque pas les emotes des autres
			warn(`[EmoteFx] {problem}`)
			props.update = nil
		end
	end
end

-- L'objet est-il à lui ? Attribut écrit par le serveur : un tricheur ne montre pas aux autres une emote jamais achetée.
-- Toujours vrai pour les mannequins, et pour soi (essayage).
local function owns(character: Model, id: string): boolean
	local owner = Players:GetPlayerFromCharacter(character)
	return owner == nil
		or owner == Players.LocalPlayer
		or string.find(tostring(owner:GetAttribute("Owned")), `"{id}"`, 1, true) ~= nil
end

local function step(dt: number)
	local eye = workspace.CurrentCamera.CFrame.Position
	for character, show in shows do
		local now = clock(show)
		if not character.Parent then
			finish(character, show)
			continue
		elseif not now then
			show.idle += dt
			if show.idle > GRACE then
				finish(character, show)
			end
			continue
		end
		show.idle = 0
		local wrapped = now < show.last - 1 -- la boucle vient de repartir
		local last = show.last
		if now < last and not wrapped then
			now = last -- l'entrée et la boucle se chevauchent : on ne recule jamais
		end
		show.last = now -- avant le reste : une scène qui plante ne relance pas les mêmes éclats à chaque image
		-- La caméra s'approche ou s'éloigne en cours d'emote : les effets viennent et partent.
		-- Aussi en pleine manche : gêner les autres, et soi-même, fait partie du jeu (Paul, 29/12).
		local distance = (character:GetPivot().Position - eye).Magnitude
		local hidden = distance > MAX_DISTANCE + MARGIN
		if show.props and hidden then
			remove(show.props)
			show.props = nil
		elseif not show.props and not hidden and distance < MAX_DISTANCE then
			if os.clock() - (lastBuilt[character] or -math.huge) > COOLDOWN then
				build(character, show)
			end
		end
		if show.props then
			play(character, show.props, show.loopStart, last, now, wrapped)
		end
	end
end

-- Aussi pour les mannequins de la boutique (#161).
function EmoteFx.watch(character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10)
	local animator = humanoid and humanoid:WaitForChild("Animator", 10)
	if not (animator and animator:IsA("Animator")) then
		return
	end
	local function started(track: AnimationTrack)
		local animation = track.Animation
		local found = animation and (byAsset[assetNumber(animation.AnimationId)] or byAsset[animation.Name])
		local template = found and ReplicatedStorage.Assets.Cosmetics.Emotes:FindFirstChild(found.id)
		if not (found and template and character.Parent and owns(character, found.id)) then
			return -- pas une emote, ou une commune : le geste seul
		end
		local show: Show? = shows[character]
		if show and (show.template ~= template or found.part == "Intro" or show.loop) then
			finish(character, show) -- une autre emote, ou la même relancée
			show = nil
		end
		local loopStart = template:GetAttribute("Boucle") :: number
		-- Déjà commencée quand on arrive : on la prend en cours de route, sans rejouer le début.
		local from = track.TimePosition + (if found.part == "Loop" then loopStart else 0) - 0.01
		local now: Show = show or { template = template, loopStart = loopStart, last = from, idle = 0 }
		if found.part == "Intro" then
			now.intro = track
		else
			now.loop = track
		end
		shows[character] = now
	end
	local played = animator.AnimationPlayed:Connect(started)
	local removed: RBXScriptConnection
	removed = character.AncestryChanged:Connect(function() -- réapparition, départ du joueur
		if not character.Parent then
			played:Disconnect()
			removed:Disconnect()
			lastBuilt[character] = nil
		end
	end)
	for _, track in animator:GetPlayingAnimationTracks() do
		started(track)
	end
end

local function watchPlayer(target: Player)
	if target.Character then
		task.spawn(EmoteFx.watch, target.Character)
	end
	target.CharacterAdded:Connect(EmoteFx.watch) -- part avec le joueur
end

function EmoteFx.start()
	for id, parts in Config.Emotes do
		for _, part in { "Intro", "Loop" } do
			local found = { id = id, part = part }
			byAsset[`{id}_{part}`] = found
			local asset: string? = (parts :: any)[part]
			if asset and asset ~= "" then
				byAsset[assetNumber(asset)] = found
			end
		end
	end
	for _, target in Players:GetPlayers() do
		watchPlayer(target)
	end
	Players.PlayerAdded:Connect(watchPlayer)
	RunService.PreRender:Connect(step)
end

return EmoteFx
