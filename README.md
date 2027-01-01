# Bridge

[https://www.curseforge.com/wow/addons/bridge](https://www.curseforge.com/wow/addons/bridge)

> *[Versión en español más abajo](#espanol)*

## English

**Bridge** is an addon for **building routes** on the map (*waypoints*): you mark the places you want to go, and Bridge takes you through them, one after another.

Each place you mark is a **stop**: add it with a click, give it a name and a description, and see it on the map and the minimap with its number. An on-screen compass shows you which way to go, how far it is and when you'll get there; when you arrive, it moves on to the next stop.

Stops are grouped into **routes**: a herbalism circuit, the quests of a zone, your trainers… Choose a route in the selector at the bottom left of the world map and Bridge shows its stops and takes you through them; new stops go to that route. Share routes with all your characters if you wish: each one keeps its own progress. For a quick trip, the **Temporary route** takes you straight to a single point without touching your routes.

### ✨ Features

* **Stops on the world map**: add, move, rename and remove them with the mouse.
* **Routes**: save as many as you like and choose the one to follow from the map. The stops you reach turn grey until you restart the route.
* **Temporary route**: "go only there" actions (Alt+Shift+click, Questie's "Set route") use it, so your saved routes are never emptied.
* **Shared routes**: share a saved route with all the characters of your account; each one keeps its own progress on it.
* **Descriptions**: give a stop an optional description; it shows in its tooltip on the map and the minimap.
* **Names**: each stop can have its own; drop a stop on a map icon and it takes the icon's name.
* **Minimap**: stops also show while you walk; far-away ones sit on the edge, pointing the way.
* **Compass**: an on-screen arrow with the next stop's name, distance and estimated time of arrival. Click any stop on the map to be taken straight to it instead.
* **Arrival notice**: an on-screen banner, *"You have arrived at… · Next stop: …"*, with a line in chat and a sound. It can be turned off.
* **Your corpse**: when you die and release your spirit, the compass takes you to your body first; the stop goes away when you resurrect.
* **Manage routes**: a window with all your routes and their stops: create, rename, duplicate, delete (also several at once), search, reorder, and move or copy stops between routes.
* **Farming routes**: create them from your GatherMate2 nodes (one route per zone) and walk them in laps with **circular routes**.
* **Sharing**: send a stop or a whole route to your party, raid, guild or a player you target; players with Bridge can add it with one click, and the others are told where to get Bridge.
* **`/way` commands**: type coordinates in chat and they become stops.
* **Import and export**: paste a list of `/way` lines from a guide or website and they all become stops, in order (or a new route); export a route as `/way` lines to share it anywhere.
* **Yards or meters**, your choice.
* **Everything is saved** between sessions.

---

### ⚙️ Installation

**With the CurseForge app (recommended):** search for **Bridge** in the CurseForge app, under World of Warcraft (WoW Forever), and click **Install**. The app keeps it up to date.

**By hand:**

1. Close the game.
2. Download the zip from the CurseForge page and copy the `Bridge` folder into `World of Warcraft/<your version>/Interface/AddOns/`. *(On WoW Forever, `<your version>` is the Forever folder, for example `_forever_`).*
   * **On Mac**, the folder is usually in `/Applications/World of Warcraft/`. If you can't find it: Battle.net app → game's gear icon → **Show in Finder**.
3. Start the game. The chat should show: `Bridge: Version … loaded`.

> **Note:** if the game flags it as "out of date", type `/dump select(4, GetBuildInfo())` and put that number on the `## Interface:` line of the `Bridge.toc` file.

---

### 🔄 Migration from v1 and v2

**From 2.x to 3.0** you don't lose anything either:

* Routes are no longer **loaded** into the Current route: you choose the route to follow in the selector at the bottom left of the map. The ▶ (Load) button and the "(modified)" label are gone.
* The Current route is now the **Temporary route**.
* If your Current route still matched the route you had loaded, that route is chosen on the map, with the stops you had already reached; the Temporary route is left empty. If you had changed it, the Temporary route is chosen, with everything it had (duplicate it with + to keep it as a saved route).
* The "Bridge" button is now the Bridge icon, next to the route selector at the bottom left of the map.
* `/bridge route load` is now `/bridge route select` (`load` still works).

**From 1.x**:

* Your stops become a saved route called **"My route"**, which is chosen on the map, so you carry on where you were.
* The **"Keep stops between sessions"** option is gone: routes are always saved.
* "Manage stops" is now **Manage routes**.
* Your stops are converted the first time you log in with each character. If you go back to a 1.x version afterwards, it won't show them.

---

### 🖱️ Usage

Open the world map (**M** key).

| What you want to do | Windows | Mac |
|---|---|---|
| Add a stop to the route chosen on the map | **Alt + click** on the map | **⌥ Option + click** |
| Add a stop named after a map icon *(wait for its tooltip)* | **Alt + click** on the icon | **⌥ + click** on the icon |
| Go only to that point (in the Temporary route) | **Alt + Shift + click** | **⌥ + ⇧ + click** |
| Be guided to a stop without changing the route *(click it again to go back to the route)* | **Click** on it | Same |
| Remove a stop | **Alt + click** on it | **⌥ + click** on it |
| Move a stop | **Alt + drag** | **⌥ + drag** |
| Stop menu (edit name and description, share, remove) | **Alt + right-click** | **⌥ + two-finger click** |
| See name, distance and coordinates | Hover over it | Same |

When you add a stop, a small box shows a suggested name: **Enter** accepts it (or type another one), **Esc** cancels.

> On Mac, **Ctrl** is the Control key (⌃), not Command (⌘). `Ctrl + click` places the game's own map pin, which Bridge leaves alone.

> You can use **Shift** instead of Alt (Bridge menu ▸ **Settings** ▸ **Keys**): Shift + click adds or removes a stop, Shift + drag moves it, Shift + right-click opens its menu and **Ctrl + Shift + click** goes only to that point. With EasyFind GPS loaded, Bridge uses Shift unless you choose otherwise, because Alt + click on the map also starts EasyFind's directions.

#### Route selector and Bridge button

At the bottom left of the world map there are two buttons:

* The **route selector** shows the route you are following. Click it to choose another one: the Temporary route or one of your saved routes (shared ones in blue), or **None** to follow no route (no pins, compass or notices; the Temporary route keeps its stops, and adding a stop chooses it again). The chosen route is the one shown on the map and the minimap, followed by the compass and AzerothGPS, and the one that gets new stops (Alt+click, `/way`, Questie, other addons, stops shared with you). Each character has its own choice.
* The **Bridge icon**, next to it, opens Bridge's menu.

Bridge's menu:

* **Turn on route mode**: while it is on (the icon glows green), a plain click adds stops. It turns off when you close the map.
* **Manage routes…**: on the left, your routes (the Temporary route first, then the saved ones in alphabetical order; the compass arrow marks the route chosen on the map); on the right, the stops of the route you select in the window (each with its name, its description if it has one, and below, its zone and coordinates). Selecting a route in this window does not choose it on the map.
  * The **Temporary route** is always first. "Go only there" actions (Alt+Shift+click, Questie's "Set route", `BridgeAPI.RouteTo`) empty it, put the destination in it and choose it on the map, so a saved route is never emptied; your corpse stays. You can keep adding stops to it while it is chosen. It can't be renamed or deleted.
  * Your **saved routes** are walked directly: choose one on the map and go. Stops you reach turn grey until you restart the route (`/bridge route restart`).
  * **Shared with my characters** (in the menu of a saved route): the route is seen and edited by all the characters of your account, and shows in blue in the list. Each character keeps its own progress on it. Unsharing it (after confirming) keeps it only for this character.
  * **Circular** (in the same menu): when you reach the route's last stop, it starts again from the first one (the stops are no longer greyed out and the arrival notice says a lap is done). Ideal for farming laps; routes created from GatherMate2 are circular.
  * **New route** (the **+** button at the top right of the routes column) asks for a name and an optional description (shown when you hover the route in the list) and creates an empty route (with GatherMate2 loaded, + offers **New route** or **Create from GatherMate2**: see Synergies). The arrow next to the route's name opens its menu: on a saved route, **Edit name and description**, **Duplicate route** (a copy with all its stops), **Shared with my characters**, **Circular** and **Delete route** (with its stops, after confirming; if it was chosen, the Temporary route is chosen); on the Temporary route, **Duplicate route** and **Empty Temporary route** (after confirming).
  * The search box on top looks in route names and in the stops of every route (name, description and zone): the list shows the matching routes (e.g. (2/5): 2 of its 5 stops match), and matches are highlighted in gold.
  * **Select** (top right) deletes several at once: every saved route and stop gets a checkbox (not the Temporary route or your corpse). Shift+click also marks everything in between; **Select all** / **Deselect all** in each column (next to "Routes" and after the route's name) mark or unmark them all (when searching, only what matches). **Delete selected** deletes the marked routes and stops after one confirmation. Esc or **Done** leaves selection.
  * Jump to a stop on the map (its pin flashes), edit its name and description, remove it, and reorder by dragging rows (by the handle, the two lines on the left, or anywhere on the row). To move a stop to another route, drag it onto that route in the list on the left, or right-click it and choose **Move to**. To copy it instead (the original stays), hold Shift when you drop it, or choose **Copy to**. The right-click menu also has **Edit name and description** and, at the end, **Remove**.
  * **Share route** (three dots, at the top right): sends the route to your party, raid, battleground, guild or the player you target. Players with Bridge see *Add this route: [name (N stops)]* in the chat; one click saves it as one of their saved routes (their chosen route does not change). Players without Bridge see where to get it. The link works until they reload or log out. Up to 100 stops; your corpse is not sent. The Temporary route is shared as *<character>'s route*.
  * Two more buttons at the top right: **Export route** (arrow going up) shows the route as a list of `/way` lines ready to copy (with the map number instead of the zone name, so it works in any game language; descriptions are not included). **Import stops** (arrow going down) opens a box where you can paste many `/way` lines at once into the route shown in the window: each one becomes a stop, in order (with or without `/way` in front). Lines repeating a stop you already have are skipped, and you can tick a box to clear the route's stops first, or **Import as a new route** (if the text starts with `# Bridge: <name>`, as exported routes do, that name is suggested and the box is ticked for you). Lines starting with `#` are ignored.
  * **Esc** closes this window (not the map). If you opened it with the map open, it also closes when the map closes (for example, when you open the character sheet).
* **Share route** ▸ party, raid, battleground, guild or your target: shares the route chosen on the map, as **Share route** in Manage routes does.
* **Settings** ▸
  * **Keys** ▸ **Alt+click** or **Shift+click** (see Usage). Alt by default; Shift if EasyFind GPS is loaded.
    * **Ctrl+click: the game's map pin becomes a stop** (off by default): when you place the game's own map pin with Ctrl+click on the world map (also on one of the game's quest markers), Bridge adds it as a stop at the end of the route chosen on the map, with the icon's name if it has one, and removes the game's pin so there's only one mark. Pins other addons place are left alone.
  * **Units** ▸ **Yards** or **Meters**. Meters by default (yards if the game is in US English).
  * **Show compass** (off by default).
  * **Show notices** (on by default): the arrival banner, the chat line and the sound at each stop. Turn it off to reach stops silently: the route still advances.
  * **Ask for a name when adding** (on by default). The box also has an optional **Description** field (Tab to move to it); the description shows in the stop's tooltip on the map and the minimap. You can add or change it later with **Edit name and description**.
  * **Tell me about new versions** (on by default): a line in the chat when another player in your group or guild has a newer Bridge. `/bridge newversion` shows what it looks like.

To move these buttons: **Shift + drag** any of them (`/bridge button reset` puts them back).

#### Compass and arrival

The compass points in a straight line to the next stop you haven't reached yet and shows, above the stop's name, the route you are following and your position in it (e.g. Herbalism · 3/12), then the distance and the estimated time of arrival (ETA), worked out from how fast you are getting closer; it is hidden while you are standing still or moving away. Drag it to move it. If you click a stop on the map, the compass takes you to that one instead (it says "Destination" on top, and shows even if it is turned off); when you get there, or click it again, it goes back to the route. Within 10 yards, the stop is marked as reached (it stays saved in its route and turns grey on the map, the minimap and the Manage routes list until you restart the route), the arrival notice shows up (if turned on) and the compass moves on to the next stop. After the last one, the notice says the route is completed (on a circular route, it starts a new lap instead). The compass is what detects your arrival: if it is turned off, the route doesn't advance.

#### Your corpse

If you die and release your spirit, the first thing you need is to get back to your body. So Bridge adds your corpse as the **first stop** (it is kept in the Temporary route, and the compass and AzerothGPS take you there first, whatever route you are following): the compass takes you to it and, when you resurrect, the stop goes away and you carry on with the stops you already had, in the same order. It doesn't matter how you resurrect: at your corpse, at the spirit healer, or when another player resurrects you. It is not added if you die inside a dungeon.

---

### ⌨️ Commands

Almost everything is done from the map and the button.

| Command | Result |
|---|---|
| `/bridge` | Help. |
| `/bridge manage` | Open the "Manage routes" window. |
| `/bridge import` | Paste a list of `/way` lines to add them as stops to the route chosen on the map. |
| `/bridge route list` | List your routes (the chosen one is marked "on the map"). |
| `/bridge route select <name>` | Choose a route on the map (part of the name is enough if only one route matches; also the Temporary route). |
| `/bridge route new <name>` | Create an empty route. |
| `/bridge route restart` | Restart the route chosen on the map. |
| `/bridge clear` | Empty the Temporary route (your corpse stays). |
| `/bridge markers` | Show or hide the markers (map and minimap). |
| `/bridge size N` | Marker size, 30 to 200 (%). |
| `/bridge button` | Show or hide the map buttons (route selector and Bridge icon). |
| `/bridge button reset` | Put the map buttons back in place. |
| `/bridge version` | Check the installed version. |
| `/way zone x y name` | Add a stop to the route chosen on the map (e.g. `/way Elwynn Forest 42 65 Goldshire`). |
| `/way reset all` | Empty the Temporary route. |
| `/way reset <zone>` | Remove the chosen route's stops in that zone. |
| `/way reset not <zone>` | Remove the chosen route's stops in other zones. |
| `/cway` | The closest stop becomes the next one. |

---

### 🤝 Synergies

Bridge works on its own, but it gets along with these addons:

* **GatherMate2**: create farming routes from the nodes you have gathered. In Manage routes, the **+** button offers **Create from GatherMate2**: mark the zones and node types you want (or everything) and Bridge creates one circular route per zone, sorted into a short circuit. Bridge reads your nodes in game through GatherMate2 itself; without it, the + button works as usual.
* **Leatrix Maps**: Bridge works on the world map, so it works just the same with Leatrix Maps' enhanced map.
* **MapScout**: your saved routes and their stops (and the Temporary route, while it is the chosen one) show up in its search on the world map (search `@bridge` to see only them). Each route is one row with its stops under it, by name and in route order, each saying its route and number (e.g. Herbalism · 3/12). The route chosen on the map comes first and unfolded; the others come folded: click their **+** to see their stops. A route is found by its name or by the name of any of its stops. You can turn them off in MapScout's options.
  * With MapScout's results list open, hovering a stop (on the map or in Manage routes) lights up its result in the list and on the map: the stop's own result or, if it isn't listed, what is on that spot (a mailbox, a vein). Needs MapScout 1.1 or later.
  * The other way round: hovering a MapScout result lights up the stops of the route chosen on the map that are on that spot, on the map and the minimap. A Bridge result lights its own stop (or every stop of a route); a vein or an herb lights the stops on any of its points.
  * Picking a stop of the route chosen on the map in MapScout's list takes the map there and makes its pin flash, as when you jump to it from Manage routes. Needs MapScout 1.1 or later.
  * Right-click a MapScout result:
    * **Set route**, as Questie's: the Temporary route keeps only that place (your corpse stays) and is chosen on the map.
      With the **GPS** button on (EasyFind GPS), just picking a place in MapScout's search (click, Enter or a recent search) does this, and EasyFind GPS starts guiding you there. Not for results at many places (veins, herbs, creatures in several zones, items) nor for your own Bridge stops.
    * **Add to route** ▸ one of your saved routes: the place is added as a stop at the end of that route, with the result's name.
    * On a vein or an herb (its row that groups every point): **Create farming route** makes a new saved route with every point, circular and sorted into a short circuit, named after the result and its zone, and chooses it on the map (a big one once it is sorted). Set route and Add to route are on each of its points instead.
* **Questie**:
  * Right-click a quest in the tracker (or one of its objectives):
    * **Set route**: leaves the nearest objective as the only stop of the Temporary route and chooses it on the map.
    * **Add as stop**: adds the nearest objective at the end of the route chosen on the map.
  * **Ctrl+click on a Questie icon on the world map** (quest giver, objective…) adds it as a stop at the end of the route chosen on the map, with the icon's name; with the **GPS** button on, EasyFind GPS guides you there. Questie keeps only one point at a time: Ctrl+click on another icon replaces that stop, and Ctrl+click again on the same icon removes it. Where the game's own quest marker sits on top of Questie's icon, Ctrl+click goes to the game and places its map pin instead. Only while TomTom is not enabled (see **TomTom** below).
* **AzerothGPS**: it gets the route chosen on the map, and every change to it (or choosing another route) updates its route right away; it follows the roads, is drawn on the minimap and gives directions.
  * With AzerothGPS running, Bridge draws nothing on the minimap or in its windows: AzerothGPS already marks the stops. It is also the one that detects when you arrive.
  * ⚠️ **Limitation:** information only flows from Bridge to AzerothGPS. AzerothGPS does not let other addons read its route, so if you remove a stop from the AzerothGPS map, Bridge won't know. Always remove them from the world map or the Manage routes window.
* **EasyFind GPS**: its Alt + click on the map starts its directions, and it has no option to turn that off. So that one click doesn't do both things, Bridge uses **Shift** for its stops while EasyFind GPS is loaded (you can change it in Bridge's menu).
  * With the **GPS** button on (next to the route selector on the map; it shows only with EasyFind GPS loaded, bright green when on, dark green when off; off by default), it gets every stop still to reach on the route chosen on the map as one trip, your corpse first, and finds the way and guides you. Changing the route or choosing another one updates it; on a circular route, each new lap is sent again. Big routes take a few seconds to plan (about 4 s for 100 stops), without freezing the game.
  * While EasyFind GPS guides you along Bridge's route, Bridge hides its compass so there is only one guide on screen; it comes back when the route ends or you turn the option off. Bridge's pins on the map and the minimap stay, and Bridge still notices when you reach each stop.
  * If you start a route of your own in EasyFind GPS, Bridge leaves it alone until you change something in Bridge, and only clears EasyFind's route when it was the one Bridge sent.
* **TomTom**: using it together with Bridge is not recommended, because you would see points twice and each would keep its own list. You don't need it either: many addons (leveling guides, rare scanners…) send their points to TomTom. When TomTom is not enabled, Bridge picks up those points instead and adds them to the route chosen on the map, so those addons keep working just the same.

---

### 🌍 Languages

* **Spanish**: when the game is in Spanish.
* **English**: in any other language.

---

### 🧩 For developers

* **API**: Bridge has a public API, `BridgeAPI`, so other addons or your macros (`/run`) can create and manage stops, work with routes and choose the one on the map (version 3) and get notified of changes. It is documented in [API.md](https://github.com/calderon/bridge/blob/main/API.md).
* **Diagnostics**: `/bridge diag` shows the addon's status; `/bridge debug` turns on debug messages; `/bridge copy` opens a window with the latest messages, already selected for copying (**Ctrl + C**, or **⌘ + C** on Mac).
* **Saved data**: `World of Warcraft/<your version>/WTF/Account/<ACCOUNT>/<realm>/<character>/SavedVariables/Bridge.lua` (shared routes: `World of Warcraft/<your version>/WTF/Account/<ACCOUNT>/SavedVariables/Bridge.lua`). The game writes it when you reload (`/reload`) or log out.
* **License**: Bridge is *All Rights Reserved*: its code may not be copied, modified or re-uploaded without permission. Using the public API from your own addon is free and needs no permission.

---

### 🐞 Contact and bug reports

* **Bugs**: please report them on GitHub, at [github.com/calderon/bridge/issues](https://github.com/calderon/bridge/issues). Tell us what you did and what happened, and include the output of `/bridge diag` (it opens in a window, ready to copy).
* **Ideas and comments**: open an issue there too, or leave a comment on the CurseForge project page.

<br>

---
---

<a name="espanol"></a>
## Español


**Bridge** es un addon para **crear rutas** en el mapa (*waypoints*): marcas los sitios a los que quieres ir y Bridge te lleva por ellos, uno detrás de otro.

Cada sitio que marcas es una **parada**: la pones con un clic, le das un nombre y una descripción, y la ves en el mapa y en el minimapa con su número. Una brújula en pantalla te indica hacia dónde ir, a qué distancia está y cuándo llegarás; al llegar, pasa a la siguiente parada.

Las paradas se agrupan en **rutas**: un circuito de herboristería, las misiones de una zona, tus instructores… Elige una ruta en el selector de abajo a la izquierda del mapa del mundo y Bridge muestra sus paradas y te lleva por ellas; las paradas nuevas van a esa ruta. Comparte rutas con todos tus personajes si te apetece: cada uno lleva su propio progreso. Para ir a un solo sitio, la **Ruta temporal** te lleva directo sin tocar tus rutas.

### ✨ Funciones

* **Paradas en el mapa del mundo**: añadir, mover, renombrar y quitar con el ratón.
* **Rutas**: guarda todas las que quieras y elige desde el mapa la que quieres seguir. Las paradas a las que llegas se ponen en gris hasta que reinicias la ruta.
* **Ruta temporal**: las acciones de "ir solo ahí" (Alt+Mayús+clic, "Establecer ruta" de Questie) la usan, así que tus rutas guardadas nunca se vacían.
* **Rutas compartidas**: comparte una ruta guardada con todos los personajes de tu cuenta; cada uno lleva en ella su propio progreso.
* **Descripciones**: añade a una parada una descripción opcional; sale en su tooltip del mapa y del minimapa.
* **Nombres**: cada parada puede tener el suyo; si pones la parada sobre un icono del mapa, toma su nombre.
* **Minimapa**: las paradas también se ven al ir caminando; las lejanas se quedan en el borde, señalando hacia dónde están.
* **Brújula**: flecha en pantalla con el nombre de la siguiente parada, la distancia y el tiempo estimado de llegada. Haz clic en cualquier parada del mapa para que te lleve directamente a ella.
* **Aviso al llegar**: un cartel en pantalla, *"Has llegado a… · Siguiente parada: …"*, con una línea en el chat y un sonido. Se puede desactivar.
* **Tu cadáver**: al morir y liberar el espíritu, la brújula te lleva primero a tu cuerpo; la parada se quita al resucitar.
* **Gestionar rutas**: una ventana con todas tus rutas y sus paradas: crear, renombrar, duplicar, borrar (también varias a la vez), buscar, reordenar, y mover o copiar paradas entre rutas.
* **Rutas de farmeo**: créalas con tus nodos de GatherMate2 (una ruta por zona) y recórrelas dando vueltas con las **rutas circulares**.
* **Compartir**: manda una parada o una ruta entera a tu grupo, banda, hermandad o al jugador que tengas de objetivo; quien tenga Bridge puede añadirla con un clic, y a los demás se les dice dónde conseguir Bridge.
* **Comandos `/way`**: escribe coordenadas en el chat y se convierten en paradas.
* **Importar y exportar**: pega una lista de líneas `/way` de una guía o una web y todas se convierten en paradas, en orden (o en una ruta nueva); exporta una ruta como líneas `/way` para compartirla donde quieras.
* **Yardas o metros**, a tu elección.
* **Todo se guarda** entre sesiones.

---

### ⚙️ Instalación

**Con la app de CurseForge (recomendado):** busca **Bridge** en la app de CurseForge, dentro de World of Warcraft (WoW Forever), y pulsa **Instalar**. La app lo mantiene al día.

**A mano:**

1. Cierra el juego.
2. Descarga el zip desde la página de CurseForge y copia la carpeta `Bridge` en `World of Warcraft/<tu versión>/Interface/AddOns/`. *(En WoW Forever, `<tu versión>` es la carpeta de Forever, por ejemplo `_forever_`).*
   * **En Mac**, la carpeta suele estar en `/Aplicaciones/World of Warcraft/`. Si no la encuentras: app de Battle.net → rueda dentada del juego → **Mostrar en el Finder**.
3. Abre el juego. En el chat debe aparecer: `Bridge: Versión … cargada`.

> **Nota:** si el juego lo marca como "desactualizado", escribe `/dump select(4, GetBuildInfo())` y pon ese número en la línea `## Interface:` del archivo `Bridge.toc`.

---

### 🔄 Migración desde la v1 y la v2

**De la 2.x a la 3.0** tampoco pierdes nada:

* Las rutas ya no se **cargan** en la Ruta actual: eliges la ruta que quieres seguir en el selector de abajo a la izquierda del mapa. Desaparecen el botón ▶ (Cargar) y el "(modificada)".
* La Ruta actual pasa a ser la **Ruta temporal**.
* Si tu Ruta actual seguía igual que la ruta que habías cargado, esa ruta queda elegida en el mapa, con las paradas a las que ya habías llegado, y la Ruta temporal se queda vacía. Si la habías cambiado, queda elegida la Ruta temporal con todo lo que tenía (duplícala con + para guardarla como ruta).
* El botón "Bridge" ahora es el icono de Bridge, junto al selector de ruta, abajo a la izquierda del mapa.
* `/bridge route load` ahora es `/bridge route select` (`load` sigue funcionando).

**Desde la 1.x**:

* Tus paradas pasan a una ruta guardada llamada **"Mi ruta"**, que queda elegida en el mapa, así que sigues por donde ibas.
* Desaparece la opción **"Guardar paradas entre sesiones"**: las rutas se guardan siempre.
* "Gestionar paradas" ahora es **Gestionar rutas**.
* Tus paradas se convierten la primera vez que entras con cada personaje. Si después vuelves a una versión 1.x, no las verá.

---

### 🖱️ Uso

Abre el mapa del mundo (tecla **M**).

| Qué quieres hacer | Windows | Mac |
|---|---|---|
| Añadir una parada a la ruta elegida en el mapa | **Alt + clic** en el mapa | **⌥ Opción + clic** |
| Añadir una parada con el nombre de un icono *(espera a que salga su tooltip)* | **Alt + clic** sobre el icono | **⌥ + clic** sobre el icono |
| Ir solo a ese punto (en la Ruta temporal) | **Alt + Mayús + clic** | **⌥ + ⇧ + clic** |
| Ir a una parada sin cambiar la ruta *(otro clic sobre ella vuelve a la ruta)* | **Clic** sobre ella | Igual |
| Quitar una parada | **Alt + clic** sobre ella | **⌥ + clic** sobre ella |
| Mover una parada | **Alt + arrastrar** | **⌥ + arrastrar** |
| Menú de la parada (editar nombre y descripción, compartir, quitar) | **Alt + clic derecho** | **⌥ + clic con dos dedos** |
| Ver nombre, distancia y coordenadas | Pasar el ratón por encima | Igual |

Al añadir una parada sale una cajita con un nombre propuesto: **Intro** acepta (o escribe otro), **Esc** cancela.

> En Mac, **Ctrl** es la tecla Control (⌃), no Comando (⌘). `Ctrl + clic` pone el pin normal del juego, que Bridge no toca.

> Puedes usar **Mayús** en vez de Alt (menú de Bridge ▸ **Ajustes** ▸ **Teclas**): Mayús + clic añade o quita una parada, Mayús + arrastrar la mueve, Mayús + clic derecho abre su menú y **Ctrl + Mayús + clic** va solo a ese punto. Con EasyFind GPS cargado, Bridge usa Mayús salvo que elijas otra cosa, porque Alt + clic en el mapa también inicia el camino de EasyFind.

#### Selector de ruta y botón Bridge

Abajo a la izquierda del mapa del mundo hay dos botones:

* El **selector de ruta** muestra la ruta que sigues. Haz clic para elegir otra: la Ruta temporal o una de tus rutas guardadas (las compartidas, en azul), o **Ninguna** para no seguir ninguna ruta (sin pines, brújula ni avisos; la Ruta temporal conserva sus paradas, y al añadir una parada se vuelve a elegir). La ruta elegida es la que se ve en el mapa y el minimapa, la que siguen la brújula y AzerothGPS, y la que recibe las paradas nuevas (Alt+clic, `/way`, Questie, otros addons, paradas que te comparten). Cada personaje tiene su propia elección.
* El **icono de Bridge**, a su lado, abre el menú de Bridge.

El menú de Bridge:

* **Activar modo ruta**: mientras está activo (el icono brilla en verde), basta un clic normal para añadir paradas. Se desactiva al cerrar el mapa.
* **Gestionar rutas…**: a la izquierda, tus rutas (la Ruta temporal la primera y después las guardadas por orden alfabético; la flecha de la brújula marca la ruta elegida en el mapa); a la derecha, las paradas de la ruta que marques en la ventana (cada una con su nombre, su descripción si la tiene y, debajo, su zona y coordenadas). Marcar una ruta en esta ventana no la elige en el mapa.
  * La **Ruta temporal** va siempre la primera. Las acciones de "ir solo ahí" (Alt+Mayús+clic, "Establecer ruta" de Questie, `BridgeAPI.RouteTo`) la vacían, ponen ahí el destino y la eligen en el mapa, así que nunca se vacía una ruta guardada; tu cadáver se queda. Mientras está elegida, puedes seguir añadiéndole paradas. No se puede renombrar ni borrar.
  * Tus **rutas guardadas** se recorren directamente: elige una en el mapa y en marcha. Las paradas a las que llegas se ponen en gris hasta que reinicias la ruta (`/bridge route restart`).
  * **Compartida con mis personajes** (en el menú de una ruta guardada): la ruta la ven y editan todos los personajes de tu cuenta, y sale en azul en la lista. Cada personaje lleva en ella su propio progreso. Al dejar de compartirla (tras confirmarlo), se queda solo para este personaje.
  * **Circular** (en el mismo menú): al llegar a la última parada de la ruta, vuelve a empezar por la primera (las paradas dejan de estar en gris y el aviso de llegada dice que has completado una vuelta). Ideal para dar vueltas farmeando; las rutas creadas desde GatherMate2 son circulares.
  * **Nueva ruta** (el botón **+** arriba a la derecha de la columna de rutas) pide un nombre y una descripción opcional (sale al pasar el ratón por la ruta en la lista) y crea una ruta vacía (con GatherMate2 cargado, + ofrece **Nueva ruta** o **Crear desde GatherMate2**: ver Sinergias). La flecha junto al nombre de la ruta abre su menú: en una ruta guardada, **Editar nombre y descripción**, **Duplicar ruta** (una copia con todas sus paradas), **Compartida con mis personajes**, **Circular** y **Borrar ruta** (con sus paradas, tras confirmarlo; si era la elegida, se elige la Ruta temporal); en la Ruta temporal, **Duplicar ruta** y **Vaciar Ruta temporal** (tras confirmarlo).
  * El buscador de arriba mira en los nombres de las rutas y en las paradas de todas ellas (nombre, descripción y zona): la lista muestra las rutas que coinciden (p. ej. (2/5): coinciden 2 de sus 5 paradas) y las coincidencias se resaltan en dorado.
  * **Seleccionar** (arriba a la derecha) borra varias a la vez: cada ruta guardada y cada parada lleva una casilla (no la Ruta temporal ni tu cadáver). Mayús+clic marca también todo lo de en medio; **Marcar todo** / **Desmarcar todo** en cada columna (junto a "Rutas" y tras el nombre de la ruta) las marcan o desmarcan todas (al buscar, solo lo que coincide). **Borrar seleccionados** borra las rutas y paradas marcadas tras una sola confirmación. Esc o **Terminar** sale de la selección.
  * Puedes ir a una parada en el mapa (su pin parpadea), editar su nombre y descripción, quitarla y cambiar el orden arrastrando las filas (por el asa, las dos rayas de la izquierda, o por cualquier parte de la fila). Para mover una parada a otra ruta, arrástrala sobre esa ruta en la lista de la izquierda, o haz clic derecho sobre ella y elige **Mover a**. Para copiarla (la original se queda), mantén pulsada Mayús al soltarla, o elige **Copiar a**. El menú del clic derecho tiene también **Editar nombre y descripción** y, al final, **Quitar**.
  * **Compartir ruta** (tres puntos, arriba a la derecha): manda la ruta a tu grupo, banda, campo de batalla, hermandad o al jugador que tengas de objetivo. Quien tenga Bridge ve *Añade esta ruta: [nombre (N paradas)]* en el chat; con un clic se guarda entre sus rutas guardadas (su ruta elegida no cambia). Quien no lo tenga ve dónde conseguirlo. El enlace sirve hasta que recarga o sale del juego. Hasta 100 paradas; tu cadáver no se manda. La Ruta temporal se comparte como *Ruta de <personaje>*.
  * Otros dos botones arriba a la derecha: **Exportar ruta** (flecha hacia arriba) muestra la ruta como una lista de líneas `/way` lista para copiar (con el número de mapa en vez del nombre de la zona, para que sirva en cualquier idioma del juego; sin las descripciones). **Importar paradas** (flecha hacia abajo) abre un cuadro donde puedes pegar muchas líneas `/way` a la vez en la ruta que ves en la ventana: cada una se convierte en una parada, en orden (con o sin `/way` delante). Las líneas que repiten una parada que ya tienes se saltan, y puedes marcar una casilla para borrar antes las paradas de la ruta, o **Importar como ruta nueva** (si el texto empieza por `# Bridge: <nombre>`, como las rutas exportadas, se propone ese nombre y la casilla se marca sola). Las líneas que empiezan por `#` se ignoran.
  * **Esc** cierra esta ventana (no el mapa). Si la abriste con el mapa abierto, se cierra también cuando se cierra el mapa (por ejemplo, al abrir la hoja de personaje).
* **Compartir ruta** ▸ grupo, banda, campo de batalla, hermandad o tu objetivo: comparte la ruta elegida en el mapa, como **Compartir ruta** en Gestionar rutas.
* **Ajustes** ▸
  * **Teclas** ▸ **Alt+clic** o **Mayús+clic** (ver Uso). De entrada, Alt; Mayús si EasyFind GPS está cargado.
    * **Ctrl+clic: la chincheta del juego se vuelve parada** (apagado de entrada): cuando pones la chincheta del propio juego con Ctrl+clic en el mapa del mundo (también sobre una de las marcas de misión del juego), Bridge la añade como parada al final de la ruta elegida en el mapa, con el nombre del icono si lo tiene, y quita la chincheta del juego para que haya una sola marca. Las chinchetas que ponen otros addons no se tocan.
  * **Unidades** ▸ **Yardas** o **Metros**. De entrada, metros (yardas si el juego está en inglés de EE. UU.).
  * **Mostrar brújula** (desactivada de entrada).
  * **Mostrar avisos** (activado de entrada): el cartel de llegada, la línea en el chat y el sonido en cada parada. Desactívalo para llegar a las paradas sin avisos: la ruta sigue avanzando.
  * **Pedir nombre al añadir** (activado de entrada). La caja tiene además un campo opcional de **Descripción** (Tab para pasar a él); la descripción sale en el tooltip de la parada en el mapa y el minimapa. Puedes añadirla o cambiarla después con **Editar nombre y descripción**.
  * **Avisarme de versiones nuevas** (activado de entrada): una línea en el chat cuando otro jugador de tu grupo o hermandad tiene un Bridge más nuevo. `/bridge newversion` enseña cómo es.

Para mover estos botones: **Mayús + arrastrar** cualquiera de ellos (`/bridge button reset` los devuelve a su sitio).

#### Brújula y llegada

La brújula apunta en línea recta a la siguiente parada a la que aún no has llegado y muestra, sobre el nombre de la parada, la ruta que sigues y en qué parada vas (p. ej. Herboristería · 3/12), y después la distancia y el tiempo estimado de llegada, calculado según lo rápido que te acercas; no aparece si estás parado o te alejas. Arrástrala para moverla. Si haces clic en una parada del mapa, la brújula te lleva a esa (arriba pone "Destino", y sale aunque esté desactivada); al llegar, o con otro clic sobre ella, vuelve a la ruta. Cuando estás a menos de 10 yardas, la parada queda marcada como alcanzada (sigue guardada en su ruta y se ve en gris en el mapa, el minimapa y la lista de Gestionar rutas hasta que reinicies la ruta), sale el aviso (si está activado) y la brújula pasa a la siguiente. Tras la última, el aviso dice que la ruta está completada (en una ruta circular, empieza otra vuelta). Es la brújula la que detecta la llegada: si está desactivada, la ruta no avanza.

#### Tu cadáver

Si mueres y liberas el espíritu, lo primero que necesitas es volver a por tu cuerpo. Por eso Bridge añade tu cadáver como **primera parada** (se guarda en la Ruta temporal, y la brújula y AzerothGPS te llevan primero a él, sigas la ruta que sigas): la brújula te lleva hasta él y, cuando resucitas, la parada desaparece y sigues con las paradas que ya tenías, en el mismo orden. Da igual cómo resucites: en el cadáver, con el ángel o porque te resucita otro jugador. Si mueres dentro de una mazmorra no se añade.

---

### ⌨️ Comandos

Casi todo se hace desde el mapa y el botón. Los comandos se escriben siempre en inglés.

| Comando | Qué hace |
|---|---|
| `/bridge` | Ayuda. |
| `/bridge manage` | Abrir la ventana "Gestionar rutas". |
| `/bridge import` | Pegar una lista de líneas `/way` para añadirlas como paradas a la ruta elegida en el mapa. |
| `/bridge route list` | Ver tus rutas (la elegida sale marcada "en el mapa"). |
| `/bridge route select <nombre>` | Elegir una ruta en el mapa (basta con parte del nombre si solo coincide una ruta; también la Ruta temporal). |
| `/bridge route new <nombre>` | Crear una ruta vacía. |
| `/bridge route restart` | Reiniciar la ruta elegida en el mapa. |
| `/bridge clear` | Vaciar la Ruta temporal (tu cadáver se queda). |
| `/bridge markers` | Mostrar u ocultar los marcadores (mapa y minimapa). |
| `/bridge size N` | Tamaño de los marcadores, de 30 a 200 (%). |
| `/bridge button` | Mostrar u ocultar los botones del mapa (selector de ruta e icono de Bridge). |
| `/bridge button reset` | Devolver los botones del mapa a su sitio. |
| `/bridge version` | Ver la versión instalada. |
| `/way zona x y nombre` | Añadir una parada a la ruta elegida en el mapa (p. ej. `/way Bosque de Elwynn 42 65 Villadorada`). |
| `/way reset all` | Vaciar la Ruta temporal. |
| `/way reset <zona>` | Quitar las paradas de la ruta elegida en esa zona. |
| `/way reset not <zona>` | Quitar las paradas de la ruta elegida en las demás zonas. |
| `/cway` | La parada más cercana pasa a ser la siguiente. |

---

### 🤝 Sinergias

Bridge funciona solo, pero se lleva bien con estos addons:

* **GatherMate2**: crea rutas de farmeo con los nodos que has recogido. En Gestionar rutas, el botón **+** ofrece **Crear desde GatherMate2**: marca las zonas y los tipos de nodo que quieras (o todo) y Bridge crea una ruta circular por zona, ordenada en un circuito corto. Bridge lee tus nodos en el juego a través del propio GatherMate2; sin él, el botón + funciona como siempre.
* **Leatrix Maps**: Bridge trabaja sobre el mapa del mundo, así que funciona igual con el mapa mejorado de Leatrix Maps.
* **MapScout**: tus rutas guardadas y sus paradas (y la Ruta temporal, mientras sea la elegida) salen en su búsqueda del mapa del mundo (busca `@bridge` para ver solo las tuyas). Cada ruta es una fila con sus paradas debajo, por su nombre y en el orden de la ruta, y cada parada dice su ruta y su número (p. ej. Herboristería · 3/12). La ruta elegida en el mapa sale primero y desplegada; las demás salen plegadas: pulsa su **+** para ver sus paradas. Una ruta se encuentra por su nombre o por el de cualquiera de sus paradas. Se pueden desactivar en las opciones de MapScout.
  * Con la lista de resultados de MapScout abierta, pasar el ratón por una parada (en el mapa o en Gestionar rutas) resalta su resultado en la lista y en el mapa: el de la propia parada o, si no sale, lo que haya en ese sitio (un buzón, una veta). Necesita MapScout 1.1 o posterior.
  * Y al revés: pasar el ratón por un resultado de MapScout enciende las paradas de la ruta elegida en el mapa que están en ese sitio, en el mapa y el minimapa. Un resultado de Bridge enciende su propia parada (o todas las de una ruta); una veta o una hierba, las paradas que estén en cualquiera de sus puntos.
  * Al elegir en la lista de MapScout una parada de la ruta elegida en el mapa, el mapa va hasta allí y su pin parpadea, como al saltar a ella desde Gestionar rutas. Necesita MapScout 1.1 o posterior.
  * Clic derecho en un resultado de MapScout:
    * **Establecer ruta**, como el de Questie: la Ruta temporal se queda solo con ese sitio (tu cadáver se queda) y se elige en el mapa.
      Con el botón **GPS** activado (EasyFind GPS), basta con elegir un sitio en la búsqueda de MapScout (clic, Intro o una búsqueda reciente) para que pase esto, y EasyFind GPS empieza a guiarte allí. No con resultados en varios sitios (vetas, hierbas, criaturas en varias zonas, objetos) ni con tus propias paradas de Bridge.
    * **Añadir a ruta** ▸ una de tus rutas guardadas: el sitio se añade como parada al final de esa ruta, con el nombre del resultado.
    * En una veta o una hierba (su fila que agrupa todos los puntos): **Crear ruta de farmeo** crea una ruta guardada nueva con todos sus puntos, circular y ordenada en circuito corto, con el nombre del resultado y su zona, y la elige en el mapa (una grande, al terminar de ordenarse). Establecer ruta y Añadir a ruta están en cada uno de sus puntos.
* **Questie**:
  * Haz clic derecho en una misión del rastreador (o en uno de sus objetivos):
    * **Establecer ruta**: deja el objetivo más cercano como única parada de la Ruta temporal y la elige en el mapa.
    * **Añadir como parada**: añade el objetivo más cercano al final de la ruta elegida en el mapa.
  * **Ctrl+clic en un icono de Questie en el mapa del mundo** (quien da una misión, un objetivo…) lo añade como parada al final de la ruta elegida en el mapa, con el nombre del icono; con el botón **GPS** encendido, EasyFind GPS te guía hasta allí. Questie guarda un solo punto a la vez: Ctrl+clic en otro icono sustituye esa parada, y Ctrl+clic otra vez en el mismo icono la quita. Donde la marca de misión del propio juego queda encima del icono de Questie, el Ctrl+clic va al juego y pone su chincheta del mapa. Solo si TomTom no está activado (ver **TomTom** más abajo).
* **AzerothGPS**: recibe la ruta elegida en el mapa, y cada cambio en ella (o elegir otra ruta) actualiza al momento su ruta, que va por carreteras, se dibuja en el minimapa y te da indicaciones.
  * Con AzerothGPS activo, Bridge no dibuja nada en el minimapa ni en sus ventanas: AzerothGPS ya marca las paradas. También es él quien detecta que has llegado.
  * ⚠️ **Limitación:** la información solo va de Bridge a AzerothGPS. AzerothGPS no deja que otros addons lean su ruta, así que si quitas una parada desde el mapa de AzerothGPS, Bridge no se entera. Quítalas siempre desde el mapa del mundo o desde la ventana Gestionar rutas.
* **EasyFind GPS**: su Alt + clic en el mapa inicia su camino, y no tiene opción para quitarlo. Para que un mismo clic no haga las dos cosas, Bridge usa **Mayús** para sus paradas mientras EasyFind GPS está cargado (puedes cambiarlo en el menú de Bridge).
  * Con el botón **GPS** activado (junto al selector de ruta del mapa; solo sale con EasyFind GPS cargado, verde vivo si está activado, verde oscuro si no; desactivado de entrada), recibe como un solo viaje todas las paradas que te quedan de la ruta elegida en el mapa, tu cadáver primero, y busca el camino y te guía. Cambiar la ruta o elegir otra lo actualiza; en una ruta circular, cada vuelta nueva se le manda otra vez. Las rutas grandes tardan unos segundos en calcularse (unos 4 s para 100 paradas), sin congelar el juego.
  * Mientras EasyFind GPS te guía por la ruta de Bridge, Bridge esconde su brújula para que haya una sola guía en pantalla; vuelve cuando termina la ruta o desactivas la opción. Los pines de Bridge en el mapa y el minimapa se quedan, y Bridge sigue viendo cuándo llegas a cada parada.
  * Si empiezas una ruta tuya en EasyFind GPS, Bridge no la toca hasta que cambies algo en Bridge, y solo borra la ruta de EasyFind si era la que le mandó Bridge.
* **TomTom**: no se recomienda usarlo junto con Bridge, porque verías los puntos repetidos y cada uno llevaría su propia lista. Tampoco hace falta: muchos addons (guías de subida de nivel, buscadores de raros…) mandan sus puntos a TomTom. Si TomTom no está activado, Bridge recoge esos puntos en su lugar y los añade a la ruta elegida en el mapa, así que esos addons siguen funcionando igual.

---

### 🌍 Idiomas

* **Español**: si el juego está en español.
* **Inglés**: en cualquier otro idioma.

---

### 🧩 Para desarrolladores

* **API**: Bridge tiene una API pública, `BridgeAPI`, para que otros addons o tus macros (`/run`) creen y gestionen paradas, trabajen con rutas y elijan la del mapa (versión 3) y se enteren de sus cambios. Está documentada en [API.md](https://github.com/calderon/bridge/blob/main/API.md).
* **Diagnóstico**: `/bridge diag` muestra el estado del addon; `/bridge debug` activa mensajes de depuración; `/bridge copy` abre una ventana con los últimos mensajes, ya seleccionados para copiarlos (**Ctrl + C**, o **⌘ + C** en Mac).
* **Datos guardados**: `World of Warcraft/<tu versión>/WTF/Account/<CUENTA>/<servidor>/<personaje>/SavedVariables/Bridge.lua` (rutas compartidas: `World of Warcraft/<tu versión>/WTF/Account/<CUENTA>/SavedVariables/Bridge.lua`). El juego lo escribe al recargar (`/reload`) o al salir.
* **Licencia**: Bridge es *All Rights Reserved* (todos los derechos reservados): su código no se puede copiar, modificar ni volver a subir sin permiso. Usar la API pública desde tu propio addon es libre y no necesita permiso.

---

### 🐞 Contacto y errores

* **Errores**: repórtalos en GitHub, en [github.com/calderon/bridge/issues](https://github.com/calderon/bridge/issues). Cuenta qué hiciste y qué pasó, e incluye lo que muestra `/bridge diag` (sale en una ventana, listo para copiar).
* **Ideas y comentarios**: abre también una issue allí, o déjalo en los comentarios de la página del proyecto en CurseForge.
