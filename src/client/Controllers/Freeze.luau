--!strict
-- Bloque le joueur tant qu'un menu est ouvert (Controllers/Shop, SettingsMenu) : plus de déplacement ni de saut
-- (contexte de Roblox coupé avec l'Input Action System, sinon PlayerModule), et les touches du dash et des figures
-- sont avalées (priorité au-dessus de Controllers/Dash).
-- Pas le clic gauche : il avalerait aussi les clics sur le menu. Les invites (vendeur, touche F) sont coupées.
--   local release = Freeze.hold(name, onBack?) ; release() quand le menu se ferme. onBack : B à la manette.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")

local Settings = require(script.Parent.Settings)

local Freeze = {}

local holds = 0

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

function Freeze.hold(name: string, onBack: (() -> ())?): () -> ()
	holds += 1
	move(false)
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
	return function()
		if released then
			return
		end
		released = true
		ContextActionService:UnbindAction(name)
		holds -= 1
		if holds == 0 then
			move(true)
			ProximityPromptService.Enabled = true
		end
	end
end

return Freeze
