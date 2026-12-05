-- OctoCompass must never change the world map's zone/zoom.
local function fresh()
  Mock.Reset()
  Mock.Load()
  Mock.Login()
  return OctoCompass
end

local function changes()
  return (Mock.calls.SetMapToCurrentZone or 0) + (Mock.calls.SetMapZoom or 0)
end

T.test("no SetMapToCurrentZone/SetMapZoom during arrow + minimap updates", function()
  local OC = fresh()
  OC:AddWaypoint(148, 0.6, 0.5)
  OC:AddWaypoint(141, 0.5, 0.5)
  OC:AddZoneWaypoint(2, 3, 0.4, 0.8)
  for i = 1, 20 do
    Mock.player.x = Mock.player.x + 0.001
    Mock.player.facing = Mock.player.facing + 0.3
    Mock.Run(0.25)
  end
  OC.Pins:UpdateMinimap()
  T.eq(changes(), 0)
end)

T.test("no map changes while drawing world-map pins either", function()
  local OC = fresh()
  OC:AddWaypoint(148, 0.25, 0.75, { title = "Pin" })
  Mock.worldMap.shown = true
  Mock.worldMap.cont, Mock.worldMap.zone = 1, 1
  OC.Pins.dirty = true
  Mock.Run(0.1)
  T.eq(changes(), 0)
  local pin = OC.Pins.world[1]
  T.ok(pin and pin.shown, "world pin shown")
  T.eq(pin.point[4], 250); T.near(pin.point[5], -500.25, 1e-9)
  -- map shows another zone: pin hidden
  Mock.worldMap.zone = 2
  OC.Pins.dirty = true
  Mock.Run(0.1)
  T.eq(pin.shown, false)
  T.eq(changes(), 0)
end)

T.test("minimap pins: inside radius placed, outside clamped to edge", function()
  local OC = fresh()
  OC:AddWaypoint(148, 0.5 + 100 / 6550, 0.5)  -- 100 yd east
  OC:AddWaypoint(148, 0.5, 0.9)               -- far south
  Mock.zoom = 0
  OC.Pins:UpdateMinimap()
  local byX = {}
  for i = 1, 2 do
    local p = OC.Pins.mini[i]
    T.ok(p.shown)
    if p.point[4] > 1 then byX.east = p else byX.south = p end
  end
  local r = 140 / 2 - 5
  T.near(byX.east.point[4], 100 * r / 233.33, 1e-6)
  T.eq(byX.east.alpha, 1)
  T.near(byX.south.point[5], -r, 1e-6)
  T.eq(byX.south.alpha, 0.6, "clamped pins are dimmed")
end)

T.done()
