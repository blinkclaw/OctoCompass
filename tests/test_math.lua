Mock.Reset()
Mock.Load()
local M = OctoCompass.Math
local PI = math.pi
local D = PI / 180

T.test("wrap into [0, 2pi)", function()
  T.near(M.Wrap(0), 0)
  T.near(M.Wrap(2 * PI), 0)
  T.near(M.Wrap(-0.1), 2 * PI - 0.1)
  T.near(M.Wrap(7 * PI), PI)
  T.ok(M.Wrap(-1e-18) < 2 * PI, "never returns 2pi")
  T.near(M.Signed(3 * PI / 2), -PI / 2)
end)

T.test("bearing: north, west, south, east", function()
  T.near(M.Bearing(0, -10), 0)            -- target north (map y smaller)
  T.near(M.Bearing(-10, 0), PI / 2)       -- west (counter-clockwise)
  T.near(M.Bearing(0, 10), PI)            -- south
  T.near(M.Bearing(10, 0), 3 * PI / 2)    -- east
  T.near(M.Bearing(0, 0), 0)
end)

T.test("relative angle wraps around 0/2pi", function()
  T.near(M.Relative(0.1, 2 * PI - 0.1), 0.2)
  T.near(M.Relative(2 * PI - 0.1, 0.1), 2 * PI - 0.2)
  T.near(M.Relative(PI, PI), 0)
  T.near(M.Relative(0, PI / 2), 3 * PI / 2)
end)

local function coords(a)
  local t = { M.RotatedTexCoord(a) }
  for i = 1, 8 do t[i] = math.floor(t[i] * 1000 + 0.5) / 1000 end
  return table.concat(t, ",")
end

T.test("SetTexCoord corners at 0/90/180/270 degrees", function()
  -- order: UL, LL, UR, LR (x, y each)
  T.eq(coords(0), "0,0,0,1,1,0,1,1", "0 deg")
  T.eq(coords(90 * D), "1,0,0,0,1,1,0,1", "90 deg ccw")
  T.eq(coords(180 * D), "1,1,1,0,0,1,0,0", "180 deg")
  T.eq(coords(270 * D), "0,1,1,1,0,0,1,0", "270 deg")
  T.eq(coords(360 * D), coords(0), "360 = 0")
end)

T.test("90 deg ccw puts the arrow tip on the left", function()
  -- the left-middle of the screen quad must sample texture top-middle (0.5, 0)
  local ulx, uly, llx, lly = M.RotatedTexCoord(90 * D)
  T.near((ulx + llx) / 2, 0.5)
  T.near((uly + lly) / 2, 0)
end)

T.test("colour blends bad -> middle -> good, on-target distinct", function()
  local r, g, b = M.ArrowColor(0)
  T.eq(r, M.COLOR_ON_TARGET[1]); T.eq(g, M.COLOR_ON_TARGET[2])
  r, g, b = M.ArrowColor(14 * D)
  T.eq(r, M.COLOR_ON_TARGET[1], "within 15 deg is on target")
  r, g, b = M.ArrowColor(PI)
  T.near(r, M.COLOR_BAD[1]); T.near(g, M.COLOR_BAD[2]); T.near(b, M.COLOR_BAD[3])
  r, g, b = M.ArrowColor(PI / 2)
  T.near(r, M.COLOR_MIDDLE[1]); T.near(g, M.COLOR_MIDDLE[2])
  local r1, g1 = M.ArrowColor(20 * D)
  local r2, g2 = M.ArrowColor(340 * D)
  T.near(r1, r2); T.near(g1, g2) -- symmetric left/right
  T.ok(r1 < M.COLOR_MIDDLE[1], "closer to good than middle")
end)

T.test("format distance / ETA", function()
  T.eq(M.FormatDistance(122.6), "123 yd")
  T.eq(M.FormatDistance(0.2), "0 yd")
  T.eq(M.FormatETA(75), "1:15")
  T.eq(M.FormatETA(9.6), "0:10")
end)

T.test("minimap offset scales and clamps to edge", function()
  local x, y, c = M.MinimapOffset(100, 0, 200, 70)
  T.near(x, 35); T.near(y, 0); T.eq(c, false)
  x, y, c = M.MinimapOffset(0, 400, 200, 70)   -- south, outside
  T.near(x, 0); T.near(y, -70); T.eq(c, true)
end)

T.test("number parsing accepts decimal commas", function()
  T.eq(M.ParseNumber("42,5"), 42.5)
  T.eq(M.ParseNumber("42.5,"), 42.5)
  T.eq(M.ParseNumber("17"), 17)
  T.eq(M.ParseNumber("abc"), nil)
end)

T.test("ParseWay: coords, optional zone, title", function()
  local p = M.ParseWay("42,5 30,1 Mailbox here")
  T.eq(p.x, 42.5); T.eq(p.y, 30.1); T.eq(p.zone, nil); T.eq(p.title, "Mailbox here")
  p = M.ParseWay("Stranglethorn Vale 37.5 81 Booty Bay")
  T.eq(p.zone, "Stranglethorn Vale"); T.eq(p.x, 37.5); T.eq(p.y, 81); T.eq(p.title, "Booty Bay")
  p = M.ParseWay("50.1, 60.2")
  T.eq(p.x, 50.1); T.eq(p.y, 60.2); T.eq(p.title, nil)
  T.eq(M.ParseWay("hello"), nil)
  T.eq(M.ParseWay(""), nil)
end)

T.test("MatchZone: exact beats partial, ambiguous and unknown reported", function()
  local list = { { name = "Alterac Mountains" }, { name = "Alterac Valley" }, { name = "Darkshore" } }
  T.eq(M.MatchZone("darkSHORE", list).name, "Darkshore")
  T.eq(M.MatchZone("alteracvalley", list).name, "Alterac Valley")
  T.eq(M.MatchZone("dark", list).name, "Darkshore")
  local e, why, hits = M.MatchZone("alterac", list)
  T.eq(e, nil); T.eq(why, "ambiguous"); T.eq(table.getn(hits), 2)
  e, why = M.MatchZone("Narnia", list)
  T.eq(e, nil); T.eq(why, "unknown")
end)

T.test("ETA from closing speed, unknown when not closing", function()
  local st = {}
  T.eq(M.EtaUpdate(st, 0, 100), nil)
  T.eq(M.EtaUpdate(st, 0.5, 96), nil)     -- less than a second: no sample
  T.near(M.EtaUpdate(st, 1, 93), 93 / 7)  -- 7 yd/s
  T.near(M.EtaUpdate(st, 2, 86), 86 / 7)
  local st2 = {}
  M.EtaUpdate(st2, 0, 100)
  T.eq(M.EtaUpdate(st2, 1, 105), nil)     -- moving away
end)

T.done()
