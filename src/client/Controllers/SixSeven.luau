--!strict
-- Le vampire géant de l'Inferno lâche un « 6-7 » de temps en temps : ses avant-bras montent et descendent en
-- alternance, paumes vers le ciel, et ses boules de feu suivent ses mains (issue #73).
-- Workspace.Arena.Decor (posé par blender/inferno.luau) : Inferno_VampireArmL / ArmR, pièces ancrées avec leur pivot
-- Elbow en Attachment, et au-dessus de chaque main une boule qui contient un Fire.
-- Côté client seulement, rien à valider. Heure du serveur : tous les joueurs voient le geste en même temps.
-- Pour la fin de l'Inferno (Controllers/Mogged) : hold() arrête le geste et rend les bras au repos, pose() les bouge,
-- release() reprend le geste normal.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local EVERY = 20 -- secondes entre deux débuts de geste
local BEAT = 1.2 -- secondes pour un aller-retour (« six » puis « seven »)
local TIMES = 3 -- allers-retours par geste
-- Au repos la main gauche est en haut (+37°) et la droite en bas (-14°) : à 40° elles échangent leur place.
-- Au-delà, la paume levée bascule et cache sa boule de feu.
local SWING = math.rad(40)
-- Pendant la découverte de l'arène, le geste commence à ce temps de la fin : l'écran noir est levé, et il finit avant
-- que la caméra quitte le vampire (Controllers/Cinematic).
local REVEAL = 6.2
local PALM_REACH = 30 -- la boule de feu est à moins de 30 studs du milieu de l'avant-bras (21 au plus)

export type Arm = { part: BasePart, base: CFrame, elbow: Vector3, axis: Vector3, fire: BasePart, fireBase: Vector3 }

local SixSeven = { Place = "Match" }

local arms: { Arm } = {} -- bras en plein geste
local held = false

-- Un avant-bras dans sa pose de repos. `lift` : 1 s'il monte pendant le geste, -1 s'il descend.
local function findArm(decor: Instance, name: string, lift: number): Arm?
	local part = decor:FindFirstChild(name)
	local elbow = part and part:FindFirstChild("Elbow")
	if not (part and part:IsA("BasePart") and elbow and elbow:IsA("Attachment")) then
		return nil
	end
	local pivot = elbow.WorldPosition
	for _, p in decor:GetChildren() do
		if
			p:IsA("BasePart")
			and p:FindFirstChildOfClass("Fire")
			and (p.Position - part.Position).Magnitude < PALM_REACH
		then
			return {
				part = part,
				base = part.CFrame,
				elbow = pivot,
				axis = (part.Position - pivot):Cross(Vector3.yAxis).Unit * lift, -- axe horizontal du coude
				fire = p,
				fireBase = p.Position,
			}
		end
	end
	return nil -- boule pas encore chargée (streaming) : pas de geste sans elle
end

local function find(): { Arm }
	local arena = workspace:FindFirstChild("Arena")
	local decor = arena and arena:FindFirstChild("Decor")
	local left = decor and findArm(decor, "Inferno_VampireArmL", -1)
	local right = decor and findArm(decor, "Inferno_VampireArmR", 1)
	return if left and right then { left, right } else {}
end

-- `offset` : déplacement du vampire entier, depuis sa place normale.
function SixSeven.pose(list: { Arm }, angle: number, offset: CFrame?)
	for _, arm in list do
		local turn = (offset or CFrame.identity)
			* CFrame.new(arm.elbow)
			* CFrame.fromAxisAngle(arm.axis, angle)
			* CFrame.new(-arm.elbow)
		arm.part.CFrame = turn * arm.base
		arm.fire.Position = turn * arm.fireBase -- Position seule : la flamme reste droite
	end
end

-- Secondes depuis le début du geste (négatif : pas encore commencé).
local function elapsed(): number
	local now = workspace:GetServerTimeNow()
	local endsAt = ReplicatedStorage:GetAttribute("EndsAt")
	if ReplicatedStorage:GetAttribute("Phase") == "Reveal" and typeof(endsAt) == "number" then
		return REVEAL - (endsAt - now)
	end
	return now % EVERY
end

function SixSeven.hold(): { Arm }
	held = true
	SixSeven.pose(arms, 0)
	arms = {}
	return find()
end

function SixSeven.release()
	held = false
end

function SixSeven.start()
	RunService.Heartbeat:Connect(function()
		if held then
			return
		end
		local t = elapsed()
		local now = t >= 0 and t < BEAT * TIMES
		if now and #arms == 0 and t % BEAT < 0.15 then
			-- Vide ailleurs que dans l'Inferno : rien ne bouge. Vampire pas encore chargé : il commence à l'aller-retour
			-- suivant (au début d'un aller-retour les bras sont au repos : pas de saut).
			arms = find()
		end
		if now then
			SixSeven.pose(arms, SWING * (1 - math.cos(t / BEAT * math.pi * 2)) / 2) -- part de la pose de repos et y revient
		elseif #arms > 0 then
			SixSeven.pose(arms, 0) -- pose de repos exacte, pour que find() reparte toujours d'elle
			arms = {}
		end
	end)
end

return SixSeven
