# OctoCompass API

Global table: `OctoCompass`. Check `OctoCompass.version` (string, for example
`"0.1.0"`) before you use the API. All coordinates are 0..1 within a map.

## Waypoints

### `uid = OctoCompass:AddWaypoint(mapID, x, y, opts)`
Adds a waypoint on an AreaTable map id (the id that
`C_Map.GetBestMapForUnit("player")` returns) and returns its `uid`, a number.
UIDs are never reused within a session. Returns `nil` on invalid input.

`opts` (all optional):

| field | default | meaning |
|---|---|---|
| `title` | nil | text shown under the arrow and in tooltips |
| `owner` | `"user"` | owner name; used for priority and isolation |
| `key` | nil | if this owner already has a waypoint with the same key, that waypoint is replaced (a new uid is issued) |
| `arrivalDistance` | 15 (or `/compass arrival`) | yards |
| `clearOnArrival` | false | remove the waypoint on arrival |
| `onArrive` | nil | `function(uid, waypointCopy)`, called once on arrival (run through pcall) |
| `persistent` | false | save the waypoint per character (`onArrive` is not saved) |

### `uid = OctoCompass:AddZoneWaypoint(continentIndex, zoneIndex, x, y, opts)`
Takes 1.12 `GetMapZones(continentIndex)` indices. How the zone is resolved:
1. The zone name is looked up in a name → mapID cache. The cache is filled
   whenever the player enters a zone, from `GetRealZoneText()` and
   `C_Map.GetBestMapForUnit`, and is saved in `OctoCompassDB`.
2. If the name is not in the cache, OctoCompass scans `C_Map.GetMapInfo(id)`
   once, if that function exists, and matches the name. Entries with
   `mapType == 3` (zone) are preferred.
3. If the name still cannot be resolved, the waypoint keeps the zone name
   only. It counts as being on the player's map when `GetRealZoneText()`
   equals that name, and the mapID is learned at that point. The arrow then
   shows "in <zone>" until you get there.

### `ok = OctoCompass:RemoveWaypoint(uid [, owner])`
Removes a waypoint. If you pass `owner`, the waypoint is removed only if it
belongs to that owner. Guide addons should always pass their owner name.
Returns true if the waypoint was removed.

### `n = OctoCompass:RemoveOwner(owner)`
Removes all waypoints that belong to `owner` and returns how many were removed.

### `ok = OctoCompass:SetActive(uid)` / `uid = OctoCompass:GetActive()`
`SetActive` pins a waypoint as active. The pin lasts until that waypoint is
removed, or until a new waypoint is added whose owner has the same or higher
priority.

### `copy = OctoCompass:GetWaypoint(uid)`
Returns a shallow copy with these fields: `uid, mapID, x, y, title, owner,
key, arrivalDistance, clearOnArrival, onArrive, persistent, zoneName, cont,
zone`.

### `yards = OctoCompass:GetDistance(uid)`
### `radians = OctoCompass:GetDirection(uid)`
`GetDistance` returns the distance from the player in yards. `GetDirection`
returns the world bearing from the player, where 0 is north and angles grow
counter-clockwise (the same as `GetPlayerFacing`). Both return `nil` when the
value is unknown, for example on another map with no conversion available,
or when the player position is unavailable. They never return 0 as a
placeholder.

Distance on the same map is `(dx * width, dy * height)` from
`C_Map.GetMapWorldSize`. For different maps, OctoCompass uses
`C_Map.GetWorldPosFromMapPos` if the client has it (feature-detected) and both
points are on the same continent. Otherwise the result is `nil`.

## Active waypoint

The pinned waypoint wins if there is one. Otherwise the owner with the
highest priority wins, in this order: `user` > `Pathfinder` > `Questie` >
any other owner. Within an owner, the most recently added waypoint wins.
If the "closest after clear" option is on (`/compass closest on`), clearing
the active waypoint pins the closest remaining waypoint on the player's
current map instead.

## Callbacks

```lua
OctoCompass:RegisterCallback(fn)   -- fn(event, a1, a2)
OctoCompass:UnregisterCallback(fn)
```

| event | a1 | a2 |
|---|---|---|
| `"ACTIVE_CHANGED"` | new active uid or nil | previous uid or nil |
| `"ARRIVED"` | uid | copy of the waypoint |

Callbacks run through pcall, so an error in one callback does not affect the others.

## Example (guide addon)

```lua
local OWNER = "Pathfinder"
local function ShowStep(step)
  if not OctoCompass then return end
  OctoCompass:AddWaypoint(step.mapID, step.x, step.y, {
    title = step.title, owner = OWNER, key = "step", clearOnArrival = true,
    onArrive = function(uid) NextStep() end,
  })
end
local function StopGuide() OctoCompass:RemoveOwner(OWNER) end
```

`tests/test_consumer_contract.lua` exercises this pattern.
