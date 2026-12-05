-- Minimal WoW 1.12 + ClassicAPI mock for OctoCompass tests (Lua 5.0).
-- Usage: dofile("tests/mock.lua"); Mock.Reset(); Mock.Load(); Mock.Login()

Mock = {}

local function noop() end

local Frame = {}
local FrameMT = { __index = function(t, k) return Frame[k] or noop end }

local function newFrame(kind, name)
  local f = setmetatable({ kind = kind, name = name, scripts = {}, events = {},
    shown = true, width = 100, height = 100, alpha = 1, level = 1 }, FrameMT)
  table.insert(Mock.frames, f)
  if name then getfenv(0)[name] = f end
  return f
end

function Frame:SetScript(n, fn) self.scripts[n] = fn end
function Frame:GetScript(n) return self.scripts[n] end
function Frame:RegisterEvent(e) self.events[e] = true end
function Frame:Show() self.shown = true end
function Frame:Hide() self.shown = false end
function Frame:IsShown() return self.shown end
function Frame:IsVisible() return self.shown end
function Frame:SetText(t) self.text = t end
function Frame:GetText() return self.text end
function Frame:SetTexCoord(...) self.texcoord = arg end
function Frame:SetVertexColor(r, g, b) self.color = { r, g, b } end
function Frame:SetAlpha(a) self.alpha = a end
function Frame:SetWidth(w) self.width = w end
function Frame:SetHeight(h) self.height = h end
function Frame:GetWidth() return self.width end
function Frame:GetHeight() return self.height end
function Frame:SetPoint(...) self.point = arg end
function Frame:GetPoint() local p = self.point or {} return p[1], p[2], p[3], p[4], p[5] end
function Frame:GetFrameLevel() return self.level end
function Frame:SetFrameLevel(l) self.level = l end
function Frame:SetScale(s) self.scale = s end
function Frame:GetZoom() return Mock.zoom end
function Frame:CreateTexture() return newFrame("Texture") end
function Frame:CreateFontString() return newFrame("FontString") end
function Frame:AddMessage(m) table.insert(Mock.messages, m) end

function Mock.Reset()
  local G = getfenv(0)
  Mock.frames, Mock.messages, Mock.calls = {}, {}, {}
  Mock.zoom = 0
  Mock.time = 100
  -- world: map id -> { name, w, h, continent, origin x/y in world yards }
  Mock.maps = {
    [148] = { name = "Darkshore", w = 6550, h = 4366.66, cont = 1, ox = 0, oy = 0 },
    [141] = { name = "Teldrassil", w = 5091.66, h = 3393.75, cont = 1, ox = 9000, oy = 3000 },
    [12] = { name = "Elwynn Forest", w = 3470.83, h = 2314.58, cont = 0, ox = 0, oy = 0 },
  }
  Mock.player = { mapID = 148, x = 0.5, y = 0.5, facing = 0, zone = "Darkshore" }
  Mock.worldConversion = false
  Mock.continents = { "Kalimdor", "Eastern Kingdoms" }
  Mock.zones = {
    { "Darkshore", "Teldrassil", "Thousand Needles" },
    { "Elwynn Forest", "Stormwind City", "Stranglethorn Vale", "Alterac Mountains", "Alterac Valley" },
  }
  Mock.worldMap = { shown = false, cont = 1, zone = 1 }

  G.OctoCompass = nil
  G.OctoCompassDB, G.OctoCompassCharDB = nil, nil
  G.SlashCmdList = {}
  for k in pairs(G) do
    if type(k) == "string" and string.find(k, "^SLASH_") then G[k] = nil end
  end
  G.this, G.event, G.arg1 = nil, nil, nil
  G.CreateFrame = function(kind, name) return newFrame(kind, name) end
  G.UIParent = newFrame("Frame", "UIParent")
  G.Minimap = newFrame("Minimap", "Minimap")
  G.Minimap.width = 140
  G.WorldMapFrame = newFrame("Frame", "WorldMapFrame")
  G.WorldMapFrame.IsVisible = function() return Mock.worldMap.shown end
  G.WorldMapButton = newFrame("Frame", "WorldMapButton")
  G.WorldMapButton.width, G.WorldMapButton.height = 1000, 667
  G.GameTooltip = newFrame("GameTooltip", "GameTooltip")
  G.DEFAULT_CHAT_FRAME = newFrame("ScrollingMessageFrame")
  G.GetTime = function() return Mock.time end
  G.GetPlayerFacing = function() return Mock.player.facing end
  G.GetRealZoneText = function() return Mock.player.zone end
  G.GetMapContinents = function() return unpack(Mock.continents) end
  G.GetMapZones = function(c) return unpack(Mock.zones[c] or {}) end
  G.GetCurrentMapContinent = function() return Mock.worldMap.cont end
  G.GetCurrentMapZone = function() return Mock.worldMap.zone end
  G.SetMapToCurrentZone = function() Mock.calls.SetMapToCurrentZone = (Mock.calls.SetMapToCurrentZone or 0) + 1 end
  G.SetMapZoom = function() Mock.calls.SetMapZoom = (Mock.calls.SetMapZoom or 0) + 1 end

  G.C_Map = {
    GetBestMapForUnit = function(unit) return Mock.player.mapID end,
    GetPlayerMapPosition = function(mapID, unit)
      local p = Mock.player
      if mapID ~= p.mapID or not p.x then return nil end
      return { x = p.x, y = p.y, GetXY = function(self) return self.x, self.y end }
    end,
    GetMapWorldSize = function(mapID)
      local m = Mock.maps[mapID]
      if m then return m.w, m.h end
    end,
    GetMapInfo = function(mapID)
      local m = Mock.maps[mapID]
      if m then return { mapID = mapID, name = m.name, mapType = 3 } end
    end,
  }
end

-- Optional cross-map conversion (feature-detected by the addon).
function Mock.EnableWorldConversion()
  C_Map.GetWorldPosFromMapPos = function(mapID, pos)
    local m = Mock.maps[mapID]
    if not m then return nil end
    local x, y = pos:GetXY()
    -- world x grows north, y grows west
    return m.cont, { x = m.ox - y * m.h, y = m.oy - x * m.w }
  end
end

function Mock.Load()
  local files = { "Math.lua", "Core.lua", "Arrow.lua", "Pins.lua", "Slash.lua", "Minimap.lua" }
  for i = 1, table.getn(files) do dofile(files[i]) end
end

function Mock.Fire(ev, a1)
  for i = 1, table.getn(Mock.frames) do
    local f = Mock.frames[i]
    if f.events[ev] and f.scripts.OnEvent then
      this, event, arg1 = f, ev, a1
      f.scripts.OnEvent()
    end
  end
end

function Mock.Login()
  Mock.Fire("ADDON_LOADED", "OctoCompass")
  Mock.Fire("PLAYER_LOGIN")
end

-- Run the core OnUpdate driver for `seconds` in 0.05 s steps.
function Mock.Run(seconds)
  local f = OctoCompass.frame
  local steps = math.floor(seconds / 0.05 + 0.5)
  for i = 1, steps do
    Mock.time = Mock.time + 0.05
    this, arg1 = f, 0.05
    if f.scripts.OnUpdate then f.scripts.OnUpdate() end
  end
end

function Mock.Slash(cmdKey, msg)
  return SlashCmdList[cmdKey](msg)
end

function Mock.LastMessage()
  return Mock.messages[table.getn(Mock.messages)] or ""
end
