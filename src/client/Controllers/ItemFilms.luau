--!strict
-- Mini-films des objets de la boutique : un mannequin porte l'objet et le joue en boucle dans sa case (les particules
-- et les traînées ne se dessinent pas dans l'interface). Un film = une planche de 1024 px, 4 colonnes × 6 rangées,
-- filmée dans Studio (art/boutique). Pas de init/start : sert à Shop, Profile et ChestOpening.

local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalog = require(ReplicatedStorage.Shared.Catalog)

local COLUMNS, COUNT = 4, 24
local CELL = Vector2.new(256, 170)
-- Images par seconde. Traînées et figures : au ralenti (filmées à 26 et 21), sinon l’effet passe trop vite.
local RATE: { [Catalog.Category]: number } = { Auras = 10, Trails = 14, Figures = 14, Emotes = 8 }

local FILMS: { [string]: string } = {
	AboveYou = "rbxassetid://118884115178205",
	AbyssCall = "rbxassetid://109323743099380",
	AuraFarmer = "rbxassetid://136804817928259",
	BBoy = "rbxassetid://114206737422840",
	BassDrop = "rbxassetid://88430919607771",
	BattleAura = "rbxassetid://118016297300430",
	BlackIce = "rbxassetid://89602462130680",
	Chainbound = "rbxassetid://100838931058457",
	Clap = "rbxassetid://135844387370693",
	CleanCut = "rbxassetid://93366311464025",
	CosmicHaze = "rbxassetid://93181570789828",
	CrashDummy = "rbxassetid://85872452014899",
	DontLookBack = "rbxassetid://123348105401158",
	Downpour = "rbxassetid://81576090197450",
	DustOff = "rbxassetid://119172912119394",
	Eclipse = "rbxassetid://133437033582038",
	EclipseAura = "rbxassetid://75683530107569",
	EmberDrift = "rbxassetid://112793930576469",
	Facepalm = "rbxassetid://114914510308813",
	FlameStreak = "rbxassetid://86965876495409",
	FreeRunner = "rbxassetid://136023735654513",
	FrostAura = "rbxassetid://78420236512426",
	GhostFog = "rbxassetid://101134635245210",
	HeroLanding = "rbxassetid://80964638935490",
	HypeHorn = "rbxassetid://88476853721846",
	IceBreaker = "rbxassetid://80307323364427",
	InkStroke = "rbxassetid://99924095321031",
	Interference = "rbxassetid://89416991017681",
	JadeDragon = "rbxassetid://78648265809755",
	Jawline = "rbxassetid://79187114287540",
	JungleTwister = "rbxassetid://79370867339042",
	KingsAura = "rbxassetid://75805090232918",
	LetsGo = "rbxassetid://77975774486760",
	LiveWire = "rbxassetid://140532306143118",
	LivingInk = "rbxassetid://75081362118381",
	LuckySpark = "rbxassetid://117491131741527",
	MartialSpirit = "rbxassetid://129163764258633",
	NineTails = "rbxassetid://81988851257508",
	Overcharged = "rbxassetid://81366856627525",
	Overheat = "rbxassetid://140652670357999",
	PeaceSign = "rbxassetid://73469632071338",
	PerfectTen = "rbxassetid://118389921838399",
	PetalStorm = "rbxassetid://118950567978846",
	PhantomStep = "rbxassetid://113380644374014",
	PowerUp = "rbxassetid://87372810879708",
	PrimaDonna = "rbxassetid://75747540573584",
	Puppeteer = "rbxassetid://128869109951300",
	RavenMoon = "rbxassetid://77899984959180",
	Sagittarius = "rbxassetid://92362285288704",
	SakuraTwister = "rbxassetid://91343351883273",
	SeaSpray = "rbxassetid://137250885960184",
	Shinobi = "rbxassetid://124740466564264",
	Showstopper = "rbxassetid://87648641623167",
	Sirocco = "rbxassetid://131503060369121",
	SkySurfer = "rbxassetid://77624348631184",
	SoulFire = "rbxassetid://111887247945840",
	SpiritGlow = "rbxassetid://137379813836759",
	StadiumWave = "rbxassetid://76767012687345",
	Static = "rbxassetid://84865419500558",
	ThousandCuts = "rbxassetid://125659120495466",
	ThunderGod = "rbxassetid://74077116573225",
	TigerInstinct = "rbxassetid://135775277982373",
	Timekeeper = "rbxassetid://133492583964005",
	TooCool = "rbxassetid://137172960152867",
	ToxicCloud = "rbxassetid://91714267817604",
	Untouchable = "rbxassetid://105158221458739",
	VillainArc = "rbxassetid://113129971745088",
	Wildfire = "rbxassetid://116035850656401",
	WindRush = "rbxassetid://106329785571494",
	Wisps = "rbxassetid://76555950570186",
	ZenMist = "rbxassetid://105089634520240",
	ZeroGravity = "rbxassetid://75198446728008",
}

-- Image fixe de chaque objet, visible tout de suite : deux planches légères, 6 colonnes × 9 rangées, dans cet ordre
-- (nouvel objet : à la fin ; art/boutique/affiches.py).
local POSTERS = { "rbxassetid://96978133644124", "rbxassetid://122717362966382" }
local POSTER_COLUMNS, POSTER_COUNT, POSTER_CELL = 6, 54, Vector2.new(170, 113)
local POSTER_ORDER = string.split(
	"AboveYou AbyssCall AuraFarmer BBoy BassDrop BattleAura BlackIce Chainbound Clap CleanCut CosmicHaze "
		.. "CrashDummy DontLookBack Downpour DustOff Eclipse EclipseAura EmberDrift Facepalm FlameStreak FreeRunner "
		.. "FrostAura GhostFog HeroLanding HypeHorn IceBreaker InkStroke Interference JadeDragon Jawline "
		.. "JungleTwister KingsAura LetsGo LiveWire LivingInk LuckySpark MartialSpirit NineTails Overcharged Overheat "
		.. "PeaceSign PerfectTen PetalStorm PhantomStep PowerUp PrimaDonna Puppeteer RavenMoon Sagittarius "
		.. "SakuraTwister SeaSpray Shinobi Showstopper Sirocco SkySurfer SoulFire SpiritGlow StadiumWave Static "
		.. "ThousandCuts ThunderGod TigerInstinct Timekeeper TooCool ToxicCloud Untouchable VillainArc Wildfire "
		.. "WindRush Wisps ZenMist ZeroGravity",
	" "
)

local ItemFilms = {}

-- Une image ratée n'est jamais redemandée par Roblox : à chaque échec, on change son adresse, ce qui relance le téléchargement.
local RETRY = 3 -- s avant le deuxième essai, puis de plus en plus (30 au plus)
local tries: { [string]: number } = {}
local failedAt: { [string]: number } = {}

local function address(image: string): string
	local try = tries[image]
	local number = string.match(image, "%d+")
	return if try and number then `https://www.roblox.com/asset/?id={number}&try={try}` else image
end

-- À appeler régulièrement tant que l'image est attendue ; renvoie l'adresse à afficher.
local function wanted(image: string): string
	local status = ContentProvider:GetAssetFetchStatus(address(image))
	if status == Enum.AssetFetchStatus.Failure or status == Enum.AssetFetchStatus.TimedOut then
		local since = failedAt[image]
		if not since then
			failedAt[image] = os.clock()
		elseif os.clock() - since >= RETRY * math.min((tries[image] or 0) + 1, 10) then
			failedAt[image] = nil
			tries[image] = (tries[image] or 0) + 1
		end
	end
	return address(image)
end

-- Télécharge tout d'avance, dans l'ordre de la boutique et un film à la fois : les images fixes, puis les films. Ce qui a raté
-- est redemandé jusqu'à ce que ça marche. Appelé par la boutique au hub.
function ItemFilms.preload()
	local queue = table.clone(POSTERS)
	for _, category in Catalog.categories do
		for _, item in Catalog.all do
			if item.category == category and FILMS[item.id] then
				table.insert(queue, FILMS[item.id])
			end
		end
	end
	while #queue > 0 do
		local missed = {}
		for _, image in queue do
			local photo = Instance.new("ImageLabel")
			photo.Image = wanted(image)
			ContentProvider:PreloadAsync({ photo })
			if ContentProvider:GetAssetFetchStatus(photo.Image) ~= Enum.AssetFetchStatus.Success then
				table.insert(missed, image)
			end
		end
		queue = missed
		task.wait(RETRY)
	end
end

-- Joue le film de l'objet sur toute la surface de `parent`, jusqu'à la destruction de celui-ci, par-dessus son image fixe, qui
-- se voit tant qu'il n'est pas chargé. nil : pas de film.
function ItemFilms.show(parent: GuiObject, id: string, corner: UDim): ImageLabel?
	local item, film = Catalog.byId[id], FILMS[id]
	if not (item and film) then
		return nil
	end
	local function layer(name: string, on: GuiObject, cell: Vector2): ImageLabel
		local label = Instance.new("ImageLabel")
		label.Name = name
		label.BackgroundTransparency = 1
		label.ImageRectSize = cell
		label.ScaleType = Enum.ScaleType.Crop
		label.Size = UDim2.fromScale(1, 1)
		label.Parent = on
		local round = Instance.new("UICorner")
		round.CornerRadius = corner
		round.Parent = label
		return label
	end
	local poster = layer("Poster", parent, POSTER_CELL)
	local place = (table.find(POSTER_ORDER, id) or 0) - 1
	local sheet = if place >= 0 then POSTERS[place // POSTER_COUNT + 1] else nil
	local cell = place % POSTER_COUNT
	poster.ImageRectOffset = Vector2.new(cell % POSTER_COLUMNS, cell // POSTER_COLUMNS) * POSTER_CELL
	local label = layer("Film", poster, CELL)

	local rate = RATE[item.category] or 10
	-- Traînées et figures vont de gauche à droite : un tour sur deux en miroir, le mannequin revient au lieu de sauter.
	local mirrors = item.category == "Trails" or item.category == "Figures"
	local shift = #id * 5 + string.byte(id) -- les cases ne bougent pas toutes ensemble ; fixe : un redessin ne fait rien sauter
	-- Téléphone : une planche pèse jusqu'à 4 Mo, on ne garde que celles à l'écran (et une carte de marge).
	local list = parent:FindFirstAncestorWhichIsA("ScrollingFrame")
	local function near(): boolean
		if not list then
			return true
		end
		local top, height = parent.AbsolutePosition.Y - list.AbsolutePosition.Y, parent.AbsoluteSize.Y * 2
		return top > -height and top < list.AbsoluteSize.Y + height / 2
	end
	task.spawn(function()
		while label.Parent do
			local shown = near()
			if shown and sheet then
				poster.Image = wanted(sheet)
			end
			label.Image = if shown then wanted(film) else ""
			if shown then
				local step = math.floor(os.clock() * rate) + shift
				local frame, flipped = step % COUNT, mirrors and step // COUNT % 2 == 1
				local origin = Vector2.new(frame % COLUMNS, frame // COLUMNS) * CELL
				label.ImageRectOffset = if flipped then origin + Vector2.new(CELL.X, 0) else origin
				label.ImageRectSize = if flipped then Vector2.new(-CELL.X, CELL.Y) else CELL
			end
			task.wait(1 / rate)
		end
	end)
	return poster
end

return ItemFilms
