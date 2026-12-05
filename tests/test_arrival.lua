local function fresh()
  Mock.Reset()
  Mock.Load()
  Mock.Login()
  return OctoCompass
end

-- 10 yards east of the player on Darkshore (6550 yd wide)
local NEAR_X = 0.5 + 10 / 6550

T.test("arrival: onArrive + ARRIVED once, clear, next active by priority", function()
  local OC = fresh()
  local calls, events = 0, {}
  OC:RegisterCallback(function(ev, uid) if ev == "ARRIVED" then table.insert(events, uid) end end)
  local q = OC:AddWaypoint(148, 0.9, 0.9, { owner = "Questie" })
  local o = OC:AddWaypoint(148, 0.8, 0.8, { owner = "Other" })
  local p = OC:AddWaypoint(148, NEAR_X, 0.5, { owner = "Pathfinder", clearOnArrival = true,
    onArrive = function(uid, wp) calls = calls + 1; T.eq(wp.owner, "Pathfinder") end })
  T.eq(OC:GetActive(), p)
  Mock.Run(1)
  T.eq(calls, 1, "onArrive once")
  T.eq(table.getn(events), 1, "ARRIVED once")
  T.eq(events[1], p)
  T.eq(OC:GetWaypoint(p), nil, "cleared")
  T.eq(OC:GetActive(), q, "Questie outranks Other")
  Mock.Run(1)
  T.eq(calls, 1)
end)

T.test("onArrive errors are contained", function()
  local OC = fresh()
  local p = OC:AddWaypoint(148, NEAR_X, 0.5, { clearOnArrival = true, onArrive = function() error("boom") end })
  Mock.Run(0.2)
  T.eq(OC:GetWaypoint(p), nil)
end)

T.test("no clear: arrived look (pulsing pin) and callback fires once while inside", function()
  local OC = fresh()
  local calls = 0
  local p = OC:AddWaypoint(148, NEAR_X, 0.5, { title = "Camp", onArrive = function() calls = calls + 1 end })
  Mock.Run(1)
  T.eq(calls, 1)
  T.eq(OC:GetActive(), p)
  T.eq(OC.Arrow.mode, "arrived")
  T.eq(OC.Arrow.arrow.shown, false, "arrow hidden")
  T.eq(OC.Arrow.pin.shown, true, "pin shown")
  T.eq(OC.Arrow.dist.text, "Arrived")
  local a1 = OC.Arrow.pin.alpha
  Mock.Run(0.15)
  T.ok(OC.Arrow.pin.alpha ~= a1, "pin pulses")
  -- walk away (beyond arrival + hysteresis) and come back: fires again
  Mock.player.x = 0.5 - 30 / 6550
  Mock.Run(0.2)
  T.eq(OC.Arrow.mode, "arrow")
  Mock.player.x = 0.5
  Mock.Run(0.2)
  T.eq(calls, 2)
end)

T.test("custom arrivalDistance", function()
  local OC = fresh()
  local calls = 0
  OC:AddWaypoint(148, NEAR_X, 0.5, { arrivalDistance = 5, onArrive = function() calls = calls + 1 end })
  Mock.Run(0.5)
  T.eq(calls, 0, "10 yd away, 5 yd radius")
end)

T.test("onArrive replacing its own waypoint: new one gets fresh state", function()
  local OC = fresh()
  local secondArrived = 0
  local second
  OC:AddWaypoint(148, NEAR_X, 0.5, { owner = "Pathfinder", onArrive = function(uid)
    OC:RemoveWaypoint(uid, "Pathfinder")
    -- next step is at the same place: it must arrive on its own, not inherit "arrived"
    second = OC:AddWaypoint(148, NEAR_X, 0.5, { owner = "Pathfinder",
      onArrive = function() secondArrived = secondArrived + 1 end })
  end })
  Mock.Run(0.5)
  T.ok(second, "second added")
  T.eq(OC:GetActive(), second)
  T.eq(secondArrived, 1, "second waypoint fired its own arrival")
end)

T.test("closest-after-clear is off by default (priority used)", function()
  local OC = fresh()
  local far = OC:AddWaypoint(148, 0.9, 0.5, { owner = "Questie" })
  local near = OC:AddWaypoint(148, 0.55, 0.5, { owner = "Other" })
  local u = OC:AddWaypoint(148, NEAR_X, 0.5, { clearOnArrival = true })
  Mock.Run(0.2)
  T.eq(OC:GetActive(), far)
end)

T.test("closest-after-clear picks the nearest waypoint on the current map", function()
  local OC = fresh()
  OC:SetOpt("closestAfterClear", true)
  OC:AddWaypoint(148, 0.9, 0.5, { owner = "Questie" })
  OC:AddWaypoint(141, 0.5, 0.5, { owner = "Questie" }) -- other map: ignored
  local near = OC:AddWaypoint(148, 0.55, 0.5, { owner = "Other" })
  OC:AddWaypoint(148, NEAR_X, 0.5, { clearOnArrival = true })
  Mock.Run(0.2)
  T.eq(OC:GetActive(), near)
  -- it stays chosen on later ticks even though Questie outranks it
  Mock.Run(0.5)
  T.eq(OC:GetActive(), near)
end)

T.done()
