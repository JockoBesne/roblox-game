-- À coller dans la barre de commande de Studio (View › Command Bar), après File › Import 3D de blender/balles.fbx.
-- Range les balles importées dans Workspace.ArenasExport.<Theme> (BallNormal, BallRolling, et BallBurst copié de
-- ReplicatedStorage.Assets.Arenas.<Theme>), avec les réglages du contrat (#25, #26) et leurs effets.
-- Ensuite : clic droit sur chaque dossier <Theme> › Save to File › assets/Arenas/<Theme>.rbxm.
-- Couleurs : les mêmes que BALLS dans blender/balles.py. La 2e couleur (<Theme>_Ball<Kind>_Trim, noire sauf si LOOK
-- donne trim) devient l'enfant « Trim » de la balle, soudé : il suit la balle parce que Balls.luau la déplace par CFrame.
-- Relançable après un nouvel import : il remplace les balles déjà rangées.
local GLOW = "rbxasset://textures/particles/explosion01_implosion_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local STAR = "rbxasset://textures/particles/sparkles_main.dds"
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

-- Traînée des balles normales : ruban vertical (la balle normale ne tourne pas en vol), texture douce étirée.
local function trail(ball, from, to, life, glow)
	local up = ball.CFrame:VectorToObjectSpace(Vector3.yAxis) * 0.9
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
		Normal = { "FF3FB0", M.SmoothPlastic, trim = { "B0166C", M.SmoothPlastic }, fx = function(b)
			trail(b, "FF8AD0", "FF3FB0", 0.25, 0.5)
			emitter(b, "Fireflies", {
				Texture = GLOW,
				Color = colors({ 0, "F2FFB0" }, { 1, "C6FF4A" }),
				Size = seq({ 0, 0 }, { 0.2, 0.35 }, { 1, 0 }),
				Lifetime = NumberRange.new(0.6, 1),
				Rate = 14,
				Speed = NumberRange.new(0.5, 1),
				Drag = 2,
				Acceleration = Vector3.new(0, 0.5, 0),
				LightEmission = 1,
				Brightness = 3,
			})
		end },
		Rolling = { "FFA51F", M.SmoothPlastic },
	},
	Neon = {
		-- Cœur éclairé (le Neon n'a pas d'ombre : la balle paraissait plate), anneaux lumineux d'un bleu assez sombre :
		-- plus clair, le Bloom de l'arène les fait baver.
		Normal = { "FFD21F", M.SmoothPlastic, trim = { "1E8FB0", M.Neon }, fx = function(b)
			trail(b, "FFE98A", "FFD21F", 0.3, 1)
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
		end },
	},
	Gladiator = {
		-- warning : couleur du canon avant le tir (attribut WarningColor), la balle étant trop sombre pour l'allumer.
		Normal = { "383E42", M.Metal, warning = "A3A8B0", fx = function(b)
			trail(b, "E4E8EE", "A3A8B0", 0.15, 0)
		end },
		Rolling = { "C8C1B4", M.Marble, warning = "F0EDE6", fx = function(b)
			dust(b, "D9C08A")
		end },
	},
	Inferno = {
		-- Mate et non Neon : le Neon n'a pas d'ombre, les flammes paraîtraient plates.
		Normal = { "19E6FF", M.SmoothPlastic, fx = function(b)
			trail(b, "9EF6FF", "1F5BFF", 0.3, 1)
			emitter(b, "Embers", {
				Texture = GLOW,
				Color = colors({ 0, "9EF6FF" }, { 0.5, "19A0FF" }, { 1, "0A2A80" }),
				Size = seq({ 0, 0.4 }, { 1, 0 }),
				Lifetime = NumberRange.new(0.4, 0.7),
				Rate = 20,
				Speed = NumberRange.new(1, 3),
				Drag = 2,
				Acceleration = Vector3.new(0, 5, 0),
				LightEmission = 1,
				Brightness = 3,
			})
		end },
		Rolling = { "B6FF2E", M.SmoothPlastic, fx = function(b)
			emitter(b, "Sparks", {
				Texture = STAR,
				Color = colors({ 0, "F4FF8A" }, { 1, "B6FF2E" }),
				Size = seq({ 0, 0.5 }, { 1, 0 }),
				Lifetime = NumberRange.new(0.3, 0.5),
				Rate = 8,
				Speed = NumberRange.new(3, 6),
				Acceleration = Vector3.new(0, -15, 0),
				LightEmission = 1,
				Brightness = 3,
			})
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
	local burst = game.ReplicatedStorage.Assets.Arenas[theme]:FindFirstChild("BallBurst")
	if burst and not folder:FindFirstChild("BallBurst") then
		burst:Clone().Parent = folder
	end
	for kind, look in kinds do
		local ball = imported[`{theme}_Ball{kind}`]
		local trim = imported[`{theme}_Ball{kind}_Trim`]
		if ball then
			local old = folder:FindFirstChild("Ball" .. kind)
			if old then
				old:Destroy()
			end
			local parts = { ball, trim }
			-- L'import grossit tout d'un même facteur : on ramène la balle (garniture comprise) à 3 studs, centrée.
			local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
			for _, p in parts do
				p:ClearAllChildren() -- SurfaceAppearance de l'import : la Color doit rester la vraie couleur
				lo, hi = lo:Min(p.Position - p.Size / 2), hi:Max(p.Position + p.Size / 2)
			end
			local center, k = (lo + hi) / 2, (hi - lo).X / 3
			for _, p in parts do
				p.Size /= k
				p.Position = center + (p.Position - center) / k
				hide(p)
			end
			ball.Name = "Ball" .. kind
			ball.Color, ball.Material = Color3.fromHex(look[1]), look[2]
			ball.Reflectance = look.reflect or 0
			ball:SetAttribute("WarningColor", look.warning and Color3.fromHex(look.warning))
			ball.Anchored = true
			ball.Parent = folder
			if trim then
				trim.Name = "Trim"
				local t = look.trim or { "1E1E1E", M.SmoothPlastic }
				trim.Color, trim.Material = Color3.fromHex(t[1]), t[2]
				trim.Anchored, trim.Massless = false, true
				local weld = Instance.new("WeldConstraint")
				weld.Part0, weld.Part1 = ball, trim
				weld.Parent = trim
				trim.Parent = ball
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
print("Balles rangées :", found, "sur 10")
