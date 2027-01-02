--!strict
-- Tuto : le fantôme. Une copie lumineuse du personnage du joueur fait le geste demandé, devant lui, contre une balle
-- fantôme : on voit quoi faire et pourquoi, sans rien lire. Même rythme que la touche dessinée (TutorialDevice).
--   local ghost = TutorialGhost.new() ; ghost.show(action) ; ghost.hide() ; ghost.destroy()
-- Chez ce joueur seulement : rien ne touche ni ne compte.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Animations = require(script.Parent.Animations)
local Ballistics = require(ReplicatedStorage.Shared.Util.Ballistics)
local Config = require(ReplicatedStorage.Shared.Config)
local TutorialDevice = require(script.Parent.TutorialDevice)

local TutorialGhost = {}

export type Ghost = { show: (action: string) -> (), hide: () -> (), destroy: () -> () }

local AHEAD, ASIDE = 13, 9 -- studs devant le joueur, et à sa gauche (la vraie balle arrive par la droite)
local GLOW = -1.2 -- ForceField : sous 0, plus lumineux
local COLOR = Color3.fromHex("8fe9ff") -- clair : il ressort dans les 5 arènes
local DOUBLE = 0.72 -- hauteur montrée du double saut : en entier, il sortirait de l'écran
local WIDE = 22 -- studs à gauche pour le double saut : en haut, il passe à côté du titre, pas derrière
local BALL_SPEED = 34 -- studs/s
local BALL_COLOR = Color3.fromHex("ff6a5a")
local FADE = 0.25 -- s pour apparaître et disparaître à chaque démonstration
local STEP = 7 -- studs d'un pas de côté

local PRESS, SECOND, BEAT = TutorialDevice.PRESS, TutorialDevice.SECOND, TutorialDevice.BEAT

-- Hauteur d'un bond de `height` studs, `t` secondes après l'appui, et sa durée.
local function bond(height: number, t: number, gravity: number): (number, number)
	local up = math.sqrt(2 * gravity * height)
	return math.max(0, up * t - gravity * t * t / 2), 2 * up / gravity
end

-- Pose du geste à `t` secondes du début : décalage (à droite, en haut, devant) et animation en cours.
type Pose = { right: number, up: number, ahead: number, clip: string?, back: boolean? }
local GESTURES: { [string]: (t: number) -> Pose } = {
	Move = function(t)
		local sway = TutorialDevice.sway(t)
		return { right = STEP * sway, up = 0, ahead = 0, clip = "Run", back = TutorialDevice.sway(t + 0.02) < sway }
	end,
	Jump = function(t)
		local up, long = bond(Config.Jump.Height, t - PRESS, workspace.Gravity)
		local flying = t > PRESS and t < PRESS + long
		return { right = 0, up = if flying then up else 0, ahead = 0, clip = if flying then "Jump" else nil }
	end,
	Double = function(t)
		local first = bond(Config.Jump.Height, math.min(t - PRESS, SECOND), workspace.Gravity)
		if t < PRESS then
			return { right = 0, up = 0, ahead = 0 }
		elseif t < PRESS + SECOND then
			return { right = 0, up = first * DOUBLE, ahead = 0, clip = "Jump" }
		end
		local since = t - PRESS - SECOND
		local speed = math.sqrt(2 * workspace.Gravity * Config.Jump.DoubleJumpHeight)
		local up = first + speed * since - workspace.Gravity * since * since / 2
		return { right = 0, up = math.max(0, up) * DOUBLE, ahead = 0, clip = if up > 0 then "SaltoAvant" else nil }
	end,
	Dash = function(t)
		local k = math.clamp((t - PRESS) / Config.Dash.Duration, 0, 1)
		return { right = -Config.Dash.Distance * 0.75 * k, up = 0, ahead = 0, clip = if t > PRESS then "Dash" else nil }
	end,
	Figure = function(t)
		local up, long = bond(Config.Jump.Height, t - PRESS, workspace.Gravity * Config.Figures.Gravity)
		local k = math.clamp((t - PRESS) / long, 0, 1)
		local flying = t > PRESS and t < PRESS + long + 0.25
		return { right = 0, up = up, ahead = 11 * k, clip = if flying then "JumpOverCourt" else nil }
	end,
}
-- Balles fantômes : hauteur au-dessus du sol, et moment où elles passent au point de départ du fantôme.
local CHEST, GROUND = Config.Balls.ChestHeight, Config.Balls.Radius
local BALLS: { [string]: { { number } } } = {
	Move = { { CHEST, BEAT * 0.25 }, { CHEST, BEAT * 0.75 } },
	Jump = { { GROUND, PRESS + 0.25 } },
	Double = { { GROUND, PRESS + 0.52 }, { CHEST + 2.6, PRESS + 0.52 } }, -- deux l'une sur l'autre : un saut ne suffit pas
	Dash = { { CHEST, PRESS + 0.22 } },
	Figure = { { CHEST - 1, PRESS + 0.28 } },
}

local function copyOf(character: Model): (Model?, Animator?)
	local archivable = character.Archivable
	character.Archivable = true
	local copy = character:Clone()
	character.Archivable = archivable
	local humanoid = copy and copy:FindFirstChildOfClass("Humanoid")
	if not copy or not humanoid then
		return nil, nil
	end
	copy.Name = "TutorialGhost"
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.EvaluateStateMachine = false
	for _, item in copy:GetDescendants() do
		if item:IsA("BasePart") then
			item.CanCollide, item.CanTouch, item.CanQuery, item.CastShadow = false, false, false, false
			item.Anchored = item.Name == "HumanoidRootPart"
			if item:FindFirstChildWhichIsA("WrapLayer") then
				item.Transparency = 1 -- vêtement en couches : il se déforme sans le corps
			elseif item.Transparency < 0.9 then
				item.Material, item.MaterialVariant = Enum.Material.ForceField, ""
				item:SetAttribute("Glow", true)
				if item:IsA("MeshPart") then
					item.TextureID = ""
				end
			end
		elseif item:IsA("SpecialMesh") then
			item.TextureId = ""
		elseif
			item:IsA("Decal")
			or item:IsA("SurfaceAppearance")
			or item:IsA("LuaSourceContainer")
			or item:IsA("ParticleEmitter")
			or item:IsA("Trail")
			or item:IsA("Beam")
			or item:IsA("Light")
			or item:IsA("Highlight")
			or item:IsA("LayerCollector")
			or item:IsA("Sound")
			or item:IsA("Clothing")
			or item:IsA("AnimationTrack")
		then
			item:Destroy()
		end
	end
	return copy, humanoid:FindFirstChildOfClass("Animator")
end

function TutorialGhost.new(): Ghost
	local connection: RBXScriptConnection? = nil
	local folder: Folder? = nil

	local function hide()
		if connection then
			connection:Disconnect()
			connection = nil
		end
		if folder then
			folder:Destroy()
			folder = nil
		end
	end

	local function show(action: string)
		hide()
		local gesture = GESTURES[action]
		local character = Players.LocalPlayer.Character
		local root = character and character.PrimaryPart
		if not (gesture and character and root) then
			return
		end
		local model, animator = copyOf(character)
		if not (model and animator) then
			return
		end
		local holder = Instance.new("Folder")
		holder.Name = "TutorialGhost"
		holder.Parent = workspace
		folder = holder
		local glowing: { BasePart } = {}
		for _, item in model:GetDescendants() do
			if item:IsA("BasePart") and item:GetAttribute("Glow") then
				item.Color = COLOR
				table.insert(glowing, item)
			end
		end
		-- Silhouette pleine et contour clair : on le lit d'un coup d'œil, sur tous les sols.
		local outline = Instance.new("Highlight")
		outline.DepthMode = Enum.HighlightDepthMode.Occluded
		outline.FillColor = COLOR
		outline.OutlineColor = Color3.new(1, 1, 1)
		outline.Parent = model
		model.Parent = holder

		local clips: { [string]: AnimationTrack } = {}
		for _, name in { "Run", "Jump", "SaltoAvant", "Dash", "JumpOverCourt" } do
			local animation = Instance.new("Animation")
			animation.AnimationId = Animations.source(name, Config.Animations[name].Id)
			local ok, track = pcall(animator.LoadAnimation, animator, animation)
			if ok then
				track.Priority = Enum.AnimationPriority.Action4
				track.Looped = name == "Run"
				clips[name] = track
			end
		end

		local balls: { { part: BasePart, height: number, at: number } } = {}
		for _, ball in BALLS[action] do
			local part = Instance.new("Part")
			part.Shape = Enum.PartType.Ball
			part.Size = Vector3.one * Config.Balls.Radius * 2
			part.Material = Enum.Material.Neon
			part.Color = BALL_COLOR
			part.Anchored = true
			part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = false, false, false, false
			part.Transparency = 1
			part.Parent = holder
			table.insert(balls, { part = part :: BasePart, height = ball[1], at = ball[2] })
		end

		local home = CFrame.new()
		local last = math.huge
		local playing: string? = nil
		connection = RunService.RenderStepped:Connect(function()
			if not root:IsDescendantOf(workspace) then
				hide()
				return
			end
			local t = os.clock() % BEAT
			local center, radius = Ballistics.arena()
			if t < last then -- nouvelle démonstration : il se replace devant le joueur
				local look = workspace.CurrentCamera.CFrame.LookVector * Vector3.new(1, 0, 1)
				look = if look.Magnitude > 0.01 then look.Unit else Vector3.xAxis
				local right = Vector3.new(-look.Z, 0, look.X)
				local offset = (
					root.Position
					+ look * AHEAD
					- right * (if action == "Double" then WIDE else ASIDE)
					- center
				) * Vector3.new(1, 0, 1)
				if offset.Magnitude > radius - 14 then
					offset = offset.Unit * (radius - 14)
				end
				home = CFrame.lookAlong(center + offset + Vector3.new(0, 3, 0), look)
				if playing and clips[playing] then
					clips[playing]:Stop(0)
				end
				playing = nil
			end
			last = t

			local pose = gesture(t)
			local at = home * CFrame.new(pose.right, pose.up, -pose.ahead)
			if action == "Move" then -- de profil, du côté où il court
				at *= CFrame.Angles(0, if pose.back then math.pi / 2 else -math.pi / 2, 0)
			elseif action == "Dash" and t > PRESS then
				at *= CFrame.Angles(0, math.pi / 2, 0)
			end
			model:PivotTo(at)
			if pose.clip ~= playing then
				if playing and clips[playing] then
					clips[playing]:Stop(0.12)
				end
				playing = pose.clip
				if playing and clips[playing] then
					clips[playing]:Play(0.05)
				end
			end
			-- Il court sans fin, mais les autres gestes reviennent à leur départ en fondu.
			local seen = if action == "Move" then 1 else math.clamp(math.min(t, BEAT - t) / FADE, 0, 1)
			for _, part in glowing do
				part.Transparency = 1 + (GLOW - 1) * seen
			end
			outline.FillTransparency = 1 - 0.5 * seen
			outline.OutlineTransparency = 1 - 0.85 * seen
			for _, ball in balls do
				local ahead = (ball.at - t) * BALL_SPEED
				ball.part.CFrame = home * CFrame.new(0, ball.height - 3, -ahead)
				ball.part.Transparency = if math.abs(ahead) < 22 then 0.3 + 0.7 * (math.abs(ahead) / 22) ^ 3 else 1
			end
		end)
	end

	return { show = show, hide = hide, destroy = hide }
end

return TutorialGhost
