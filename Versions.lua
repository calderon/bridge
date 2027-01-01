--[[
Bridge: avisa de que hay una versión nueva (#246), como MapScout y Quests Tracker.
Un addon no puede conectarse a internet, así que los jugadores se avisan entre sí:
cada copia dice su versión con mensajes de addon (prefijo "BridgeV", "V\t3.9.0") a la
hermandad al entrar y al grupo al entrar y al unirse a uno; la que oye una versión más
vieja le contesta a ese jugador con la suya (susurro, una vez a cada uno). Si oye una
más nueva: una línea en el chat por sesión. Nunca se envía en combate (espera a que
acabe). BridgeAddonDB.newVersionNotice = false quita el aviso (la versión se sigue
diciendo, para que los demás se enteren).
]]

local _, ns = ...
local L = ns.L

local Versions = {}
ns.Versions = Versions

Versions.PREFIX = "BridgeV"
Versions.LOGIN_DELAY = 15 -- segundos tras entrar: ya están la hermandad y el chat
Versions.GROUP_PAUSE = 60 -- segundos entre dos mensajes al grupo

-- { mayor, menor, parche } de "3.9.0", o nil (una versión de prueba, cualquier otra cosa)
function Versions.Parse(text)
	if type(text) ~= "string" then return nil end
	local a, b, c = text:match("^(%d+)%.(%d+)%.(%d+)$")
	if not a then return nil end
	return { tonumber(a), tonumber(b), tonumber(c) }
end

-- ¿Es a más nueva que b? Como números: 3.10.0 es más nueva que 3.9.2
function Versions.Newer(a, b)
	local x, y = Versions.Parse(a), Versions.Parse(b)
	if not (x and y) then return false end
	for i = 1, 3 do
		if x[i] ~= y[i] then return x[i] > y[i] end
	end
	return false
end

-- La versión del mensaje, o nil
function Versions.Read(message)
	local version = type(message) == "string" and message:match("^V\t(.+)$")
	return version and Versions.Parse(version) and version or nil
end

local told = false -- el aviso, una vez por sesión
local answered = {} -- jugador -> true: ya le dijimos nuestra versión
local lastGroup = 0
local pending = {} -- canal -> destinatario (o true), esperando a que acabe el combate

local function Send(channel, target)
	if not (C_ChatInfo and C_ChatInfo.SendAddonMessage) then return end
	if InCombatLockdown() then
		pending[channel] = target or true
		return
	end
	pcall(C_ChatInfo.SendAddonMessage, Versions.PREFIX, "V\t" .. ns.VERSION, channel, target)
end

local function ToGroup()
	if GetTime() - lastGroup < Versions.GROUP_PAUSE then return end
	local channel = IsInGroup(LE_PARTY_CATEGORY_INSTANCE) and "INSTANCE_CHAT" or IsInRaid() and "RAID"
		or IsInGroup() and "PARTY" or nil
	if channel then
		lastGroup = GetTime()
		Send(channel)
	end
end

local function NoticeOn()
	return not (BridgeAddonDB and BridgeAddonDB.newVersionNotice == false)
end

-- Lo que dijo otra copia: más nueva, el aviso; más vieja, le contestamos con la nuestra
function Versions.Heard(message, sender)
	local version = Versions.Read(message)
	if not version then return end
	if Versions.Newer(version, ns.VERSION) then
		if not told and NoticeOn() then
			told = true
			ns.Print(L.VERSION_NEW:format(version))
		end
	elseif Versions.Newer(ns.VERSION, version) and sender and not answered[sender] then
		answered[sender] = true
		Send("WHISPER", sender)
	end
end

-- /bridge newversion <x.y.z>: como si otra copia dijera esa versión (para ver el aviso)
function Versions.Test(version)
	told = false
	Versions.Heard("V\t" .. ((version and version ~= "") and version or "99.0.0"), nil)
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("PLAYER_REGEN_ENABLED")
frame:SetScript("OnEvent", function(_, event, prefix, message, _, sender)
	if event == "PLAYER_LOGIN" then
		if not (C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix) then return end
		C_ChatInfo.RegisterAddonMessagePrefix(Versions.PREFIX)
		frame:RegisterEvent("CHAT_MSG_ADDON")
		frame:RegisterEvent("GROUP_JOINED")
		C_Timer.After(Versions.LOGIN_DELAY, function()
			if IsInGuild() then Send("GUILD") end
			ToGroup()
		end)
	elseif event == "CHAT_MSG_ADDON" then
		if prefix == Versions.PREFIX then Versions.Heard(message, sender) end
	elseif event == "GROUP_JOINED" then
		ToGroup()
	elseif event == "PLAYER_REGEN_ENABLED" then
		for channel, target in pairs(pending) do
			pending[channel] = nil
			Send(channel, target ~= true and target or nil)
		end
	end
end)
