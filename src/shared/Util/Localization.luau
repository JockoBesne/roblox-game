--!strict
-- Traduction des textes (#320). Chaque texte de Texts a pour clé son chemin (« Settings.Title ») ; la table de
-- traduction du jeu (tableau de bord Roblox) les contient sous ces clés, avec {1}, {2}… à la place des %d et %s.
-- Un élément de liste qui a un `id` (succès, carte, défi) prend cet id dans sa clé, pas son rang (« Trophies.Wave5.name »),
-- et seuls ses champs name et description sont des textes. Un champ `icon` est un nom d'image, jamais
-- traduit. La liste de ce qui se traduit : Shared/TextSources.
-- Logique pure : la traduction elle-même est passée en argument.

local Localization = {}

export type Format = (key: string, args: { string }?) -> string?

local SPEC = "%%%d*[ds%%]" -- %d, %s, %02d, %%

local function encode(source: string): (string, { string })
	local args: { string } = {}
	local encoded = string.gsub(source, SPEC, function(spec: string)
		table.insert(args, spec)
		return `\{{#args}}`
	end)
	return encoded, args
end

-- Ce que string.format attend : les emplacements dans l'ordre, et aucun % en plus.
local function signature(text: string): string
	local specs = {}
	for spec in string.gmatch(text, SPEC) do
		table.insert(specs, spec)
	end
	local _, percents = string.gsub(text, "%%", "")
	return `{table.concat(specs)}:{percents}`
end

local ITEM_TEXTS = { name = true, description = true }

local function walk(node: { [any]: any }, path: string, visit: (string, string) -> string)
	local item = type(node.id) == "string"
	for k, v in node do
		local name = if type(v) == "table" and type(v.id) == "string" then v.id else k
		local key = if path == "" then tostring(name) else `{path}.{name}`
		if type(v) == "table" then
			walk(v, key, visit)
		elseif type(v) == "string" and k ~= "icon" and (not item or ITEM_TEXTS[k]) then
			node[k] = visit(key, v)
		end
	end
end

-- Remplace chaque texte par visit(clé, texte), sur place. prefix : début des clés (« Trophies »), rien pour Texts.
function Localization.map(texts: { [any]: any }, visit: (key: string, source: string) -> string, prefix: string?)
	walk(texts, prefix or "", visit)
end

-- Lignes de la table de traduction, triées par clé.
function Localization.rows(texts: { [any]: any }, prefix: string?): { { key: string, source: string } }
	local rows = {}
	walk(texts, prefix or "", function(key, source)
		table.insert(rows, { key = key, source = (encode(source)) })
		return source
	end)
	table.sort(rows, function(a, b)
		return a.key < b.key
	end)
	return rows
end

-- Remplace les textes sur place. Traduction absente ou qui casserait string.format : le texte source reste.
-- ponytail: une langue qui inverse deux %s garde la source ; emplacements nommés si ça arrive trop souvent.
function Localization.apply(texts: { [any]: any }, format: Format, prefix: string?)
	walk(texts, prefix or "", function(key, source)
		local _, args = encode(source)
		local ok, result = pcall(format, key, if #args > 0 then args else nil)
		if ok and result and result ~= "" and (#args == 0 or signature(result) == signature(source)) then
			return result
		end
		return source
	end)
end

-- Fausses traductions pour vérifier l'affichage : texte 40 % plus long ou autre écriture.
local SAMPLES = { ar = "مرحبا بكم", ja = "こんにちは世界", th = "สวัสดีชาวโลก" }

function Localization.pseudo(kind: string, source: string): string
	local sample = SAMPLES[kind]
	if sample then
		return `{source} {sample}`
	end
	return source .. string.rep("~", math.ceil((utf8.len(source) or #source) * 0.4))
end

return Localization
