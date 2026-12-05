-- Minimap button: discoverable by button collectors, menu actions, remove command.

T.test("button is a named Minimap child Button with OnClick, <= 40px", function()
  Mock.Reset(); Mock.Load(); Mock.Login()
  local f = OctoCompassMinimapButton
  T.ok(f ~= nil, "global frame exists")
  T.eq(f.kind, "Button")
  T.ok(f.width <= 40 and f.height <= 40, "small enough for collectors")
  T.ok(type(f.scripts.OnClick) == "function", "has OnClick")
  T.ok(f.shown, "shown by default")
end)

T.test("right-click removes the active waypoint only", function()
  Mock.Reset(); Mock.Load(); Mock.Login()
  local OC = OctoCompass
  local a = OC:AddWaypoint(148, 0.6, 0.5, { owner = "user", title = "A" })
  local b = OC:AddWaypoint(148, 0.7, 0.5, { owner = "Pathfinder", title = "B" })
  T.eq(OC:GetActive(), a, "user waypoint active")
  arg1 = "RightButton"; this = OctoCompassMinimapButton
  OctoCompassMinimapButton.scripts.OnClick()
  T.eq(OC:GetWaypoint(a), nil, "active removed")
  T.ok(OC:GetWaypoint(b) ~= nil, "other kept")
  T.eq(OC:GetActive(), b, "next becomes active")
end)

T.test("/compass remove and /way remove", function()
  Mock.Reset(); Mock.Load(); Mock.Login()
  local OC = OctoCompass
  OC:AddWaypoint(148, 0.6, 0.5, { owner = "user" })
  OC.Slash.Command("remove")
  T.eq(OC:GetActive(), nil)
  OC:AddWaypoint(148, 0.6, 0.5, { owner = "user" })
  OC.Slash.Way("remove")
  T.eq(OC:GetActive(), nil)
  OC.Slash.Command("remove")
  T.ok(string.find(Mock.messages[table.getn(Mock.messages)], "no active waypoint", 1, true))
end)

T.test("menu items work and the button can be hidden", function()
  Mock.Reset(); Mock.Load(); Mock.Login()
  local OC = OctoCompass
  OC:AddWaypoint(148, 0.6, 0.5, { owner = "user" })
  OC:AddWaypoint(148, 0.7, 0.5, { owner = "Questie" })
  local items = OC.Button:MenuItems()
  T.eq(table.getn(items), 6)
  items[2].func()  -- remove all
  T.eq(OC:GetActive(), nil)
  items[6].func()  -- hide button
  T.ok(not OctoCompassMinimapButton.shown, "hidden")
  OC.Slash.Command("button on")
  T.ok(OctoCompassMinimapButton.shown, "shown again")
end)

T.test("menu without dropdown support falls back to help", function()
  Mock.Reset(); Mock.Load(); Mock.Login()
  UIDropDownMenu_Initialize = nil
  local before = table.getn(Mock.messages)
  OctoCompass.Button:ShowMenu()
  T.ok(table.getn(Mock.messages) > before, "help printed")
end)
T.test("/compass where prints usable coordinates", function()
  Mock.Reset(); Mock.Load(); Mock.Login()
  OctoCompass.Slash.Command("where")
  local m = Mock.messages[table.getn(Mock.messages)]
  T.ok(string.find(m, "50.0 50.0", 1, true) ~= nil, "player at 50,50: " .. tostring(m))
end)

T.done()
