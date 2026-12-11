-- À coller dans la barre de commande de Studio, après Insert from File des 5 fichiers assets/Arenas/<Theme>.rbxm.
-- Ajoute (ou refait) BallBurst dans chaque dossier <Theme> du Workspace : un Attachment avec des ParticleEmitter
-- éteints, chacun avec un attribut EmitCount (30 particules au plus par éclatement), Lifetime sous 2 s (#25, #26).
-- Ensuite : clic droit sur chaque dossier <Theme> › Save to File › assets/Arenas/<Theme>.rbxm (remplacer).
local TEX = "rbxasset://textures/particles/"
local function seq(...)
	local values = { ... }
	if #values == 1 then
		return NumberSequence.new(values[1])
	end
	local points = {}
	for i, v in values do
		points[i] = NumberSequenceKeypoint.new((i - 1) / (#values - 1), v)
	end
	return NumberSequence.new(points)
end
local function colors(a, b)
	return ColorSequence.new(Color3.fromHex(a), Color3.fromHex(b or a))
end

-- Réglages communs à toutes les particules ; chaque émetteur ne précise que ce qui change.
local base = {
	Speed = NumberRange.new(15, 25),
	SpreadAngle = Vector2.new(180, 180),
	Lifetime = NumberRange.new(0.6, 1),
	Size = seq(0.4, 0),
	Transparency = seq(0, 1),
	Rotation = NumberRange.new(0, 360),
	RotSpeed = NumberRange.new(-300, 300),
	LightEmission = 1,
	LightInfluence = 0,
	Texture = TEX .. "sparkles_main.dds",
}
local confetti = {
	Texture = TEX .. "SquareParticle.png",
	Size = seq(0.35),
	Transparency = seq(0, 0, 1),
	Speed = NumberRange.new(18, 28),
	Acceleration = Vector3.new(0, -30, 0),
	Drag = 2,
	Lifetime = NumberRange.new(0.8, 1.3),
	RotSpeed = NumberRange.new(-500, 500),
	LightEmission = 0,
	LightInfluence = 1,
}
local function with(t, extra)
	local r = table.clone(t)
	for k, v in extra do
		r[k] = v
	end
	return r
end
local flash = {
	Texture = TEX .. "forcefield_glow_main.dds",
	Speed = NumberRange.new(0),
	Size = seq(1, 6),
	Lifetime = NumberRange.new(0.25),
	Transparency = seq(0.2, 1),
	RotSpeed = NumberRange.new(0),
}

local bursts = {
	-- Sport : confettis aux couleurs des balles et du blanc, avec un flash blanc.
	Sport = {
		ConfettiRose = with(confetti, { EmitCount = 7, Color = colors("FF2E88") }),
		ConfettiCyan = with(confetti, { EmitCount = 7, Color = colors("00C8FF") }),
		ConfettiBlanc = with(confetti, { EmitCount = 7, Color = colors("FFFFFF") }),
		Flash = with(flash, { EmitCount = 1, Color = colors("FFFFFF") }),
	},
	-- Forest : feuilles qui tombent en tournoyant et spores lumineuses qui montent.
	Forest = {
		Feuilles = with(
			confetti,
			{
				EmitCount = 12,
				Color = colors("5BD13A", "2E7D32"),
				Size = seq(0.5),
				Squash = seq(0.6),
				Speed = NumberRange.new(8, 14),
				Acceleration = Vector3.new(0, -6, 0),
				Drag = 3,
				Lifetime = NumberRange.new(1.2, 1.8),
				RotSpeed = NumberRange.new(-200, 200),
			}
		),
		Spores = {
			EmitCount = 10,
			Color = colors("FF3FB0", "FF8A00"),
			Size = seq(0.3, 0.15),
			Speed = NumberRange.new(4, 8),
			Acceleration = Vector3.new(0, 3, 0),
			Drag = 1.5,
			Lifetime = NumberRange.new(1, 1.6),
		},
	},
	-- Neon : étincelles étirées dans le sens du mouvement et un anneau de lumière.
	Neon = {
		Etincelles = {
			EmitCount = 20,
			Color = colors("FFD21F", "FF3B5C"),
			Size = seq(0.3, 0),
			Speed = NumberRange.new(25, 40),
			Drag = 5,
			Lifetime = NumberRange.new(0.3, 0.6),
			Orientation = Enum.ParticleOrientation.VelocityParallel,
			Squash = seq(-1.5),
			RotSpeed = NumberRange.new(0),
			Rotation = NumberRange.new(0),
		},
		Anneau = with(flash, { EmitCount = 1, Color = colors("FFD21F") }),
	},
	-- Gladiator : éclats de pierre qui retombent, poussière de sable et quelques reflets bleus.
	Gladiator = {
		Pierres = with(
			confetti,
			{
				EmitCount = 14,
				Color = colors("C8B48A", "8C7A5A"),
				Size = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0.4, 0.15),
					NumberSequenceKeypoint.new(1, 0.4, 0.15),
				}),
				Speed = NumberRange.new(15, 25),
				Acceleration = Vector3.new(0, -60, 0),
				Drag = 1,
				Lifetime = NumberRange.new(0.6, 1),
			}
		),
		Poussiere = {
			EmitCount = 6,
			Texture = TEX .. "smoke_main.dds",
			Color = colors("D9C9A0"),
			Size = seq(1, 3),
			Transparency = seq(0.4, 1),
			Speed = NumberRange.new(4, 8),
			Drag = 3,
			Lifetime = NumberRange.new(0.8, 1.2),
			LightEmission = 0,
			LightInfluence = 1,
			RotSpeed = NumberRange.new(-60, 60),
		},
		Reflets = {
			EmitCount = 6,
			Color = colors("1F5BFF"),
			Size = seq(0.35, 0),
			Lifetime = NumberRange.new(0.3, 0.5),
		},
	},
	-- Inferno : braises qui montent, bouffée de flammes et cœur cyan comme les balles.
	Inferno = {
		Braises = {
			EmitCount = 16,
			Texture = TEX .. "fire_sparks_main.dds",
			Color = colors("FFB000", "FF3A00"),
			Size = seq(0.35, 0.1),
			Speed = NumberRange.new(12, 22),
			Acceleration = Vector3.new(0, 8, 0),
			Drag = 2,
			Lifetime = NumberRange.new(0.8, 1.4),
		},
		Flammes = {
			EmitCount = 4,
			Texture = TEX .. "fire_main.dds",
			Color = colors("FF8A00", "FF2A00"),
			Size = seq(2, 4),
			Transparency = seq(0.2, 1),
			Speed = NumberRange.new(2, 4),
			Lifetime = NumberRange.new(0.4, 0.6),
			RotSpeed = NumberRange.new(-90, 90),
		},
		Coeur = with(flash, { EmitCount = 1, Color = colors("19E6FF") }),
	},
}

local done = 0
for _, folder in workspace:GetDescendants() do
	local emitters = bursts[folder.Name]
	if folder:IsA("Folder") and emitters and folder:FindFirstChild("BallNormal") then
		local old = folder:FindFirstChild("BallBurst")
		if old then
			old:Destroy()
		end
		local attachment = Instance.new("Attachment")
		attachment.Name = "BallBurst"
		local total = 0
		for name, props in emitters do
			local e = Instance.new("ParticleEmitter")
			e.Name = name
			for k, v in with(base, props) do
				if k == "EmitCount" then
					e:SetAttribute("EmitCount", v)
					total += v
				else
					(e :: any)[k] = v
				end
			end
			e.Rate = 0
			e.Enabled = false
			e.Parent = attachment
		end
		assert(total <= 30, folder.Name .. " : plus de 30 particules")
		attachment.Parent = folder
		done += 1
		print(folder.Name, ": BallBurst créé,", total, "particules")
	end
end
print("Éclatements créés :", done, "sur 5")
