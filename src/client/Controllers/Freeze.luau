--!strict
-- Bloque le joueur tant qu'un menu est ouvert (Controllers/Shop, SettingsMenu) : plus de déplacement ni de saut
-- (contexte de Roblox coupé avec l'Input Action System, sinon PlayerModule), et les touches du dash et des figures
-- sont avalées (priorité au-dessus de Controllers/Dash).
-- Les boutons tactiles (saut, dash, figure) sont cachés : sinon on les voit dans le trou de la boutique et du vestiaire.
-- Pareil pendant l'exercice de l'arène libre (attribut ExerciseSince) : le personnage est figé.
-- Pas le clic gauche : il avalerait aussi les clics sur le menu. Les invites (vendeur, touche F) sont coupées.
--   Freeze.held() : un menu est ouvert.
--   Freeze.freeStick(gui) : à la fermeture d'un écran, rend le stick de la manette au personnage.
--   Freeze.select(gui, delay, still) : à la manette, choisit le premier bouton d'un écran qui s'ouvre.
--   local release = Freeze.hold(name, onBack?) ; release() quand le menu se ferme. onBack : B à la manette,
--   Échap au clavier. window (3e argument) : à la manette, son premier bouton est sélectionné à l'ouverture.

local ContextActionService = game:GetService("ContextActionService")
local GamepadService = game:GetService("GamepadService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local UserInputService = game:GetService("UserInputService")

local Settings = require(script.Parent.Settings)

local Freeze = {}

local holds = 0
local backs: { { onBack: (() -> ())? } } = {} -- menus ouverts, le dernier est au-dessus

-- Coupe (false) ou rend (true) le déplacement et le saut. Avec l'Input Action System, le contexte des scripts de
-- Roblox ; sinon les anciens contrôles (PlayerModule:GetControls), qui n'existent pas avec l'Input Action System.
local function move(enabled: boolean)
	local context = Settings.characterContext()
	if context then
		context.Enabled = enabled
		return
	end
	local scripts = Players.LocalPlayer:FindFirstChild("PlayerScripts")
	local playerModule = scripts and scripts:FindFirstChild("PlayerModule")
	if not playerModule then
		return -- scripts de contrôle pas encore prêts : rien à couper
	end
	local controls = (require(playerModule) :: any):GetControls()
	if enabled then
		controls:Enable()
	else
		controls:Disable()
	end
end

-- Écrans créés par Roblox : TouchGui (manette tactile, saut) et ContextActionGui (dash, figure). Absents sur ordinateur.
local function touchButtons(visible: boolean)
	local playerGui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	for _, name in { "TouchGui", "ContextActionGui" } do
		local gui = playerGui and playerGui:FindFirstChild(name)
		if gui and gui:IsA("ScreenGui") then
			gui.Enabled = visible
		end
	end
end

-- Remet tout en accord avec les menus ouverts et l'exercice en cours.
local function apply()
	local free = holds == 0
	local training = Players.LocalPlayer:GetAttribute("ExerciseSince") ~= nil
	move(free and not training)
	touchButtons(free and not training)
end

function Freeze.start()
	local training = Players.LocalPlayer:GetAttribute("ExerciseSince") ~= nil -- le serveur a pu le lancer avant ce script
	if training then
		apply()
	end
	Players.LocalPlayer:GetAttributeChangedSignal("ExerciseSince"):Connect(function()
		local now = Players.LocalPlayer:GetAttribute("ExerciseSince") ~= nil
		if now ~= training then -- l'attribut change aussi à chaque répétition
			training = now
			apply()
		end
	end)
	local function again()
		if training then
			apply()
		end
	end
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(again)
	-- Échap appartient à Roblox : il ouvre toujours son menu, sans pouvoir être bloqué. On ferme donc notre fenêtre en même
	-- temps (#435). Clavier seulement : à la souris ou au doigt, ouvrir le menu de Roblox ne doit rien fermer.
	GuiService.MenuOpened:Connect(function()
		local top = backs[#backs]
		local keyboard = UserInputService:IsKeyDown(Enum.KeyCode.Escape)
			or UserInputService:GetLastInputType() == Enum.UserInputType.Keyboard
		if top and top.onBack and keyboard then
			top.onBack()
		end
	end)
	Settings.changed.connect(again) -- émis aussi quand le contexte de Roblox arrive, après le début de l'exercice
end

function Freeze.held(): boolean
	return holds > 0
end

-- Curseur de la manette (R3) : ouvert, il garde le stick. Laissé si un menu est ouvert ou pendant l'exercice.
local function closeCursor()
	if holds == 0 and Players.LocalPlayer:GetAttribute("ExerciseSince") == nil then
		GamepadService:DisableGamepadCursor()
	end
end

-- À appeler avant de désactiver ou de détruire les boutons de `gui` : si l'un d'eux est sélectionné, Roblox sélectionne
-- sinon le bouton voisin, et le stick navigue dans l'écran au lieu de faire courir.
function Freeze.freeStick(gui: Instance)
	local selected = GuiService.SelectedObject
	if selected and selected:IsDescendantOf(gui) then
		GuiService.SelectedObject = nil
	end
	closeCursor()
end

-- Manette : sélectionne le premier bouton de `gui` au bout de `delay` s, si `still()` est vrai. Attendre que la fenêtre
-- soit ouverte : Roblox ne choisit qu'un bouton visible à l'écran.
function Freeze.select(gui: GuiObject, delay: number, still: () -> boolean)
	task.delay(delay, function()
		local chosen = GuiService.SelectedObject
		if
			still()
			and UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
			and not GamepadService.GamepadCursorEnabled -- son curseur suffit
			and not (chosen and chosen:IsDescendantOf(gui))
		then
			if gui:IsA("GuiButton") then
				GuiService.SelectedObject = gui
			else
				GuiService:Select(gui)
			end
		end
	end)
end

function Freeze.hold(name: string, onBack: (() -> ())?, window: GuiObject?): () -> ()
	holds += 1
	local entry = { onBack = onBack }
	table.insert(backs, entry)
	apply()
	ProximityPromptService.Enabled = false
	-- Pas les boutons de la souris : les clics vont au menu (son voile couvre tout l'écran).
	local keys = {}
	for _, action in { "Dash", "Figure" } do
		for _, input in Settings.inputs(action) do
			if input.EnumType == Enum.KeyCode then
				table.insert(keys, input)
			end
		end
	end
	table.insert(keys, Enum.KeyCode.ButtonB) -- toujours, même si le dash n'est plus sur B : B ferme le menu
	ContextActionService:BindActionAtPriority(name, function(_, state, input)
		if onBack and input.KeyCode == Enum.KeyCode.ButtonB and state == Enum.UserInputState.Begin then
			task.defer(onBack)
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value + 1, table.unpack(keys))

	local released = false
	if window then
		Freeze.select(window, 0.3, function()
			return not released and backs[#backs] == entry
		end)
	end
	return function()
		if released then
			return
		end
		released = true
		ContextActionService:UnbindAction(name)
		holds -= 1
		table.remove(backs, table.find(backs, entry))
		apply()
		if holds == 0 then
			ProximityPromptService.Enabled = true
			closeCursor()
		end
	end
end

return Freeze
