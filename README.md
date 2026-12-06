# OctoCompass

A small, free waypoint arrow for the WoW 1.12.1 client (made for OctoWoW).
Set a point and an arrow on your screen points you there, with the distance in
yards and pins on the world map and minimap. It works on its own and with
**Questie-Octo** and **Aegis: Pathfinder**.

Requires **ClassicAPI**. Without it, OctoCompass prints one notice and stays
idle. SuperWoW is not required.

## Install

1. Download this repository (Code → Download ZIP).
2. Unzip it into `Interface\AddOns` and make sure the folder is named
   **`OctoCompass`** (not `OctoCompass-main`).
3. Restart the game or `/reload`.

## What it does

- **Arrow**: points at the active waypoint and shows its name and distance.
  It turns green when you face the right way and changes to a pulsing pin when
  you arrive (15 yd by default). Drag to move, right-click to remove the
  waypoint.
- **Pins** on the world map and minimap.
- **Minimap button**: left-click for a small menu (remove current/all, lock,
  reset, list), right-click removes the current waypoint, drag to move it.
  Button collectors such as pandaUI's "Group minimap icons" pick it up.
- **Your own waypoints** with `/way`, saved per character.

## With Questie-Octo

Right-click a quest in the Questie tracker → **Set Compass Waypoint**. An
unfinished quest points at the nearest place across its unfinished
objectives; a finished one points at the turn-in. Each objective also has the
entry in its submenu. (Needs the Questie-Octo version with compass support.)

## With Aegis: Pathfinder

Pathfinder uses OctoCompass as its arrow when it is installed, so the guide
works without TomTom or pfQuest. Each guide step has a pin button that points
the arrow at that step without changing your progress. (Needs the Pathfinder
version with OctoCompass support.)

Which waypoint wins: your own > Pathfinder > Questie > other addons.

## Commands

```
/way <x> <y> [title]               add a waypoint in your zone
/way <zone> <x> <y> [title]        in another zone, e.g. /way stranglethorn vale 37.5 81 Booty Bay
/way remove                        remove the current waypoint
/compass where                     your coordinates (also in the button tooltip)
/compass list | clear              list or remove all waypoints
/compass lock | unlock | reset     arrow position
/compass scale <0.3-3>             arrow size
/compass arrival <yards>           arrival distance for new waypoints
/compass eta on|off                estimated time to arrival
/compass closest on|off            after a clear, use the closest waypoint
/compass button on|off             show or hide the minimap button
```

Coordinates are 0-100 and may use a decimal comma (`/way 42,5 30,1`). If
another addon already owns `/way`, use `/compass way` instead.

## For addon authors

A small API (`OctoCompass:AddWaypoint`, `AddZoneWaypoint`, `RemoveOwner`,
callbacks…) is documented in [API.md](API.md).

## Development

Strict Lua 5.0, like the 1.12 client. `tests/run.sh` runs the tests with a
Lua 5.0 interpreter against mocked WoW APIs. `python3 tools/make_art.py`
regenerates the textures in `media/`.

## License

MIT, see [LICENSE](LICENSE). Original code and art. Not affiliated with any
other waypoint addon.
