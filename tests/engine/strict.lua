-- Does the fake client object to what the real one objects to? A mistake with a hidden value, or a method
-- that a kind of frame does not have, passed every test before and would have broken only in the game.
local T = ...
local M = T.M
local check = T.check
local N, S, B = M.SECRETS.number, M.SECRETS.string, M.SECRETS.boolean

-- One line of addon code, with v and w. Returns whether it ran, and its answer.
local function run(line, v, w)
  local ok, answer = pcall(assert(loadstring(T.strict("local v, w = ...\n" .. line, line))), v, w)
  return ok, answer
end
local function raises(name, line, v, w) check("raises: " .. name, not run(line, v, w), line) end
local function gives(name, line, v, w, wanted) local ok, got = run(line, v, w); check(name, ok and got == wanted, tostring(got)) end

raises("a number compared with a number", "return v == 0", N)
raises("a text compared with a text", 'return v ~= "x"', S)
raises("two hidden values of one type", "return v == w", N, M.SECRETS.number)
raises("deep in an expression", 'local t = { a = 1 } return t.a == 1 and (v == "x" or #t > 0)', S)
raises("smaller, bigger", "return v < 1", N)
raises("arithmetic", "return -v + 1", N)
raises("its length", "return #v", S)
raises("a key to read", "local t = {} return t[v]", S)
raises("a key to write", "local t = {} t[v] = 1", N)
raises("a key in a table made on the spot", "return { [v] = 1 }", N)
raises("a hidden boolean in an if", "if v then return 1 end", B)
raises("...in and, or, not, while", "return v and 1", B)
raises("...", "return v or 1", B)
raises("...", "return not v", B)
raises("...", "while v do return 1 end", B)
raises("...behind a comparison with nil", "if v ~= nil and v then return 1 end", B)
raises("...in brackets", "if (v) then return 1 end", B)
raises("a comparison with a nil inside one side", 'local f = function() end return v == (f(nil) or 0)', N)
raises("...after a comparison that is fine", "local t = 1 return t == 1 and not v", B)
gives("compared with nil: no error, and it is not nil", "return v == nil", N, nil, false)
gives("compared with another type: not the same", 'return v ~= "x"', N, nil, true)
gives("whether a hidden number is there may be tested", "if v then return 1 end", N, nil, 1)
gives("its type is told", "return type(v)", S, nil, "string")
gives("ordinary code gives the same answers", [=[
  local t, n = { [1] = "a", b = 2 }, 0   -- a == b, "[" and [[ in a comment
  for k, x in pairs(t) do if k == 1 and x == "a" or not (x ~= 2) then n = n + 1 end end
  repeat n = n + 1 until n == 5 or n > 9
  local f = n == 5 and function(...) if ... == nil then return "no" end return (...) end or error
  return f(7) == 7 and f() == "no" and #[[==]] == 2 and t[t.b - 1] .. "[" == "a["
]=], nil, nil, true)
local where = select(2, pcall(assert(loadstring(T.strict("local v = ...\n\nreturn v ==\n 1", "x"), "@x")), N))
check("an error names the line of the source", tostring(where):find("secret", 1, true) ~= nil)
-- (all but "smaller, bigger": to that one Lua itself objects)
check("each breach was written down, for the check at the end of every scenario", #M.breaches == 19, #M.breaches)
M.breaches = {}

-- Frames, textures and texts
local frame, button = CreateFrame("Frame"), CreateFrame("Button")
check("a method of the kind, also one the tests do nothing with", type(frame.SetClampedToScreen) == "function" and type(button.SetNormalTexture) == "function")
check("not on another kind", frame.SetNormalTexture == nil and frame.SetText == nil and frame:CreateTexture().SetText == nil and frame.SetValue == nil)
check("a misspelled one, or a field nobody set", frame.SetAlhpa == nil and frame.sig == nil)
check("a kind of frame the client does not have", not pcall(CreateFrame, "Buton"))
check("only a frame of the secure handler template can wrap a script", button.WrapScript == nil)
