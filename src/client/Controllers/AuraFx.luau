--!strict
-- Objets animés des grandes auras (#160) : la cape et la couronne du roi, le dragon, les mains du marionnettiste, les ailes
-- d'Éclipse, le gardien d'Unbreakable. Ce que des particules accrochées au corps (Controllers/Cosmetics) ne savent pas faire. Affichage seulement.
-- Un module par aura dans le dossier Auras, au nom de l'aura : `wear` l'anime sur le joueur, `emote` joue son emote
-- (Controllers/EmoteScenes). Les objets sont dans le modèle rangé avec l'aura : ReplicatedStorage.Assets.Cosmetics.Auras.<Id>.
--   AuraFx.wear(personnage, id, points) : lance l'animation ; rend de quoi la retirer.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Kit = require(script.Parent.Auras.Kit)
local Quality = require(script.Parent.Quality)

local MAX_DISTANCE = 150 -- studs de la caméra : au-delà, les particules seules
local LOW_DISTANCE = 70 -- pareil pour les autres joueurs, effets en Basse (Controllers/Quality)
local MARGIN = 15 -- studs de plus avant de les cacher : pas de clignotement à la limite
local BEHIND = 12 -- studs derrière la caméra : plus loin, personne ne les voit, on ne calcule rien

local AuraFx = {
	auras = {
		KingsAura = require(script.Parent.Auras.KingsAura),
		JadeDragon = require(script.Parent.Auras.JadeDragon),
		Puppeteer = require(script.Parent.Auras.Puppeteer),
		EclipseAura = require(script.Parent.Auras.EclipseAura),
		Unbreakable = require(script.Parent.Auras.Unbreakable),
	} :: { [string]: Kit.Aura },
	worns = {} :: { [Model]: Kit.Worn }, -- personnage → son aura (les emotes s'en servent)
}

local updates: { [Kit.Worn]: (now: number, dt: number) -> () } = {}

-- Pose les objets de l'aura `id` sur le personnage ; `points` : ses points d'attache, déjà copiés. Rend la fonction qui retire
-- tout. nil : une aura sans objets, ou un personnage incomplet.
function AuraFx.wear(character: Model, id: string, points: { Attachment }): (() -> ())?
	local aura = AuraFx.auras[id]
	local source = ReplicatedStorage.Assets.Cosmetics.Auras:FindFirstChild(id)
	local objects = source and source:FindFirstChildOfClass("Model")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local torso = character:FindFirstChild("UpperTorso") :: BasePart?
	local head = character:FindFirstChild("Head") :: BasePart?
	if not (aura and objects and humanoid and root and torso and head) then
		return nil
	end
	local model = objects:Clone()
	model.Name = "AuraObjects" -- Controllers/NearFade les efface comme des effets
	model.Archivable = false -- les copies du personnage (Controllers/BlackHole, Mogged) se passent de ces objets
	local worn: Kit.Worn = {
		character = character,
		humanoid = humanoid,
		root = root,
		torso = torso,
		head = head,
		points = points,
		model = model,
		hidden = false,
		sit = 0,
	}
	AuraFx.worns[character] = worn
	updates[worn] = aura.wear(worn)
	-- Contour éteint : celui de Controllers/MoveFx s'efface dès qu'il en voit un autre. Sinon il cernerait de blanc le dragon,
	-- les ailes ou la couronne.
	local plain = Instance.new("Highlight")
	plain.Name, plain.Enabled = "AuraPlain", false
	plain.Parent = character
	return function()
		updates[worn] = nil
		if AuraFx.worns[character] == worn then
			AuraFx.worns[character] = nil
		end
		plain:Destroy()
		model:Destroy()
	end
end

local function step(dt: number)
	local camera = workspace.CurrentCamera.CFrame
	local now = os.clock()
	for worn, update in updates do
		local shown = worn.model.Parent ~= nil
		local offset = worn.root.Position - camera.Position
		local distance = offset.Magnitude
		local far = if Quality.spares(worn.character) then LOW_DISTANCE else MAX_DISTANCE
		local wanted = worn.character.Parent ~= nil and distance < (if shown then far + MARGIN else far)
		if wanted then
			-- Une emote montre ses propres objets, au même endroit : ceux de l'aura attendent. À l'entraînement, le joueur
			-- grandit et s'allonge au milieu de ses poids : seules les particules et la cape restent.
			local owner = Players:GetPlayerFromCharacter(worn.character)
			local training = owner ~= nil and owner:GetAttribute("ExerciseSince") ~= nil
			local parent = if worn.hidden or training then nil else worn.character
			if worn.model.Parent ~= parent then
				worn.model.Parent = parent
			end
			if not worn.hidden and camera.LookVector:Dot(offset) > -BEHIND then
				local ok, problem = (pcall :: any)(update, now, dt)
				if not ok then -- une aura abîmée ne fige pas celles des autres
					warn(`[AuraFx] {worn.character.Name} : {problem}`)
					updates[worn] = nil
					worn.model.Parent = nil
				end
			end
		elseif shown then
			worn.model.Parent = nil
		end
	end
end

function AuraFx.start()
	RunService.PreRender:Connect(step)
end

return AuraFx
