--!strict
-- Rangé par poser_animees.py dans le fichier lu par Studio. Joue l'emote pas à pas (30 images par seconde) et imprime dans le
-- journal la place du corps, des pièces et des supports : voir_emote.py en fait une planche, sans capture.
-- Rend la marque du relevé, l'écart entre les pieds et la tête du dragon (0 pour les autres emotes) et les pièces qui sautent.
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local params = HttpService:JSONDecode(require(script.Parent.params) :: string)
local Emote = require(game.ServerStorage.AnimationsEmote[params.module]) :: any -- là où sont les animations

return function(rig: Model, moments: { number }, saut: number?): string
	rig:SetAttribute("Boucle", nil) -- arrête l'aperçu en cours
	task.wait(0.1)
	local s = Emote.monter(rig)
	local centre: CFrame = s.racine.CFrame * s.sousPieds
	local function arrondi(x: number): number
		return math.round(x * 1000) / 1000
	end
	local function place(c: CFrame): { number }
		local q = { centre:ToObjectSpace(c):GetComponents() }
		for i, v in q do
			q[i] = arrondi(v)
		end
		return q
	end
	local suite, vues, sauts, avant, ecart, dt = {}, {}, {}, {}, 0, 1 / 30
	local pieds: { any } = { rig:FindFirstChild("LeftFoot"), rig:FindFirstChild("RightFoot") }
	for i = 1, 600 do
		RunService.Heartbeat:Wait()
		local tour = s.e
		Emote.avancer(s, dt, 100 + i * dt)
		if s.e < tour then
			break
		end
		local liste, suivis, style, fils = Emote.releve(s)
		local ligne: { [string]: any } = { e = arrondi(s.e), Torse = place(s.racine.Parent.UpperTorso.CFrame) }
		for nom, c in suivis do
			ligne[nom] = place(c)
		end
		table.insert(suite, ligne)
		local pieces = {}
		for _, p in liste do
			if p.Transparency < 1 then
				local t = if p:IsA("MeshPart") then p.Size / p.MeshSize else p.Size
				pieces[p.Name] = { place(p.CFrame), { arrondi(t.X), arrondi(t.Y), arrondi(t.Z) } }
				local d = (p.Position - (avant[p] or p.Position)).Magnitude
				if d > (saut or 1.2) then
					table.insert(sauts, ("%.2f %s %.1f"):format(s.e, p.Name, d))
				end
				avant[p] = p.Position
			else
				avant[p] = nil
			end
		end
		if Emote.appui and s.e > Emote.TEMPS.montee + 0.35 and s.e < Emote.TEMPS.pose then
			local semelles = (pieds[1].Position + pieds[2].Position) / 2 - Vector3.new(0, pieds[1].Size.Y / 2, 0)
			ecart = math.max(ecart, (semelles - Emote.appui(s)).Magnitude)
		end
		if moments[#vues + 1] and s.e >= moments[#vues + 1] then
			local corps = {}
			for _, p in rig:GetChildren() do
				if p:IsA("BasePart") and p ~= s.racine then
					corps[p.Name] = { place(p.CFrame), { arrondi(p.Size.X), arrondi(p.Size.Y), arrondi(p.Size.Z) } }
				end
			end
			table.insert(vues, { e = arrondi(s.e), corps = corps, pieces = pieces, style = style, fils = fils })
		end
	end
	local texte = HttpService:JSONEncode({ emote = params.module, vues = vues, suite = suite })
	local marque, n = "RELEVE" .. os.time(), math.ceil(#texte / 850)
	for i = 1, n do
		print(("%s|%04d|%s"):format(marque, i, texte:sub((i - 1) * 850 + 1, i * 850)))
		if i % 40 == 0 then
			task.wait()
		end
	end
	print(("%sFIN|%d|%d"):format(marque, n, #texte))
	return ("%s : %d vues, écart pieds-tête %.3f, sauts %d %s"):format(
		marque,
		#vues,
		ecart,
		#sauts,
		table.concat(sauts, ", ", 1, math.min(#sauts, 20))
	)
end
