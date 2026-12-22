-- À coller dans la barre de commande de Studio (View › Command Bar), après File › Import 3D de blender/balles.fbx
-- (normale, roulante) ou de blender/balles-speciales.fbx (rapide, grosse, rebond : #247).
-- Range les balles importées dans Workspace.ArenasExport.<Theme>, avec les réglages du contrat (#25, #26, #247) et leurs
-- effets. L'œil d'Inferno (make) n'a pas de maillage : il est construit ici. Ce qui n'a pas été importé (autres balles, BallBurst) est copié de ReplicatedStorage.Assets.Arenas.<Theme>.
-- Ensuite : clic droit sur chaque dossier <Theme> › Save to File › assets/Arenas/<Theme>.rbxm.
-- Couleurs : les mêmes que BALLS dans blender/balles.py. Les 2e et 3e couleurs (<Theme>_Ball<Kind>_Trim, noire sauf si
-- LOOK donne trim, et _Accent) deviennent les enfants « Trim » et « Accent » de la balle, soudés : ils la suivent parce
-- que Balls.luau la déplace par CFrame.
-- Relançable après un nouvel import : il remplace les balles déjà rangées.
local SIZES = { Fast = 2, Big = 4 } -- Config.Balls.Kinds (rayon x 2) ; les autres : 3 studs
local GLOW = "rbxasset://textures/particles/explosion01_implosion_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local STAR = "rbxasset://textures/particles/sparkles_main.dds"
local FIRE = "rbxasset://textures/particles/fire_main.dds"
local SQUARE = "rbxasset://textures/particles/SquareParticle.png"
local M = Enum.Material

local function seq(...)
	local points = {}
	for i, v in { ... } do
		points[i] = NumberSequenceKeypoint.new(v[1], v[2])
	end
	return NumberSequence.new(points)
end
local function colors(...)
	local points = {}
	for i, v in { ... } do
		points[i] = ColorSequenceKeypoint.new(v[1], Color3.fromHex(v[2]))
	end
	return ColorSequence.new(points)
end

-- Traînée : ruban vertical (la balle ne tourne pas en vol), texture douce étirée. half : demi-largeur, 0,9 sinon.
local function trail(ball, from, to, life, glow, half)
	local up = ball.CFrame:VectorToObjectSpace(Vector3.yAxis) * (half or 0.9)
	local top, bottom = Instance.new("Attachment"), Instance.new("Attachment")
	top.Name, top.Position, top.Parent = "TrailTop", up, ball
	bottom.Name, bottom.Position, bottom.Parent = "TrailBottom", -up, ball
	local t = Instance.new("Trail")
	t.Attachment0, t.Attachment1 = top, bottom
	t.FaceCamera = true
	t.Lifetime = life
	t.Color = colors({ 0, from }, { 1, to })
	t.Transparency = seq({ 0, 0.35 }, { 1, 1 })
	t.WidthScale = seq({ 0, 1 }, { 1, 0 })
	t.Texture, t.TextureMode = GLOW, Enum.TextureMode.Stretch
	t.LightEmission, t.LightInfluence = glow, 1 - glow
	t.Brightness = if glow > 0 then 2 else 1
	t.Parent = ball
end

-- Particules émises depuis la surface de la balle (ParticleEmitter posé directement sur la pièce).
local function emitter(ball, name, props)
	local e = Instance.new("ParticleEmitter")
	e.Name = name
	e.Shape, e.ShapeStyle = Enum.ParticleEmitterShape.Sphere, Enum.ParticleEmitterShapeStyle.Surface
	e.Rotation = NumberRange.new(0, 360)
	for k, v in props do
		e[k] = v
	end
	e.Parent = ball
end

local function dust(ball, hex) -- poussière des roulantes : terne, éclairée par la scène, derrière la balle
	emitter(ball, "Dust", {
		Texture = SMOKE,
		Color = colors({ 0, hex }, { 1, hex }),
		Size = seq({ 0, 0.8 }, { 1, 2.2 }),
		Transparency = seq({ 0, 0.55 }, { 1, 1 }),
		Lifetime = NumberRange.new(0.5, 0.8),
		Rate = 10,
		Speed = NumberRange.new(0.5, 1.5),
		Drag = 3,
		Acceleration = Vector3.new(0, 1, 0),
		RotSpeed = NumberRange.new(-30, 30),
		LightEmission = 0,
		LightInfluence = 1,
		ZOffset = -1,
	})
end

-- Morceaux mats lâchés derrière la balle (feuilles, pétales, éclats…) : ils ralentissent, tournoient et retombent.
local function bits(ball, name, props)
	local all = {
		Texture = SQUARE,
		Transparency = seq({ 0, 0 }, { 0.7, 0 }, { 1, 1 }),
		Lifetime = NumberRange.new(0.6, 1),
		Rate = 16,
		Speed = NumberRange.new(1, 3),
		Drag = 2,
		Acceleration = Vector3.new(0, -5, 0),
		RotSpeed = NumberRange.new(-220, 220),
		LightEmission = 0,
		LightInfluence = 1,
	}
	for k, v in props do
		all[k] = v
	end
	emitter(ball, name, all)
end

-- Flammes derrière la balle : du clair au sombre, elles montent en rétrécissant, plus quelques braises.
local function flames(ball, hot, mid, dark)
	emitter(ball, "Flames", {
		Texture = FIRE,
		Color = colors({ 0, hot }, { 0.35, mid }, { 1, dark }),
		Size = seq({ 0, 2.8 }, { 0.3, 3.2 }, { 1, 0.8 }),
		Transparency = seq({ 0, 0.1 }, { 0.5, 0.3 }, { 1, 1 }),
		Lifetime = NumberRange.new(0.3, 0.5),
		Rate = 45,
		Speed = NumberRange.new(0, 1.5),
		Drag = 2,
		Acceleration = Vector3.new(0, 7, 0),
		RotSpeed = NumberRange.new(-120, 120),
		LightEmission = 0.7,
		LightInfluence = 0,
		Brightness = 2,
		ZOffset = -1,
	})
	emitter(ball, "Embers", {
		Texture = GLOW,
		Color = colors({ 0, hot }, { 0.5, mid }, { 1, dark }),
		Size = seq({ 0, 0.4 }, { 1, 0 }),
		Lifetime = NumberRange.new(0.4, 0.7),
		Rate = 12,
		Speed = NumberRange.new(1, 3),
		Drag = 2,
		Acceleration = Vector3.new(0, 5, 0),
		LightEmission = 1,
		LightInfluence = 0,
		Brightness = 2,
	})
end

local LOOK = {
	Sport = {
		Normal = { "F4F4F0", M.SmoothPlastic, fx = function(b)
			trail(b, "FFFFFF", "F4F4F0", 0.2, 0)
		end },
		Rolling = { "FF7A1A", M.SmoothPlastic, fx = function(b)
			dust(b, "D8D2C4")
		end },
	},
	Forest = {
		-- Bourgeon : fleurs (l'étoile de Roblox, mate) et pétales. Bogue : feuilles d'automne.
		Normal = { "FF3FB0", M.SmoothPlastic, trim = { "B0166C", M.SmoothPlastic }, fx = function(b)
			trail(b, "FF8AD0", "FF3FB0", 0.2, 0)
			bits(b, "Flowers", {
				Texture = STAR,
				Color = colors({ 0, "FFF0F8" }, { 1, "FF9AD6" }),
				Size = seq({ 0, 1.3 }, { 1, 1 }),
				Rate = 12,
				Acceleration = Vector3.new(0, -3, 0),
			})
			bits(b, "Petals", {
				Color = colors({ 0, "FF8AD0" }, { 1, "D93A96" }),
				Size = seq({ 0, 0.4 }, { 1, 0.3 }),
				Squash = seq({ 0, 0.5 }, { 1, 0.5 }),
				Acceleration = Vector3.new(0, -3, 0),
			})
		end },
		Rolling = { "FFA51F", M.SmoothPlastic, fx = function(b)
			for name, hex in { LeavesGreen = "5E8C3A", LeavesGold = "C98A2B" } do
				bits(b, name, {
					Color = colors({ 0, hex }, { 1, hex }),
					Size = seq({ 0, 0.55 }, { 1, 0.45 }),
					Squash = seq({ 0, 0.6 }, { 1, 0.6 }),
					Rate = 12,
					Speed = NumberRange.new(2, 5),
				})
			end
		end },
		-- Rapides : traînée deux fois plus longue que celle de la normale, c'est elle qui dit « vite ».
		-- Guêpe. warning : bleu pâle des ailes, son jaune ressemblerait trop à l'orange de la roulante sur le canon.
		Fast = { "FFC61A", M.SmoothPlastic, accent = { "EAF6FF", M.SmoothPlastic }, warning = "BFE4FF", fx = function(b)
			trail(b, "FFE27A", "FFC61A", 0.35, 0)
		end },
	},
	Neon = {
		-- Cœur éclairé (le Neon n'a pas d'ombre : la balle paraissait plate), anneaux lumineux d'un bleu assez sombre :
		-- plus clair, le Bloom de l'arène les fait baver.
		Normal = { "FFD21F", M.SmoothPlastic, trim = { "1E8FB0", M.Neon }, fx = function(b)
			trail(b, "FFE98A", "FFD21F", 0.3, 1)
			bits(b, "Pixels", { -- petits carrés bien droits qui s'éteignent sur place
				Color = colors({ 0, "FFE98A" }, { 0.4, "4DF2FF" }, { 1, "1A6CFF" }),
				Size = seq({ 0, 0.35 }, { 1, 0.1 }),
				Rotation = NumberRange.new(0),
				RotSpeed = NumberRange.new(0),
				Lifetime = NumberRange.new(0.4, 0.7),
				Speed = NumberRange.new(0.5, 1.5),
				Acceleration = Vector3.zero,
				LightEmission = 0.5,
				LightInfluence = 0,
			})
		end },
		Rolling = { "FF3B7A", M.SmoothPlastic, reflect = 0.3, trim = { "240814", M.SmoothPlastic }, fx = function(b)
			emitter(b, "Glints", {
				Texture = STAR,
				Color = colors({ 0, "FFFFFF" }, { 1, "FF8AB0" }),
				Size = seq({ 0, 0 }, { 0.3, 1.2 }, { 1, 0 }),
				Lifetime = NumberRange.new(0.15, 0.3),
				Rate = 12,
				Speed = NumberRange.new(0, 0),
				LockedToPart = true,
				LightEmission = 1,
				Brightness = 3,
				ZOffset = 0.5,
			})
			for name, hex in { ConfettiPink = "FF3B7A", ConfettiViolet = "8A4DFF", ConfettiCyan = "3FD0E0" } do
				bits(b, name, {
					Color = colors({ 0, hex }, { 1, hex }),
					Size = seq({ 0, 0.3 }, { 1, 0.3 }),
					Rate = 7,
					Speed = NumberRange.new(2, 5),
					LightInfluence = 0,
				})
			end
		end },
		-- Pixel : sème des carrés bien droits, de plus en plus petits.
		Fast = { "FF8A14", M.SmoothPlastic, trim = { "FFD9A0", M.SmoothPlastic }, accent = { "C2540A", M.SmoothPlastic },
			fx = function(b)
				trail(b, "FFB45A", "FF8A14", 0.3, 0.6, 0.6)
				bits(b, "Pixels", {
					Color = colors({ 0, "FFD9A0" }, { 0.3, "FF8A14" }, { 1, "C2540A" }),
					Size = seq({ 0, 0.45 }, { 1, 0.1 }),
					Rotation = NumberRange.new(0),
					RotSpeed = NumberRange.new(0),
					Lifetime = NumberRange.new(0.3, 0.5),
					Rate = 30,
					Speed = NumberRange.new(0.5, 1.5),
					Acceleration = Vector3.zero,
					LightEmission = 0.3,
					LightInfluence = 0,
				})
			end },
		-- Caisson de basse : halo violet qui bat, comme une membrane.
		Big = { "B45CFF", M.SmoothPlastic, trim = { "1A1030", M.SmoothPlastic }, accent = { "FFFFFF", M.SmoothPlastic },
			fx = function(b)
				emitter(b, "Bass", {
					Texture = GLOW,
					Color = colors({ 0, "D9A8FF" }, { 1, "8A2BE2" }),
					Size = seq({ 0, 4 }, { 1, 7 }),
					Transparency = seq({ 0, 0.6 }, { 1, 1 }),
					Lifetime = NumberRange.new(0.45),
					Rate = 4,
					Speed = NumberRange.new(0),
					LockedToPart = true,
					LightEmission = 1,
					LightInfluence = 0,
					ZOffset = -2,
				})
			end },
	},
	Gladiator = {
		-- warning : couleur du canon avant le tir (attribut WarningColor), la balle étant trop sombre pour l'allumer.
		Normal = { "383E42", M.Metal, warning = "A3A8B0", fx = function(b)
			trail(b, "E4E8EE", "A3A8B0", 0.15, 0)
			emitter(b, "MetalSparks", { -- étincelles de métal : traits fins dans le sens de leur chute
				Texture = GLOW,
				Color = colors({ 0, "FFE0A0" }, { 0.5, "FF9A2E" }, { 1, "A33A0A" }),
				Size = seq({ 0, 0.5 }, { 1, 0.1 }),
				Squash = seq({ 0, 1.5 }, { 1, 1.5 }),
				Orientation = Enum.ParticleOrientation.VelocityParallel,
				Rotation = NumberRange.new(0),
				Lifetime = NumberRange.new(0.3, 0.5),
				Rate = 18,
				Speed = NumberRange.new(4, 8),
				Acceleration = Vector3.new(0, -25, 0),
				LightEmission = 0.8,
				LightInfluence = 0,
				Brightness = 2,
			})
		end },
		Rolling = { "C8C1B4", M.Marble, warning = "F0EDE6", fx = function(b)
			dust(b, "D9C08A")
			bits(b, "Stones", {
				Color = colors({ 0, "C8B48A" }, { 1, "8C7A5A" }),
				Size = seq({ 0, 0.3 }, { 1, 0.3 }),
				Rate = 12,
				Lifetime = NumberRange.new(0.4, 0.6),
				Speed = NumberRange.new(4, 7),
				Acceleration = Vector3.new(0, -30, 0),
			})
		end },
		-- Balle de fronde en cuir.
		Fast = { "B3261E", M.SmoothPlastic, trim = { "F6E6C4", M.SmoothPlastic }, accent = { "E8BF5A", M.Metal },
			warning = "FF4A3A", fx = function(b)
				trail(b, "FF6A5A", "B3261E", 0.35, 0)
			end },
		-- Boulet de chêne cerclé de fer : copeaux qui tombent.
		Big = { "7A4A26", M.Wood, trim = { "3A3D42", M.Metal }, accent = { "E8BF5A", M.Metal }, warning = "D08A4A",
			fx = function(b)
				bits(b, "Chips", {
					Color = colors({ 0, "B07A45" }, { 1, "7A4A26" }),
					Size = seq({ 0, 0.4 }, { 1, 0.3 }),
					Squash = seq({ 0, 1 }, { 1, 1 }),
					Rate = 8,
					Acceleration = Vector3.new(0, -20, 0),
				})
			end },
		-- Boule de boucliers : bronze, cerclages dorés, rayons sombres ; elle ricoche avec des étincelles.
		Bounce = { "9C5A24", M.Metal, trim = { "D9A23A", M.Metal }, accent = { "3A1712", M.SmoothPlastic },
			warning = "FFF04A", fx = function(b)
				trail(b, "FFE0A0", "D9A23A", 0.2, 0.2)
				emitter(b, "Glints", {
					Texture = STAR,
					Color = colors({ 0, "FFFFFF" }, { 1, "FFD98A" }),
					Size = seq({ 0, 0 }, { 0.3, 1.1 }, { 1, 0 }),
					Lifetime = NumberRange.new(0.15, 0.3),
					Rate = 8,
					Speed = NumberRange.new(0),
					LockedToPart = true,
					LightEmission = 1,
					LightInfluence = 0,
					ZOffset = 0.5,
				})
			end },
	},
	Inferno = {
		-- Mate et non Neon : le Neon n'a pas d'ombre, les flammes paraîtraient plates.
		Normal = { "19E6FF", M.SmoothPlastic, fx = function(b)
			trail(b, "9EF6FF", "1F5BFF", 0.3, 1)
			flames(b, "9EF6FF", "1F7BFF", "0A2A80")
		end },
		Rolling = { "B6FF2E", M.SmoothPlastic, fx = function(b)
			flames(b, "FFB060", "FF3A10", "6A0A04")
		end },
		-- Étincelle : pointes blanches, cœur jaune lumineux.
		Fast = { "FFFFFF", M.SmoothPlastic, trim = { "FFE14D", M.Neon }, fx = function(b)
			trail(b, "FFFFFF", "FFE14D", 0.35, 0.8)
			emitter(b, "Sparks", {
				Texture = STAR,
				Color = colors({ 0, "FFFFFF" }, { 1, "FFE14D" }),
				Size = seq({ 0, 0.7 }, { 1, 0 }),
				Lifetime = NumberRange.new(0.2, 0.4),
				Rate = 16,
				Speed = NumberRange.new(1, 4),
				LightEmission = 1,
				LightInfluence = 0,
			})
		end },
		-- Géode : reflets sur les cristaux.
		Big = { "A39CAB", M.Slate, trim = { "C04DFF", M.SmoothPlastic }, accent = { "ECC4FF", M.SmoothPlastic },
			reflect = 0.15, warning = "C04DFF", fx = function(b)
				emitter(b, "Glints", {
					Texture = STAR,
					Color = colors({ 0, "FFFFFF" }, { 1, "D98AFF" }),
					Size = seq({ 0, 0 }, { 0.3, 1.4 }, { 1, 0 }),
					Lifetime = NumberRange.new(0.2, 0.4),
					Rate = 8,
					Speed = NumberRange.new(0),
					LockedToPart = true,
					LightEmission = 1,
					LightInfluence = 0,
					ZOffset = 0.5,
				})
			end },
		-- Œil de feu à pupille fendue : une simple sphère. L'iris et la pupille sont des particules collées à la balle,
		-- toujours tournées vers la caméra et debout : l'œil regarde le joueur d'où qu'il soit, sans code. Plusieurs
		-- couches à la fois : la pupille reste noire même si la qualité graphique basse en retire.
		Bounce = { "C8380A", M.Neon, warning = "FF7A1A", make = function()
			local sphere = Instance.new("Part")
			sphere.Shape, sphere.Size, sphere.Position = Enum.PartType.Ball, Vector3.one * 3, Vector3.new(0, 10, 0)
			return sphere
		end, fx = function(b)
			flames(b, "FFD060", "FF5A10", "7A1204")
			local center = Instance.new("Attachment") -- émises du centre exact, et non du volume de la balle
			center.Name, center.Parent = "Eye", b
			local function layer(name, hex, size, squash, transparency, emission, rate, z)
				emitter(center, name, {
					Texture = GLOW,
					Color = colors({ 0, hex }, { 1, hex }),
					Size = seq({ 0, size }, { 1, size }),
					Squash = seq({ 0, squash }, { 1, squash }),
					Transparency = seq({ 0, transparency }, { 0.8, transparency }, { 1, 1 }),
					Shape = Enum.ParticleEmitterShape.Box,
					Rotation = NumberRange.new(0),
					Lifetime = NumberRange.new(0.5),
					Rate = rate,
					Speed = NumberRange.new(0),
					LockedToPart = true,
					LightEmission = emission,
					LightInfluence = 0,
					ZOffset = z,
				})
			end
			layer("Iris", "FF8A14", 5.6, 0, 0.6, 0.5, 8, 1.8)
			layer("IrisCore", "FFE27A", 3.9, 0.35, 0.6, 0.5, 8, 2)
			layer("Pupil", "120402", 2.3, 1.2, 0, 0, 16, 2.2)
		end },
	},
}

local function hide(part) -- ni collision, ni touche, ni rayon, ni ombre
	part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = false, false, false, false
end

local imported = {}
for _, d in workspace:GetDescendants() do
	if d:IsA("MeshPart") and d.Name:match("^%a+_Ball%a+") then
		imported[d.Name] = d
	end
end
local out = workspace:FindFirstChild("ArenasExport") or Instance.new("Folder")
out.Name = "ArenasExport"
out.Parent = workspace
local found = 0
for theme, kinds in LOOK do
	local folder = out:FindFirstChild(theme) or Instance.new("Folder")
	folder.Name = theme
	folder.Parent = out
	for _, current in game.ReplicatedStorage.Assets.Arenas[theme]:GetChildren() do
		if not folder:FindFirstChild(current.Name) then
			current:Clone().Parent = folder
		end
	end
	for kind, look in kinds do
		local ball = imported[`{theme}_Ball{kind}`] or (look.make and look.make())
		if ball then
			local old = folder:FindFirstChild("Ball" .. kind)
			if old then
				old:Destroy()
			end
			local parts = { Ball = ball }
			for _, name in { "Trim", "Accent" } do
				parts[name] = imported[`{theme}_Ball{kind}_{name}`]
			end
			-- L'import grossit tout d'un même facteur : on ramène la balle (garniture comprise) à sa taille, centrée.
			local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
			for _, p in parts do
				p:ClearAllChildren() -- SurfaceAppearance de l'import : la Color doit rester la vraie couleur
				lo, hi = lo:Min(p.Position - p.Size / 2), hi:Max(p.Position + p.Size / 2)
			end
			local center, k = (lo + hi) / 2, (hi - lo).X / (SIZES[kind] or 3)
			for _, p in parts do
				p.Size /= k
				p.Position = center + (p.Position - center) / k
				hide(p)
			end
			ball.Name = "Ball" .. kind
			ball.Color, ball.Material = Color3.fromHex(look[1]), look[2]
			ball.Reflectance = if parts.Accent then 0 else look.reflect or 0
			ball:SetAttribute("WarningColor", look.warning and Color3.fromHex(look.warning))
			ball.Anchored = true
			ball.Parent = folder
			for name, default in { Trim = { "1E1E1E", M.SmoothPlastic }, Accent = { "FFFFFF", M.SmoothPlastic } } do
				local part = parts[name]
				if part then
					local paint = look[name:lower()] or default
					part.Name = name
					part.Color, part.Material = Color3.fromHex(paint[1]), paint[2]
					part.Reflectance = if parts.Accent then look.reflect or 0 else 0 -- cristaux de la géode, pas sa roche
					part.Anchored, part.Massless = false, true
					local weld = Instance.new("WeldConstraint")
					weld.Part0, weld.Part1 = ball, part
					weld.Parent = part
					part.Parent = ball
				end
			end
			if look.fx then
				look.fx(ball)
			end
			found += 1
		end
	end
end
for _, d in workspace:GetChildren() do -- le modèle vide laissé par l'import
	if d:IsA("Model") and #d:GetDescendants() == 0 then
		d:Destroy()
	end
end
print("Balles rangées :", found)
