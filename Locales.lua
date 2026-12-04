-- Bridge: textos en cada idioma.
-- Inglés por defecto; español si el juego está en español (esES / esMX).
-- Para añadir un idioma: copia el bloque de español, cambia la condición de GetLocale()
-- y traduce los textos. Las claves que falten se muestran en inglés.

local _, ns = ...

local L = {
	-- General
	LOADED = "Version %s loaded. Type /bridge for help.",
	VERSION = "Version %s",
	ERROR = "Error: %s",
	YES = "yes",
	NO = "no",

	-- Paradas
	STOP_ADDED = "Stop added",
	STOP_ADDED_TO = "Stop added to “%s”",
	DIRECT_ROUTE = "Direct route to",
	STOP_MOVED = "Stop moved",
	STOP_MOVED_TO = "Stop “%s” moved to “%s”",
	STOP_COPIED_TO = "Stop “%s” copied to “%s”",
	STOP_REMOVED = "Stop removed: %s",
	ROUTE_CLEARED = "Temporary route emptied.",
	STOPS_REMOVED = "%d stops removed.",
	STOP_RENAMED = "Stop renamed: %s",
	STOP_EDITED = "Description changed: %s",
	STOP_SHARED = "Stop shared: %s",
	WAY_USAGE = "Usage: /way [zone] x y [name]   (e.g. /way Elwynn Forest 42 65 Goldshire)",
	ZOOM_IN = "Zoom in to a zone: stops can't be placed on the whole-world map.",
	DROP_IN_ZONE = "Drop the stop inside a zone.",
	SEND_FAILED = "Couldn't send the stop to AzerothGPS.",

	-- Tooltip de una parada
	UNKNOWN_DISTANCE = "Unknown distance",
	ETA = "ETA %s",

	-- Modo ruta y botón del mapa
	ROUTE_MODE_ON = "Route mode on: a click on the map adds a stop.",
	ROUTE_MODE_OFF = "Route mode off.",
	MENU_ROUTE_MODE_ON = "Turn on route mode",
	MENU_ROUTE_MODE_OFF = "Cancel route mode",
	MENU_CLEAR_STOPS = "Empty Temporary route",
	CLEAR_CONFIRM = "Empty the Temporary route?",
	CLEAR_STOPS = "Its %d stops will be removed (your corpse stays).",
	CLEAR_STOPS_ONE = "Its stop will be removed (your corpse stays).",
	CLEAR_YES = "Empty",
	MENU_ASK_NAME = "Ask for a name when adding",
	MENU_MANAGE = "Manage routes…",
	MANAGER_TITLE = "Manage routes",
	MANAGER_ROUTES = "Routes",
	ROUTE_NEW = "New route",
	ROUTE_NEW_NAME = "Route %d",
	ROUTE_NAME_HINT = "Route name (Enter: OK · Tab: next · Esc: cancel)",
	ROUTE_CREATED = "Route created: %s",
	ROUTE_RENAME = "Edit name and description",
	ROUTE_RENAMED = "Route renamed: %s",
	ROUTE_DESC_CHANGED = "Route description changed: %s",
	ROUTE_DUPLICATE = "Duplicate route",
	ROUTE_EXPORT_MENU = "Export route",
	ROUTE_EXPORT_TITLE = "Export “%s” (descriptions are not included)",
	ROUTE_COPY_NAME = "%s (copy)",
	ROUTE_DUPLICATED = "Route duplicated: %s",
	ROUTE_RESTART = "Restart the route from its first stop",
	ROUTE_RESTARTED = "Route restarted: %s",
	ROUTE_SORT = "Sort the stops into a short circuit, starting with the nearest one",
	ROUTE_SORT_CONFIRM = "Sort the stops of “%s” into a short circuit, starting with the one nearest to you? Their current order will be lost.",
	ROUTE_SORT_RESTARTS = "The route will start again from its first stop.",
	ROUTE_SORT_YES = "Sort",
	ROUTE_SORTED = "Route sorted into a short circuit: %s",
	ROUTE_SORTING = "Sorting “%s” into a short circuit… It is a big route: you can keep playing, the chat will say when it is done.",
	ROUTE_SORT_CHANGED = "“%s” changed while it was being sorted, so it was left as it was. Sort it again.",
	ROUTE_DELETE = "Delete route",
	ROUTE_DELETE_SHARED = "It is shared: it will disappear for all your characters.",
	ROUTE_SHARED = "Shared with my characters",
	ROUTE_SHARED_TIP = "Shared routes are seen and edited by all the characters of your account (shown in blue in the list). Each character keeps its own progress on them.",
	ROUTE_SHARED_ON = "Route shared with your characters: %s",
	ROUTE_SHARED_OFF = "Route no longer shared: %s",
	ROUTE_UNSHARE_CONFIRM = "Stop sharing “%s”? Your other characters won't see it any more.",
	ROUTE_UNSHARE_YES = "Stop sharing",
	ROUTE_DELETE_YES = "Delete",
	ROUTE_DELETE_CONFIRM = "Delete the route “%s” and its %d stops?",
	ROUTE_DELETE_CONFIRM_ONE = "Delete the route “%s” and its stop?",
	ROUTE_DELETE_CONFIRM_EMPTY = "Delete the route “%s”? It has no stops.",
	ROUTE_DELETED = "Route deleted: %s",
	MANAGER_HINT = "Click: show on the map · Drag: reorder, or onto a route to move it (Shift: copy) · Right-click: menu",
	SELECT_START = "Select",
	SELECT_DONE = "Done",
	SELECT_HINT = "Click: mark or unmark · Shift+click: also everything in between · Esc: leave selection",
	SELECT_ALL_TIP = "Mark or unmark all (when searching, only what matches)",
	SELECT_DELETE = "Delete selected (%d)",
	SELECT_CONFIRM_ROUTES = "Delete %d routes with their %d stops?",
	SELECT_CONFIRM_STOPS = "Delete %d stops?",
	SELECT_CONFIRM_BOTH = "Delete %d routes (with their %d stops) and %d more stops?",
	SELECT_DELETED = "Deleted: %d routes and %d stops.",
	MENU_MOVE_TO = "Move to",
	MENU_COPY_TO = "Copy to",

	-- Importar una lista de /way
	IMPORT_OPEN = "Import stops",
	ROUTE_SHARE = "Share route",
	SHARE_NO_CHANNEL = "You're not in a party, raid or guild, and have no player targeted",
	SHARE_WHISPER = "Whisper to %s",
	ROUTE_SHARE_CHAT = "[Bridge] Add the route «%s» in Bridge. Get it on CurseForge: curseforge.com/wow/addons/bridge",
	ROUTE_OF = "%s's route",
	ROUTE_SHARED_SENT = "Route «%s» shared",
	ROUTE_SHARE_TOO_BIG = "Routes with more than %d stops can't be shared.",
	ROUTE_LINK = "%s (%d stops)",
	ROUTE_LINK_LINE = "Add this route: %s",
	ROUTE_SHARE_SAVED = "Route «%s» from %s saved. Load it in Manage routes.",
	ROUTE_SHARE_ALREADY = "You already have this route: «%s».",
	ROUTE_SHARE_GONE = "That route is no longer available: ask them to share it again.",
	IMPORT_TITLE_ROUTE = "Import stops into “%s”",
	IMPORT_TITLE_NEW = "Import stops into a new route",
	IMPORT_AS_NEW = "Import as a new route:",
	IMPORT_HINT = "Paste /way lines here, one per line. Each one becomes a stop, in order.",
	IMPORT_CLEAR_FIRST = "Clear this route's stops before importing",
	IMPORT_BUTTON = "Import",
	IMPORT_ADDED = "Import: %d stops added",
	IMPORT_REPEATED = "%d repeated",
	IMPORT_BAD = "%d lines not understood",
	-- GatherMate2 (rutas de recolección)
	MENU_GATHERMATE = "Create from GatherMate2…",
	GM_TITLE = "Create routes from your GatherMate2 nodes",
	GM_HINT = "Mark the zones and node types you want. Each zone becomes its own route, sorted into a short circuit.",
	GM_ALL = "All",
	GM_SELECTED = "Selected: %d nodes in %d zones",
	GM_EMPTY = "GatherMate2 has no nodes yet.",
	GM_CREATED = "Routes created from GatherMate2: %d, with %d stops in all.",
	GM_SORTED = "The routes created from GatherMate2 are now sorted.",
	GM_TYPE_HERB = "Herbalism",
	GM_TYPE_MINING = "Mining",
	GM_TYPE_FISHING = "Fishing",
	GM_TYPE_TREASURE = "Treasure",
	GM_TYPE_GAS = "Gas",
	GM_TYPE_ARCH = "Archaeology",
	MANAGER_EMPTY = "This route has no stops yet. Alt+click on the map to add one.",
	MANAGER_EMPTY_SHIFT = "This route has no stops yet. Shift+click on the map to add one.",
	MANAGER_NO_MATCH = "No routes or stops match the search.",
	SEARCH_ROUTE = "%d route",
	SEARCH_ROUTES = "%d routes",
	SEARCH_STOP = "%d stop",
	SEARCH_STOPS = "%d stops",
	MENU_RENAME = "Edit name and description",
	MENU_SHARE = "Share with",
	SHARE_PARTY = "Party",
	SHARE_RAID = "Raid",
	SHARE_BATTLEGROUND = "Battleground",
	SHARE_GUILD = "Guild",
	DEFAULT_ROUTE = "My route",
	TEMPORARY_ROUTE = "Temporary route",
	BUTTON_TIP_ROUTE = "Route: %s",
	MENU_COMPASS = "Show compass",
	MENU_EASYFIND = "Guide with EasyFind GPS",
	MAPSCOUT_SET_ROUTE = "Set route",
	MAPSCOUT_ADD_TO_ROUTE = "Add to route",
	MAPSCOUT_FARM_ROUTE = "Create farming route",
	MAPSCOUT_FARM_CREATED = "Farming route created and chosen on the map: “%s”, with %d stops.",
	MAPSCOUT_FARM_SORTING = "Farming route created: “%s”, with %d stops. Sorting it; it will be chosen on the map when done.",
	MAPSCOUT_FARM_SORTED = "The farming route “%s” is sorted and chosen on the map.",
	EASYFIND_ON = "EasyFind GPS now guides you along the chosen route.",
	EASYFIND_OFF = "EasyFind GPS no longer gets the chosen route.",
	EASYFIND_PLANNING = "EasyFind GPS: planning the route (%d stops)...",
	EASYFIND_READY = "EasyFind GPS: route ready (%.1f s).",
	EASYFIND_FAILED = "EasyFind GPS could not plan the route.",
	MENU_ARRIVAL = "Arrival notice",
	WAY_RESET_USAGE = "Usage: /way reset all | /way reset <zone> | /way reset not <zone>",
	CWAY_DONE = "Next stop: %s (%s), the closest one.",
	CWAY_NONE = "No stop on this continent.",
	SHARED_ASK = "%s shares a stop with you:\n%s\n\nAdd it to your stops?",
	SHARED_ADD = "Add",
	SHARED_IGNORE = "Ignore",
	CORPSE = "Your corpse",
	CORPSE_ADDED = "Your corpse is now the first stop. It will go away when you resurrect.",
	MENU_UNITS = "Units",
	MENU_MAP_KEY = "Key for stops on the map",
	MAP_KEY_ALT = "Alt+click",
	MAP_KEY_SHIFT = "Shift+click",
	MAP_KEY_EASYFIND = "EasyFind GPS is loaded and Alt+click on the map also starts its directions, so Bridge uses Shift instead: Shift+click adds or removes a stop, Shift+drag moves it, Shift+right-click opens its menu and Ctrl+Shift+click goes only there. You can change it in Bridge's menu (Key for stops on the map).",
	UNITS_YARDS = "Yards",
	UNITS_METERS = "Meters",
	ARRIVED = "You have arrived at %s.",
	NEXT_STOP = "Next stop: %s",
	ROUTE_DONE = "Route completed.",
	LAP_DONE = "Lap completed, starting again: %s",
	ROUTE_CIRCULAR = "Circular",
	ROUTE_CIRCULAR_TIP = "Circular route: after the last stop, it starts again from the first one (the stops are no longer greyed out).",
	ROUTE_CIRCULAR_ON = "“%s” is now circular.",
	ROUTE_CIRCULAR_OFF = "“%s” is no longer circular.",
	REACHED_TIP = "Already reached (restart the route to walk it again)",
	COMPASS_TIP = "Drag to move",
	MENU_REMOVE = "Remove",
	NAME_BOX_HINT = "Stop name (Enter: OK · Tab: next · Esc: cancel)",
	DESC_BOX_HINT = "Description (optional)",
	BUTTON_TIP_CLICK = "Click: options",
	BUTTON_TIP_DRAG = "Shift+drag: move these buttons",
	SELECTOR_TITLE = "Route on the map",
	MAPSCOUT_DESC = "Your Bridge routes and stops",
	MAPSCOUT_ROUTE = "Route · %d stops",
	MAPSCOUT_ROUTE_ONE = "Route · %d stop",
	DESTINATION = "Destination",
	DESTINATION_SET = "Guiding you to %s",
	DESTINATION_CLEARED = "Back to the route",
	PIN_TIP_GUIDE = "Click: guide me here",
	PIN_TIP_UNGUIDE = "Click: back to the route",
	MENU_STOP_GUIDING = "Back to the route",
	SELECTOR_TIP_CLICK = "Click: choose another route",
	ROUTE_CHOOSE_ON_MAP = "Choose on the map",
	BUTTON_RESET = "Map button back in its original place.",
	BUTTON_SHOWN = "Map button shown.",
	BUTTON_HIDDEN = "Map button hidden.",
	MARKERS_SHOWN = "Map markers shown.",
	MARKERS_HIDDEN = "Map markers hidden.",
	SIZE_SET = "Marker size: %d%%",
	SIZE_CURRENT = "Current size: %d%%. Use /bridge %s 30-200",

	-- Questie
	QUESTIE_SET_ROUTE = "Set |cff33ff99route|r",
	QUESTIE_ADD_STOP = "Add as |cff33ff99stop|r",
	QUESTIE_LINK_FAILED = "Couldn't link with Questie (has its version changed?).",
	NO_MAP_FOR_TARGET = "Don't know which map that objective is on.",
	QUEST_NO_TARGET = "This quest has no objective to go to right now.",
	QUEST_NO_POINT = "Can't find a point for this quest.",
	OBJECTIVE_NO_POINT = "Can't find a point for this objective.",

	-- Ventana para copiar
	LOG_HINT = "The text is already selected: Cmd+C (Ctrl+C on Windows) to copy it. Esc to close.",
	LOG_RECENT = "Bridge: recent messages",

	-- Depuración y diagnóstico
	DEBUG_ON = "Debug on.",
	DEBUG_OFF = "Debug off.",
	DEBUG_SENDING = "Sending: %s",
	DEBUG_EASYFIND_PLANNED = "EasyFind GPS: %d stops planned in %.1f s",
	DEBUG_HANDLER_ERROR = "Error in %s: %s",
	DEBUG_EXTERNAL = "Copied external stop: %s",
	DEBUG_ICON_CLICK = "Click on an icon: %s at %.1f, %.1f",
	DIAG_HEADER = "--- Diagnostics (Bridge %s) ---",
	DIAG_CLIENT = "Client interface: %s",
	DIAG_AGPS_LOADED = "AzerothGPS: loaded, API v%s",
	DIAG_AGPS_MISSING = "AzerothGPS: not loaded",
	DIAG_NOBODY = "nobody",
	DIAG_WAY_WINNER = "Chat sends /way to: %s",
	DIAG_API = "BridgeAPI: v%s",
	DIAG_WAY_OWN = "/way registered by Bridge: %s",
	DIAG_WAY_AGPS = "no (AzerothGPS already handles it)",
	DIAG_WAY_OTHER = "no (another addon has it)",
	DIAG_TOMTOM = "TomTom: %s",
	DIAG_TOMTOM_SHIM = "imitated by Bridge",
	DIAG_TOMTOM_REAL = "the real addon",
	DIAG_QUESTIE = "Questie: %s",
	DIAG_LOADED = "loaded",
	DIAG_PINS = "World map: %d active pins, %d frames listened to by Bridge",
	DIAG_STOPS = "Bridge stops: %d, debug: %s",
	DIAG_COMPASS = "Compass: on %s, visible %s, distance to stop 1: %s",

	-- Ayuda (/bridge)
	HELP_HEADER = "Version %s. Commands:",
	HELP_MANAGE = "open the Manage routes window",
	HELP_IMPORT = "import stops by pasting a list of /way lines",
	HELP_NAME = "<name>",
	HELP_ROUTE_LIST = "list your routes",
	HELP_ROUTE_SELECT = "choose a route on the map (also the Temporary route)",
	HELP_ROUTE_NEW = "create an empty route",
	HELP_ROUTE_RESTART = "restart the route chosen on the map",
	ROUTE_LIST_HEADER = "Your routes:",
	ROUTE_TAG_SHARED = "shared",
	ROUTE_TAG_CHOSEN = "on the map",
	ROUTE_CHOSEN = "Route on the map: %s",
	ROUTE_USAGE = "Usage: /bridge route list | select <name> | new <name> | restart",
	ROUTE_NOT_FOUND = "No saved route called “%s”. Type /bridge route list to see them.",
	ROUTE_AMBIGUOUS = "Several routes match “%s”: write more of the name.",
	HELP_CLEAR = "empty the Temporary route (and the AzerothGPS route, if installed); your corpse stays",
	HELP_MARKERS = "show/hide the map markers",
	HELP_SIZE = "marker size, 30 to 200 (%)",
	HELP_BUTTON = "show/hide the Bridge map button",
	HELP_BUTTON_RESET = "put the button back in place",
	HELP_VERSION = "show the installed version",
	HELP_DEV = "For development: /bridge diag, /bridge debug, /bridge %s",
	HELP_MAP = "On the map: Alt+click adds a stop, Alt+Shift+click goes only to that point.",
	HELP_MAP_SHIFT = "On the map: Shift+click adds a stop, Ctrl+Shift+click goes only to that point.",
}

-- Palabras de los comandos: siempre en inglés, en todos los idiomas.
local W = {
	clear = "clear", markers = "markers", size = "size", button = "button", reset = "reset",
	version = "version", copy = "copy", manage = "manage", import = "import",
	route = "route", list = "list", select = "select", load = "load", new = "new", restart = "restart",
}

local locale = GetLocale()
if locale == "esES" or locale == "esMX" then
	L.LOADED = "Versión %s cargada. Escribe /bridge para ver la ayuda."
	L.VERSION = "Versión %s"
	L.ERROR = "Error: %s"
	L.YES = "sí"
	L.NO = "no"

	L.STOP_ADDED = "Parada añadida"
	L.STOP_ADDED_TO = "Parada añadida a «%s»"
	L.DIRECT_ROUTE = "Ruta directa a"
	L.STOP_MOVED = "Parada movida"
	L.STOP_MOVED_TO = "Parada «%s» movida a «%s»"
	L.STOP_COPIED_TO = "Parada «%s» copiada a «%s»"
	L.STOP_REMOVED = "Parada quitada: %s"
	L.ROUTE_CLEARED = "Ruta temporal vaciada."
	L.STOPS_REMOVED = "%d paradas quitadas."
	L.STOP_RENAMED = "Parada renombrada: %s"
	L.STOP_EDITED = "Descripción cambiada: %s"
	L.STOP_SHARED = "Parada compartida: %s"
	L.WAY_USAGE = "Uso: /way [zona] x y [nombre]   (p. ej. /way Bosque de Elwynn 42 65 Villadorada)"
	L.ZOOM_IN = "Acércate a una zona: en el mapa del mundo entero no se pueden poner paradas."
	L.DROP_IN_ZONE = "Suelta la parada dentro de una zona."
	L.SEND_FAILED = "No se pudo enviar la parada a AzerothGPS."

	L.UNKNOWN_DISTANCE = "Distancia desconocida"
	L.ETA = "Llegada en %s"

	L.ROUTE_MODE_ON = "Modo ruta activado: un clic en el mapa añade una parada."
	L.ROUTE_MODE_OFF = "Modo ruta desactivado."
	L.MENU_ROUTE_MODE_ON = "Activar modo ruta"
	L.MENU_ROUTE_MODE_OFF = "Cancelar modo ruta"
	L.MENU_CLEAR_STOPS = "Vaciar Ruta temporal"
	L.CLEAR_CONFIRM = "¿Vaciar la Ruta temporal?"
	L.CLEAR_STOPS = "Se quitarán sus %d paradas (tu cadáver se queda)."
	L.CLEAR_STOPS_ONE = "Se quitará su parada (tu cadáver se queda)."
	L.CLEAR_YES = "Vaciar"
	L.MENU_ASK_NAME = "Pedir nombre al añadir"
	L.MENU_MANAGE = "Gestionar rutas…"
	L.MANAGER_TITLE = "Gestionar rutas"
	L.MANAGER_ROUTES = "Rutas"
	L.ROUTE_NEW = "Nueva ruta"
	L.ROUTE_NEW_NAME = "Ruta %d"
	L.ROUTE_NAME_HINT = "Nombre de la ruta (Intro: aceptar · Tab: siguiente · Esc: cancelar)"
	L.ROUTE_CREATED = "Ruta creada: %s"
	L.ROUTE_RENAME = "Editar nombre y descripción"
	L.ROUTE_RENAMED = "Ruta renombrada: %s"
	L.ROUTE_DESC_CHANGED = "Descripción de la ruta cambiada: %s"
	L.ROUTE_DUPLICATE = "Duplicar ruta"
	L.ROUTE_EXPORT_MENU = "Exportar ruta"
	L.ROUTE_EXPORT_TITLE = "Exportar «%s» (sin las descripciones)"
	L.ROUTE_COPY_NAME = "%s (copia)"
	L.ROUTE_DUPLICATED = "Ruta duplicada: %s"
	L.ROUTE_RESTART = "Reiniciar la ruta desde su primera parada"
	L.ROUTE_RESTARTED = "Ruta reiniciada: %s"
	L.ROUTE_SORT = "Ordenar las paradas en un circuito corto, empezando por la más cercana"
	L.ROUTE_SORT_CONFIRM = "¿Ordenar las paradas de «%s» en un circuito corto, empezando por la más cercana a ti? Se perderá el orden que tienen ahora."
	L.ROUTE_SORT_RESTARTS = "La ruta volverá a empezar desde su primera parada."
	L.ROUTE_SORT_YES = "Ordenar"
	L.ROUTE_SORTED = "Ruta ordenada en un circuito corto: %s"
	L.ROUTE_SORTING = "Ordenando «%s» en un circuito corto… Es una ruta grande: puedes seguir jugando, el chat avisará al terminar."
	L.ROUTE_SORT_CHANGED = "«%s» ha cambiado mientras se ordenaba, así que se ha quedado como estaba. Vuelve a ordenarla."
	L.ROUTE_DELETE = "Borrar ruta"
	L.ROUTE_DELETE_SHARED = "Está compartida: desaparecerá para todos tus personajes."
	L.ROUTE_SHARED = "Compartida con mis personajes"
	L.ROUTE_SHARED_TIP = "Las rutas compartidas las ven y editan todos los personajes de tu cuenta (salen en azul en la lista). Cada personaje lleva en ellas su propio progreso."
	L.ROUTE_SHARED_ON = "Ruta compartida con tus personajes: %s"
	L.ROUTE_SHARED_OFF = "Ruta ya no compartida: %s"
	L.ROUTE_UNSHARE_CONFIRM = "¿Dejar de compartir «%s»? Tus otros personajes dejarán de verla."
	L.ROUTE_UNSHARE_YES = "Dejar de compartir"
	L.ROUTE_DELETE_YES = "Borrar"
	L.ROUTE_DELETE_CONFIRM = "¿Borrar la ruta «%s» y sus %d paradas?"
	L.ROUTE_DELETE_CONFIRM_ONE = "¿Borrar la ruta «%s» y su parada?"
	L.ROUTE_DELETE_CONFIRM_EMPTY = "¿Borrar la ruta «%s»? No tiene paradas."
	L.ROUTE_DELETED = "Ruta borrada: %s"
	L.MANAGER_HINT = "Clic: ver en el mapa · Arrastrar: reordenar, o sobre una ruta para moverla (Mayús: copiar) · Clic derecho: menú"
	L.SELECT_START = "Seleccionar"
	L.SELECT_DONE = "Terminar"
	L.SELECT_HINT = "Clic: marcar o desmarcar · Mayús+clic: también todo lo de en medio · Esc: salir de la selección"
	L.SELECT_ALL_TIP = "Marcar o desmarcar todo (al buscar, solo lo que coincide)"
	L.SELECT_DELETE = "Borrar seleccionados (%d)"
	L.SELECT_CONFIRM_ROUTES = "¿Borrar %d rutas con sus %d paradas?"
	L.SELECT_CONFIRM_STOPS = "¿Borrar %d paradas?"
	L.SELECT_CONFIRM_BOTH = "¿Borrar %d rutas (con sus %d paradas) y otras %d paradas?"
	L.SELECT_DELETED = "Borrado: %d rutas y %d paradas."
	L.MENU_MOVE_TO = "Mover a"
	L.MENU_COPY_TO = "Copiar a"

	L.IMPORT_OPEN = "Importar paradas"
	L.ROUTE_SHARE = "Compartir ruta"
	L.SHARE_NO_CHANNEL = "No estás en grupo, banda ni hermandad, ni tienes a un jugador de objetivo"
	L.SHARE_WHISPER = "Susurrar a %s"
	L.ROUTE_SHARE_CHAT = "[Bridge] Añade la ruta «%s» en Bridge. Consíguelo en CurseForge: curseforge.com/wow/addons/bridge"
	L.ROUTE_OF = "Ruta de %s"
	L.ROUTE_SHARED_SENT = "Ruta «%s» compartida"
	L.ROUTE_SHARE_TOO_BIG = "No se pueden compartir rutas de más de %d paradas."
	L.ROUTE_LINK = "%s (%d paradas)"
	L.ROUTE_LINK_LINE = "Añade esta ruta: %s"
	L.ROUTE_SHARE_SAVED = "Ruta «%s» de %s guardada. Cárgala en Gestionar rutas."
	L.ROUTE_SHARE_ALREADY = "Ya tienes esta ruta: «%s»."
	L.ROUTE_SHARE_GONE = "Esa ruta ya no está disponible: pide que la compartan otra vez."
	L.IMPORT_TITLE_ROUTE = "Importar paradas en «%s»"
	L.IMPORT_TITLE_NEW = "Importar paradas en una ruta nueva"
	L.IMPORT_AS_NEW = "Importar como ruta nueva:"
	L.IMPORT_HINT = "Pega aquí las líneas /way, una por línea. Cada una será una parada, en orden."
	L.IMPORT_CLEAR_FIRST = "Borrar las paradas de esta ruta antes de importar"
	L.IMPORT_BUTTON = "Importar"
	L.IMPORT_ADDED = "Importar: %d paradas añadidas"
	L.IMPORT_REPEATED = "%d repetidas"
	L.IMPORT_BAD = "%d líneas no entendidas"
	L.MENU_GATHERMATE = "Crear desde GatherMate2…"
	L.GM_TITLE = "Crear rutas con tus nodos de GatherMate2"
	L.GM_HINT = "Marca las zonas y los tipos de nodo que quieras. Cada zona será su propia ruta, ordenada en un circuito corto."
	L.GM_ALL = "Todo"
	L.GM_SELECTED = "Seleccionados: %d nodos en %d zonas"
	L.GM_EMPTY = "GatherMate2 aún no tiene nodos."
	L.GM_CREATED = "Rutas creadas desde GatherMate2: %d, con %d paradas en total."
	L.GM_SORTED = "Las rutas creadas desde GatherMate2 ya están ordenadas."
	L.GM_TYPE_HERB = "Herboristería"
	L.GM_TYPE_MINING = "Minería"
	L.GM_TYPE_FISHING = "Pesca"
	L.GM_TYPE_TREASURE = "Tesoros"
	L.GM_TYPE_GAS = "Gas"
	L.GM_TYPE_ARCH = "Arqueología"
	L.MANAGER_EMPTY = "Esta ruta aún no tiene paradas. Alt+clic en el mapa para añadir una."
	L.MANAGER_EMPTY_SHIFT = "Esta ruta aún no tiene paradas. Mayús+clic en el mapa para añadir una."
	L.MANAGER_NO_MATCH = "Ninguna ruta ni parada coincide con la búsqueda."
	L.SEARCH_ROUTE = "%d ruta"
	L.SEARCH_ROUTES = "%d rutas"
	L.SEARCH_STOP = "%d parada"
	L.SEARCH_STOPS = "%d paradas"
	L.MENU_RENAME = "Editar nombre y descripción"
	L.MENU_SHARE = "Compartir con"
	L.SHARE_PARTY = "Grupo"
	L.SHARE_RAID = "Banda"
	L.SHARE_BATTLEGROUND = "Campo de batalla"
	L.SHARE_GUILD = "Hermandad"
	L.DEFAULT_ROUTE = "Mi ruta"
	L.TEMPORARY_ROUTE = "Ruta temporal"
	L.BUTTON_TIP_ROUTE = "Ruta: %s"
	L.MENU_COMPASS = "Mostrar brújula"
	L.MENU_EASYFIND = "Guiar con EasyFind GPS"
	L.MAPSCOUT_SET_ROUTE = "Establecer ruta"
	L.MAPSCOUT_ADD_TO_ROUTE = "Añadir a ruta"
	L.MAPSCOUT_FARM_ROUTE = "Crear ruta de farmeo"
	L.MAPSCOUT_FARM_CREATED = "Ruta de farmeo creada y elegida en el mapa: «%s», con %d paradas."
	L.MAPSCOUT_FARM_SORTING = "Ruta de farmeo creada: «%s», con %d paradas. Ordenándola; se elegirá en el mapa al terminar."
	L.MAPSCOUT_FARM_SORTED = "La ruta de farmeo «%s» ya está ordenada y elegida en el mapa."
	L.EASYFIND_ON = "EasyFind GPS te guía ahora por la ruta elegida."
	L.EASYFIND_OFF = "EasyFind GPS ya no recibe la ruta elegida."
	L.EASYFIND_PLANNING = "EasyFind GPS: calculando la ruta (%d paradas)..."
	L.EASYFIND_READY = "EasyFind GPS: ruta lista (%.1f s)."
	L.EASYFIND_FAILED = "EasyFind GPS no ha podido calcular la ruta."
	L.MENU_ARRIVAL = "Aviso al llegar"
	L.WAY_RESET_USAGE = "Uso: /way reset all | /way reset <zona> | /way reset not <zona>"
	L.CWAY_DONE = "Siguiente parada: %s (%s), la más cercana."
	L.CWAY_NONE = "No hay paradas en este continente."
	L.SHARED_ASK = "%s te comparte una parada:\n%s\n\n¿La añades a tus paradas?"
	L.SHARED_ADD = "Añadir"
	L.SHARED_IGNORE = "Ignorar"
	L.CORPSE = "Tu cadáver"
	L.CORPSE_ADDED = "Tu cadáver es ahora la primera parada. Se quitará al resucitar."
	L.MENU_UNITS = "Unidades"
	L.MENU_MAP_KEY = "Tecla para las paradas en el mapa"
	L.MAP_KEY_ALT = "Alt+clic"
	L.MAP_KEY_SHIFT = "Mayús+clic"
	L.MAP_KEY_EASYFIND = "EasyFind GPS está cargado y Alt+clic en el mapa también inicia su camino, así que Bridge usa Mayús: Mayús+clic añade o quita una parada, Mayús+arrastrar la mueve, Mayús+clic derecho abre su menú y Ctrl+Mayús+clic va solo ahí. Puedes cambiarlo en el menú de Bridge (Tecla para las paradas en el mapa)."
	L.UNITS_YARDS = "Yardas"
	L.UNITS_METERS = "Metros"
	L.ARRIVED = "Has llegado a %s."
	L.NEXT_STOP = "Siguiente parada: %s"
	L.ROUTE_DONE = "Ruta completada."
	L.LAP_DONE = "Vuelta completada, empiezas otra: %s"
	L.ROUTE_CIRCULAR = "Circular"
	L.ROUTE_CIRCULAR_TIP = "Ruta circular: tras la última parada, vuelve a empezar por la primera (las paradas dejan de estar en gris)."
	L.ROUTE_CIRCULAR_ON = "«%s» ahora es circular."
	L.ROUTE_CIRCULAR_OFF = "«%s» ya no es circular."
	L.REACHED_TIP = "Ya has llegado aquí (reinicia la ruta para volver a recorrerla)"
	L.COMPASS_TIP = "Arrastra para moverla"
	L.MENU_REMOVE = "Quitar"
	L.NAME_BOX_HINT = "Nombre de la parada (Intro: aceptar · Tab: siguiente · Esc: cancelar)"
	L.DESC_BOX_HINT = "Descripción (opcional)"
	L.BUTTON_TIP_CLICK = "Clic: opciones"
	L.BUTTON_TIP_DRAG = "Mayús+arrastrar: mover estos botones"
	L.SELECTOR_TITLE = "Ruta en el mapa"
	L.MAPSCOUT_DESC = "Tus rutas y paradas de Bridge"
	L.MAPSCOUT_ROUTE = "Ruta · %d paradas"
	L.MAPSCOUT_ROUTE_ONE = "Ruta · %d parada"
	L.DESTINATION = "Destino"
	L.DESTINATION_SET = "Te guío a %s"
	L.DESTINATION_CLEARED = "Vuelves a la ruta"
	L.PIN_TIP_GUIDE = "Clic: llevarme aquí"
	L.PIN_TIP_UNGUIDE = "Clic: volver a la ruta"
	L.MENU_STOP_GUIDING = "Volver a la ruta"
	L.SELECTOR_TIP_CLICK = "Clic: elegir otra ruta"
	L.ROUTE_CHOOSE_ON_MAP = "Elegir en el mapa"
	L.BUTTON_RESET = "Botón del mapa en su sitio original."
	L.BUTTON_SHOWN = "Botón del mapa visible."
	L.BUTTON_HIDDEN = "Botón del mapa oculto."
	L.MARKERS_SHOWN = "Marcadores del mapa visibles."
	L.MARKERS_HIDDEN = "Marcadores del mapa ocultos."
	L.SIZE_SET = "Tamaño de los marcadores: %d%%"
	L.SIZE_CURRENT = "Tamaño actual: %d%%. Usa /bridge %s 30-200"

	L.QUESTIE_SET_ROUTE = "Establecer |cff33ff99ruta|r"
	L.QUESTIE_ADD_STOP = "Añadir como |cff33ff99parada|r"
	L.QUESTIE_LINK_FAILED = "No he podido enlazar con Questie (¿ha cambiado de versión?)."
	L.NO_MAP_FOR_TARGET = "No sé en qué mapa está ese objetivo."
	L.QUEST_NO_TARGET = "Esta misión no tiene ahora un objetivo al que ir."
	L.QUEST_NO_POINT = "No encuentro un punto para esta misión."
	L.OBJECTIVE_NO_POINT = "No encuentro un punto para este objetivo."

	L.LOG_HINT = "El texto ya está seleccionado: Cmd+C (Ctrl+C en Windows) para copiarlo. Esc para cerrar."
	L.LOG_RECENT = "Bridge: últimos mensajes"

	L.DEBUG_ON = "Depuración activada."
	L.DEBUG_OFF = "Depuración desactivada."
	L.DEBUG_SENDING = "Enviando: %s"
	L.DEBUG_EASYFIND_PLANNED = "EasyFind GPS: %d paradas calculadas en %.1f s"
	L.DEBUG_HANDLER_ERROR = "Error en %s: %s"
	L.DEBUG_EXTERNAL = "Copiada parada externa: %s"
	L.DEBUG_ICON_CLICK = "Clic en un icono: %s en %.1f, %.1f"
	L.DIAG_HEADER = "--- Diagnóstico (Bridge %s) ---"
	L.DIAG_CLIENT = "Interface del cliente: %s"
	L.DIAG_AGPS_LOADED = "AzerothGPS: cargado, API v%s"
	L.DIAG_AGPS_MISSING = "AzerothGPS: no cargado"
	L.DIAG_NOBODY = "nadie"
	L.DIAG_WAY_WINNER = "El chat entrega /way a: %s"
	L.DIAG_API = "BridgeAPI: v%s"
	L.DIAG_WAY_OWN = "/way registrado por Bridge: %s"
	L.DIAG_WAY_AGPS = "no (ya lo gestiona AzerothGPS)"
	L.DIAG_WAY_OTHER = "no (lo tiene otro addon)"
	L.DIAG_TOMTOM = "TomTom: %s"
	L.DIAG_TOMTOM_SHIM = "imitado por Bridge"
	L.DIAG_TOMTOM_REAL = "el addon de verdad"
	L.DIAG_QUESTIE = "Questie: %s"
	L.DIAG_LOADED = "cargado"
	L.DIAG_PINS = "Mapa del mundo: %d pines activos, %d marcos escuchados por Bridge"
	L.DIAG_STOPS = "Paradas de Bridge: %d, depuración: %s"
	L.DIAG_COMPASS = "Brújula: activada %s, visible %s, distancia a la parada 1: %s"

	L.HELP_HEADER = "Versión %s. Comandos:"
	L.HELP_MANAGE = "abrir la ventana Gestionar rutas"
	L.HELP_IMPORT = "importar paradas pegando una lista de líneas /way"
	L.HELP_NAME = "<nombre>"
	L.HELP_ROUTE_LIST = "ver tus rutas"
	L.HELP_ROUTE_SELECT = "elegir una ruta en el mapa (también la Ruta temporal)"
	L.HELP_ROUTE_NEW = "crear una ruta vacía"
	L.HELP_ROUTE_RESTART = "reiniciar la ruta elegida en el mapa"
	L.ROUTE_LIST_HEADER = "Tus rutas:"
	L.ROUTE_TAG_SHARED = "compartida"
	L.ROUTE_TAG_CHOSEN = "en el mapa"
	L.ROUTE_CHOSEN = "Ruta en el mapa: %s"
	L.ROUTE_USAGE = "Uso: /bridge route list | select <nombre> | new <nombre> | restart"
	L.ROUTE_NOT_FOUND = "No hay ninguna ruta guardada llamada «%s». Escribe /bridge route list para verlas."
	L.ROUTE_AMBIGUOUS = "Varias rutas coinciden con «%s»: escribe más del nombre."
	L.HELP_CLEAR = "vaciar la Ruta temporal (y la ruta de AzerothGPS, si lo tienes); tu cadáver se queda"
	L.HELP_MARKERS = "mostrar/ocultar los marcadores del mapa"
	L.HELP_SIZE = "tamaño de los marcadores, de 30 a 200 (%)"
	L.HELP_BUTTON = "mostrar/ocultar el botón Bridge del mapa"
	L.HELP_BUTTON_RESET = "devolver el botón a su sitio"
	L.HELP_VERSION = "ver la versión instalada"
	L.HELP_DEV = "Para desarrollo: /bridge diag, /bridge debug, /bridge %s"
	L.HELP_MAP = "En el mapa: Alt+clic añade una parada, Alt+Mayús+clic va solo a ese punto."
	L.HELP_MAP_SHIFT = "En el mapa: Mayús+clic añade una parada, Ctrl+Mayús+clic va solo a ese punto."

end

-- Teclas según el sistema: en Mac, Alt es Opción y para copiar se usa Cmd
local isMac = IsMacClient and IsMacClient()
local isSpanish = locale == "esES" or locale == "esMX"
if isMac then
	local option = isSpanish and "Opción" or "Option"
	for key, text in pairs(L) do
		if type(text) == "string" then L[key] = text:gsub("Alt%+", option .. "+") end
	end
	L.LOG_HINT = isSpanish and "El texto ya está seleccionado: Cmd+C para copiarlo. Esc para cerrar."
		or "The text is already selected: Cmd+C to copy it. Esc to close."
else
	L.LOG_HINT = isSpanish and "El texto ya está seleccionado: Ctrl+C para copiarlo. Esc para cerrar."
		or "The text is already selected: Ctrl+C to copy it. Esc to close."
end

-- Una clave sin traducir se muestra tal cual, en lugar de dar un error
setmetatable(L, { __index = function(_, key) return key end })

ns.L = L
ns.W = W
