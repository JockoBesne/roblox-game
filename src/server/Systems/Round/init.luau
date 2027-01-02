--!strict
-- Déroulé d'une Coupe (GAME.md, section 4) : applique RoundRules au jeu, sur un serveur réservé au groupe venu du hub.
-- - Publie l'état dans les attributs de ReplicatedStorage (Phase, Wave, EndsAt) : voir Types.luau.
-- - Pas de salle d'attente (le hub en tient lieu) : chacun arrive directement sur un point de départ de l'arène
--   (Arena.SpawnPoints). Phase Lobby = survol de l'arène (Controllers/Cinematic) le temps que le groupe venu du hub
--   ait chargé, puis les joueurs présents jouent la Coupe (attribut Alive = true).
-- - Un joueur éliminé (Round.eliminate, appelé par le système des vies) ou arrivé en cours de Coupe va
--   en tribune (Arena.Tribune.TribuneSpawn). Fin de Coupe : retour au hub (Systems/HubReturn).
-- - Arènes (#72) : Models de ServerStorage.Arenas nommés par leur Theme (Config.Arena.Order). Celle en cours est
--   sortie dans Workspace sous le nom « Arena » ; les autres systèmes la retrouvent par ce nom. Transition : le
--   serveur aspire les joueurs vers le trou noir (le client affiche le trou noir et l'écran noir), puis en Reveal
--   il change d'arène et pose tout le monde sur les points de départ. Une arène absente de ServerStorage.Arenas :
--   on garde celle qui est sortie.
-- - Entraînement (#224) : un serveur réservé à un joueur, dont l'arène est lue avant de commencer (TrainingTicket ; en
--   Studio, attribut TrainingArena de Workspace, 1 à 5). Vagues sans fin dans cette arène, Round.restart relance.
--   Arène libre : phase Free, sans manche (Round.isFree, Systems/Exercise ; en Studio, attribut TrainingFree = true en plus).
--   Round.isTraining() : les systèmes qui donnent une récompense de Coupe ne donnent rien.
-- Attention : le joueur contrôle la physique de son personnage. Les touches, bonus et récompenses vérifient
-- Round.isPlaying(player) côté serveur, jamais « il est dans l'arène ».
-- Sans arène dans la place (issue #16), la manche se déroule sans téléportation.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local TweenService = game:GetService("TweenService")

local AdminState = require(script.Parent.Parent.AdminState)
local Config = require(ReplicatedStorage.Shared.Config)
local RoundRules = require(script.RoundRules)
local TrainingTicket = require(script.Parent.Parent.TrainingTicket)

local TICK = 0.1 -- secondes entre deux vérifications
local LIFT = Vector3.new(0, 3, 0) -- pose le personnage au-dessus du point, pas dedans

local Round = { Place = "Match" } -- partie seulement (Shared/Bootstrap)

local state: RoundRules.State = RoundRules.initial()
local spawnIndex: { [Player]: number } = {} -- joueurs de la manche en cours → leur point de départ
local downed: { [Player]: true } = {} -- à terre : dernier cœur perdu, seconde chance proposée (Systems/Revive)

-- Part trouvée par un chemin de noms depuis Workspace, ou nil si la carte ne l'a pas (encore).
local function findPart(...: string): BasePart?
	local node: Instance? = workspace
	for _, name in { ... } do
		node = node and node:FindFirstChild(name)
	end
	return if node and node:IsA("BasePart") then node else nil
end

local function arenaSpawns(): { BasePart }
	local folder = workspace:FindFirstChild("Arena")
	folder = folder and folder:FindFirstChild("SpawnPoints")
	local parts = {}
	if folder then
		for _, child in folder:GetChildren() do
			if child:IsA("BasePart") then
				table.insert(parts, child)
			end
		end
		table.sort(parts, function(a, b)
			return a.Name < b.Name
		end)
	end
	return parts
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function moveTo(player: Player, target: BasePart?)
	local character = player.Character
	if target and character then
		character:PivotTo(target.CFrame + LIFT)
	end
end

-- Ambiance de l'arène (dossier Ambiance du graphiste, #72) : ciel, Atmosphere et effets clonés dans Lighting
-- (ceux en place sont retirés), réglages de Lighting en attributs du dossier.
local function applyAmbiance(arena: Instance)
	local ambiance = arena:FindFirstChild("Ambiance")
	if not ambiance then
		return
	end
	for _, child in Lighting:GetChildren() do
		if child:IsA("Sky") or child:IsA("Atmosphere") or child:IsA("PostEffect") then
			child:Destroy()
		end
	end
	for _, child in ambiance:GetChildren() do
		child:Clone().Parent = Lighting
	end
	for name, value in ambiance:GetAttributes() do
		local ok = pcall(function()
			(Lighting :: any)[name] = value
		end)
		if not ok then
			warn(`[Round] réglage d'ambiance inconnu : {name}`)
		end
	end
end

-- Sort l'arène `theme` sous le nom Workspace.Arena et range celle qui y était.
local function showArena(theme: string)
	local store = ServerStorage:FindFirstChild("Arenas")
	local nextArena = store and store:FindFirstChild(theme)
	local current = workspace:FindFirstChild("Arena")
	if not (store and nextArena and nextArena:IsA("Model")) or nextArena == current then
		return
	end
	if current then
		local name = current:GetAttribute("Theme")
		if typeof(name) == "string" and not store:FindFirstChild(name) then
			current.Name = name
			current.Parent = store
		else
			warn(`[Round] arène sans Theme ou déjà rangée ({name}) : retirée`)
			current:Destroy()
		end
	end
	nextArena.Name = "Arena"
	nextArena.Parent = workspace
	applyAmbiance(nextArena)
end

-- Volcan de l'Inferno : la cinématique s'ouvre dessus. Copie de ses maillages dans ReplicatedStorage.NextDecor pendant
-- l'arène d'avant : le client les télécharge d'avance (Controllers/Cinematic), sinon ils apparaîtraient en plein plan.
local function sendNextDecor(nextTheme: string?)
	local old = ReplicatedStorage:FindFirstChild("NextDecor")
	if old then
		old:Destroy()
	end
	local store = ServerStorage:FindFirstChild("Arenas")
	local arena = store and nextTheme and store:FindFirstChild(nextTheme)
	local decor = arena and arena:FindFirstChild("Decor")
	local volcano = decor and decor:FindFirstChild("Volcan")
	if not volcano then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "NextDecor"
	for _, part in volcano:GetChildren() do
		if part:IsA("MeshPart") then
			part:Clone().Parent = folder
		end
	end
	folder.Parent = ReplicatedStorage
end

local pulls: { Tween } = {} -- montées en cours vers le trou noir

-- Les joueurs montent vers le trou noir, au-dessus du centre de l'arène.
local function suckUp()
	table.clear(pulls)
	local floor = findPart("Arena", "Floor")
	local hole = (if floor then floor.Position else Vector3.zero) + Vector3.new(0, Config.Arena.BlackHoleHeight, 0)
	local info = TweenInfo.new(Config.Round.TransitionDuration * 0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	for _, player in Players:GetPlayers() do
		local root = rootOf(player)
		if root then
			root.Anchored = true
			local pull = TweenService:Create(root, info, { CFrame = CFrame.new(hole) * root.CFrame.Rotation })
			table.insert(pulls, pull)
			pull:Play()
		end
	end
end

local function spawnAt(index: number): BasePart?
	local spawns = arenaSpawns()
	return if #spawns > 0 then spawns[(index - 1) % #spawns + 1] else nil
end

-- Où le joueur doit être maintenant (nil = là où Roblox le fait apparaître, s'il n'y a pas d'arène).
local function placeFor(player: Player): BasePart?
	if state.phase == "Lobby" or state.phase == "Free" then
		return spawnAt(table.find(Players:GetPlayers(), player) or 1) -- on attend le groupe dans l'arène
	end
	local index = spawnIndex[player]
	if index and player:GetAttribute("Alive") == true and RoundRules.isRunning(state.phase) then
		return spawnAt(index)
	end
	if state.phase == "Reveal" then
		-- Les joueurs en vie sur leur point de départ, les autres en tribune.
		if index and player:GetAttribute("Alive") == true then
			return spawnAt(index)
		end
	end
	return Round.tribuneSpawn()
end

local function aliveCount(): number
	local list = {}
	for player in spawnIndex do
		table.insert(list, { alive = player:GetAttribute("Alive") == true, admin = AdminState.used[player] == true })
	end
	return RoundRules.aliveCount(list)
end

local function downCount(): number
	local count = 0
	for _ in downed do
		count += 1
	end
	return count
end

-- Joueurs dont l'appareil a fini de charger : PlayerAdded arrive bien avant, écran de chargement encore affiché.
local function loadedCount(): number
	local count = 0
	for _, player in Players:GetPlayers() do
		if player.Presence == Enum.PlayerPresence.Connected then
			count += 1
		end
	end
	return count
end

local function cancelPulls()
	for _, pull in pulls do
		pull:Cancel()
	end
	table.clear(pulls)
end

-- Le dernier en vie est parti pendant le trou noir : pas d'arène suivante (Reveal) pour relâcher les spectateurs.
local function dropToTribune()
	cancelPulls()
	for _, player in Players:GetPlayers() do
		moveTo(player, Round.tribuneSpawn())
		local root = rootOf(player)
		if root then
			root.Anchored = false
		end
	end
end

local function onPhaseChanged(previous: RoundRules.State)
	if state.phase == "Starting" then
		spawnIndex = {}
		table.clear(downed)
		for index, player in Players:GetPlayers() do
			spawnIndex[player] = index
			player:SetAttribute("Alive", true)
			moveTo(player, placeFor(player))
		end
	elseif state.phase == "Transition" then
		suckUp() -- les joueurs en vie gardent leur place (pas de tirs : hors vague)
	elseif state.phase == "Reveal" then
		cancelPulls() -- trou noir écourté par le menu admin : la montée ne reprend pas les joueurs
		showArena(Config.Arena.Order[state.arena])
		sendNextDecor(Config.Arena.Order[state.arena + 1])
		for _, player in Players:GetPlayers() do
			-- Posé encore figé, relâché un peu plus tard : le sol de la nouvelle arène a le temps d'arriver chez
			-- le joueur (sinon il tombe à travers). Relâché même sans point de départ.
			moveTo(player, placeFor(player))
			local root = rootOf(player)
			task.delay(Config.Round.RevealDuration * 0.2, function()
				if root and root.Parent then
					root.Anchored = false
				end
			end)
		end
	elseif state.phase == "End" and previous.phase == "Transition" then
		dropToTribune()
	elseif state.phase == "Lobby" and previous.phase ~= "Lobby" then
		-- Tout le monde est parti avant la fin : on repart de zéro (1re arène, ou celle de l'entraînement) si quelqu'un
		-- revient.
		spawnIndex = {}
		showArena(Config.Arena.Order[state.arena])
	end
end

local function publish()
	ReplicatedStorage:SetAttribute("Training", state.training == true)
	ReplicatedStorage:SetAttribute("Phase", state.phase)
	ReplicatedStorage:SetAttribute("Wave", state.wave)
	ReplicatedStorage:SetAttribute("Won", state.won)
	ReplicatedStorage:SetAttribute("Arena", state.arena)
	ReplicatedStorage:SetAttribute("FlyoverEndsAt", state.flyoverEndsAt)
	ReplicatedStorage:SetAttribute("EndsAt", state.endsAt) -- en dernier : change à chaque transition
end

-- Systèmes prévenus à chaque changement de phase, avant la publication des attributs (voir Round.onPhaseChanged).
local listeners: { (previous: RoundRules.State, current: RoundRules.State) -> () } = {}

local function apply(nextState: RoundRules.State)
	if nextState == state then
		return
	end
	local previous = state
	state = nextState
	if state.phase ~= previous.phase then
		onPhaseChanged(previous) -- avant de publier : Alive est à jour quand les autres voient la phase
		for _, listener in listeners do
			local ok, err = pcall(function()
				listener(previous, state)
			end)
			if not ok then
				warn(`[Round] {err}`)
			end
		end
	end
	publish()
end

local connections: { [Player]: { RBXScriptConnection } } = {}
local expected = 0 -- taille du groupe venu du hub (Systems/Queue), 0 = inconnue

local function onPlayerAdded(player: Player)
	player:SetAttribute("Alive", false) -- arrivé en cours de Coupe : spectateur (et bouton « Rejouer »)
	-- Envoyé par le hub, modifiable par le client : ne change que l'attente du départ, bornée par LobbyDuration.
	local data: any = player:GetJoinData().TeleportData
	local group = if typeof(data) == "table" then data.group else nil
	if typeof(group) == "number" and group == group then
		expected = math.clamp(math.max(expected, math.floor(group)), 0, Config.Queue.MaxPlayers)
	end
	connections[player] = {
		player.CharacterAdded:Connect(function(character)
			-- Réapparition (chute, reset) pendant une manche : on le remet à sa place, une fois le personnage
			-- posé par Roblox.
			if not character.Parent then
				character.AncestryChanged:Wait()
			end
			character:WaitForChild("HumanoidRootPart", 5)
			task.defer(function()
				moveTo(player, placeFor(player))
			end)
		end),
	}
end

local function onPlayerRemoving(player: Player)
	spawnIndex[player] = nil
	downed[player] = nil
	local list = connections[player]
	if list then
		for _, connection in list do
			connection:Disconnect()
		end
	end
	connections[player] = nil
end

function Round.init()
	showArena(Config.Arena.Order[1]) -- la 1re arène, quelle que soit celle posée dans Workspace (entraînement : voir start)
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
	Players.PlayerRemoving:Connect(onPlayerRemoving)
end

-- Arène d'entraînement de ce serveur (nil pour une Coupe), et vrai pour l'arène libre. Peut attendre (réseau).
local function trainingArena(): (number?, boolean)
	if RunService:IsStudio() then
		local arena: any = workspace:GetAttribute("TrainingArena")
		return TrainingTicket.parse({ arena = arena, free = workspace:GetAttribute("TrainingFree") })
	end
	if game.PrivateServerId == "" then
		return nil, false
	end
	return TrainingTicket.read(game.PrivateServerId)
end

local modeKnown = false

-- Vrai une fois le ticket d'entraînement lu : avant, isTraining() ne veut encore rien dire.
function Round.modeKnown(): boolean
	return modeKnown
end

local cancelled = false

-- La manche n'avance plus : ce serveur attend de renvoyer son joueur au hub (Systems/HubReturn). Elle reprend si un
-- autre joueur arrive : c'est donc une Coupe, et un tricheur arrivé premier ne doit pas la bloquer.
function Round.cancel()
	cancelled = true
end

function Round.isCancelled(): boolean
	return cancelled
end

function Round.start()
	-- Rien n'est publié avant de connaître le mode : le survol du client partirait dans la mauvaise arène.
	local arena, free = trainingArena()
	modeKnown = true
	if arena then
		state = RoundRules.initial(arena, free)
		showArena(Config.Arena.Order[arena])
		for _, player in Players:GetPlayers() do
			moveTo(player, placeFor(player))
		end
	end
	publish()
	local lastTick = workspace:GetServerTimeNow()
	while true do
		local now = workspace:GetServerTimeNow()
		local elapsed = now - lastTick
		lastTick = now
		if cancelled and #Players:GetPlayers() > 1 then
			cancelled = false
		end
		if cancelled then
			task.wait(TICK)
			continue
		end
		-- Une erreur ne doit pas figer la partie dans sa phase : on la signale et on continue.
		local ok, err = pcall(function()
			local counts = {
				players = #Players:GetPlayers(),
				loaded = loadedCount(),
				alive = aliveCount(),
				down = downCount(),
				expected = if expected > 0 then expected else nil,
			}
			apply(RoundRules.step(RoundRules.hold(state, elapsed, counts), now, counts))
		end)
		if not ok then
			warn(`[Round] {err}`)
		end
		task.wait(TICK)
	end
end

-- État en cours (gelé : lecture seule), pour les autres systèmes (canons, bonus…).
function Round.getState(): RoundRules.State
	return state
end

-- Vrai si ce serveur sert à l'entraînement : que de l'XP (Systems/Training), aucune récompense de Coupe.
function Round.isTraining(): boolean
	return state.training == true
end

-- Vrai en arène libre.
function Round.isFree(): boolean
	return state.phase == "Free"
end

-- Entraînement fini : nouvelle partie sur place. Sans effet en Coupe ou pendant une partie.
function Round.restart()
	apply(RoundRules.restart(state, workspace:GetServerTimeNow()))
end

-- Appelle `listener(précédent, actuel)` à chaque changement de phase, tout de suite (avant la publication des
-- attributs). À utiliser par les systèmes serveur plutôt que les attributs, qui arrivent en différé.
function Round.onPhaseChanged(listener: (previous: RoundRules.State, current: RoundRules.State) -> ())
	table.insert(listeners, listener)
end

-- Vrai si le joueur joue la manche en cours et n'est pas éliminé.
-- Tous les joueurs ont choisi leur carte bonus (Systems/Bonuses) : la vague suivante arrive vite.
function Round.endPauseSoon()
	apply(RoundRules.shortenPause(state, workspace:GetServerTimeNow(), Config.Round.PauseAfterChoice))
end

-- Menu admin : fin immédiate de l'étape en cours.
function Round.skip()
	apply(RoundRules.skip(state, workspace:GetServerTimeNow()))
end

-- Menu admin : aller à une vague. Pas pendant qu'un joueur à terre décide (il n'est jamais emmené dans une autre arène).
function Round.jump(wave: number)
	if downCount() == 0 then
		apply(RoundRules.jump(state, workspace:GetServerTimeNow(), wave))
	end
end

-- Point d'apparition de la tribune de l'arène en cours (nil sans carte).
function Round.tribuneSpawn(): BasePart?
	return findPart("Arena", "Tribune", "TribuneSpawn")
end

function Round.isPlaying(player: Player): boolean
	return Round.isAlive(player) and downed[player] == nil
end

-- Pas éliminé : comme isPlaying, mais vrai aussi pour un joueur à terre.
function Round.isAlive(player: Player): boolean
	return spawnIndex[player] ~= nil and player:GetAttribute("Alive") == true
end

-- Met à terre un joueur qui vient de perdre son dernier cœur : figé, hors jeu, mais pas encore éliminé. Faux si impossible.
-- Suite obligatoire : Round.standUp ou Round.eliminate (la manche l'attend).
function Round.knockDown(player: Player): boolean
	if state.phase ~= "Wave" or not Round.isPlaying(player) then
		return false
	end
	downed[player] = true
	local root = rootOf(player)
	if root then
		root.Anchored = true
	end
	return true
end

function Round.standUp(player: Player)
	downed[player] = nil
	local root = rootOf(player)
	if root then
		root.Anchored = false
	end
end

-- Élimine un joueur (appelé par le système des vies à 0 vie) : il passe en tribune.
-- Seul Round écrit l'attribut Alive.
function Round.eliminate(player: Player)
	if not Round.isAlive(player) or not RoundRules.isRunning(state.phase) then
		return
	end
	downed[player] = nil
	player:SetAttribute("Alive", false)
	-- Le joueur reste figé sur place le temps de l'animation et de l'effet d'élimination (vus par tous),
	-- puis part en tribune. Pendant ce délai il ne joue déjà plus : Alive est faux.
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		root.Anchored = true
	end
	-- Destination choisie maintenant : si c'était le dernier en vie, la manche sera déjà en End après le délai.
	local tribune = placeFor(player)
	task.delay(Config.Round.EliminationDelay, function()
		-- Changement d'arène en cours : le trou noir puis Reveal déplacent et relâchent tout le monde.
		if state.phase == "Transition" or state.phase == "Reveal" then
			return
		end
		if root and root:IsA("BasePart") then
			root.Anchored = false
		end
		-- Toujours éliminé et toujours le même personnage : sinon un autre déplacement a déjà eu lieu.
		if player.Parent and player:GetAttribute("Alive") == false and player.Character == character then
			moveTo(player, tribune)
		end
	end)
end

return Round
