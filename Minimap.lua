-- OctoCompass: minimap button with a small menu.
-- A named Minimap child Button with OnClick, so minimap-button collectors
-- (e.g. pandaUI "Group minimap icons") pick it up like any other addon's.

local OC = OctoCompass
local B = {}
OC.Button = B

local NAME = "OctoCompassMinimapButton"
local RADIUS_OUTSET = 10

local function Angle() return OC:Opt("buttonAngle") or 200 end

function B:Place()
  local f, mm = self.frame, Minimap
  if not f or not mm then return end
  local a = math.rad(Angle())
  local r = (mm:GetWidth() or 140) / 2 + RADIUS_OUTSET
  f:ClearAllPoints()
  f:SetPoint("CENTER", mm, "CENTER", math.cos(a) * r, math.sin(a) * r)
end

-- Cursor angle around the minimap centre, in degrees [0, 360).
function B:CursorAngle()
  local mm = Minimap
  if not (mm and GetCursorPosition and mm.GetCenter) then return nil end
  local mx, my = mm:GetCenter()
  local scale = mm:GetEffectiveScale() or 1
  local cx, cy = GetCursorPosition()
  if not (mx and cx) then return nil end
  local deg = math.deg(math.atan2(cy / scale - my, cx / scale - mx))
  if deg < 0 then deg = deg + 360 end
  return deg
end

function B:MenuItems()
  local locked = OC:Opt("locked")
  return {
    { text = "Remove current waypoint", func = function() OC.Slash.Command("remove") end },
    { text = "Remove all waypoints", func = function() OC.Slash.Command("clear") end },
    { text = locked and "Unlock arrow" or "Lock arrow",
      func = function() OC.Slash.Command(locked and "unlock" or "lock") end },
    { text = "Reset arrow position", func = function() OC.Slash.Command("reset") end },
    { text = "List waypoints", func = function() OC.Slash.Command("list") end },
    { text = "Hide this button (/compass button on)", func = function() OC.Slash.Command("button off") end },
  }
end

function B:ShowMenu()
  if not (UIDropDownMenu_Initialize and ToggleDropDownMenu and UIDropDownMenu_AddButton) then
    -- No dropdown support: print the commands instead of failing.
    OC.Slash.Command("help")
    return
  end
  if not self.menu then
    self.menu = CreateFrame("Frame", "OctoCompassMenu", UIParent, "UIDropDownMenuTemplate")
  end
  local items = self:MenuItems()
  UIDropDownMenu_Initialize(self.menu, function()
    UIDropDownMenu_AddButton({ text = "OctoCompass", isTitle = 1, notCheckable = 1 })
    for i = 1, table.getn(items) do
      UIDropDownMenu_AddButton({ text = items[i].text, func = items[i].func, notCheckable = 1 })
    end
  end, "MENU")
  ToggleDropDownMenu(1, nil, self.menu, "cursor")
end

function B:Create()
  if self.frame or not Minimap or not CreateFrame then return self.frame end
  local f = CreateFrame("Button", NAME, Minimap)
  self.frame = f
  f:SetWidth(31)
  f:SetHeight(31)
  f:SetFrameStrata("MEDIUM")
  f:SetFrameLevel(8)
  f:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  f:RegisterForDrag("LeftButton")
  f:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

  local icon = f:CreateTexture(nil, "BACKGROUND")
  icon:SetTexture("Interface\\AddOns\\OctoCompass\\media\\icon")
  icon:SetWidth(20)
  icon:SetHeight(20)
  icon:SetPoint("CENTER", f, "CENTER", 0, 1)
  local border = f:CreateTexture(nil, "OVERLAY")
  border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
  border:SetWidth(53)
  border:SetHeight(53)
  border:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)

  f:SetScript("OnClick", function()
    if arg1 == "RightButton" then
      OC.Slash.Command("remove")
    else
      B:ShowMenu()
    end
  end)
  f:SetScript("OnDragStart", function()
    this:SetScript("OnUpdate", function()
      local a = B:CursorAngle()
      if a then OC:SetOpt("buttonAngle", a) B:Place() end
    end)
  end)
  f:SetScript("OnDragStop", function() this:SetScript("OnUpdate", nil) end)
  f:SetScript("OnEnter", function()
    if not GameTooltip then return end
    GameTooltip:SetOwner(this, "ANCHOR_LEFT")
    GameTooltip:AddLine("OctoCompass")
    local uid = OC:GetActive()
    local wp = uid and OC:GetWaypoint(uid)
    if wp then
      local d = OC:GetDistance(uid)
      GameTooltip:AddLine((wp.title or "Waypoint") .. (d and (" - " .. OC.Math.FormatDistance(d)) or ""), 1, 1, 1)
    else
      GameTooltip:AddLine("No active waypoint", 0.7, 0.7, 0.7)
    end
    local here = OC:PlayerCoordsText()
    if here then GameTooltip:AddLine("You: " .. here .. "   (/way x y title)", 0.8, 0.8, 0.8) end
    GameTooltip:AddLine("Left-click: menu   Right-click: remove waypoint", 0.6, 0.8, 1)
    GameTooltip:Show()
  end)
  f:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
  self:Apply()
  return f
end

function B:Apply()
  local f = self.frame
  if not f then return end
  if OC:Opt("showButton") then self:Place() f:Show() else f:Hide() end
end
