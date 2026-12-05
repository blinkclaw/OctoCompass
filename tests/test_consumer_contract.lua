-- How a guide addon (here a stand-in for "Pathfinder") is expected to use
-- the public API. Only documented calls from API.md are used.

Mock.Reset()
Mock.Load()
Mock.Login()

-- ---- the consumer ------------------------------------------------------
local Guide = { owner = "Pathfinder", arrived = {} }

function Guide:Available()
  return type(OctoCompass) == "table" and type(OctoCompass.AddWaypoint) == "function"
end

function Guide:ShowStep(step)
  -- one waypoint per guide; the key makes each new step replace the last
  return OctoCompass:AddWaypoint(step.mapID, step.x, step.y, {
    title = step.title, owner = self.owner, key = "current-step",
    arrivalDistance = 10, clearOnArrival = true,
    onArrive = function(uid) table.insert(Guide.arrived, step.title) end,
  })
end

function Guide:Stop()
  OctoCompass:RemoveOwner(self.owner)
end

-- -----------------------------------------------------------------------
local OC = OctoCompass

T.test("consumer detects the API and version", function()
  T.ok(Guide:Available())
  T.eq(type(OC.version), "string")
end)

T.test("consumer step replaces previous step (owned, keyed)", function()
  local a = Guide:ShowStep({ mapID = 148, x = 0.7, y = 0.5, title = "Step 1" })
  local b = Guide:ShowStep({ mapID = 148, x = 0.6, y = 0.5, title = "Step 2" })
  T.eq(OC:GetWaypoint(a), nil)
  T.eq(OC:GetWaypoint(b).title, "Step 2")
  T.eq(OC:GetWaypoint(b).owner, "Pathfinder")
  T.eq(OC:GetActive(), b)
  T.near(OC:GetDistance(b), 655, 0.01)
  T.near(OC:GetDirection(b), 3 * math.pi / 2, 1e-9)
  Guide:Stop()
end)

T.test("consumer cannot remove the user's or Questie's waypoints", function()
  local user = OC:AddWaypoint(148, 0.2, 0.2, { title = "Mine" })
  local q = OC:AddWaypoint(148, 0.3, 0.3, { owner = "Questie" })
  local g = Guide:ShowStep({ mapID = 148, x = 0.4, y = 0.4, title = "Guide" })
  T.eq(OC:GetActive(), user, "user outranks the guide")
  T.eq(OC:RemoveWaypoint(user, Guide.owner), false)
  T.eq(OC:RemoveWaypoint(q, Guide.owner), false)
  Guide:Stop()
  T.ok(OC:GetWaypoint(user) and OC:GetWaypoint(q), "others untouched")
  T.eq(OC:GetWaypoint(g), nil)
  OC:RemoveWaypoint(user)
  OC:RemoveWaypoint(q)
end)

T.test("consumer gets ARRIVED and ACTIVE_CHANGED callbacks", function()
  local log = {}
  local cb = function(ev, uid) table.insert(log, ev) end
  OC:RegisterCallback(cb)
  local near = Guide:ShowStep({ mapID = 148, x = 0.5 + 5 / 6550, y = 0.5, title = "Here" })
  Mock.Run(0.3)
  T.eq(Guide.arrived[1], "Here", "onArrive ran")
  T.eq(OC:GetWaypoint(near), nil, "cleared on arrival")
  local s = table.concat(log, ",")
  T.eq(s, "ACTIVE_CHANGED,ARRIVED,ACTIVE_CHANGED")
  OC:UnregisterCallback(cb)
  Guide:ShowStep({ mapID = 148, x = 0.9, y = 0.9, title = "Later" })
  T.eq(table.getn(log), 3, "unregistered")
  Guide:Stop()
end)

T.test("consumer zone-index waypoint (1.12 GetMapZones indices)", function()
  local uid = OC:AddZoneWaypoint(1, 2, 0.55, 0.6, { owner = Guide.owner, title = "Dolanaar" })
  T.eq(OC:GetWaypoint(uid).mapID, 141)
  T.eq(OC:GetDistance(uid), nil, "different map, no conversion: unknown")
  Guide:Stop()
  T.eq(OC:GetActive(), nil)
end)

T.done()
