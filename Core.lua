--[[
Bridge
Sistema de paradas sobre el mapa del mundo (el de Blizzard, que Leatrix Maps mejora).
Si AzerothGPS está instalado, además mantiene al día su ruta.

  * Alt + clic en el mapa o en un icono ..... añade una parada (con el nombre del icono)
  * Alt + Mayús + clic ....................... borra la ruta y va SOLO a ese punto
  * Alt + clic / arrastrar sobre una parada .. la quita / la mueve
  * Botón "Bridge" del mapa .................. modo ruta y borrar todas las paradas
  * Questie: "Establecer ruta" / "Añadir como parada" en el menú del rastreador
  * /bridge .................................. ayuda

Envío a AzerothGPS: con líneas "/way zona x y nombre" y "/agps clear". AzerothGPS no
las registra como comandos, sino que lee lo que se escribe en el chat; Bridge las
escribe ahí por ti. AzerothGPS no permite leer su ruta, así que la información solo
va de Bridge a AzerothGPS (y del aviso de llegada de su API, de vuelta).
]]

local ADDON, ns = ...
local L, W = ns.L, ns.W -- textos en el idioma del juego y palabras de los comandos (Locales.lua)

-- La versión va aquí (y no solo en el .toc) porque el juego no relee el .toc con /reload.
-- No cambiarla a mano: release-please la actualiza aquí y en Bridge.toc en cada versión.
local VERSION = "3.8.4" -- x-release-please-version
ns.VERSION = VERSION -- (Versions.lua: el aviso de versión nueva, #246)
local PIN_TEXTURE = "Interface\\AddOns\\Bridge\\Media\\pin"
local PIN_TEXTURE_HOVER = "Interface\\AddOns\\Bridge\\Media\\pin_hover"

-- Lo que habla con MapScout (más abajo: Sync, Start, Highlight, Clear). lit: las paradas
-- encendidas mientras el ratón está sobre un resultado de MapScout en ese sitio.
local MapScoutLink = { lit = {} }

-- Aspecto de un marcador: pin verde con su número
-- Ya alcanzada en el recorrido: en gris (sin color y algo transparente) hasta reiniciar
-- Encendido (hover): con el ratón encima, el destino elegido o un resultado de MapScout ahí
local function ApplyLook(icon, label, stop, number, hover)
	hover = hover or (stop ~= nil and MapScoutLink.lit[stop] == true)
	icon:SetTexture(hover and PIN_TEXTURE_HOVER or PIN_TEXTURE)
	label:SetText(number or "")
	local reached = stop and stop.reached and true or false
	icon:SetDesaturated(reached)
	icon:SetAlpha(reached and 0.6 or 1)
	label:SetAlpha(reached and 0.6 or 1)
end

local DB

-- Rutas (3.0): DB.routes (en orden) tiene la Ruta temporal (route.quick: la primera, de cada
-- personaje) y las rutas guardadas privadas. Lo que se recorre
-- es la ruta elegida en el selector del mapa (DB.chosenRoute), sea cual sea.
local DATA_VERSION = 4 -- versión de los datos guardados, para migrar en el futuro

-- Rutas compartidas con todos los personajes de la cuenta: se guardan aparte, en datos de
-- la cuenta (BridgeSharedDB), con id de texto ("s1", "s2"…) para no coincidir con las
-- privadas. La Ruta temporal nunca se comparte.
local SharedDB

-- Todas las rutas que ve este personaje: la Ruta temporal primero y después las guardadas
-- (privadas y compartidas juntas) por orden alfabético, para que una ruta no cambie de
-- sitio al compartirla o dejar de compartirla
local function AllRoutes()
	local current, saved = nil, {}
	for _, route in ipairs(DB.routes) do
		if route.quick then current = route else table.insert(saved, route) end
	end
	if SharedDB then
		for _, route in ipairs(SharedDB.routes) do table.insert(saved, route) end
	end
	table.sort(saved, function(a, b)
		local na, nb = (a.name or ""):lower(), (b.name or ""):lower()
		if na ~= nb then return na < nb end
		return tostring(a.id) < tostring(b.id)
	end)
	if current then table.insert(saved, 1, current) end
	return saved
end

-- Compartir una ruta guardada con todos tus personajes, o dejar de compartirla (vuelve a
-- ser solo de este personaje). Cambia de sitio y de id.
local function SetRouteShared(route, shared)
	if not route or route.quick or not SharedDB or (route.shared == true) == shared then return end
	local from, to = shared and DB.routes or SharedDB.routes, shared and SharedDB.routes or DB.routes
	for i, other in ipairs(from) do
		if other == route then table.remove(from, i) break end
	end
	local oldId = route.id
	if shared then
		SharedDB.nextRouteId = (SharedDB.nextRouteId or 0) + 1
		route.id, route.shared = "s" .. SharedDB.nextRouteId, true
	else
		DB.nextRouteId = (DB.nextRouteId or 0) + 1
		route.id, route.shared = DB.nextRouteId, nil
	end
	table.insert(to, route)
	if DB.chosenRoute == oldId then DB.chosenRoute = route.id end
	return true
end

local function NewRoute(name)
	DB.nextRouteId = (DB.nextRouteId or 0) + 1
	local route = { id = DB.nextRouteId, name = name, stops = {} }
	table.insert(DB.routes, route)
	return route
end

-- La Ruta temporal (antes "Ruta actual" y, antes aún, "Ruta rápida"): siempre existe, es
-- la primera de la lista y de cada personaje. La usan "Establecer ruta" de Questie, Alt+Mayús+clic y
-- RouteTo, que la vacían, ponen ahí el destino y la eligen en el mapa. No se puede borrar
-- ni renombrar. En los datos se marca con route.quick.
local function TemporaryRoute()
	for _, route in ipairs(DB.routes) do
		if route.quick then return route end
	end
end

local function EnsureTemporaryRoute()
	local current = TemporaryRoute()
	if not current then
		DB.nextRouteId = (DB.nextRouteId or 0) + 1
		current = { id = DB.nextRouteId, stops = {}, quick = true }
		table.insert(DB.routes, 1, current)
	end
	current.name = L.TEMPORARY_ROUTE -- siempre en el idioma del juego
	return current
end

-- Tu cadáver (si lo hay): se guarda en la Ruta temporal (es de cada personaje); la brújula
-- y AzerothGPS lo ponen primero, sea cual sea la ruta elegida
local function CorpseStop()
	local current = TemporaryRoute()
	if not current then return end
	for _, st in ipairs(current.stops) do
		if st.corpse then return st end
	end
end

-- Vacía una lista de paradas, salvo tu cadáver (que solo se quita al resucitar)
local function WipeKeepingCorpse(stops)
	for i = #stops, 1, -1 do
		if not stops[i].corpse then table.remove(stops, i) end
	end
end

-- "Ninguna" en el selector del mapa (DB.chosenRoute = 0): no se sigue nada. Se hace
-- pasar por una ruta vacía que no está guardada (route.none): sin pines, brújula, avisos
-- ni guía; tu cadáver sigue, porque va en la Ruta temporal. Las paradas nuevas no van
-- aquí: antes se elige la Ruta temporal (NoRoute.Leave). (Una sola tabla por el límite
-- de 200 locales.)
local NoRoute = { route = { id = 0, stops = {}, none = true } }

-- La ruta elegida en el selector del mapa (de cada personaje, DB.chosenRoute = su id). Si
-- no hay ninguna elegida, o ya no existe (borrada, o compartida y borrada por otro
-- personaje), la Ruta temporal.
local function ChosenRoute()
	local none = NoRoute.route
	if DB.chosenRoute == none.id then
		none.name = L.NO_ROUTE
		if #none.stops > 0 then wipe(none.stops) end -- nunca guarda nada
		return none
	end
	if DB.chosenRoute then
		for _, route in ipairs(AllRoutes()) do
			if route.id == DB.chosenRoute then return route end
		end
	end
	return EnsureTemporaryRoute()
end

-- Elegir una ruta en el selector del mapa (también desde Gestionar rutas). Es la que se
-- sigue: si cambia, AzerothGPS, el mapa, la brújula y Gestionar rutas pasan a la nueva
-- (AfterRouteChosen, se define más abajo, junto a RebuildRoute).
local AfterRouteChosen
local function ChooseRoute(route)
	local before = ChosenRoute()
	DB.chosenRoute = route and route.id or nil
	if BridgeRouteSelector then BridgeRouteSelector:Refresh() end
	local now = ChosenRoute()
	if now ~= before and AfterRouteChosen then AfterRouteChosen(now) end
end

-- Antes de añadir una parada a la ruta elegida: con "Ninguna", se elige la Ruta temporal
function NoRoute.Leave()
	if ChosenRoute().none then ChooseRoute(EnsureTemporaryRoute()) end
end

-- ¿Dos listas de paradas son iguales? Mismas paradas, en el mismo orden, con el mismo
-- nombre, descripción y posición. Llegar a una parada no cuenta, y tu cadáver tampoco.
-- (Solo para pasar los datos de la 2.x.)
local function SameStops(a, b)
	local i, j = 1, 1
	while true do
		while a[i] and a[i].corpse do i = i + 1 end
		while b[j] and b[j].corpse do j = j + 1 end
		local x, y = a[i], b[j]
		if not x or not y then return x == y end
		if x.name ~= y.name or x.desc ~= y.desc or x.mapID ~= y.mapID or x.x ~= y.x or x.y ~= y.y then
			return false
		end
		i, j = i + 1, j + 1
	end
end

-- La lista de paradas que se sigue: la de la ruta elegida. Todo el código la pide aquí,
-- y no a DB directamente.
local function Stops()
	return ChosenRoute().stops
end

-- Para actuar sobre una ruta concreta (la ventana Gestionar rutas): sin ruta, la elegida.
-- Solo la elegida va a AzerothGPS, al mapa, a la brújula y a los eventos de la API.
local function StopsOf(route)
	return (route or ChosenRoute()).stops
end

local function IsChosenRoute(route)
	return not route or route == ChosenRoute()
end

-- Recorrido: al llegar a una parada se marca como alcanzada (st.reached) en vez de
-- borrarla. La siguiente del recorrido es la primera que aún no se ha alcanzado.
local function NextStopIndex(after)
	local stops = Stops()
	for i = (after or 0) + 1, #stops do
		if not stops[i].reached then return i, stops[i] end
	end
end

-- Modo TomTom: la parada elegida con un clic en su pin. La brújula (y AzerothGPS) van a
-- ella sin cambiar la ruta ni su orden; al llegar, o al elegir otra ruta, se vuelve a la
-- ruta. Solo dura mientras juegas (no se guarda). Destination() da su posición y la parada,
-- o nada si no hay (o si ya no está en la ruta elegida).
local destination
local function Destination()
	if not destination then return end
	for i, st in ipairs(Stops()) do
		if st == destination then return i, st end
	end
	destination = nil
end

-- Rutas circulares (route.circular): al alcanzar la última parada, ninguna queda alcanzada
-- y el recorrido sigue por la primera. Devuelve la siguiente parada y true si se ha dado
-- la vuelta (para el aviso de llegada). En otras rutas, solo la siguiente parada.
local RebuildRoute -- más abajo
local function NextAfterArrival()
	local _, nextStop = NextStopIndex()
	local route = ChosenRoute()
	if nextStop or not (route and route.circular) then return nextStop end
	-- (Con una sola parada no hay vuelta: estás encima y se volvería a alcanzar sin parar)
	local count = 0
	for _, st in ipairs(route.stops) do
		if not st.corpse then count = count + 1 end
	end
	if count < 2 then return nil end
	for _, st in ipairs(route.stops) do st.reached = nil end
	RebuildRoute()
	_, nextStop = NextStopIndex()
	return nextStop, true
end

-- Como NextStopIndex, pero sin contar tu cadáver (para no poner nada delante de él)
local function NextWaypointIndex()
	for i, st in ipairs(Stops()) do
		if not st.reached and not st.corpse then return i, st end
	end
end

-- Pasar los datos de versiones anteriores:
-- * 1.x (una sola lista, DB.stops): pasa a la ruta guardada "Mi ruta", que queda elegida.
-- * 2.0 en desarrollo (versión 2, con "ruta activa", DB.activeRoute): se elige esa ruta.
-- * 2.x (versión 3, la ruta cargada en la Ruta actual, DB.loadedRoute): si la Ruta actual
--   seguía igual que la ruta cargada, se elige esa ruta (con lo que llevabas recorrido) y
--   la Ruta temporal se queda vacía; si no, se elige la Ruta temporal con lo que tuviera.
local function MigrateData()
	if not DB.routes then
		DB.routes = {}
		local route = NewRoute(L.DEFAULT_ROUTE)
		if type(DB.stops) == "table" then route.stops = DB.stops end
		DB.activeRoute = route.id
	end
	local temporary = EnsureTemporaryRoute()
	local version = DB.dataVersion or 0
	if version < 3 and DB.activeRoute and not DB.chosenRoute then
		for _, route in ipairs(DB.routes) do
			if route.id == DB.activeRoute and not route.quick then DB.chosenRoute = route.id end
		end
	end
	if version < 4 and DB.loadedRoute and not DB.chosenRoute then
		local loaded
		for _, route in ipairs(AllRoutes()) do
			if route.id == DB.loadedRoute and not route.quick then loaded = route end
		end
		if loaded and SameStops(temporary.stops, loaded.stops) then
			local reached = {}
			for _, st in ipairs(temporary.stops) do
				if not st.corpse then table.insert(reached, st.reached) end
			end
			for i, st in ipairs(loaded.stops) do st.reached = reached[i] or nil end
			WipeKeepingCorpse(temporary.stops)
			DB.chosenRoute = loaded.id
		end
	end
	DB.loadedRoute = nil
	DB.activeRoute = nil
	DB.stops = nil
	DB.keepStops = nil -- opción quitada en la 2.0: las rutas se guardan siempre
	DB.dataVersion = DATA_VERSION
end

local routeMode = false

-- Tecla para añadir y editar paradas en el mapa: Alt (por defecto) o Mayús (DB.mapKey).
-- Con EasyFind GPS cargado, cualquier Alt+clic en el mapa le hace calcular un camino (no
-- tiene opción para quitarlo): si el jugador no ha elegido, se usa Mayús.
-- (En una tabla: el archivo está cerca del límite de 200 variables locales.)
local MapKey = {}
do
	function MapKey.EasyFindGPS()
		local isLoaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
		return isLoaded and isLoaded("EasyFind_GPS") and true or false
	end

	-- "alt" o "shift"
	function MapKey.Get()
		if DB and (DB.mapKey == "alt" or DB.mapKey == "shift") then return DB.mapKey end
		return MapKey.EasyFindGPS() and "shift" or "alt"
	end

	-- ¿Está pulsada la tecla del mapa?
	function MapKey.Down()
		if MapKey.Get() == "shift" then return IsShiftKeyDown() end
		return IsAltKeyDown()
	end

	-- "Ir solo ahí" (Ruta temporal): Alt+Mayús+clic, o Ctrl+Mayús+clic si la tecla es Mayús
	function MapKey.OnlyThere()
		if MapKey.Get() == "shift" then return IsControlKeyDown() end
		return IsShiftKeyDown()
	end

	-- Ctrl+clic sin más es del juego (su punto de ruta): se deja pasar
	function MapKey.GameKeepsClick()
		return IsControlKeyDown() and not (MapKey.Get() == "shift" and IsShiftKeyDown())
	end
end

local providers = {}
local managerFrame -- ventana "Gestionar rutas" (se crea al abrirla por primera vez)

-- Últimas líneas escritas por Bridge (para poder copiarlas) y captura de un comando
local recentLines = {}
local captureBuf

local function Plain(text)
	return (tostring(text):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end

local function Print(msg)
	DEFAULT_CHAT_FRAME:AddMessage("|cff33ff99Bridge|r: " .. tostring(msg))
	local line = Plain(msg)
	table.insert(recentLines, line)
	if #recentLines > 300 then table.remove(recentLines, 1) end
	if captureBuf then table.insert(captureBuf, line) end
end
ns.Print = Print -- (Versions.lua)

---------------------------------------------------------------------------
-- Identificadores y avisos (para la API pública, BridgeAPI)
---------------------------------------------------------------------------

-- Cada parada tiene un id que no cambia aunque se reordene, renombre o mueva
-- Contador de la cuenta (y no del personaje): así dos personajes no dan el mismo id a
-- paradas de una misma ruta compartida
local function NewStopId()
	local store = SharedDB or DB
	store.nextId = math.max(store.nextId or 0, DB.nextId or 0) + 1
	DB.nextId = store.nextId
	return store.nextId
end

-- Progreso de cada personaje en las rutas compartidas. Mientras juegas, la parada alcanzada
-- lleva st.reached, como en cualquier ruta; al salir (o con /reload) se guarda en los datos
-- del personaje (DB.sharedProgress[id de ruta] = { [id de parada] = true }) y se quita de la
-- ruta, y al entrar se pone el de quien entra. Las rutas privadas ya son de cada personaje.
local SharedProgress = {}
do
	function SharedProgress.Load()
		DB.sharedProgress = DB.sharedProgress or {}
		for _, route in ipairs(SharedDB.routes) do
			local done = DB.sharedProgress[tostring(route.id)] or {}
			local seen = {}
			for _, st in ipairs(route.stops) do
				-- Ids repetidos (de antes del contador de la cuenta): uno nuevo
				if not st.id or seen[st.id] then st.id = NewStopId() end
				seen[st.id] = true
				st.reached = done[st.id] or nil
			end
		end
	end

	function SharedProgress.Save()
		local progress = {}
		for _, route in ipairs(SharedDB.routes) do
			local done
			for _, st in ipairs(route.stops) do
				if st.reached and st.id then
					done = done or {}
					done[st.id] = true
				end
				st.reached = nil -- la ruta compartida no guarda el progreso de nadie
			end
			if done then progress[tostring(route.id)] = done end
		end
		DB.sharedProgress = progress
	end
end

-- Copia de una parada para otros addons (nunca la tabla interna)
local function PublicStop(s)
	if not s then return nil end
	local index
	for i, st in ipairs(Stops()) do
		if st == s then index = i break end
	end
	return {
		id = s.id, index = index, name = s.name, zone = s.zone,
		mapID = s.mapID, x = s.x, y = s.y, source = s.source, description = s.desc,
		reached = s.reached and true or false,
	}
end

-- callbacks[evento][dueño] = función
local callbacks = {}
local function Fire(event, ...)
	local list = callbacks[event]
	if not list then return end
	for owner, fn in pairs(list) do
		local ok, err = pcall(fn, event, ...)
		if not ok and DB and DB.debug then Print(L.DEBUG_HANDLER_ERROR:format(tostring(owner), tostring(err))) end
	end
end

-- Esc cierra solo esta ventana. (UISpecialFrames cierra todas las del juego a la vez, el mapa
-- incluido.) En combate el juego no deja a los addons quedarse con teclas: entonces Esc sigue
-- su camino normal.
local HookForeignTooltips -- más abajo: oculta los tooltips ajenos que se cuelan bajo las ventanas de Bridge
local function CloseOnEscape(frame)
	local function Free() return not (InCombatLockdown and InCombatLockdown()) end
	frame:EnableKeyboard(true)
	frame:SetPropagateKeyboardInput(true)
	frame:HookScript("OnShow", function(self)
		if Free() then self:SetPropagateKeyboardInput(true) end
		if HookForeignTooltips then HookForeignTooltips() end
	end)
	frame:SetScript("OnKeyDown", function(self, key)
		if not Free() then return end
		if key == "ESCAPE" then
			self:SetPropagateKeyboardInput(false) -- que no le llegue a nadie más
			-- (OnEscape: la ventana lo usa para otra cosa, p. ej. salir del modo selección)
			if self.OnEscape and self:OnEscape() then return end
			self:Hide()
		else
			self:SetPropagateKeyboardInput(true) -- el resto de teclas, al juego (moverse, etc.)
		end
	end)
end

-- Ventana con un cuadro de texto que se puede seleccionar y copiar (Cmd+C en Mac)
local logFrame
local function ShowLog(lines, title)
	if not logFrame then
		local f = CreateFrame("Frame", "BridgeLogFrame", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
		f:SetSize(640, 420)
		f:SetPoint("CENTER")
		f:SetFrameStrata("FULLSCREEN_DIALOG") -- por encima de Gestionar rutas (exportar)
		f:SetToplevel(true)
		if f.SetBackdrop then
			f:SetBackdrop({
				bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
				edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
				tile = true, tileSize = 32, edgeSize = 32,
				insets = { left = 11, right = 12, top = 12, bottom = 11 },
			})
		end
		f:EnableMouse(true)
		f:SetMovable(true)
		f:RegisterForDrag("LeftButton")
		f:SetScript("OnDragStart", f.StartMoving)
		f:SetScript("OnDragStop", f.StopMovingOrSizing)

		f.Title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		f.Title:SetPoint("TOP", 0, -18)
		local hint = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
		hint:SetPoint("BOTTOM", 0, 16)
		hint:SetText(L.LOG_HINT)

		local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
		close:SetPoint("TOPRIGHT", -6, -6)

		local sf = CreateFrame("ScrollFrame", "BridgeLogScroll", f, "UIPanelScrollFrameTemplate")
		sf:SetPoint("TOPLEFT", 22, -42)
		sf:SetPoint("BOTTOMRIGHT", -40, 36)
		local eb = CreateFrame("EditBox", nil, sf)
		eb:SetMultiLine(true)
		eb:SetAutoFocus(false)
		eb:SetFontObject(ChatFontNormal)
		eb:SetWidth(570)
		eb:SetScript("OnEscapePressed", function() f:Hide() end)
		sf:SetScrollChild(eb)
		f.Edit = eb
		CloseOnEscape(f) -- Esc la cierra (solo a ella)
		logFrame = f
	end
	logFrame.Title:SetText(title or ("Bridge " .. VERSION))
	logFrame.Edit:SetText(table.concat(lines, "\n"))
	logFrame:Show()
	logFrame:Raise()
	logFrame.Edit:SetFocus()
	logFrame.Edit:HighlightText()
end

---------------------------------------------------------------------------
-- Ejecutar comandos de barra como si el jugador los escribiera en el chat
---------------------------------------------------------------------------

-- Todos los addons que registran un comando. El chat solo entrega el comando a UNO
-- de ellos; aquí los sacamos todos.
local function HandlersFor(cmd)
	cmd = cmd:lower()
	local list, seen = {}, {}
	for key, fn in pairs(SlashCmdList) do
		local i = 1
		-- El /way que registra Bridge (BRIDGEWAY) no cuenta: es solo para el jugador
		local alias = key ~= "BRIDGEWAY" and _G["SLASH_" .. key .. i]
		while alias do
			if type(alias) == "string" and alias:lower() == cmd then
				if not seen[fn] then
					seen[fn] = true
					table.insert(list, { key = key, fn = fn })
				end
				break
			end
			i = i + 1
			alias = _G["SLASH_" .. key .. i]
		end
	end
	return list
end

local function SlashExists(cmd)
	return #HandlersFor(cmd) > 0
end

-- (Bloque: lo de dentro solo se usa aquí; fuera quedan sendingOurs y RunSlash. Lua admite como mucho 200 variables locales en el cuerpo principal del archivo.)
local sendingOurs, RunSlash
do
	local Senders = {}

	-- Si algún addon tiene el comando registrado: se le llama directamente
	function Senders.todos(line, cmd, rest)
		local any = false
		for _, h in ipairs(HandlersFor(cmd)) do
			local ok, err = pcall(h.fn, rest, DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.editBox)
			if ok then any = true elseif DB.debug then Print(L.DEBUG_HANDLER_ERROR:format(h.key, tostring(err))) end
		end
		return any
	end

	-- true mientras Bridge manda sus propios comandos (para no copiarlos de vuelta)
	sendingOurs = false

	-- "enter": escribe la línea en la caja del chat y pulsa Intro, como si fueras tú.
	-- No se hace al momento: se pone en cola y se manda un instante después. Si se
	-- mandara mientras el chat aún procesa un comando tuyo (p. ej. /bridge borrar), la
	-- caja todavía tendría tu comando y se volvería a ejecutar una y otra vez.
	local chatQueue, chatScheduled = {}, false
	local FlushChatQueue
	local function ScheduleChatFlush(delay)
		if chatScheduled then return end
		chatScheduled = true
		C_Timer.After(delay or 0, function()
			chatScheduled = false
			FlushChatQueue()
		end)
	end
	FlushChatQueue = function()
		local eb = DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.editBox
		if not eb then wipe(chatQueue) return end
		-- Si estás escribiendo algo en el chat, esperamos a que termines
		if eb:HasFocus() and (eb:GetText() or "") ~= "" then
			ScheduleChatFlush(0.5)
			return
		end
		local onEnter = eb:GetScript("OnEnterPressed")
		while #chatQueue > 0 do
			local line = table.remove(chatQueue, 1)
			sendingOurs = true
			eb:SetText(line)
			if onEnter then
				pcall(onEnter, eb)
			elseif ChatEdit_SendText then
				pcall(ChatEdit_SendText, eb, 0)
			end
			sendingOurs = false
			if (eb:GetText() or "") ~= "" then eb:SetText("") end
		end
	end
	function Senders.enter(line)
		if not (DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.editBox) then return false end
		table.insert(chatQueue, line)
		ScheduleChatFlush(0)
		return true
	end

	function RunSlash(line)
		local cmd, rest = line:match("^(/%S+)%s*(.*)$")
		if not cmd then return false end
		-- AzerothGPS no registra /agps ni /way como comandos: lee lo que se escribe en el
		-- chat. Si nadie tiene registrado el comando, lo escribimos en el chat por ti.
		local sender = SlashExists(cmd) and Senders.todos or Senders.enter
		if DB.debug then Print(L.DEBUG_SENDING:format(line)) end
		sendingOurs = true
		local ok, result = pcall(sender, line, cmd, rest)
		sendingOurs = false
		return ok and result
	end
end

-- AzerothGPS es opcional. Sin él, las paradas se quedan solo en el mapa: no hay a
-- quién mandarlas (y escribir /way en el chat daría "comando desconocido").
local function HasGPS()
	return type(AzerothGPS) == "table"
end

local function SendToGPS(line)
	if not HasGPS() then return true end
	return RunSlash(line)
end

---------------------------------------------------------------------------
-- Coordenadas
---------------------------------------------------------------------------

-- Devuelve continente y posición de mundo (yardas) de un punto del mapa.
local function ToWorld(mapID, x, y)
	local cont, world = C_Map.GetWorldPosFromMapPos(mapID, CreateVector2D(x, y))
	if cont and world then return cont, world.x, world.y end
end

-- /way necesita una zona. Si el clic es en un mapa de continente, buscamos la
-- zona que hay debajo y convertimos las coordenadas a esa zona.
local function ToZone(mapID, x, y)
	local info = mapID and C_Map.GetMapInfo(mapID)
	if not info then return end

	local continentType = Enum and Enum.UIMapType and Enum.UIMapType.Continent or 2
	if info.mapType and info.mapType <= continentType then
		local sub = C_Map.GetMapInfoAtPosition(mapID, x, y)
		if sub and sub.mapID and sub.mapID ~= mapID then
			local cont, wx, wy = ToWorld(mapID, x, y)
			if cont then
				local _, pos = C_Map.GetMapPosFromWorldPos(cont, CreateVector2D(wx, wy), sub.mapID)
				if pos then return sub.mapID, pos.x, pos.y, sub.name end
			end
		end
		return nil
	end
	return mapID, x, y, info.name
end

---------------------------------------------------------------------------
-- Paradas
---------------------------------------------------------------------------

local UpdateCompassShown -- más abajo (brújula)
local EasyFindGPS = {} -- más abajo (EasyFind GPS)
local function RefreshPins()
	if UpdateCompassShown then UpdateCompassShown() end
	if MapScoutLink.Sync then MapScoutLink.Sync() end
	if EasyFindGPS.Sync then EasyFindGPS.Sync() end
	for provider in pairs(providers) do
		if provider:GetMap() then provider:RefreshAllData() end
	end
	if managerFrame and managerFrame:IsShown() then managerFrame:Refresh() end
end

-- Limpia un nombre o una descripción: sin saltos de línea ni "|" (códigos de color); nil si queda vacío
local function CleanName(name)
	if type(name) ~= "string" then return nil end
	name = name:gsub("[\r\n|]", " "):match("^%s*(.-)%s*$")
	return name ~= "" and name or nil
end

-- Tras vaciar la ruta de AzerothGPS, tu cadáver vuelve a ser lo primero
local function ResendCorpse()
	local corpse = CorpseStop()
	if corpse and corpse.line then SendToGPS(corpse.line) end
end

-- Añade la parada ya con su nombre definitivo
-- opts.route: añadirla a esa ruta en vez de a la elegida
local function CommitStop(zMap, zx, zy, zoneName, name, exclusive, opts)
	opts = opts or {}
	if exclusive then
		-- Nunca se vacía una ruta guardada: se pasa a la Ruta temporal
		opts.route = nil
		ChooseRoute(EnsureTemporaryRoute())
	elseif not opts.route then
		NoRoute.Leave()
	end
	local active = IsChosenRoute(opts.route)
	-- "Ir solo ahí" (Establecer ruta de Questie, Alt+Mayús+clic, RouteTo): se vacía la Ruta
	-- actual, nunca una ruta guardada, y tu cadáver se queda
	if exclusive and active then
		SendToGPS("/agps clear")
		WipeKeepingCorpse(Stops())
		ResendCorpse()
		Fire("STOPS_CLEARED")
	end
	local line = string.format("/way %s %.1f %.1f %s", zoneName, zx * 100, zy * 100, name)
	if not active or SendToGPS(line) then
		local cont, wx, wy = ToWorld(zMap, zx, zy)
		local stop = {
			id = NewStopId(), name = name, zone = zoneName, mapID = zMap, x = zx, y = zy,
			cont = cont, wx = wx, wy = wy, line = line, source = opts.source,
			desc = CleanName(opts.description),
		}
		table.insert(StopsOf(opts.route), stop)
		if not opts.silent then
			-- Dice a qué ruta ha ido, salvo si es la Ruta temporal y es la que se sigue
			local target = opts.route or ChosenRoute()
			local what = exclusive and L.DIRECT_ROUTE
				or ((target.quick and active) and L.STOP_ADDED)
				or L.STOP_ADDED_TO:format(target.name or "?")
			Print(string.format("%s: |cffffd100%s|r (%s %.1f, %.1f)", what, name, zoneName, zx * 100, zy * 100))
		end
		RefreshPins()
		if active then Fire("STOP_ADDED", PublicStop(stop)) end
		return stop
	else
		Print(L.SEND_FAILED)
	end
end

---------------------------------------------------------------------------
-- Caja para poner nombre a una parada nueva
--   Intro: aceptar · Esc: cancelar (no se añade) · clic fuera: aceptar
---------------------------------------------------------------------------

local nameBox
-- onAccept(nombre, descripción): la descripción es opcional (nil si se deja vacía)
-- opts (opcional): { hint = "título de la caja", noDescription = true (solo el nombre),
--   anchor = frame (la caja sale encima de él, alineada a su izquierda; si no, junto al ratón) }
local function AskName(suggestion, onAccept, description, opts)
	if not nameBox then
		local f = CreateFrame("Frame", "BridgeNameFrame", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
		f:SetSize(230, 90)
		f:SetFrameStrata("FULLSCREEN_DIALOG")
		f:SetToplevel(true)
		f:EnableMouse(true)
		if f.SetBackdrop then
			f:SetBackdrop({
				bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
				edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
				tile = true, tileSize = 16, edgeSize = 14,
				insets = { left = 3, right = 3, top = 3, bottom = 3 },
			})
			f:SetBackdropColor(0, 0, 0, 0.9)
		end
		local hint = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
		hint:SetPoint("TOPLEFT", 10, -7)
		local eb = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
		eb:SetHeight(20)
		eb:SetPoint("TOPLEFT", 14, -22)
		eb:SetAutoFocus(false)
		eb:SetMaxLetters(60)
		local descHint = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
		descHint:SetPoint("TOPLEFT", eb, "BOTTOMLEFT", -4, -8)
		descHint:SetText(L.DESC_BOX_HINT)
		local db = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
		db:SetHeight(20)
		db:SetPoint("TOPLEFT", descHint, "BOTTOMLEFT", 4, -3)
		db:SetAutoFocus(false)
		db:SetMaxLetters(200)
		local function Close(accept)
			if f.closing then return end
			f.closing = true
			local cb, text, desc = f.onAccept, eb:GetText(), db:GetText()
			f.onAccept = nil
			eb:ClearFocus()
			db:ClearFocus()
			f:Hide()
			f.closing = false
			if accept and cb then cb(CleanName(text) or f.suggestion, CleanName(desc)) end
		end
		for _, box in ipairs({ eb, db }) do
			box:SetScript("OnEnterPressed", function() Close(true) end)
			box:SetScript("OnEscapePressed", function() Close(false) end)
			-- Tab: pasar al otro campo
			box:SetScript("OnTabPressed", function(self)
				local other = self == eb and db or eb
				if not other:IsShown() then return end
				other:SetFocus()
				other:HighlightText()
			end)
			-- Clic fuera de la caja: se acepta lo que haya escrito. Se mira un instante
			-- después, porque al pasar de un campo al otro uno pierde el foco antes de
			-- que el otro lo gane.
			box:SetScript("OnEditFocusLost", function()
				C_Timer.After(0, function()
					if f:IsShown() and not eb:HasFocus() and not db:HasFocus() then Close(true) end
				end)
			end)
		end
		f.Edit, f.Desc, f.Close = eb, db, Close
		f.Hint, f.DescHint = hint, descHint
		nameBox = f
	end
	-- Título y campos según para qué sea (parada: nombre y descripción; ruta: solo nombre)
	opts = opts or {}
	nameBox.Hint:SetText(opts.hint or L.NAME_BOX_HINT)
	nameBox.DescHint:SetShown(not opts.noDescription)
	nameBox.Desc:SetShown(not opts.noDescription)
	nameBox:SetHeight(opts.noDescription and 52 or 90)
	-- El ancho se ajusta al título (cambia según el idioma)
	local width = math.max(230, math.ceil(nameBox.Hint:GetStringWidth()) + 22)
	nameBox:SetWidth(width)
	nameBox.Edit:SetWidth(width - 26)
	nameBox.Desc:SetWidth(width - 26)
	-- Si había otra caja abierta, se acepta antes de abrir la nueva
	if nameBox:IsShown() then nameBox.Close(true) end
	nameBox.suggestion, nameBox.onAccept = suggestion, onAccept
	nameBox:ClearAllPoints()
	if opts.anchor then
		nameBox:SetPoint("BOTTOMLEFT", opts.anchor, "TOPLEFT", -4, 4)
	else
		local scale = UIParent:GetEffectiveScale()
		local cx, cy = GetCursorPosition()
		nameBox:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", cx / scale + 14, cy / scale + 10)
	end
	nameBox:SetClampedToScreen(true)
	nameBox:Show()
	nameBox:Raise() -- por encima de la ventana Gestionar rutas
	nameBox.Desc:SetText(description or "")
	nameBox.Edit:SetText(suggestion)
	nameBox.Edit:SetFocus()
	nameBox.Edit:HighlightText()
end

---------------------------------------------------------------------------
-- Confirmación pequeña (p. ej. borrar una ruta), encima de lo que la abre
---------------------------------------------------------------------------

local confirmBox
local function Confirm(text, yesText, onYes, anchor)
	if not confirmBox then
		local f = CreateFrame("Frame", "BridgeConfirmFrame", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
		f:SetSize(280, 80)
		f:SetFrameStrata("FULLSCREEN_DIALOG")
		f:SetToplevel(true)
		f:EnableMouse(true)
		f:SetClampedToScreen(true)
		if f.SetBackdrop then
			f:SetBackdrop({
				bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
				edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
				tile = true, tileSize = 16, edgeSize = 14,
				insets = { left = 3, right = 3, top = 3, bottom = 3 },
			})
			f:SetBackdropColor(0, 0, 0, 0.95)
		end
		f.Text = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		f.Text:SetPoint("TOPLEFT", 12, -12)
		f.Text:SetPoint("TOPRIGHT", -12, -12)
		f.Text:SetJustifyH("CENTER")
		f.Text:SetWordWrap(true)
		f.No = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
		f.No:SetSize(100, 22)
		f.No:SetText(CANCEL or "Cancel")
		f.No:SetScript("OnClick", function() f:Hide() end)
		f.Yes = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
		f.Yes:SetSize(100, 22)
		f.No:SetPoint("LEFT", f.Yes, "RIGHT", 6, 0)
		f.Yes:SetScript("OnClick", function()
			local cb = f.onYes
			f.onYes = nil
			f:Hide()
			if cb then cb() end
		end)
		f:Hide()
		confirmBox = f
	end
	local f = confirmBox
	f.onYes = onYes
	-- El botón se ensancha según su texto (y la caja, si hace falta)
	f.Yes:SetText(yesText)
	local fs = f.Yes:GetFontString()
	local yesWidth = math.max(100, math.ceil(fs and fs:GetStringWidth() or 0) + 28)
	f.Yes:SetWidth(yesWidth)
	local width = math.max(280, yesWidth + 100 + 6 + 20)
	f:SetWidth(width)
	-- Los dos botones, juntos y centrados
	f.Yes:ClearAllPoints()
	f.Yes:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", math.floor((width - (yesWidth + 6 + 100)) / 2), 10)
	-- El ancho del texto se fija antes de medir su alto (si no, se mide en una sola línea)
	f.Text:SetWidth(width - 24)
	f.Text:SetText(text)
	f:SetHeight(math.ceil(f.Text:GetStringHeight()) + 52)
	f:ClearAllPoints()
	f:SetPoint("BOTTOMLEFT", anchor, "TOPLEFT", -4, 4)
	f:Show()
	f:Raise()
end

-- askName: true cuando la parada la pone el jugador en el mapa (Alt+clic)
-- opts (opcional): { source = "quién la añade", silent = true para no escribir en el chat }
-- Devuelve la parada creada (salvo si se pide el nombre: entonces se crea al aceptar).
local function AddStop(mapID, x, y, name, exclusive, askName, opts)
	if not x or not y or x < 0 or x > 1 or y < 0 or y > 1 then return end

	local zMap, zx, zy, zoneName = ToZone(mapID, x, y)
	if not zMap then
		Print(L.ZOOM_IN)
		return
	end
	-- Sin nombre (no es un icono): el de la zona. El número ya lo lleva el pin.
	local suggestion = CleanName(name) or zoneName
	if askName and DB.askName ~= false then
		AskName(suggestion, function(finalName, description)
			local withDesc = {}
			for k, v in pairs(opts or {}) do withDesc[k] = v end
			withDesc.description = description
			CommitStop(zMap, zx, zy, zoneName, finalName, exclusive, withDesc)
		end)
	else
		return CommitStop(zMap, zx, zy, zoneName, suggestion, exclusive, opts)
	end
end

-- La chincheta del juego (Ctrl+clic en el mapa) como parada de Bridge (#227), si el jugador
-- lo activa en Ajustes » Teclas (DB.gamePinToStop, apagado por defecto). Muchos addons ponen
-- esa chincheta desde su código (EasyFind, el "Compartir" de Bridge y de MapScout…): solo
-- cuenta la que aparece con el mapa abierto y Ctrl pulsado sin la tecla de Bridge, que es
-- el Ctrl+clic del jugador (EasyFind GPS espera a que se cierre el mapa para poner la suya).
-- La parada va al final de la ruta elegida y la chincheta se quita: una sola marca.
do
	local ev = CreateFrame("Frame")
	local lastAt = 0
	pcall(ev.RegisterEvent, ev, "USER_WAYPOINT_UPDATED")
	ev:SetScript("OnEvent", function()
		if not (DB and DB.gamePinToStop) then return end
		if not (WorldMapFrame and WorldMapFrame:IsShown() and MapKey.GameKeepsClick()) then return end
		if not (C_Map.HasUserWaypoint and C_Map.HasUserWaypoint() and C_Map.GetUserWaypoint) then return end
		local wp = C_Map.GetUserWaypoint()
		if not (wp and wp.uiMapID and wp.position) then return end
		-- Un mismo clic puede avisar dos veces
		local now = GetTime()
		if now - lastAt < 0.3 then return end
		lastAt = now
		-- El nombre del icono pulsado, si su tooltip está a la vista (p. ej. "[18] Misión")
		local name
		if GameTooltip:IsShown() then
			-- Solo si es de un icono del mapa (su dueño cuelga del mapa)
			local f, onMap = GameTooltip:GetOwner(), false
			for _ = 1, 10 do
				if not f then break end
				if f == WorldMapFrame.ScrollContainer then onMap = true break end
				f = f.GetParent and f:GetParent()
			end
			local t = onMap and GameTooltipTextLeft1 and GameTooltipTextLeft1:GetText()
			if t and t ~= "" then name = Plain(t):gsub("^%[%d+%]%s*", "") end
		end
		local mapID, x, y = wp.uiMapID, wp.position.x, wp.position.y
		-- Al siguiente frame: no cambiar la chincheta dentro de su propio aviso
		C_Timer.After(0, function()
			if C_Map.ClearUserWaypoint then pcall(C_Map.ClearUserWaypoint) end
			AddStop(mapID, x, y, name, false, true, { source = "Map pin" })
		end)
	end)
end

-- AzerothGPS no permite quitar una sola parada: borramos su ruta y le
-- volvemos a mandar las que quedan.
local rebuildPending = false
function RebuildRoute()
	if rebuildPending then return end
	rebuildPending = true
	-- Pequeña espera: si se quitan varias seguidas, se reconstruye una sola vez
	C_Timer.After(0.2, function()
		rebuildPending = false
		SendToGPS("/agps clear")
		ResendCorpse() -- tu cadáver primero, sea cual sea la ruta elegida
		local _, target = Destination()
		if target then
			-- Modo TomTom: solo la parada elegida
			if target.line then SendToGPS(target.line) end
			return
		end
		for _, other in ipairs(Stops()) do
			-- Las ya alcanzadas no: AzerothGPS solo lleva lo que queda del recorrido
			if other.line and not other.reached and not other.corpse then SendToGPS(other.line) end
		end
	end)
end

-- Modo TomTom: guiar a esta parada, o volver a la ruta si ya era el destino
local function ToggleDestination(stop)
	if not stop or stop == destination then
		destination = nil
		Print(L.DESTINATION_CLEARED)
	else
		destination = stop
		Print(L.DESTINATION_SET:format(stop.name or "?"))
		-- Con EasyFind GPS cargado y el botón "GPS" apagado, se enciende: te guía él (y
		-- sigue encendido después, con la ruta elegida)
		if not DB.easyFindGPS and EasyFindGPS.Available and EasyFindGPS.Available() then
			EasyFindGPS.Toggle()
			if BridgeGPSButton and BridgeGPSButton.Refresh then BridgeGPSButton:Refresh() end
		end
	end
	RebuildRoute()
	RefreshPins()
end

-- Se ha elegido otra ruta en el mapa: AzerothGPS recibe la nueva, y el mapa (y Gestionar
-- rutas, si está abierta) la enseña
AfterRouteChosen = function(route)
	destination = nil -- el destino era de la otra ruta
	RebuildRoute()
	RefreshPins()
	-- Con "Ninguna", sin id ni nombre
	Fire("ACTIVE_ROUTE_CHANGED", route.none and {} or { id = route.id, name = route.name })
end

local function RemoveStop(index, route)
	local stops = StopsOf(route)
	local s = stops[index]
	if not s then return end
	local active = IsChosenRoute(route)
	local public = active and PublicStop(s)
	table.remove(stops, index)
	if active then RebuildRoute() end
	RefreshPins()
	Print(L.STOP_REMOVED:format(s.name or "?"))
	if active then Fire("STOP_REMOVED", public) end
end

-- Vacía una ruta (sin ruta: la Ruta temporal, aunque no sea la elegida). En la Ruta
-- temporal, tu cadáver se queda.
local function ClearStops(silent, route)
	route = route or EnsureTemporaryRoute()
	local active = IsChosenRoute(route)
	if route.quick then WipeKeepingCorpse(route.stops) else wipe(route.stops) end
	if active then
		SendToGPS("/agps clear")
		ResendCorpse()
	end
	RefreshPins()
	if not silent then Print(L.ROUTE_CLEARED) end
	if active then Fire("STOPS_CLEARED") end
end

-- Quita de golpe todas las paradas que cumplan 'match' (una sola reconstrucción)
local function RemoveStopsWhere(match)
	local removed = {}
	for i = #Stops(), 1, -1 do
		if not Stops()[i].corpse and match(Stops()[i]) then -- tu cadáver no
			table.insert(removed, PublicStop(Stops()[i]))
			table.remove(Stops(), i)
		end
	end
	if #removed > 0 then
		RebuildRoute()
		RefreshPins()
		Print(L.STOPS_REMOVED:format(#removed))
		for _, public in ipairs(removed) do Fire("STOP_REMOVED", public) end
	end
end

-- Cambia el nombre y, si se pasa (aunque sea nil, para quitarla), la descripción
local function RenameStop(index, newName, newDesc, setDesc, route)
	local s = StopsOf(route)[index]
	local active = IsChosenRoute(route)
	if not s or not newName then return end
	local nameChanged = newName ~= s.name
	local descChanged = setDesc and newDesc ~= s.desc
	if not nameChanged and not descChanged then return end
	if descChanged then s.desc = newDesc end
	if nameChanged then
		s.name = newName
		s.line = string.format("/way %s %.1f %.1f %s", s.zone, s.x * 100, s.y * 100, newName)
		if active then RebuildRoute() end -- AzerothGPS necesita el nombre nuevo
	end
	RefreshPins()
	Print((nameChanged and L.STOP_RENAMED or L.STOP_EDITED):format(newName))
	if active then Fire("STOP_CHANGED", PublicStop(s)) end
	return true
end

-- Nombre de ruta sin repetir: si ya existe, se le añade " (2)", " (3)"…
-- except: una ruta que no cuenta (la que se está renombrando)
local function UniqueRouteName(name, except)
	local function Taken(candidate)
		for _, route in ipairs(AllRoutes()) do
			if route ~= except and (route.name or ""):lower() == candidate:lower() then return true end
		end
	end
	local candidate, n = name, 1
	while Taken(candidate) do
		n = n + 1
		candidate = string.format("%s (%d)", name, n)
	end
	return candidate
end

-- Ruta nueva, vacía (no se elige en el mapa)
local function CreateRoute(name, desc)
	local route = NewRoute(UniqueRouteName(name))
	route.desc = CleanName(desc)
	Print(L.ROUTE_CREATED:format(route.name))
	return route
end

-- Cambiar el nombre de una ruta (sin repetir el de otra)
-- Cambiar el nombre (sin repetir el de otra ruta) y la descripción de una ruta guardada
local function RenameRoute(route, name, desc)
	if not (route and name) or route.quick then return end
	name = UniqueRouteName(name, route)
	desc = CleanName(desc)
	local nameChanged, descChanged = name ~= route.name, desc ~= route.desc
	if not nameChanged and not descChanged then return end
	route.name, route.desc = name, desc
	Print((nameChanged and L.ROUTE_RENAMED or L.ROUTE_DESC_CHANGED):format(name))
	return true
end

-- Paradas de la Ruta temporal, sin contar tu cadáver (para avisar antes de vaciarla)
local function TemporaryStopCount()
	local n = 0
	for _, st in ipairs((EnsureTemporaryRoute()).stops) do
		if not st.corpse then n = n + 1 end
	end
	return n
end

-- Vaciar la Ruta temporal (botón Bridge y Gestionar rutas): pregunta antes si tiene paradas.
-- Tu cadáver se queda. 'after' se llama al terminar (p. ej. para refrescar la ventana).
local function ConfirmClearTemporary(anchor, after)
	local n = TemporaryStopCount()
	if n == 0 then return end
	local text = L.CLEAR_CONFIRM .. "\n" .. (n == 1 and L.CLEAR_STOPS_ONE or L.CLEAR_STOPS:format(n))
	Confirm(text, L.CLEAR_YES, function()
		ClearStops()
		if after then after() end
	end, anchor)
end

-- Copia de una ruta con todas sus paradas ("<nombre> (copia)"), sin activar.
-- Las paradas copiadas son nuevas (otro id) y empiezan sin alcanzar; tu cadáver no se copia.
local function DuplicateRoute(route)
	if not route then return end
	local copy = NewRoute(UniqueRouteName(L.ROUTE_COPY_NAME:format(route.name or "?")))
	copy.desc, copy.circular = route.desc, route.circular
	for _, st in ipairs(route.stops) do
		if not st.corpse then
			local new = {}
			for k, v in pairs(st) do new[k] = v end
			new.id, new.reached = NewStopId(), nil
			table.insert(copy.stops, new)
		end
	end
	Print(L.ROUTE_DUPLICATED:format(copy.name))
	return copy
end

-- Mover una parada a otra ruta (al final de esa ruta). Tu cadáver no se mueve.
-- Si sale de la ruta elegida, AzerothGPS la pierde; si entra en la elegida, la recibe.
local function MoveStopToRoute(stop, from, to)
	if not (stop and from and to) or from == to or stop.corpse then return end
	local index
	for i, st in ipairs(from.stops) do
		if st == stop then index = i break end
	end
	if not index then return end
	local fromActive, toActive = IsChosenRoute(from), IsChosenRoute(to)
	local public = fromActive and PublicStop(stop)
	table.remove(from.stops, index)
	stop.reached = nil -- en la otra ruta empieza sin alcanzar
	table.insert(to.stops, stop)
	if fromActive then
		RebuildRoute()
		Fire("STOP_REMOVED", public)
	end
	if toActive then
		if stop.line then SendToGPS(stop.line) end
		Fire("STOP_ADDED", PublicStop(stop))
	end
	RefreshPins()
	Print(L.STOP_MOVED_TO:format(stop.name or "?", to.name or "?"))
	return true
end

-- Copiar una parada a otra ruta (al final de esa ruta). La original se queda.
-- La copia es una parada nueva (otro id) y empieza sin alcanzar. Tu cadáver no se copia.
local function CopyStopToRoute(stop, to)
	if not (stop and to) or stop.corpse then return end
	local copy = {}
	for k, v in pairs(stop) do copy[k] = v end
	copy.id, copy.reached = NewStopId(), nil
	table.insert(to.stops, copy)
	if IsChosenRoute(to) then
		if copy.line then SendToGPS(copy.line) end
		Fire("STOP_ADDED", PublicStop(copy))
	end
	RefreshPins()
	Print(L.STOP_COPIED_TO:format(copy.name or "?", to.name or "?"))
	return copy
end

-- Reiniciar el recorrido: ninguna parada alcanzada. Si es la elegida, la brújula vuelve
-- a la primera y AzerothGPS recibe otra vez la ruta entera.
local function RestartRoute(route)
	if not route or route.none then return end
	for _, st in ipairs(route.stops) do st.reached = nil end
	if IsChosenRoute(route) then RebuildRoute() end
	RefreshPins()
	Print(L.ROUTE_RESTARTED:format(route.name or "?"))
	return true
end

-- (Sorting.Sort, Sorting.Count, Sorting.Busy: en una tabla por el límite de 200 locales)
local Sorting = {}
do
	-- Ordenar las paradas de una ruta en un circuito corto (Gestionar rutas, rutas de
	-- GatherMate2). Por continente se busca una vuelta cerrada corta:
	-- 1. Vecinos: cada parada solo se compara con sus K más cercanas (rejilla), así el
	--    coste no se dispara con cientos o miles de paradas.
	-- 2. Vuelta inicial por vecino más cercano.
	-- 3. Mejoras locales hasta que no haya ninguna (o se acabe el tiempo): 2-opt (deshacer
	--    cruces) y Or-opt (mover trocitos de 1 a 3 paradas a otro sitio de la vuelta).
	-- Se empieza por la parada más cercana a ti, hacia el lado de su vecina más próxima. Primero
	-- tu continente; luego los demás, y al final las paradas sin posición. Tu cadáver no se mueve.
	-- El trabajo va en una corrutina: unos milisegundos por fotograma, para no congelar el juego.
	-- Las rutas pequeñas terminan en el primer trozo (al momento).
	local K = 10            -- vecinos por parada
	local FIRST_MS = 30     -- primer trozo, en el mismo clic
	local SLICE_MS = 8      -- trozo por fotograma después
	local MAX_MS = 5000     -- trabajo máximo por ruta: luego se queda con lo que tenga
	local EPS = 0.01

	local function Now()
		return debugprofilestop and debugprofilestop() or GetTime() * 1000
	end

	-- Reparto del tiempo (una sola ordenación trabaja a la vez)
	local sliceEnd, sliceStart, used, ticks = 0, 0, 0, 0
	local function OutOfTime() return used + (Now() - sliceStart) > MAX_MS end
	local function Tick()
		ticks = ticks + 1
		if ticks % 64 ~= 0 then return end
		if Now() > sliceEnd then coroutine.yield() end
	end

	-- Vecinos de cada punto, de más cerca a más lejos, con una rejilla
	local function Neighbors(xs, ys, n)
		local minx, maxx, miny, maxy = xs[1], xs[1], ys[1], ys[1]
		for i = 2, n do
			if xs[i] < minx then minx = xs[i] elseif xs[i] > maxx then maxx = xs[i] end
			if ys[i] < miny then miny = ys[i] elseif ys[i] > maxy then maxy = ys[i] end
		end
		local w, h = math.max(maxx - minx, 1), math.max(maxy - miny, 1)
		local size = math.max(math.sqrt(w * h * 2 / n), 1) -- unas dos paradas por celda
		local cols = math.floor(w / size) + 1
		local rows = math.floor(h / size) + 1
		local grid, cx, cy = {}, {}, {}
		for i = 1, n do
			local gx, gy = math.floor((xs[i] - minx) / size), math.floor((ys[i] - miny) / size)
			cx[i], cy[i] = gx, gy
			local key = gy * cols + gx
			local cell = grid[key]
			if not cell then cell = {} grid[key] = cell end
			cell[#cell + 1] = i
		end
		local k = math.min(K, n - 1)
		local nb = {}
		for i = 1, n do
			local best, bestD = {}, {}
			local function Consider(j)
				if j == i then return end
				local dx, dy = xs[i] - xs[j], ys[i] - ys[j]
				local d = dx * dx + dy * dy
				local m = #best
				if m == k and d >= bestD[m] then return end
				if m < k then m = m + 1 end
				local p = m
				while p > 1 and bestD[p - 1] > d do
					best[p], bestD[p] = best[p - 1], bestD[p - 1]
					p = p - 1
				end
				best[p], bestD[p] = j, d
			end
			local r, maxR = 0, math.max(cols, rows)
			while r <= maxR do
				for gy = cy[i] - r, cy[i] + r do
					if gy >= 0 and gy < rows then
						local edge = (gy == cy[i] - r or gy == cy[i] + r)
						local step = edge and 1 or 2 * r
						local gx = cx[i] - r
						while gx <= cx[i] + r do
							if gx >= 0 and gx < cols then
								local cell = grid[gy * cols + gx]
								if cell then for _, j in ipairs(cell) do Consider(j) end end
							end
							if step == 0 then break end
							gx = gx + step
						end
					end
				end
				-- Lo que quede fuera del anillo r está al menos a r celdas
				if #best == k and bestD[k] <= (r * size) ^ 2 then break end
				r = r + 1
			end
			nb[i] = best
			Tick()
		end
		return nb
	end

	-- Vuelta cerrada corta por los puntos (xs, ys); devuelve los índices en orden
	local function Solve(xs, ys, n)
		local function D(a, b)
			local dx, dy = xs[a] - xs[b], ys[a] - ys[b]
			return math.sqrt(dx * dx + dy * dy)
		end
		if n <= 3 then
			local t = {}
			for i = 1, n do t[i] = i end
			return t
		end
		local nb = Neighbors(xs, ys, n)
		-- Vecino más cercano: primero entre sus vecinos; si ya están todos, el más cercano de los que quedan
		local tour, used = { 1 }, { [1] = true }
		local left, where = {}, {}
		for i = 2, n do left[#left + 1] = i; where[i] = #left end
		local function Take(j)
			used[j] = true
			local p, last = where[j], left[#left]
			left[p], where[last] = last, p
			left[#left] = nil
		end
		local cur = 1
		for step = 2, n do
			local nextI
			for _, j in ipairs(nb[cur]) do
				if not used[j] then nextI = j break end
			end
			if not nextI then
				local bd
				for _, j in ipairs(left) do
					local d = D(cur, j)
					if not bd or d < bd then nextI, bd = j, d end
				end
				Tick()
			end
			Take(nextI)
			tour[step] = nextI
			cur = nextI
		end

		local pos = {}
		for p, c in ipairs(tour) do pos[c] = p end
		local function At(p) return tour[(p - 1) % n + 1] end
		local function Succ(c) return At(pos[c] + 1) end
		local function Pred(c) return At(pos[c] - 1) end
		-- Dar la vuelta al tramo de la posición i a la j (hacia delante, puede dar la vuelta
		-- al final); si es más de media vuelta, se invierte el resto (misma vuelta)
		local function Reverse(i, j)
			local len = (j - i) % n + 1
			if len * 2 > n then
				i, j = j + 1, i - 1
				len = n - len
			end
			for _ = 1, math.floor(len / 2) do
				local pi, pj = (i - 1) % n + 1, (j - 1) % n + 1
				local a, b = tour[pi], tour[pj]
				tour[pi], tour[pj] = b, a
				pos[b], pos[a] = pi, pj
				i, j = i + 1, j - 1
			end
		end

		-- 2-opt desde a: cambiar sus dos aristas por otras más cortas hacia un vecino
		local function TwoOpt(a)
			local b, p = Succ(a), Pred(a)
			local dab, dpa = D(a, b), D(p, a)
			for _, c in ipairs(nb[a]) do
				local dac = D(a, c)
				if dac >= dab and dac >= dpa then break end
				if dac < dab then
					local d = Succ(c)
					if c ~= b and d ~= a and dab + D(c, d) - dac - D(b, d) > EPS then
						Reverse(pos[a] + 1, pos[c])
						return a, b, c, d
					end
				end
				if dac < dpa then
					local e = Pred(c)
					if c ~= p and e ~= a and dpa + D(e, c) - dac - D(p, e) > EPS then
						Reverse(pos[c], pos[a] - 1)
						return a, p, c, e
					end
				end
			end
		end

		-- Or-opt: el trozo de 1 a 3 paradas que empieza en a, a otro sitio (también al revés)
		local function OrOpt(a)
			for len = 1, 3 do
				if len >= n - 2 then return end
				local i = pos[a]
				local s1, s2 = a, At(i + len - 1)
				local p, nx = At(i - 1), At(i + len)
				local gain = D(p, s1) + D(s2, nx) - D(p, nx)
				if gain > EPS then
					local function InSeg(c) return (pos[c] - i) % n < len end
					for _, ends in ipairs({ s1, s2 }) do
						for _, c in ipairs(nb[ends]) do
							if D(ends, c) >= gain then break end
							if not InSeg(c) then
								for _, side in ipairs({ 1, -1 }) do
									local u, v
									if side == 1 then u, v = c, Succ(c) else u, v = Pred(c), c end
									if not InSeg(u) and not InSeg(v) then
										local duv = D(u, v)
										local fwd = D(u, s1) + D(s2, v) - duv
										local rev = D(u, s2) + D(s1, v) - duv
										local reversed = rev < fwd
										if gain - math.min(fwd, rev) > EPS then
											-- Rehacer la vuelta: el resto en orden, con el trozo tras u
											local seg = {}
											for q = 0, len - 1 do seg[q + 1] = At(i + q) end
											local new = {}
											local start = pos[nx]
											for q = 0, n - len - 1 do
												local city = At(start + q)
												new[#new + 1] = city
												if city == u then
													if reversed then
														for r = len, 1, -1 do new[#new + 1] = seg[r] end
													else
														for r = 1, len do new[#new + 1] = seg[r] end
													end
												end
											end
											for q = 1, n do tour[q] = new[q]; pos[new[q]] = q end
											return p, nx, u, v, s1, s2
										end
									end
								end
							end
						end
					end
				end
			end
		end

		-- Mejoras con una cola de paradas "por revisar"
		local queue, inQueue = {}, {}
		for q = n, 1, -1 do queue[#queue + 1] = tour[q]; inQueue[tour[q]] = true end
		local function Push(...)
			for q = 1, select("#", ...) do
				local c = select(q, ...)
				if c and not inQueue[c] then queue[#queue + 1] = c; inQueue[c] = true end
			end
		end
		-- Pasada completa de 2-opt (todos los tramos contra todos): encuentra los cruces entre
		-- grupos de paradas lejanos, que no están entre los vecinos. Mete en la cola lo que cambia.
		local function FullPass()
			local improved = false
			for i = 1, n - 2 do
				local a, b = tour[i], tour[i + 1]
				local dab = D(a, b)
				for j = i + 2, (i == 1) and (n - 1) or n do
					local c, d = tour[j], tour[j % n + 1]
					if dab + D(c, d) - D(a, c) - D(b, d) > EPS then
						local lo, hi = i + 1, j
						while lo < hi do
							local x, y = tour[lo], tour[hi]
							tour[lo], tour[hi] = y, x
							pos[y], pos[x] = lo, hi
							lo, hi = lo + 1, hi - 1
						end
						Push(a, b, c, d)
						improved = true
						b = tour[i + 1]
						dab = D(a, b)
					end
					Tick()
				end
				if OutOfTime() then break end
			end
			return improved
		end

		repeat
			while #queue > 0 and not OutOfTime() do
				local a = table.remove(queue)
				inQueue[a] = nil
				local r = { TwoOpt(a) }
				if #r == 0 then r = { OrOpt(a) } end
				if #r > 0 then Push(a, unpack(r)) end
				Tick()
			end
		until OutOfTime() or not FullPass()
		return tour
	end

	-- Vuelta de las paradas 'list', empezando por la más cercana a (px, py)
	local function Tour(list, px, py)
		local n = #list
		if n < 2 then return list end
		local xs, ys = {}, {}
		for i, st in ipairs(list) do xs[i], ys[i] = st.wx, st.wy end
		local order = Solve(xs, ys, n)
		local tour = {}
		for i, idx in ipairs(order) do tour[i] = list[idx] end
		local function Dist(a, b)
			local dx, dy = a.wx - b.wx, a.wy - b.wy
			return math.sqrt(dx * dx + dy * dy)
		end
		-- Empezar por la más cercana a ti (sin saberlo, por la primera de la vuelta)
		local s = 1
		if px then
			local bd
			for i, st in ipairs(tour) do
				local dx, dy = px - st.wx, py - st.wy
				local d = dx * dx + dy * dy
				if not bd or d < bd then s, bd = i, d end
			end
		end
		local nextI, prevI = s % n + 1, (s - 2) % n + 1
		local step = Dist(tour[s], tour[nextI]) <= Dist(tour[s], tour[prevI]) and 1 or -1
		local result = {}
		for k = 0, n - 1 do
			result[k + 1] = tour[(s - 1 + k * step) % n + 1]
		end
		return result
	end

	-- Paradas con posición (sin tu cadáver): ordenar necesita al menos dos
	function Sorting.Count(route)
		local n = 0
		for _, st in ipairs(route.stops) do
			if not st.corpse and st.cont and st.wx and st.wy then n = n + 1 end
		end
		return n
	end

	-- La ordenación en sí (dentro de la corrutina)
	local function DoSort(job)
		local route = job.route
		local snapshot = {}
		for i, st in ipairs(route.stops) do snapshot[i] = st end
		local corpses, groups, conts, loose = {}, {}, {}, {}
		for _, st in ipairs(snapshot) do
			if st.corpse then
				table.insert(corpses, st)
			elseif st.cont and st.wx and st.wy then
				if not groups[st.cont] then
					groups[st.cont] = {}
					table.insert(conts, st.cont)
				end
				table.insert(groups[st.cont], st)
			else
				table.insert(loose, st)
			end
		end
		-- (UnitPosition devuelve varios valores: no usar "UnitPosition and UnitPosition(...)")
		local px, py, here
		if UnitPosition then
			local x, y, _, instance = UnitPosition("player")
			px, py, here = x, y, instance
		end
		for i, cont in ipairs(conts) do
			if cont == here and i > 1 then
				table.remove(conts, i)
				table.insert(conts, 1, cont)
				break
			end
		end
		local sorted = {}
		for _, st in ipairs(corpses) do table.insert(sorted, st) end
		for _, cont in ipairs(conts) do
			local mine = cont == here and px
			for _, st in ipairs(Tour(groups[cont], mine and px, mine and py)) do
				table.insert(sorted, st)
			end
		end
		for _, st in ipairs(loose) do table.insert(sorted, st) end
		-- Si la ruta ha cambiado mientras se ordenaba, se deja como está
		local changed = #route.stops ~= #snapshot
		if not changed then
			for i, st in ipairs(route.stops) do
				if st ~= snapshot[i] then changed = true break end
			end
		end
		if changed then
			Print(L.ROUTE_SORT_CHANGED:format(route.name or "?"))
			return
		end
		local stops = route.stops
		wipe(stops)
		for _, st in ipairs(sorted) do
			if not st.corpse then st.reached = nil end
			table.insert(stops, st)
		end
		local active = IsChosenRoute(route)
		if active then RebuildRoute() end
		RefreshPins()
		if active then Fire("STOPS_REORDERED") end
		if not job.quiet then Print(L.ROUTE_SORTED:format(route.name or "?")) end
		job.ok = true
	end

	-- Cola de ordenaciones: una cada vez, a trozos
	local jobs, sorting = {}, {}
	local runner = CreateFrame("Frame")
	runner:Hide()

	local function Run(job, ms)
		sliceStart, used, ticks = Now(), job.used or 0, 0
		sliceEnd = sliceStart + ms
		local ok, err = coroutine.resume(job.co)
		job.used = used + (Now() - sliceStart)
		used = job.used
		if not ok then
			Print(L.ERROR:format(tostring(err)))
		end
		if coroutine.status(job.co) ~= "dead" then return false end
		sorting[job.route] = nil
		if job.onDone then job.onDone(job.ok) end
		if managerFrame and managerFrame:IsShown() then managerFrame:Refresh() end
		return true
	end

	runner:SetScript("OnUpdate", function(self)
		local job = jobs[1]
		if not job then self:Hide() return end
		if Run(job, SLICE_MS) then table.remove(jobs, 1) end
	end)

	function Sorting.Busy(route)
		return route and sorting[route] and true or false
	end

	-- quiet: sin mensajes en el chat (al crear muchas rutas de golpe se avisa una vez).
	-- onDone(ok): al terminar. Devuelve true si ya está ordenada, "pending" si sigue en segundo plano.
	function Sorting.Sort(route, quiet, onDone)
		if not route or sorting[route] then return end
		local job = { route = route, quiet = quiet, onDone = onDone }
		job.co = coroutine.create(function() DoSort(job) end)
		sorting[route] = true
		if #jobs == 0 and Run(job, FIRST_MS) then return true end
		if not quiet then Print(L.ROUTE_SORTING:format(route.name or "?")) end
		table.insert(jobs, job)
		runner:Show()
		return "pending"
	end
end

-- Exportar una ruta como texto: "# Bridge: <nombre>" y una línea /way por parada, con el
-- número de mapa (#mapID) en vez del nombre de la zona, que depende del idioma del juego.
-- Las descripciones no caben en /way; tu cadáver no se exporta.
local function ExportRoute(route)
	local lines = { "# Bridge: " .. (route.name or "?") }
	if route.circular then table.insert(lines, "# Circular") end
	for _, st in ipairs(route.stops) do
		if not st.corpse and st.mapID then
			local name = (st.name or ""):gsub("[\r\n]", " ")
			table.insert(lines, string.format("/way #%d %.1f %.1f %s", st.mapID, (st.x or 0) * 100, (st.y or 0) * 100, name))
		end
	end
	return lines
end

-- Borrar una ruta guardada con sus paradas (la Ruta temporal no se borra; si era la
-- elegida, se elige la Ruta temporal).
-- quiet: sin mensaje (al borrar varias se avisa una vez)
local function DeleteRoute(route, quiet)
	if not route or route.quick then return end
	if DB.chosenRoute == route.id then ChooseRoute(nil) end
	local list = route.shared and SharedDB and SharedDB.routes or DB.routes
	for i, other in ipairs(list) do
		if other == route then table.remove(list, i) break end
	end
	RefreshPins()
	if not quiet then Print(L.ROUTE_DELETED:format(route.name or "?")) end
	return true
end

-- Enlace de mapa de Blizzard para una parada (lo que se ve como "Punto del mapa" en el chat)
local function StopLink(s)
	if not (C_Map.SetUserWaypoint and C_Map.GetUserWaypointHyperlink and UiMapPoint) then return end
	local previous = C_Map.HasUserWaypoint and C_Map.HasUserWaypoint() and C_Map.GetUserWaypoint()
	local ok = pcall(C_Map.SetUserWaypoint, UiMapPoint.CreateFromCoordinates(s.mapID, s.x, s.y))
	local link = ok and C_Map.GetUserWaypointHyperlink()
	-- Devolvemos el pin de Blizzard a como estaba
	if previous then pcall(C_Map.SetUserWaypoint, previous) else pcall(C_Map.ClearUserWaypoint) end
	return link
end

-- Los datos de una parada en un mensaje de addon: quien tenga Bridge la recibe como
-- parada (con la pregunta de si la quiere). También para los sitios que comparte
-- MapScout (RESULT_SHARED). target: a quién se susurra (solo con channel = "WHISPER")
-- En MapScoutLink y no como local: el archivo ya está en el límite de 200 locales.
function MapScoutLink.SendStopData(s, channel, target)
	if not (C_ChatInfo and C_ChatInfo.SendAddonMessage) then return end
	local payload = string.format("1\t%d\t%.4f\t%.4f\t%s", s.mapID, s.x, s.y, ((s.name or ""):gsub("\t", " ")))
	pcall(C_ChatInfo.SendAddonMessage, "Bridge", payload:sub(1, 250), channel, target)
end

-- target: a quién se susurra (solo con channel = "WHISPER")
local function ShareStop(s, channel, target)
	local where = string.format("(%s %.1f, %.1f)", s.zone or "?", s.x * 100, s.y * 100)
	local link = StopLink(s)
	local msg = link and (link .. " " .. s.name .. " " .. where) or (s.name .. " " .. where)
	if not pcall(SendChatMessage, msg, channel, nil, target) and channel == "INSTANCE_CHAT" then
		channel = "BATTLEGROUND"
		pcall(SendChatMessage, msg, channel)
	end
	-- Quien tenga Bridge la recibe además como parada (con la pregunta de si la quiere)
	MapScoutLink.SendStopData(s, channel, target)
	Print(L.STOP_SHARED:format(s.name))
end

-- Nombre de la ruta tal como sale en la línea del chat al compartirla (como mucho 60 bytes,
-- sin cortar una letra por la mitad). Quien la recibe lo usa para casar la línea con los datos.
local function ChatRouteName(name)
	name = (name or "?"):gsub("[\t\r\n|]", " ")
	if #name > 60 then
		name = name:sub(1, 60):gsub("[\192-\255][\128-\191]*$", "") .. "…"
	end
	return name
end

-- Compartir una ruta entera con el grupo, la banda o la hermandad.
-- Primero van los datos (mensajes de addon troceados: solo los recibe quien tiene Bridge) y
-- al final una línea normal en el chat, que ven todos; Bridge la convierte en un enlace.
-- (Bloque: fuera quedan ShareRoute y ShareChannels.)
local ShareRoute, ShareChannels
do
	local MAX_STOPS = 100
	local CHUNK = 220 -- cada mensaje de addon admite 255 caracteres, con la cabecera
	local sent = 0

	-- Paradas que se comparten: todas menos tu cadáver
	local function SharedStops(route)
		local list = {}
		for _, st in ipairs(route.stops) do
			if not st.corpse and st.mapID then table.insert(list, st) end
		end
		return list
	end

	local function Clean(text)
		return ((text or ""):gsub("[\t\r\n|]", " "))
	end

	-- Canales en los que estás (menú de compartir de las rutas y de las paradas):
	-- onPick(what, canal, objetivo) se llama con lo elegido
	function ShareChannels(route, onPick)
		local items = {}
		local _, instanceType = IsInInstance()
		local function add(text, ok, channel)
			if ok then
				table.insert(items, { text = text, func = function() onPick(route, channel) end })
			end
		end
		add(L.SHARE_PARTY, IsInGroup and IsInGroup() and not (IsInRaid and IsInRaid()), "PARTY")
		add(L.SHARE_RAID, IsInRaid and IsInRaid(), "RAID")
		add(L.SHARE_BATTLEGROUND, instanceType == "pvp", "INSTANCE_CHAT")
		add(L.SHARE_GUILD, IsInGuild and IsInGuild(), "GUILD")
		-- Susurrar a tu objetivo (un jugador; también tú mismo)
		if UnitIsPlayer("target") then
			local target = GetUnitName("target", true)
			if target then
				table.insert(items, { text = L.SHARE_WHISPER:format(Ambiguate and Ambiguate(target, "short") or target),
					func = function() onPick(route, "WHISPER", target) end })
			end
		end
		if #items == 0 then
			items[1] = { text = L.SHARE_NO_CHANNEL, disabled = true, func = function() end }
		end
		return items
	end

	-- target: a quién se susurra (solo con channel = "WHISPER")
	function ShareRoute(route, channel, target)
		local stops = SharedStops(route)
		if #stops == 0 then return end
		if #stops > MAX_STOPS then
			Print(L.ROUTE_SHARE_TOO_BIG:format(MAX_STOPS))
			return
		end
		-- La Ruta temporal se comparte como "Ruta de <personaje>"
		local name, desc = route.name, route.desc
		if route.quick then
			name, desc = L.ROUTE_OF:format(UnitName("player") or "?"), nil
		end
		-- Los datos: "nombre<tab>descripción" y una línea por parada
		-- (Una ruta circular lleva "circular" detrás; las versiones de Bridge que no lo
		-- conocen lo ven como parte de la descripción)
		local lines = { Clean(name) .. "\t" .. Clean(desc) .. (route.circular and "\tcircular" or "") }
		for _, st in ipairs(stops) do
			table.insert(lines, string.format("%d\t%.4f\t%.4f\t%s\t%s",
				st.mapID, st.x or 0, st.y or 0, Clean(st.name), Clean(st.desc)))
		end
		local data = table.concat(lines, "\n")
		local chunks = {}
		for i = 1, #data, CHUNK do table.insert(chunks, data:sub(i, i + CHUNK - 1)) end
		sent = sent + 1
		local id = string.format("%d%d", time() % 100000, sent)
		local addonChannel = channel
		local chat = L.ROUTE_SHARE_CHAT:format(ChatRouteName(name)):sub(1, 255)
		-- Espaciados, para que el juego no los corte; al terminar, la línea del chat
		local n = 0
		local function SendNext()
			n = n + 1
			if n <= #chunks then
				local msg = string.format("R\t%s\t%d\t%d\t%s", id, n, #chunks, chunks[n])
				local ok = pcall(C_ChatInfo.SendAddonMessage, "Bridge", msg, addonChannel, target)
				if not ok and addonChannel == "INSTANCE_CHAT" then
					addonChannel = "BATTLEGROUND"
					pcall(C_ChatInfo.SendAddonMessage, "Bridge", msg, addonChannel)
				end
				C_Timer.After(0.2, SendNext)
			else
				if not pcall(SendChatMessage, chat, channel, nil, target) and channel == "INSTANCE_CHAT" then
					pcall(SendChatMessage, chat, "BATTLEGROUND")
				end
				Print(L.ROUTE_SHARED_SENT:format(name or "?"))
			end
		end
		if C_ChatInfo and C_ChatInfo.SendAddonMessage then
			SendNext()
		else
			n = #chunks
			SendNext()
		end
	end
end

---------------------------------------------------------------------------
-- Copiar los /way que no manda Bridge (escritos a mano, macros, otros addons)
---------------------------------------------------------------------------

local hookedWay = {}

local zoneLookup
local function LookupZone(name)
	if not zoneLookup then
		-- Índice nombre -> mapa, construido una sola vez. Preferimos zonas sobre otros tipos.
		zoneLookup = {}
		local zoneType = Enum and Enum.UIMapType and Enum.UIMapType.Zone or 3
		for id = 1, 5000 do
			local info = C_Map.GetMapInfo(id)
			if info and info.name and info.name ~= "" then
				local key = info.name:lower()
				local prev = zoneLookup[key]
				if not prev or (info.mapType == zoneType and prev.mapType ~= zoneType) then
					zoneLookup[key] = { mapID = id, mapType = info.mapType }
				end
			end
		end
	end
	local hit = zoneLookup[name:lower()]
	return hit and hit.mapID
end

-- "/way [zona] x y [texto]", también "#mapID x y" y "x,y"
local function ParseWay(msg)
	local tokens = {}
	-- La coma solo separa coordenadas ("42.5,65.3" o "42.5, 65.3"); en el nombre se respeta
	for t in msg:gsub("(%d)%s*,%s*(%d)", "%1 %2"):gmatch("%S+") do table.insert(tokens, t) end
	for i = 1, #tokens - 1 do
		local x, y = tonumber(tokens[i]), tonumber(tokens[i + 1])
		if x and y then
			local zone = table.concat(tokens, " ", 1, i - 1)
			local text = table.concat(tokens, " ", i + 2)
			local mapID
			if zone == "" then
				mapID = C_Map.GetBestMapForUnit("player")
			elseif zone:match("^#%d+$") then
				mapID = tonumber(zone:sub(2))
			else
				mapID = LookupZone(zone)
			end
			if mapID and x >= 0 and x <= 100 and y >= 0 and y <= 100 then
				return mapID, x / 100, y / 100, (text ~= "" and text or nil)
			end
			return
		end
	end
end

-- Devuelve la parada nueva, true si no había nada que añadir (ya existía o era
-- "reset all") o false si la línea no se entiende.
local function OnExternalWay(msg)
	if sendingOurs or not DB or type(msg) ~= "string" then return true end
	local lower = msg:lower():match("^%s*(.-)%s*$")
	-- Como en TomTom: /way reset all, /way reset <zona>, /way reset not <zona>
	local resetArg = lower:match("^reset%s*(.*)$")
	if resetArg then
		if resetArg == "all" then
			ClearStops()
			return true
		end
		local negate, zoneName = false, resetArg
		if resetArg:match("^not%s+") then negate, zoneName = true, resetArg:gsub("^not%s+", "") end
		local zoneID = zoneName ~= "" and LookupZone(zoneName)
		if not zoneID then
			Print(L.WAY_RESET_USAGE)
			return true
		end
		RemoveStopsWhere(function(st)
			local inZone = st.mapID == zoneID or (st.zone or ""):lower() == zoneName
			if negate then return not inZone end
			return inZone
		end)
		return true
	end
	local mapID, x, y, text = ParseWay(msg)
	if not mapID then return false end
	NoRoute.Leave()
	for _, s in ipairs(Stops()) do
		if s.mapID == mapID and math.abs(s.x - x) < 0.002 and math.abs(s.y - y) < 0.002 then return true end
	end
	local info = C_Map.GetMapInfo(mapID)
	local zoneName = info and info.name or "?"
	text = text or zoneName
	local cont, wx, wy = ToWorld(mapID, x, y)
	local stop = {
		id = NewStopId(), name = text, zone = zoneName, mapID = mapID, x = x, y = y, cont = cont, wx = wx, wy = wy,
		line = string.format("/way %s %.1f %.1f %s", zoneName, x * 100, y * 100, text), source = "/way",
	}
	table.insert(Stops(), stop)
	RefreshPins()
	Fire("STOP_ADDED", PublicStop(stop))
	if DB.debug then Print(L.DEBUG_EXTERNAL:format(text)) end
	return stop
end

-- Lo que escribes en el chat: AzerothGPS lo lee ahí, así que Bridge también.
local pendingChatLine = {}
local function HookChatBoxes()
	for i = 1, (NUM_CHAT_WINDOWS or 10) do
		local eb = _G["ChatFrame" .. i .. "EditBox"]
		if eb and not eb.bridgeHooked then
			eb.bridgeHooked = true
			eb:HookScript("OnTextChanged", function(self)
				local t = self:GetText()
				if t and t ~= "" then pendingChatLine[self] = t end
			end)
			eb:HookScript("OnEscapePressed", function(self) pendingChatLine[self] = nil end)
			eb:HookScript("OnEnterPressed", function(self)
				local t = pendingChatLine[self]
				pendingChatLine[self] = nil
				if not t or sendingOurs then return end
				local wayArgs = t:match("^%s*/[wW][aA][yY]%s+(.*)$")
				if wayArgs then
					OnExternalWay(wayArgs)
				elseif t:lower():match("^%s*/agps%s+clear%s*$") then
					-- Borraste la ruta de AzerothGPS a mano: Bridge también vacía la ruta elegida
					-- (salvo tu cadáver)
					WipeKeepingCorpse(Stops())
					RefreshPins()
					Fire("STOPS_CLEARED")
				end
			end)
		end
	end
end

local function HookWayCommands()
	local hookedAny = false
	for _, h in ipairs(HandlersFor("/way")) do
		if not hookedWay[h.key] then
			hookedWay[h.key] = true
			hooksecurefunc(SlashCmdList, h.key, function(msg) OnExternalWay(msg) end)
			hookedAny = true
		end
	end
	-- El chat guarda una copia de cada comando; la borramos para que use la versión enganchada
	if hookedAny and hash_SlashCmdList then
		hash_SlashCmdList["/WAY"] = nil
	end
end

-- ¿Es una de las cajas de escribir del chat?
local function IsChatEditBox(eb)
	if not eb then return false end
	for i = 1, (NUM_CHAT_WINDOWS or 10) do
		if eb == _G["ChatFrame" .. i .. "EditBox"] then return true end
	end
	return false
end

-- /way de Bridge: solo se registra si ningún otro addon tiene /way. Así el juego
-- no responde "comando desconocido" y la parada se añade aunque no haya AzerothGPS.
local function BridgeWayCommand(msg, editBox)
	if sendingOurs then return end -- un /way que Bridge escribe para AzerothGPS
	local result = OnExternalWay(msg)
	if result == false then
		Print(L.WAY_USAGE)
		return
	end
	-- AzerothGPS lee lo que se escribe en el chat. Si el /way llega por otro sitio
	-- (una macro, otro addon), no lo ha visto: se lo mandamos nosotros.
	if type(result) == "table" then
		-- Sin AzerothGPS nadie más avisa: lo hacemos nosotros
		if not HasGPS() then
			Print(string.format("%s: |cffffd100%s|r (%s %.1f, %.1f)",
				L.STOP_ADDED, result.name, result.zone, result.x * 100, result.y * 100))
		elseif not IsChatEditBox(editBox) then
			SendToGPS(result.line)
		end
	end
end

-- Con AzerothGPS cargado no hace falta: él ya se queda con los /way que escribes
-- (y contesta a los que están mal), y Bridge recoge la parada leyendo el chat.
local wayRegistered = false
local wayStatus -- por qué no se registró (para /bridge diag)
local function RegisterWayCommand()
	if wayRegistered then return end
	if HasGPS() then wayStatus = "agps" return end
	if SlashExists("/way") then wayStatus = "other" return end
	SLASH_BRIDGEWAY1 = "/way"
	SlashCmdList.BRIDGEWAY = BridgeWayCommand
	-- El chat guarda una copia de los comandos: que vuelva a mirar
	if hash_SlashCmdList then hash_SlashCmdList["/WAY"] = nil end
	wayRegistered = true
end

---------------------------------------------------------------------------
-- Importar una lista de /way pegada (de una guía, una web, otro jugador)
---------------------------------------------------------------------------

-- ¿Ya hay una parada en ese sitio? (mismo criterio que /way)
local function StopExistsAt(mapID, x, y, route)
	for _, s in ipairs(StopsOf(route)) do
		if s.mapID == mapID and math.abs(s.x - x) < 0.002 and math.abs(s.y - y) < 0.002 then return true end
	end
	return false
end

-- Cada línea con coordenadas se convierte en una parada, en orden. Vale con o sin
-- "/way" delante (y "/tway" de TomTom); las líneas vacías no cuentan.
-- route: la ruta donde se importa (sin ruta, la elegida)
local function ImportWayLines(text, clearFirst, route)
	local added, repeated, bad = 0, 0, 0
	if clearFirst then ClearStops(true, route) end
	for raw in (text or ""):gmatch("[^\r\n]+") do
		local line = raw:match("^%s*(.-)%s*$")
		-- Las líneas vacías y los comentarios ("# Bridge: <nombre>" al exportar) no cuentan
		if line ~= "" and not line:match("^#") then
			local lower = line:lower()
			local args = line
			if lower:match("^/t?way%s") then
				args = line:gsub("^%S+%s+", "")
			elseif lower:match("^/") then
				args = nil -- otro comando: no es una parada
			end
			-- "/way reset ..." no se aplica al importar
			local mapID, x, y, name
			if args and not args:lower():match("^reset") then
				mapID, x, y, name = ParseWay(args)
			end
			if not mapID then
				bad = bad + 1
			elseif StopExistsAt(mapID, x, y, route) then
				repeated = repeated + 1
			elseif AddStop(mapID, x, y, name, false, false, { source = "import", silent = true, route = route }) then
				added = added + 1
			else
				bad = bad + 1
			end
		end
	end
	local parts = { L.IMPORT_ADDED:format(added) }
	if repeated > 0 then table.insert(parts, L.IMPORT_REPEATED:format(repeated)) end
	if bad > 0 then table.insert(parts, L.IMPORT_BAD:format(bad)) end
	Print(table.concat(parts, ", ") .. ".")
	return added
end

-- GatherMate2 (épica K): crear rutas con los nodos de recolección del jugador. Se leen en el
-- juego con las funciones de GatherMate2 (GetNodesForZone, GetNameForNode, DecodeLoc), siempre
-- con pcall; no se copia nada suyo. Sin GatherMate2 la opción no aparece.
-- Ventana: árbol de zonas (las del juego que tienen nodos) y, dentro, sus tipos de nodo con
-- casillas. Cada zona marcada será su propia ruta.
local GatherMateAddon, ShowGatherMate
do
	local TYPES = {
		["Herb Gathering"] = { 1, "GM_TYPE_HERB" },
		["Mining"] = { 2, "GM_TYPE_MINING" },
		["Fishing"] = { 3, "GM_TYPE_FISHING" },
		["Extract Gas"] = { 4, "GM_TYPE_GAS" },
		["Treasure"] = { 5, "GM_TYPE_TREASURE" },
		["Archaeology"] = { 6, "GM_TYPE_ARCH" },
	}
	local ROW_HEIGHT = 20

	-- GatherMate2 cargado y con las funciones que usamos (si no, nil)
	function GatherMateAddon()
		local stub = _G.LibStub
		if type(stub) ~= "table" and type(stub) ~= "function" then return nil end
		local ok, gm = pcall(function()
			local ace = stub("AceAddon-3.0", true)
			return ace and ace:GetAddon("GatherMate2", true)
		end)
		if ok and type(gm) == "table" and type(gm.GetNodesForZone) == "function"
			and type(gm.GetNameForNode) == "function" and type(gm.DecodeLoc) == "function"
			and type(gm.db_types) == "table" then
			return gm
		end
		return nil
	end

	-- Todos los mapas del juego bajo Azeroth (y el cosmos, por si hay más mundos), sin repetir
	local function GameMaps()
		local list, seen = {}, {}
		if not (C_Map and C_Map.GetMapChildrenInfo) then return list end
		for _, root in ipairs({ 947, 946 }) do
			local ok, children = pcall(C_Map.GetMapChildrenInfo, root, nil, true)
			if ok and type(children) == "table" then
				for _, info in ipairs(children) do
					if info.mapID and not seen[info.mapID] then
						seen[info.mapID] = true
						table.insert(list, info)
					end
				end
			end
		end
		return list
	end

	-- Zonas con nodos: { mapID, name, total, types = { { dbType, nodeID, name, count, checked } } }
	local function Collect(gm)
		local zones = {}
		for _, info in ipairs(GameMaps()) do
			local zone
			for _, dbType in ipairs(gm.db_types) do
				local counts = {}
				local ok = pcall(function()
					for _, nodeID in gm:GetNodesForZone(info.mapID, dbType, true) do
						counts[nodeID] = (counts[nodeID] or 0) + 1
					end
				end)
				if ok then
					for nodeID, n in pairs(counts) do
						zone = zone or { mapID = info.mapID, name = info.name or tostring(info.mapID), types = {}, total = 0 }
						local okName, name = pcall(gm.GetNameForNode, gm, dbType, nodeID)
						if not okName or type(name) ~= "string" then name = "#" .. tostring(nodeID) end
						table.insert(zone.types, { dbType = dbType, nodeID = nodeID, name = name, count = n })
						zone.total = zone.total + n
					end
				end
			end
			if zone then
				table.sort(zone.types, function(a, b)
					local oa, ob = (TYPES[a.dbType] or { 99 })[1], (TYPES[b.dbType] or { 99 })[1]
					if oa ~= ob then return oa < ob end
					return a.name < b.name
				end)
				table.insert(zones, zone)
			end
		end
		table.sort(zones, function(a, b) return a.name < b.name end)
		return zones
	end

	-- La zona donde estás (o una de sus "madres"), para ponerla arriba y desplegada
	local function PlayerMaps()
		local set = {}
		local id = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
		local guard = 0
		while id and guard < 10 do
			set[id] = true
			local info = C_Map.GetMapInfo(id)
			id = info and info.parentMapID
			guard = guard + 1
		end
		return set
	end

	-- "all", "none" o "some" según los tipos marcados
	local function ZoneState(zone)
		local on, off = false, false
		for _, t in ipairs(zone.types) do
			if t.checked then on = true else off = true end
		end
		return (on and off) and "some" or (on and "all" or "none")
	end

	local function SetCheckState(check, state)
		check:SetChecked(state ~= "none")
		local tex = check:GetCheckedTexture()
		if tex then
			tex:SetDesaturated(state == "some")
			tex:SetAlpha(state == "some" and 0.6 or 1)
		end
	end

	-- Crea una ruta por zona con los tipos marcados, ordenada en circuito corto. Las paradas se
	-- montan aquí y no con AddStop: las rutas son nuevas (no se siguen) y así no se repintan
	-- los pines por cada nodo. Devuelve la primera ruta creada.
	local function CreateRoutes(zones)
		local gm = GatherMateAddon()
		if not gm then return nil end
		local first, routes, stops, pending = nil, 0, 0, 0
		local function Sorted()
			pending = pending - 1
			if pending == 0 then Print(L.GM_SORTED) end
		end
		for _, z in ipairs(zones or {}) do
			local wanted = {}
			for _, t in ipairs(z.types) do
				if t.checked then
					wanted[t.dbType] = wanted[t.dbType] or {}
					wanted[t.dbType][t.nodeID] = t.name
				end
			end
			local route
			for dbType, ids in pairs(wanted) do
				pcall(function()
					for coord, nodeID in gm:GetNodesForZone(z.mapID, dbType, true) do
						local name = ids[nodeID]
						local x, y
						if name then x, y = gm:DecodeLoc(coord) end
						local zMap, zx, zy, zoneName
						if x and y then zMap, zx, zy, zoneName = ToZone(z.mapID, x, y) end
						if zMap then
							if not route then
								route = NewRoute(UniqueRouteName(z.name))
								route.circular = true -- rutas de farmeo: se dan vueltas
							end
							local cont, wx, wy = ToWorld(zMap, zx, zy)
							table.insert(route.stops, {
								id = NewStopId(), name = name, zone = zoneName, mapID = zMap, x = zx, y = zy,
								cont = cont, wx = wx, wy = wy, source = "gathermate",
								line = string.format("/way %s %.1f %.1f %s", zoneName, zx * 100, zy * 100, name),
							})
							stops = stops + 1
						end
					end
				end)
			end
			if route then
				-- Las grandes se ordenan en segundo plano; al terminar todas, se avisa
				pending = pending + 1
				if Sorting.Sort(route, true, Sorted) == true then pending = pending - 1 end
				routes = routes + 1
				first = first or route
			end
		end
		RefreshPins()
		Print(L.GM_CREATED:format(routes, stops))
		return first
	end

	local gmFrame
	local function CreateFrameGM()
		local f = CreateFrame("Frame", "BridgeGatherMateFrame", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
		f:SetSize(460, 500)
		f:SetPoint("CENTER")
		f:SetFrameStrata("FULLSCREEN_DIALOG")
		f:SetToplevel(true)
		f:SetClampedToScreen(true)
		if f.SetBackdrop then
			f:SetBackdrop({
				bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
				edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
				tile = true, tileSize = 32, edgeSize = 32,
				insets = { left = 11, right = 12, top = 12, bottom = 11 },
			})
		end
		local bg = f:CreateTexture(nil, "BACKGROUND", nil, -1)
		bg:SetPoint("TOPLEFT", 11, -12)
		bg:SetPoint("BOTTOMRIGHT", -12, 11)
		bg:SetColorTexture(0.06, 0.06, 0.07, 0.97)
		f:EnableMouse(true)
		f:SetMovable(true)
		f:RegisterForDrag("LeftButton")
		f:SetScript("OnDragStart", f.StartMoving)
		f:SetScript("OnDragStop", f.StopMovingOrSizing)
		CloseOnEscape(f)

		local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		title:SetPoint("TOP", 0, -18)
		title:SetText(L.GM_TITLE)
		local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
		close:SetPoint("TOPRIGHT", -6, -6)

		local hint = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
		hint:SetPoint("TOPLEFT", 24, -42)
		hint:SetPoint("RIGHT", -24, 0)
		hint:SetJustifyH("LEFT")
		hint:SetText(L.GM_HINT)

		-- "Todo": marca o desmarca todos los tipos de todas las zonas
		local all = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
		all:SetSize(22, 22)
		all:SetPoint("TOPLEFT", 40, -72)
		local allText = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		allText:SetPoint("LEFT", all, "RIGHT", 2, 0)
		allText:SetText(L.GM_ALL)
		local allCount = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		allCount:SetPoint("RIGHT", f, "TOPRIGHT", -52, -83)
		f.All, f.AllCount = all, allCount

		local box = CreateFrame("Frame", nil, f, BackdropTemplateMixin and "BackdropTemplate" or nil)
		box:SetPoint("TOPLEFT", 20, -98)
		box:SetPoint("BOTTOMRIGHT", -20, 54)
		if box.SetBackdrop then
			box:SetBackdrop({
				bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
				edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
				tile = true, tileSize = 16, edgeSize = 14,
				insets = { left = 3, right = 3, top = 3, bottom = 3 },
			})
			box:SetBackdropColor(0, 0, 0, 0.8)
		end
		local sf = CreateFrame("ScrollFrame", "BridgeGatherMateScroll", box, "UIPanelScrollFrameTemplate")
		sf:SetPoint("TOPLEFT", 6, -6)
		sf:SetPoint("BOTTOMRIGHT", -28, 6)
		local content = CreateFrame("Frame", nil, sf)
		content:SetSize(380, 1)
		sf:SetScrollChild(content)
		f.Content, f.rows = content, {}

		local empty = box:CreateFontString(nil, "OVERLAY", "GameFontDisable")
		empty:SetPoint("CENTER")
		empty:SetText(L.GM_EMPTY)
		f.Empty = empty

		local selected = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		selected:SetPoint("BOTTOMLEFT", 24, 24)
		f.Selected = selected

		local cancel = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
		cancel:SetSize(110, 24)
		cancel:SetPoint("BOTTOMRIGHT", -20, 18)
		cancel:SetText(CANCEL or "Cancel")
		cancel:SetScript("OnClick", function() f:Hide() end)

		-- Importar: una ruta nueva por cada zona con algo marcado
		local import = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
		import:SetSize(110, 24)
		import:SetPoint("RIGHT", cancel, "LEFT", -8, 0)
		import:SetText(L.IMPORT_BUTTON)
		import:SetScript("OnClick", function()
			local first = CreateRoutes(f.zones)
			f:Hide()
			if first and managerFrame then
				managerFrame.selectedRouteId = first.id
				if managerFrame:IsShown() then managerFrame:Refresh() end
			end
		end)
		f.Import = import

		local function NewRow(i)
			local row = CreateFrame("Frame", nil, content)
			row:SetHeight(ROW_HEIGHT)
			row:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_HEIGHT)
			row:SetPoint("RIGHT", content, "RIGHT", 0, 0)
			local toggle = CreateFrame("Button", nil, row)
			toggle:SetSize(14, 14)
			toggle:SetPoint("LEFT", 2, 0)
			toggle:SetScript("OnClick", function()
				row.zone.expanded = not row.zone.expanded
				f:Layout()
			end)
			local check = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
			check:SetSize(20, 20)
			check:SetScript("OnClick", function(self)
				if row.type then
					row.type.checked = self:GetChecked() and true or false
				else
					local on = ZoneState(row.zone) ~= "all"
					for _, t in ipairs(row.zone.types) do t.checked = on end
				end
				f:Layout()
			end)
			local label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
			label:SetPoint("LEFT", check, "RIGHT", 2, 0)
			label:SetJustifyH("LEFT")
			label:SetWordWrap(false)
			local count = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
			count:SetPoint("RIGHT", -6, 0)
			label:SetPoint("RIGHT", count, "LEFT", -8, 0)
			row.Toggle, row.Check, row.Label, row.Count = toggle, check, label, count
			f.rows[i] = row
			return row
		end

		-- Pinta las filas visibles (zonas y, si están desplegadas, sus tipos) y los totales
		function f:Layout()
			local i, nodes, zonesOn, total = 0, 0, 0, 0
			local anyOn, anyOff = false, false
			for _, z in ipairs(self.zones) do
				local state = ZoneState(z)
				if state ~= "none" then zonesOn = zonesOn + 1 end
				if state ~= "all" then anyOff = true end
				if state ~= "none" then anyOn = true end
				total = total + z.total
				i = i + 1
				local row = self.rows[i] or NewRow(i)
				row.zone, row.type = z, nil
				row.Toggle:Show()
				local tex = z.expanded and "Interface\\Buttons\\UI-MinusButton-Up" or "Interface\\Buttons\\UI-PlusButton-Up"
				row.Toggle:SetNormalTexture(tex)
				row.Toggle:SetPushedTexture(z.expanded and "Interface\\Buttons\\UI-MinusButton-Down" or "Interface\\Buttons\\UI-PlusButton-Down")
				row.Check:ClearAllPoints()
				row.Check:SetPoint("LEFT", 18, 0)
				SetCheckState(row.Check, state)
				row.Label:SetFontObject("GameFontNormal")
				row.Label:SetText(z.name)
				row.Count:SetFontObject("GameFontNormal")
				row.Count:SetText(z.total)
				row:Show()
				for _, t in ipairs(z.types) do
					if t.checked then nodes = nodes + t.count end
					if z.expanded then
						i = i + 1
						local trow = self.rows[i] or NewRow(i)
						trow.zone, trow.type = z, t
						trow.Toggle:Hide()
						trow.Check:ClearAllPoints()
						trow.Check:SetPoint("LEFT", 40, 0)
						SetCheckState(trow.Check, t.checked and "all" or "none")
						trow.Label:SetFontObject("GameFontHighlight")
						local kind = TYPES[t.dbType]
						trow.Label:SetText(kind and ("%s |cff888888(%s)|r"):format(t.name, L[kind[2]]) or t.name)
						trow.Count:SetFontObject("GameFontHighlight")
						trow.Count:SetText(t.count)
						trow:Show()
					end
				end
			end
			for j = i + 1, #self.rows do self.rows[j]:Hide() end
			self.Content:SetHeight(math.max(1, i * ROW_HEIGHT))
			SetCheckState(self.All, (anyOn and anyOff) and "some" or (anyOn and "all" or "none"))
			self.All:SetEnabled(#self.zones > 0)
			self.AllCount:SetText(total)
			self.Empty:SetShown(#self.zones == 0)
			self.Selected:SetText(L.GM_SELECTED:format(nodes, zonesOn))
			self.Import:SetEnabled(nodes > 0)
		end

		all:SetScript("OnClick", function()
			local on = false
			for _, z in ipairs(f.zones) do
				if ZoneState(z) ~= "all" then on = true break end
			end
			for _, z in ipairs(f.zones) do
				for _, t in ipairs(z.types) do t.checked = on end
			end
			f:Layout()
		end)

		f:Hide()
		return f
	end

	function ShowGatherMate()
		local gm = GatherMateAddon()
		if not gm then return end
		gmFrame = gmFrame or CreateFrameGM()
		local zones = Collect(gm)
		-- Tu zona, arriba y desplegada
		local here = PlayerMaps()
		for idx, z in ipairs(zones) do
			if here[z.mapID] then
				table.remove(zones, idx)
				table.insert(zones, 1, z)
				z.expanded = true
				break
			end
		end
		gmFrame.zones = zones
		gmFrame:Show()
		gmFrame:Layout()
	end
end

local importFrame
-- route: la ruta donde se importa (sin ruta, la elegida)
local function ShowImport(route)
	if not importFrame then
		local f = CreateFrame("Frame", "BridgeImportFrame", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
		f:SetSize(560, 380)
		f:SetPoint("CENTER")
		f:SetFrameStrata("FULLSCREEN_DIALOG")
		f:SetToplevel(true)
		f:SetClampedToScreen(true)
		if f.SetBackdrop then
			f:SetBackdrop({
				bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
				edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
				tile = true, tileSize = 32, edgeSize = 32,
				insets = { left = 11, right = 12, top = 12, bottom = 11 },
			})
		end
		local bg = f:CreateTexture(nil, "BACKGROUND", nil, -1)
		bg:SetPoint("TOPLEFT", 11, -12)
		bg:SetPoint("BOTTOMRIGHT", -12, 11)
		bg:SetColorTexture(0.06, 0.06, 0.07, 0.97)
		f:EnableMouse(true)
		f:SetMovable(true)
		f:RegisterForDrag("LeftButton")
		f:SetScript("OnDragStart", f.StartMoving)
		f:SetScript("OnDragStop", f.StopMovingOrSizing)
		CloseOnEscape(f) -- Esc la cierra (solo a ella)

		local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		title:SetPoint("TOP", 0, -18)
		f.Title = title
		local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
		close:SetPoint("TOPRIGHT", -6, -6)

		local hint = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
		hint:SetPoint("TOPLEFT", 24, -42)
		hint:SetPoint("RIGHT", -24, 0)
		hint:SetJustifyH("LEFT")
		hint:SetText(L.IMPORT_HINT)

		-- Cuadro de texto de varias líneas, con fondo para que se vea dónde pegar
		local box = CreateFrame("Frame", nil, f, BackdropTemplateMixin and "BackdropTemplate" or nil)
		box:SetPoint("TOPLEFT", 20, -62)
		box:SetPoint("BOTTOMRIGHT", -20, 104)
		if box.SetBackdrop then
			box:SetBackdrop({
				bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
				edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
				tile = true, tileSize = 16, edgeSize = 14,
				insets = { left = 3, right = 3, top = 3, bottom = 3 },
			})
			box:SetBackdropColor(0, 0, 0, 0.8)
		end
		local sf = CreateFrame("ScrollFrame", "BridgeImportScroll", box, "UIPanelScrollFrameTemplate")
		sf:SetPoint("TOPLEFT", 8, -8)
		sf:SetPoint("BOTTOMRIGHT", -28, 8)
		local eb = CreateFrame("EditBox", nil, sf)
		eb:SetMultiLine(true)
		eb:SetAutoFocus(false)
		eb:SetFontObject(ChatFontNormal)
		eb:SetWidth(470)
		eb:SetScript("OnEscapePressed", function() f:Hide() end)
		sf:SetScrollChild(eb)
		-- Clic en cualquier parte del cuadro: a escribir
		box:EnableMouse(true)
		box:SetScript("OnMouseDown", function() eb:SetFocus() end)
		f.Edit = eb

		-- Importar como ruta nueva, con su nombre (se propone el de "# Bridge: <nombre>")
		local newRoute = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
		newRoute:SetSize(24, 24)
		newRoute:SetPoint("BOTTOMLEFT", 20, 72)
		local newText = newRoute.Text or newRoute.text or newRoute:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		newText:ClearAllPoints()
		newText:SetPoint("LEFT", newRoute, "RIGHT", 2, 0)
		newText:SetText(L.IMPORT_AS_NEW)
		local newName = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
		newName:SetSize(220, 20)
		newName:SetPoint("LEFT", newText, "RIGHT", 12, 0)
		newName:SetAutoFocus(false)
		newName:SetMaxLetters(60)
		f.NewRoute, f.NewName = newRoute, newName

		local check = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
		check:SetSize(24, 24)
		check:SetPoint("BOTTOMLEFT", 20, 44)
		local checkText = check.Text or check.text or check:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		checkText:ClearAllPoints()
		checkText:SetPoint("LEFT", check, "RIGHT", 2, 0)
		checkText:SetText(L.IMPORT_CLEAR_FIRST)
		f.Clear = check

		-- En una ruta nueva no hay nada que borrar antes; el nombre solo se escribe si es nueva
		function f:UpdateNewRoute()
			local isNew = newRoute:GetChecked() and true or false
			newName:SetEnabled(isNew)
			newName:SetAlpha(isNew and 1 or 0.5)
			check:SetEnabled(not isNew)
			if isNew then check:SetChecked(false) end
			-- Que se vea desactivada (el juego no pone en gris el texto de una casilla)
			check:SetAlpha(isNew and 0.4 or 1)
			if isNew then checkText:SetTextColor(0.5, 0.5, 0.5) else checkText:SetTextColor(1, 1, 1) end
			self.Title:SetText(isNew and L.IMPORT_TITLE_NEW or L.IMPORT_TITLE_ROUTE:format((self.route or ChosenRoute()).name or "?"))
		end
		newRoute:SetScript("OnClick", function()
			f.newTouched = true -- ya no se marca sola
			f:UpdateNewRoute()
		end)
		newName:SetScript("OnTextChanged", function(_, userInput)
			if userInput then f.nameTouched = true end
		end)
		-- Si el texto empieza por "# Bridge: <nombre>", se propone ese nombre y se marca la casilla
		eb:SetScript("OnTextChanged", function(self)
			-- (solo en esa misma línea: tras "Bridge:" se saltan espacios, no saltos de línea)
			local header = (self:GetText() or ""):match("^%s*#[ \t]*[Bb]ridge:[ \t]*([^\r\n]+)")
			header = header and header:match("^(.-)%s*$")
			if header == "" then header = nil end
			-- Mientras no los toques a mano, el nombre y la casilla siguen a la cabecera: si se
			-- queda sin nombre o desaparece, el nombre se vacía y la casilla se desmarca
			if not f.nameTouched then newName:SetText(header or "") end
			if not f.newTouched and (newRoute:GetChecked() and true or false) ~= (header ~= nil) then
				newRoute:SetChecked(header ~= nil)
				f:UpdateNewRoute()
			end
		end)

		local cancel = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
		cancel:SetSize(110, 24)
		cancel:SetPoint("BOTTOMRIGHT", -20, 18)
		cancel:SetText(CANCEL or "Cancel")
		cancel:SetScript("OnClick", function() f:Hide() end)

		local import = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
		import:SetSize(110, 24)
		import:SetPoint("RIGHT", cancel, "LEFT", -8, 0)
		import:SetText(L.IMPORT_BUTTON)
		import:SetScript("OnClick", function()
			if newRoute:GetChecked() then
				-- Ruta guardada nueva (nombre sin repetir) y, en Gestionar rutas, queda elegida
				local name = CleanName(newName:GetText()) or L.ROUTE_NEW_NAME:format(#AllRoutes())
				local created = CreateRoute(name)
				for raw in (eb:GetText() or ""):gmatch("[^\r\n]+") do
					if raw:match("^%s*#%s*[Cc]ircular%s*$") then created.circular = true break end
				end
				ImportWayLines(eb:GetText(), false, created)
				if managerFrame then
					managerFrame.selectedRouteId = created.id
					if managerFrame:IsShown() then managerFrame:Refresh() end
				end
			else
				ImportWayLines(eb:GetText(), check:GetChecked(), f.route)
			end
			f:Hide()
		end)

		f:HookScript("OnShow", function() -- HookScript: no quitar lo que puso CloseOnEscape
			f.newTouched, f.nameTouched = false, false
			newRoute:SetChecked(false)
			newName:SetText("")
			eb:SetText("")
			check:SetChecked(false)
			f:UpdateNewRoute()
			eb:SetFocus()
		end)
		-- Las ventanas nuevas nacen visibles: la dejamos oculta hasta que se abra
		f:Hide()
		importFrame = f
	end
	-- El título dice en qué ruta se importa
	importFrame.route = route
	importFrame:Show()
	importFrame:UpdateNewRoute()
end

-- Mueve una parada a otro punto y rehace la ruta de AzerothGPS
local function MoveStop(index, mapID, x, y)
	local s = Stops()[index]
	if not s then return end
	local zMap, zx, zy, zoneName = ToZone(mapID, x, y)
	if not zMap then
		Print(L.DROP_IN_ZONE)
		RefreshPins()
		return
	end
	local cont, wx, wy = ToWorld(zMap, zx, zy)
	s.zone, s.mapID, s.x, s.y, s.cont, s.wx, s.wy = zoneName, zMap, zx, zy, cont, wx, wy
	s.line = string.format("/way %s %.1f %.1f %s", zoneName, zx * 100, zy * 100, s.name)
	RebuildRoute()
	RefreshPins()
	Print(string.format("%s: |cffffd100%s|r (%s %.1f, %.1f)", L.STOP_MOVED, s.name, zoneName, zx * 100, zy * 100))
	Fire("STOP_CHANGED", PublicStop(s))
	return true
end

---------------------------------------------------------------------------
-- Questie: "Establecer ruta" en el menú del rastreador de misiones
---------------------------------------------------------------------------

local function HookQuestie()
	if type(QuestieLoader) ~= "table" or type(QuestieLoader.ImportModule) ~= "function" then return end
	local function Import(name)
		local ok, mod = pcall(QuestieLoader.ImportModule, QuestieLoader, name)
		if ok and type(mod) == "table" then return mod end
	end
	local TrackerMenu = Import("TrackerMenu")
	local DistanceUtils = Import("DistanceUtils")
	local ZoneDB = Import("ZoneDB")
	local Eligibility = Import("TrackerMapEligibility")
	if not (TrackerMenu and DistanceUtils and ZoneDB) then
		Print(L.QUESTIE_LINK_FAILED)
		return
	end

	-- Dos opciones: "Establecer ruta" deja el objetivo como única parada (borra la ruta);
	-- "Añadir como parada" lo suma a la ruta elegida.
	local OPTIONS = {
		{ label = L.QUESTIE_SET_ROUTE, exclusive = true },
		{ label = L.QUESTIE_ADD_STOP, exclusive = false },
	}

	-- Questie da la zona como areaId y las coordenadas en 0-100
	local function GoTo(name, zone, x, y, exclusive)
		local ok, uiMapId = pcall(ZoneDB.GetUiMapIdByAreaId, ZoneDB, zone)
		if not ok or not uiMapId then
			Print(L.NO_MAP_FOR_TARGET)
			return
		end
		AddStop(uiMapId, x / 100, y / 100, name, exclusive, false, { source = "Questie" })
	end

	-- Misión entera: el objetivo más cercano
	local function QuestTarget(quest)
		local q = quest
		if Eligibility and Eligibility.RefreshAndGetCapabilities then
			local caps
			q, caps = Eligibility.RefreshAndGetCapabilities(quest.Id, quest.enrichment)
			if not (q and caps and caps.canNavigateQuest) then
				Print(L.QUEST_NO_TARGET)
				return
			end
		end
		local spawn, zone, name = DistanceUtils.GetNearestSpawnForQuest(q)
		if not spawn then
			Print(L.QUEST_NO_POINT)
			return
		end
		return name, zone, spawn[1], spawn[2]
	end

	if type(TrackerMenu.GetMenuForQuest) == "function" then
		local original = TrackerMenu.GetMenuForQuest
		TrackerMenu.GetMenuForQuest = function(self, quest, ...)
			local menu = original(self, quest, ...)
			pcall(function()
				if type(menu) ~= "table" or type(quest) ~= "table" then return end
				if Eligibility and Eligibility.GetCapabilities then
					local caps = Eligibility.GetCapabilities(quest)
					if caps and not caps.canNavigateQuest then return end
				end
				-- Tras el título y "Objetivos", una debajo de la otra
				local pos = math.min(3, #menu + 1)
				for k, opt in ipairs(OPTIONS) do
					table.insert(menu, pos + k - 1, {
						text = opt.label,
						notCheckable = true,
						func = function()
							local name, zone, x, y = QuestTarget(quest)
							if name or zone then GoTo(name, zone, x, y, opt.exclusive) end
						end,
					})
				end
			end)
			return menu
		end
	end

	-- Si "TomTom" es la imitación de Bridge, Questie pondría también su opción
	-- "Establecer objetivo de TomTom". Bridge ya tiene las suyas: esa se omite.
	for _, fname in ipairs({ "addTomTomOptionForQuest", "addTomTomOptionForObjective" }) do
		local original = TrackerMenu[fname]
		if type(original) == "function" then
			TrackerMenu[fname] = function(...)
				if type(TomTom) == "table" and TomTom.isBridge then return end
				return original(...)
			end
		end
	end

	-- Cada objetivo del submenú "Objetivos"
	if type(TrackerMenu.addShowObjectivesOnMapOption) == "function" then
		local original = TrackerMenu.addShowObjectivesOnMapOption
		TrackerMenu.addShowObjectivesOnMapOption = function(objectiveMenu, quest, objective, ...)
			if type(objectiveMenu) == "table" and type(objective) == "table" then
				for _, opt in ipairs(OPTIONS) do
					table.insert(objectiveMenu, {
						text = opt.label,
						notCheckable = true,
						func = function()
							local ok, spawn, zone, name = pcall(DistanceUtils.GetNearestObjective, objective.spawnList)
							if ok and spawn then
								GoTo(name, zone, spawn[1], spawn[2], opt.exclusive)
							else
								Print(L.OBJECTIVE_NO_POINT)
							end
						end,
					})
				end
			end
			return original(objectiveMenu, quest, objective, ...)
		end
	end
end

---------------------------------------------------------------------------
-- Marcadores en el mapa del mundo
---------------------------------------------------------------------------

local OpenStopMenu -- se define más abajo, junto al resto de menús

BridgePinMixin = CreateFromMixins(MapCanvasPinMixin)

function BridgePinMixin:OnLoad()
	self.isBridgePin = true
	-- Número blanco con contorno negro: se lee sobre el verde y sobre cualquier fondo
	self.Label:SetFont(STANDARD_TEXT_FONT, 10, "OUTLINE")
	-- El marco (28x28) está centrado en la punta; el dibujo sube por encima.
	-- Solo responde la cabeza del pin (5 a 21 puntos por encima de la punta): la punta
	-- deja libre el icono que haya debajo (p. ej. el "!" de Questie) para su tooltip.
	self:SetHitRectInsets(6, 6, -7, 19)
	self.Label:SetTextColor(1, 1, 1)
	self.Label:SetShadowOffset(1, -1)
	self.Label:SetShadowColor(0, 0, 0, 1)
	self:UpdatePassThrough()
end

-- Con Alt, el marcador recibe los dos botones: Alt+clic quita, Alt+arrastrar mueve,
-- Alt+clic derecho abre el menú. Sin Alt, el clic izquierdo lo elige como destino (modo
-- TomTom) y el derecho lo atraviesa: el mapa y Leatrix (ir atrás…) funcionan igual. En
-- modo ruta, los dos lo atraviesan (el clic en el mapa añade o quita paradas).
function BridgePinMixin:UpdatePassThrough()
	if not self.SetPassThroughButtons then return end
	if MapKey.Down() or self.pressing then
		pcall(self.SetPassThroughButtons, self) -- recibe los dos botones
	elseif routeMode then
		pcall(self.SetPassThroughButtons, self, "LeftButton", "RightButton")
	else
		pcall(self.SetPassThroughButtons, self, "RightButton")
	end
end

-- Tamaño del marcador: igual en pantalla al hacer zoom, pero proporcional al tamaño
-- del mapa. En el mapa del mundo mide ~22 px; en mapas más pequeños, menos.
local REFERENCE_WIDTH = 600
function BridgePinMixin:ApplyCurrentScale()
	local map = self:GetMap()
	if not map then return end
	local canvasScale = (map.GetCanvasScale and map:GetCanvasScale()) or 1
	if not canvasScale or canvasScale <= 0 then canvasScale = 1 end
	local view = map.ScrollContainer or map
	local width = view:GetWidth() or REFERENCE_WIDTH
	local factor = math.min(1, math.max(0.4, width / REFERENCE_WIDTH))
	-- El marcador cuelga de su capa (AcquireBridgePin), no del lienzo que hace zoom: su
	-- escala se mide contra la de la vista del mapa, sea cual sea su padre
	local parent = self:GetParent()
	local parentScale = parent and parent:GetEffectiveScale() or 0
	if parentScale > 0 and parent ~= map:GetCanvas() then
		self:SetScale(factor * (DB and DB.pinScale or 1) * view:GetEffectiveScale() / parentScale)
	else
		self:SetScale(factor * (DB and DB.pinScale or 1) / canvasScale)
	end
	self:ApplyCurrentPosition()
	self:ApplyFrameLevel()
end

-- Sobre su punto del lienzo, aunque no cuelgue de él. La posición del juego
-- (MapCanvasPinMixin:SetPosition) no sirve: vuelve a colgar el marcador del lienzo.
function BridgePinMixin:SetPosition(x, y)
	self.normalizedX, self.normalizedY = x, y
	self:ApplyCurrentPosition()
end

function BridgePinMixin:GetPosition()
	return self.normalizedX, self.normalizedY
end

-- Punto del mapa bajo el ratón, con la misma cuenta que ApplyCurrentPosition (el tamaño
-- real del lienzo). GetNormalizedCursorPosition usa el zoom que el juego cree que tiene
-- el mapa: OpenMap escala el lienzo por su cuenta y la parada caía desplazada.
function BridgePinMixin.CursorOnMap(map)
	local canvas = map and map.GetCanvas and map:GetCanvas()
	local left, top = canvas and canvas:GetLeft(), canvas and canvas:GetTop()
	local w, h = canvas and canvas:GetWidth(), canvas and canvas:GetHeight()
	local s = canvas and canvas:GetEffectiveScale()
	if not (left and top and w and h and s and w > 0 and h > 0 and s > 0) then
		if map and map.GetNormalizedCursorPosition then return map:GetNormalizedCursorPosition() end
		return
	end
	local cx, cy = GetCursorPosition()
	return (cx / s - left) / w, (top - cy / s) / h
end

function BridgePinMixin:ApplyCurrentPosition()
	local map = self:GetMap()
	local canvas = map and map.GetCanvas and map:GetCanvas()
	local x, y = self.normalizedX, self.normalizedY
	if not (canvas and x and y) then return end
	local own = self:GetEffectiveScale()
	if not own or own <= 0 then return end
	local k = canvas:GetEffectiveScale() / own -- de puntos del lienzo a puntos del marcador
	self:ClearAllPoints()
	self:SetPoint("CENTER", canvas, "TOPLEFT", x * canvas:GetWidth() * k, -y * canvas:GetHeight() * k)
end

-- Por encima del resto de iconos del mapa
function BridgePinMixin:ApplyFrameLevel()
	local parent = self:GetParent()
	local base = parent and parent:GetFrameLevel() or 0
	-- Por encima de cualquier otra capa del mapa (algunas cubren el mapa entero)
	self:SetFrameLevel(math.min(math.max(base + 1500, 9000) + (self.index or 0), 9990))
end

function BridgePinMixin:OnAcquired(stop, index, x, y)
	self.stop = stop
	self.index = index
	ApplyLook(self.Icon, self.Label, stop, index, stop == destination) -- el destino, resaltado
	self:SetPosition(x, y)
	self:ApplyCurrentScale()
	self:ApplyFrameLevel()
	self:UpdatePassThrough()
end

function BridgePinMixin:OnReleased()
	self:StopTooltipTicker()
	self:SetHighlighted(false)
	self.pressing, self.dragging, self.clicking = nil, nil, nil
	self:SetScript("OnUpdate", nil)
	if MapCanvasPinMixin.OnReleased then MapCanvasPinMixin.OnReleased(self) end
end

function BridgePinMixin:OnMouseDown(button)
	if button == "LeftButton" and not MapKey.Down() then
		self.clicking = true -- clic sin Alt: elegirlo como destino (al soltar)
		return
	end
	if button ~= "LeftButton" or not MapKey.Down() then return end
	self.pressing = true
	self.dragging = false
	self.startX, self.startY = GetCursorPosition()
	self:SetScript("OnUpdate", self.OnDragUpdate)
end

function BridgePinMixin:OnDragUpdate()
	local cx, cy = GetCursorPosition()
	if not self.dragging then
		local scale = UIParent:GetEffectiveScale()
		if math.abs(cx - self.startX) + math.abs(cy - self.startY) < 6 * scale then return end
		self.dragging = true
		self:StopTooltipTicker()
		GameTooltip:Hide()
		self:SetAlpha(0.7)
	end
	local nx, ny = BridgePinMixin.CursorOnMap(self:GetMap())
	if nx then
		self.dragX = math.min(math.max(nx, 0), 1)
		self.dragY = math.min(math.max(ny, 0), 1)
		self:SetPosition(self.dragX, self.dragY)
	end
end

function BridgePinMixin:OnMouseUp(button)
	if button == "RightButton" then
		if self.index and not self.pressing then
			GameTooltip:Hide()
			OpenStopMenu(self)
		end
		return
	end
	if button == "LeftButton" and self.clicking then
		self.clicking = nil
		if self.stop and not routeMode then
			GameTooltip:Hide()
			ToggleDestination(self.stop)
		end
		return
	end
	if button ~= "LeftButton" or not self.pressing then return end
	self:SetScript("OnUpdate", nil)
	self:SetAlpha(1)
	local wasDragging, index = self.dragging, self.index
	self.pressing, self.dragging = nil, nil
	if wasDragging and self.dragX then
		MoveStop(index, self:GetMap():GetMapID(), self.dragX, self.dragY)
	else
		RemoveStop(index)
	end
end

-- Unidades: "yd" (imperial) o "m" (métrico). Por defecto, métrico salvo en el cliente en inglés de EE. UU.
local function Units()
	if DB and DB.units then return DB.units end
	return GetLocale() == "enUS" and "yd" or "m"
end

-- El juego mide en yardas; si se usan metros, se convierte (1 yd = 0,9144 m)
local function FormatDistance(yards)
	if Units() == "m" then
		local m = yards * 0.9144
		if m >= 1000 then return string.format("%.1f km", m / 1000) end
		return string.format("%d m", math.floor(m + 0.5))
	end
	if yards >= 1000 then return string.format("%.1fk yd", yards / 1000) end
	return string.format("%d yd", math.floor(yards + 0.5))
end

-- Distancia en yardas desde el jugador (nil si no se puede saber: otro continente, mazmorra...)
local function DistanceTo(stop)
	if not (stop.cont and stop.wx and UnitPosition) then return end
	-- UnitPosition da las coordenadas de mundo en el mismo orden que C_Map (x, y) y el continente
	local px, py, _, instance = UnitPosition("player")
	if not px or instance ~= stop.cont then return end
	local dx, dy = px - stop.wx, py - stop.wy
	return math.sqrt(dx * dx + dy * dy)
end

function BridgePinMixin:FillTooltip()
	local stop = self.stop
	if not stop then return end
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	GameTooltip:SetText(stop.name or "?", 1, 0.82, 0)
	if stop.desc then GameTooltip:AddLine(stop.desc, 0.9, 0.9, 0.9, true) end
	if stop.reached then GameTooltip:AddLine(L.REACHED_TIP, 0.6, 0.6, 0.6) end
	local d = DistanceTo(stop)
	if d then
		GameTooltip:AddLine(FormatDistance(d), 1, 1, 1)
	else
		GameTooltip:AddLine(L.UNKNOWN_DISTANCE, 1, 1, 1)
	end
	GameTooltip:AddLine(string.format("%s (%.2f, %.2f)", stop.zone or "?", (stop.x or 0) * 100, (stop.y or 0) * 100), 0.7, 0.7, 0.7)
	if not routeMode then
		GameTooltip:AddLine(stop == destination and L.PIN_TIP_UNGUIDE or L.PIN_TIP_GUIDE, 0.6, 0.8, 1)
	end
	GameTooltip:Show()
end

function BridgePinMixin:StopTooltipTicker()
	if self.tooltipTicker then
		self.tooltipTicker:Cancel()
		self.tooltipTicker = nil
	end
end

function BridgePinMixin:SetHighlighted(on)
	ApplyLook(self.Icon, self.Label, self.stop, self.index, on or (self.stop ~= nil and self.stop == destination))
end

function BridgePinMixin:OnMouseEnter()
	if not self.stop then return end
	self:SetHighlighted(true)
	if MapScoutLink.Highlight then MapScoutLink.Highlight(self.stop) end
	if self.dragging then return end
	self:FillTooltip()
	-- La distancia se actualiza mientras el ratón esté encima
	self:StopTooltipTicker()
	self.tooltipTicker = C_Timer.NewTicker(0.2, function()
		if self.dragging or not self:IsMouseOver(7, 19, 6, -6) or GameTooltip:GetOwner() ~= self then
			self:StopTooltipTicker()
			return
		end
		self:FillTooltip()
	end)
end

function BridgePinMixin:OnMouseLeave()
	if not self.dragging then self:SetHighlighted(false) end
	if MapScoutLink.Clear then MapScoutLink.Clear() end
	self:StopTooltipTicker()
	GameTooltip:Hide()
end

local ProviderMixin = CreateFromMixins(MapCanvasDataProviderMixin)

-- Los marcadores NO se registran como pines del mapa (AcquirePin): AzerothGPS copia
-- a sus ventanas los pines registrados del mapa del mundo. Son marcos propios puestos
-- sobre el lienzo del mapa, que usan las mismas funciones de posición del mapa.
local activePins = {}   -- [mapa] = { marcadores visibles }
local freePins = {}

local function AcquireBridgePin(map)
	-- Los marcadores van en una capa propia junto al lienzo, no dentro de él: el juego
	-- dibuja el lienzo entero de una vez, y lo que otros addons ponen a su lado (los
	-- iconos de OpenMap) quedaba encima de todo lo de dentro, con cualquier nivel o capa
	-- (#236). La capa recorta lo que sale de la vista, como hace el lienzo.
	local canvas = map:GetCanvas()
	local layer = map.BridgePinLayer
	if not layer then
		local view = map.ScrollContainer
		if view then
			layer = CreateFrame("Frame", nil, view)
			layer:SetAllPoints(view)
			if layer.SetClipsChildren then layer:SetClipsChildren(true) end
			layer:SetFrameLevel(8000) -- (los marcadores van de 9000 en adelante: ApplyFrameLevel)
		else
			layer = canvas
		end
		map.BridgePinLayer = layer
	end
	local pin = table.remove(freePins)
	if pin then
		pin:SetParent(layer)
	else
		pin = CreateFrame("Frame", nil, layer, "BridgePinTemplate") -- Pins.xml
		pin:SetScript("OnEnter", pin.OnMouseEnter)
		pin:SetScript("OnLeave", pin.OnMouseLeave)
		pin:SetScript("OnMouseDown", pin.OnMouseDown)
		pin:SetScript("OnMouseUp", pin.OnMouseUp)
	end
	pin.owningMap = map
	pin:Show()
	activePins[map] = activePins[map] or {}
	table.insert(activePins[map], pin)
	return pin
end

local function EachBridgePin(map)
	return ipairs(activePins[map] or {})
end

function ProviderMixin:RemoveAllData()
	local map = self:GetMap()
	for _, pin in EachBridgePin(map) do
		pin:OnReleased()
		pin:Hide()
		pin:ClearAllPoints()
		pin.stop, pin.index = nil, nil
		table.insert(freePins, pin)
	end
	activePins[map] = nil
end

function ProviderMixin:RefreshAllData()
	self:RemoveAllData()
	if not DB or not DB.showPins then return end
	local map = self:GetMap()
	-- Solo en el mapa del mundo: en el de zona (Mayús+M) AzerothGPS ya marca las paradas
	if map ~= WorldMapFrame then return end
	local mapID = map:GetMapID()
	if not mapID then return end
	for i, s in ipairs(Stops()) do
		-- Tu cadáver ya lo marca el juego (lápida en el mapa, flecha en el minimapa)
		if s.cont and s.wx and not s.corpse then
			local _, pos = C_Map.GetMapPosFromWorldPos(s.cont, CreateVector2D(s.wx, s.wy), mapID)
			if pos and pos.x >= 0 and pos.x <= 1 and pos.y >= 0 and pos.y <= 1 then
				AcquireBridgePin(map):OnAcquired(s, i, pos.x, pos.y)
			end
		end
	end
end

---------------------------------------------------------------------------
-- Clics en el mapa y en sus iconos
---------------------------------------------------------------------------

local function WantsStop()
	return MapKey.Down() or routeMode
end

-- ¿Hay una parada nuestra bajo el ratón (o muy cerca)?
local function StopUnderCursor(map, cx, cy)
	for _, pin in EachBridgePin(map) do
		if pin:IsMouseOver(7, 19, 6, -6) and pin.index then return pin.index end
	end
	-- Sin marcadores (p. ej. ocultos con /bridge marcadores): por distancia, unos 10 píxeles
	local mapID = map:GetMapID()
	local canvas = map.GetCanvas and map:GetCanvas()
	if not (mapID and canvas and cx) then return end
	local scale = (map.GetCanvasScale and map:GetCanvasScale()) or 1
	local w, h = canvas:GetWidth() * scale, canvas:GetHeight() * scale
	for i, s in ipairs(Stops()) do
		if s.cont and s.wx then
			local _, pos = C_Map.GetMapPosFromWorldPos(s.cont, CreateVector2D(s.wx, s.wy), mapID)
			if pos then
				local dx, dy = (pos.x - cx) * w, (pos.y - cy) * h
				if dx * dx + dy * dy < 100 then return i end
			end
		end
	end
end

local function CanvasClick(canvas, button)
	if button ~= "LeftButton" or MapKey.GameKeepsClick() or not WantsStop() then
		return false -- Ctrl+clic se deja para el pin de Blizzard
	end
	local x, y = BridgePinMixin.CursorOnMap(canvas)
	local near = StopUnderCursor(canvas, x, y)
	if near then
		RemoveStop(near)
		return true
	end
	local exclusive = MapKey.OnlyThere()
	AddStop(canvas:GetMapID(), x, y, nil, exclusive, true)
	return true -- consumimos el clic para que el mapa no cambie de zona
end

-- ¿El marco 'frame' es 'pin' o está dentro de él?
local function IsInside(frame, pin)
	local f, steps = frame, 0
	while f and steps < 10 do
		if f == pin then return true end
		f = f.GetParent and f:GetParent()
		steps = steps + 1
	end
	return false
end

-- Intenta sacar el nombre de cualquier icono del mapa (Blizzard, Leatrix, Questie...)
local function PinName(pin, clicked)
	if GameTooltip:IsShown() then
		local owner = GameTooltip:GetOwner()
		if owner and (owner == clicked or IsInside(owner, pin)) then
			local t = GameTooltipTextLeft1 and GameTooltipTextLeft1:GetText()
			if t and t ~= "" then return Plain(t) end
		end
	end
	-- También el marco que contiene al pulsado: en Leatrix Maps el clic lo recibe un
	-- marco de dentro del icono, y los datos van en el icono
	local holder = clicked and clicked.GetParent and clicked:GetParent()
	for _, obj in ipairs({ clicked, pin, holder }) do
		if obj then
			for _, f in ipairs({ "name", "title", "label", "description" }) do
				local v = obj[f]
				if type(v) == "string" and v ~= "" then return v end
			end
			-- Leatrix Maps (entradas de mazmorra, etc.): el nombre va en data[4], y su
			-- tooltip es el suyo propio, no GameTooltip
			if obj.isLeaMapsPin and type(obj.data) == "table" and type(obj.data[4]) == "string"
				and obj.data[4] ~= "" then
				return Plain(obj.data[4])
			end
			for _, k in ipairs({ "poiInfo", "areaPoiInfo", "dungeonInfo", "info", "data", "target", "entry" }) do
				local t = obj[k]
				local v = type(t) == "table" and (t.name or t.label)
				if type(v) == "string" and v ~= "" then return Plain(v) end
			end
		end
	end
end

-- El pin del mapa al que pertenece un marco (él mismo o uno de sus padres)
local function OwningPin(frame)
	local f, steps = frame, 0
	while f and steps < 10 do
		if f.owningMap and f.GetPosition and not f.isBridgePin then return f end
		f = f.GetParent and f:GetParent()
		steps = steps + 1
	end
end

-- Clic en un pin o en un marco dentro de un pin. Questie, por ejemplo, pone cada
-- icono como un marco DENTRO del pin del mapa, y es ese marco el que recibe el clic.
-- Nombre del icono que tienes delante: el tooltip visible, si su dueño está bajo el ratón
local function TooltipNameUnderMouse()
	if not GameTooltip:IsShown() then return end
	local owner = GameTooltip:GetOwner()
	if owner and owner.IsMouseOver and owner:IsMouseOver() then
		local t = GameTooltipTextLeft1 and GameTooltipTextLeft1:GetText()
		if t and t ~= "" then return Plain(t) end
	end
end

local function PinMouseUp(frame, button)
	if button ~= "LeftButton" or MapKey.GameKeepsClick() or not WantsStop() then return end
	local pin = OwningPin(frame)
	local map = (pin and pin.owningMap) or WorldMapFrame
	if not (map and map.GetNormalizedCursorPosition and map.GetMapID) then return end
	-- La parada va donde está el ratón (encima del icono). Si el pin tiene una posición
	-- que coincide con el ratón, usamos la del pin para clavarla exacta.
	local cx, cy = BridgePinMixin.CursorOnMap(map)
	if not cx then return end
	-- Si debajo del ratón hay un pin de Bridge, el clic es para quitarlo, no para añadir
	local mine = StopUnderCursor(map, cx, cy)
	if mine then
		RemoveStop(mine)
		return
	end
	local x, y = cx, cy
	if pin and pin.GetPosition then
		local px, py = pin:GetPosition()
		if px and py and math.abs(px - cx) < 0.02 and math.abs(py - cy) < 0.02 then x, y = px, py end
	end
	local name = TooltipNameUnderMouse() or PinName(pin or frame, frame)
	if DB and DB.debug then
		Print(L.DEBUG_ICON_CLICK:format(tostring(name), x * 100, y * 100))
	end
	local exclusive = MapKey.OnlyThere()
	AddStop(map:GetMapID(), x, y, name, exclusive, true)
end

local hookedFrames = setmetatable({}, { __mode = "k" })
-- Solo se escuchan marcos que YA responden a clics. Ponerle un script de ratón a un
-- marco hace que el juego lo active para el ratón: un marco invisible que cubre todo
-- el mapa empezaba a tapar los iconos (tooltips de Questie incluidos).
local function RespondsToClicks(f)
	if f.IsMouseClickEnabled then
		local ok, on = pcall(f.IsMouseClickEnabled, f)
		if ok then return on end
	end
	if f.IsMouseEnabled then
		local ok, on = pcall(f.IsMouseEnabled, f)
		if ok then return on end
	end
	return false
end

-- wrapClick: quitarle el clic al botón cuando es para Bridge (iconos de addons que
-- van sueltos sobre el mapa, como las entradas de mazmorra de Leatrix Maps)
local function HookFrame(f, wrapClick)
	if f and not hookedFrames[f] and not f.isBridgePin and f.HookScript and RespondsToClicks(f) then
		hookedFrames[f] = true
		-- Icono de Questie: su clic va después y Mayús+clic oculta la misión (o quita
		-- el icono manual). Con la tecla del mapa, el clic es solo de Bridge.
		-- Iconos sueltos de otros addons (wrapClick), igual, y también su PostClick y su
		-- OnMouseUp: Leatrix Maps cambia ahí al mapa de la mazmorra.
		local questie = f.GlowUpdate and f.glowTexture and f.overlayTexture
		if (questie or wrapClick) and f.GetScript and not (f.IsProtected and f:IsProtected()) then
			-- (OnMouseDown también: en los iconos de OpenMap empieza a arrastrar el mapa, y
			-- sin su OnMouseUp el mapa se quedaba pegado al ratón)
			local scripts = wrapClick and { "OnClick", "PostClick", "OnMouseDown", "OnMouseUp" } or { "OnClick" }
			for _, script in ipairs(scripts) do
				local orig = f:GetScript(script)
				if orig then
					f:SetScript(script, function(self, button, ...)
						if button == "LeftButton" and not self.miniMapIcon and not MapKey.GameKeepsClick()
							and WantsStop() then
							return
						end
						return orig(self, button, ...)
					end)
				end
			end
		end
		-- Después de envolver: SetScript borraría este gancho
		pcall(f.HookScript, f, "OnMouseUp", PinMouseUp)
	end
end

-- Todos los pines activos del mapa. Se recorren las listas de pines directamente
-- (map.pinPools), porque EnumerateAllPins puede no existir en esta versión del juego.
local function ForEachMapPin(map, fn)
	if type(map.pinPools) == "table" then
		for _, pool in pairs(map.pinPools) do
			if pool and pool.EnumerateActive then
				for pin in pool:EnumerateActive() do fn(pin) end
			end
		end
	elseif map.EnumerateAllPins then
		for pin in map:EnumerateAllPins() do fn(pin) end
	end
end

local function HookPins(map)
	ForEachMapPin(map, function(pin)
		if not pin.isBridgePin then
			HookFrame(pin)
			-- Los marcos de dentro (iconos de Questie y otros addons que usan HereBeDragons)
			if pin.icon then HookFrame(pin.icon) end
			if pin.GetChildren then
				for _, child in ipairs({ pin:GetChildren() }) do HookFrame(child) end
			end
		end
	end)
	-- Iconos de otros addons sueltos sobre el mapa, sin ser pines: las entradas de
	-- mazmorra de Leatrix Maps (en Forever el juego no pone las suyas), las de EasyFind,
	-- los marcadores de ForeverDungeonJournal. Directamente en el mapa o en una capa
	local canvas = map.GetCanvas and map:GetCanvas()
	if canvas and canvas.GetChildren then
		-- Los iconos de Leatrix Maps van en una capa de pantalla más alta que la del mapa
		-- (HIGH): tapaban nuestros pines y asomaban por encima de lo que se abre sobre el
		-- mapa. Se bajan a la capa del mapa, justo debajo de los pines de Bridge
		-- (ApplyFrameLevel). Solo la capa; su aspecto y su clic siguen igual.
		local strata = canvas:GetFrameStrata()
		local below = math.max(canvas:GetFrameLevel() + 1500, 9000) - 2 -- (su zona de clic va +1)
		for _, layer in ipairs({ canvas:GetChildren() }) do
			if layer.isLeaMapsPin and (layer:GetFrameStrata() ~= strata or layer:GetFrameLevel() ~= below) then
				pcall(layer.SetFrameStrata, layer, strata)
				pcall(layer.SetFrameLevel, layer, below)
			end
			if not layer.owningMap and not layer.isBridgePin then
				HookFrame(layer, true) -- un icono suelto
				if layer.GetChildren then
					for _, child in ipairs({ layer:GetChildren() }) do HookFrame(child, true) end
				end
			end
		end
	end
end

local function AttachToMap(map)
	if not map or map.BridgeAttached then return end
	map.BridgeAttached = true

	if map.AddCanvasClickHandler then
		map:AddCanvasClickHandler(CanvasClick, 100)
	elseif map.ScrollContainer then
		map.ScrollContainer:HookScript("OnMouseUp", function(_, button) CanvasClick(map, button) end)
	end

	-- Con la tecla del mapa, el clic en un icono del juego es solo de Bridge: el icono
	-- no hace lo suyo (la entrada de mazmorra abría el diario y cerraba el mapa antes
	-- de poner la parada). La parada la sigue poniendo PinMouseUp, que va después.
	if map.AddGlobalPinMouseActionHandler then
		map:AddGlobalPinMouseActionHandler(function(_, _, button)
			return button == "LeftButton" and not MapKey.GameKeepsClick() and WantsStop()
		end, 100)
	end

	local provider = CreateFromMixins(ProviderMixin)
	map:AddDataProvider(provider)
	providers[provider] = true

	-- Al abrir el mapa, los iconos ya están puestos: los enganchamos
	map:HookScript("OnShow", function() C_Timer.After(0.2, function() HookPins(map) end) end)
	-- Al cambiar de mapa, los addons ponen sus iconos sueltos (sin AcquirePin)
	if map.OnMapChanged then
		hooksecurefunc(map, "OnMapChanged", function() C_Timer.After(0.3, function() HookPins(map) end) end)
	end

	if map.OnCanvasScaleChanged then
		hooksecurefunc(map, "OnCanvasScaleChanged", function()
			for _, pin in EachBridgePin(map) do pin:ApplyCurrentScale() end
		end)
	end
	if map.OnCanvasSizeChanged then
		hooksecurefunc(map, "OnCanvasSizeChanged", function()
			for _, pin in EachBridgePin(map) do pin:ApplyCurrentPosition() end
		end)
	end

	local pending = false
	hooksecurefunc(map, "AcquirePin", function()
		if pending then return end
		pending = true
		C_Timer.After(0, function() pending = false; HookPins(map) end)
	end)
	HookPins(map)

	-- Iconos de otros addons fuera del canvas del mapa: OpenMap pone los suyos (vuelos,
	-- mazmorras...) en una capa propia por encima, y HookPins no los ve. Con la tecla del
	-- mapa pulsada, se engancha el icono que hay bajo el ratón antes de hacer clic. (Hijo
	-- del mapa: solo se ejecuta con el mapa abierto.)
	local sc = map.ScrollContainer
	if sc then
		local watcher, wait = CreateFrame("Frame", nil, map), 0
		watcher:SetScript("OnUpdate", function(_, elapsed)
			wait = wait - elapsed
			if wait > 0 or not WantsStop() then return end
			wait = 0.1
			local foci = GetMouseFoci and GetMouseFoci()
			local f = (foci and foci[1]) or (GetMouseFocus and GetMouseFocus())
			if not f or f == sc or f == sc.Child or hookedFrames[f] then return end
			if map.GetCanvas and f == map:GetCanvas() then return end
			-- Solo lo que está sobre el mapa
			local p, onMap = f, false
			for _ = 1, 8 do
				p = p.GetParent and p:GetParent()
				if not p then break end
				if p == sc then onMap = true break end
			end
			if not onMap then return end
			-- Los pines del juego ya los frena AddGlobalPinMouseActionHandler
			if OwningPin(f) then HookFrame(f) else HookFrame(f, true) end
		end)
	end
end

---------------------------------------------------------------------------
-- Botón en el mapa
---------------------------------------------------------------------------

-- Menú desplegable genérico. items: { text=, func=, title=true, disabled=, sub={...} }
-- Usa el sistema de menús moderno si existe; si no, el clásico (UIDropDownMenu).
local dropdown
local openMenu, menuClosedAt = nil, 0

-- ¿Está abierto el menú (o se acaba de cerrar por este mismo clic)?
local function MenuIsOpen()
	if openMenu and openMenu:IsShown() then return true end
	return GetTime() - menuClosedAt < 0.3
end

local function CloseMenu()
	if openMenu and openMenu:IsShown() then
		if openMenu.Close then pcall(openMenu.Close, openMenu) else openMenu:Hide() end
	end
	if CloseDropDownMenus then CloseDropDownMenus() end
end

local function TrackMenu(menu)
	openMenu = menu
	if menu and not menu.bridgeTracked and menu.HookScript then
		menu.bridgeTracked = true
		menu:HookScript("OnHide", function() menuClosedAt = GetTime() end)
	end
end

-- anchor: función que coloca el menú (por defecto, bajo el botón y alineado a la derecha)
-- onTop: true si se abre desde una ventana de Bridge (Gestionar rutas), que está en la capa
-- más alta, o desde el mapa, donde otros addons suben sus iconos por encima de la capa del
-- mapa: el menú (y sus submenús) quedaría debajo. Se sube a la capa de los tooltips cada vez
-- que el juego monta un nivel del menú.
-- Además, el juego abre el menú unos niveles por encima de su botón, y los botones del mapa
-- están casi en el tope (9995): el menú y sus opciones quedaban todos en 10000, el máximo, y
-- el fondo se pintaba encima del texto (menú apagado). Se baja a un nivel normal dentro de la
-- capa de los tooltips, cada marco un nivel por encima de su padre.
local RaiseMenuOf
do
	local function Relevel(f, level)
		f:SetFrameLevel(level)
		for _, child in ipairs({ f:GetChildren() }) do Relevel(child, level + 1) end
	end
	RaiseMenuOf = function(frame, level)
		local top = frame
		while top:GetParent() and top:GetParent() ~= UIParent do top = top:GetParent() end
		if top.SetFrameStrata then top:SetFrameStrata("TOOLTIP") end
		if not top.SetFrameLevel then return end
		if level then
			Relevel(top, level)
		elseif top:GetFrameLevel() >= 9000 then
			Relevel(top, 2000) -- (un submenú: por encima del menú, que va en 1000)
		end
	end
end

local function ShowMenu(owner, items, anchor, onTop)
	if MenuUtil and MenuUtil.CreateContextMenu then
		local menu = MenuUtil.CreateContextMenu(owner, function(_, root)
			local function build(desc, list)
				for _, it in ipairs(list) do
					local e
					if it.separator then
						if desc.CreateDivider then desc:CreateDivider() end
					elseif it.title then
						e = desc:CreateTitle(it.text)
					elseif it.check then
						e = desc:CreateCheckbox(it.text, it.checked, it.toggle)
					elseif it.radio then
						-- Una opción de varias: al elegirla se cierra el menú
						e = desc:CreateRadio(it.text, it.checked, function()
							it.toggle()
							return MenuResponse and MenuResponse.Close
						end)
					else
						-- En los submenús, el menú moderno pega el texto al borde: le damos margen
						e = desc:CreateButton((desc ~= root and "  " or "") .. it.text, it.func)
						if it.sub then build(e, it.sub) end
						if it.disabled and e.SetEnabled then e:SetEnabled(false) end
					end
					-- (en cualquier elemento: un submenú solo de casillas, como Ajustes, también sube)
					if onTop and e and e.AddInitializer then e:AddInitializer(function(frame) RaiseMenuOf(frame) end) end
				end
			end
			build(root, items)
		end)
		-- El menú moderno se abre junto al ratón; lo ponemos siempre bajo el botón
		if menu and menu.ClearAllPoints then
			menu:ClearAllPoints()
			if anchor then anchor(menu) else menu:SetPoint("TOPRIGHT", owner, "BOTTOMRIGHT", 0, -2) end
		end
		if onTop and menu and menu.SetFrameStrata then RaiseMenuOf(menu, 1000) end
		TrackMenu(menu)
		return
	end
	if not (UIDropDownMenu_Initialize and ToggleDropDownMenu) then return end
	dropdown = dropdown or CreateFrame("Frame", "BridgeDropDown", UIParent, "UIDropDownMenuTemplate")
	UIDropDownMenu_Initialize(dropdown, function(_, level, menuList)
		for _, it in ipairs(menuList or items) do
			if it.separator then
				if UIDropDownMenu_AddSeparator then UIDropDownMenu_AddSeparator(level) end
			else
				local info = UIDropDownMenu_CreateInfo()
				info.text = it.text
				info.notCheckable = true
				if it.title then
					info.isTitle = true
				elseif it.check then
					info.notCheckable = false
					info.isNotRadio = true
					info.keepShownOnClick = true
					info.checked = it.checked()
					info.func = function() it.toggle() end
				elseif it.radio then
					info.notCheckable = false
					info.checked = it.checked()
					info.func = function() it.toggle() end
				else
					info.func = it.func
					info.disabled = it.disabled
					if it.sub then info.hasArrow = true; info.menuList = it.sub end
				end
				UIDropDownMenu_AddButton(info, level)
			end
		end
	end, "MENU")
	-- Siempre bajo el botón, alineado por la derecha
	ToggleDropDownMenu(1, nil, dropdown, owner, owner:GetWidth() - 160, 0)
	if onTop then
		for level = 1, (UIDROPDOWNMENU_MAXLEVELS or 3) do
			local list = _G["DropDownList" .. level]
			if list then list:SetFrameStrata("TOOLTIP") end
		end
	end
	TrackMenu(DropDownList1)
end

OpenStopMenu = function(pin)
	local s = pin.stop
	if not (pin.index and s) then return end
	ShowMenu(pin, {
		{ text = s.name, title = true },
		{ text = L.MENU_RENAME, func = function()
			AskName(s.name, function(newName, newDesc)
				-- Por si la lista cambió mientras escribías
				for i, st in ipairs(Stops()) do
					if st == s then RenameStop(i, newName, newDesc, true) return end
				end
			end, s.desc)
		end },
		{ text = L.MENU_SHARE, sub = ShareChannels(s, ShareStop) },
		{ text = L.MENU_REMOVE, func = function()
			for i, st in ipairs(Stops()) do
				if st == s then RemoveStop(i) return end
			end
		end },
	}, function(menu) menu:SetPoint("TOPLEFT", pin, "TOPRIGHT", 2, 0) end, true)
end

---------------------------------------------------------------------------
-- Ventana "Gestionar rutas": a la izquierda las rutas, a la derecha los waypoints de
-- la ruta elegida (filtro, ir a uno en el mapa, editar, quitar, reordenar con ▲▼ o
-- arrastrando, importar). Lo que se hace aquí actúa sobre la ruta elegida.
---------------------------------------------------------------------------

local ROW_HEIGHT = 44 -- hasta tres líneas: nombre, descripción, y zona con coordenadas

-- Cambia una parada de posición y rehace la ruta de AzerothGPS en el orden nuevo
local function MoveStopTo(from, to, route)
	local stops = StopsOf(route)
	local n = #stops
	if not stops[from] or to < 1 or to > n or to == from then return end
	local s = table.remove(stops, from)
	table.insert(stops, to, s)
	local active = IsChosenRoute(route)
	if active then RebuildRoute() end
	RefreshPins()
	if active then Fire("STOPS_REORDERED") end
	return true
end

local function IndexOf(stop, route)
	for i, st in ipairs(StopsOf(route)) do
		if st == stop then return i end
	end
end

-- /cway (como en TomTom): la parada más cercana pasa a ser la siguiente
-- (detrás de tu cadáver, si lo hay: eso va siempre primero)
local function CwayCommand()
	local best, bestD
	for i, st in ipairs(Stops()) do
		if not st.corpse and not st.reached then
			local d = DistanceTo(st)
			if d and (not bestD or d < bestD) then best, bestD = i, d end
		end
	end
	if not best then
		Print(L.CWAY_NONE)
		return
	end
	local stop = Stops()[best]
	local target = NextWaypointIndex() or best
	MoveStopTo(best, target)
	Print(L.CWAY_DONE:format(stop.name or "?", FormatDistance(bestD)))
end

local function RegisterCwayCommand()
	if SlashExists("/cway") then return end
	SLASH_BRIDGECWAY1 = "/cway"
	SlashCmdList.BRIDGECWAY = CwayCommand
	if hash_SlashCmdList then hash_SlashCmdList["/CWAY"] = nil end
end

-- El pin de una parada parpadea un momento para encontrarlo en el mapa
local function FlashStop(stop)
	for _, pin in EachBridgePin(WorldMapFrame) do
		if pin.stop == stop then
			local n = 0
			C_Timer.NewTicker(0.15, function(ticker)
				n = n + 1
				pin:SetHighlighted(n % 2 == 1)
				if n >= 8 then ticker:Cancel(); pin:SetHighlighted(false) end
			end, 8)
			return
		end
	end
end

-- Lleva el mapa del mundo hasta una parada y la centra
local function NavigateToStop(stop)
	if not (stop and stop.mapID) then return end
	if not WorldMapFrame:IsShown() then
		if OpenWorldMap then OpenWorldMap(stop.mapID) elseif ToggleWorldMap then ToggleWorldMap() end
	end
	WorldMapFrame:SetMapID(stop.mapID)
	C_Timer.After(0.05, function()
		if WorldMapFrame.ResetZoom then WorldMapFrame:ResetZoom() end
		if WorldMapFrame.PanAndZoomTo then WorldMapFrame:PanAndZoomTo(stop.x, stop.y) end
		C_Timer.After(0.35, function() FlashStop(stop) end)
	end)
end

local function SetButtonEnabled(b, enabled)
	b:SetEnabled(enabled)
	local tex = b:GetNormalTexture()
	if tex then tex:SetDesaturated(not enabled) end
	b:SetAlpha(enabled and 1 or 0.35)
end

local function IconButton(parent, texture, tip, onClick)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(16, 16)
	b:SetNormalTexture(texture)
	b:SetHighlightTexture(texture, "ADD")
	b:SetScript("OnClick", onClick)
	b:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText(tip)
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	return b
end

local function CreateManagerRow(f, slot)
	local row = CreateFrame("Button", nil, f.Content)
	row:SetHeight(ROW_HEIGHT)
	row:SetPoint("TOPLEFT", f.Content, "TOPLEFT", 0, -(slot - 1) * ROW_HEIGHT)
	row:SetPoint("RIGHT", f.Content, "RIGHT", 0, 0)
	row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	row:RegisterForDrag("LeftButton")

	local hl = row:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetColorTexture(1, 1, 1, 0.08)

	-- Coincide con la búsqueda: fondo dorado (y el nombre en amarillo)
	row.Match = row:CreateTexture(nil, "BACKGROUND")
	row.Match:SetAllPoints()
	row.Match:SetColorTexture(1, 0.82, 0, 0.16)
	row.Match:Hide()

	-- A la izquierda: el asa (dos rayas), para que se vea que la fila se arrastra
	row.Handle = row:CreateTexture(nil, "ARTWORK")
	row.Handle:SetTexture("Interface\\AddOns\\Bridge\\Media\\drag")
	row.Handle:SetSize(16, 16)
	row.Handle:SetPoint("LEFT", 2, 0)

	-- Modo selección: casilla en el sitio del asa
	row.Check = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
	row.Check:SetSize(20, 20)
	row.Check:SetPoint("LEFT", -1, 0)
	row.Check:SetScript("OnClick", function(self)
		f:MarkStop(row, self:GetChecked() and true or false)
	end)
	row.Check:Hide()

	-- Número: el mismo que lleva el pin en el mapa (discreto, en gris)
	row.Num = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	row.Num:SetPoint("LEFT", row, "LEFT", 16, 0) -- justo detrás del asa
	row.Num:SetWidth(16)
	row.Num:SetJustifyH("RIGHT")

	-- Al final: renombrar y quitar
	-- Quitar (icono ✕ y menú contextual)
	function row.Remove_()
		local route = f:Route()
		local i = IndexOf(row.stop, route)
		if i then RemoveStop(i, route) end
	end
	row.Remove = IconButton(row, "Interface\\Buttons\\UI-GroupLoot-Pass-Up", L.MENU_REMOVE, row.Remove_)
	row.Remove:SetPoint("RIGHT", -2, 0)
	-- Editar nombre y descripción (icono ✎ y menú contextual)
	function row.Edit()
		local stop, route = row.stop, f:Route()
		AskName(stop.name, function(newName, newDesc)
			local i = IndexOf(stop, route)
			if i then RenameStop(i, newName, newDesc, true, route) end
		end, stop.desc)
	end
	row.Rename = IconButton(row, "Interface\\Buttons\\UI-GuildButton-PublicNote-Up", L.MENU_RENAME, row.Edit)
	row.Rename:SetPoint("RIGHT", row.Remove, "LEFT", -4, 0)

	-- Nombre arriba, con toda la fila hasta los iconos (si no cabe, se corta con "…"); debajo,
	-- la descripción (si la tiene) y después la zona con las coordenadas
	row.Name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	row.Name:SetJustifyH("LEFT")
	row.Name:SetWordWrap(false)

	row.Desc = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	row.Desc:SetPoint("TOPLEFT", row.Name, "BOTTOMLEFT", 0, -2)
	row.Desc:SetPoint("RIGHT", row, "RIGHT", -46, 0)
	row.Desc:SetJustifyH("LEFT")
	row.Desc:SetWordWrap(false)
	row.Desc:SetTextColor(0.75, 0.75, 0.75)

	row.Zone = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	row.Zone:SetJustifyH("LEFT")
	row.Zone:SetWordWrap(false)

	-- Con descripción, tres líneas; sin ella, dos, centradas en la fila
	function row:Layout(hasDesc)
		self.Name:ClearAllPoints()
		self.Zone:ClearAllPoints()
		-- El número crece con las rutas largas (100, 1000…): el nombre se aparta lo justo
		self.Name:SetPoint("TOPLEFT", self, "TOPLEFT", 24 + (self.numWidth or 16), hasDesc and -5 or -10)
		self.Name:SetPoint("RIGHT", self, "RIGHT", -46, 0)
		self.Zone:SetPoint("TOPLEFT", hasDesc and self.Desc or self.Name, "BOTTOMLEFT", 0, -2)
		self.Zone:SetPoint("RIGHT", self, "RIGHT", -46, 0)
		self.Desc:SetShown(hasDesc)
	end
	row:Layout(false)

	-- Clic: ir a la parada en el mapa. Clic derecho: menú (mover a otra ruta)
	row:SetScript("OnClick", function(self, mouseButton)
		if self.wasDragged then self.wasDragged = false return end
		-- Modo selección: clic en la fila = clic en su casilla
		if f.selecting then
			if self.Check:IsShown() then f:MarkStop(self, not self.Check:GetChecked()) end
			return
		end
		if mouseButton == "RightButton" then
			-- Menú contextual: editar, "Mover a ▸" y "Copiar a ▸" con las demás rutas y, separado al final, quitar
			local stop, from, targets, copyTargets = self.stop, f:Route(), {}, {}
			for _, route in ipairs(AllRoutes()) do
				if route ~= from then
					table.insert(targets, { text = route.name or "?", func = function()
						MoveStopToRoute(stop, from, route)
					end })
					table.insert(copyTargets, { text = route.name or "?", func = function()
						CopyStopToRoute(stop, route)
					end })
				end
			end
			ShowMenu(self, {
				{ text = L.MENU_RENAME, func = self.Edit },
				{ text = L.MENU_MOVE_TO, sub = targets, disabled = #targets == 0 or stop.corpse },
				{ text = L.MENU_COPY_TO, sub = copyTargets, disabled = #copyTargets == 0 or stop.corpse },
				{ separator = true },
				{ text = L.MENU_REMOVE, func = self.Remove_ },
			}, function(menu) menu:SetPoint("TOPLEFT", self, "BOTTOMLEFT", 40, 4) end, true)
			return
		end
		NavigateToStop(self.stop)
	end)

	-- Arrastrar para reordenar (no mientras se filtra: el orden visible no es el real)
	row:SetScript("OnDragStart", function(self)
		if f.selecting then return end -- en modo selección no se arrastra
		self.wasDragged = true
		f.dragRow = self
		self:SetAlpha(0.5)
		f.DropLine:Show()
		f:SetScript("OnUpdate", f.UpdateDrag)
	end)
	row:SetScript("OnDragStop", function(self)
		f:SetScript("OnUpdate", nil)
		self:SetAlpha(1)
		f.DropLine:Hide()
		f.dragRow = nil
		local dropRoute = f.dropRoute
		f.dropRoute = nil
		for _, r in ipairs(f.routeRows) do r.DropTarget:Hide() end
		if dropRoute then
			f.dropIndex = nil
			-- Con Mayús pulsada al soltar, se copia (la original se queda)
			if IsShiftKeyDown() then
				CopyStopToRoute(self.stop, dropRoute)
			else
				MoveStopToRoute(self.stop, f:Route(), dropRoute)
			end
			return
		end
		local from, target = self.index, f.dropIndex
		f.dropIndex = nil
		if from and target then
			local to = target > from and target - 1 or target
			if to ~= from then MoveStopTo(from, to, f:Route()) end
		end
	end)
	-- Con la lista de MapScout abierta, su resultado de esta parada se resalta
	row:HookScript("OnEnter", function(self)
		if self.stop and MapScoutLink.Highlight then MapScoutLink.Highlight(self.stop) end
	end)
	row:HookScript("OnLeave", function()
		if MapScoutLink.Clear then MapScoutLink.Clear() end
	end)
	return row
end

-- Fila de la lista de rutas (columna izquierda): la flecha si es la ruta elegida en el
-- mapa, nombre y número de paradas. Clic en el resto de la fila:
-- elegirla para ver sus paradas.
local ROUTE_ROW_HEIGHT = 22
local ROUTE_GAP = 9 -- separación entre la Ruta temporal y las guardadas
local function CreateRouteRow(f)
	local row = CreateFrame("Button", nil, f.RouteContent)
	row:SetHeight(ROUTE_ROW_HEIGHT)
	row:RegisterForClicks("LeftButtonUp")

	row.Selected = row:CreateTexture(nil, "BACKGROUND")
	row.Selected:SetAllPoints()
	row.Selected:SetColorTexture(0.25, 0.45, 0.85, 0.35)
	-- Su nombre coincide con la búsqueda: fondo dorado
	row.Match = row:CreateTexture(nil, "BACKGROUND", nil, 1)
	row.Match:SetAllPoints()
	row.Match:SetColorTexture(1, 0.82, 0, 0.16)
	row.Match:Hide()
	-- Al arrastrar una parada encima: se moverá a esta ruta
	row.DropTarget = row:CreateTexture(nil, "BORDER")
	row.DropTarget:SetAllPoints()
	row.DropTarget:SetColorTexture(0.2, 1, 0.2, 0.3)
	row.DropTarget:Hide()
	local hl = row:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetColorTexture(1, 1, 1, 0.08)

	-- A la izquierda: la flecha de la brújula en la ruta elegida en el mapa
	row.Dot = CreateFrame("Frame", nil, row)
	row.Dot:SetSize(16, 16)
	row.Dot:SetPoint("LEFT", 2, 0)
	row.Dot.Icon = row.Dot:CreateTexture(nil, "ARTWORK")
	row.Dot.Icon:SetAllPoints()
	row.Dot.Icon:SetTexture("Interface\\AddOns\\Bridge\\Media\\arrow")
	function row.Dot:Paint()
		self.Icon:SetShown(row.route ~= nil and row.route == ChosenRoute())
	end
	row.Dot:SetScript("OnEnter", function(self)
		if not self.Icon:IsShown() then return end
		GameTooltip:SetOwner(self, "ANCHOR_NONE")
		GameTooltip:SetPoint("LEFT", self, "RIGHT", 6, 0)
		GameTooltip:SetText(L.SELECTOR_TITLE)
		GameTooltip:Show()
	end)
	row.Dot:SetScript("OnLeave", GameTooltip_Hide)

	-- Modo selección: casilla a la izquierda (no en la Ruta temporal)
	row.Check = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
	row.Check:SetSize(20, 20)
	row.Check:SetPoint("LEFT", -1, 0)
	row.Check:SetScript("OnClick", function(self)
		f:MarkRoute(row, self:GetChecked() and true or false)
	end)
	row.Check:Hide()

	row.Count = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	row.Count:SetPoint("RIGHT", -4, 0)

	row.Name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	row.Name:SetPoint("LEFT", 20, 0)
	row.Name:SetPoint("RIGHT", row.Count, "LEFT", -4, 0)
	row.Name:SetJustifyH("LEFT")
	row.Name:SetWordWrap(false)

	row:SetScript("OnClick", function(self)
		f.selectedRouteId = self.route and self.route.id
		f:Refresh()
	end)
	-- Tooltip con la descripción de la ruta (si tiene)
	row:SetScript("OnEnter", function(self)
		local route = self.route
		if not (route and route.desc) then return end
		GameTooltip:SetOwner(self, "ANCHOR_NONE")
		GameTooltip:SetPoint("TOPLEFT", self, "TOPRIGHT", 8, 0) -- a la altura de la fila
		GameTooltip:SetText(route.name or "?", 1, 0.82, 0)
		GameTooltip:AddLine(route.desc, 0.9, 0.9, 0.9, true)
		GameTooltip:Show()
	end)
	row:SetScript("OnLeave", GameTooltip_Hide)
	return row
end

local function CreateManager()
	-- Marco del juego (como la ventana del personaje): barra de título, retrato redondo y ✕.
	-- Si este cliente no tiene la plantilla, el marco de diálogo de siempre.
	local ok, f = pcall(CreateFrame, "Frame", "BridgeManagerFrame", UIParent, "ButtonFrameTemplate")
	local styled = ok and f and true or false
	if not styled then
		f = CreateFrame("Frame", "BridgeManagerFrame", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
	end
	f:SetSize(720, 440)
	f:SetPoint("CENTER")
	-- La capa de las ventanas normales del juego (y del mapa): la última que abras o pulses
	-- queda delante, como entre las ventanas del juego
	f:SetFrameStrata("MEDIUM")
	f:SetToplevel(true)
	f:SetClampedToScreen(true)
	f.styled = styled
	if styled then
		if ButtonFrameTemplate_HideButtonBar then ButtonFrameTemplate_HideButtonBar(f) end
		if f.Inset then f.Inset:Hide() end -- cada columna lleva su propio panel
		if f.SetTitle then
			f:SetTitle(L.MANAGER_TITLE)
		else
			local titleText = f.TitleText or (f.TitleContainer and f.TitleContainer.TitleText)
			if titleText then titleText:SetText(L.MANAGER_TITLE) end
		end
		-- Retrato: el icono de Bridge
		local icon = "Interface\\AddOns\\Bridge\\Media\\icon"
		if f.SetPortraitToAsset then
			f:SetPortraitToAsset(icon)
		else
			local portrait = f.portrait or (f.PortraitContainer and f.PortraitContainer.portrait)
			if portrait then portrait:SetTexture(icon) end
		end
	else
		if f.SetBackdrop then
			f:SetBackdrop({
				bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
				edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
				tile = true, tileSize = 32, edgeSize = 32,
				insets = { left = 11, right = 12, top = 12, bottom = 11 },
			})
		end
		-- Fondo opaco: con el de diálogo normal se transparentaba el mapa
		local bg = f:CreateTexture(nil, "BACKGROUND", nil, -1)
		bg:SetPoint("TOPLEFT", 11, -12)
		bg:SetPoint("BOTTOMRIGHT", -12, 11)
		bg:SetColorTexture(0.06, 0.06, 0.07, 0.97)
		local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		title:SetPoint("TOP", 0, -18)
		title:SetText(L.MANAGER_TITLE)
		local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
		close:SetPoint("TOPRIGHT", -6, -6)
	end
	f:EnableMouse(true)
	f:SetMovable(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", f.StopMovingOrSizing)
	CloseOnEscape(f) -- Esc la cierra (solo a ella, no el mapa)

	-- Con el marco del juego, cada columna va en un panel hundido (como el del personaje)
	if styled then
		local function Panel()
			local okInset, panel = pcall(CreateFrame, "Frame", nil, f, "InsetFrameTemplate")
			if not okInset or not panel then return end
			panel:SetFrameLevel(f:GetFrameLevel())
			return panel
		end
		local left, right = Panel(), Panel()
		if left then
			left:SetPoint("TOPLEFT", 12, -70)
			left:SetPoint("BOTTOMLEFT", 12, 36)
			left:SetWidth(206)
		end
		if right then
			right:SetPoint("TOPLEFT", 222, -70)
			right:SetPoint("BOTTOMRIGHT", -10, 36)
		end
		f.panels = left and right and true or false
	end

	-- La ruta marcada en la ventana (si ya no existe, la elegida en el mapa)
	function f:Route()
		for _, route in ipairs(AllRoutes()) do
			if route.id == self.selectedRouteId then return route end
		end
		local route = ChosenRoute()
		if route.none then route = EnsureTemporaryRoute() end -- "Ninguna" no es una ruta
		self.selectedRouteId = route.id
		return route
	end

	-- Botones rojos (como los del juego) con un icono dorado de Bridge
	local function RedIconButton(icon, tip, onClick)
		local b = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
		b:SetSize(28, 22)
		b:SetText("")
		local tex = b:CreateTexture(nil, "OVERLAY")
		tex:SetTexture("Interface\\AddOns\\Bridge\\Media\\" .. icon)
		tex:SetSize(16, 16)
		tex:SetPoint("CENTER", 0, 0)
		b.Icon = tex
		b:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:SetText(tip)
			GameTooltip:Show()
		end)
		b:SetScript("OnLeave", GameTooltip_Hide)
		b:SetScript("OnClick", onClick)
		return b
	end

	-- Columna izquierda: las rutas
	-- Arriba a la izquierda: crear una ruta nueva (queda marcada en la ventana); a su lado, el título
	-- Con GatherMate2 cargado, el + abre un menú: ruta nueva o rutas con sus nodos
	local function AskNewRoute(anchor)
		AskName(L.ROUTE_NEW_NAME:format(#AllRoutes()), function(name, desc)
			local route = CreateRoute(name, desc)
			f.selectedRouteId = route.id
			f:Refresh()
		end, nil, { hint = L.ROUTE_NAME_HINT, anchor = anchor })
	end
	local newRoute = RedIconButton("add", L.ROUTE_NEW, function(self)
		if not GatherMateAddon() then
			AskNewRoute(self)
			return
		end
		GameTooltip:Hide()
		ShowMenu(self, {
			{ text = L.ROUTE_NEW, func = function() AskNewRoute(self) end },
			{ text = L.MENU_GATHERMATE, func = function() ShowGatherMate() end },
		}, function(menu) menu:SetPoint("TOPLEFT", self, "BOTTOMLEFT", 0, -2) end, true)
	end)
	newRoute:SetPoint("TOPRIGHT", f, "TOPLEFT", 212, -76) -- a la derecha de la columna
	local routesTitle = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	routesTitle:SetPoint("LEFT", f, "TOPLEFT", 24, -87) -- a la altura del botón
	routesTitle:SetText(L.MANAGER_ROUTES)
	local rsf = CreateFrame("ScrollFrame", "BridgeManagerRouteScroll", f, "UIPanelScrollFrameTemplate")
	rsf:SetPoint("TOPLEFT", 18, -106) -- un poco de aire bajo "Rutas" y el +
	rsf:SetPoint("BOTTOMLEFT", 18, 42)
	rsf:SetWidth(172)
	local rcontent = CreateFrame("Frame", nil, rsf)
	rcontent:SetSize(172, 1)
	rsf:SetScrollChild(rcontent)
	f.RouteContent = rcontent
	f.RouteScrollBar = rsf.ScrollBar or _G["BridgeManagerRouteScrollScrollBar"]
	f.routeRows = {}
	-- Línea entre la Ruta temporal y las rutas guardadas
	f.RouteSeparator = rcontent:CreateTexture(nil, "ARTWORK")
	f.RouteSeparator:SetColorTexture(1, 1, 1, 0.15)
	f.RouteSeparator:SetHeight(1)
	f.RouteSeparator:SetPoint("TOPLEFT", rcontent, "TOPLEFT", 4, -ROUTE_ROW_HEIGHT - ROUTE_GAP / 2)
	f.RouteSeparator:SetPoint("RIGHT", rcontent, "RIGHT", -4, 0)


	local sep = f:CreateTexture(nil, "ARTWORK")
	sep:SetColorTexture(1, 1, 1, 0.08)
	sep:SetWidth(1)
	sep:SetPoint("TOPLEFT", 218, -76)
	sep:SetPoint("BOTTOMLEFT", 218, 42)
	if f.panels then sep:Hide() end

	-- Columna derecha: los waypoints de la ruta elegida
	f.RouteName = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	f.RouteName:SetPoint("TOPLEFT", 230, -79)
	f.RouteName:SetJustifyH("LEFT")
	f.RouteName:SetWordWrap(false)

	-- Junto al nombre: una flechita que abre el menú de la ruta. En las guardadas, editar,
	-- duplicar, compartida, circular y borrar; en la Ruta temporal, duplicar y vaciar.
	f.RouteMenu = CreateFrame("Button", nil, f)
	f.RouteMenu:SetSize(22, 22)
	f.RouteMenu:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up")
	f.RouteMenu:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Down")
	f.RouteMenu:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
	f.RouteMenu:SetPoint("LEFT", f.RouteName, "RIGHT", 4, 0)
	f.RouteMenu:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText(L.ROUTE_MENU)
		GameTooltip:Show()
	end)
	f.RouteMenu:SetScript("OnLeave", GameTooltip_Hide)
	f.RouteMenu:SetScript("OnClick", function(self)
		GameTooltip:Hide()
		-- Otro clic en la flecha lo cierra
		if MenuIsOpen() then CloseMenu() return end
		local route = f:Route()
		local function Duplicate()
			-- La copia queda marcada en la ventana
			local copy = DuplicateRoute(route)
			if copy then
				f.selectedRouteId = copy.id
				f:Refresh()
			end
		end
		local items
		if route.quick then
			items = {
				{ text = L.ROUTE_DUPLICATE, func = Duplicate },
				{ separator = true },
				-- Vaciarla (pregunta antes; tu cadáver se queda)
				{ text = L.MENU_CLEAR_STOPS, disabled = TemporaryStopCount() == 0, func = function()
					ConfirmClearTemporary(self, function() f:Refresh() end)
				end },
			}
		else
			local function ApplyShared(shared)
				if SetRouteShared(route, shared) then
					f.selectedRouteId = route.id -- cambia de id al cambiar de sitio
					Print((shared and L.ROUTE_SHARED_ON or L.ROUTE_SHARED_OFF):format(route.name or "?"))
				end
				f:Refresh()
			end
			items = {
				{ text = L.ROUTE_RENAME, func = function()
					AskName(route.name, function(name, desc)
						RenameRoute(route, name, desc)
						f:Refresh()
					end, route.desc, { hint = L.ROUTE_NAME_HINT, anchor = self })
				end },
				{ text = L.ROUTE_DUPLICATE, func = Duplicate },
				{ separator = true },
				-- Compartida con todos tus personajes. Dejar de compartirla se pregunta antes
				-- (tus otros personajes dejarán de verla)
				{ text = L.ROUTE_SHARED, check = true,
					checked = function() return route.shared == true end,
					toggle = function()
						if not route.shared then ApplyShared(true) return end
						CloseMenu()
						Confirm(L.ROUTE_UNSHARE_CONFIRM:format(route.name or "?"), L.ROUTE_UNSHARE_YES,
							function() ApplyShared(false) end, self)
					end },
				-- Circular: al llegar a la última parada, vuelve a empezar
				{ text = L.ROUTE_CIRCULAR, check = true,
					checked = function() return route.circular == true end,
					toggle = function()
						route.circular = not route.circular or nil
						Print((route.circular and L.ROUTE_CIRCULAR_ON or L.ROUTE_CIRCULAR_OFF):format(route.name or "?"))
						f:Refresh()
					end },
				{ separator = true },
				-- Borrarla (con confirmación; nunca la última)
				{ text = L.ROUTE_DELETE, func = function()
					local n = #route.stops
					local text = n == 0 and L.ROUTE_DELETE_CONFIRM_EMPTY:format(route.name)
						or n == 1 and L.ROUTE_DELETE_CONFIRM_ONE:format(route.name)
						or L.ROUTE_DELETE_CONFIRM:format(route.name, n)
					if route.shared then text = text .. "\n" .. L.ROUTE_DELETE_SHARED end
					Confirm(text, L.ROUTE_DELETE_YES, function()
						if DeleteRoute(route) then
							f.selectedRouteId = nil
							f:Refresh()
						end
					end, self)
				end },
			}
		end
		ShowMenu(self, items, function(menu) menu:SetPoint("TOPLEFT", self, "BOTTOMLEFT", 0, -2) end, true)
	end)

	-- Buscador, arriba y sobre las dos columnas (por ahora filtra los waypoints de la
	-- ruta elegida; buscará también en las rutas)
	local searchOk, search = pcall(CreateFrame, "EditBox", "BridgeManagerSearch", f, "SearchBoxTemplate")
	if not searchOk or not search then search = CreateFrame("EditBox", "BridgeManagerSearch", f, "InputBoxTemplate") end
	search:SetSize(360, 20)
	-- (con el marco del juego, a la derecha del retrato)
	search:SetPoint("TOPLEFT", styled and 70 or 28, styled and -34 or -44)
	search:SetAutoFocus(false)
	search:HookScript("OnTextChanged", function() f:Refresh() end)
	search:HookScript("OnEscapePressed", function(self) self:ClearFocus() end)
	f.Search = search

	-- A la derecha del buscador: cuántas rutas y paradas coinciden
	f.Summary = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	f.Summary:SetPoint("LEFT", search, "RIGHT", 12, 0)


	-- Arriba a la derecha: exportar la ruta (líneas /way) e importar paradas en ella
	f.Export = RedIconButton("export", L.ROUTE_EXPORT_MENU, function()
		local route = f:Route()
		ShowLog(ExportRoute(route), L.ROUTE_EXPORT_TITLE:format(route.name or "?"))
	end)
	f.Export:SetPoint("TOPRIGHT", -24, -73)
	f.Import = RedIconButton("import", L.IMPORT_OPEN, function() ShowImport(f:Route()) end)
	f.Import:SetPoint("RIGHT", f.Export, "LEFT", -4, 0)
	-- Compartir la ruta entera con el grupo, la banda o la hermandad
	f.Share = RedIconButton("share", L.ROUTE_SHARE, function(self)
		GameTooltip:Hide()
		ShowMenu(self, ShareChannels(f:Route(), ShareRoute),
			function(menu) menu:SetPoint("TOPRIGHT", self, "BOTTOMRIGHT", 0, -2) end, true)
	end)
	f.Share:SetPoint("RIGHT", f.Import, "LEFT", -4, 0)

	-- Lista de waypoints
	local sf = CreateFrame("ScrollFrame", "BridgeManagerScroll", f, "UIPanelScrollFrameTemplate")
	sf:SetPoint("TOPLEFT", 226, -102)
	sf:SetPoint("BOTTOMRIGHT", -38, 74)

	local content = CreateFrame("Frame", nil, sf)
	content:SetSize(456, 1)
	sf:SetScrollChild(content)
	f.Content = content
	f.ScrollBar = sf.ScrollBar or _G["BridgeManagerScrollScrollBar"]
	f.rows = {}

	f.Empty = f:CreateFontString(nil, "OVERLAY", "GameFontDisable")
	f.Empty:SetPoint("TOPLEFT", sf, "TOPLEFT", 8, -8)
	f.Empty:SetPoint("RIGHT", sf, "RIGHT", -8, 0)
	f.Empty:SetJustifyH("LEFT")

	f.Hint = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	f.Hint:SetPoint("BOTTOM", 0, 18)

	-- Línea que marca dónde caerá la fila al arrastrar
	f.DropLine = content:CreateTexture(nil, "OVERLAY")
	f.DropLine:SetColorTexture(0.2, 1, 0.2, 0.9)
	f.DropLine:SetHeight(2)
	f.DropLine:Hide()

	function f.UpdateDrag()
		local _, cy = GetCursorPosition()
		cy = cy / content:GetEffectiveScale()
		local slot = math.floor((content:GetTop() - cy) / ROW_HEIGHT + 0.5)
		slot = math.max(0, math.min(slot, #StopsOf(f:Route())))
		f.dropIndex = slot + 1
		f.DropLine:ClearAllPoints()
		f.DropLine:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -slot * ROW_HEIGHT + 1)
		f.DropLine:SetPoint("RIGHT", content, "RIGHT", 0, 0)
		-- ¿Encima de otra ruta de la lista? Entonces se moverá allí (no se reordena)
		local over
		for _, r in ipairs(f.routeRows) do
			local hit = r:IsShown() and r.route ~= f:Route() and r:IsMouseOver()
			r.DropTarget:SetShown(hit)
			-- Verde: se moverá. Azul (con Mayús): se copiará.
			if IsShiftKeyDown() then
				r.DropTarget:SetColorTexture(0.3, 0.6, 1, 0.35)
			else
				r.DropTarget:SetColorTexture(0.2, 1, 0.2, 0.3)
			end
			if hit then over = r.route end
		end
		f.dropRoute = over
		f.DropLine:SetShown(not over)
	end

	-- La barra de desplazamiento solo cuando la lista no cabe
	-- Devuelve si hace falta la barra (para dejarle sitio o no)
	local function FitScroll(bar, scroll, height)
		local needed = height > (scroll:GetHeight() or 0)
		if not bar then return needed end
		bar:SetShown(needed)
		if not needed then scroll:SetVerticalScroll(0) end
		return needed
	end

	-- Búsqueda: en el nombre de las rutas y en las paradas (nombre, descripción y zona)
	local function Matches(text, filter)
		return text and text:lower():find(filter, 1, true) ~= nil
	end
	local function StopMatches(st, filter)
		return Matches(st.name, filter) or Matches(st.desc, filter) or Matches(st.zone, filter)
	end
	local function Count(n, one, many) return (n == 1 and one or many):format(n) end

	---------------------------------------------------------------------------
	-- Modo selección (borrar varias rutas o paradas de golpe)
	---------------------------------------------------------------------------
	f.markedRoutes, f.markedStops = {}, {}

	-- Botón para entrar y salir, arriba a la derecha
	f.SelectButton = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
	f.SelectButton:SetSize(110, 22)
	f.SelectButton:SetPoint("TOPRIGHT", -14, styled and -33 or -43)
	f.SelectButton:SetScript("OnClick", function() f:SetSelecting(not f.selecting) end)

	-- "Marcar todo" / "Desmarcar todo", un enlace de texto en cada columna: en la de rutas,
	-- entre "Rutas" y el +; en la de paradas, tras la flecha del menú de la ruta
	f.AllRoutes = CreateFrame("Button", nil, f)
	f.AllRoutes:SetPoint("RIGHT", f, "TOPLEFT", 184, -87)
	f.AllStops = CreateFrame("Button", nil, f)
	f.AllStops:SetPoint("LEFT", f.RouteMenu, "RIGHT", 8, 0)
	for _, link in ipairs({ f.AllRoutes, f.AllStops }) do
		link:SetHeight(18)
		link:SetNormalFontObject("GameFontNormalSmall")
		link:SetHighlightFontObject("GameFontHighlightSmall")
		link:SetText(L.SELECT_ALL)
		link:Hide()
		-- Su texto cambia: el ancho, a la medida
		function link:SetLinkText(text)
			self:SetText(text)
			self:SetWidth(math.ceil(self:GetFontString():GetStringWidth()) + 4)
		end
		link:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:SetText(L.SELECT_ALL_TIP, 1, 1, 1, 1, true)
			GameTooltip:Show()
		end)
		link:SetScript("OnLeave", GameTooltip_Hide)
	end

	-- Arriba a la derecha, a la izquierda de "Terminar": borrar lo marcado, en rojo
	f.DeleteMarked = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
	f.DeleteMarked:SetSize(100, 22)
	f.DeleteMarked:SetPoint("RIGHT", f.SelectButton, "LEFT", -4, 0)
	for _, tex in ipairs({ f.DeleteMarked:GetRegions() }) do
		if tex.GetObjectType and tex:GetObjectType() == "Texture" and tex ~= f.DeleteMarked:GetHighlightTexture() then
			tex:SetVertexColor(1, 0.3, 0.3)
		end
	end
	f.DeleteMarked:Hide()

	function f:SetSelecting(on)
		self.selecting = on and true or false
		wipe(self.markedRoutes)
		wipe(self.markedStops)
		self.lastRoute, self.lastStop = nil, nil
		self:Refresh()
	end
	-- Esc: primero sale del modo selección; otra vez, cierra la ventana
	function f:OnEscape()
		if not self.selecting then return false end
		self:SetSelecting(false)
		return true
	end
	f:HookScript("OnHide", function(self)
		self.selecting = false
		wipe(self.markedRoutes)
		wipe(self.markedStops)
	end)

	-- Marcar una fila; con Mayús, también todas las de en medio desde la última marcada
	function f:MarkRoute(row, on)
		local from = IsShiftKeyDown() and self.lastRoute
		local to = row.listIndex
		if from then
			for k = math.min(from, to), math.max(from, to) do
				local other = self.routeRows[k]
				if other and other:IsShown() and other.route and not other.route.quick then
					self.markedRoutes[other.route] = on or nil
				end
			end
		else
			self.markedRoutes[row.route] = on or nil
		end
		self.lastRoute = to
		self:Refresh()
	end
	function f:MarkStop(row, on)
		local from = IsShiftKeyDown() and self.lastStop
		local to = row.index
		local stops = StopsOf(self:Route())
		if from then
			for k = math.min(from, to), math.max(from, to) do
				local st = stops[k]
				if st and not st.corpse then self.markedStops[st] = on or nil end
			end
		else
			self.markedStops[row.stop] = on or nil
		end
		self.lastStop = to
		self:Refresh()
	end

	-- Lo marcado que sigue existiendo: rutas, y paradas que no van en esas rutas
	local function Marked(self)
		local routes, stops, inRoutes = {}, 0, 0
		for _, route in ipairs(AllRoutes()) do
			if self.markedRoutes[route] and not route.quick then
				table.insert(routes, route)
				for _, st in ipairs(route.stops) do
					if not st.corpse then inRoutes = inRoutes + 1 end
				end
			else
				for _, st in ipairs(route.stops) do
					if self.markedStops[st] and not st.corpse then stops = stops + 1 end
				end
			end
		end
		return routes, stops, inRoutes
	end

	function f:DeleteSelected()
		local routes, stopCount = Marked(self)
		local deleting = {}
		for _, route in ipairs(routes) do deleting[route] = true end
		-- Paradas: de cada ruta que no se borra, quitarlas de golpe
		for _, route in ipairs(AllRoutes()) do
			if not deleting[route] then
				local active = IsChosenRoute(route)
				local removed = {}
				for i = #route.stops, 1, -1 do
					local st = route.stops[i]
					if self.markedStops[st] and not st.corpse then
						if active then table.insert(removed, PublicStop(st)) end
						table.remove(route.stops, i)
					end
				end
				if active and #removed > 0 then
					RebuildRoute()
					for _, public in ipairs(removed) do Fire("STOP_REMOVED", public) end
				end
			end
		end
		for _, route in ipairs(routes) do DeleteRoute(route, true) end
		RefreshPins()
		Print(L.SELECT_DELETED:format(#routes, stopCount))
		self:SetSelecting(false)
	end

	f.DeleteMarked:SetScript("OnClick", function(self)
		local routes, stops, inRoutes = Marked(f)
		local text
		if #routes > 0 and stops > 0 then
			text = L.SELECT_CONFIRM_BOTH:format(#routes, inRoutes, stops)
		elseif #routes > 0 then
			text = L.SELECT_CONFIRM_ROUTES:format(#routes, inRoutes)
		else
			text = L.SELECT_CONFIRM_STOPS:format(stops)
		end
		for _, route in ipairs(routes) do
			if route.shared then text = text .. "\n" .. L.ROUTE_DELETE_SHARED break end
		end
		Confirm(text, L.ROUTE_DELETE_YES, function() f:DeleteSelected() end, self)
	end)

	-- Texto de los enlaces "todo", el botón de borrar y el de entrar/salir
	-- results: las rutas que se ven; stops: las paradas de la ruta que se ve
	function f:RefreshSelection(results, stops)
		local sel = self.selecting
		self.SelectButton:SetText(sel and L.SELECT_DONE or L.SELECT_START)
		self.AllRoutes:SetShown(false)
		self.AllStops:SetShown(false)
		self.DeleteMarked:SetShown(sel)
		-- El buscador se acorta para dejar sitio al botón de borrar
		self.Search:SetWidth(sel and 300 or 360)
		if not sel then return end
		-- Rutas visibles (sin la temporal)
		local on, off = false, false
		for _, res in ipairs(results) do
			if not res.route.quick then
				if self.markedRoutes[res.route] then on = true else off = true end
			end
		end
		-- Solo si hay algo que marcar (no sale con solo la Ruta temporal). "Desmarcar
		-- todo" solo con todo lo que se ve ya marcado
		self.AllRoutes:SetShown(on or off)
		self.AllRoutes:SetLinkText((on and not off) and L.SELECT_NONE or L.SELECT_ALL)
		self.AllRoutes.visible = results
		-- Paradas visibles: todas, o al buscar, las que coinciden
		on, off = false, false
		local visible = {}
		for i, st in ipairs(stops) do
			local row = self.rows[i]
			if not st.corpse and (not self.filtering or (row and row.match)) then
				table.insert(visible, st)
				if self.markedStops[st] then on = true else off = true end
			end
		end
		self.AllStops:SetShown(on or off) -- no con solo tu cadáver, ni sin coincidencias
		self.AllStops:SetLinkText((on and not off) and L.SELECT_NONE or L.SELECT_ALL)
		self.AllStops.visible = visible
		local routes, stopCount = Marked(self)
		local total = #routes + stopCount
		self.DeleteMarked:SetText(L.SELECT_DELETE:format(total))
		SetButtonEnabled(self.DeleteMarked, total > 0)
	end

	f.AllRoutes:SetScript("OnClick", function(self)
		local mark = false
		for _, res in ipairs(self.visible or {}) do
			if not res.route.quick and not f.markedRoutes[res.route] then mark = true break end
		end
		for _, res in ipairs(self.visible or {}) do
			if not res.route.quick then f.markedRoutes[res.route] = mark or nil end
		end
		f:Refresh()
	end)
	f.AllStops:SetScript("OnClick", function(self)
		local mark = false
		for _, st in ipairs(self.visible or {}) do
			if not f.markedStops[st] then mark = true break end
		end
		for _, st in ipairs(self.visible or {}) do f.markedStops[st] = mark or nil end
		f:Refresh()
	end)

	-- results: las rutas que se ven, cada una con { route, nameMatch, stopMatches }
	function f:RefreshRoutes(results, selected)
		-- La Ruta temporal va la primera y separada de las guardadas por una línea
		local gap = (results[1] and results[1].route.quick and #results > 1) and ROUTE_GAP or 0
		self.RouteSeparator:SetShown(gap > 0)
		for i, res in ipairs(results) do
			local row = self.routeRows[i] or CreateRouteRow(self)
			self.routeRows[i] = row
			row:ClearAllPoints()
			row:SetPoint("TOPLEFT", rcontent, "TOPLEFT", 0, -(i - 1) * ROUTE_ROW_HEIGHT - (i > 1 and gap or 0))
			row:SetPoint("RIGHT", rcontent, "RIGHT", 0, 0)
			row.route = res.route
			row.Name:SetText(res.route.name or "?")
			if res.nameMatch then
				row.Name:SetTextColor(1, 0.82, 0)
			elseif res.route.shared then
				row.Name:SetTextColor(0.55, 0.8, 1) -- compartida con tus personajes
			else
				row.Name:SetTextColor(1, 1, 1)
			end
			row.Match:SetShown(res.nameMatch)
			-- (5) normalmente; al buscar, (2/5): 2 de sus 5 paradas coinciden (el 2 en amarillo)
			if res.stopMatches > 0 then
				row.Count:SetText(string.format("(|cffffd100%d|r/%d)", res.stopMatches, #res.route.stops))
			else
				row.Count:SetText(string.format("(%d)", #res.route.stops))
			end
			row.Dot:Paint()
			row.Selected:SetShown(res.route == selected)
			-- Modo selección: casilla delante (la flecha y el nombre se apartan)
			row.listIndex = i
			local check = self.selecting and not res.route.quick
			row.Check:SetShown(check)
			row.Check:SetChecked(check and self.markedRoutes[res.route] or false)
			local shift = self.selecting and 18 or 0
			row.Dot:ClearAllPoints()
			row.Dot:SetPoint("LEFT", 2 + shift, 0)
			row.Name:ClearAllPoints()
			row.Name:SetPoint("LEFT", 20 + shift, 0)
			row.Name:SetPoint("RIGHT", row.Count, "LEFT", -4, 0)
			row:Show()
		end
		for k = #results + 1, #self.routeRows do self.routeRows[k]:Hide() end
		rcontent:SetHeight(math.max(1, #results * ROUTE_ROW_HEIGHT + gap))
		-- Las filas ocupan todo el panel salvo que haga falta la barra de desplazamiento
		local width = FitScroll(self.RouteScrollBar, rsf, #results * ROUTE_ROW_HEIGHT + gap) and 172 or 194
		rsf:SetWidth(width)
		rcontent:SetWidth(width)
	end

	function f:Refresh()
		local filter = (self.Search:GetText() or ""):lower():match("^%s*(.-)%s*$")
		self.filtering = filter ~= ""
		-- Rutas que se ven: todas, o al buscar, las que coinciden por nombre o por alguna parada
		local results, matchingStops = {}, 0
		for _, route in ipairs(AllRoutes()) do
			local nameMatch, stopMatches = self.filtering and Matches(route.name, filter), 0
			if self.filtering then
				for _, st in ipairs(route.stops) do
					if StopMatches(st, filter) then stopMatches = stopMatches + 1 end
				end
			end
			if not self.filtering or nameMatch or stopMatches > 0 then
				table.insert(results, { route = route, nameMatch = nameMatch and true or false, stopMatches = stopMatches })
				matchingStops = matchingStops + stopMatches
			end
		end
		-- La ruta elegida, si no está entre los resultados, pasa a ser la primera de ellos
		local route = self:Route()
		local inResults = false
		for _, res in ipairs(results) do if res.route == route then inResults = true end end
		if not inResults and results[1] then
			route = results[1].route
			self.selectedRouteId = route.id
		end
		self:RefreshRoutes(results, route)
		self.Summary:SetText(self.filtering
			and (Count(#results, L.SEARCH_ROUTE, L.SEARCH_ROUTES) .. " · " .. Count(matchingStops, L.SEARCH_STOP, L.SEARCH_STOPS))
			or "")
		local stops = (self.filtering and #results == 0) and {} or StopsOf(route)
		-- El nombre ocupa lo que necesita (hasta un máximo), y el icono va justo detrás
		-- Si la búsqueda no encuentra nada, la cabecera queda vacía
		local nothing = self.filtering and #results == 0
		self.RouteName:SetWidth(240)
		self.RouteName:SetText(nothing and "" or (route.name or "?"))
		self.RouteName:SetWidth(math.max(1, math.min(math.ceil(self.RouteName:GetStringWidth()) + 2, 240)))
		self.RouteMenu:SetShown(not nothing)
		if BridgeRouteSelector then BridgeRouteSelector:Refresh() end -- por si cambió el nombre
		if MapScoutLink.Sync then MapScoutLink.Sync() end
		self.Import:SetShown(not nothing)
		self.Export:SetShown(not nothing)
		SetButtonEnabled(self.Export, #route.stops > 0)
		self.Share:SetShown(not nothing)
		local shareable = false
		for _, st in ipairs(route.stops) do
			if not st.corpse then shareable = true break end
		end
		SetButtonEnabled(self.Share, shareable)
		-- Todas las paradas de la ruta, en su orden; las que coinciden, resaltadas
		local shown = 0
		-- Ancho del número: 16 hasta 99 paradas; con más cifras, unos 6 píxeles por cifra
		local numWidth = math.max(16, #tostring(#stops) * 6 + 2)
		for i, st in ipairs(stops) do
			shown = shown + 1
			local row = self.rows[shown] or CreateManagerRow(self, shown)
			self.rows[shown] = row
			row.index, row.stop = i, st
			row.numWidth = numWidth
			row.Num:SetWidth(numWidth)
			row.Num:SetText(i)
			row.Name:SetText(st.name or "?")
			local match = self.filtering and StopMatches(st, filter)
			row.Match:SetShown(match)
			if match then
				row.Name:SetTextColor(1, 0.82, 0)
			elseif st.reached then
				row.Name:SetTextColor(0.5, 0.5, 0.5)
			else
				row.Name:SetTextColor(1, 1, 1)
			end
			row.Desc:SetAlpha(st.reached and 0.6 or 1)
			row.Zone:SetAlpha(st.reached and 0.6 or 1)
			row.Zone:SetText(string.format("%s (%.1f, %.1f)", st.zone or "?", (st.x or 0) * 100, (st.y or 0) * 100))
			row.Desc:SetText(st.desc or "")
			row:Layout(st.desc ~= nil)
			-- Modo selección: casilla en vez del asa (tu cadáver no se marca)
			row.match = match
			local check = self.selecting and not st.corpse
			row.Check:SetShown(check)
			row.Check:SetChecked(check and self.markedStops[st] or false)
			row.Handle:SetShown(not self.selecting)
			row:Show()
		end
		for k = shown + 1, #self.rows do self.rows[k]:Hide() end
		content:SetHeight(math.max(1, shown * ROW_HEIGHT))
		-- Las filas ocupan todo el panel salvo que haga falta la barra de desplazamiento
		local bottom = 42
		sf:SetPoint("BOTTOMRIGHT", -38, bottom) -- (antes de medir si cabe)
		local right = FitScroll(self.ScrollBar, sf, shown * ROW_HEIGHT) and -38 or -14
		sf:SetPoint("BOTTOMRIGHT", right, bottom)
		content:SetWidth(self:GetWidth() - 226 + right)
		-- Exportar (y a su izquierda Importar) alineado por la derecha con los iconos de las paradas
		self.Export:SetPoint("TOPRIGHT", right - 2, -73)
		if self.filtering and #results == 0 then
			self.Empty:SetText(L.MANAGER_NO_MATCH)
			self.Empty:Show()
		elseif shown == 0 then
			self.Empty:SetText(MapKey.Get() == "shift" and L.MANAGER_EMPTY_SHIFT or L.MANAGER_EMPTY)
			self.Empty:Show()
		else
			self.Empty:Hide()
		end
		self.Hint:SetText(self.selecting and L.SELECT_HINT or L.MANAGER_HINT)
		self:RefreshSelection(results, stops)
	end

	f:HookScript("OnShow", function(self)
		self:Raise() -- al abrirla, delante de las demás ventanas (mapa incluido)
		-- Si se abre con el mapa abierto, se cierra con él; si no, va por libre
		self.withMap = WorldMapFrame and WorldMapFrame:IsShown()
		self:Refresh()
	end) -- HookScript: no quitar lo de CloseOnEscape
	if WorldMapFrame then
		WorldMapFrame:HookScript("OnHide", function()
			if f:IsShown() and f.withMap then f:Hide() end
		end)
	end
	-- Al cerrar la ventana, también la confirmación que hubiera abierta
	-- (HookScript: SetScript borraría el gancho que limpia el modo selección)
	f:HookScript("OnHide", function() if confirmBox then confirmBox:Hide() end end)
	-- Las ventanas nuevas nacen visibles: la dejamos oculta hasta que se abra
	f:Hide()
	return f
end

local function ToggleManager()
	managerFrame = managerFrame or CreateManager()
	managerFrame:SetShown(not managerFrame:IsShown())
end

local button

local function UpdateButton()
	if not button then return end
	if routeMode then
		-- Modo ruta: icono verdoso, botón iluminado y un brillo verde que late
		button.Icon:SetVertexColor(0.6, 1, 0.6) -- el icono, algo verde
		button:LockHighlight()
		button.Glow:Show()
		button.GlowAnim:Play()
	else
		button.Icon:SetVertexColor(1, 1, 1)
		button:UnlockHighlight()
		button.GlowAnim:Stop()
		button.Glow:Hide()
	end
	if button.Bar then button.Bar:SetShown(DB.showButton) end
end

local function SetRouteMode(on)
	routeMode = on
	UpdateButton()
	RefreshPins() -- los pines cambian cómo atienden el clic
	Print(on and L.ROUTE_MODE_ON or L.ROUTE_MODE_OFF)
end

-- Botón de la barra del mapa que abre un menú: open(botón) lo abre. Si el menú estaba
-- abierto, el clic solo lo cierra (el juego cierra los menús antes del clic: se apunta al
-- pulsar); justo después de arrastrar la barra, el clic no cuenta.
local function SetMenuClick(b, bar, open)
	b:HookScript("OnMouseDown", function(self) self.menuWasOpen = MenuIsOpen() end)
	b:SetScript("OnClick", function(self)
		if bar.dragging then bar.dragging = false; return end
		GameTooltip:Hide()
		if self.menuWasOpen or MenuIsOpen() then
			self.menuWasOpen = false
			CloseMenu()
			menuClosedAt = 0
			return
		end
		open(self)
	end)
end

-- Selector de ruta del mapa: botón con el nombre de la ruta elegida y una flecha. Al
-- pulsarlo, menú con la Ruta temporal y las rutas guardadas (compartidas en azul).
local function CreateRouteSelector(bar)
	local sel = CreateFrame("Button", "BridgeRouteSelector", bar, "UIPanelButtonTemplate")
	sel:SetSize(170, 22)
	sel:RegisterForDrag("LeftButton")
	sel:RegisterForClicks("LeftButtonUp")
	local arrow = sel:CreateTexture(nil, "OVERLAY")
	arrow:SetTexture("Interface\\ChatFrame\\ChatFrameExpandArrow")
	arrow:SetRotation(-math.pi / 2) -- apunta hacia abajo
	arrow:SetSize(12, 12)
	arrow:SetPoint("RIGHT", -6, 0)
	sel:SetText(" ") -- que la plantilla cree su texto antes de colocarlo
	local text = sel:GetFontString()
	text:ClearAllPoints()
	text:SetPoint("LEFT", 8, 0)
	text:SetPoint("RIGHT", arrow, "LEFT", -2, 0)
	text:SetJustifyH("LEFT")
	text:SetWordWrap(false)

	-- Nombre de una ruta para la lista: las compartidas en azul
	local function Label(route)
		if route.none then return "|cffa0a0a0" .. L.NO_ROUTE .. "|r" end
		if route.shared then return "|cff8cccff" .. (route.name or "?") .. "|r" end
		return route.name or "?"
	end

	function sel:Refresh()
		self:SetText(Label(ChosenRoute()))
	end

	SetMenuClick(sel, bar, function(self)
		local chosen = ChosenRoute()
		local items = { { text = L.SELECTOR_TITLE, title = true } }
		-- Arriba, "Ninguna": no seguir ninguna ruta (la Ruta temporal guarda sus paradas)
		table.insert(items, {
			text = Label(NoRoute.route), radio = true,
			checked = function() return chosen.none end,
			toggle = function() ChooseRoute(NoRoute.route) end,
		})
		for i, route in ipairs(AllRoutes()) do
			if i == 2 then table.insert(items, { separator = true }) end
			table.insert(items, {
				text = Label(route), radio = true,
				checked = function() return route == chosen end,
				toggle = function() ChooseRoute(route) end,
			})
		end
		-- Abajo del mapa: el menú se abre hacia arriba
		ShowMenu(self, items, function(menu) menu:SetPoint("BOTTOMLEFT", self, "TOPLEFT", 0, 2) end, true)
	end)
	sel:SetScript("OnEnter", function(self)
		if openMenu and openMenu:IsShown() then return end
		GameTooltip:SetOwner(self, "ANCHOR_NONE")
		GameTooltip:ClearAllPoints()
		GameTooltip:SetPoint("BOTTOMLEFT", self, "TOPLEFT", 0, 2)
		GameTooltip:SetText(L.SELECTOR_TITLE)
		GameTooltip:AddLine(ChosenRoute().name or "?", 1, 0.82, 0)
		GameTooltip:AddLine(L.SELECTOR_TIP_CLICK, 1, 1, 1)
		GameTooltip:AddLine(L.BUTTON_TIP_DRAG, 0.8, 0.8, 0.8)
		GameTooltip:Show()
	end)
	sel:SetScript("OnLeave", function() GameTooltip:Hide() end)
	sel:Refresh()
	return sel
end

local function CreateMapButton()
	local parent = WorldMapFrame.ScrollContainer or WorldMapFrame
	-- Barra abajo a la izquierda del mapa: botón Bridge (opciones) y, a su lado, el
	-- selector de ruta. Se mueve entera con Mayús+arrastrar.
	local bar = CreateFrame("Frame", "BridgeMapBar", WorldMapFrame)
	bar:SetSize(24 + 4 + 170, 24)
	-- Por encima de todo lo del mapa: otros addons ponen sus iconos y textos casi en el
	-- tope de niveles (OpenMap llega a 9950) y tapaban la barra. Se repite al abrir el mapa.
	bar.Lift = function() bar:SetFrameLevel(9995) end
	bar.Lift()
	bar:SetMovable(true)
	bar:SetClampedToScreen(true)

	-- El botón es el propio icono de Bridge: se ilumina con el ratón y se hunde al pulsarlo
	local ICON = "Interface\\AddOns\\Bridge\\Media\\icon"
	button = CreateFrame("Button", "BridgeMapButton", bar)
	button:SetSize(24, 24)
	button:SetNormalTexture(ICON)
	button:SetPushedTexture(ICON)
	button:GetPushedTexture():ClearAllPoints()
	button:GetPushedTexture():SetPoint("TOPLEFT", 1, -1)
	button:GetPushedTexture():SetPoint("BOTTOMRIGHT", 1, -1)
	button:SetHighlightTexture(ICON, "ADD")
	button:GetHighlightTexture():SetAlpha(0.35)
	button.Icon = button:GetNormalTexture()
	button:SetPoint("LEFT", bar, "LEFT", 0, 0)
	button:RegisterForDrag("LeftButton")
	button:RegisterForClicks("LeftButtonUp")
	button.Bar = bar
	local selector = CreateRouteSelector(bar)
	selector:SetPoint("LEFT", button, "RIGHT", 4, 0)

	-- Botón "GPS" a la derecha del selector, solo con EasyFind GPS cargado: enciende o
	-- apaga que EasyFind GPS te guíe por la ruta elegida. Botón propio de color liso (la
	-- plantilla roja teñida de verde salía casi negra): verde vivo encendido, oscuro apagado.
	local gps = CreateFrame("Button", "BridgeGPSButton", bar, BackdropTemplateMixin and "BackdropTemplate" or nil)
	gps:SetSize(40, 22)
	gps:SetPoint("LEFT", selector, "RIGHT", 4, 0)
	gps:RegisterForDrag("LeftButton")
	gps:RegisterForClicks("LeftButtonUp")
	if gps.SetBackdrop then
		gps:SetBackdrop({
			bgFile = "Interface\\Buttons\\WHITE8X8",
			edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
			edgeSize = 12,
			insets = { left = 3, right = 3, top = 3, bottom = 3 },
		})
	end
	local label = gps:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	label:SetPoint("CENTER", 0, 0)
	label:SetText("GPS")
	-- Al pasar el ratón se aclara un poco; al pulsar, las letras bajan un píxel
	local light = gps:CreateTexture(nil, "HIGHLIGHT")
	light:SetTexture("Interface\\Buttons\\WHITE8X8")
	light:SetBlendMode("ADD")
	light:SetVertexColor(1, 1, 1, 0.15)
	light:SetPoint("TOPLEFT", 3, -3)
	light:SetPoint("BOTTOMRIGHT", -3, 3)
	gps:SetScript("OnMouseDown", function() label:SetPoint("CENTER", 1, -1) end)
	gps:SetScript("OnMouseUp", function() label:SetPoint("CENTER", 0, 0) end)
	function gps:Refresh()
		local available = EasyFindGPS.Available()
		self:SetShown(available)
		bar:SetWidth(24 + 4 + 170 + (available and 4 + 40 or 0))
		if not self.SetBackdropColor then return end
		if DB.easyFindGPS then
			self:SetBackdropColor(0.12, 0.55, 0.12, 1) -- encendido: verde vivo, letras blancas
			self:SetBackdropBorderColor(0.55, 1, 0.55)
			label:SetTextColor(1, 1, 1)
		else
			self:SetBackdropColor(0.05, 0.28, 0.05, 1) -- apagado: verde oscuro
			self:SetBackdropBorderColor(0.4, 0.55, 0.4)
			label:SetTextColor(0.75, 0.85, 0.75)
		end
	end
	local function GPSTooltip(self)
		GameTooltip:SetOwner(self, "ANCHOR_NONE")
		GameTooltip:ClearAllPoints()
		GameTooltip:SetPoint("BOTTOMLEFT", self, "TOPLEFT", 0, 2)
		GameTooltip:SetText(L.MENU_EASYFIND)
		if DB.easyFindGPS then
			GameTooltip:AddLine(L.GPS_TIP_ON, 0.2, 1, 0.2, true)
		else
			GameTooltip:AddLine(L.GPS_TIP_OFF, 0.6, 0.6, 0.6, true)
		end
		GameTooltip:AddLine(L.GPS_TIP_CLICK, 1, 1, 1)
		GameTooltip:AddLine(L.BUTTON_TIP_DRAG, 0.8, 0.8, 0.8)
		GameTooltip:Show()
	end
	gps:SetScript("OnClick", function(self)
		if bar.dragging then bar.dragging = false; return end -- justo después de arrastrar
		EasyFindGPS.Toggle()
		self:Refresh()
		if GameTooltip:GetOwner() == self then GPSTooltip(self) end
	end)
	gps:SetScript("OnEnter", GPSTooltip)
	gps:SetScript("OnLeave", function() GameTooltip:Hide() end)

	-- Brillo verde para el modo ruta: una copia verde del icono que late encima
	local glow = button:CreateTexture(nil, "OVERLAY")
	glow:SetTexture(ICON)
	glow:SetBlendMode("ADD")
	glow:SetVertexColor(0.2, 1, 0.2)
	glow:SetAllPoints()
	glow:Hide()
	local anim = glow:CreateAnimationGroup()
	anim:SetLooping("BOUNCE")
	local alpha = anim:CreateAnimation("Alpha")
	alpha:SetFromAlpha(0.25)
	alpha:SetToAlpha(1)
	alpha:SetDuration(0.8)
	button.Glow, button.GlowAnim = glow, anim

	-- DB.barPos: distancia a la esquina inferior izquierda del mapa (si la moviste)
	function button:Place()
		bar:ClearAllPoints()
		local pos = DB.barPos or { 8, 8 }
		bar:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", pos[1], pos[2])
	end
	local function DragStart()
		if IsShiftKeyDown() then
			bar.dragging = true
			bar:StartMoving()
		end
	end
	local function DragStop()
		if not bar.dragging then return end
		bar:StopMovingOrSizing()
		if bar.SetUserPlaced then bar:SetUserPlaced(false) end
		local s, ps = bar:GetEffectiveScale(), parent:GetEffectiveScale()
		DB.barPos = {
			math.floor((bar:GetLeft() * s - parent:GetLeft() * ps) / s + 0.5),
			math.floor((bar:GetBottom() * s - parent:GetBottom() * ps) / s + 0.5),
		}
		button:Place()
	end
	for _, b in ipairs({ button, selector, gps }) do
		b:SetScript("OnDragStart", DragStart)
		b:SetScript("OnDragStop", DragStop)
	end
	button:Place()
	gps:Refresh()
	WorldMapFrame:HookScript("OnShow", function()
		bar.Lift()
		button:Place()
		selector:Refresh()
		gps:Refresh()
	end)

	-- Clic: el menú de opciones, hacia arriba
	SetMenuClick(button, bar, function(self)
		-- Ajustes: teclas, unidades y casillas
		local settings = {
			{ text = L.MENU_MAP_KEY, sub = {
				{ text = L.MAP_KEY_ALT, check = true,
					checked = function() return MapKey.Get() == "alt" end,
					toggle = function() DB.mapKey = "alt" end },
				{ text = L.MAP_KEY_SHIFT, check = true,
					checked = function() return MapKey.Get() == "shift" end,
					toggle = function() DB.mapKey = "shift" end },
				-- Las dos de arriba son una u otra; esta va aparte
				{ separator = true },
				{ text = L.MAP_KEY_GAME_PIN, check = true,
					checked = function() return DB.gamePinToStop == true end,
					toggle = function() DB.gamePinToStop = not DB.gamePinToStop end },
			} },
			{ text = L.MENU_UNITS, sub = {
				{ text = L.UNITS_YARDS, check = true,
					checked = function() return Units() == "yd" end,
					toggle = function() DB.units = "yd" end },
				{ text = L.UNITS_METERS, check = true,
					checked = function() return Units() == "m" end,
					toggle = function() DB.units = "m" end },
			} },
			{
				text = L.MENU_COMPASS, check = true,
				checked = function() return DB.showCompass end,
				toggle = function() DB.showCompass = not DB.showCompass; UpdateCompassShown() end,
			},
		}
		table.insert(settings, {
			text = L.MENU_ARRIVAL, check = true,
			checked = function() return DB.arrivalBanner ~= false end,
			toggle = function() DB.arrivalBanner = DB.arrivalBanner == false end,
		})
		table.insert(settings, {
			text = L.MENU_REMOVE_REACHED, check = true,
			checked = function() return DB.removeReached ~= false end,
			toggle = function() DB.removeReached = DB.removeReached == false end,
		})
		table.insert(settings, {
			text = L.MENU_ASK_NAME, check = true,
			checked = function() return DB.askName ~= false end,
			toggle = function() DB.askName = DB.askName == false end,
		})
		table.insert(settings, {
			text = L.MENU_NEW_VERSION, check = true,
			checked = function() return DB.newVersionNotice ~= false end,
			toggle = function() DB.newVersionNotice = DB.newVersionNotice == false end,
		})
		-- Compartir la ruta elegida en el mapa (como en Gestionar rutas), si tiene paradas
		local chosen = ChosenRoute()
		local hasStops = false
		for _, st in ipairs(chosen.stops) do
			if not st.corpse then hasStops = true break end
		end
		local items = {
			{ text = "Bridge", title = true },
			{ text = routeMode and L.MENU_ROUTE_MODE_OFF or L.MENU_ROUTE_MODE_ON, func = function() SetRouteMode(not routeMode) end },
			{ text = L.MENU_MANAGE, func = function() ToggleManager() end },
			{ text = L.ROUTE_SHARE, disabled = not hasStops, sub = hasStops and ShareChannels(chosen, ShareRoute) or nil },
			{ text = L.MENU_SETTINGS, sub = settings },
		}
		ShowMenu(self, items, function(menu) menu:SetPoint("BOTTOMLEFT", self, "TOPLEFT", 0, 2) end, true) -- hacia arriba
	end)
	button:SetScript("OnEnter", function(self)
		-- Con el menú abierto no hace falta: ocuparía el mismo sitio
		if openMenu and openMenu:IsShown() then return end
		-- Justo encima del botón (donde se abre el menú)
		GameTooltip:SetOwner(self, "ANCHOR_NONE")
		GameTooltip:ClearAllPoints()
		GameTooltip:SetPoint("BOTTOMLEFT", self, "TOPLEFT", 0, 2)
		GameTooltip:SetText("Bridge")
		GameTooltip:AddLine(L.BUTTON_TIP_ROUTE:format((ChosenRoute().name or "?")), 1, 0.82, 0)
		if routeMode then
			GameTooltip:AddLine(L.ROUTE_MODE_ON, 0.2, 1, 0.2, true)
		end
		GameTooltip:AddLine(L.BUTTON_TIP_CLICK, 1, 1, 1)
		GameTooltip:AddLine(L.BUTTON_TIP_DRAG, 0.8, 0.8, 0.8)
		GameTooltip:Show()
	end)
	button:SetScript("OnLeave", function() GameTooltip:Hide() end)
	WorldMapFrame:HookScript("OnHide", function()
		if routeMode then routeMode = false; UpdateButton() end
	end)
	UpdateButton()
end

---------------------------------------------------------------------------
-- AzerothGPS: quitar la parada al llegar (aviso OnArrive de su API)
---------------------------------------------------------------------------

local AnnounceArrival -- más abajo (brújula)

-- Llegar a la parada 'index' de la ruta elegida: queda guardada, marcada como alcanzada. Devuelve la parada.
-- En la Ruta temporal ya no sirve para nada: se quita (DB.removeReached, activado por
-- defecto). Ya no se le mandaba a AzerothGPS por estar alcanzada: no hay que reconstruir.
local function ReachStop(index)
	local route = ChosenRoute()
	local st = route.stops[index]
	if not st then return end
	st.reached = true
	Fire("STOP_REACHED", PublicStop(st))
	if route.quick and not st.corpse and DB.removeReached ~= false then
		local public = PublicStop(st)
		table.remove(route.stops, index)
		Fire("STOP_REMOVED", public)
	end
	return st
end

local function HookArrivals()
	local api = AzerothGPS
	if type(api) ~= "table" or (tonumber(api.version) or 0) < 14 or type(api.OnArrive) ~= "function" then return end
	pcall(api.OnArrive, ADDON, function(info)
		if type(info) ~= "table" then return end
		-- Modo TomTom: AzerothGPS solo llevaba el destino; se marca ese y se vuelve a la ruta
		local targetIndex, target = Destination()
		if target and (info.last or info.x) then
			ReachStop(targetIndex)
			destination = nil
			RebuildRoute()
			local nextStop, lap = NextAfterArrival()
			if AnnounceArrival then AnnounceArrival(target, nextStop, lap) end
			RefreshPins()
			return
		end
		if info.last then
			-- Fin de su ruta: todas las que quedaban se dan por alcanzadas (siguen guardadas).
			-- Tu cadáver no: se quita al resucitar.
			local last
			for i = #Stops(), 1, -1 do
				local st = Stops()[i]
				if not st.reached and not st.corpse then
					last = last or st
					ReachStop(i)
				end
			end
			if last then
				local nextStop, lap = NextAfterArrival()
				if AnnounceArrival then AnnounceArrival(last, nextStop, lap) end
			end
		elseif info.x and info.y then
			local best, bestDist
			for i, s in ipairs(Stops()) do
				if s.wx and not s.corpse and not s.reached and (not info.cont or s.cont == info.cont) then
					local d = (s.wx - info.x) ^ 2 + (s.wy - info.y) ^ 2
					if not bestDist or d < bestDist then best, bestDist = i, d end
				end
			end
			if best and bestDist < 60 * 60 then
				local reached = ReachStop(best)
				local nextStop, lap = NextAfterArrival()
				if AnnounceArrival then AnnounceArrival(reached, nextStop, lap) end
			end
		end
		RefreshPins()
	end)
end


---------------------------------------------------------------------------
-- Brújula: flecha que apunta a la siguiente parada, con su nombre y distancia
---------------------------------------------------------------------------

local ARRIVE_YARDS = 10
local compass

-- Ángulo desde el jugador hasta la parada, en el mismo sentido que GetPlayerFacing
-- (0 = norte, crece hacia la izquierda). En coordenadas de mundo, x es el norte e y el oeste.
local function BearingTo(stop)
	local px, py, _, instance = UnitPosition("player")
	if not px or instance ~= stop.cont then return end
	return math.atan2(stop.wy - py, stop.wx - px)
end

-- Sin AzerothGPS nadie quita las paradas al llegar: lo hace la brújula
-- Aviso grande en pantalla, como el del cambio de zona
local arrivalFrame
local function ShowArrival(title, subtitle)
	if not arrivalFrame then
		local f = CreateFrame("Frame", "BridgeArrivalFrame", UIParent)
		f:SetSize(800, 80)
		f:SetPoint("CENTER", UIParent, "CENTER", 0, 170)
		f:SetFrameStrata("HIGH")
		f:EnableMouse(false)
		f.Title = f:CreateFontString(nil, "OVERLAY")
		f.Title:SetFont("Fonts\\FRIZQT__.TTF", 28, "THICKOUTLINE")
		f.Title:SetShadowOffset(2, -2)
		f.Title:SetTextColor(0.55, 1, 0.45)
		f.Title:SetPoint("TOP")
		f.Sub = f:CreateFontString(nil, "OVERLAY")
		f.Sub:SetFont("Fonts\\FRIZQT__.TTF", 18, "OUTLINE")
		f.Sub:SetShadowOffset(1, -1)
		f.Sub:SetTextColor(1, 0.82, 0)
		f.Sub:SetPoint("TOP", f.Title, "BOTTOM", 0, -6)
		f:SetScript("OnUpdate", function(self, elapsed)
			self.t = self.t + elapsed
			-- 0,5 s apareciendo, 3 s fijo, 1,5 s desapareciendo
			if self.t < 0.5 then self:SetAlpha(self.t / 0.5)
			elseif self.t < 3.5 then self:SetAlpha(1)
			elseif self.t < 5 then self:SetAlpha(1 - (self.t - 3.5) / 1.5)
			else self:Hide() end
		end)
		arrivalFrame = f
	end
	arrivalFrame.Title:SetText(title)
	arrivalFrame.Sub:SetText(subtitle or "")
	arrivalFrame.t = 0
	arrivalFrame:SetAlpha(0)
	arrivalFrame:Show()
end

-- Cartel, línea en el chat y sonido (tanto si llega la brújula como AzerothGPS).
-- La opción "Aviso al llegar" lo quita todo; la parada se quita igualmente.
-- lap: en una ruta circular, era la última parada y la vuelta empieza otra vez
function AnnounceArrival(s, nextStop, lap)
	if DB.arrivalBanner == false then return end
	local title = L.ARRIVED:format(s.name or "?")
	local subtitle = nextStop and (lap and L.LAP_DONE or L.NEXT_STOP):format(nextStop.name or "?") or L.ROUTE_DONE
	ShowArrival(title, subtitle)
	Print(title .. " " .. subtitle)
	PlaySound((SOUNDKIT and SOUNDKIT.MAP_PING) or 3175)
end

-- Llegada a una parada: queda guardada en su ruta, marcada como alcanzada, y el
-- recorrido pasa a la siguiente
local function ArriveAt(index)
	local s = ReachStop(index)
	if not s then return end
	if s == destination then
		destination = nil -- llegaste al destino: se vuelve a la ruta
		RebuildRoute()
	end
	local nextStop, lap = NextAfterArrival()
	RefreshPins()
	AnnounceArrival(s, nextStop, lap)
end

-- Tiempo estimado de llegada: "1:23" o "1:05:30"
-- (Bloque del ETA: fuera quedan FormatETA y UpdateETA.)
local FormatETA, UpdateETA
do
	function FormatETA(seconds)
		seconds = math.floor(seconds + 0.5)
		local h, m, s = math.floor(seconds / 3600), math.floor(seconds / 60) % 60, seconds % 60
		if h > 0 then return string.format("%d:%02d:%02d", h, m, s) end
		return string.format("%d:%02d", m, s)
	end

	-- Cada medio segundo mide cuánto se ha acortado la distancia (velocidad de acercamiento),
	-- la suaviza para que el ETA no salte, y devuelve los segundos que faltan (nil si no te acercas)
	local ETA_STEP = 0.5        -- segundos entre medidas
	local ETA_MIN_SPEED = 1     -- yardas/s: por debajo, no se muestra ETA
	local ETA_MAX_SPEED = 150   -- yardas/s: por encima es un salto (teletransporte, cambio de parada...)
	function UpdateETA(self, stop, d)
		local now = GetTime()
		-- Sin distancia (otro continente, mazmorra...), sin medida anterior o con otra parada: volver a empezar
		if not d or not self.etaD or self.etaStop ~= stop then
			self.etaStop, self.etaD, self.etaT, self.etaSpeed = stop, d, now, nil
			return
		end
		local dt = now - self.etaT
		if dt >= ETA_STEP then
			local speed = (self.etaD - d) / dt
			if math.abs(speed) > ETA_MAX_SPEED then
				self.etaSpeed = nil
			elseif self.etaSpeed then
				self.etaSpeed = self.etaSpeed * 0.7 + speed * 0.3
			else
				self.etaSpeed = speed
			end
			self.etaD, self.etaT = d, now
		end
		if self.etaSpeed and self.etaSpeed >= ETA_MIN_SPEED then
			return d / self.etaSpeed
		end
	end
end

local function UpdateCompass(self, elapsed)
	self.wait = (self.wait or 0) - elapsed
	if self.wait > 0 then return end
	self.wait = 0.05
	local index, stop = NextStopIndex()
	-- Modo TomTom: la parada elegida con un clic
	local targetIndex, target = Destination()
	if target then index, stop = targetIndex, target end
	-- Tu cadáver va primero, sea cual sea la ruta elegida
	local corpse = CorpseStop()
	if corpse then index, stop, target = nil, corpse, nil end
	if not stop then self:Hide() return end
	local eta = UpdateETA(self, stop, DistanceTo(stop))
	self.ETA:SetText(eta and L.ETA:format(FormatETA(eta)) or "")
	-- Arriba, en gris: la ruta elegida y la posición; debajo, la parada
	if target then
		self.Route:SetText(L.DESTINATION)
	elseif index then
		self.Route:SetText(string.format("%s · %d/%d", (ChosenRoute().name or "?"), index, #Stops()))
	else
		self.Route:SetText("") -- tu cadáver: no es de ninguna ruta
	end
	self.Name:SetText(stop.name or "?")
	local d = DistanceTo(stop)
	local bearing = BearingTo(stop)
	local facing = GetPlayerFacing and GetPlayerFacing()
	if d and d <= ARRIVE_YARDS and not HasGPS() and not stop.corpse then
		ArriveAt(index)
		return
	end
	if d and bearing and facing then
		self.Arrow:SetRotation(bearing - facing)
		self.Arrow:Show()
		self.Dist:SetText(FormatDistance(d))
	else
		self.Arrow:Hide()
		self.Dist:SetText(d and FormatDistance(d) or L.UNKNOWN_DISTANCE)
	end
end

local function PlaceCompass()
	compass:ClearAllPoints()
	local pos = DB.compassPos
	if pos then
		compass:SetPoint("CENTER", UIParent, "BOTTOMLEFT", pos[1], pos[2])
	else
		compass:SetPoint("TOP", UIParent, "TOP", 0, -120)
	end
end

local function CreateCompass()
	if compass then return compass end
	compass = CreateFrame("Frame", "BridgeCompass", UIParent)
	compass:SetSize(140, 118)
	compass:SetFrameStrata("MEDIUM")
	compass:SetClampedToScreen(true)
	compass:SetMovable(true)
	compass:EnableMouse(true)
	compass:RegisterForDrag("LeftButton")
	compass:Hide()

	compass.Arrow = compass:CreateTexture(nil, "ARTWORK")
	compass.Arrow:SetTexture("Interface\\AddOns\\Bridge\\Media\\arrow")
	compass.Arrow:SetSize(44, 44)
	compass.Arrow:SetPoint("TOP", 0, 0)

	compass.Route = compass:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	compass.Route:SetPoint("TOP", compass.Arrow, "BOTTOM", 0, -2)
	compass.Route:SetWidth(240)
	compass.Route:SetWordWrap(false)

	compass.Name = compass:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	compass.Name:SetPoint("TOP", compass.Route, "BOTTOM", 0, -2)
	compass.Name:SetWidth(240)
	compass.Name:SetWordWrap(false)

	compass.Dist = compass:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	compass.Dist:SetPoint("TOP", compass.Name, "BOTTOM", 0, -2)

	compass.ETA = compass:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	compass.ETA:SetPoint("TOP", compass.Dist, "BOTTOM", 0, -2)
	compass.ETA:SetTextColor(0.75, 0.75, 0.75)

	compass:SetScript("OnUpdate", UpdateCompass)
	compass:SetScript("OnDragStart", function(self) self:StartMoving() end)
	compass:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		if self.SetUserPlaced then self:SetUserPlaced(false) end
		local x, y = self:GetCenter()
		DB.compassPos = { math.floor(x + 0.5), math.floor(y + 0.5) }
		PlaceCompass()
	end)
	compass:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
		GameTooltip:SetText(L.COMPASS_TIP, 1, 1, 1)
		GameTooltip:Show()
	end)
	compass:SetScript("OnLeave", GameTooltip_Hide)
	PlaceCompass()
	return compass
end

do
	-- Mientras EasyFind GPS te guía por la ruta, la brújula no se ve (una sola guía en
	-- pantalla), pero Bridge sigue viendo cuándo llegas a cada parada, como hace la brújula.
	local arrivalWatch = CreateFrame("Frame")
	arrivalWatch:Hide()
	arrivalWatch:SetScript("OnUpdate", function(self, elapsed)
		self.wait = (self.wait or 0) - elapsed
		if self.wait > 0 then return end
		self.wait = 0.1
		if HasGPS() or CorpseStop() then return end -- tu cadáver va primero y no se "alcanza"
		local index, stop = NextStopIndex()
		local targetIndex, target = Destination()
		if target then index, stop = targetIndex, target end
		if not stop then self:Hide() return end
		local d = DistanceTo(stop)
		if d and d <= ARRIVE_YARDS then ArriveAt(index) end
	end)

	-- Se muestra cuando está activada y quedan paradas por alcanzar
	function UpdateCompassShown()
		if not DB then return end
		local leading = EasyFindGPS.Leading and EasyFindGPS.Leading()
		-- Con un destino elegido (modo TomTom) se muestra aunque esté desactivada
		if not leading and ((DB.showCompass and (CorpseStop() or NextStopIndex())) or Destination()) then
			CreateCompass().wait = 0
			compass:Show()
		elseif compass then
			compass:Hide()
		end
		if leading and (NextStopIndex() or Destination()) then arrivalWatch:Show() else arrivalWatch:Hide() end
	end
end


---------------------------------------------------------------------------
-- Minimapa: las paradas también se ven al ir caminando.
-- Solo sin AzerothGPS (con él, ya las dibuja él en su minimapa).
---------------------------------------------------------------------------

-- Diámetro en yardas que abarca el minimapa en cada nivel de zoom (0 = más alejado)
-- (Bloque del minimapa: fuera queda StartMinimapPins.)
local StartMinimapPins
do
	local MINIMAP_YARDS = {
		outdoor = { [0] = 466 + 2 / 3, 400, 333 + 1 / 3, 266 + 2 / 3, 200, 133 + 1 / 3 },
		indoor = { [0] = 300, 240, 180, 120, 80, 50 },
	}
	local MINI_SIZE = 18
	local miniPins = {}

	local function MiniPin(i)
		local pin = miniPins[i]
		if pin then return pin end
		pin = CreateFrame("Frame", nil, Minimap)
		pin:SetSize(MINI_SIZE, MINI_SIZE)
		pin.Icon = pin:CreateTexture(nil, "ARTWORK")
		pin.Icon:SetTexture(PIN_TEXTURE)
		pin.Icon:SetSize(MINI_SIZE, MINI_SIZE)
		-- Igual que en el mapa: la punta del pin cae en el punto de la parada
		pin.Icon:SetPoint("CENTER", 0, MINI_SIZE * 13 / 28)
		pin.Label = pin:CreateFontString(nil, "OVERLAY")
		pin.Label:SetFont(STANDARD_TEXT_FONT, 8, "OUTLINE")
		pin.Label:SetTextColor(1, 1, 1)
		pin.Label:SetPoint("CENTER", pin.Icon, "CENTER", 0, 0)
		-- Solo el ratón por encima (tooltip); los clics siguen yendo al minimapa
		if pin.SetMouseClickEnabled then
			pin:SetMouseClickEnabled(false)
			pin:SetMouseMotionEnabled(true)
		else
			pin:EnableMouse(true)
		end
		pin:SetHitRectInsets(3, 3, -7, MINI_SIZE / 2)
		pin:SetScript("OnEnter", function(self)
			local st = self.stop
			if not st then return end
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(st.name or "?", 1, 0.82, 0)
			if st.desc then GameTooltip:AddLine(st.desc, 0.9, 0.9, 0.9, true) end
			if st.reached then GameTooltip:AddLine(L.REACHED_TIP, 0.6, 0.6, 0.6) end
			local d = DistanceTo(st)
			if d then GameTooltip:AddLine(FormatDistance(d), 1, 1, 1) end
			GameTooltip:Show()
		end)
		pin:SetScript("OnLeave", GameTooltip_Hide)
		miniPins[i] = pin
		return pin
	end

	local function HideMiniPins(from)
		for i = from or 1, #miniPins do miniPins[i]:Hide() end
	end

	local function UpdateMinimapPins()
		if not DB or HasGPS() or not DB.showPins or not Minimap:IsVisible() then
			HideMiniPins()
			return
		end
		local px, py, _, instance = UnitPosition("player")
		if not px then HideMiniPins() return end
		local zoom = Minimap:GetZoom() or 0
		local sizes = (IsIndoors and IsIndoors()) and MINIMAP_YARDS.indoor or MINIMAP_YARDS.outdoor
		local radius = (sizes[zoom] or sizes[0]) / 2
		local halfW, halfH = Minimap:GetWidth() / 2, Minimap:GetHeight() / 2
		local rotate = GetCVar("rotateMinimap") == "1"
		local facing = rotate and GetPlayerFacing and GetPlayerFacing() or 0
		local cosF, sinF = math.cos(-facing), math.sin(-facing)
		local square = GetMinimapShape and GetMinimapShape() == "SQUARE"
		local shown = 0
		for i, st in ipairs(Stops()) do
			if st.wx and st.cont == instance and not st.corpse then
				-- En coordenadas de mundo, x es el norte e y el oeste
				local east, north = py - st.wy, st.wx - px
				if rotate then
					east, north = east * cosF - north * sinF, east * sinF + north * cosF
				end
				local x, y = east / radius, north / radius
				-- Las que caen fuera se quedan en el borde, señalando hacia dónde están
				local edge = false
				if square then
					local m = math.max(math.abs(x), math.abs(y))
					if m > 1 then x, y, edge = x / m, y / m, true end
				else
					local m = math.sqrt(x * x + y * y)
					if m > 0.95 then x, y, edge = x / m * 0.95, y / m * 0.95, true end
				end
				shown = shown + 1
				local pin = MiniPin(shown)
				pin.stop = st
				ApplyLook(pin.Icon, pin.Label, st, i)
				pin:SetAlpha(edge and 0.6 or 1)
				pin:SetFrameLevel(Minimap:GetFrameLevel() + 5 + (#Stops() - i))
				pin:ClearAllPoints()
				pin:SetPoint("CENTER", Minimap, "CENTER", x * halfW, y * halfH)
				pin:Show()
			end
		end
		HideMiniPins(shown + 1)
	end

	function StartMinimapPins()
		if not Minimap then return end
		local driver = CreateFrame("Frame")
		local wait = 0
		driver:SetScript("OnUpdate", function(_, elapsed)
			wait = wait - elapsed
			if wait > 0 then return end
			wait = 0.05
			UpdateMinimapPins()
		end)
	end
end


---------------------------------------------------------------------------
-- Tu cadáver: al liberar el espíritu se pone en la Ruta temporal (y delante de la ruta
-- elegida para la brújula y AzerothGPS), y se quita al resucitar
---------------------------------------------------------------------------

-- (Bloque del cadáver: fuera queda StartCorpseWatch.)
local StartCorpseWatch
do
	local deathSpot -- dónde moriste: { mapID, x, y }

	local function RememberDeathSpot()
		deathSpot = nil
		local mapID = C_Map.GetBestMapForUnit("player")
		local pos = mapID and C_Map.GetPlayerMapPosition(mapID, "player")
		if pos then
			local x, y = pos:GetXY()
			if x and x > 0 then deathSpot = { mapID, x, y } end
		end
	end

	-- Si no lo apuntamos al morir (p. ej. al entrar ya como fantasma), se lo preguntamos al juego
	local function CorpseSpot()
		if deathSpot then return unpack(deathSpot) end
		if not (C_DeathInfo and C_DeathInfo.GetCorpseMapPosition) then return end
		local mapID = C_Map.GetBestMapForUnit("player")
		while mapID do
			local pos = C_DeathInfo.GetCorpseMapPosition(mapID)
			if pos then
				local x, y = pos:GetXY()
				if x and x > 0 then return mapID, x, y end
			end
			local info = C_Map.GetMapInfo(mapID)
			mapID = info and info.parentMapID ~= 0 and info.parentMapID or nil
		end
	end

	-- Quita tu cadáver de donde esté (en la Ruta temporal; en datos antiguos, de cualquier ruta)
	local function RemoveCorpseStop()
		local removed = false
		for _, route in ipairs(DB.routes) do
			for i = #route.stops, 1, -1 do
				local st = route.stops[i]
				if st.corpse then
					local public = PublicStop(st)
					table.remove(route.stops, i)
					Fire("STOP_REMOVED", public)
					removed = true
				end
			end
		end
		if removed then
			RebuildRoute()
			RefreshPins()
		end
	end

	local function AddCorpseStop()
		RemoveCorpseStop()
		local mapID, x, y = CorpseSpot()
		if not mapID then return end -- p. ej. dentro de una mazmorra
		local zMap, zx, zy = ToZone(mapID, x, y)
		zMap, zx, zy = zMap or mapID, zx or x, zy or y
		local info = C_Map.GetMapInfo(zMap)
		local zoneName = info and info.name or "?"
		local cont, wx, wy = ToWorld(zMap, zx, zy)
		local stop = {
			id = NewStopId(), name = L.CORPSE, zone = zoneName, mapID = zMap, x = zx, y = zy,
			cont = cont, wx = wx, wy = wy, corpse = true, source = "Bridge",
			line = string.format("/way %s %.1f %.1f %s", zoneName, zx * 100, zy * 100, L.CORPSE),
		}
		-- En la Ruta temporal, el primero. La brújula y AzerothGPS lo ponen delante de la ruta
		-- elegida: primero recuperas el cuerpo, luego sigue la ruta que tenías.
		table.insert(EnsureTemporaryRoute().stops, 1, stop)
		RebuildRoute()
		RefreshPins()
		Print(L.CORPSE_ADDED)
		Fire("STOP_ADDED", PublicStop(stop))
	end

	local function OnDeathEvent(event)
		if not DB then return end
		if event == "PLAYER_DEAD" then
			RememberDeathSpot()
		elseif event == "PLAYER_ALIVE" then
			-- Se dispara al liberar el espíritu (ya eres fantasma)
			-- y también si te resucitan sin haberlo liberado
			if UnitIsGhost("player") then AddCorpseStop() else RemoveCorpseStop(); deathSpot = nil end
		elseif event == "PLAYER_UNGHOST" then
			RemoveCorpseStop()
			deathSpot = nil
		end
	end

	function StartCorpseWatch()
		-- No se guarda entre sesiones: si entras siendo fantasma, se vuelve a poner
		for _, route in ipairs(DB.routes) do
			for i = #route.stops, 1, -1 do
				if route.stops[i].corpse then table.remove(route.stops, i) end
			end
		end
		if UnitIsGhost("player") then C_Timer.After(2, AddCorpseStop) end
		local ev = CreateFrame("Frame")
		ev:RegisterEvent("PLAYER_DEAD")
		ev:RegisterEvent("PLAYER_ALIVE")
		ev:RegisterEvent("PLAYER_UNGHOST")
		ev:SetScript("OnEvent", function(_, event) OnDeathEvent(event) end)
	end
end


---------------------------------------------------------------------------
-- EasyFind GPS (opcional, DB.easyFindGPS): con su API pública (EasyFind.API, acciones
-- "gps") le mandamos lo que queda de la ruta elegida como un solo viaje, tu cadáver
-- primero, y él calcula el camino y guía. Le llegan todas las paradas.
-- Solo se le vuelve a mandar si cambia algo más que las primeras paradas ya alcanzadas:
-- esas ya las deja atrás él solo al llegar. Si pones una ruta tuya en EasyFind, Bridge no
-- la toca hasta que cambie la suya; y solo borra la de EasyFind si era la que le mandó.
-- EasyFind guarda su ruta al recargar o salir del juego: Bridge también guarda lo que le
-- mandó (DB.easyFindSent, de cada personaje) y, si al entrar EasyFind sigue llevándolo,
-- no se lo vuelve a mandar (calcular una ruta grande lleva segundos).
---------------------------------------------------------------------------

do
	local sent         -- claves de las paradas que le mandamos la última vez
	local ours = false -- la ruta que lleva EasyFind es la que le mandamos
	local expecting    -- lo mandado, hasta que EasyFind diga que tiene la ruta
	local clearing = false
	local pending = false
	local BIG_TRIP = 10 -- paradas a partir de las que se avisa en el chat

	local function Api()
		local api = type(EasyFind) == "table" and EasyFind.API
		if type(api) ~= "table" or type(api.CallAction) ~= "function" or type(api.HasAction) ~= "function" then return end
		local ok, has = pcall(api.HasAction, "gps", "navigateTrip")
		if ok and has then return api end
	end

	function EasyFindGPS.Available()
		return Api() ~= nil
	end

	-- Lo que EasyFind debería llevar: tu cadáver, y el destino elegido (modo TomTom) o lo
	-- que queda de la ruta
	local function Wanted()
		local list = {}
		local corpse = CorpseStop()
		if corpse then list[1] = corpse end
		local _, target = Destination()
		if target then
			list[#list + 1] = target
			return list
		end
		for _, st in ipairs(Stops()) do
			if not st.reached and not st.corpse then list[#list + 1] = st end
		end
		return list
	end

	local function Key(st)
		return string.format("%s:%s:%.4f:%.4f", tostring(st.id), tostring(st.mapID), st.x or 0, st.y or 0)
	end

	-- ¿keys es lo mandado sin algunas de las primeras, y todas esas alcanzadas (o tu
	-- cadáver, al resucitar)? Si alguna se ha quitado, hay que mandar la ruta otra vez.
	local function OnlyReached(keys)
		if not sent or #keys == 0 or #keys > #sent then return false end
		local off = #sent - #keys
		for i = 1, #keys do
			if keys[i] ~= sent[i + off] then return false end
		end
		local reached = {}
		for _, st in ipairs(Stops()) do
			if st.reached then reached[Key(st)] = true end
		end
		for i = 1, off do
			if sent[i] ~= sent.corpse and not reached[sent[i]] then return false end
		end
		return true
	end

	-- ¿Es la ruta nuestra? Se guarda para la próxima sesión (o se olvida)
	local function SetOurs(dest)
		local was = ours
		ours = dest ~= nil
		DB.easyFindSent = dest and sent and {
			keys = sent, name = dest.name, mapID = dest.mapID, x = dest.x, y = dest.y,
		} or nil
		if ours ~= was then UpdateCompassShown() end -- la brújula se va o vuelve
	end

	-- ¿EasyFind GPS te guía por la ruta de Bridge? (entonces la brújula no se ve)
	function EasyFindGPS.Leading()
		return DB and DB.easyFindGPS and ours or false
	end

	-- ¿dest es el destino final (nombre y mapa) de lo último que le mandamos? En campos de
	-- EasyFindGPS y no como locales: el archivo está en el límite de 200 locales.
	function EasyFindGPS.IsLast(dest)
		local last = EasyFindGPS.last
		return last ~= nil and type(dest) == "table" and dest.name == last.name and dest.mapID == last.mapID
	end

	local function Clear(api)
		local ok, current = pcall(api.CallAction, "gps", "destination")
		if ours or (ok and EasyFindGPS.IsLast(current)) then
			clearing = true
			pcall(api.CallAction, "gps", "clear")
			clearing = false
		end
		SetOurs(nil)
		-- Un cálculo nuestro aún en marcha: EasyFind no deja pararlo, así que se borra en
		-- cuanto termine (si no, enseñaría la ruta que acabas de quitar)
		if expecting then expecting.cancel = true end
	end

	-- Al entrar: si EasyFind sigue llevando lo que le mandamos, se da por mandado
	local function Restore(api)
		local saved = DB.easyFindSent
		if not (DB.easyFindGPS and type(saved) == "table" and type(saved.keys) == "table") then
			DB.easyFindSent = nil
			return
		end
		local ok, dest = pcall(api.CallAction, "gps", "destination")
		local same = ok and type(dest) == "table" and dest.name == saved.name and dest.mapID == saved.mapID
			and math.abs((dest.x or 0) - (saved.x or 0)) < 0.001 and math.abs((dest.y or 0) - (saved.y or 0)) < 0.001
		if same then
			sent, ours = saved.keys, true
			EasyFindGPS.last = { name = saved.name, mapID = saved.mapID }
			UpdateCompassShown()
		else
			DB.easyFindSent = nil
		end
	end

	local function Send()
		pending = false
		local api = Api()
		if not api then return end
		if not DB.easyFindGPS then
			Clear(api)
			sent = nil
			return
		end
		local list = Wanted()
		local keys = {}
		for i, st in ipairs(list) do
			keys[i] = Key(st)
			if st.corpse then keys.corpse = keys[i] end
		end
		if OnlyReached(keys) then
			sent = keys
			if DB.easyFindSent then DB.easyFindSent.keys = keys end
			return
		end
		sent = keys
		if #list == 0 then
			Clear(api)
			return
		end
		local trip = {}
		for i, st in ipairs(list) do
			-- Sin su sonido de llegada: el aviso es el de Bridge
			trip[i] = { name = st.name or "?", mapID = st.mapID, x = st.x, y = st.y, quietArrival = true }
		end
		-- La ruta anterior fuera mientras se calcula la nueva (si no, se queda en gris)
		local okDest, current = pcall(api.CallAction, "gps", "destination")
		if okDest and current then
			clearing = true
			pcall(api.CallAction, "gps", "clear")
			clearing = false
		end
		expecting = { count = #trip, names = {}, t = debugprofilestop() }
		EasyFindGPS.last = { name = trip[#trip].name, mapID = trip[#trip].mapID }
		for _, d in ipairs(trip) do expecting.names[d.name] = true end
		-- Las rutas grandes tardan unos segundos: se avisa (las pequeñas salen casi al momento)
		if #trip >= BIG_TRIP then Print(L.EASYFIND_PLANNING:format(#trip)) end
		local ok, planned = pcall(api.CallAction, "gps", "navigateTrip", trip, { quiet = true })
		if not (ok and planned) then
			expecting = nil
			Print(L.EASYFIND_FAILED)
		end
	end

	-- Muchos cambios seguidos (llegar, quitar varias...): se manda una sola vez
	function EasyFindGPS.Sync()
		if pending or not DB then return end
		pending = true
		C_Timer.After(0.3, Send)
	end

	-- Activar o desactivar la opción: se manda todo otra vez (o se borra la nuestra)
	function EasyFindGPS.Toggle()
		DB.easyFindGPS = not DB.easyFindGPS
		sent = nil
		if DB.easyFindGPS then DB.easyFindSent = nil end
		Print(DB.easyFindGPS and L.EASYFIND_ON or L.EASYFIND_OFF)
		EasyFindGPS.Sync()
	end

	-- Sus eventos: saber si la ruta que lleva es la nuestra
	function EasyFindGPS.Start()
		local api = Api()
		if not (api and type(api.On) == "function") then return end
		pcall(api.On, "gps", "routeStarted", function(dest)
			local name = type(dest) == "table" and dest.name
			if expecting and expecting.cancel then
				-- Termina un cálculo que ya no queríamos: fuera
				local mine = name and expecting.names[name]
					and (debugprofilestop() - expecting.t) / 1000 < 60 -- un minuto como mucho
				expecting = nil
				if mine then
					clearing = true
					pcall(api.CallAction, "gps", "clear")
					clearing = false
					SetOurs(nil)
					return
				end
			end
			if expecting and name and expecting.names[name] then
				SetOurs(dest)
				local secs = (debugprofilestop() - expecting.t) / 1000
				if expecting.count >= BIG_TRIP then
					Print(L.EASYFIND_READY:format(secs))
				elseif DB.debug then
					Print(L.DEBUG_EASYFIND_PLANNED:format(expecting.count, secs))
				end
			elseif not expecting and DB.easyFindGPS and sent and #sent > 0 and EasyFindGPS.IsLast(dest) then
				SetOurs(dest) -- EasyFind recalcula la nuestra (cambio de salida, de paradas...)
			else
				SetOurs(nil) -- una ruta tuya en EasyFind
			end
			expecting = nil
		end)
		pcall(api.On, "gps", "routeCleared", function()
			if not clearing then
				SetOurs(nil)
				expecting = nil
			end
		end)
		Restore(api)
		EasyFindGPS.Sync()
	end
end

---------------------------------------------------------------------------
-- Paradas compartidas por otros jugadores que tienen Bridge
---------------------------------------------------------------------------

-- (Bloque de compartir: fuera queda StartSharing.)
local StartSharing
do
	local SHARE_PREFIX = "Bridge"

	local function OnSharedStop(text, sender)
		local version, mapID, x, y, name = strsplit("\t", text, 5)
		if version ~= "1" then return end
		mapID, x, y = tonumber(mapID), tonumber(x), tonumber(y)
		if not (mapID and x and y) then return end
		local info = C_Map.GetMapInfo(mapID)
		if not info then return end
		name = (name and name ~= "") and name or info.name
		local who = Ambiguate and Ambiguate(sender, "short") or sender
		StaticPopupDialogs.BRIDGE_SHARED_STOP = StaticPopupDialogs.BRIDGE_SHARED_STOP or {
			text = L.SHARED_ASK,
			button1 = L.SHARED_ADD,
			button2 = L.SHARED_IGNORE,
			OnAccept = function(_, data)
				AddStop(data.mapID, data.x, data.y, data.name, false, false, { source = data.who })
			end,
			timeout = 60,
			whileDead = true,
			hideOnEscape = true,
			preferredIndex = 3,
		}
		local label = name == info.name and name or string.format("%s (%s)", name, info.name)
		StaticPopup_Show("BRIDGE_SHARED_STOP", who, label,
			{ mapID = mapID, x = x, y = y, name = name, who = who })
	end

	-- Rutas enteras compartidas (ShareRoute). Solo duran la sesión: no se guardan.
	local incoming = {}  -- [remitente .. id] = { total, got, parts }
	local shares = {}    -- [id] = { name, desc, stops, who, route (si ya se guardó) }
	local latest = {}    -- [remitente] = la última ruta completa que mandó

	local function ParseRoute(data)
		local header, rest = data:match("^([^\n]*)\n?(.*)$")
		local name, desc, flags = strsplit("\t", header or "", 3)
		name = CleanName(name)
		if not name then return end
		local stops = {}
		for line in rest:gmatch("[^\n]+") do
			local mapID, x, y, stopName, stopDesc = strsplit("\t", line, 5)
			mapID, x, y = tonumber(mapID), tonumber(x), tonumber(y)
			if not (mapID and x and y and x >= 0 and x <= 1 and y >= 0 and y <= 1) then return end
			if not C_Map.GetMapInfo(mapID) then return end
			table.insert(stops, { mapID = mapID, x = x, y = y, name = CleanName(stopName), desc = CleanName(stopDesc) })
			if #stops > 100 then return end
		end
		if #stops == 0 then return end
		return { name = name, desc = CleanName(desc), stops = stops, circular = flags == "circular" or nil }
	end

	local function OnRouteChunk(text, sender)
		local _, id, seq, total, chunk = strsplit("\t", text, 5)
		seq, total = tonumber(seq), tonumber(total)
		if not (id and seq and total and chunk) or total < 1 or total > 60 or seq < 1 or seq > total then return end
		local key = sender .. id
		local t = incoming[key]
		if not t or t.total ~= total then
			t = { total = total, got = 0, parts = {} }
			incoming[key] = t
		end
		if not t.parts[seq] then
			t.parts[seq] = chunk
			t.got = t.got + 1
		end
		if t.got < t.total then return end
		incoming[key] = nil
		local route = ParseRoute(table.concat(t.parts))
		if not route then return end -- incompleta o mal formada: se ignora
		route.who = Ambiguate and Ambiguate(sender, "short") or sender
		shares[id] = route
		latest[Ambiguate and Ambiguate(sender, "none") or sender] = id
	end

	-- Guardar la ruta compartida al pulsar su enlace (ruta guardada privada, sin elegirla)
	local function SaveShared(id)
		local data = shares[id]
		if not data then
			Print(L.ROUTE_SHARE_GONE)
			return
		end
		if data.route then
			for _, route in ipairs(AllRoutes()) do
				if route == data.route then
					Print(L.ROUTE_SHARE_ALREADY:format(route.name or "?"))
					return
				end
			end
		end
		local route = NewRoute(UniqueRouteName(data.name))
		route.desc, route.circular = data.desc, data.circular
		for _, st in ipairs(data.stops) do
			AddStop(st.mapID, st.x, st.y, st.name, false, false,
				{ source = data.who, silent = true, route = route, description = st.desc })
		end
		data.route = route
		if managerFrame then managerFrame.selectedRouteId = route.id end
		RefreshPins()
		Print(L.ROUTE_SHARE_SAVED:format(route.name, data.who))
	end

	-- Quien tiene Bridge ve la línea del chat como un enlace, sin el texto de descarga
	-- (También la que envías al susurrar: ahí 'author' es a quién se la mandas.)
	local function ChatFilter(_, event, msg, author, ...)
		if type(msg) ~= "string" or msg:sub(1, 9) ~= "[Bridge] " or not author then return false end
		local from = event == "CHAT_MSG_WHISPER_INFORM" and UnitName("player") or author
		local id = latest[Ambiguate and Ambiguate(from, "none") or from]
		local data = id and shares[id]
		if not data or not msg:find(ChatRouteName(data.name), 1, true) then return false end
		local link = L.ROUTE_LINK_LINE:format(string.format("|cff71d5ff|Haddon:bridge:%s|h[%s]|h|r",
			id, L.ROUTE_LINK:format(ChatRouteName(data.name), #data.stops)))
		return false, link, author, ...
	end

	local lastClick
	local function OnLinkClick(link)
		local id = type(link) == "string" and link:match("^addon:bridge:(%w+)")
		if not id then return end
		-- Puede llegar por dos caminos a la vez: solo una vez por clic
		local now = GetTime()
		if lastClick and lastClick.id == id and now - lastClick.at < 0.3 then return end
		lastClick = { id = id, at = now }
		SaveShared(id)
	end

	function StartSharing()
		if not (C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix) then return end
		C_ChatInfo.RegisterAddonMessagePrefix(SHARE_PREFIX)
		local ev = CreateFrame("Frame")
		ev:RegisterEvent("CHAT_MSG_ADDON")
		ev:SetScript("OnEvent", function(_, _, prefix, text, _, sender)
			if prefix ~= SHARE_PREFIX or not DB or type(text) ~= "string" then return end
			-- Las rutas que compartes tú también te llegan: tu línea del chat sale como enlace
			if text:sub(1, 2) == "R\t" then
				OnRouteChunk(text, sender or "?")
				return
			end
			-- Las paradas que mandas tú también te llegan: las ignoramos
			local me = UnitName("player")
			if sender == me or (Ambiguate and Ambiguate(sender or "", "none") == me) then return end
			OnSharedStop(text, sender or "?")
		end)
		if ChatFrame_AddMessageEventFilter then
			for _, event in ipairs({ "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER", "CHAT_MSG_RAID",
				"CHAT_MSG_RAID_LEADER", "CHAT_MSG_INSTANCE_CHAT", "CHAT_MSG_INSTANCE_CHAT_LEADER",
				"CHAT_MSG_BATTLEGROUND", "CHAT_MSG_BATTLEGROUND_LEADER", "CHAT_MSG_GUILD", "CHAT_MSG_WHISPER", "CHAT_MSG_WHISPER_INFORM" }) do
				pcall(ChatFrame_AddMessageEventFilter, event, ChatFilter)
			end
		end
		-- Clic en el enlace: el juego avisa a los addons de los enlaces "addon:"; por si este
		-- cliente no lo hace, también enganchamos SetItemRef
		if EventRegistry and EventRegistry.RegisterCallback then
			EventRegistry:RegisterCallback("SetItemRef", function(_, link) OnLinkClick(link) end, {})
		end
		if SetItemRef then hooksecurefunc("SetItemRef", OnLinkClick) end
	end
end

---------------------------------------------------------------------------
-- MapScout: tus rutas y paradas en su búsqueda (proveedor "bridge", @bridge). Un
-- resultado por ruta (en su primera parada) y otro por parada, de las rutas guardadas
-- (privadas y compartidas); la Ruta temporal no (cambia cada vez que se establece una
-- ruta: sus paradas solo estorbarían) ni tu cadáver. MapScout se encarga de buscar, ordenar y mostrar. Si MapScout cambia o
-- falla, Bridge sigue igual (llamadas protegidas).
---------------------------------------------------------------------------

do
	local provider, pending
	local ROUTE_ICON = "Interface\\AddOns\\Bridge\\Media\\icon"
	local STOP_ICON = "Interface\\AddOns\\Bridge\\Media\\pin"

	-- Cada ruta guardada es un resultado que MapScout enseña como grupo (points, MapScout
	-- 1.2): sus paradas, por su nombre y en su orden. La ruta elegida en el mapa sale
	-- desplegada y por delante (más peso); las demás, plegadas con +. Se encuentran también
	-- por el nombre de sus paradas. Cada parada lleva su id ("s<ruta>:<parada>"), para
	-- iluminarla y hacerla parpadear. La Ruta temporal solo sale si es la elegida.
	local function Entries()
		local CHOSEN_WEIGHT = 0.9 -- (aquí dentro por el límite de 200 locales)
		local list = {}
		local chosen = ChosenRoute()
		-- MapScout antes de la 1.1 no conoce points (ni RegisterResultAction, de la misma
		-- versión): se le manda cada parada suelta, como antes de la 3.4
		local api = MapScoutAPI
		local old = not (type(api) == "table" and type(api.RegisterResultAction) == "function")
		for _, route in ipairs(AllRoutes()) do
			local stops = {}
			for _, st in ipairs((route.quick and route ~= chosen) and {} or route.stops) do
				if not st.corpse and st.mapID and st.x and st.y then table.insert(stops, st) end
			end
			local first = stops[1]
			if first then
				local isChosen = route == chosen
				local keywords = route.desc and { route.desc } or {}
				local points = {}
				for i, st in ipairs(stops) do
					table.insert(keywords, st.name or "")
					if st.desc then table.insert(keywords, st.desc) end
					points[i] = {
						id = "s" .. tostring(route.id) .. ":" .. tostring(st.id), name = st.name or "?",
						subtitle = string.format("%s · %d/%d", route.name or "?", i, #stops), icon = STOP_ICON,
						mapID = st.mapID, x = st.x, y = st.y,
					}
				end
				table.insert(list, {
					id = "r" .. tostring(route.id), name = route.name or "?",
					subtitle = (#stops == 1 and L.MAPSCOUT_ROUTE_ONE or L.MAPSCOUT_ROUTE):format(#stops),
					keywords = old and (route.desc and { route.desc } or nil) or keywords, icon = ROUTE_ICON,
					points = not old and points or nil, unfolded = not old and isChosen or nil,
					weight = isChosen and CHOSEN_WEIGHT or nil,
					mapID = first.mapID, x = first.x, y = first.y,
				})
				if old then
					for i, point in ipairs(points) do
						local st = stops[i]
						local stopKeywords = { route.name or "" }
						if st.desc then table.insert(stopKeywords, st.desc) end
						point.keywords, point.weight = stopKeywords, isChosen and CHOSEN_WEIGHT or nil
						table.insert(list, point)
					end
				end
			end
		end
		return list
	end

	local function Push()
		pending = false
		if not (provider and DB) then return end
		local ok, enabled = pcall(provider.IsEnabled, provider)
		if ok and enabled then pcall(provider.SetEntries, provider, Entries()) end
	end

	-- Tras cada cambio en rutas o paradas: como mucho una vez por segundo
	function MapScoutLink.Sync()
		if not provider or pending then return end
		pending = true
		C_Timer.After(1, Push)
	end

	-- Pasar el ratón por una parada (mapa, Gestionar rutas) resalta en la lista de MapScout,
	-- si está abierta, su resultado: el de la propia parada o, si no sale, el sitio de ahí
	-- (un buzón, una veta). MapScoutAPI:HighlightPlace es de MapScout 1.1: sin ella, nada.
	local lit = false
	local function RouteOf(stop)
		for _, route in ipairs(AllRoutes()) do
			for _, st in ipairs(route.stops) do
				if st == stop then return route end
			end
		end
	end

	function MapScoutLink.Highlight(stop)
		local api = MapScoutAPI
		if not (stop and not stop.corpse and stop.mapID and stop.x and stop.y and type(api) == "table"
			and type(api.HighlightPlace) == "function") then return end
		local route = RouteOf(stop)
		local opts = route and { provider = "bridge", id = "s" .. tostring(route.id) .. ":" .. tostring(stop.id) } or nil
		local ok, found = pcall(api.HighlightPlace, stop.mapID, stop.x, stop.y, opts)
		lit = ok and found == true
	end

	-- Solo apaga lo que encendió Bridge
	function MapScoutLink.Clear()
		local api = MapScoutAPI
		if not lit or type(api) ~= "table" or type(api.ClearHighlight) ~= "function" then return end
		lit = false
		pcall(api.ClearHighlight)
	end

	-- Al revés: el ratón sobre un resultado de MapScout enciende las paradas de la ruta
	-- elegida que hay en ese sitio (en el mapa y el minimapa): la propia parada si el
	-- resultado es de Bridge, todas las de una ruta, o las que estén a LIGHT_YARDS de su
	-- punto o de alguno de sus puntos (una veta, una hierba). La ruta no cambia.
	local LIGHT_YARDS = 10

	local function LitBy(result)
		local lit = {}
		local id = type(result.id) == "string" and result.id or ""
		if result.provider == "bridge" and id ~= "" then
			local routeId, stopId = id:match("^s(.-):(.+)$")
			routeId = routeId or id:match("^r(.+)$")
			for _, route in ipairs(AllRoutes()) do
				if tostring(route.id) == routeId then
					for _, st in ipairs(route.stops) do
						if not stopId or tostring(st.id) == stopId then lit[st] = true end
					end
				end
			end
			return lit
		end
		local points = {}
		local function Add(mapID, x, y)
			if not (mapID and x and y) then return end
			local cont, wx, wy = ToWorld(mapID, x, y)
			if cont then points[#points + 1] = { cont, wx, wy } end
		end
		Add(result.mapID, result.x, result.y)
		for _, list in ipairs(type(result.spots) == "table" and result.spots or {}) do
			local p = type(list.points) == "table" and list.points or {}
			for i = 1, #p - 1, 2 do Add(list.mapID, p[i], p[i + 1]) end
		end
		local max = LIGHT_YARDS * LIGHT_YARDS
		for _, st in ipairs(Stops()) do
			if st.wx and not st.corpse then
				for _, p in ipairs(points) do
					local dx, dy = p[2] - st.wx, p[3] - st.wy
					if p[1] == st.cont and dx * dx + dy * dy <= max then
						lit[st] = true
						break
					end
				end
			end
		end
		return lit
	end

	-- Los pines del mapa se pintan otra vez (los del minimapa ya se repintan solos)
	local function Relight(lit)
		MapScoutLink.lit = lit
		for map in pairs(activePins) do
			for _, pin in EachBridgePin(map) do pin:SetHighlighted(false) end
		end
	end

	-- En el menú del clic derecho de cualquier resultado de MapScout con sitio (no los de
	-- Bridge, que ya son paradas). RegisterResultAction es de MapScout 1.1.
	-- * "Establecer ruta", como el de Questie: la Ruta temporal se queda solo con ese
	--   sitio (tu cadáver se queda) y se elige en el mapa.
	-- * "Añadir a ruta ▸": una entrada por ruta guardada; la parada va al final de esa
	--   ruta, con el nombre del resultado. Sin rutas guardadas no sale.
	-- Un resultado con varios puntos (una veta o una hierba: spots; una criatura con
	-- varias zonas: areas) es un grupo en la lista de MapScout: estas dos van en cada uno
	-- de sus puntos, no en el grupo. En el grupo de una veta o una hierba va "Crear ruta
	-- de farmeo" (más abajo).
	-- Con un solo punto o zona, su punto más cercano a ti (en otro continente, el suyo).
	function MapScoutLink.PointCount(result)
		if type(result.spots) == "table" then
			local n = 0
			for _, list in ipairs(result.spots) do
				n = n + math.floor(#(type(list.points) == "table" and list.points or {}) / 2)
			end
			return n
		end
		return type(result.areas) == "table" and #result.areas or 1
	end

	local function PlaceOf(result)
		local lists = type(result.spots) == "table" and result.spots or type(result.areas) == "table" and result.areas
		local px, py, _, instance = UnitPosition("player")
		if lists and px then
			local bestMap, bestX, bestY, best
			for _, list in ipairs(lists) do
				local p = type(list.points) == "table" and list.points or {}
				for i = 1, #p - 1, 2 do
					local cont, wx, wy = ToWorld(list.mapID, p[i], p[i + 1])
					if cont == instance then
						local d = (wx - px) ^ 2 + (wy - py) ^ 2
						if not best or d < best then bestMap, bestX, bestY, best = list.mapID, p[i], p[i + 1], d end
					end
				end
			end
			if bestMap then return bestMap, bestX, bestY end
		end
		return result.mapID, result.x, result.y
	end

	local function IsPlace(result)
		if result.provider == "bridge" or MapScoutLink.PointCount(result) > 1 then return false end
		local mapID, x, y = PlaceOf(result)
		return mapID ~= nil and x ~= nil and y ~= nil
	end

	-- "Crear ruta de farmeo" en el grupo de una veta o una hierba: una ruta guardada
	-- nueva, circular, con todos sus puntos, ordenada en circuito corto (en segundo plano
	-- si es grande), como las de GatherMate2, y elegida en el mapa. Su nombre: el del
	-- resultado y la zona.
	function MapScoutLink.CreateFarmingRoute(result)
		local route, count = nil, 0
		for _, list in ipairs(result.spots or {}) do
			local p = type(list.points) == "table" and list.points or {}
			for i = 1, #p - 1, 2 do
				local zMap, zx, zy, zoneName = ToZone(list.mapID, p[i], p[i + 1])
				if zMap then
					if not route then
						route = NewRoute(UniqueRouteName(string.format("%s (%s)", result.name or "?", zoneName)))
						route.circular = true
					end
					local cont, wx, wy = ToWorld(zMap, zx, zy)
					table.insert(route.stops, {
						id = NewStopId(), name = result.name, zone = zoneName, mapID = zMap, x = zx, y = zy,
						cont = cont, wx = wx, wy = wy, source = "MapScout",
						line = string.format("/way %s %.1f %.1f %s", zoneName, zx * 100, zy * 100, result.name or "?"),
					})
					count = count + 1
				end
			end
		end
		if not route then return end
		-- Se elige en el mapa ya ordenada (una grande se ordena en segundo plano: se elige
		-- al terminar), para que los números y EasyFind GPS la reciban en su orden
		local sorted = Sorting.Sort(route, true, function()
			ChooseRoute(route)
			Print(L.MAPSCOUT_FARM_SORTED:format(route.name))
		end)
		if sorted == true then
			ChooseRoute(route)
			Print(L.MAPSCOUT_FARM_CREATED:format(route.name, count))
		else
			RefreshPins()
			Print(L.MAPSCOUT_FARM_SORTING:format(route.name, count))
		end
	end

	local function RouteActions(api)
		if type(api.RegisterResultAction) ~= "function" then return end
		pcall(api.RegisterResultAction, "bridge-farming-route", {
			text = L.MAPSCOUT_FARM_ROUTE,
			order = 30,
			IsAvailable = function(result)
				return result.provider ~= "bridge" and type(result.spots) == "table" and MapScoutLink.PointCount(result) > 1
			end,
			Run = MapScoutLink.CreateFarmingRoute,
		})
		pcall(api.RegisterResultAction, "bridge-set-route", {
			text = L.MAPSCOUT_SET_ROUTE,
			order = 10,
			icon = STOP_ICON, -- our pin on MapScout's cards (an older MapScout ignores it)
			IsAvailable = IsPlace,
			Run = function(result)
				local mapID, x, y = PlaceOf(result)
				AddStop(mapID, x, y, result.name, true, false, { source = "MapScout" })
			end,
		})
		pcall(api.RegisterResultAction, "bridge-add-to-route", {
			text = L.MAPSCOUT_ADD_TO_ROUTE,
			order = 20,
			IsAvailable = IsPlace,
			Submenu = function()
				local entries = {}
				for _, route in ipairs(DB and AllRoutes() or {}) do
					if not route.quick then
						entries[#entries + 1] = { text = route.name or "?", Run = function(result)
							local mapID, x, y = PlaceOf(result)
							AddStop(mapID, x, y, result.name, false, false, { route = route, source = "MapScout" })
						end }
					end
				end
				return entries
			end,
		})
	end

	local function Listen(api)
		RouteActions(api)
		if type(api.RegisterCallback) ~= "function" then return end
		pcall(api.RegisterCallback, "Bridge", "RESULT_HOVER", function(_, result)
			if DB and type(result) == "table" then Relight(LitBy(result)) end
		end)
		pcall(api.RegisterCallback, "Bridge", "RESULT_LEAVE", function()
			if next(MapScoutLink.lit) then Relight({}) end
		end)
		-- Elegir una parada de Bridge en la lista de MapScout: MapScout lleva el mapa allí
		-- y su pin parpadea, como al saltar a ella desde Gestionar rutas. Solo se ve si es
		-- de la ruta elegida (las demás no tienen pin). RESULT_CHOSEN es de MapScout 1.1.
		-- Con el botón "GPS" encendido, elegir un sitio (de un solo punto, no de Bridge)
		-- hace lo mismo que su "Establecer ruta": EasyFind GPS empieza a guiar allí. No un
		-- objeto (sources: sus vendedores y botines están en varios sitios).
		pcall(api.RegisterCallback, "Bridge", "RESULT_CHOSEN", function(_, result)
			if not (DB and type(result) == "table") then return end
			if result.provider ~= "bridge" then
				if DB.easyFindGPS and EasyFindGPS.Available() and IsPlace(result)
					and type(result.sources) ~= "table" and type(result.loadSources) ~= "function" then
					local mapID, x, y = PlaceOf(result)
					AddStop(mapID, x, y, result.name, true, false, { source = "MapScout" })
				end
				return
			end
			local routeId, stopId = (type(result.id) == "string" and result.id or ""):match("^s(.-):(.+)$")
			if not stopId then return end
			for _, route in ipairs(AllRoutes()) do
				if tostring(route.id) == routeId then
					for _, st in ipairs(route.stops) do
						if tostring(st.id) == stopId then
							-- Después de que el mapa cambie y los pines se pinten
							C_Timer.After(0.35, function() FlashStop(st) end)
							return
						end
					end
				end
			end
		end)
		-- Un sitio compartido desde MapScout ("Compartir con"): se mandan también sus
		-- datos de parada por el mismo canal, como al compartir una parada de Bridge, y
		-- a quien tenga Bridge le sale la pregunta de si la quiere. RESULT_SHARED es de
		-- MapScout 1.2: con una anterior, RegisterCallback devuelve false y no pasa nada.
		pcall(api.RegisterCallback, "Bridge", "RESULT_SHARED", function(_, _, place, channel, target)
			if type(place) == "table" and place.mapID and place.x and place.y and type(channel) == "string" then
				MapScoutLink.SendStopData(place, channel, target)
			end
		end)
	end

	function MapScoutLink.Start()
		local api = MapScoutAPI
		if provider or type(api) ~= "table" or type(api.RegisterProvider) ~= "function" then return end
		local ok, result = pcall(api.RegisterProvider, "bridge", {
			name = "Bridge",
			description = L.MAPSCOUT_DESC,
			icon = ROUTE_ICON,
			filter = "bridge",
			defaultEnabled = true,
			-- Al encenderlo (también al entrar): un fotograma después, ya con provider
			OnEnable = function() C_Timer.After(0, Push) end,
		})
		if ok and type(result) == "table" then provider = result end
		Listen(api)
	end
end

---------------------------------------------------------------------------
-- API pública: BridgeAPI (ver API.md)
---------------------------------------------------------------------------

local API = { version = 3 } -- 2: funciones de rutas; 3: elegir la ruta en el mapa
BridgeAPI = API

-- Eventos que se pueden escuchar con RegisterCallback
API.events = { "STOP_ADDED", "STOP_REMOVED", "STOP_CHANGED", "STOP_REACHED", "STOPS_REORDERED", "STOPS_CLEARED", "ACTIVE_ROUTE_CHANGED" }
local KNOWN_EVENTS = {}
for _, e in ipairs(API.events) do KNOWN_EVENTS[e] = true end

local function FindById(id)
	for i, st in ipairs(Stops()) do
		if st.id == id then return i, st end
	end
end

local function ValidPoint(mapID, x, y)
	return type(mapID) == "number" and type(x) == "number" and type(y) == "number"
		and x >= 0 and x <= 1 and y >= 0 and y <= 1
end

-- Añade una parada. x, y entre 0 y 1 (como C_Map). opts (opcional):
--   name = "texto", description = "texto" (sale en el tooltip),
--   exclusive = true (borra la ruta y deja solo esta),
--   source = "MiAddon", silent = true (no escribe en el chat).
-- Devuelve el id de la parada, o nil si no se pudo añadir.
function API.AddStop(mapID, x, y, opts)
	if not DB or not ValidPoint(mapID, x, y) then return nil end
	opts = type(opts) == "table" and opts or {}
	local stop = AddStop(mapID, x, y, opts.name, opts.exclusive, false, opts)
	return stop and stop.id
end

-- Borra la ruta y deja esta parada como única (como "Establecer ruta")
function API.RouteTo(mapID, x, y, opts)
	opts = type(opts) == "table" and opts or {}
	opts.exclusive = true
	return API.AddStop(mapID, x, y, opts)
end

function API.RemoveStop(id)
	local i = FindById(id)
	if not i then return false end
	RemoveStop(i)
	return true
end

function API.ClearStops()
	if DB then ClearStops() end
end

function API.RenameStop(id, name)
	local i = FindById(id)
	name = CleanName(name)
	if not (i and name) then return false end
	return RenameStop(i, name) or false
end

function API.MoveStop(id, mapID, x, y)
	local i = FindById(id)
	if not (i and ValidPoint(mapID, x, y)) then return false end
	return MoveStop(i, mapID, x, y) or false
end

-- Cambia la posición de una parada en la ruta (1 = la primera)
function API.ReorderStop(id, position)
	local i = FindById(id)
	if not (i and type(position) == "number") then return false end
	position = math.max(1, math.min(math.floor(position), #Stops()))
	if position == i then return true end
	return MoveStopTo(i, position) or false
end

function API.GetStop(id)
	local _, st = FindById(id)
	return PublicStop(st)
end

-- Todas las paradas, en el orden de la ruta (copias: cambiarlas no afecta a Bridge)
function API.GetStops()
	local list = {}
	if DB then
		for _, st in ipairs(Stops()) do table.insert(list, PublicStop(st)) end
	end
	return list
end

-- Abre el mapa del mundo en la parada y la hace parpadear
function API.ShowStop(id)
	local _, st = FindById(id)
	if not st then return false end
	NavigateToStop(st)
	return true
end

-- Distancia en yardas desde el jugador (nil si no se puede saber: otro continente,
-- mazmorra…)
function API.GetDistance(id)
	local _, st = FindById(id)
	return st and DistanceTo(st)
end

-- ¿Las paradas se convierten en ruta? (AzerothGPS instalado y cargado)
function API.HasAzerothGPS()
	return HasGPS()
end

-- Rutas (versiones 2 y 3 de la API). Las funciones de paradas actúan sobre la ruta elegida
-- en el mapa; estas dan acceso a las rutas y permiten elegir otra.
do
	-- Copia de una ruta para otros addons. selected: es la elegida en el mapa; temporary:
	-- es la Ruta temporal; loaded (obsoleto, versión 2): igual que selected
	local function PublicRoute(route)
		local count = 0
		for _, st in ipairs(route.stops) do
			if not st.corpse then count = count + 1 end
		end
		return {
			id = route.id, name = route.name, description = route.desc, count = count,
			shared = route.shared and true or false, temporary = route.quick == true,
			circular = route.circular == true,
			selected = route == ChosenRoute(), loaded = route == ChosenRoute(),
		}
	end

	local function FindSavedRouteById(id)
		for _, route in ipairs(AllRoutes()) do
			if route.id == id and not route.quick then return route end
		end
	end

	-- Las rutas guardadas, por orden alfabético
	function API.GetRoutes()
		local list = {}
		if not DB then return list end
		for _, route in ipairs(AllRoutes()) do
			if not route.quick then table.insert(list, PublicRoute(route)) end
		end
		return list
	end

	-- La ruta elegida en el mapa (también la Ruta temporal, con temporary = true); nil con
	-- "Ninguna"
	function API.GetSelectedRoute()
		local route = DB and ChosenRoute()
		if not route or route.none then return nil end
		return PublicRoute(route)
	end

	-- Elegir una ruta en el mapa (también la Ruta temporal): pasa a ser la que se sigue
	function API.SelectRoute(id)
		if not DB then return false end
		for _, route in ipairs(AllRoutes()) do
			if route.id == id then
				ChooseRoute(route)
				return true
			end
		end
		return false
	end

	-- Obsoleto (versión 2): la ruta guardada elegida en el mapa (nil si es la Ruta temporal).
	-- Ya no se cargan rutas, así que modified es siempre false.
	function API.GetLoadedRoute()
		local route = DB and ChosenRoute()
		if not route or route.quick or route.none then return nil end
		local public = PublicRoute(route)
		public.modified = false
		return public
	end

	-- Obsoleto (versión 2): ahora elige la ruta guardada en el mapa, como SelectRoute
	function API.LoadRoute(id)
		local route = DB and FindSavedRouteById(id)
		if not route then return false end
		ChooseRoute(route)
		return true
	end

	-- Crear una ruta guardada vacía, con descripción opcional. Devuelve su id (el nombre
	-- puede llevar " (2)" si ya existía)
	function API.CreateRoute(name, description)
		name = CleanName(name)
		if not (DB and name) then return nil end
		return CreateRoute(name, description).id
	end

	-- Reiniciar la ruta elegida: ninguna parada alcanzada, se vuelve a la primera
	function API.RestartRoute()
		if DB then RestartRoute(ChosenRoute()) end
	end
end

-- Avisos: fn(evento, parada) — parada es una copia (en STOPS_REORDERED y
-- STOPS_CLEARED no hay parada). 'owner' identifica a quien escucha (p. ej. el
-- nombre de tu addon); una sola función por dueño y evento.
function API.RegisterCallback(owner, event, fn)
	if owner == nil or not KNOWN_EVENTS[event] or type(fn) ~= "function" then return false end
	callbacks[event] = callbacks[event] or {}
	callbacks[event][owner] = fn
	return true
end

function API.UnregisterCallback(owner, event)
	if event then
		if callbacks[event] then callbacks[event][owner] = nil end
	else
		for _, list in pairs(callbacks) do list[owner] = nil end
	end
end

---------------------------------------------------------------------------
-- Comandos y arranque
---------------------------------------------------------------------------

SLASH_BRIDGE1 = "/bridge"

-- Los comandos van siempre en inglés, sea cual sea el idioma del juego
-- (Bloque del comando /bridge: no se usa nada de aquí fuera.)
do
	local ALIASES = {
		clear = "clear", markers = "markers", size = "size", button = "button",
		version = "version", diag = "diag", debug = "debug", copy = "copy", manage = "manage",
		import = "import", route = "route", newversion = "newversion",
	}

	-- /bridge route …: buscar una ruta guardada por su nombre (sin distinguir mayúsculas).
	-- Vale el nombre entero o un trozo, si solo coincide con una ruta. Devuelve la ruta, o
	-- nil y cuántas coinciden (0: ninguna; 2 o más: hay que precisar).
	local function FindSavedRoute(query)
		query = (query or ""):lower()
		if query == "" then return nil, 0 end
		local partial = {}
		for _, route in ipairs(AllRoutes()) do
			if not route.quick then
				local name = (route.name or ""):lower()
				if name == query then return route end
				if name:find(query, 1, true) then table.insert(partial, route) end
			end
		end
		if #partial == 1 then return partial[1] end
		return nil, #partial
	end

	local function RouteCommand(arg, rawArg)
		local sub = (arg:match("^(%S*)") or "")
		local rest = rawArg:match("^%S*%s*(.-)$") or ""
		if sub == W.list then
			Print(L.ROUTE_LIST_HEADER)
			for _, route in ipairs(AllRoutes()) do
				local tags = {}
				if route.shared then table.insert(tags, L.ROUTE_TAG_SHARED) end
				if route == ChosenRoute() then table.insert(tags, L.ROUTE_TAG_CHOSEN) end
				Print(string.format("  %s%s (%d)%s", route.quick and "» " or "", route.name or "?", #route.stops,
					#tags > 0 and (" |cff999999– " .. table.concat(tags, ", ") .. "|r") or ""))
			end
		-- "load" (2.x) sigue valiendo como "select", aunque la ayuda ya no lo muestra
		elseif sub == W.select or sub == W.load or sub == W.new then
			if rest == "" then
				Print(L.ROUTE_USAGE)
			elseif sub == W.new then
				CreateRoute(rest)
			else
				local route, matches = FindSavedRoute(rest)
				-- La Ruta temporal, por su nombre entero
				if not route and rest:lower() == (L.TEMPORARY_ROUTE or ""):lower() then
					route = EnsureTemporaryRoute()
				end
				if route then
					ChooseRoute(route)
					Print(L.ROUTE_CHOSEN:format(route.name or "?"))
				else
					Print((matches > 1 and L.ROUTE_AMBIGUOUS or L.ROUTE_NOT_FOUND):format(rest))
				end
			end
		elseif sub == W.restart then
			RestartRoute(ChosenRoute())
		else
			Print(L.ROUTE_USAGE)
		end
	end

	local HandleSlash
	-- Estos comandos abren además la ventana para copiar
	local COPYABLE = { diag = true }
	SlashCmdList.BRIDGE = function(msg)
		-- El texto tal cual (para nombres, p. ej. /bridge route new Herboristería) y en minúsculas
		local raw = (msg or ""):match("^%s*(.-)%s*$")
		local rawArg = raw:match("^%S*%s*(.-)$") or ""
		msg = raw:lower()
		local word, arg = msg:match("^(%S*)%s*(.-)$")
		local cmd = ALIASES[word]
		if cmd == "copy" then
			ShowLog(recentLines, L.LOG_RECENT)
			return
		end
		if COPYABLE[cmd] then captureBuf = {} end
		local ok, err = pcall(HandleSlash, cmd, arg, rawArg)
		local captured = captureBuf
		captureBuf = nil
		if not ok then Print(L.ERROR:format(tostring(err))) end
		if captured and #captured > 0 then ShowLog(captured, "Bridge: /bridge " .. msg) end
	end

	HandleSlash = function(cmd, arg, rawArg)
		if cmd == "route" then
			RouteCommand(arg, rawArg)
		elseif cmd == "clear" then
			ClearStops()
		elseif cmd == "markers" then
			DB.showPins = not DB.showPins
			RefreshPins()
			Print(DB.showPins and L.MARKERS_SHOWN or L.MARKERS_HIDDEN)
		elseif cmd == "button" and arg == "reset" then
			DB.barPos = nil
			if button then button:Place() end
			Print(L.BUTTON_RESET)
		elseif cmd == "button" then
			DB.showButton = not DB.showButton
			UpdateButton()
			Print(DB.showButton and L.BUTTON_SHOWN or L.BUTTON_HIDDEN)
		elseif cmd == "manage" then
			ToggleManager()
		elseif cmd == "import" then
			ShowImport(nil) -- a la ruta elegida en el mapa
		elseif cmd == "version" then
			Print(L.VERSION:format(VERSION))
		elseif cmd == "newversion" then
			if ns.Versions then ns.Versions.Test(arg) end
		elseif cmd == "size" then
			local n = tonumber(arg)
			if n and n >= 30 and n <= 200 then
				DB.pinScale = n / 100
				RefreshPins()
				Print(L.SIZE_SET:format(n))
			else
				Print(L.SIZE_CURRENT:format(math.floor((DB.pinScale or 1) * 100 + 0.5), W.size))
			end
		elseif cmd == "debug" then
			DB.debug = not DB.debug
			Print(DB.debug and L.DEBUG_ON or L.DEBUG_OFF)
		elseif cmd == "diag" then
			Print(L.DIAG_HEADER:format(VERSION))
			Print(L.DIAG_CLIENT:format(tostring(select(4, GetBuildInfo()))))
			local api = AzerothGPS
			Print(type(api) == "table" and L.DIAG_AGPS_LOADED:format(tostring(api.version)) or L.DIAG_AGPS_MISSING)
			for _, slash in ipairs({ "/way", "/agps", "/tway" }) do
				local names = {}
				for _, h in ipairs(HandlersFor(slash)) do table.insert(names, h.key) end
				Print(slash .. " -> " .. (#names > 0 and table.concat(names, ", ") or L.DIAG_NOBODY))
			end
			if ChatFrame_ImportAllListsToHash then pcall(ChatFrame_ImportAllListsToHash) end
			local winner = hash_SlashCmdList and hash_SlashCmdList["/WAY"]
			if winner then
				for key, fn in pairs(SlashCmdList) do
					if fn == winner then Print(L.DIAG_WAY_WINNER:format(key)) end
				end
			end
			Print(L.DIAG_API:format(API.version))
			Print(L.DIAG_WAY_OWN:format(wayRegistered and L.YES
				or wayStatus == "agps" and L.DIAG_WAY_AGPS
				or wayStatus == "other" and L.DIAG_WAY_OTHER
				or L.NO))
			Print(L.DIAG_TOMTOM:format(type(TomTom) == "table" and (TomTom.isBridge and L.DIAG_TOMTOM_SHIM or L.DIAG_TOMTOM_REAL) or L.NO))
			Print(L.DIAG_QUESTIE:format(type(QuestieLoader) == "table" and L.DIAG_LOADED or L.NO))
			-- Iconos del mapa del mundo que Bridge escucha (para Alt + clic sobre ellos)
			local pins, hooked = 0, 0
			HookPins(WorldMapFrame)
			ForEachMapPin(WorldMapFrame, function() pins = pins + 1 end)
			for _ in pairs(hookedFrames) do hooked = hooked + 1 end
			Print(L.DIAG_PINS:format(pins, hooked))
			Print(L.DIAG_STOPS:format(#Stops(), DB.debug and L.YES or L.NO))
			local _, first = NextStopIndex()
			local d = first and DistanceTo(first)
			Print(L.DIAG_COMPASS:format(DB.showCompass and L.YES or L.NO,
				(BridgeCompass and BridgeCompass:IsShown()) and L.YES or L.NO,
				d and string.format("%d yd", math.floor(d + 0.5)) or "-"))
		else
			Print(L.HELP_HEADER:format(VERSION))
			local lines = {
				{ W.manage, L.HELP_MANAGE },
				{ W.import, L.HELP_IMPORT },
				{ W.route .. " " .. W.list, L.HELP_ROUTE_LIST },
				{ W.route .. " " .. W.select .. " " .. L.HELP_NAME, L.HELP_ROUTE_SELECT },
				{ W.route .. " " .. W.new .. " " .. L.HELP_NAME, L.HELP_ROUTE_NEW },
				{ W.route .. " " .. W.restart, L.HELP_ROUTE_RESTART },
				{ W.clear, L.HELP_CLEAR },
				{ W.markers, L.HELP_MARKERS },
				{ W.size .. " N", L.HELP_SIZE },
				{ W.button, L.HELP_BUTTON },
				{ W.button .. " " .. W.reset, L.HELP_BUTTON_RESET },
				{ W.version, L.HELP_VERSION },
			}
			for _, l in ipairs(lines) do Print("  /bridge " .. l[1] .. " - " .. l[2]) end
			Print("  " .. L.HELP_DEV:format(W.copy))
			Print(MapKey.Get() == "shift" and L.HELP_MAP_SHIFT or L.HELP_MAP)
			-- Ctrl+clic en un icono de Questie lo manda a TomTom: llega a Bridge si el TomTom
			-- de verdad no está activado (TomTomCompat.lua)
			local isLoaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
			if isLoaded and isLoaded("Questie") and not isLoaded("TomTom") then Print(L.HELP_MAP_QUESTIE) end
		end
	end
end

-- Algunos tooltips salen según la posición del cursor, aunque haya una ventana encima: el de
-- los iconos del mapa de Leatrix Maps (LeaMapsPOITooltip) y, a veces, el normal del juego.
do
	local function BridgeWindows()
		return { managerFrame, importFrame, logFrame, confirmBox, nameBox }
	end
	local function OverBridgeWindow()
		for _, w in ipairs(BridgeWindows()) do
			if w and w:IsShown() and w:IsMouseOver() then return true end
		end
		return false
	end
	-- ¿Este marco está dentro de una ventana de Bridge? (entonces su tooltip es nuestro)
	local function IsOurs(frame)
		local windows = BridgeWindows()
		while frame do
			for _, w in ipairs(windows) do
				if frame == w then return true end
			end
			frame = frame.GetParent and frame:GetParent()
		end
		return false
	end
	-- El tooltip normal: se oculta en el momento en que aparece
	local hooked = false
	local function HookGameTooltip()
		if hooked then return end
		hooked = true
		GameTooltip:HookScript("OnShow", function(self)
			if OverBridgeWindow() and not IsOurs(self:GetOwner()) then self:Hide() end
		end)
	end

	-- El de Leatrix Maps se queda abierto y solo cambia de texto y sitio. Mientras el ratón está
	-- sobre una ventana de Bridge: cada vez que Leatrix lo toca (Show, SetText, SetOwner) se oculta,
	-- y en cada fotograma se comprueba que siga invisible. El vigilante solo funciona mientras hay
	-- alguna ventana de Bridge abierta; después devuelve la visibilidad y se apaga del todo.
	local function AnyBridgeWindow()
		for _, w in ipairs({ managerFrame, importFrame, logFrame }) do
			if w and w:IsShown() then return true end
		end
		return false
	end
	local leaHooked, faded = nil, false
	local function HookLeatrix()
		local tip = _G.LeaMapsPOITooltip
		if not tip or leaHooked == tip then return end
		leaHooked = tip
		local function Hush(self)
			if OverBridgeWindow() then
				self:SetAlpha(0)
				faded = true
			end
		end
		for _, method in ipairs({ "Show", "SetText", "SetOwner", "AddLine" }) do
			if type(tip[method]) == "function" then hooksecurefunc(tip, method, Hush) end
		end
		if tip.HookScript then tip:HookScript("OnShow", Hush) end
	end
	local watcher = CreateFrame("Frame")
	watcher:SetScript("OnUpdate", function()
		local tip = _G.LeaMapsPOITooltip
		if not AnyBridgeWindow() then
			if faded and tip then tip:SetAlpha(1) end
			faded = false
			watcher:Hide() -- apagado hasta que se abra otra ventana de Bridge
			return
		end
		if not tip then return end
		HookLeatrix()
		if OverBridgeWindow() then
			if tip:GetAlpha() > 0 then tip:SetAlpha(0) end
			faded = true
		elseif faded then
			tip:SetAlpha(1)
			faded = false
		end
	end)
	watcher:Hide()

	function HookForeignTooltips()
		HookGameTooltip()
		watcher:Show() -- en marcha mientras haya ventanas de Bridge abiertas
	end
end

local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("MODIFIER_STATE_CHANGED")
f:RegisterEvent("PLAYER_LOGOUT")
f:SetScript("OnEvent", function(_, event, name)
	if event == "PLAYER_LOGOUT" then
		if DB and SharedDB then SharedProgress.Save() end
	elseif event == "ADDON_LOADED" then
		if name == ADDON then
			BridgeAddonDB = BridgeAddonDB or {}
			DB = BridgeAddonDB
			-- Rutas compartidas con todos tus personajes (datos de la cuenta)
			BridgeSharedDB = BridgeSharedDB or {}
			SharedDB = BridgeSharedDB
			SharedDB.routes = SharedDB.routes or {}
			-- Primero el progreso de las rutas compartidas: la migración puede pasar a una de
			-- ellas lo que llevabas recorrido
			SharedProgress.Load()
			MigrateData()
			if DB.showPins == nil then DB.showPins = true end
			if DB.showButton == nil then DB.showButton = true end
			-- Restos de versiones anteriores
			DB.method, DB.syncAGPS, DB.pinsSmallMaps, DB.lastLog, DB.count, DB.corpseStop = nil, nil, nil, nil, nil, nil
			DB.buttonPos = nil -- el botón estaba arriba a la derecha (2.x)
			for _, route in ipairs(DB.routes) do
				for _, st in ipairs(route.stops) do
					st.id = st.id or NewStopId()
					st.pendingUntil, st.sentAt, st.inAGPS, st.missingSince = nil, nil, nil, nil
					st.agpsCont, st.agpsX, st.agpsY, st.temporary = nil, nil, nil, nil
				end
			end
		elseif name == "Blizzard_BattlefieldMap" and BattlefieldMapFrame then
			AttachToMap(BattlefieldMapFrame) -- el mapa de zona que Leatrix también mejora
		end
	elseif event == "MODIFIER_STATE_CHANGED" then
		for provider in pairs(providers) do
			local map = provider:GetMap()
			if map then
				for _, pin in EachBridgePin(map) do pin:UpdatePassThrough() end
			end
		end
	elseif event == "PLAYER_LOGIN" then
		AttachToMap(WorldMapFrame)
		CreateMapButton()
		if BattlefieldMapFrame then AttachToMap(BattlefieldMapFrame) end
		HookArrivals()
		-- Un segundo de margen para que los addons terminen de registrar sus comandos
		C_Timer.After(1, function()
			HookWayCommands()
			RegisterWayCommand()
			RegisterCwayCommand()
			MapScoutLink.Start()
		end)
		HookChatBoxes()
		HookQuestie()
		UpdateCompassShown()
		StartMinimapPins()
		StartCorpseWatch()
		StartSharing()
		EasyFindGPS.Start()
		Print(L.LOADED:format(VERSION))
		-- Con EasyFind GPS, Mayús en vez de Alt (se avisa una vez, si no has elegido tecla)
		if not DB.mapKey and not DB.mapKeyNotice and MapKey.EasyFindGPS() then
			DB.mapKeyNotice = true
			Print(L.MAP_KEY_EASYFIND)
		end
	end
end)
