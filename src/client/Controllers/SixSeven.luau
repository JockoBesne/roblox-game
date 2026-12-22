--!strict
-- Le vampire géant de l'Inferno lâche un « 6-7 » de temps en temps : ses avant-bras montent et descendent en
-- alternance, paumes vers le ciel, et ses boules de feu suivent ses mains (issue #73).
-- Workspace.Arena.Decor (posé par blender/inferno.luau) : Inferno_VampireArmL / ArmR, pièces ancrées avec leur pivot
-- Elbow en Attachment, et au-dessus de chaque main une boule qui contient un Fire.
-- Côté client seulement, rien à valider. Heure du serveur : tous les joueurs voient le geste en même temps.

local RunService = game:GetService("RunService")

local EVERY = 20 -- secondes entre deux débuts de geste
local BEAT = 1.2 -- secondes pour un aller-retour (« six » puis « seven »)
local TIMES = 3 -- allers-retours par geste
-- Au repos la main gauche est en haut (+37°) et la droite en bas (-14°) : à 40° elles échangent leur place.
-- Au-delà, la paume levée bascule et cache sa boule de feu.
local SWING = math.rad(40)
local PALM_REACH = 30 -- la boule de feu est à moins de 30 studs du milieu de l'avant-bras (21 au plus)

type Arm = { part: BasePart, base: CFrame, elbow: Vector3, axis: Vector3, fire: BasePart?, fireBase: Vector3 }

local SixSeven = { Place = "Match" }

-- Un avant-bras dans sa pose de repos. `lift` : 1 s'il monte pendant le geste, -1 s'il descend.
local function findArm(decor: Instance, name: string, lift: number): Arm?
	local part = decor:FindFirstChild(name)
	local elbow = part and part:FindFirstChild("Elbow")
	if not (part and part:IsA("BasePart") and elbow and elbow:IsA("Attachment")) then
		return nil
	end
	local pivot = elbow.WorldPosition
	local arm: Arm = {
		part = part,
		base = part.CFrame,
		elbow = pivot,
		axis = (part.Position - pivot):Cross(Vector3.yAxis).Unit * lift, -- axe horizontal du coude
		fire = nil,
		fireBase = Vector3.zero,
	}
	for _, p in decor:GetChildren() do
		if
			p:IsA("BasePart")
			and p:FindFirstChildOfClass("Fire")
			and (p.Position - part.Position).Magnitude < PALM_REACH
		then
			arm.fire, arm.fireBase = p, p.Position
			break
		end
	end
	return arm
end

local function find(): { Arm }
	local arena = workspace:FindFirstChild("Arena")
	local decor = arena and arena:FindFirstChild("Decor")
	local left = decor and findArm(decor, "Inferno_VampireArmL", -1)
	local right = decor and findArm(decor, "Inferno_VampireArmR", 1)
	return if left and right then { left, right } else {}
end

local function pose(arms: { Arm }, angle: number)
	for _, arm in arms do
		local turn = CFrame.new(arm.elbow) * CFrame.fromAxisAngle(arm.axis, angle) * CFrame.new(-arm.elbow)
		arm.part.CFrame = turn * arm.base
		if arm.fire then
			arm.fire.Position = turn * arm.fireBase -- Position seule : la flamme reste droite
		end
	end
end

function SixSeven.start()
	local arms: { Arm } = {}
	local playing = false
	RunService.Heartbeat:Connect(function()
		local t = workspace:GetServerTimeNow() % EVERY
		local now = t < BEAT * TIMES
		if now and not playing then
			arms = find() -- vide ailleurs que dans l'Inferno : rien ne bouge
		end
		if now then
			pose(arms, SWING * (1 - math.cos(t / BEAT * math.pi * 2)) / 2) -- part de la pose de repos et y revient
		elseif playing then
			pose(arms, 0) -- pose de repos exacte, pour que find() reparte toujours d'elle
			arms = {}
		end
		playing = now
	end)
end

return SixSeven
