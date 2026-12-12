--!strict
-- Fait clignoter en blanc les personnages invincibles après une touche (attribut InvincibleUntil du Player,
-- en temps serveur), pour tous les joueurs. Affichage seulement : c'est le serveur qui décide des touches.

local Players = game:GetService("Players")

local BLINK = 0.1 -- secondes entre deux clignotements

local HitFlash = { Place = "Match" } -- partie seulement (Shared/Bootstrap)

local function flash(player: Player)
	local untilTime = player:GetAttribute("InvincibleUntil")
	local character = player.Character
	if typeof(untilTime) ~= "number" or not character or workspace:GetServerTimeNow() >= untilTime then
		return
	end
	local highlight = Instance.new("Highlight")
	highlight.FillColor = Color3.new(1, 1, 1)
	highlight.FillTransparency = 0.3
	highlight.OutlineTransparency = 1
	highlight.Parent = character
	task.spawn(function()
		-- S'arrête à la fin de l'invincibilité, ou si une nouvelle touche la relance (un autre clignotement prend
		-- le relais) ou si le personnage disparaît.
		while
			workspace:GetServerTimeNow() < untilTime
			and player:GetAttribute("InvincibleUntil") == untilTime
			and highlight.Parent
		do
			highlight.Enabled = not highlight.Enabled
			task.wait(BLINK)
		end
		highlight:Destroy()
	end)
end

local connections: { [Player]: RBXScriptConnection } = {}

local function watch(player: Player)
	connections[player] = player:GetAttributeChangedSignal("InvincibleUntil"):Connect(function()
		flash(player)
	end)
end

function HitFlash.start()
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(function(player)
		local connection = connections[player]
		if connection then
			connection:Disconnect()
			connections[player] = nil
		end
	end)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
end

return HitFlash
