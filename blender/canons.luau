-- Canons faits dans Blender (blender/canon.py), un style par arène. À coller dans la barre de commande de Studio
-- (View › Command Bar), dans la copie de l'arène, après File › Import 3D de blender/canon.fbx sans rien changer aux
-- options. Mettre THEME ci-dessous, coller tout le script, Entrée. Relançable. S'il manque quelque chose, il s'arrête
-- avec un message avant de toucher aux anciens canons.
-- Remplace les canons de Arena.Cannons par COUNT canons neufs (Base, Barrel, Light du thème) : chaque Muzzle garde la
-- hauteur et la distance au centre des anciens, les balles partent donc d'aussi loin. Le canon est placé à partir
-- du Muzzle (bouche à 3,6 studs devant le centre du socle).
-- Nombre de canons par arène (ordre des arènes : Sport, Forêt, Néon, Gladiateur, Inferno) : le script en pose
-- autant, répartis à égale distance sur le cercle des anciens, et l'écrit dans l'attribut CannonCount de l'arène.
local THEME = "Inferno" -- "Sport", "Forest", "Neon", "Gladiator" ou "Inferno"
local COUNT = { Sport = 4, Forest = 6, Neon = 7, Gladiator = 8, Inferno = 10 }

-- Couleur et matière de Base et Barrel ; Light reste éteinte (gris) hors avertissement.
local STYLE = {
	Sport = { Base = { "2B2D33", Enum.Material.Metal }, Barrel = { "F2F2F2", Enum.Material.SmoothPlastic } },
	Forest = { Base = { "5A3D2B", Enum.Material.Wood }, Barrel = { "8B5A2B", Enum.Material.Wood } },
	Neon = { Base = { "1A1E2A", Enum.Material.Metal }, Barrel = { "2A3042", Enum.Material.Metal } },
	Gladiator = { Base = { "5A3D2B", Enum.Material.WoodPlanks }, Barrel = { "A8742F", Enum.Material.Metal } },
	Inferno = { Base = { "201A1A", Enum.Material.Basalt }, Barrel = { "2E2626", Enum.Material.CorrodedMetal } },
}
local LIGHT_OFF = "3C3C3C"

local ServerStorage = game:GetService("ServerStorage")
local arena = workspace.Arena
local floor = arena.Floor
local center = floor.Position
local top = center.Y + math.min(floor.Size.X, floor.Size.Y, floor.Size.Z) / 2

-- L'attribut Theme sert à ranger l'arène pendant la partie : deux arènes du même thème, et l'une est détruite.
assert(COUNT[THEME], "THEME inconnu : " .. tostring(THEME))
local current = arena:GetAttribute("Theme")
assert(current == nil or current == THEME, `Cette arène est « {current} », pas « {THEME} » : corriger THEME`)

-- Centre de la boîte et largeur (X) de chaque maillage dans Blender : écrit par canon.py, ne pas modifier à la main.
local MEASURES = {
	-- DEBUT MESURES
	Forest_CannonBarrel = { Vector3.new(0.141, 1.191, 3.32), 4.665 },
	Forest_CannonBase = { Vector3.new(-0.012, 1.251, 2.014), 5.546 },
	Forest_CannonLight = { Vector3.new(0.0, 3.4, 3.0), 4.527 },
	Gladiator_CannonBarrel = { Vector3.new(0.0, 1.15, 3.0), 4.0 },
	Gladiator_CannonBase = { Vector3.new(0.0, 1.2, 2.817), 5.9 },
	Gladiator_CannonLight = { Vector3.new(0.0, 3.4, 3.0), 4.428 },
	Inferno_CannonBarrel = { Vector3.new(0.0, 1.15, 3.155), 4.936 },
	Inferno_CannonBase = { Vector3.new(0.001, 1.295, 0.65), 3.809 },
	Inferno_CannonLight = { Vector3.new(0.0, 3.4, 3.0), 4.527 },
	Neon_CannonBarrel = { Vector3.new(0.0, 1.15, 3.0), 4.8 },
	Neon_CannonBase = { Vector3.new(0.0, 1.3, 0.225), 4.015 },
	Neon_CannonLight = { Vector3.new(0.0, 2.09, 3.0), 4.459 },
	Sport_CannonBarrel = { Vector3.new(0.0, 1.15, 3.575), 4.1 },
	Sport_CannonBase = { Vector3.new(0.0, 1.251, 2.04), 5.02 },
	Sport_CannonLight = { Vector3.new(0.0, 3.4, 3.0), 4.328 },
	-- FIN MESURES
}

-- Maillages importés : rangés une fois pour toutes dans ServerStorage.CannonSources.
local sources = ServerStorage:FindFirstChild("CannonSources") or Instance.new("Folder")
sources.Name = "CannonSources"
sources.Parent = ServerStorage
for _, d in workspace:GetDescendants() do
	if d:IsA("MeshPart") and d.Name:match("^%a+_Cannon%a+$") and not d:IsDescendantOf(arena) then
		local old = sources:FindFirstChild(d.Name)
		if old then
			old:Destroy()
		end
		local model = d.Parent
		d.Parent = sources
		if model ~= workspace and model:IsA("Model") and #model:GetDescendants() == 0 then
			model:Destroy()
		end
	end
end

-- Tout vérifier avant de détruire les anciens canons.
for _, name in { "Base", "Barrel", "Light" } do
	local srcName = THEME .. "_Cannon" .. name
	assert(sources:FindFirstChild(srcName), `Manque {srcName} : importer blender/canon.fbx d'abord`)
end
local template = arena.Cannons:FindFirstChild("Cannon1") or arena.Cannons:FindFirstChildWhichIsA("Model")
local oldMuzzle = template and template:FindFirstChild("Muzzle")
assert(oldMuzzle, "Aucun canon avec un Muzzle dans Arena.Cannons")

-- Autant de canons que COUNT, à égale distance, à partir de l'angle du premier canon (Cannon1, côté +X).
local tm = oldMuzzle:Clone()
local offset = tm.Position - center
local radius = Vector3.new(offset.X, 0, offset.Z).Magnitude
local start = math.atan2(offset.Z, offset.X)
local count = COUNT[THEME]
arena.Cannons:ClearAllChildren()
for i = 1, count do
	local a = start + (i - 1) * 2 * math.pi / count
	local outward = Vector3.new(math.cos(a), 0, math.sin(a))
	local cannon = Instance.new("Model")
	cannon.Name = "Cannon" .. i
	local muzzle = tm:Clone()
	local pos = Vector3.new(center.X, tm.Position.Y, center.Z) + outward * radius
	muzzle.CFrame = CFrame.lookAt(pos, pos - outward)
	muzzle.Parent = cannon
	-- Sol sous le centre du socle, 3,6 studs derrière la bouche, -Z vers le centre de l'arène.
	local foot = Vector3.new(center.X, top, center.Z) + outward * (radius + 3.6)
	local frame = CFrame.lookAt(foot, foot - outward)
	for _, name in { "Base", "Barrel", "Light" } do
		local srcName = THEME .. "_Cannon" .. name
		local c, width = table.unpack(MEASURES[srcName])
		local p = sources[srcName]:Clone()
		p:ClearAllChildren()
		p.Name = name
		p.Size = p.MeshSize * (width / p.MeshSize.X)
		p.CFrame = frame * CFrame.new(c.X, c.Z, -c.Y) * CFrame.Angles(0, math.pi, 0)
		if name == "Light" then
			p.Color, p.Material = Color3.fromHex(LIGHT_OFF), Enum.Material.Neon
			p.CastShadow = false
		else
			p.Color, p.Material = Color3.fromHex(STYLE[THEME][name][1]), STYLE[THEME][name][2]
		end
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.CollisionFidelity = Enum.CollisionFidelity.Box
		p.Parent = cannon
		if name == "Base" then
			cannon.PrimaryPart = p
		end
	end
	cannon.Parent = arena.Cannons
end
arena:SetAttribute("CannonCount", count)
arena:SetAttribute("Theme", THEME)
print("Canons refaits :", count)
