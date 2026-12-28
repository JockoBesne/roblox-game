-- Grand César qui danse le « scuba » : agrandit la loge de l'empereur de l'arène Gladiateur et l'y pose à la place de
-- l'ancien. À lancer dans la barre de commande de Studio (View › Command Bar), l'arène rangée dans ServerStorage.Arenas,
-- après File › Import 3D de cesar_scuba.fbx (Rig Type = Custom, créateur = le groupe ; fichier gardé par BBCypher).
-- Relançable : la loge n'est agrandie qu'une fois (attribut LogeAgrandie de Decor). S'il manque une pièce, il s'arrête
-- avant de rien changer. Si decor.luau refait le décor, relancer ce script ensuite.
-- L'animation importée va dans ServerStorage.AnimationsAPublier.CesarScuba : la publier au nom du groupe, puis mettre
-- son numéro dans Config.CesarAnimation. Pour l'essayer avant : déplacer ce dossier dans ReplicatedStorage.

local ServerStorage = game:GetService("ServerStorage")

local FLOOR = 30 -- hauteur de l'estrade
local UP = 4 -- studs gagnés sous le toit
local THRONE = 1.35 -- trône agrandi en largeur et en hauteur (la profondeur manque)
local DEPTH = 79.2 -- César, entre la rambarde (75,8) et le trône (82,7)

local arena = ServerStorage.Arenas:FindFirstChild("Gladiator")
assert(arena, "Ranger d'abord l'arène Gladiateur")
local decor = arena.Decor

local cesar = workspace:FindFirstChild("cesar_scuba")
assert(cesar and cesar:IsA("Model"), "Importer d'abord cesar_scuba.fbx")
local controller = cesar:FindFirstChildOfClass("AnimationController")
assert(controller, "César sans squelette : le réimporter avec Rig Type = Custom")
local saves = ServerStorage:FindFirstChild("RBX_ANIMSAVES")
local save = saves and saves:FindFirstChild("cesar_scuba")
local clip = save and save:FindFirstChild("SCUBA")
assert(clip and clip:IsA("KeyframeSequence"), "Danse SCUBA introuvable dans ServerStorage.RBX_ANIMSAVES")
local lamp = decor.Objets:FindFirstChild("ProjecteurCesar")
local spot = lamp and lamp:FindFirstChildOfClass("SpotLight")
assert(spot, "Decor.Objets.ProjecteurCesar et son SpotLight introuvables")

-- 1. La loge
if not decor:GetAttribute("LogeAgrandie") then
	local columns, roof, throne, cloth = {}, {}, {}, {}
	for _, d in decor:GetChildren() do
		local p = if d:IsA("BasePart") then d.Position else nil
		if p and math.abs(p.X) < 14 and p.Z > 74 and p.Z < 87 then
			if d.Name == "Gladiator_Column" then
				table.insert(columns, d)
			elseif d.Name == "Part" and p.Y > 41.4 and p.Y < 44 then
				table.insert(roof, d)
			elseif d.Name == "Part" and math.abs(p.Z - 85.9) < 0.1 then
				table.insert(cloth, d)
			elseif d.Name == "Part" and p.Y > FLOOR and p.Z > 83 and math.abs(p.X) < 0.1 then
				table.insert(throne, d)
			end
		end
	end
	assert(#columns == 4 and #roof == 3 and #throne == 3 and #cloth == 1, "Loge différente de celle prévue")
	for _, d in columns do
		local up = d.CFrame:VectorToObjectSpace(Vector3.yAxis)
		local axis = Vector3.new(math.abs(up.X), math.abs(up.Y), math.abs(up.Z))
		d.Size *= Vector3.one * 1.15 + axis * ((12 + UP) / 12 - 1.15)
		d.Position += Vector3.new(0, UP / 2, 0)
	end
	for _, d in roof do
		d.Position += Vector3.new(0, UP, 0)
	end
	cloth[1].Size = Vector3.new(12, 14, 0.2)
	cloth[1].CFrame = CFrame.new(0, 38.2, 85.9)
	for _, d in throne do
		local s, p = d.Size, d.Position
		d.Size = Vector3.new(s.X * THRONE, s.Y * THRONE, s.Z)
		d.Position = Vector3.new(p.X, FLOOR + (p.Y - FLOOR) * THRONE, p.Z + 0.7)
	end
	lamp.Position += Vector3.new(0, UP, 0)
	spot.Range = 20
	decor:SetAttribute("LogeAgrandie", true)
end

-- 2. César : décor seulement, aucune collision, rien ne tombe
if not controller:FindFirstChildOfClass("Animator") then
	Instance.new("Animator").Parent = controller
end
for _, d in cesar:GetDescendants() do
	if d:IsA("BasePart") then
		d.Anchored = d:FindFirstChildOfClass("Motor6D") == nil -- le reste est tenu par le squelette
		d.CanCollide, d.CanTouch, d.CanQuery = false, false, false
		if d.Name == "RootPart" then
			d.Transparency = 1
		end
	end
end
cesar.ModelStreamingMode = Enum.ModelStreamingMode.Persistent -- toujours entier : la danse ne s'arrête pas
local box, size = cesar:GetBoundingBox()
cesar:PivotTo(CFrame.new(-box.X, FLOOR - (box.Y - size.Y / 2), DEPTH - box.Z) * cesar:GetPivot())

-- 3. L'ancien est gardé de côté, à supprimer une fois le nouveau validé
local old = decor:FindFirstChild("Cesar")
if old then
	old.Name = "CesarAncien"
	old.Parent = ServerStorage
end
cesar.Name = "Cesar"
cesar.Parent = decor

-- 4. La danse à publier
local drafts = ServerStorage:FindFirstChild("AnimationsAPublier") or Instance.new("Folder")
drafts.Name = "AnimationsAPublier"
drafts.Parent = ServerStorage
local before = drafts:FindFirstChild("CesarScuba")
if before then
	before:Destroy()
end
local draft = clip:Clone()
draft.Name = "CesarScuba"
draft.Loop = true
draft.Parent = drafts
save:Destroy()

game:GetService("ChangeHistoryService"):SetWaypoint("Grand César dans sa loge")
print("César posé dans la loge ; danse à publier : ServerStorage.AnimationsAPublier.CesarScuba")
