--!strict
-- King's Aura, version 2 : la couronne, et les objets de l'emote (trône, main de justice) dans la même matière
-- (or usé, onyx gravé, rubis, braise). Dessins : roi_or.py et trone_or.py. L'animation reste celle de anim_emote.luau.
-- Aperçu dans la map (Studio en édition). `fichiers` : noms des images et maillages déposés par apercus.py.
local AssetService = game:GetService("AssetService")

type Fichiers = { [string]: string }
type Piece = { centre: Vector3, couleur: string, matiere: Enum.Material, reflet: number?, peau: string? }

local V = "rbxasset://textures/vfx-preview/"
local CENTRE = Vector3.new(0, 0.0552, 0)
local METAL, LISSE, TISSU, NEON =
	Enum.Material.Metal, Enum.Material.SmoothPlastic, Enum.Material.Fabric, Enum.Material.Neon
local PIECES: { [string]: { [string]: Piece } } = {
	Trone = {
		Grave = { centre = Vector3.new(0, 4.2905, -0.35), couleur = "c08a30", matiere = METAL, peau = "CouronneRoi" },
		Gold = { centre = Vector3.new(0, 3.7779, -0.35), couleur = "c08a30", matiere = METAL, peau = "OrRoi" },
		Dark = { centre = Vector3.new(0, 1.44, -0.35), couleur = "1d0c12", matiere = LISSE, reflet = 0.06 },
		Velvet = { centre = Vector3.new(0, 2.429, -0.8487), couleur = "780818", matiere = TISSU },
		Ember = { centre = Vector3.new(0, 1.225, -0.25), couleur = "e8101f", matiere = NEON },
		Ruby = { centre = Vector3.new(0, 4.6933, 0.494), couleur = "b00a22", matiere = LISSE, reflet = 0.2 },
	},
	Justice = {
		Gold = { centre = Vector3.new(-0.0477, 0.145, 0), couleur = "c08a30", matiere = METAL, peau = "OrRoi" },
		Dark = { centre = Vector3.zero, couleur = "2a0a10", matiere = TISSU },
		Ruby = { centre = Vector3.new(0, 1.72, 0), couleur = "e8101f", matiere = NEON },
	},
}
local Couronne = {}

local function habiller(p: MeshPart, prefixe: string, fichiers: Fichiers)
	local function image(nom: string): Content?
		local f = fichiers[prefixe .. nom]
		return if f then Content.fromObject(AssetService:CreateEditableImageAsync(Content.fromUri(V .. f))) else nil
	end
	local peau = AssetService:CreateSurfaceAppearanceAsync({
		ColorMap = image("Couleur"),
		NormalMap = image("Relief"),
		RoughnessMap = image("Rugosite"),
		MetalnessMap = image("Metal"),
		EmissiveMask = image("Lueur"), -- seulement sur la couronne et les lames
	})
	if fichiers[prefixe .. "Lueur"] then
		peau.EmissiveStrength, peau.EmissiveTint = 1.4, Color3.new(1, 1, 1)
	end
	peau.Parent = p
end

local function maillage(nom: string, fichiers: Fichiers): MeshPart
	local p = AssetService:CreateMeshPartAsync(Content.fromUri(V .. fichiers[nom]))
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
	return p
end

-- Couronne toujours à plat, qui tourne sur elle-même `hauteur` au-dessus du centre de `porteur`.
function Couronne.poser(porteur: BasePart, hauteur: number, fichiers: Fichiers): MeshPart
	local vieille = porteur:FindFirstChild("Couronne")
	if vieille then
		vieille:Destroy()
	end
	local p = maillage("CouronneRoi", fichiers)
	p.Name, p.Material, p.Color = "Couronne", METAL, Color3.fromHex("c08a30")
	habiller(p, "CouronneRoi", fichiers)
	p.Parent = porteur
	local lien: RBXScriptConnection
	lien = game:GetService("RunService").Heartbeat:Connect(function()
		if not p:IsDescendantOf(workspace) then
			lien:Disconnect()
			return
		end
		p.CFrame = CFrame.new(porteur.Position + Vector3.new(0, hauteur, 0))
			* CFrame.Angles(0, math.rad(22.5 * (os.clock() % 16)), 0)
			* CFrame.new(CENTRE)
	end)
	return p
end

-- À donner à Emote.apercu(rig, objets) de anim_emote.luau.
function Couronne.objets(fichiers: Fichiers)
	return {
		sceau = fichiers.CercleRoiCoeur,
		couleurs = { "fff0d0", "ffb95a" },
		fabriquer = function(nom: string): Model
			local modele = Instance.new("Model")
			modele.Name = nom
			for piece, q in PIECES[nom] do
				local p = maillage(nom .. "Roi" .. piece, fichiers)
				p.Name = piece
				p.Color, p.Material, p.Reflectance = Color3.fromHex(q.couleur), q.matiere, q.reflet or 0
				p.CastShadow = piece == "Dark" or piece == "Grave"
				p:SetAttribute("Centre", q.centre)
				p:SetAttribute("Taille", p.MeshSize)
				if q.peau then
					habiller(p, q.peau, fichiers)
				end
				p.Parent = modele
			end
			return modele
		end,
	}
end

return Couronne
