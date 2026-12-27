--!strict
-- Les autres joueurs deviennent translucides quand ils sont tout près de moi, ou entre la caméra et moi (#318) : on se
-- traverse (Systems/Collisions), et je vois toujours mon personnage et les balles. De loin, ils restent entiers, auras
-- comprises. Fondu progressif, sur mon écran seulement, tant que je suis en jeu.
-- La bulle de bouclier s'efface avec le joueur. Le contour du joker reste : on sait toujours où il est.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BonusFx = require(script.Parent.BonusFx)

local NearFade = { Place = "Match" } -- partie seulement (Shared/Bootstrap)

-- Réglages visuels (le graphiste peut les ajuster ici).
local NEAR = 5 -- studs : translucide au maximum en dessous
local FAR = 12 -- studs : entier au-delà
local LINE_NEAR, LINE_FAR = 2, 4.5 -- pareil, de part et d'autre de la ligne entre la caméra et moi
local MAX = 0.7 -- transparence du corps, tout près
-- Ses effets (aura, traînée, bulle) cachent le plus les balles : ils s'effacent plus tôt, et presque entièrement.
local EFFECTS_NEAR, EFFECTS_FAR = 9, 20
local EFFECTS_MAX = 31 / 32
local SPEED = 9 -- vitesse du fondu (environ 0,3 s)
local STEPS = 32 -- paliers de transparence : peu d'écritures, et des valeurs relues à l'identique
local RUNNING = { Starting = true, Intro = true, Wave = true, Pause = true } -- comme le HUD (Controllers/RoundView)

type Item = { effect: boolean, last: number } -- dernière valeur écrite
type Other = {
	character: Model,
	items: { [Instance]: Item },
	body: number, -- fondus en cours, 0 à 1
	effects: number,
	links: { RBXScriptConnection },
}

local me = Players.LocalPlayer
local others: { [Player]: Other } = {}

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function paint(other: Other)
	for instance, item in other.items do
		local target = instance :: any
		local wanted = math.round((if item.effect then other.effects * EFFECTS_MAX else other.body * MAX) * STEPS)
			/ STEPS
		local now = target.LocalTransparencyModifier
		-- Plus transparent que ce qu'on avait écrit : un autre effet s'en sert en ce moment, on le laisse.
		if now ~= wanted and (now < wanted or now == item.last) then
			target.LocalTransparencyModifier = wanted
		end
		item.last = wanted
	end
end

local function forget(player: Player)
	local other = others[player]
	if other then
		for _, link in other.links do
			link:Disconnect()
		end
		others[player] = nil
	end
end

local function track(player: Player, character: Model): Other
	local known = others[player]
	if known and known.character == character then
		return known
	end
	forget(player)
	local items: { [Instance]: Item } = {}
	local function add(item: Instance)
		if item:IsA("BasePart") or item:IsA("Decal") then
			local parent = item.Parent
			items[item] = { effect = parent ~= nil and parent.Name == "AuraObjects", last = 0 } -- Controllers/AuraFx
		elseif item:IsA("ParticleEmitter") or item:IsA("Trail") or item:IsA("Beam") then
			items[item] = { effect = true, last = 0 }
		end
	end
	for _, item in character:GetDescendants() do
		add(item)
	end
	local other: Other = {
		character = character,
		items = items,
		body = 0,
		effects = 0,
		links = {
			character.DescendantAdded:Connect(add), -- aura ou accessoire arrivé après coup
			character.DescendantRemoving:Connect(function(item)
				items[item] = nil
			end),
		},
	}
	others[player] = other
	return other
end

local function smooth(distance: number, near: number, far: number): number
	local x = math.clamp((far - distance) / (far - near), 0, 1)
	return x * x * (3 - 2 * x)
end

-- Fondus voulus (corps, effets), de 0 à 1 : tout près de moi, ou sur la ligne entre la caméra et moi.
local function closeness(at: Vector3, from: Vector3, camera: Vector3): (number, number)
	local line = camera - from
	local along = math.clamp((at - from):Dot(line) / math.max(line:Dot(line), 0.01), 0, 1)
	local aside = (at - from - line * along).Magnitude
	local distance, between = (at - from).Magnitude, smooth(aside, LINE_NEAR, LINE_FAR)
	return math.max(smooth(distance, NEAR, FAR), between),
		math.max(smooth(distance, EFFECTS_NEAR, EFFECTS_FAR), between)
end

local function approach(now: number, wanted: number, blend: number): number
	local new = now + (wanted - now) * blend
	return if wanted == 0 and new < 0.02 then 0 else new
end

-- Tout de suite, sans fondu : les scènes entre les vagues (trou noir, vampire) règlent elles-mêmes ce qu'on voit.
local function clear()
	for player, other in others do
		if other.effects > 0 then
			other.body, other.effects = 0, 0
			paint(other)
		end
		forget(player)
	end
end

local function active(): boolean
	return RUNNING[ReplicatedStorage:GetAttribute("Phase") :: any] == true and me:GetAttribute("Alive") == true
end

function NearFade.start()
	Players.PlayerRemoving:Connect(forget)
	local function check()
		if not active() then
			clear()
		end
	end
	ReplicatedStorage:GetAttributeChangedSignal("Phase"):Connect(check)
	me:GetAttributeChangedSignal("Alive"):Connect(check)

	RunService.PreRender:Connect(function(dt)
		local root = rootOf(me)
		local camera = workspace.CurrentCamera
		if not (root and camera and active()) then
			return
		end
		local blend = 1 - math.exp(-SPEED * dt)
		for _, player in Players:GetPlayers() do
			local at = if player ~= me then rootOf(player) else nil
			if not at then
				continue
			end
			local other = track(player, player.Character :: Model)
			local body, effects = closeness(at.Position, root.Position, camera.CFrame.Position)
			local before = other.effects -- les effets s'effacent toujours avant le corps
			other.body, other.effects = approach(other.body, body, blend), approach(other.effects, effects, blend)
			local bubble = BonusFx.bubble(player)
			if bubble and not other.items[bubble] then
				other.items[bubble] = { effect = true, last = 0 }
			end
			if other.effects > 0 or before > 0 then
				paint(other)
			end
		end
	end)
end

return NearFade
