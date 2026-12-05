-- No ClassicAPI, or ClassicAPI calls that throw: no errors, stay idle / hide.

T.test("without ClassicAPI: one notice, idle, API still safe", function()
  Mock.Reset()
  C_Map = nil
  Mock.Load()
  Mock.Login()
  local OC = OctoCompass
  T.eq(table.getn(Mock.messages), 1, "exactly one notice")
  T.ok(string.find(Mock.messages[1], "ClassicAPI", 1, true))
  T.eq(OC.frame.scripts.OnUpdate, nil, "no OnUpdate driver")
  T.eq(OC.Arrow.frame, nil, "arrow not created")
  local uid = OC:AddWaypoint(148, 0.5, 0.5)
  T.eq(OC:GetDistance(uid), nil)
  T.eq(OC:GetDirection(uid), nil)
  Mock.Fire("ZONE_CHANGED_NEW_AREA")
  Mock.Fire("WORLD_MAP_UPDATE")
  T.eq(table.getn(Mock.messages), 1)
end)

T.test("throwing ClassicAPI calls are contained", function()
  Mock.Reset()
  Mock.Load()
  Mock.Login()
  local OC = OctoCompass
  local uid = OC:AddWaypoint(148, 0.6, 0.5)
  C_Map.GetPlayerMapPosition = function() error("not ready") end
  Mock.Run(0.2)
  T.eq(OC.Arrow.mode, "hidden")
  T.eq(OC:GetDistance(uid), nil)
  C_Map.GetWorldPosFromMapPos = function() error("nope") end
  OC.Pins:UpdateMinimap()
end)

T.done()
