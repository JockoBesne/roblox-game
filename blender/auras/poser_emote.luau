--!strict
-- Rangé par poser_dragon.py dans un fichier lu par Studio. Pose le mannequin de l'emote du Dragon de jade :
-- copie du mannequin de la King's Aura, sans son aura, avec celle du dragon, les supports et les effets de l'emote.
local params = game:GetService("HttpService"):JSONDecode(require(script.Parent.params) :: string)
local poser = require(script.Parent.poser) :: any

return function(): Model
	local nom, place = "Mannequin_L2_Emote", Vector3.new(params.x, 0, params.z)
	local modele = workspace.NosMannequins.Mannequin_L1_Emote
	local rig = workspace.NosMannequins:FindFirstChild(nom)
	if not rig then
		for _, m in workspace.NosMannequins:GetChildren() do
			assert(((m:GetPivot().Position - place) * Vector3.new(1, 0, 1)).Magnitude > 8, "place prise par " .. m.Name)
		end
		rig = modele:Clone()
		rig.Name = nom
		rig.EmoteRoi:Destroy()
		rig.Head.Couronne:Destroy()
		local vides = {}
		for _, x in rig:GetDescendants() do
			if x:IsA("Beam") or x:IsA("ParticleEmitter") then
				vides[x.Parent] = true
				if x:IsA("Beam") then
					vides[x.Attachment0], vides[x.Attachment1] = true, true
				end
			end
		end
		for a in vides do
			if a:IsA("Attachment") then
				a:Destroy()
			end
		end
		rig:SetAttribute("Boucle", nil)
		rig:PivotTo(modele:GetPivot() + Vector3.new(params.x - modele:GetPivot().Position.X, 0, 0))
		rig.Parent = workspace.NosMannequins
		local tableau = workspace.NosNumeros.Numero_L1_Emote:Clone()
		tableau.Name = "Numero_L2_Emote"
		tableau.Position += Vector3.new(params.x - modele:GetPivot().Position.X, 0, 0)
		for _, t in tableau:GetDescendants() do
			if t:IsA("TextLabel") then
				t.Text = "L2 emote"
			end
		end
		tableau.Parent = workspace.NosNumeros
	end
	rig:SetAttribute("Boucle", nil) -- arrête l'aperçu en cours
	local dossier = rig:FindFirstChild("EmoteDragon")
	if dossier then
		dossier:Destroy()
	end
	local racine, torse = rig.HumanoidRootPart, rig.UpperTorso
	local humanoide = rig:FindFirstChildOfClass("Humanoid")
	local centre = racine.CFrame * CFrame.new(0, 3 - humanoide.HipHeight - racine.Size.Y / 2, 0)
	-- l'aura : la fumée du dos suit le torse, le bassin et les jambes restent au sol
	poser(require(script.Parent.fiche), params.images, rig, function(y: number, c: any)
		local partie = if c.porte or y < -1.3 then racine else torse
		return partie,
			if partie == racine
				then racine.CFrame:PointToObjectSpace(centre.Position)
				else Vector3.new(0, 3 - params.torse, 0)
	end)
	dossier = Instance.new("Folder")
	dossier.Name = "EmoteDragon"
	dossier.Parent = rig
	local reperes = (require(script.Parent.anim_emote_dragon) :: any).REPERES
	for _, support in { "Bassin", "Porte", "Plongee", "Carpe", "Gueule" } do
		local p = Instance.new("Part")
		p.Name, p.Size, p.Transparency = support, Vector3.one * 0.2, 1
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
		p.CFrame = centre * CFrame.new(reperes[support] or Vector3.zero)
		p.Parent = dossier
	end
	poser(require(script.Parent.fiche_emote), params.images, dossier, function(_, c: any)
		return dossier[c.sur], Vector3.zero
	end)
	return rig
end
