-- Persistent waypoints survive a reload (SavedVariablesPerCharacter round trip).

T.test("persistent waypoints round trip", function()
  Mock.Reset()
  Mock.Load()
  Mock.Login()
  local OC = OctoCompass
  OC:AddWaypoint(148, 0.25, 0.75, { title = "Keep me", owner = "Pathfinder", key = "s1",
    persistent = true, arrivalDistance = 7, clearOnArrival = true })
  OC:AddWaypoint(148, 0.1, 0.1, { title = "Temporary" })
  OC:AddZoneWaypoint(2, 3, 0.4, 0.8, { title = "STV", persistent = true })
  local gone = OC:AddWaypoint(148, 0.3, 0.3, { title = "Removed", persistent = true })
  OC:RemoveWaypoint(gone)
  OC:SetOpt("scale", 1.25)

  -- "reload": keep only the saved tables
  local db, chardb = OctoCompassDB, OctoCompassCharDB
  T.eq(table.getn(chardb.waypoints), 2)
  Mock.Reset()
  OctoCompassDB, OctoCompassCharDB = db, chardb
  Mock.Load()
  Mock.Login()
  OC = OctoCompass

  local found = {}
  for uid, wp in pairs(OC.waypoints) do found[wp.title] = wp end
  T.ok(found["Keep me"], "restored")
  T.ok(found["STV"], "zone waypoint restored")
  T.eq(found["Temporary"], nil, "non-persistent not saved")
  T.eq(found["Removed"], nil, "removed not saved")
  local k = found["Keep me"]
  T.eq(k.mapID, 148); T.eq(k.x, 0.25); T.eq(k.y, 0.75)
  T.eq(k.owner, "Pathfinder"); T.eq(k.key, "s1")
  T.eq(k.arrivalDistance, 7); T.eq(k.clearOnArrival, true); T.eq(k.persistent, true)
  T.eq(found["STV"].zoneName, "Stranglethorn Vale")
  T.eq(OC:Opt("scale"), 1.25)
  T.eq(OC.Arrow.frame.scale, 1.25)
  T.eq(OC.waypoints[OC:GetActive()].title, "STV", "user waypoint outranks Pathfinder after reload")
end)

T.test("saved list survives an empty or missing DB", function()
  Mock.Reset()
  OctoCompassCharDB = { waypoints = "garbage" }
  Mock.Load()
  Mock.Login()
  T.eq(OctoCompass:GetActive(), nil)
end)

T.done()
