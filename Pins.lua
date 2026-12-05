-- OctoCompass: small pins on the world map and minimap.
-- Never changes the world map's zone: only reads what it already shows.

local OC = OctoCompass
local M = OC.Math
local P = { world = {}, mini = {}, last = 0, dirty = true }
OC.Pins = P

local TEXTURE = "Interface\\AddOns\\OctoCompass\\media\\pin"
P.STEP = 0.5
-- Approximate outdoor minimap radius in yards per zoom level (0..5).
P.MINIMAP_RADIUS = { [0] = 233.33, 200, 166.67, 133.33, 100, 66.67 }

local function acquire(pool, parent, i, size)
  local pin = pool[i]
  if not pin then
    pin = CreateFrame("Frame", nil, parent)
    pin:SetWidth(size)
    pin:SetHeight(size)
    pin.tex = pin:CreateTexture(nil, "OVERLAY")
    pin.tex:SetAllPoints(pin)
    pin.tex:SetTexture(TEXTURE)
    pin:EnableMouse(true)
    pin:SetScript("OnEnter", function()
      local wp = OC.waypoints[this.uid]
      if wp and GameTooltip then
        GameTooltip:SetOwner(this, "ANCHOR_RIGHT")
        GameTooltip:SetText(wp.title or "Waypoint")
        local d = OC:GetDistance(this.uid)
        if d then GameTooltip:AddLine(M.FormatDistance(d), 1, 1, 1) end
        GameTooltip:Show()
      end
    end)
    pin:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    pool[i] = pin
  end
  return pin
end

local function hideFrom(pool, first)
  for i = first, table.getn(pool) do pool[i]:Hide() end
end

local function colour(pin, uid)
  if uid == OC.active then pin.tex:SetVertexColor(0.1, 1, 0.3)
  else pin.tex:SetVertexColor(1, 0.85, 0.1) end
end

function P:UpdateMinimap()
  if not Minimap then return end
  local radiusYards = self.MINIMAP_RADIUS[Minimap:GetZoom() or 0] or self.MINIMAP_RADIUS[0]
  local radiusPx = (Minimap:GetWidth() or 140) / 2 - 5
  local n = 0
  for uid, wp in pairs(OC.waypoints) do
    local dx, dy = OC:Vector(wp)
    if dx then
      n = n + 1
      local pin = acquire(self.mini, Minimap, n, 12)
      local px, py, clamped = M.MinimapOffset(dx, dy, radiusYards, radiusPx)
      pin.uid = uid
      pin:ClearAllPoints()
      pin:SetPoint("CENTER", Minimap, "CENTER", px, py)
      pin:SetAlpha(clamped and 0.6 or 1)
      colour(pin, uid)
      pin:Show()
    end
  end
  hideFrom(self.mini, n + 1)
end

function P:UpdateWorldMap()
  local parent = WorldMapButton or WorldMapDetailFrame
  local n = 0
  if parent and WorldMapFrame and WorldMapFrame:IsVisible()
    and GetCurrentMapContinent and GetCurrentMapZone and GetMapZones then
    local c, z = GetCurrentMapContinent(), GetCurrentMapZone()
    if c and z and c > 0 and z > 0 then
      local name = ({ GetMapZones(c) })[z]
      local mapID = OC:ResolveZoneMapID(name)
      local w, h = parent:GetWidth(), parent:GetHeight()
      for uid, wp in pairs(OC.waypoints) do
        local here = (mapID and wp.mapID == mapID) or (name and wp.zoneName == name)
        if here then
          n = n + 1
          local pin = acquire(self.world, parent, n, 16)
          pin.uid = uid
          pin:SetFrameLevel(parent:GetFrameLevel() + 5)
          pin:ClearAllPoints()
          pin:SetPoint("CENTER", parent, "TOPLEFT", wp.x * w, -wp.y * h)
          colour(pin, uid)
          pin:Show()
        end
      end
    end
  end
  hideFrom(self.world, n + 1)
end

-- Called from the core driver; refreshes every STEP seconds or when dirty.
function P:Tick(now)
  if not self.dirty and now - self.last < self.STEP then return end
  self.dirty, self.last = false, now
  self:UpdateMinimap()
  self:UpdateWorldMap()
end
