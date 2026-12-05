# OctoCompass

A small waypoint arrow for the WoW 1.12.1 client (OctoWoW), with world map and
minimap pins and a public API that guide addons can use.

Requires **ClassicAPI** (`C_Map`). Without it OctoCompass prints one notice and
stays idle. SuperWoW is not required.

## Features

- One movable, lockable, scalable arrow pointing at the active waypoint, with
  its title and distance in yards. The colour blends from red (facing away)
  through yellow to green, and turns bright green within about 15 degrees.
- When you are within the arrival distance (15 yd by default), the arrow
  changes to a pulsing pin.
- A waypoint on another map shows "in <zone>" and no arrow, unless the client
  can convert between maps on the same continent. OctoCompass never shows a
  made-up distance.
- Pins on the world map (only for the zone the map already shows) and on the
  minimap. Minimap pins outside the visible radius stick to the edge.
- The active waypoint is picked by owner priority, user > Pathfinder >
  Questie > others. Within the same owner, the newest waypoint wins.
- Optional ETA, off by default.
- Optional: after the active waypoint is cleared, make the closest waypoint
  in the current zone active. Off by default.
- Waypoints you add with `/way` are saved per character.

## Usage

```
/way [zone] <x> <y> [title]       add a waypoint (only if no other addon owns /way)
/compass way [zone] <x> <y> [title]   same, always available
/compass list                     list waypoints (* = active)
/compass clear                    remove all waypoints
/compass lock | unlock            lock or unlock the arrow
/compass scale <0.3-3>            arrow scale
/compass reset                    reset arrow position and scale
/compass arrival <yards>          arrival distance for new waypoints
/compass eta on|off               show the estimated time to arrival
/compass closest on|off           make the closest waypoint active after a clear
```

Coordinates are 0-100 and may use a decimal comma: `/way 42,5 30,1`. The zone
name is optional and is matched without regard to case or spaces, for example
`/way stranglethorn vale 37.5 81 Booty Bay`. If a zone name is ambiguous or
unknown, OctoCompass tells you instead of guessing.

To move the arrow, drag it with the left mouse button while it is unlocked.
Right-click the arrow to remove the active waypoint.

## For addon authors

See [API.md](API.md).

## Development

- Strict Lua 5.0, the same as the 1.12 client.
- `tests/run.sh` runs the test suite with a Lua 5.0 interpreter against mocked
  WoW APIs.
- `python3 tools/make_art.py` regenerates `media/arrow.tga` and `media/pin.tga`.

## License

MIT, see [LICENSE](LICENSE).

Not affiliated with any other waypoint addon.

## Minimap button
Left-click opens a small menu (remove current / remove all / lock / reset /
list / hide button); right-click removes the current waypoint; drag to move it
around the minimap. `/compass button on|off` shows or hides it. Minimap-button
collectors such as pandaUI's "Group minimap icons" pick it up automatically.

Quick removal: `/compass remove` or `/way remove`. Your coordinates: `/compass where` (also in the button tooltip), then `/way <x> <y> [title]`.
