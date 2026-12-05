-- OctoCompass: the movable direction arrow.

local OC = OctoCompass
local M = OC.Math
local A = { mode = "hidden" }
OC.Arrow = A

local MEDIA = "Interface\\AddOns\\OctoCompass\\media\\"
local SIZE = 56

function A:Create()
  if self.frame then return self.frame end
  local f = CreateFrame("Button", "OctoCompassArrowFrame", UIParent)
  f:SetWidth(SIZE)
  f:SetHeight(SIZE)
  f:SetMovable(true)
  f:EnableMouse(true)
  if f.SetClampedToScreen then f:SetClampedToScreen(true) end
  f:RegisterForDrag("LeftButton")
  f:RegisterForClicks("RightButtonUp")
  f:SetScript("OnDragStart", function()
    if not OC:Opt("locked") then this:StartMoving() end
  end)
  f:SetScript("OnDragStop", function()
    this:StopMovingOrSizing()
    A:SavePosition()
  end)
  f:SetScript("OnClick", function() -- right-click removes the active waypoint
    if arg1 == "RightButton" and OC.active then OC:RemoveWaypoint(OC.active) end
  end)

  local arrow = f:CreateTexture(nil, "ARTWORK")
  arrow:SetAllPoints(f)
  arrow:SetTexture(MEDIA .. "arrow")
  local pin = f:CreateTexture(nil, "ARTWORK")
  pin:SetPoint("CENTER", f, "CENTER", 0, 0)
  pin:SetTexture(MEDIA .. "pin")
  pin:Hide()

  local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  title:SetPoint("TOP", f, "BOTTOM", 0, -2)
  local dist = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  dist:SetPoint("TOP", title, "BOTTOM", 0, -2)
  local eta = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  eta:SetPoint("TOP", dist, "BOTTOM", 0, -2)

  self.frame, self.arrow, self.pin = f, arrow, pin
  self.title, self.dist, self.eta = title, dist, eta
  f:Hide()
  self:ApplySettings()
  return f
end

function A:SavePosition()
  local point, _, relPoint, x, y = self.frame:GetPoint()
  OC:SetOpt("pos", { point = point, relPoint = relPoint, x = x, y = y })
end

function A:ApplySettings()
  local f = self.frame
  if not f then return end
  f:SetScale(OC:Opt("scale"))
  local pos = OC:Opt("pos")
  f:ClearAllPoints()
  if type(pos) == "table" and pos.point then
    f:SetPoint(pos.point, UIParent, pos.relPoint or pos.point, pos.x or 0, pos.y or 0)
  else
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 180)
  end
end

function A:ResetPosition()
  OC:SetOpt("pos", nil)
  OC:SetOpt("scale", nil)
  self:ApplySettings()
end

-- info comes from OC:Update. Modes: hidden, arrow, arrived, elsewhere.
function A:Render(info, now)
  local f = self.frame
  if not f then return end
  local mode = "hidden"
  if info and info.uid and info.wp then
    if info.arrived then mode = "arrived"
    elseif info.dist and info.rel then mode = "arrow"
    elseif info.zoneText then mode = "elsewhere" end
  end
  self.mode = mode
  if mode == "hidden" then f:Hide() return end

  self.title:SetText(info.wp.title or "Waypoint")
  if mode == "arrow" then
    self.arrow:SetTexCoord(M.RotatedTexCoord(info.rel))
    self.arrow:SetVertexColor(M.ArrowColor(info.rel))
    self.arrow:Show()
    self.pin:Hide()
    self.dist:SetText(M.FormatDistance(info.dist))
  elseif mode == "arrived" then
    local p = 0.5 + 0.5 * math.sin((now or 0) * 5) -- pulse
    self.arrow:Hide()
    self.pin:SetWidth(30 + 10 * p)
    self.pin:SetHeight(30 + 10 * p)
    self.pin:SetAlpha(0.5 + 0.5 * p)
    self.pin:SetVertexColor(0.1, 1, 0.3)
    self.pin:Show()
    self.dist:SetText("Arrived")
  else -- elsewhere: no direction, no fake distance
    self.arrow:Hide()
    self.pin:Hide()
    self.dist:SetText("in " .. info.zoneText)
  end
  if mode == "arrow" and info.eta then
    self.eta:SetText(M.FormatETA(info.eta))
    self.eta:Show()
  else
    self.eta:Hide()
  end
  f:Show()
end
