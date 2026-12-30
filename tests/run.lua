-- Runs one scenario file; tests/run.sh starts a process for each.
--   lua5.1 tests/run.lua <name> <file> [<what the sweep plays>]
print_real = print   -- the fake game's print goes to its chat
local NAME, FILE = arg[1], arg[2]
local ran, result = xpcall(function()
  local T = dofile("tests/lib.lua")
  T.sweep = arg[3]
  assert(loadfile(FILE))(T)
  -- in every scenario (see M.gameFrame in mock.lua)
  T.check("the game's own bars and buttons were looked at, never changed", #T.M.violations == 0, table.concat(T.M.violations, " | "))
  T.check("no hidden value was compared, measured, tested or used as a key", #T.M.breaches == 0, table.concat(T.M.breaches, " | "))
  return T.count
end, debug.traceback)
if not ran then print_real(NAME .. ": CRASH " .. result); os.exit(1) end
print_real(("%s: %d passed, %d failed"):format(NAME, result.passed, result.failed))
os.exit(result.failed > 0 and 1 or 0)
