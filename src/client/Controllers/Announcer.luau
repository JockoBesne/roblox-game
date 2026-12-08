--!strict
-- Annonces écrites à l'écran (GAME.md, section 4, « Les annonces » : au prototype, texte seulement).
-- Affichage seulement : c'est le serveur qui décide quand annoncer quoi.
--   Announcer.show(text, duration?) : gros texte au centre, 2 s par défaut. Les annonces s'enchaînent une par une.
--   Announcer.setStatus(text?)      : petite ligne persistante en haut (ex. compte à rebours) ; nil = cachée.
-- L'interface est créée à la première utilisation.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local DEFAULT_DURATION = 2 -- secondes d'affichage d'une annonce
local MAX_DURATION = 10 -- une durée plus longue (ou infinie) bloquerait la file
local MAX_WAITING = 3 -- au-delà, l'annonce la plus ancienne en attente est oubliée (sinon elles arrivent en retard)

local POP_IN = TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local FADE_OUT = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In)

type Announcement = { text: string, duration: number }

local Announcer = {}

local bigLabel: TextLabel? = nil
local bigScale: UIScale? = nil
local statusLabel: TextLabel? = nil
local waiting: { Announcement } = {}
local playing = false

local function makeLabel(parent: Instance, name: string, maxTextSize: number): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextScaled = true
	label.Visible = false
	label.Parent = parent

	local sizeLimit = Instance.new("UITextSizeConstraint")
	sizeLimit.MaxTextSize = maxTextSize
	sizeLimit.Parent = label

	-- Contour sombre : le texte reste lisible sur le sol clair comme sur le ciel.
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.new(0, 0, 0)
	stroke.Thickness = 2
	stroke.Parent = label
	return label
end

-- Crée l'interface au premier appel, puis la réutilise (ResetOnSpawn = false : elle survit à la réapparition).
local function ensureGui(): (TextLabel, UIScale, TextLabel)
	if bigLabel and bigScale and statusLabel then
		return bigLabel, bigScale, statusLabel
	end
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	-- Un autre appel a pu créer l'interface pendant l'attente ci-dessus : pas de doublon.
	if bigLabel and bigScale and statusLabel then
		return bigLabel, bigScale, statusLabel
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "Announcer"
	gui.ResetOnSpawn = false
	-- Au-dessus du HUD et du récap : « Arène vaincue ! » reste visible quand le récap s'ouvre.
	gui.DisplayOrder = 30
	gui.Parent = playerGui

	-- Au tiers haut de l'écran : on voit encore son personnage et les balles au centre.
	local big = makeLabel(gui, "Announcement", 90)
	big.Position = UDim2.fromScale(0.5, 0.3)
	big.Size = UDim2.fromScale(0.8, 0.14)
	local scale = Instance.new("UIScale")
	scale.Parent = big

	-- Sous la barre du haut, laissée libre pour le minuteur du HUD.
	-- Hauteur 8 % : lisible sur petit téléphone ; le plafond de taille évite un texte énorme sur PC.
	local status = makeLabel(gui, "Status", 36)
	status.Position = UDim2.fromScale(0.5, 0.14)
	status.Size = UDim2.fromScale(0.6, 0.08)

	bigLabel, bigScale, statusLabel = big, scale, status
	return big, scale, status
end

-- Affiche les annonces en attente une par une, jusqu'à ce que la file soit vide.
local function playQueue()
	playing = true
	local label, scale = ensureGui()
	local stroke = label:FindFirstChildOfClass("UIStroke") :: UIStroke
	while #waiting > 0 do
		local announcement = table.remove(waiting, 1) :: Announcement
		label.Text = announcement.text
		label.TextTransparency = 0
		stroke.Transparency = 0
		scale.Scale = 0.6
		label.Visible = true
		TweenService:Create(scale, POP_IN, { Scale = 1 }):Play()

		task.wait(announcement.duration)

		-- Le contour s'efface avec le texte, sinon il resterait seul à l'écran pendant le fondu.
		TweenService:Create(stroke, FADE_OUT, { Transparency = 1 }):Play()
		local fade = TweenService:Create(label, FADE_OUT, { TextTransparency = 1 })
		fade:Play()
		fade.Completed:Wait()
		label.Visible = false
	end
	playing = false
end

function Announcer.show(text: string, duration: number?)
	-- Un texte manquant ferait planter la boucle d'affichage et bloquerait toutes les annonces suivantes.
	if typeof(text) ~= "string" or text == "" then
		return
	end
	local seconds = DEFAULT_DURATION
	if typeof(duration) == "number" and duration == duration and duration > 0 then -- duration == duration écarte NaN
		seconds = math.min(duration, MAX_DURATION)
	end
	table.insert(waiting, { text = text, duration = seconds })
	if #waiting > MAX_WAITING then
		table.remove(waiting, 1)
	end
	if not playing then
		task.spawn(playQueue)
	end
end

function Announcer.setStatus(text: string?)
	local _, _, status = ensureGui()
	if text then
		status.Text = text
		status.Visible = true
	else
		status.Visible = false
	end
end

return Announcer
