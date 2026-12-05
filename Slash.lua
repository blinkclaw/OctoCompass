-- OctoCompass: /compass and (if free) /way.

local OC = OctoCompass
local M = OC.Math
local S = {}
OC.Slash = S

local function out(text) OC.Print(text) end

-- Every zone the client lists: { name, c, z }.
function S.ZoneList()
  local list = {}
  if not (GetMapContinents and GetMapZones) then return list end
  local conts = { GetMapContinents() }
  for c = 1, table.getn(conts) do
    local zones = { GetMapZones(c) }
    for z = 1, table.getn(zones) do
      table.insert(list, { name = zones[z], c = c, z = z })
    end
  end
  return list
end

-- Name of whatever already owns "/way", or nil if it is free.
function S.WayTaken()
  local G = getfenv(0)
  if type(SlashCmdList) == "table" then
    for name in pairs(SlashCmdList) do
      for i = 1, 9 do
        local v = G["SLASH_" .. name .. i]
        if type(v) == "string" and string.lower(v) == "/way" then return name end
      end
    end
  end
  for k, v in pairs(G) do
    if type(k) == "string" and string.find(k, "^SLASH_") and type(v) == "string"
      and string.lower(v) == "/way" then
      return k
    end
  end
end

function S:RegisterWay()
  if self.wayRegistered then return true end
  local owner = S.WayTaken()
  if owner then
    out("/way is used by another addon (" .. owner .. "); use /compass way instead.")
    return false
  end
  SLASH_OCTOCOMPASSWAY1 = "/way"
  SlashCmdList["OCTOCOMPASSWAY"] = function(msg) return S.Way(msg) end
  self.wayRegistered = true
  return true
end

function S.Way(msg)
  local word = string.lower(string.gsub(msg or "", "^%s*(.-)%s*$", "%1"))
  if word == "remove" or word == "off" or word == "clear" then
    if OC:RemoveActive() then out("waypoint removed") else out("no active waypoint") end
    return
  end
  local p = M.ParseWay(msg)
  if not p then out("usage: /way [zone] <x> <y> [title]") return nil end
  if p.x < 0 or p.x > 100 or p.y < 0 or p.y > 100 then
    out("coordinates must be between 0 and 100") return nil
  end
  local opts = { title = p.title, owner = "user", persistent = true,
    clearOnArrival = OC:Opt("clearOnArrival") }
  local uid, where
  if p.zone then
    local entry, why, hits = M.MatchZone(p.zone, S.ZoneList())
    if not entry then
      if why == "ambiguous" then
        local names = {}
        for i = 1, table.getn(hits) do table.insert(names, hits[i].name) end
        out("zone '" .. p.zone .. "' is ambiguous: " .. table.concat(names, ", "))
      else
        out("unknown zone '" .. p.zone .. "'")
      end
      return nil
    end
    uid, where = OC:AddZoneWaypoint(entry.c, entry.z, p.x / 100, p.y / 100, opts), entry.name
  else
    local mapID = OC.CMap("GetBestMapForUnit", "player")
    if not mapID then out("current map is unknown") return nil end
    uid, where = OC:AddWaypoint(mapID, p.x / 100, p.y / 100, opts), "current map"
  end
  if uid then
    out(string.format("waypoint %s at %.1f, %.1f (%s)", p.title or "", p.x, p.y, where))
  end
  return uid
end

local function onOff(word, current)
  if word == "on" then return true elseif word == "off" then return false end
  return not current
end

local HELP = {
  "/compass way [zone] <x> <y> [title] - add a waypoint",
  "/compass remove - remove the waypoint the arrow points at",
  "/compass where - your coordinates (use them with /way x y)",
  "/compass list | clear - list or remove all waypoints",
  "/compass button on|off - minimap button",
  "/compass lock | unlock | scale <0.3-3> | reset - arrow frame",
  "/compass arrival <yards> | eta on|off | closest on|off - options",
}

function S.Command(msg)
  local _, _, cmd, rest = string.find(msg or "", "^%s*(%S*)%s*(.-)%s*$")
  cmd = string.lower(cmd or "")
  if cmd == "way" then return S.Way(rest)
  elseif cmd == "lock" or cmd == "unlock" then
    OC:SetOpt("locked", cmd == "lock")
    out(cmd == "lock" and "arrow locked" or "arrow unlocked")
  elseif cmd == "scale" then
    local s = M.ParseNumber(rest)
    if not s or s < 0.3 or s > 3 then out("scale must be 0.3 - 3") return end
    OC:SetOpt("scale", s)
    if OC.Arrow then OC.Arrow:ApplySettings() end
  elseif cmd == "reset" then
    if OC.Arrow then OC.Arrow:ResetPosition() end
    out("arrow position and scale reset")
  elseif cmd == "where" then
    local text = OC:PlayerCoordsText()
    if text then out("you are at " .. text .. "  (e.g. /way " .. text .. " My spot)") else out("position unavailable") end
  elseif cmd == "remove" or cmd == "off" then
    if OC:RemoveActive() then out("waypoint removed") else out("no active waypoint") end
  elseif cmd == "clear" then
    OC:ClearAll()
    out("all waypoints removed")
  elseif cmd == "button" then
    OC:SetOpt("showButton", onOff(rest, OC:Opt("showButton")))
    if OC.Button then OC.Button:Apply() end
    out("minimap button " .. (OC:Opt("showButton") and "shown" or "hidden"))
  elseif cmd == "list" then
    local any = false
    for uid, wp in pairs(OC.waypoints) do
      any = true
      local d = OC:GetDistance(uid)
      out(string.format("[%d]%s %s (%s) %.1f, %.1f %s", uid, uid == OC.active and "*" or "",
        wp.title or "Waypoint", wp.owner, wp.x * 100, wp.y * 100,
        d and M.FormatDistance(d) or ("in " .. (OC:ZoneName(wp) or "?"))))
    end
    if not any then out("no waypoints") end
  elseif cmd == "arrival" then
    local n = M.ParseNumber(rest)
    if not n or n <= 0 then out("usage: /compass arrival <yards>") return end
    OC:SetOpt("arrivalDistance", n)
    out("arrival distance for new waypoints: " .. n .. " yd")
  elseif cmd == "eta" then
    OC:SetOpt("showETA", onOff(rest, OC:Opt("showETA")))
    out("ETA " .. (OC:Opt("showETA") and "on" or "off"))
  elseif cmd == "closest" then
    OC:SetOpt("closestAfterClear", onOff(rest, OC:Opt("closestAfterClear")))
    out("closest-after-clear " .. (OC:Opt("closestAfterClear") and "on" or "off"))
  else
    for i = 1, table.getn(HELP) do out(HELP[i]) end
  end
end

SLASH_OCTOCOMPASS1 = "/compass"
SLASH_OCTOCOMPASS2 = "/octocompass"
SlashCmdList = SlashCmdList or {}
SlashCmdList["OCTOCOMPASS"] = function(msg) return S.Command(msg) end
