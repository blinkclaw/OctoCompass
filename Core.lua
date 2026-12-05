-- OctoCompass: waypoint store, active choice, distance, arrival, saved data.

OctoCompass = OctoCompass or {}
local OC = OctoCompass
local M = OC.Math

OC.version = "0.1.0"
OC.waypoints = {}  -- uid -> waypoint
OC.state = {}      -- uid -> runtime state; uids are never reused
OC.nextUid = 1
OC.seq = 0
OC.callbacks = {}
OC.zoneMapIDs = {} -- zone name -> mapID (learned or scanned)
OC.info = {}
OC.SCAN_MAX = 5000

OC.defaults = {
  scale = 1, locked = false, arrivalDistance = 15, clearOnArrival = true,
  showETA = false, closestAfterClear = false,
  showButton = true, buttonAngle = 200,
}

-- "37.0 43.7" for the player's position on the current map, or nil.
function OC:PlayerCoordsText()
  local _, x, y = self:GetPlayerPos()
  if not x then return nil end
  return string.format("%.1f %.1f", x * 100, y * 100)
end

-- Removes the waypoint the arrow points at (nil when there is none).
function OC:RemoveActive()
  local uid = self.active
  if not uid then return nil end
  self:RemoveWaypoint(uid)
  return uid
end

local OWNER_RANK = { user = 1, Pathfinder = 2, Questie = 3 }
local function rank(owner) return OWNER_RANK[owner] or 4 end

function OC.Print(text)
  if DEFAULT_CHAT_FRAME then
    DEFAULT_CHAT_FRAME:AddMessage("|cff33ccffOctoCompass|r: " .. text)
  end
end

function OC:Opt(key)
  if type(OctoCompassDB) == "table" and OctoCompassDB[key] ~= nil then return OctoCompassDB[key] end
  return self.defaults[key]
end

function OC:SetOpt(key, value)
  if type(OctoCompassDB) ~= "table" then OctoCompassDB = {} end
  OctoCompassDB[key] = value
end

-- Guarded ClassicAPI access
local function cmap(name, a1, a2)
  if type(C_Map) ~= "table" or type(C_Map[name]) ~= "function" then return nil end
  local ok, r1, r2, r3 = pcall(C_Map[name], a1, a2)
  if ok then return r1, r2, r3 end
end
OC.CMap = cmap

local function xy(p)
  if type(p) ~= "table" then return nil end
  if type(p.GetXY) == "function" then
    local ok, x, y = pcall(p.GetXY, p)
    if ok and x then return x, y end
  end
  return p.x, p.y
end

function OC:HasClassicAPI()
  return type(C_Map) == "table" and type(C_Map.GetBestMapForUnit) == "function"
end

function OC:GetPlayerPos()
  local mapID = cmap("GetBestMapForUnit", "player")
  if not mapID then return nil end
  local x, y = xy(cmap("GetPlayerMapPosition", mapID, "player"))
  if not x or not y or (x == 0 and y == 0) then return nil end
  return mapID, x, y
end

function OC:MapSize(mapID)
  local w, h = cmap("GetMapWorldSize", mapID)
  if type(w) == "number" and type(h) == "number" and w > 0 and h > 0 then return w, h end
end

-- Continent + world position for a map point, if the client can convert.
function OC:WorldPos(mapID, x, y)
  local pos = { x = x, y = y, GetXY = function(p) return p.x, p.y end }
  local cont, wpos = cmap("GetWorldPosFromMapPos", mapID, pos)
  local wx, wy = xy(wpos)
  if cont and wx and wy then return cont, wx, wy end
end

function OC:ZoneName(wp)
  local info = wp.mapID and cmap("GetMapInfo", wp.mapID)
  if type(info) == "table" and info.name then return info.name end
  return wp.zoneName
end

-- Zone name -> mapID: learned from the player's own position, else one scan
-- of C_Map.GetMapInfo (if present), preferring entries flagged as zones.
function OC:ResolveZoneMapID(name)
  if not name then return nil end
  if self.zoneMapIDs[name] then return self.zoneMapIDs[name] end
  if self.scanned or not (type(C_Map) == "table" and C_Map.GetMapInfo) then return nil end
  self.scanned = true
  local zoneFlag = {}
  for id = 1, self.SCAN_MAX do
    local info = cmap("GetMapInfo", id)
    if type(info) == "table" and info.name then
      local isZone = info.mapType == 3
      if not self.zoneMapIDs[info.name] or (isZone and not zoneFlag[info.name]) then
        self.zoneMapIDs[info.name] = id
        zoneFlag[info.name] = isZone
      end
    end
  end
  return self.zoneMapIDs[name]
end

function OC:LearnZone()
  local mapID = cmap("GetBestMapForUnit", "player")
  local name = GetRealZoneText and GetRealZoneText()
  if mapID and name and name ~= "" then
    self.zoneMapIDs[name] = mapID
    if type(OctoCompassDB) == "table" then
      OctoCompassDB.zoneMapIDs = OctoCompassDB.zoneMapIDs or {}
      OctoCompassDB.zoneMapIDs[name] = mapID
    end
  end
end

-- Geometry against the player
-- Returns dx (east), dy (south) in yards, or nil plus "nopos" / "elsewhere".
function OC:Vector(wp)
  local pm, px, py = self:GetPlayerPos()
  if not pm then return nil, "nopos" end
  if not wp.mapID and wp.zoneName then
    if GetRealZoneText and GetRealZoneText() == wp.zoneName then
      wp.mapID = pm
      self.zoneMapIDs[wp.zoneName] = pm
    else
      return nil, "elsewhere"
    end
  end
  if wp.mapID == pm then
    local w, h = self:MapSize(pm)
    if not w then return nil, "nopos" end
    return M.MapDelta(px, py, wp.x, wp.y, w, h)
  end
  local c1, ax, ay = self:WorldPos(pm, px, py)
  local c2, bx, by = self:WorldPos(wp.mapID, wp.x, wp.y)
  if c1 and c1 == c2 then
    -- world axes: x grows north, y grows west
    return -(by - ay), -(bx - ax)
  end
  return nil, "elsewhere"
end

function OC:GetDistance(uid)
  local wp = self.waypoints[uid]
  if not wp then return nil end
  local dx, dy = self:Vector(wp)
  if dx then return M.Length(dx, dy) end
end

function OC:GetDirection(uid)
  local wp = self.waypoints[uid]
  if not wp then return nil end
  local dx, dy = self:Vector(wp)
  if dx then return M.Bearing(dx, dy) end
end

-- Callbacks
function OC:RegisterCallback(fn)
  if type(fn) == "function" then table.insert(self.callbacks, fn) end
end

function OC:UnregisterCallback(fn)
  for i = table.getn(self.callbacks), 1, -1 do
    if self.callbacks[i] == fn then table.remove(self.callbacks, i) end
  end
end

function OC:Fire(event, a1, a2)
  for i = 1, table.getn(self.callbacks) do pcall(self.callbacks[i], event, a1, a2) end
end

-- Waypoints
local function copy(t)
  local c = {}
  for k, v in pairs(t) do c[k] = v end
  return c
end

function OC:AddWaypoint(mapID, x, y, opts)
  opts = opts or {}
  if type(x) ~= "number" or type(y) ~= "number" then return nil end
  if not mapID and not opts.zoneName then return nil end
  local owner = opts.owner or "user"
  if opts.key ~= nil then -- an owner's waypoint with the same key is replaced
    local old = {}
    for uid, wp in pairs(self.waypoints) do
      if wp.owner == owner and wp.key == opts.key then table.insert(old, uid) end
    end
    for i = 1, table.getn(old) do self:RemoveWaypoint(old[i], owner, true) end
  end
  local uid = self.nextUid
  self.nextUid = uid + 1
  self.seq = self.seq + 1
  local wp = {
    uid = uid, mapID = mapID, x = x, y = y, title = opts.title, owner = owner,
    key = opts.key, onArrive = opts.onArrive, seq = self.seq,
    arrivalDistance = opts.arrivalDistance or self:Opt("arrivalDistance"),
    clearOnArrival = opts.clearOnArrival and true or false,
    persistent = opts.persistent and true or false,
    zoneName = opts.zoneName, cont = opts.cont, zone = opts.zone,
  }
  self.waypoints[uid] = wp
  self.state[uid] = {}
  local pinned = self.pinned and self.waypoints[self.pinned]
  if pinned and rank(owner) <= rank(pinned.owner) then self.pinned = nil end
  if wp.persistent then self:SaveWaypoints() end
  self:ChooseActive()
  return uid
end

function OC:AddZoneWaypoint(continentIndex, zoneIndex, x, y, opts)
  if not GetMapZones then return nil end
  local zones = { GetMapZones(continentIndex) }
  local name = zones[zoneIndex]
  if not name then return nil end
  local o = copy(opts or {})
  o.zoneName, o.cont, o.zone = name, continentIndex, zoneIndex
  return self:AddWaypoint(self:ResolveZoneMapID(name), x, y, o)
end

-- owner (optional): if given, only that owner's waypoint can be removed.
function OC:RemoveWaypoint(uid, owner, noChoose)
  local wp = self.waypoints[uid]
  if not wp or (owner and wp.owner ~= owner) then return false end
  self.waypoints[uid] = nil
  self.state[uid] = nil
  if self.pinned == uid then self.pinned = nil end
  if wp.persistent then self:SaveWaypoints() end
  if not noChoose then self:ChooseActive(self.active == uid) end
  return true
end

function OC:RemoveOwner(owner)
  local hit, wasActive = {}, false
  for uid, wp in pairs(self.waypoints) do
    if wp.owner == owner then table.insert(hit, uid) end
  end
  for i = 1, table.getn(hit) do
    if hit[i] == self.active then wasActive = true end
    self:RemoveWaypoint(hit[i], owner, true)
  end
  self:ChooseActive(wasActive)
  return table.getn(hit)
end

function OC:ClearAll()
  local all = {}
  for uid in pairs(self.waypoints) do table.insert(all, uid) end
  for i = 1, table.getn(all) do self:RemoveWaypoint(all[i], nil, true) end
  self:ChooseActive(true)
end

function OC:SetActive(uid)
  if not self.waypoints[uid] then return false end
  self.pinned = uid
  self:ChooseActive()
  return true
end

function OC:GetActive() return self.active end

function OC:GetWaypoint(uid)
  local wp = self.waypoints[uid]
  if wp then return copy(wp) end
end

-- Highest-priority owner, most recently set.
function OC:Best()
  local best
  for uid, wp in pairs(self.waypoints) do
    if not best or rank(wp.owner) < rank(best.owner)
      or (rank(wp.owner) == rank(best.owner) and wp.seq > best.seq) then
      best = wp
    end
  end
  return best and best.uid
end

-- Closest waypoint on the player's current map.
function OC:Closest()
  local pm = self:GetPlayerPos()
  local best, bestD
  for uid, wp in pairs(self.waypoints) do
    if pm and wp.mapID == pm then
      local d = self:GetDistance(uid)
      if d and (not bestD or d < bestD) then best, bestD = uid, d end
    end
  end
  return best
end

function OC:ChooseActive(cleared)
  local pick
  if self.pinned and self.waypoints[self.pinned] then
    pick = self.pinned
  elseif cleared and self:Opt("closestAfterClear") then
    pick = self:Closest()
    self.pinned = pick
  end
  pick = pick or self:Best()
  if pick ~= self.active then
    local old = self.active
    self.active = pick
    self:Fire("ACTIVE_CHANGED", pick, old)
  end
end

-- Per-tick update (arrival, direction, ETA)
function OC:Arrive(uid, wp)
  local snapshot = copy(wp)
  if type(wp.onArrive) == "function" then pcall(wp.onArrive, uid, snapshot) end
  self:Fire("ARRIVED", uid, snapshot)
  if wp.clearOnArrival and self.waypoints[uid] == wp then self:RemoveWaypoint(uid) end
end

-- Returns a reused info table: uid, wp, dist, rel, arrived, eta, zoneText.
function OC:Update(now)
  local info = self.info
  local uid = self.active
  info.uid, info.wp, info.dist, info.rel, info.arrived, info.eta, info.zoneText = uid
  if not uid then return info end
  local wp = self.waypoints[uid]
  info.wp = wp
  local dx, dy = self:Vector(wp)
  if not dx then
    if dy == "elsewhere" then info.zoneText = self:ZoneName(wp) or "another zone" end
    return info
  end
  local d = M.Length(dx, dy)
  local st = self.state[uid]
  info.dist = d
  if d <= wp.arrivalDistance then
    info.arrived = true
    if not st.arrived then
      st.arrived = true
      self:Arrive(uid, wp)
    end
  else
    if st.arrived and d > wp.arrivalDistance + 5 then st.arrived = nil end
    local ok, facing = false, nil
    if GetPlayerFacing then ok, facing = pcall(GetPlayerFacing) end
    if ok and type(facing) == "number" then info.rel = M.Relative(M.Bearing(dx, dy), facing) end
  end
  if self:Opt("showETA") and self.state[uid] then info.eta = M.EtaUpdate(st, now, d) end
  return info
end

-- Saved variables
local SAVED = { "mapID", "x", "y", "title", "owner", "key", "arrivalDistance",
  "clearOnArrival", "zoneName", "cont", "zone", "seq" }

function OC:SaveWaypoints()
  if self.loading then return end
  if type(OctoCompassCharDB) ~= "table" then OctoCompassCharDB = {} end
  local list = {}
  for uid, wp in pairs(self.waypoints) do
    if wp.persistent then
      local s = {}
      for i = 1, table.getn(SAVED) do s[SAVED[i]] = wp[SAVED[i]] end
      table.insert(list, s)
    end
  end
  table.sort(list, function(a, b) return a.seq < b.seq end)
  OctoCompassCharDB.waypoints = list
end

function OC:LoadWaypoints()
  local db = OctoCompassCharDB
  if type(db) ~= "table" or type(db.waypoints) ~= "table" then return end
  local list = db.waypoints
  self.loading = true
  for i = 1, table.getn(list) do
    local s = list[i]
    self:AddWaypoint(s.mapID, s.x, s.y, {
      title = s.title, owner = s.owner, key = s.key, arrivalDistance = s.arrivalDistance,
      clearOnArrival = s.clearOnArrival, zoneName = s.zoneName, cont = s.cont,
      zone = s.zone, persistent = true,
    })
  end
  self.loading = false
  self:SaveWaypoints()
end

-- Events and the throttled driver
local ARROW_STEP = 0.05

function OC:OnLogin()
  if not self:HasClassicAPI() then
    self.Print("ClassicAPI (C_Map) not found - OctoCompass stays idle.")
    return
  end
  self.running = true
  self:LearnZone()
  if self.Arrow then self.Arrow:Create() end
  if self.Button then self.Button:Create() end
  if self.Slash then self.Slash:RegisterWay() end
  local acc = 0
  self.frame:SetScript("OnUpdate", function()
    acc = acc + (arg1 or 0)
    if acc < ARROW_STEP then return end
    acc = 0
    local now = GetTime and GetTime() or 0
    local info = OC:Update(now)
    if OC.Arrow then OC.Arrow:Render(info, now) end
    if OC.Pins then OC.Pins:Tick(now) end
  end)
end

OC.frame = CreateFrame("Frame", "OctoCompassCoreFrame")
OC.frame:RegisterEvent("ADDON_LOADED")
OC.frame:RegisterEvent("PLAYER_LOGIN")
OC.frame:RegisterEvent("ZONE_CHANGED_NEW_AREA")
OC.frame:RegisterEvent("WORLD_MAP_UPDATE")
OC.frame:SetScript("OnEvent", function()
  if event == "ADDON_LOADED" and arg1 == "OctoCompass" then
    if type(OctoCompassDB) ~= "table" then OctoCompassDB = {} end
    if type(OctoCompassCharDB) ~= "table" then OctoCompassCharDB = {} end
    if type(OctoCompassDB.zoneMapIDs) == "table" then
      for k, v in pairs(OctoCompassDB.zoneMapIDs) do OC.zoneMapIDs[k] = v end
    end
    OC:LoadWaypoints()
  elseif event == "PLAYER_LOGIN" then
    OC:OnLogin()
  elseif OC.running then
    if event == "ZONE_CHANGED_NEW_AREA" then OC:LearnZone() end
    if OC.Pins then OC.Pins.dirty = true end
  end
end)
