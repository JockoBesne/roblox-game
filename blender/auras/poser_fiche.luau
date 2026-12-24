--!strict
-- Pose dans la map les couches de particules d'une fiche (fiches/*.json) ; les rubans et objets 3D déjà posés ne bougent pas.
-- Refait toutes les couches à chaque fois : la map est donc toujours identique à la fiche.
type Couche = { [string]: any }

local function suite(points: { { number } }): NumberSequence
	local k = {}
	for _, p in points do
		table.insert(k, NumberSequenceKeypoint.new(p[1], p[2], p[3] or 0))
	end
	return NumberSequence.new(k)
end

local function plage(q: { number }?, defaut: number): NumberRange
	return if q then NumberRange.new(q[1], q[2]) else NumberRange.new(defaut)
end

local function emetteur(c: Couche, image: string): ParticleEmitter
	local p = Instance.new("ParticleEmitter")
	p.Name, p.Texture = c.nom, image
	p.Rate, p.Lifetime = c.rate, plage(c.vie, 1)
	p.Size, p.Transparency = suite(c.taille), suite(c.transp)
	p.Color = ColorSequence.new(Color3.fromHex(c.c[1]), Color3.fromHex(c.c[2]))
	p.Brightness, p.LightEmission, p.LightInfluence, p.ZOffset = c.br, c.le, 0, c.z
	p.Rotation, p.RotSpeed, p.Speed = plage(c.rot, 0), plage(c.rs, 0), plage(c.vit, 0.001)
	p.SpreadAngle, p.Drag = Vector2.new(c.etal or 0, c.etal or 0), c.drag or 0
	p.Acceleration, p.LockedToPart = Vector3.new(0, c.acc or 0, 0), not c.libre
	if c.pose == "sol" then
		p.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	elseif c.pose == "debout" then
		p.Orientation = Enum.ParticleOrientation.FacingCameraWorldUp
	end
	if c.grille == 4 then
		p.FlipbookLayout, p.FlipbookMode = Enum.ParticleFlipbookLayout.Grid4x4, Enum.ParticleFlipbookMode.OneShot
		p.FlipbookBlendFrames = true
	end
	return p
end

-- `ou(y)` donne la partie du corps et le décalage pour un point à la hauteur y (centre du corps = 0).
return function(
	json: string,
	images: { [string]: string },
	racine: Instance,
	ou: (number) -> (BasePart, Vector3)
): number
	local fiche = game:GetService("HttpService"):JSONDecode(json)
	for _, p in racine:GetDescendants() do
		local a = p.Parent
		if p:IsA("ParticleEmitter") and a and a:IsA("Attachment") and not a:FindFirstAncestor("EmoteRoi") then
			p:Destroy()
			if a.Name ~= "Fin" and #a:GetChildren() == 0 then -- Fin : bout d'un ruban de la cape, à garder
				a:Destroy()
			end
		end
	end
	local n = 0
	for _, c: Couche in fiche.couches do
		local image = assert(images[c.img], "image inconnue : " .. c.img)
		for i, q in c.points do
			local partie, decalage = ou(q[2])
			local nom, k = c.nom .. i, i
			while partie:FindFirstChild(nom) do -- deux couches peuvent porter le même nom
				k += 1
				nom = c.nom .. k
			end
			local a = Instance.new("Attachment")
			a.Name, a.Position = nom, Vector3.new(q[1], q[2], q[3]) + decalage
			emetteur(c, image).Parent = a
			a.Parent = partie
			n += 1
		end
		for _, nom in c.sous or {} do
			local ruban = assert(racine:FindFirstChild(nom, true), nom)
			emetteur(c, image).Parent = assert(ruban:FindFirstChild("Fin"), nom .. " sans Fin")
			n += 1
		end
	end
	return n
end
