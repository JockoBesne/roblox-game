-- À coller dans la barre de commande de Studio (View › Command Bar), après File › Import 3D de blender/balles.fbx.
-- Range les 10 MeshParts importées dans Workspace.ArenasExport.<Theme>.BallNormal / BallRolling, avec les réglages
-- du contrat (#25, #26). Ensuite : clic droit sur chaque dossier <Theme> › Save to File › assets/Arenas/<Theme>.rbxm.
-- Couleurs et matières : les mêmes que THEMES dans blender/balles.py.
local themes = {
	Sport = { Normal = "FF2E88", Rolling = "00C8FF", neon = false },
	Forest = { Normal = "FF3FB0", Rolling = "FF8A00", neon = true },
	Neon = { Normal = "FFD21F", Rolling = "FF3B5C", neon = true },
	Gladiator = { Normal = "1F5BFF", Rolling = "19D15A", neon = false },
	Inferno = { Normal = "19E6FF", Rolling = "B6FF2E", neon = true },
}
local out = workspace:FindFirstChild("ArenasExport") or Instance.new("Folder")
out.Name = "ArenasExport"
out.Parent = workspace
local found = 0
for _, part in workspace:GetDescendants() do
	local theme, kind = part.Name:match("^(%a+)_Ball(%a+)$")
	if part:IsA("MeshPart") and themes[theme] and (kind == "Normal" or kind == "Rolling") then
		local t = themes[theme]
		local folder = out:FindFirstChild(theme) or Instance.new("Folder")
		folder.Name = theme
		folder.Parent = out
		for _, child in part:GetChildren() do
			child:Destroy() -- SurfaceAppearance ou autre ajouté par l'import : la Color doit rester la vraie couleur
		end
		part.Name = "Ball" .. kind
		part.Size = Vector3.new(3, 3, 3)
		part.Color = Color3.fromHex(t[kind])
		part.Material = if t.neon and kind == "Normal" then Enum.Material.Neon else Enum.Material.SmoothPlastic
		part.Anchored = true
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.CastShadow = false
		part.Parent = folder
		found += 1
	end
end
print("Balles rangées :", found, "sur 10")
