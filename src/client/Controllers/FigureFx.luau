--!strict
-- Effets visuels des 3 figures de style (#91), vus par tous. Affichage seulement, aucun remote.
-- Chaque client regarde les animations jouées par tous les personnages (Roblox les montre déjà à tout le monde) et
-- pose les effets sur les repères des animations : Saut, Impact, Releve, Poussee, FinDash.
-- Effets faits par script et validés par Gwendal dans sa copie d'essai (animations.rbxl) :
-- - JumpOverCourt (avant) : images rémanentes serrées et lignes de vitesse en l'air, poussière et graviers.
-- - RoueSautee (côté) : ruban aux pieds qui dessine l'arc, images rémanentes en l'air, « pouf » sous chaque pied.
-- - PasDAir (en l'air) : anneaux d'air, cône de vapeur « ultra son », lignes d'air pendant le dash.
-- Téléphone : les images rémanentes (copies du corps, l'effet le plus lourd) pour son propre personnage, et pour au plus
-- MAX_OTHER_GHOSTS autres joueurs proches. Tout le reste est éphémère (Debris), sans collision ni requête.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Animations = require(script.Parent.Animations)
local Config = require(ReplicatedStorage.Shared.Config)

-- Réglages visuels.
local COLOR = Color3.fromRGB(220, 235, 255) -- blanc bleuté : rubans, anneaux, lignes
local GHOST_COLOR = Color3.fromRGB(215, 225, 240)
local VAPOR = Color3.fromRGB(245, 250, 255)
local PEBBLE_COLOR = Color3.fromRGB(150, 135, 115)
local GHOST_RANGE = 60 -- studs : au-delà, pas d'images rémanentes sur les autres joueurs
local MAX_OTHER_GHOSTS = 2 -- autres joueurs avec images rémanentes en même temps
local OTHER_GHOST_STEP = 1 / 8 -- secondes entre deux images rémanentes d'un autre joueur
local AIR_LINE_STEP = 1 / 40 -- secondes entre deux lignes d'air du pas d'air
local GHOST_HOLD = 0.06 -- secondes où la silhouette reste figée avant de s'effacer
local GHOST_FADE = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
local LINE_FADE = TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local RING_SEGMENTS = 28

type Figure = Animations.Figure

local FigureFx = {}

local player = Players.LocalPlayer
local folder: Folder? = nil
local figureById: { [string]: Figure } = {}
local active: { [Model]: () -> () } = {} -- figure en cours par personnage : la fonction qui l'arrête
local lastStart: { [Model]: { [string]: number } } = {}
local otherGhosts = 0 -- autres joueurs qui ont des images rémanentes en ce moment

-- Numéro seul : « rbxassetid://123 » et « http://www.roblox.com/asset/?id=123 » désignent la même animation.
local function assetNumber(id: string): string
	return string.match(id, "%d+$") or id
end

local function fxFolder(): Folder
	local current = folder
	if current and current.Parent then
		return current
	end
	local created = Instance.new("Folder")
	created.Name = "FigureFx"
	created.Parent = workspace
	folder = created
	return created
end

local function lerp(a: number, b: number, k: number): number
	return a + (b - a) * k
end

local function bodyPart(character: Model, name: string): BasePart?
	local part = character:FindFirstChild(name)
	return if part and part:IsA("BasePart") then part else nil
end

local function fxPart(color: Color3, transparency: number, material: Enum.Material?): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Material = material or Enum.Material.Neon
	part.Color = color
	part.Transparency = transparency
	part.Parent = fxFolder()
	return part
end

-- Nuage de poussière couleur sable, qui s'étale au ras du sol.
local function dustEmitter(): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color = ColorSequence.new(Color3.fromRGB(200, 188, 168), Color3.fromRGB(225, 218, 205))
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.2),
		NumberSequenceKeypoint.new(0.3, 2.8),
		NumberSequenceKeypoint.new(1, 4.2),
	})
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.55),
		NumberSequenceKeypoint.new(0.4, 0.7),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.Lifetime = NumberRange.new(0.6, 1)
	e.Speed = NumberRange.new(7, 13)
	e.SpreadAngle = Vector2.new(80, 80)
	e.Rate = 0
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-40, 40)
	e.Drag = 6
	e.Acceleration = Vector3.new(0, 1.5, 0)
	e.EmissionDirection = Enum.NormalId.Top
	e.Enabled = false
	return e
end

-- Lignes de vitesse : traits fins qui partent à l'opposé du mouvement.
local function speedLinesEmitter(): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/whiteCircle.png"
	e.Color = ColorSequence.new(Color3.new(1, 1, 1))
	e.Size = NumberSequence.new(0.15, 0.05)
	e.Transparency = NumberSequence.new(0.4, 1)
	e.Lifetime = NumberRange.new(0.12, 0.2)
	e.Speed = NumberRange.new(45, 65)
	e.SpreadAngle = Vector2.new(1, 1)
	e.Rate = 25
	e.LightEmission = 0.3
	e.LightInfluence = 0
	e.EmissionDirection = Enum.NormalId.Back
	e.Orientation = Enum.ParticleOrientation.VelocityParallel
	e.Squash = NumberSequence.new(-3)
	e.Enabled = false
	return e
end

-- Poussière + quelques petits graviers projetés qui retombent.
local function dustAt(groundY: number, position: Vector3, count: number)
	local base = fxPart(COLOR, 1)
	base.Size = Vector3.new(1, 0.2, 1)
	base.Position = Vector3.new(position.X, groundY + 0.1, position.Z)
	Debris:AddItem(base, 2)
	local emitter = dustEmitter()
	emitter.Parent = base
	emitter:Emit(count)
	for _ = 1, math.max(2, math.floor(count / 5)) do
		local pebble = fxPart(PEBBLE_COLOR, 0, Enum.Material.SmoothPlastic)
		pebble.Anchored = false
		pebble.Size = Vector3.one * (0.15 + math.random() * 0.2)
		pebble.Position = Vector3.new(position.X, groundY + 0.3, position.Z)
		local a = math.random() * math.pi * 2
		pebble.AssemblyLinearVelocity = Vector3.new(math.cos(a) * 8, 10 + math.random() * 6, math.sin(a) * 8)
		pebble.AssemblyAngularVelocity = Vector3.new(math.random(-10, 10), math.random(-10, 10), math.random(-10, 10))
		Debris:AddItem(pebble, 0.7)
	end
end

-- Image rémanente : une silhouette blanc bleuté du corps, figée un instant puis effacée.
local function ghostSnapshot(character: Model, root: BasePart, transparency: number)
	local copies: { BasePart } = {}
	for _, child in character:GetChildren() do
		if child:IsA("BasePart") and child ~= root then
			local copy = child:Clone()
			if copy then
				copy:ClearAllChildren()
				copy.Anchored = true
				copy.CanCollide = false
				copy.CanTouch = false
				copy.CanQuery = false
				copy.CastShadow = false
				copy.Material = Enum.Material.SmoothPlastic
				copy.Color = GHOST_COLOR
				copy.Transparency = transparency
				copy.CFrame = child.CFrame
				copy.Parent = fxFolder()
				table.insert(copies, copy)
			end
		end
	end
	task.delay(GHOST_HOLD, function()
		for _, copy in copies do
			TweenService:Create(copy, GHOST_FADE, { Transparency = 1 }):Play()
			Debris:AddItem(copy, 0.25)
		end
	end)
end

-- Anneau de segments Neon qui s'élargit et s'efface, dans le plan XY de `frame`.
local function ring(frame: CFrame, rFrom: number, rTo: number, time: number, thick: number, alpha0: number)
	local segments: { Part } = {}
	for i = 1, RING_SEGMENTS do
		segments[i] = fxPart(COLOR, alpha0)
	end
	local start = os.clock()
	local connection: RBXScriptConnection
	connection = RunService.Heartbeat:Connect(function()
		local k = math.min((os.clock() - start) / time, 1)
		local r = lerp(rFrom, rTo, 1 - (1 - k) ^ 3) -- part vite puis ralentit
		local len = 2 * math.pi * r / RING_SEGMENTS * 1.05
		for i, segment in segments do
			segment.Size = Vector3.new(len, thick * (1 - k) + 0.04, 0.05)
			segment.CFrame = frame * CFrame.Angles(0, 0, (i / RING_SEGMENTS) * math.pi * 2) * CFrame.new(0, r, 0)
			segment.Transparency = alpha0 + (1 - alpha0) * k
		end
		if k >= 1 then
			connection:Disconnect()
			for _, segment in segments do
				segment:Destroy()
			end
		end
	end)
end

-- Cône de vapeur du pas d'air : lamelles de la pointe (devant la tête) vers l'arrière, qui suivent le corps puis éclatent.
local function vaporCone(head: BasePart, root: BasePart)
	local count, length, time = 22, 3.2, 0.28
	local slats: { Part } = {}
	for i = 1, count do
		slats[i] = fxPart(VAPOR, 0.55, Enum.Material.SmoothPlastic)
	end
	local start = os.clock()
	local connection: RBXScriptConnection
	connection = RunService.Heartbeat:Connect(function()
		local k = math.min((os.clock() - start) / time, 1)
		local dir = root.CFrame.LookVector
		local apex = head.Position + dir * 0.6
		local radius = lerp(1.2, 3.0, 1 - (1 - k) ^ 2)
		local len = length * lerp(1, 1.4, k)
		local frame = CFrame.lookAt(apex, apex - dir)
		local width = 2 * math.pi * (radius / 2) / count * 1.15
		for i, slat in slats do
			local radial = (frame * CFrame.Angles(0, 0, (i / count) * math.pi * 2)).UpVector
			local base = apex - dir * len + radial * radius
			slat.Size = Vector3.new(width, 0.04, (base - apex).Magnitude)
			slat.CFrame = CFrame.lookAt((apex + base) / 2, base, radial)
			slat.Transparency = lerp(0.55, 1, k ^ 1.5)
		end
		if k >= 1 or not head.Parent then
			connection:Disconnect()
			for _, slat in slats do
				slat:Destroy()
			end
		end
	end)
end

-- Ligne d'air : trait fin qui file le long du corps vers l'arrière.
local function airLine(torso: BasePart, root: BasePart)
	local dir = root.CFrame.LookVector
	local center = torso.Position
	local side = (CFrame.lookAt(center, center + dir) * CFrame.Angles(0, 0, math.random() * math.pi * 2)).UpVector
	local position = center + side * (0.9 + math.random() * 1.1) + dir * (math.random() * 2 - 1.2)
	local line = fxPart(COLOR, 0.25)
	local len = 1.6 + math.random() * 1.6
	line.Size = Vector3.new(0.05, 0.05, len)
	line.CFrame = CFrame.lookAt(position, position + dir)
	TweenService:Create(line, LINE_FADE, {
		CFrame = CFrame.lookAt(position - dir * 1.5, position - dir * 0.5),
		Size = Vector3.new(0.02, 0.02, len * 1.6),
		Transparency = 1,
	}):Play()
	Debris:AddItem(line, 0.2)
end

-- Ruban blanc bleuté le long du bas de chaque jambe : il dessine l'arc de la roue.
local function legRibbons(character: Model, lifetime: number): { Trail }
	local ribbons: { Trail } = {}
	for _, name in { "LeftLowerLeg", "RightLowerLeg" } do
		local leg = bodyPart(character, name)
		if leg then
			local h = leg.Size.Y / 2
			local top = Instance.new("Attachment")
			top.Name = "FigureFxTop"
			top.Position = Vector3.new(0, -h * 0.1, 0)
			top.Parent = leg
			local bottom = Instance.new("Attachment")
			bottom.Name = "FigureFxBottom"
			bottom.Position = Vector3.new(0, -h - 0.3, 0)
			bottom.Parent = leg
			local trail = Instance.new("Trail")
			trail.Name = "FigureFxRibbon"
			trail.Attachment0 = top
			trail.Attachment1 = bottom
			trail.Color = ColorSequence.new(COLOR)
			trail.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.15),
				NumberSequenceKeypoint.new(0.5, 0.55),
				NumberSequenceKeypoint.new(1, 1),
			})
			trail.WidthScale = NumberSequence.new(1, 0.3) -- s'affine en s'effaçant
			trail.Lifetime = lifetime
			trail.LightEmission = 0.7
			trail.LightInfluence = 0
			trail.MinLength = 0.05
			trail.FaceCamera = false
			trail.Enabled = false
			trail.Parent = leg
			table.insert(ribbons, trail)
		end
	end
	return ribbons
end

-- Hauteur du sol sous le personnage (rayon vers le bas), sinon estimée depuis la HumanoidRootPart.
local function groundHeight(character: Model, root: BasePart, humanoid: Humanoid): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character, fxFolder() }
	local hit = workspace:Raycast(root.Position, Vector3.new(0, -60, 0), params)
	if hit then
		return hit.Position.Y
	end
	return root.Position.Y - (humanoid.HipHeight + root.Size.Y / 2)
end

local function play(character: Model, figure: Figure, track: AnimationTrack)
	local root = bodyPart(character, "HumanoidRootPart")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local leftFoot = bodyPart(character, "LeftFoot")
	local rightFoot = bodyPart(character, "RightFoot")
	local lowerTorso = bodyPart(character, "LowerTorso")
	local upperTorso = bodyPart(character, "UpperTorso")
	local head = bodyPart(character, "Head")
	if not (root and humanoid and leftFoot and rightFoot and lowerTorso and upperTorso and head) then
		return -- personnage incomplet (ou pas R15) : pas d'effet
	end
	-- Une seule figure à la fois par personnage, et pas plus souvent que le délai entre deux figures : un tricheur qui
	-- lancerait les animations en boucle ne peut pas faire ramer les autres joueurs.
	local now = os.clock()
	-- Par figure : le dash en l'air (PasDAir) s'enchaîne naturellement juste après un bond.
	local starts = lastStart[character] or {}
	lastStart[character] = starts
	if now - (starts[figure] or -math.huge) < Config.Figures.Cooldown * 0.8 then
		return
	end
	starts[figure] = now
	local previous = active[character]
	if previous then
		previous()
	end
	local own = character == player.Character
	local camera = workspace.CurrentCamera
	-- Images rémanentes (l'effet le plus lourd) : toujours pour soi, et pour au plus MAX_OTHER_GHOSTS autres
	-- joueurs proches à la fois, avec un pas plus large.
	local ghostsAllowed = own
		or (
			otherGhosts < MAX_OTHER_GHOSTS
			and camera ~= nil
			and (camera.CFrame.Position - root.Position).Magnitude < GHOST_RANGE
		)
	if ghostsAllowed and not own then
		otherGhosts += 1
	end
	local groundY = groundHeight(character, root, humanoid)
	local feet = { leftFoot, rightFoot }
	local function lowestFoot(): BasePart
		return if leftFoot.Position.Y < rightFoot.Position.Y then leftFoot else rightFoot
	end

	-- Réglages par figure (valeurs des essais validés).
	local ghostStep = if not own then OTHER_GHOST_STEP elseif figure == "JumpOverCourt" then 1 / 16 else 1 / 10
	local ghostTransparency = if figure == "JumpOverCourt" then 0.35 else 0.45
	local footHigh, footLow = 2.5, 0.45 -- « pouf » : pied passé au-dessus de footHigh puis revenu sous footLow
	if figure == "PasDAir" then
		footHigh, footLow = 2, 0.5
	end
	local footPoufs = figure ~= "JumpOverCourt"

	local inAir, dashing = false, false
	local ribbons: { Trail } = if figure == "RoueSautee" then legRibbons(character, 0.3) else {}
	local function setRibbons(on: boolean)
		for _, trail in ribbons do
			trail.Enabled = on
		end
	end

	-- Lignes de vitesse de la figure avant : une boîte invisible suit le centre du corps, tournée dans le sens
	-- réel du déplacement (direction lissée : la courbe du saut, sans les secousses des membres).
	local zone: Part? = nil
	local lines: ParticleEmitter? = nil
	local lastCenter = Vector3.zero
	local direction = root.CFrame.LookVector
	local function bodyCenter(): Vector3
		return (upperTorso.Position + lowerTorso.Position + head.Position) / 3
	end
	if figure == "JumpOverCourt" then
		local box = fxPart(COLOR, 1)
		box.Name = "FigureFxLines"
		box.Size = Vector3.new(3, 3.5, 0.5)
		box.CFrame = root.CFrame
		local emitter = speedLinesEmitter()
		emitter.Parent = box
		zone, lines = box, emitter
		lastCenter = bodyCenter()
	end

	local connections: { RBXScriptConnection } = {}
	local function on(marker: string, callback: () -> ())
		table.insert(connections, track:GetMarkerReachedSignal(marker):Connect(callback))
	end

	if figure == "JumpOverCourt" then
		on("Saut", function()
			dustAt(groundY, leftFoot.Position, 14)
			inAir = true
			if lines then
				lines.Enabled = true
			end
		end)
		on("Impact", function()
			inAir = false
			if lines then
				lines.Enabled = false
			end
			dustAt(groundY, lowerTorso.Position + root.CFrame.LookVector * 1.5, 30)
		end)
		on("Releve", function()
			dustAt(groundY, lowerTorso.Position, 8)
		end)
	elseif figure == "RoueSautee" then
		on("Saut", function()
			dustAt(groundY, lowestFoot().Position, 14)
			inAir = true
			setRibbons(true)
		end)
		on("Impact", function()
			inAir = false
			setRibbons(false)
		end)
	else -- PasDAir
		on("Saut", function()
			-- Lancé en plein saut : de la poussière seulement si les pieds sont encore près du sol.
			if lowestFoot().Position.Y - groundY < 1 then
				dustAt(groundY, lowestFoot().Position, 14)
			end
		end)
		on("Poussee", function()
			local dir = root.CFrame.LookVector
			local feetPosition = (leftFoot.Position + rightFoot.Position) / 2
			local back = (-dir + Vector3.new(0, -0.4, 0)).Unit
			ring(CFrame.lookAt(feetPosition, feetPosition + back), 0.5, 4, 0.3, 0.16, 0.1) -- pied sur l'air
			local front = upperTorso.Position + dir * 0.8
			ring(CFrame.lookAt(front, front + dir), 1, 7, 0.45, 0.22, 0.05) -- anneau de choc traversé
			vaporCone(head, root)
			dashing = true
		end)
		on("FinDash", function()
			dashing = false
		end)
	end

	local ghostClock, airClock = 0, 0
	local wasHigh, landed = { false, false }, { false, false }
	local finished = false

	local function finish()
		if finished then
			return
		end
		finished = true
		if active[character] == finish then
			active[character] = nil
		end
		if ghostsAllowed and not own then
			otherGhosts -= 1
		end
		for _, connection in connections do
			connection:Disconnect()
		end
		setRibbons(false)
		for _, trail in ribbons do
			-- On laisse le ruban s'effacer avant de le retirer.
			local top, bottom = trail.Attachment0, trail.Attachment1
			Debris:AddItem(trail, 0.5)
			if top then
				Debris:AddItem(top, 0.5)
			end
			if bottom then
				Debris:AddItem(bottom, 0.5)
			end
		end
		if lines then
			lines.Enabled = false
		end
		if zone then
			Debris:AddItem(zone, 0.3)
		end
	end

	table.insert(
		connections,
		RunService.Heartbeat:Connect(function(dt)
			-- Fin de l'animation, personnage retiré (tribune, réapparition) ou éliminé : on arrête tout.
			if not track.IsPlaying or not character:IsDescendantOf(workspace) or humanoid.Health <= 0 then
				finish()
				return
			end
			if zone then
				local center = bodyCenter()
				local velocity = (center - lastCenter) / math.max(dt, 1 / 240)
				lastCenter = center
				if velocity.Magnitude > 4 then
					direction = direction:Lerp(velocity.Unit, math.clamp(dt * 5, 0, 1)).Unit
				end
				zone.CFrame = CFrame.lookAt(center, center + direction, Vector3.yAxis)
			end
			-- Images rémanentes : seulement en l'air.
			if ghostsAllowed and inAir then
				ghostClock += dt
				if ghostClock >= ghostStep then
					ghostClock -= ghostStep
					ghostSnapshot(character, root, ghostTransparency)
				end
			else
				ghostClock = 0
			end
			-- Lignes d'air : AIR_LINE_STEP entre deux lignes, quel que soit le nombre d'images par seconde.
			if dashing then
				airClock += dt
				local count = 0
				while airClock >= AIR_LINE_STEP and count < 4 do
					airClock -= AIR_LINE_STEP
					count += 1
					airLine(upperTorso, root)
				end
			end
			if footPoufs then
				for i, foot in feet do
					local y = foot.Position.Y - groundY
					if y > footHigh then
						wasHigh[i] = true
					end
					if wasHigh[i] and not landed[i] and y < footLow then
						landed[i] = true
						dustAt(groundY, foot.Position, 12)
					end
				end
			end
		end)
	)
	table.insert(connections, track.Stopped:Connect(finish))
	active[character] = finish
end

local function watchCharacter(character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10)
	local animator = humanoid and humanoid:WaitForChild("Animator", 10)
	if not (animator and animator:IsA("Animator")) then
		return
	end
	local played: RBXScriptConnection
	-- Coupée quand le personnage quitte le jeu (réapparition, départ du joueur).
	local removed = character.AncestryChanged:Connect(function()
		if not character.Parent then
			played:Disconnect()
			lastStart[character] = nil
		end
	end)
	played = animator.AnimationPlayed:Connect(function(track: AnimationTrack)
		if not character.Parent then
			removed:Disconnect()
			return
		end
		local animation = track.Animation
		if not animation then
			return
		end
		local figure: Figure? = figureById[assetNumber(animation.AnimationId)]
		if figure then
			play(character, figure, track)
		end
	end)
end

local characterAdded: { [Player]: RBXScriptConnection } = {}

local function watchPlayer(target: Player)
	if target.Character then
		task.spawn(watchCharacter, target.Character)
	end
	characterAdded[target] = target.CharacterAdded:Connect(watchCharacter)
end

function FigureFx.start()
	local figures: { Figure } = { "JumpOverCourt" :: Figure, "RoueSautee" :: Figure, "PasDAir" :: Figure }
	for _, figure: Figure in figures do
		local entry = Config.Animations[figure]
		if entry and entry.Id ~= "" then
			figureById[assetNumber(entry.Id)] = figure
		end
	end
	for _, target in Players:GetPlayers() do
		watchPlayer(target)
	end
	Players.PlayerAdded:Connect(watchPlayer)
	Players.PlayerRemoving:Connect(function(target)
		local connection = characterAdded[target]
		if connection then
			connection:Disconnect()
			characterAdded[target] = nil
		end
	end)
end

return FigureFx
