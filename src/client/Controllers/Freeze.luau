--!strict
-- Bloque le joueur tant qu'un menu est ouvert (Controllers/Shop, SettingsMenu) : plus de déplacement ni de saut
-- (PlayerModule), et les touches du dash et des figures sont avalées (priorité au-dessus de Controllers/Dash).
-- Pas le clic gauche : il avalerait aussi les clics sur le menu.
--   local release = Freeze.hold(name, onBack?) ; release() quand le menu se ferme. onBack : B à la manette.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")

local Settings = require(script.Parent.Settings)

local Freeze = {}

local holds = 0
local controls: any = nil

function Freeze.hold(name: string, onBack: (() -> ())?): () -> ()
	if not controls then
		local playerModule = Players.LocalPlayer:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule")
		controls = (require(playerModule) :: any):GetControls()
	end
	holds += 1
	controls:Disable()
	local keys = Settings.inputs("Dash")
	table.move(Settings.inputs("Figure"), 1, 2, #keys + 1, keys)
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
			controls:Enable()
		end
	end
end

return Freeze
