-- OctoCompass: pure maths and text helpers. No WoW API calls in this file.
-- Conventions: map coordinates are 0..1 with x growing east and y growing
-- south. Angles are radians, 0 = north, counter-clockwise positive (the same
-- convention as GetPlayerFacing).

OctoCompass = OctoCompass or {}
local M = {}
OctoCompass.Math = M

local PI = math.pi
local TWO_PI = 2 * PI
M.TWO_PI = TWO_PI
M.ON_TARGET = PI / 12 -- 15 degrees

-- Wrap an angle into [0, 2pi).
function M.Wrap(a)
  a = math.mod(a, TWO_PI)
  if a < 0 then a = a + TWO_PI end
  if a >= TWO_PI then a = 0 end
  return a
end

-- Wrap an angle into (-pi, pi].
function M.Signed(a)
  a = M.Wrap(a)
  if a > PI then a = a - TWO_PI end
  return a
end

function M.Length(dx, dy)
  return math.sqrt(dx * dx + dy * dy)
end

-- Vector in yards from player to target on one map (east, south positive).
function M.MapDelta(px, py, tx, ty, width, height)
  return (tx - px) * width, (ty - py) * height
end

-- Bearing of a vector (dx east, dy south), 0 = north, counter-clockwise.
function M.Bearing(dx, dy)
  if dx == 0 and dy == 0 then return 0 end
  return M.Wrap(math.atan2(-dx, -dy))
end

-- Angle to draw the arrow at, measured counter-clockwise from "straight ahead".
function M.Relative(bearing, facing)
  return M.Wrap(bearing - facing)
end

-- Eight texture coordinates (UL, LL, UR, LR) that show a texture rotated
-- counter-clockwise by angle a about its centre. Each screen corner samples
-- the texture point found by rotating it back by -a. Texture v grows downward.
function M.RotatedTexCoord(a)
  local c, s = math.cos(a), math.sin(a)
  local function corner(x, y)
    return 0.5 + x * c + y * s, 0.5 + x * s - y * c
  end
  local ulx, uly = corner(-0.5, 0.5)
  local llx, lly = corner(-0.5, -0.5)
  local urx, ury = corner(0.5, 0.5)
  local lrx, lry = corner(0.5, -0.5)
  return ulx, uly, llx, lly, urx, ury, lrx, lry
end

-- Colours: bad (facing away) -> middle -> good (facing it); on-target is distinct.
M.COLOR_BAD = { 1.0, 0.15, 0.1 }
M.COLOR_MIDDLE = { 1.0, 0.85, 0.1 }
M.COLOR_GOOD = { 0.55, 1.0, 0.2 }
M.COLOR_ON_TARGET = { 0.1, 1.0, 0.3 }

local function lerp3(a, b, t)
  return a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t
end

function M.ArrowColor(rel, onTarget)
  local off = math.abs(M.Signed(rel))
  if off <= (onTarget or M.ON_TARGET) then
    local c = M.COLOR_ON_TARGET
    return c[1], c[2], c[3]
  end
  local t = 1 - off / PI -- 1 = facing it, 0 = directly behind
  if t < 0.5 then return lerp3(M.COLOR_BAD, M.COLOR_MIDDLE, t * 2) end
  return lerp3(M.COLOR_MIDDLE, M.COLOR_GOOD, (t - 0.5) * 2)
end

-- Minimap placement: yards offset -> pixel offset, clamped to the edge.
function M.MinimapOffset(dx, dy, radiusYards, radiusPx)
  local d = M.Length(dx, dy)
  local clamped = false
  if d > radiusYards then
    dx, dy = dx * radiusYards / d, dy * radiusYards / d
    clamped = true
  end
  local scale = radiusPx / radiusYards
  return dx * scale, -dy * scale, clamped
end

function M.FormatDistance(yards)
  return string.format("%d yd", math.floor(yards + 0.5))
end

function M.FormatETA(seconds)
  seconds = math.floor(seconds + 0.5)
  return string.format("%d:%02d", math.floor(seconds / 60), math.mod(seconds, 60))
end

-- ETA from distance change over ~1 s, smoothed over the last 3 samples.
-- st is the waypoint's own state table. Returns seconds or nil.
function M.EtaUpdate(st, now, dist)
  if not st.etaT then
    st.etaT, st.etaD, st.speeds = now, dist, {}
    return nil
  end
  if now - st.etaT >= 1 then
    table.insert(st.speeds, (st.etaD - dist) / (now - st.etaT))
    if table.getn(st.speeds) > 3 then table.remove(st.speeds, 1) end
    st.etaT, st.etaD = now, dist
    local sum = 0
    for i = 1, table.getn(st.speeds) do sum = sum + st.speeds[i] end
    local speed = sum / table.getn(st.speeds)
    if speed > 0.5 then st.eta = dist / speed else st.eta = nil end
  end
  return st.eta
end

-- "42,5" -> 42.5; tolerates a trailing separator comma ("42.5,").
function M.ParseNumber(tok)
  if type(tok) ~= "string" then return nil end
  tok = string.gsub(tok, ",$", "")
  tok = string.gsub(tok, ",", ".")
  return tonumber(tok)
end

-- "/way [zone words] <x> <y> [title words]" -> { zone, x, y, title } or nil.
function M.ParseWay(text)
  local words = {}
  for w in string.gfind(text or "", "%S+") do table.insert(words, w) end
  local n = table.getn(words)
  for i = 1, n - 1 do
    local x, y = M.ParseNumber(words[i]), M.ParseNumber(words[i + 1])
    if x and y then
      local zone, title
      if i > 1 then zone = table.concat(words, " ", 1, i - 1) end
      if i + 2 <= n then title = table.concat(words, " ", i + 2, n) end
      return { zone = zone, x = x, y = y, title = title }
    end
  end
  return nil
end

local function norm(s)
  return string.gsub(string.lower(s or ""), "%s", "")
end

-- Find a zone entry ({ name = ... }) by name. Exact (case/space-insensitive)
-- match wins, then a unique partial match. Returns entry or nil, reason, candidates.
function M.MatchZone(query, list)
  local q = norm(query)
  if q == "" then return nil, "unknown", {} end
  local exact, partial = {}, {}
  for i = 1, table.getn(list) do
    local n = norm(list[i].name)
    if n == q then table.insert(exact, list[i])
    elseif string.find(n, q, 1, true) then table.insert(partial, list[i]) end
  end
  local hits = exact
  if table.getn(hits) == 0 then hits = partial end
  if table.getn(hits) == 1 then return hits[1] end
  if table.getn(hits) == 0 then return nil, "unknown", hits end
  return nil, "ambiguous", hits
end
