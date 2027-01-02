--!strict
-- Fenêtre « What's new » du hub (Controllers/WhatsNewMenu), à tenir à chaque mise à jour, comme un journal :
-- - updates : la plus récente en premier. `day` : « 2027-01-09 », affiché dans la langue du joueur (facultatif).
-- - items : ids de Shared/Catalog, en vente contre des pièces ; le premier est montré en grand, six autres au plus.
-- - soon : ce qu'on annonce ; trois au plus. `icon` : un pictogramme de Controllers/HubButtons.
-- Textes en anglais, traduits par leur id (Shared/TextSources) : un id ne se réutilise jamais pour autre chose.

export type Kind = "New" | "Better" | "Fixed"
export type Line = { id: string, kind: Kind, description: string }
export type Update = { id: string, name: string, description: string, day: string?, lines: { Line } }
export type Soon = { id: string, name: string, description: string, icon: string, color: "Blue" | "Violet" | "Green" }

local updates: { Update } = {
	{
		id = "V1",
		name = "UPDATE 1.0",
		description = "Second chance, arena music and double AFK XP",
		lines = {
			{
				id = "SecondChance",
				kind = "New",
				description = "Second chance: get back up when you lose your last heart",
			},
			{ id = "Music", kind = "New", description = "Every arena has its own music" },
			{ id = "Mascot", kind = "New", description = "A giant mascot celebrates every wave in the Stadium" },
			{ id = "AfkXp", kind = "Better", description = "Double XP in AFK FARM, in all five arenas" },
			{
				id = "GoldPerks",
				kind = "New",
				description = "Gold Pass: +20% XP in every match and double XP in AFK FARM",
			},
			{ id = "Volume", kind = "Better", description = "One volume slider per sound family" },
			{ id = "Gamepad", kind = "Fixed", description = "Gamepad: you can move right after picking a card" },
			{ id = "Previews", kind = "Fixed", description = "Shop previews always load" },
		},
	},
}

local items = {
	"ThunderGod",
	"SoulFire",
	"SakuraTwister",
	"Sagittarius",
	"SkySurfer",
	"TigerInstinct",
	"PowerUp",
}

local soon: { Soon } = {
	{ id = "Ball", name = "NEW BALL", description = "One more to dodge", icon = "Ball", color = "Blue" },
	{ id = "Skins", name = "BALL SKINS", description = "Coming to the shop", icon = "Shop", color = "Violet" },
	{ id = "Season", name = "NEW PASS SEASON", description = "More rewards to unlock", icon = "Pass", color = "Green" },
}

return { updates = updates, items = items, soon = soon }
