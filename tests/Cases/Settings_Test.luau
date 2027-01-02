-- Tests de Shared.Util.Settings : touches permises et nettoyage des réglages (menu Réglages).
return function(t)
	local HttpService = game:GetService("HttpService")
	local Settings = require(game:GetService("ReplicatedStorage").Shared.Util.Settings)
	local expect = t.expect

	local function with(change: (any) -> ())
		local data = Settings.default()
		change(data)
		return Settings.clean(HttpService:JSONDecode(HttpService:JSONEncode(data)))
	end

	t.test("réglages par défaut : gardés tels quels", function()
		expect.deepEqual(Settings.clean(Settings.default()), Settings.default())
		expect.deepEqual(Settings.decode(HttpService:JSONEncode(Settings.default())), Settings.default())
	end)

	t.test("touches changées, permises et toutes différentes : gardées", function()
		local data = with(function(d)
			d.Keys.Forward = "Z"
			d.Keys.Jump = "T"
			d.Pad.Dash = "ButtonR1"
		end)
		expect.equal(data.Keys.Forward, "Z")
		expect.equal(data.Keys.Jump, "T")
		expect.equal(data.Pad.Dash, "ButtonR1")
	end)

	t.test("langue : une langue du menu est gardée, le reste repart sur auto", function()
		for value, kept in { fr = "fr", en = "en", auto = "auto", xx = "auto" } do
			expect.equal(
				with(function(d)
					d.Language = value
				end).Language,
				kept
			)
		end
		expect.equal(Settings.clean({ Volume = 0.5 }).Language, "auto") -- sauvegarde d'avant ce choix
		expect.equal(Settings.clean({ Language = { "fr" } }).Language, "auto")
	end)

	t.test("effets : auto, haute ou basse, le reste repart sur auto", function()
		for value, kept in { auto = "auto", high = "high", low = "low", ultra = "auto" } do
			expect.equal(
				with(function(d)
					d.Effects = value
				end).Effects,
				kept
			)
		end
		expect.equal(Settings.clean({ Volume = 0.5 }).Effects, "auto") -- sauvegarde d'avant ce choix
		expect.equal(Settings.clean({ Effects = 1 }).Effects, "auto")
	end)

	t.test("touche interdite, en double ou manquante : les touches repartent du défaut", function()
		expect.deepEqual(
			with(function(d)
				d.Keys.Dash = "Escape"
			end).Keys,
			Settings.default().Keys
		)
		expect.deepEqual(
			with(function(d)
				d.Keys.Dash = "I"
			end).Keys,
			Settings.default().Keys
		)
		expect.deepEqual(
			with(function(d)
				d.Keys.Dash = "E"
			end).Keys,
			Settings.default().Keys
		) -- = Figure
		expect.deepEqual(
			with(function(d)
				d.Keys.Menu = nil
			end).Keys,
			Settings.default().Keys
		)
		expect.deepEqual(
			with(function(d)
				d.Pad.Jump = "ButtonStart"
			end).Pad,
			Settings.default().Pad
		)
		expect.deepEqual(
			with(function(d)
				d.Pad.Jump = "ButtonB"
			end).Pad,
			Settings.default().Pad
		) -- = Dash
		-- Une partie abîmée ne touche pas aux autres.
		expect.equal(
			with(function(d)
				d.Keys.Dash = "Escape"
				d.Volume = 0.3
			end).Volume,
			0.3
		)
	end)

	t.test("volume, effets de caméra et affichage abîmés : valeur par défaut", function()
		expect.equal(
			with(function(d)
				d.Volume = 1.5
			end).Volume,
			1
		)
		expect.equal(
			with(function(d)
				d.Volume = -0.1
			end).Volume,
			1
		)
		expect.equal(Settings.clean({ Volume = 0 / 0 }).Volume, 1)
		expect.equal(
			with(function(d)
				d.CameraFx = 0
			end).CameraFx,
			0
		)
		expect.equal(
			with(function(d)
				d.CameraFx = "1"
			end).CameraFx,
			1
		)
		expect.equal(
			with(function(d)
				d.Show.Combo = false
			end).Show.Combo,
			false
		)
		expect.equal(
			with(function(d)
				d.Show.Combo = "non"
			end).Show.Combo,
			true
		)
	end)

	t.test("volume de chaque famille : gardé entre 0 et 1, sinon 1 (dont les sauvegardes d'avant)", function()
		local data = with(function(d)
			d.Mix.Music = 0
			d.Mix.Combo = 0.3
			d.Mix.Balls = 1.5
			d.Mix.Hits = "0"
			d.Mix.Intrus = 0.5
		end)
		expect.equal(data.Mix.Music, 0)
		expect.equal(data.Mix.Combo, 0.3)
		expect.equal(data.Mix.Balls, 1)
		expect.equal(data.Mix.Hits, 1)
		expect.equal(data.Mix.Intrus, nil)
		expect.deepEqual(Settings.clean({ Volume = 0.4 }).Mix, Settings.default().Mix)
		expect.deepEqual(Settings.clean({ Mix = "non" }).Mix, Settings.default().Mix)
	end)

	t.test("les réglages les plus longs passent dans SaveSettings", function()
		local data = Settings.default()
		for action in data.Keys do
			data.Keys[action] = "MouseMiddleButton"
		end
		for action in data.Pad do
			data.Pad[action] = "DPadRight"
		end
		for name in data.Mix do
			data.Mix[name] = 1 / 3
		end
		for _, name in Settings.touchButtons do
			data.Touch[name] = { -100 / 7, -100 / 7, 1.1 }
		end
		data.Effects = "high"
		data.Volume, data.CameraFx, data.Mouse = 1 / 3, 1 / 3, 1 / 3
		expect.equal(#HttpService:JSONEncode(data) <= Settings.MAX_JSON, true)
	end)

	t.test("sensibilité de la souris : gardée entre les bornes, sinon 1 (dont les sauvegardes d'avant)", function()
		for _, value in { Settings.MOUSE_MIN, 0.5, Settings.MOUSE_MAX } do
			expect.equal(
				with(function(d)
					d.Mouse = value
				end).Mouse,
				value
			)
		end
		for _, value in { 0, -1, 1000, "2" } :: { any } do
			expect.equal(
				with(function(d)
					d.Mouse = value
				end).Mouse,
				1
			)
		end
		expect.equal(Settings.clean({ Mouse = 0 / 0 }).Mouse, 1)
		expect.equal(Settings.clean({ Volume = 0.4 }).Mouse, 1)
	end)

	t.test("ancienne sauvegarde { Dash, Figure, Volume } : touches du dash et des figures gardées", function()
		local data = Settings.clean({ Dash = "Q", Figure = "R", Volume = 0.4 })
		expect.equal(data.Keys.Dash, "Q")
		expect.equal(data.Keys.Figure, "R")
		expect.equal(data.Keys.Forward, "W")
		expect.equal(data.Volume, 0.4)
		-- P est devenu la touche des réglages : échange plutôt que perte des deux touches.
		local moved = Settings.clean({ Dash = "P", Figure = "E" })
		expect.equal(moved.Keys.Dash, "P")
		expect.equal(moved.Keys.Menu, "LeftShift")
	end)

	t.test("sauvegarde d'avant les emotes : touches du joueur gardées, l'emote prend une touche libre", function()
		local data = with(function(d)
			d.Keys.Emote, d.Pad.Emote = nil, nil
			d.Keys.Jump = "G"
			d.Pad.Interact = "DPadDown"
		end)
		expect.equal(data.Keys.Jump, "G")
		expect.equal(data.Keys.Emote, "H")
		expect.equal(data.Pad.Interact, "DPadDown")
		expect.equal(data.Pad.Emote, "DPadLeft")
	end)

	t.test("souris : clic gauche et molette permis, sauf pour parler ; clic droit (caméra) refusé", function()
		expect.equal(Settings.allowed("Keys", "Figure", "MouseLeftButton"), true)
		expect.equal(Settings.allowed("Keys", "Jump", "MouseMiddleButton"), true)
		expect.equal(Settings.allowed("Keys", "Interact", "MouseLeftButton"), false)
		expect.equal(Settings.allowed("Keys", "Dash", "MouseRightButton"), false)
		expect.equal(Settings.allowed("Keys", "Dash", "Two"), true)
		expect.equal(Settings.allowed("Keys", "Dash", "Escape"), false)
	end)

	t.test("croix de la manette : seulement pour parler, les réglages et l'emote", function()
		expect.equal(Settings.allowed("Pad", "Dash", "DPadLeft"), false)
		expect.equal(Settings.allowed("Pad", "Interact", "DPadLeft"), true)
		local pad = Settings.default().Pad
		expect.equal(Settings.assign("Pad", pad, "Dash", "DPadUp"), false) -- croix interdite pour le dash
		expect.equal(Settings.assign("Pad", pad, "Menu", "ButtonB"), false) -- l'échange donnerait la croix au dash
		expect.equal(pad.Dash, "ButtonB")
	end)

	t.test("boutons tactiles déplacés : gardés s'ils sont raisonnables, sinon à leur place", function()
		local data = with(function(d)
			d.Touch = { Jump = { -2, 0.5 }, Dash = { 999, 0 }, Figure = { "a", 1 }, Autre = { 1, 1 } }
		end)
		expect.deepEqual(data.Touch, { Jump = { -2, 0.5 } })
	end)

	t.test("taille des boutons tactiles : gardée entre les bornes, sinon celle d'origine", function()
		local data = with(function(d)
			d.Touch = { Jump = { 0, 0, 1.5 }, Dash = { 1, 1, 50 }, Figure = { 1, 1, 0 }, Emote = { 1, 1, "2" } }
		end)
		expect.deepEqual(data.Touch, { Jump = { 0, 0, 1.5 }, Dash = { 1, 1 }, Figure = { 1, 1 }, Emote = { 1, 1 } })
	end)

	t.test("valeurs qui ne sont pas des réglages : défaut, sans erreur", function()
		expect.deepEqual(Settings.decode(nil), Settings.default())
		expect.deepEqual(Settings.decode("pas du json"), Settings.default())
		expect.deepEqual(Settings.decode('"texte"'), Settings.default())
		expect.deepEqual(Settings.clean(42), Settings.default())
	end)
end
