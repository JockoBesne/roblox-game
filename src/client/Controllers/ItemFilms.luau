--!strict
-- Mini-films des objets de la boutique : un mannequin porte l'objet et le joue en boucle dans sa case (les particules
-- et les traînées ne se dessinent pas dans l'interface). Un film = une planche de 1024 px, 4 colonnes × 6 rangées,
-- filmée dans Studio (art/boutique). Pas de init/start : sert à Shop, Profile et ChestOpening.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalog = require(ReplicatedStorage.Shared.Catalog)

local COLUMNS, COUNT = 4, 24
local CELL = Vector2.new(256, 170)
-- Images par seconde. Traînées et figures : au ralenti (filmées à 26 et 21), sinon l’effet passe trop vite.
local RATE: { [Catalog.Category]: number } = { Auras = 10, Trails = 14, Figures = 14, Emotes = 8 }

local FILMS: { [string]: string } = {}

local ItemFilms = {}

-- Joue le film de l'objet sur toute la surface de `parent`, jusqu'à la destruction de celui-ci. nil : pas de film.
function ItemFilms.show(parent: GuiObject, id: string, corner: UDim): ImageLabel?
	local item, film = Catalog.byId[id], FILMS[id]
	if not (item and film) then
		return nil
	end
	local label = Instance.new("ImageLabel")
	label.Name = "Film"
	label.BackgroundTransparency = 1
	label.ImageRectSize = CELL
	label.ScaleType = Enum.ScaleType.Crop
	label.Size = UDim2.fromScale(1, 1)
	label.Parent = parent
	local round = Instance.new("UICorner")
	round.CornerRadius = corner
	round.Parent = label

	local rate = RATE[item.category] or 10
	-- Traînées et figures vont de gauche à droite : un tour sur deux en miroir, le mannequin revient au lieu de sauter.
	local mirrors = item.category == "Trails" or item.category == "Figures"
	local shift = #id * 5 + string.byte(id) -- les cases ne bougent pas toutes ensemble ; fixe : un redessin ne fait rien sauter
	-- Téléphone : une planche pèse jusqu'à 4 Mo, on ne garde que celles à l'écran (et une carte de marge).
	local list = parent:FindFirstAncestorWhichIsA("ScrollingFrame")
	local function near(): boolean
		if not list then
			return true
		end
		local top, height = parent.AbsolutePosition.Y - list.AbsolutePosition.Y, parent.AbsoluteSize.Y * 2
		return top > -height and top < list.AbsoluteSize.Y + height / 2
	end
	task.spawn(function()
		while label.Parent do
			local shown = near()
			label.Image = if shown then film else ""
			if shown then
				local step = math.floor(os.clock() * rate) + shift
				local frame, flipped = step % COUNT, mirrors and step // COUNT % 2 == 1
				local origin = Vector2.new(frame % COLUMNS, frame // COLUMNS) * CELL
				label.ImageRectOffset = if flipped then origin + Vector2.new(CELL.X, 0) else origin
				label.ImageRectSize = if flipped then Vector2.new(-CELL.X, CELL.Y) else CELL
			end
			task.wait(1 / rate)
		end
	end)
	return label
end

return ItemFilms
