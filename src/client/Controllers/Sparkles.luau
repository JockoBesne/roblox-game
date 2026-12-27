--!strict
-- Petites étoiles d'interface (les ParticleEmitter ne se dessinent pas dans un écran) : des images de la planche de
-- Controllers/XPBar, animées par TweenService.
-- - twinkle(parent, count, colors, zindex) : étoiles qui scintillent en boucle ; arrêtées quand le parent est détruit.
-- - burst(parent, at, colors, zindex, sprite?) : gerbe unique qui part d'un point (en parts du parent).
-- Pas de init/start : une boîte à outils pour les écrans (ProfileCard, Profile).

local TweenService = game:GetService("TweenService")

local Cartoon = require(script.Parent.Cartoon)
local XPBar = require(script.Parent.XPBar)

local Sparkles = {}

local BURST = 16

function Sparkles.twinkle(parent: GuiObject, count: number, colors: Cartoon.Pair, zindex: number)
	local tweens: { Tween } = {}
	for i = 1, count do
		local star = XPBar.picture(parent, XPBar.STAR, Vector2.zero, 0, zindex, colors)
		-- Suite régulière : les étoiles se répartissent sans se coller.
		star.Position = UDim2.fromScale(0.04 + 0.92 * (i * 0.7549 % 1), 0.04 + 0.92 * (i * 0.5698 % 1))
		local size = 12 + i * 7 % 13
		local info = TweenInfo.new(
			0.7 + i % 4 * 0.2,
			Enum.EasingStyle.Sine,
			Enum.EasingDirection.InOut,
			-1,
			true,
			i * 0.31 % 1.4
		)
		local tween = TweenService:Create(star, info, { Size = UDim2.fromOffset(size, size), Rotation = 90 })
		tween:Play()
		table.insert(tweens, tween)
	end
	parent.Destroying:Connect(function()
		for _, tween in tweens do
			tween:Cancel()
		end
	end)
end

function Sparkles.burst(parent: GuiObject, at: Vector2, colors: Cartoon.Pair, zindex: number, sprite: { number }?)
	local reach = math.max(parent.AbsoluteSize.Y * 0.35, 60)
	for i = 1, BURST do
		local star = XPBar.picture(parent, sprite or XPBar.STAR, Vector2.zero, 16 + i * 5 % 14, zindex, colors)
		star.Position = UDim2.fromScale(at.X, at.Y)
		local angle = i / BURST * 2 * math.pi
		local far = reach * (0.6 + i * 37 % 40 / 100)
		local tween = TweenService:Create(
			star,
			TweenInfo.new(0.6 + i % 4 * 0.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{
				Position = UDim2.new(at.X, math.cos(angle) * far, at.Y, math.sin(angle) * far),
				Size = UDim2.new(),
				Rotation = 180,
			}
		)
		tween.Completed:Once(function()
			star:Destroy()
		end)
		tween:Play()
	end
end

return Sparkles
