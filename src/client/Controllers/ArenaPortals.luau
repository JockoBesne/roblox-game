--!strict
-- Hub : les portails du décor. L'intérieur est dessiné par Controllers/PortalWindow, posé ici au milieu de chaque arche.
-- - Workspace.Hub.ArenaPortals.<Thème>, dans l'ordre de Config.Arena.Order : fermé, ou ouvert si l'arène a été atteinte
--   (attribut BestArena, écrit par Systems/PlayerData ; la 1re est toujours ouverte). Chaque portail s'ouvre sous les yeux
--   du joueur, l'un après l'autre, une fois le récap fermé. L'Inferno perd alors ses chaînes (enfant « Chains »).
-- - Workspace.Hub.PlayNow : le grand vortex violet.
-- Place : la pièce « Glow » (« Veil » pour PLAY NOW) de la carte. Un portail absent est ignoré.

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Arenas = require(script.Parent.Arenas)
local Config = require(ReplicatedStorage.Shared.Config)
local PortalWindow = require(script.Parent.PortalWindow)
local XPBar = require(script.Parent.XPBar)

local ArenaPortals = { Place = "Hub" } -- hub seulement (Shared/Bootstrap)

local SEEN = 125 -- studs : un portail s'ouvre s'il est à l'écran et plus près que ça
local GAP = 0.55 -- s entre deux ouvertures
local VIOLET = Color3.fromHex("8b4dff")

-- Ouverture de chaque arche (largeur, hauteur en studs) : les bords passent derrière les montants.
local SIZES: { [string]: Vector2 } = {
	Sport = Vector2.new(6.4, 9.3),
	Forest = Vector2.new(7.2, 9.8),
	Neon = Vector2.new(6.4, 9.3),
	Gladiator = Vector2.new(6.4, 9.3),
	Inferno = Vector2.new(7, 9.4),
}
local SPRITES: { [string]: { { number } } } = {
	Sport = { XPBar.STAR },
	Forest = { XPBar.LEAF },
	Neon = { XPBar.BOLT, XPBar.DIAMOND },
	Gladiator = { XPBar.STAR, XPBar.LEAF },
	Inferno = { XPBar.EMBER },
}

local function breakChains(portal: Instance)
	local chains = portal:FindFirstChild("Chains")
	if not chains then
		return
	end
	for _, d in chains:GetDescendants() do
		if d:IsA("BasePart") then
			local info = TweenInfo.new(0.6, Enum.EasingStyle.Back, Enum.EasingDirection.In)
			TweenService:Create(d, info, { CFrame = d.CFrame - Vector3.new(0, 5, 0), Transparency = 1 }):Play()
		end
	end
end

local function visible(window: PortalWindow.Window): boolean
	local camera = Workspace.CurrentCamera
	local at = window.part.Position
	local _, onScreen = camera:WorldToViewportPoint(at)
	local ahead = window.part.CFrame:PointToObjectSpace(camera.CFrame.Position).Z < 0 -- pas derrière l'arche
	return onScreen and ahead and (at - camera.CFrame.Position).Magnitude < SEEN
end

-- Dessins chargés d'avance : l'ouverture ne montre jamais un trou.
local function preload()
	local holder = Instance.new("Folder")
	local list: { any } = { PortalWindow.SHEET }
	for i in Config.Arena.Order do
		table.insert(list, Arenas.image(holder, i))
	end
	ContentProvider:PreloadAsync(list)
	holder:Destroy()
end

function ArenaPortals.start()
	local hub = Workspace:WaitForChild("Hub", 30)
	if not hub then
		return -- carte du hub absente (copie locale incomplète)
	end
	local lite = UserInputService.TouchEnabled -- téléphone : moitié moins de particules
	local count = if lite then 6 else 12
	local folder = Instance.new("Folder")
	folder.Name = "PortalWindows"
	folder.Parent = Workspace
	local windows: { PortalWindow.Window } = {}
	local waiting: { { i: number, portal: Instance, window: PortalWindow.Window } } = {}

	task.spawn(function()
		local playNow = hub:WaitForChild("PlayNow", 30)
		local veil = playNow and playNow:WaitForChild("Veil", 30) :: BasePart?
		if not veil then
			return
		end
		veil.Transparency = 1
		for _, d in veil:GetChildren() do
			if d:IsA("ParticleEmitter") or d:IsA("Light") then
				(d :: any).Enabled = false
			end
		end
		-- Au milieu de l'arche, visible des deux côtés
		local foot = veil.CFrame * CFrame.new(0, -veil.Size.Y / 2, 0)
		local window = PortalWindow.new(folder, foot, veil.Size.X, veil.Size.Y, VIOLET, true)
		local look = { sprites = { XPBar.STAR }, count = count * 2, sparks = if lite then 5 else 10 }
		PortalWindow.open(window, look, false)
		table.insert(windows, window)
	end)

	task.spawn(function()
		local portals = hub:WaitForChild("ArenaPortals", 30)
		if not portals then
			return
		end
		for i, theme in Config.Arena.Order do
			local portal = portals:WaitForChild(theme, 10)
			local glow = portal and portal:WaitForChild("Glow", 10) :: BasePart?
			if portal and glow then
				-- Un peu devant la pièce du décor, qui reste le dos du portail
				local foot = glow.CFrame * CFrame.new(0, -glow.Size.Y / 2, -glow.Size.Z / 2 - 0.05)
				local window = PortalWindow.new(folder, foot, SIZES[theme].X, SIZES[theme].Y, Arenas.color(i))
				PortalWindow.lock(window)
				table.insert(windows, window)
				table.insert(waiting, { i = i, portal = portal, window = window })
			end
		end
	end)

	RunService.RenderStepped:Connect(function()
		local camera = Workspace.CurrentCamera
		for _, window in windows do
			PortalWindow.update(window, camera)
		end
	end)

	local ready = false
	task.delay(5, function()
		ready = true -- réseau lent : on ouvre quand même
	end)
	task.spawn(function()
		preload()
		ready = true
	end)
	local player = Players.LocalPlayer
	local gui = player:WaitForChild("PlayerGui")
	while true do
		task.wait(GAP)
		if not ready or player:GetAttribute("BestArena") == nil or gui:FindFirstChild("HubRecap") then
			continue -- sauvegarde pas encore là (le récap arrive avec elle), ou récap devant le décor
		end
		for n, entry in waiting do
			if Arenas.reached(entry.i) and visible(entry.window) then
				table.remove(waiting, n)
				breakChains(entry.portal)
				local theme = Config.Arena.Order[entry.i]
				PortalWindow.open(entry.window, {
					art = function(parent: Instance)
						return Arenas.image(parent, entry.i)
					end,
					sprites = SPRITES[theme],
					falls = theme == "Forest",
					count = count,
					sparks = if lite then 2 else 4,
				}, true)
				break
			end
		end
	end
end

return ArenaPortals
