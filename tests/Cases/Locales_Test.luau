-- Tests de ReplicatedStorage.Shared.Locales : chaque traduction correspond à un texte du jeu et garde ses %d et %s.
return function(t)
	local Shared = game:GetService("ReplicatedStorage").Shared
	local L = require(Shared.Util.Localization)
	local Settings = require(Shared.Util.Settings)
	local expect = t.expect

	local sources: { [string]: string } = {}
	for prefix, texts in require(Shared.TextSources) do
		L.map(texts, function(key, source)
			sources[key] = source
			return source
		end, prefix)
	end

	for _, language in Settings.languages do
		if language ~= "auto" and language ~= "en" then
			t.test(`{language} : clés connues, mêmes %d et %s que l'anglais`, function()
				local wrong = {}
				for key, text in require(Shared.Locales[language]) do
					local texts = { [key] = sources[key] }
					L.apply(texts, function()
						return text
					end)
					if texts[key] ~= text then
						table.insert(wrong, key)
					end
				end
				expect.deepEqual(wrong, {})
			end)

			t.test(`{language} : a un nom dans le menu`, function()
				expect.equal(type(Settings.languageNames[language]), "string")
			end)
		end
	end
end
