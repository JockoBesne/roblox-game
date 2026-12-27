--!strict
-- Outils communs aux grandes auras (dossier Auras) : lire un modèle, poser ses pièces, éteindre une couche.
-- Repère de toutes les formules : le centre du corps debout, 3 studs au-dessus du sol, avant = -Z.
-- Une pièce est un MeshPart avec deux attributs : Centre (son milieu, vu de l'origine de la pièce) et Taille (sa taille à
-- l'échelle 1 ; sans lui, sa taille dans le fichier).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

export type Piece = { part: MeshPart, center: Vector3, size: Vector3 }
export type Pieces = { [string]: Piece }

-- Une aura portée (Controllers/AuraFx).
export type Worn = {
	character: Model,
	humanoid: Humanoid,
	root: BasePart,
	torso: BasePart,
	head: BasePart,
	points: { Attachment }, -- les points de l'aura, déjà posés sur le personnage
	model: Model, -- ses objets
	hidden: boolean, -- une emote montre ses propres objets à la place
	sit: number, -- 0 debout, 1 assis (la cape se range)
}

-- Une emote en cours (Controllers/EmoteFx).
export type Stage = {
	character: Model,
	root: BasePart,
	ground: number, -- à ajouter aux hauteurs, pour les avatars plus grands ou plus petits
	folder: Folder,
	places: { [string]: Attachment },
}

-- now : secondes, sans fin. e : seconde de l'emote, de 0 à sa durée.
export type Aura = {
	wear: (worn: Worn) -> (now: number, dt: number) -> (),
	emote: (stage: Stage, worns: { [Model]: Worn }) -> ((e: number) -> (), () -> ()),
}

local Kit = {}

function Kit.smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- Dépasse un peu la cible, puis revient.
function Kit.spring(x: number): number
	local q = math.clamp(x, 0, 1) - 1
	return 1 + 2.7 * q ^ 3 + 1.7 * q ^ 2
end

function Kit.mix(a: number, b: number, u: number): number
	return a + (b - a) * u
end

-- Copie d'un objet de l'aura, pour une emote.
function Kit.copy(id: string, name: string): Model
	return ReplicatedStorage.Assets.Cosmetics.Auras[id][name]:Clone()
end

-- L'import des .obj (art/auras/objets) dans Roblox leur fait faire un demi-tour : on le défait en les posant.
local IMPORT = CFrame.Angles(0, math.pi, 0)

function Kit.read(model: Instance): Pieces
	local pieces: Pieces = {}
	for _, part in model:GetChildren() do
		if part:IsA("MeshPart") then
			local size = part:GetAttribute("Taille")
			pieces[part.Name] = {
				part = part,
				center = part:GetAttribute("Centre") :: Vector3,
				size = if typeof(size) == "Vector3" then size else part.Size,
			}
		end
	end
	return pieces
end

-- Pose toutes les pièces d'un coup. `at(nom)` rend le cadre et l'échelle d'une pièce ; nil la cache.
function Kit.place(pieces: Pieces, center: CFrame, at: (name: string) -> (CFrame?, Vector3?))
	local parts: { BasePart }, frames: { CFrame } = {}, {}
	for name, piece in pieces do
		local part = piece.part
		local frame, scale = at(name)
		local transparency = if frame then 0 else 1
		if part.Transparency ~= transparency then
			part.Transparency = transparency
		end
		if frame then
			local s = scale or Vector3.one
			local size = piece.size * s
			if (part.Size - size).Magnitude > 1e-3 then
				part.Size = size
			end
			table.insert(parts, part)
			table.insert(frames, center * frame * CFrame.new(piece.center * s) * IMPORT)
		end
	end
	workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
end

-- Les points marqués `Porte` suivent un objet (la perle, la queue du dragon, un bras brisé).
function Kit.carry(points: { Attachment }, center: CFrame, targets: { [string]: Vector3 })
	for _, point in points do
		local target = targets[tostring(point:GetAttribute("Porte"))]
		if target then
			point.WorldPosition = center * (target + (point:GetAttribute("Ecart") :: Vector3))
		end
	end
end

-- Interrupteur pour des couches de l'aura, le temps d'une emote : éteintes, leurs particules partent aussitôt ; rallumées,
-- celles de `again` reviennent sans attendre.
function Kit.switch(match: (name: string) -> boolean, again: (name: string) -> boolean): (Worn?, boolean) -> ()
	local lit = true
	return function(worn, on)
		if on == lit or not worn then
			return
		end
		lit = on
		for _, point in worn.points do
			for _, layer in point:GetChildren() do
				if layer:IsA("ParticleEmitter") and match(layer.Name) then
					layer.Enabled = on
					if not on then
						layer:Clear()
					elseif again(layer.Name) then
						layer:Emit(1)
					end
				end
			end
		end
	end
end

-- Image d'impact : le personnage et les objets de l'emote d'une seule couleur, détourés. nil : rien.
function Kit.silhouette(stage: Stage, objects: Model, outline: Color3): (Color3?) -> ()
	local made = {}
	for _, target in { stage.character, objects } do
		local highlight = Instance.new("Highlight")
		highlight.Enabled = false
		highlight.FillTransparency, highlight.OutlineTransparency = 0, 0
		highlight.OutlineColor = outline
		highlight.DepthMode = Enum.HighlightDepthMode.Occluded
		highlight.Adornee = target
		-- Dans le personnage : le contour blanc de Controllers/MoveFx le voit et s'efface.
		highlight.Parent = if target == stage.character then target else stage.folder
		table.insert(made, highlight)
	end
	stage.folder.Destroying:Once(function()
		made[1]:Destroy()
	end)
	return function(fill)
		for _, highlight in made do
			highlight.Enabled = fill ~= nil
			if fill then
				highlight.FillColor = fill
			end
		end
	end
end

return Kit
