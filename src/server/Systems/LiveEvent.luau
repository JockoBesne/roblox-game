--!strict
-- Prochain évènement, pour le panneau d'infos du hub (#175). Il se règle en direct sur le Creator Hub (Configs), sans
-- republier le jeu : EventName (texte), EventStart et EventEnd (dates en texte, "2027-01-09T19:00:00+01:00" = 19 h
-- à Paris en hiver, +02:00 en été).
-- Le serveur les recopie en attributs de ReplicatedStorage (voir Shared/Types). Réglage absent ou faux : pas d'évènement.

local ConfigService = game:GetService("ConfigService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RETRY = 60 -- secondes avant de redemander les réglages si Roblox ne répond pas
local MAX_NAME = 40 -- caractères : au-delà, le nom ne tient plus sur le panneau

export type Event = { name: string, start: number, stop: number }

local LiveEvent = { Place = "Hub" }

local function seconds(date: unknown): number?
	if type(date) ~= "string" then
		return nil
	end
	local ok, time = pcall(DateTime.fromIsoDate, date)
	return if ok and time then time.UnixTimestamp else nil
end

-- L'évènement réglé ; nil s'il n'y en a pas. Le second résultat dit ce qui est faux.
function LiveEvent.parse(name: unknown, start: unknown, stop: unknown): (Event?, string?)
	if name == nil or (type(name) == "string" and not name:find("%S")) then
		return nil, nil
	end
	if type(name) ~= "string" or (utf8.len(name) or math.huge) > MAX_NAME then
		return nil, `EventName : un texte de {MAX_NAME} caractères au plus`
	end
	local from, to = seconds(start), seconds(stop)
	if not from or not to then
		return nil, "EventStart et EventEnd : des dates comme 2027-01-09T19:00:00+01:00"
	end
	if to <= from then
		return nil, "EventEnd doit être après EventStart"
	end
	return { name = name, start = from, stop = to }, nil
end

local function apply(config: ConfigSnapshot)
	local event, problem =
		LiveEvent.parse(config:GetValue("EventName"), config:GetValue("EventStart"), config:GetValue("EventEnd"))
	if problem then
		warn(`[LiveEvent] évènement ignoré. {problem}`)
	end
	ReplicatedStorage:SetAttribute("EventStart", if event then event.start else 0)
	ReplicatedStorage:SetAttribute("EventEnd", if event then event.stop else 0)
	ReplicatedStorage:SetAttribute("EventName", if event then event.name else "")
end

function LiveEvent.init()
	ReplicatedStorage:SetAttribute("EventStart", 0)
	ReplicatedStorage:SetAttribute("EventEnd", 0)
	ReplicatedStorage:SetAttribute("EventName", "")
end

function LiveEvent.start()
	while true do
		local ok, result = pcall(function()
			return ConfigService:GetConfigAsync()
		end)
		if ok and result.Error == Enum.ConfigSnapshotErrorState.None then
			result.UpdateAvailable:Connect(function()
				result:Refresh()
				apply(result)
			end)
			apply(result)
			return
		end
		warn(`[LiveEvent] réglages en direct indisponibles : {if ok then result.Error.Name else result}`)
		task.wait(RETRY)
	end
end

return LiveEvent
