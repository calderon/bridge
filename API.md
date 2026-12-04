# BridgeAPI

> *[English version below](#english)*

## Español

Bridge ofrece una API para que otros addons (o tus macros con `/run`) puedan crear y gestionar paradas y rutas. Está en la tabla global **`BridgeAPI`**.

### Antes de usarla

```lua
if BridgeAPI and BridgeAPI.version >= 1 then
    -- Bridge está cargado
end
-- Las funciones de rutas necesitan BridgeAPI.version >= 2, y elegir la ruta del
-- mapa (SelectRoute, GetSelectedRoute), BridgeAPI.version >= 3
```

Si tu addon la usa, añade `## OptionalDeps: Bridge` a su `.toc` para que Bridge se cargue antes.

### Conceptos

- **Coordenadas:** `mapID` es el uiMapID de Blizzard, y `x`, `y` van de 0 a 1, como en `C_Map`. Si das un mapa de continente, Bridge busca la zona que hay debajo.
- **`id`:** cada parada tiene un identificador numérico que **no cambia** aunque la parada se reordene, se renombre o se mueva.
- **Copias:** las funciones que devuelven paradas dan **copias**; cambiarlas no afecta a Bridge.
- **AzerothGPS:** si está cargado, cada cambio actualiza su ruta. Si no, las paradas solo se ven en el mapa.
- **Rutas (versión 3):** lo que se recorre es la **ruta elegida en el mapa** (la que siguen la brújula, el mapa y AzerothGPS), sea una ruta guardada o la **Ruta temporal**. Todas las funciones de paradas actúan sobre ella. La Ruta temporal es la que usan las acciones de "ir solo ahí" (`RouteTo`, `exclusive`): la vacían, ponen ahí el destino y la eligen en el mapa, así que nunca se vacía una ruta guardada. Cada personaje tiene su propia ruta elegida y, en las rutas compartidas, su propio progreso.

Una parada devuelta por la API tiene estos campos:

| Campo | Qué es |
|---|---|
| `id` | Identificador fijo |
| `index` | Posición en la ruta elegida (1 = la primera) |
| `name` | Nombre |
| `zone` | Nombre de la zona |
| `mapID`, `x`, `y` | Zona y coordenadas (0–1) |
| `source` | Quién la añadió, si se indicó (`"Questie"`, `"/way"`, `"import"`, el nombre del jugador que la compartió, el nombre de tu addon…) |
| `description` | Descripción, si tiene (sale en el tooltip) |
| `reached` | `true` si ya se ha llegado a ella en el recorrido (sigue guardada en su ruta) |

Una ruta devuelta por la API (versión 2) tiene estos campos:

| Campo | Qué es |
|---|---|
| `id` | Identificador fijo (número, o texto en las rutas compartidas) |
| `name` | Nombre |
| `description` | Descripción, si tiene |
| `count` | Número de paradas |
| `shared` | `true` si la ven todos los personajes de la cuenta |
| `circular` | `true` si es circular: tras la última parada vuelve a empezar por la primera (desde Bridge 3.2) |
| `selected` | `true` si es la elegida en el mapa (versión 3) |
| `temporary` | `true` si es la Ruta temporal (versión 3; solo en `GetSelectedRoute()`, `GetRoutes()` no la incluye) |
| `loaded` | Obsoleto (versión 2): igual que `selected` |
| `modified` | Obsoleto, solo en `GetLoadedRoute()`: siempre `false` |

### Funciones

| Función | Devuelve | Qué hace |
|---|---|---|
| `BridgeAPI.AddStop(mapID, x, y [, opts])` | `id` o `nil` | Añade una parada al final de la ruta elegida |
| `BridgeAPI.RouteTo(mapID, x, y [, opts])` | `id` o `nil` | Vacía la Ruta temporal, deja esta parada como única (tu cadáver se queda) y elige la Ruta temporal en el mapa |
| `BridgeAPI.RemoveStop(id)` | `true`/`false` | Quita una parada |
| `BridgeAPI.ClearStops()` | — | Vacía la Ruta temporal (tu cadáver se queda); nunca una ruta guardada |
| `BridgeAPI.RenameStop(id, nombre)` | `true`/`false` | Cambia el nombre (la descripción no cambia) |
| `BridgeAPI.MoveStop(id, mapID, x, y)` | `true`/`false` | Cambia la posición en el mapa |
| `BridgeAPI.ReorderStop(id, posición)` | `true`/`false` | Cambia su lugar en la ruta (1 = la primera) |
| `BridgeAPI.GetStop(id)` | parada o `nil` | Una parada |
| `BridgeAPI.GetStops()` | lista | Las de la ruta elegida, en su orden |
| `BridgeAPI.ShowStop(id)` | `true`/`false` | Abre el mapa del mundo en la parada y la hace parpadear |
| `BridgeAPI.GetDistance(id)` | yardas o `nil` | Distancia en línea recta desde el jugador. Siempre en yardas, aunque el jugador haya elegido metros. `nil` si no se puede saber (otro continente, mazmorra…) |
| `BridgeAPI.HasAzerothGPS()` | `true`/`false` | Si las paradas se convierten en ruta |
| `BridgeAPI.GetRoutes()` | lista | Las rutas guardadas, por orden alfabético (versión 2) |
| `BridgeAPI.GetSelectedRoute()` | ruta o `nil` | La ruta elegida en el mapa (también la Ruta temporal, con `temporary = true`); `nil` si se ha elegido «Ninguna» (versión 3) |
| `BridgeAPI.SelectRoute(id)` | `true`/`false` | Elige una ruta en el mapa (también la Ruta temporal, con el `id` que da `GetSelectedRoute`): pasa a ser la que se sigue (versión 3) |
| `BridgeAPI.CreateRoute(nombre [, descripción])` | `id` o `nil` | Crea una ruta guardada vacía, con descripción opcional; escribe una línea en el chat; no la elige (versión 2) |
| `BridgeAPI.RestartRoute()` | — | Reinicia la ruta elegida: vuelve a la primera parada; no lanza ningún evento (versión 2) |
| `BridgeAPI.LoadRoute(id)` | `true`/`false` | **Obsoleto** (versión 2): ya no se cargan rutas; ahora elige la ruta guardada en el mapa, como `SelectRoute` |
| `BridgeAPI.GetLoadedRoute()` | ruta o `nil` | **Obsoleto** (versión 2): la ruta guardada elegida en el mapa (`nil` si es la Ruta temporal), con `modified = false` |
| `BridgeAPI.RegisterCallback(dueño, evento, fn)` | `true`/`false` | Escuchar un evento |
| `BridgeAPI.UnregisterCallback(dueño [, evento])` | — | Dejar de escuchar uno o todos |

**`opts`** (opcional) en `AddStop` y `RouteTo`:

| Campo | Qué hace |
|---|---|
| `name` | Nombre de la parada. Si no se indica, el de la zona. |
| `description` | Descripción opcional; sale en el tooltip de la parada |
| `exclusive` | `true` para ir solo ahí: vacía la Ruta temporal, deja solo esta (salvo tu cadáver) y elige la Ruta temporal en el mapa (`RouteTo` lo hace siempre) |
| `source` | Texto que identifica quién la añade (por ejemplo, el nombre de tu addon) |
| `silent` | `true` para que Bridge no escriba "Parada añadida" en el chat |

Las paradas añadidas por la API **nunca** muestran la cajita para poner nombre.

### Eventos

`fn(evento, parada)` se llama tras cada cambio en la **ruta elegida en el mapa**, venga de donde venga (el mapa, la ventana Gestionar rutas, Questie, un `/way`, la llegada a una parada en AzerothGPS u otro addon). `parada` es una copia. Los cambios en otras rutas no lanzan eventos, ni tampoco reiniciar la ruta.

| Evento | Cuándo | `parada` |
|---|---|---|
| `STOP_ADDED` | Se añade una parada | La nueva |
| `STOP_REMOVED` | Se quita una parada | La quitada (`index` ya no aplica) |
| `STOP_CHANGED` | Se renombra, cambia su descripción o se mueve | Con los datos nuevos |
| `STOP_REACHED` | Se llega a una parada (no se quita: queda marcada como alcanzada) | La alcanzada (`reached = true`) |
| `STOPS_REORDERED` | Cambia el orden | — |
| `STOPS_CLEARED` | Se vacía la ruta elegida | — |
| `ACTIVE_ROUTE_CHANGED` | Se elige otra ruta en el mapa (sus paradas pasan a ser las de la API), también al ir solo a un punto si no estaba elegida la Ruta temporal | `{ id, name }` de la ruta elegida (`{}` si se elige «Ninguna») |

`dueño` identifica a quien escucha (por ejemplo, el nombre de tu addon). Hay una función por dueño y evento: registrar otra la sustituye.

### Ejemplos

```lua
-- Ir a un punto de Elwynn (mapa 1429)
local id = BridgeAPI.RouteTo(1429, 0.42, 0.65, { name = "Villadorada", source = "MiAddon" })

-- Añadir otra parada sin escribir en el chat
BridgeAPI.AddStop(1429, 0.32, 0.50, { name = "Buzón", silent = true })

-- Pasar la primera parada al final
local stops = BridgeAPI.GetStops()
if stops[1] then BridgeAPI.ReorderStop(stops[1].id, #stops) end

-- Enterarse de cada parada nueva
BridgeAPI.RegisterCallback("MiAddon", "STOP_ADDED", function(event, stop)
    print("Nueva parada:", stop.name, stop.zone)
end)

-- Elegir en el mapa la ruta guardada "Herboristería" (versión 3)
if BridgeAPI.version >= 3 then
    for _, route in ipairs(BridgeAPI.GetRoutes()) do
        if route.name == "Herboristería" then BridgeAPI.SelectRoute(route.id) end
    end
end
```

Desde el chat: `/run BridgeAPI.RouteTo(1429, 0.42, 0.65, {name = "Villadorada"})`

---

<a name="english"></a>
## English

Bridge offers an API so that other addons (or your `/run` macros) can create and manage stops and routes. It lives in the global table **`BridgeAPI`**.

### Before using it

```lua
if BridgeAPI and BridgeAPI.version >= 1 then
    -- Bridge is loaded
end
-- The route functions need BridgeAPI.version >= 2, and choosing the route on the
-- map (SelectRoute, GetSelectedRoute), BridgeAPI.version >= 3
```

If your addon uses it, add `## OptionalDeps: Bridge` to its `.toc` so Bridge loads first.

### Concepts

- **Coordinates:** `mapID` is Blizzard's uiMapID, and `x`, `y` go from 0 to 1, as in `C_Map`. If you pass a continent map, Bridge finds the zone underneath.
- **`id`:** every stop has a numeric identifier that **never changes**, even if the stop is reordered, renamed or moved.
- **Copies:** functions that return stops give **copies**; changing them does not affect Bridge.
- **AzerothGPS:** if it is loaded, every change updates its route. If not, stops are only shown on the map.
- **Routes (version 3):** what is walked is the **route chosen on the map** (the one the compass, the map and AzerothGPS follow), either a saved route or the **Temporary route**. All the stop functions work on it. The Temporary route is used by "go only there" actions (`RouteTo`, `exclusive`): they empty it, put the destination in it and choose it on the map, so a saved route is never emptied. Each character has its own chosen route and, on shared routes, its own progress.

A stop returned by the API has these fields:

| Field | Meaning |
|---|---|
| `id` | Fixed identifier |
| `index` | Position in the chosen route (1 = first) |
| `name` | Name |
| `zone` | Zone name |
| `mapID`, `x`, `y` | Zone and coordinates (0–1) |
| `source` | Who added it, if given (`"Questie"`, `"/way"`, `"import"`, the name of the player who shared it, your addon's name…) |
| `description` | Description, if any (shown in the tooltip) |
| `reached` | `true` if it has already been reached in the current walk (it stays saved in its route) |

A route returned by the API (version 2) has these fields:

| Field | Meaning |
|---|---|
| `id` | Fixed identifier (a number, or text for shared routes) |
| `name` | Name |
| `description` | Description, if any |
| `count` | Number of stops |
| `shared` | `true` if all the characters of the account see it |
| `circular` | `true` if it is circular: after the last stop it starts again from the first one (since Bridge 3.2) |
| `selected` | `true` if it is the one chosen on the map (version 3) |
| `temporary` | `true` if it is the Temporary route (version 3; only from `GetSelectedRoute()`, `GetRoutes()` doesn't include it) |
| `loaded` | Deprecated (version 2): same as `selected` |
| `modified` | Deprecated, only in `GetLoadedRoute()`: always `false` |

### Functions

| Function | Returns | What it does |
|---|---|---|
| `BridgeAPI.AddStop(mapID, x, y [, opts])` | `id` or `nil` | Adds a stop at the end of the chosen route |
| `BridgeAPI.RouteTo(mapID, x, y [, opts])` | `id` or `nil` | Empties the Temporary route, leaves this as its only stop (your corpse stays) and chooses the Temporary route on the map |
| `BridgeAPI.RemoveStop(id)` | `true`/`false` | Removes a stop |
| `BridgeAPI.ClearStops()` | — | Empties the Temporary route (your corpse stays); never a saved route |
| `BridgeAPI.RenameStop(id, name)` | `true`/`false` | Changes the name (the description is kept) |
| `BridgeAPI.MoveStop(id, mapID, x, y)` | `true`/`false` | Changes its position on the map |
| `BridgeAPI.ReorderStop(id, position)` | `true`/`false` | Changes its place in the route (1 = first) |
| `BridgeAPI.GetStop(id)` | stop or `nil` | One stop |
| `BridgeAPI.GetStops()` | list | The chosen route's stops, in order |
| `BridgeAPI.ShowStop(id)` | `true`/`false` | Opens the world map at the stop and flashes it |
| `BridgeAPI.GetDistance(id)` | yards or `nil` | Straight-line distance from the player. Always in yards, even if the player chose meters. `nil` if it can't be known (another continent, a dungeon…) |
| `BridgeAPI.HasAzerothGPS()` | `true`/`false` | Whether stops become a route |
| `BridgeAPI.GetRoutes()` | list | The saved routes, in alphabetical order (version 2) |
| `BridgeAPI.GetSelectedRoute()` | route or `nil` | The route chosen on the map (also the Temporary route, with `temporary = true`); `nil` if "None" is chosen (version 3) |
| `BridgeAPI.SelectRoute(id)` | `true`/`false` | Chooses a route on the map (also the Temporary route, with the `id` from `GetSelectedRoute`): it becomes the one followed (version 3) |
| `BridgeAPI.CreateRoute(name [, description])` | `id` or `nil` | Creates an empty saved route, with an optional description; prints a line in chat; doesn't choose it (version 2) |
| `BridgeAPI.RestartRoute()` | — | Restarts the chosen route: back to the first stop; fires no event (version 2) |
| `BridgeAPI.LoadRoute(id)` | `true`/`false` | **Deprecated** (version 2): routes are no longer loaded; it now chooses the saved route on the map, like `SelectRoute` |
| `BridgeAPI.GetLoadedRoute()` | route or `nil` | **Deprecated** (version 2): the saved route chosen on the map (`nil` if it is the Temporary route), with `modified = false` |
| `BridgeAPI.RegisterCallback(owner, event, fn)` | `true`/`false` | Listen to an event |
| `BridgeAPI.UnregisterCallback(owner [, event])` | — | Stop listening to one or all events |

**`opts`** (optional) for `AddStop` and `RouteTo`:

| Field | What it does |
|---|---|
| `name` | Stop name. If not given, the zone name. |
| `description` | Optional description; shown in the stop's tooltip |
| `exclusive` | `true` to go only there: empties the Temporary route, keeps only this one (except your corpse) and chooses the Temporary route on the map (`RouteTo` always does) |
| `source` | Text identifying who adds it (for example, your addon's name) |
| `silent` | `true` so Bridge does not print "Stop added" in chat |

Stops added through the API **never** show the naming box.

### Events

`fn(event, stop)` is called after every change to the **route chosen on the map**, wherever it comes from (the map, the Manage routes window, Questie, a `/way`, arriving at a stop in AzerothGPS, or another addon). `stop` is a copy. Changes to other routes fire no events, and neither does restarting the route.

| Event | When | `stop` |
|---|---|---|
| `STOP_ADDED` | A stop is added | The new one |
| `STOP_REMOVED` | A stop is removed | The removed one (`index` no longer applies) |
| `STOP_CHANGED` | A stop is renamed, its description changes, or it is moved | With the new data |
| `STOP_REACHED` | A stop is reached (it is not removed: it is marked as reached) | The reached one (`reached = true`) |
| `STOPS_REORDERED` | The order changes | — |
| `STOPS_CLEARED` | The chosen route is emptied | — |
| `ACTIVE_ROUTE_CHANGED` | Another route is chosen on the map (its stops become the API's stops), also when going only to a point if the Temporary route was not chosen | `{ id, name }` of the chosen route (`{}` if "None" is chosen) |

`owner` identifies the listener (for example, your addon's name). There is one function per owner and event: registering another one replaces it.

### Examples

```lua
-- Go to a point in Elwynn (map 1429)
local id = BridgeAPI.RouteTo(1429, 0.42, 0.65, { name = "Goldshire", source = "MyAddon" })

-- Add another stop without printing to chat
BridgeAPI.AddStop(1429, 0.32, 0.50, { name = "Mailbox", silent = true })

-- Move the first stop to the end
local stops = BridgeAPI.GetStops()
if stops[1] then BridgeAPI.ReorderStop(stops[1].id, #stops) end

-- Get notified of every new stop
BridgeAPI.RegisterCallback("MyAddon", "STOP_ADDED", function(event, stop)
    print("New stop:", stop.name, stop.zone)
end)

-- Choose the saved route "Herbalism" on the map (version 3)
if BridgeAPI.version >= 3 then
    for _, route in ipairs(BridgeAPI.GetRoutes()) do
        if route.name == "Herbalism" then BridgeAPI.SelectRoute(route.id) end
    end
end
```

From chat: `/run BridgeAPI.RouteTo(1429, 0.42, 0.65, {name = "Goldshire"})`
