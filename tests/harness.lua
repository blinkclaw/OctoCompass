-- Tiny test harness (Lua 5.0).
T = { passed = 0, failed = 0, file = "?" }

function T.ok(cond, msg)
  if not cond then error(msg or "assertion failed", 2) end
end

function T.eq(a, b, msg)
  if a ~= b then
    error((msg or "values differ") .. ": expected " .. tostring(b) .. ", got " .. tostring(a), 2)
  end
end

function T.near(a, b, eps, msg)
  eps = eps or 1e-6
  if type(a) ~= "number" or math.abs(a - b) > eps then
    error((msg or "not near") .. ": expected " .. tostring(b) .. ", got " .. tostring(a), 2)
  end
end

function T.test(name, fn)
  local ok, err = pcall(fn)
  if ok then
    T.passed = T.passed + 1
  else
    T.failed = T.failed + 1
    print("FAIL " .. T.file .. ": " .. name .. "\n     " .. tostring(err))
  end
end

function T.done()
  print(string.format("%-28s %d passed, %d failed", T.file, T.passed, T.failed))
  if T.failed > 0 then os.exit(1) end
end
