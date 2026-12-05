local function fresh()
  Mock.Reset()
  Mock.Load()
  Mock.Login()
  return OctoCompass
end

T.test("same map distance uses GetMapWorldSize yards", function()
  local OC = fresh()
  local uid = OC:AddWaypoint(148, 0.6, 0.5, { title = "East" })
  T.near(OC:GetDistance(uid), 655, 0.01)
  local uid2 = OC:AddWaypoint(148, 0.5, 0.4)
  T.near(OC:GetDistance(uid2), 436.666, 0.01)
  T.near(OC:GetDirection(uid), 3 * math.pi / 2, 1e-9, "east is 270 deg ccw")
  T.near(OC:GetDirection(uid2), 0, 1e-9, "north")
end)

T.test("cross-map without conversion is unknown (nil, never 0)", function()
  local OC = fresh()
  local uid = OC:AddWaypoint(141, 0.5, 0.5)
  T.eq(OC:GetDistance(uid), nil)
  T.eq(OC:GetDirection(uid), nil)
  -- even a waypoint at the "same" coordinates on another map is not 0
  local uid2 = OC:AddWaypoint(12, 0.5, 0.5)
  T.eq(OC:GetDistance(uid2), nil)
end)

T.test("cross-map shows 'in <zone>' and no arrow", function()
  local OC = fresh()
  OC:AddWaypoint(141, 0.5, 0.5, { title = "Dolanaar" })
  Mock.Run(0.1)
  T.eq(OC.Arrow.mode, "elsewhere")
  T.eq(OC.Arrow.dist.text, "in Teldrassil")
  T.eq(OC.Arrow.arrow.shown, false)
end)

T.test("cross-map with world conversion (feature-detected)", function()
  local OC = fresh()
  Mock.EnableWorldConversion()
  local uid = OC:AddWaypoint(141, 0, 0)
  -- player world: x = -0.5*4366.66, y = -0.5*6550; target world: (9000, 3000)
  local dn = 9000 + 0.5 * 4366.66
  local dw = 3000 + 0.5 * 6550
  T.near(OC:GetDistance(uid), math.sqrt(dn * dn + dw * dw), 0.01)
  local other = OC:AddWaypoint(12, 0.5, 0.5) -- other continent
  T.eq(OC:GetDistance(other), nil)
end)

T.test("hidden when position unavailable", function()
  local OC = fresh()
  OC:AddWaypoint(148, 0.6, 0.5)
  Mock.Run(0.1)
  T.eq(OC.Arrow.mode, "arrow")
  Mock.player.x = nil
  Mock.Run(0.1)
  T.eq(OC.Arrow.mode, "hidden")
  T.eq(OC.Arrow.frame.shown, false)
end)

T.test("hidden when facing unavailable", function()
  local OC = fresh()
  OC:AddWaypoint(148, 0.6, 0.5)
  GetPlayerFacing = function() return nil end
  Mock.Run(0.1)
  T.eq(OC.Arrow.mode, "hidden")
end)

T.test("hidden with no active waypoint", function()
  local OC = fresh()
  Mock.Run(0.1)
  T.eq(OC.Arrow.mode, "hidden")
end)

T.test("arrow rotation, colour and distance text", function()
  local OC = fresh()
  OC:AddWaypoint(148, 0.5, 0.4, { title = "North" })
  Mock.player.facing = 0
  Mock.Run(0.1)
  local a = OC.Arrow
  T.eq(a.mode, "arrow")
  T.eq(a.title.text, "North")
  T.eq(a.dist.text, "437 yd")
  T.near(a.arrow.texcoord[1], 0, 1e-9); T.near(a.arrow.texcoord[8], 1, 1e-9)
  T.eq(a.arrow.color[2], OctoCompass.Math.COLOR_ON_TARGET[2], "facing it -> on target colour")
  Mock.player.facing = math.pi -- now facing south: target behind
  Mock.Run(0.1)
  T.near(a.arrow.color[1], OctoCompass.Math.COLOR_BAD[1], 1e-9)
  T.near(a.arrow.color[2], OctoCompass.Math.COLOR_BAD[2], 1e-9)
end)

T.test("ETA is off by default and shown when enabled", function()
  local OC = fresh()
  OC:AddWaypoint(148, 0.6, 0.5)
  Mock.Run(2)
  T.eq(OC.Arrow.eta.shown, false)
  OC:SetOpt("showETA", true)
  for i = 1, 3 do
    Mock.player.x = Mock.player.x + 7 / 6550 -- 7 yd/s toward the target
    Mock.Run(1)
  end
  T.eq(OC.Arrow.eta.shown, true)
  T.ok(OC.Arrow.eta.text ~= nil and string.find(OC.Arrow.eta.text, "^%d+:%d%d$"), "m:ss text")
end)

T.done()
