--!strict
-- Fond sonore (Config.Sounds.Background) : une musique et un bruit de lieu, au hub et dans chaque arène. Ils s'éteignent dans
-- le trou noir et reviennent avec l'arène suivante. En arène libre, la musique de l'exercice prend la place (Sounds.music).
--   Music.visit(theme) : musique et bruit de cette arène, même au hub (tuto) ; nil : retour à la normale.
--   Music.duck(seconds) : la musique s'efface un moment, pour laisser entendre un grand son.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Place = require(ReplicatedStorage.Shared.Place)
local Sounds = require(script.Parent.Sounds)

local Music = {}

local ENTER, LEAVE = 4, 1.5 -- secondes pour monter, pour s'éteindre
local DUCKED = 0.3 -- part de la musique qui reste

local player = Players.LocalPlayer
local music: string? = nil
local ambience: string? = nil
local ducks = 0
local visited: string? = nil -- arène montrée par le tuto

local function change(old: string?, new: string?): string?
	if old ~= new then
		if old then
			Sounds.loop(old, 0, LEAVE)
		end
		if new then
			Sounds.loop(new, 1, ENTER)
		end
	end
	return new
end

local function refresh()
	local place: string? = "Hub"
	local quiet = false
	if visited then
		place = visited
	elseif Place ~= "Hub" then
		local phase = ReplicatedStorage:GetAttribute("Phase")
		local arena = ReplicatedStorage:GetAttribute("Arena")
		local theme = if typeof(arena) == "number" then Config.Arena.Order[arena] else nil
		place = if theme and phase ~= nil and phase ~= "Transition" then Config.Sounds.Themes[theme] else nil
		quiet = phase == "End" or player:GetAttribute("ExerciseSince") ~= nil
	end
	music = change(music, if place and not quiet then `Musique{place}` else nil)
	ambience = change(ambience, if place then `Ambiance{place}` else nil)
end

function Music.visit(theme: string?)
	visited = if theme then Config.Sounds.Themes[theme] else nil
	refresh()
end

function Music.duck(seconds: number)
	local name = music
	if not name then
		return
	end
	ducks += 1
	local mine = ducks
	Sounds.loop(name, DUCKED, 0.2)
	task.delay(seconds, function()
		if music == name and ducks == mine then
			Sounds.loop(name, 1, 1)
		end
	end)
end

function Music.start()
	-- EndsAt est publié en dernier : Phase et Arena sont à jour.
	ReplicatedStorage:GetAttributeChangedSignal("EndsAt"):Connect(refresh)
	player:GetAttributeChangedSignal("ExerciseSince"):Connect(refresh)
	refresh()
end

return Music
