-- Makes the addon's code raise where the game raises on a hidden ("secret") value.
--
-- Plain Lua 5.1 cannot do that by itself: it never asks a value what it thinks of `==` with another
-- type, of being a table key, or of `if`. So the addon's source is changed while the tests load it:
--   a == b    STRICT.eq(a, b)          t[k]        t[STRICT.key(k)]
--   a ~= b    STRICT.ne(a, b)          if, and, or, not, while, until    STRICT.truth(...)
-- Calls only go in between the words, on the same line: line numbers in an error stay right.
-- The other way was a patched Lua, which everybody who runs the tests would have to build.
-- The rules (warcraft.wiki.gg: Secret_Values, and Blizzard's notes to patch 12.0): comparing with nil
-- or another type is false without an error; with the same type it raises. A hidden boolean cannot be tested.
-- What can never raise is left alone, because these calls are a third of the time of a sweep: a comparison
-- with the word nil, a key that is written out, and a test of what a comparison or `not` just answered.
local OPENS = { ["("] = ")", ["["] = "]", ["{"] = "}" }
local CLOSES = { [")"] = "(", ["]"] = "[", ["}"] = "{" }
local function set(text) local out = {} for word in text:gmatch("%S+") do out[word] = true end return out end
local KEYWORDS = set("and break do else elseif end false for function if in local nil not or repeat return then true until while")
-- What an operand can not contain, outside brackets: the words around an expression, by how tightly they bind.
local AROUND = set("( [ { ) ] } , ; = if elseif while until then do else end return local for in repeat break function")
local COMPARES = set("== ~= < > <= >=")

local function tokens(source, name)
  local list, at = {}, 1
  while at <= #source do
    local from, to = source:find("^%s+", at)
    if not from then
      local level = source:match("^%-%-%[(=*)%[", at)
      if level then from, to = at, select(2, source:find("]" .. level .. "]", at, true))
      elseif source:find("^%-%-", at) then from, to = at, (source:find("\n", at, true) or #source + 1) - 1 end
    end
    if not from then
      local level, quote = source:match("^%[(=*)%[", at), source:match("^[\"']", at)
      if level then to = select(2, source:find("]" .. level .. "]", at, true))
      elseif quote then
        to = at + 1
        while source:sub(to, to) ~= quote do to = to + (source:sub(to, to) == "\\" and 2 or 1) end
      else
        for _, pattern in ipairs({ "^[%a_][%w_]*", "^0x%x+", "^%d+%.?%d*[eE][+-]?%d+", "^%d+%.%d+", "^%d+", "^%.%d+", "^%.%.%.?", "^[=~<>]=", "^." }) do
          to = to or select(2, source:find(pattern, at))
        end
      end
      local text = source:sub(at, to)
      list[#list + 1] = { text = text, from = at, to = to, word = text:find("^[%a_]") ~= nil and not KEYWORDS[text],
        value = level ~= nil or quote ~= nil or text:find("^%.?%d") ~= nil or text == "..." or text == "nil" or text == "true" or text == "false" }
    end
    assert(to, name .. ": the tests cannot read this source")
    at = to + 1
  end
  return list
end

local function strict(source, name)
  local list, stack, blocks = tokens(source, name), {}, {}
  for i, t in ipairs(list) do
    if t.text == "function" or t.text == "if" or t.text == "do" then blocks[#blocks + 1] = i
    elseif t.text == "end" then t.pair = table.remove(blocks) end
    if OPENS[t.text] and not t.value then stack[#stack + 1] = i
    elseif CLOSES[t.text] then local open = table.remove(stack); t.pair, list[open].pair = open, i end
  end
  local before, after, instead = {}, {}, {}
  -- The first and the last word of the operand next to word i.
  local function leftOf(i, stop)
    local k = i - 1
    while list[k] do
      local t = list[k]
      if t.pair and CLOSES[t.text] then k = t.pair - 1
      elseif t.text == "end" and list[t.pair].text == "function" then k = t.pair - 1
      elseif AROUND[t.text] or stop[t.text] then break
      else k = k - 1 end
    end
    return k + 1
  end
  local function rightOf(i, stop)
    local k, ended = i + 1, false   -- ended: a value is complete, so another word starts the next statement
    while list[k] do
      local t = list[k]
      if t.pair and OPENS[t.text] then k, ended = t.pair + 1, true
      elseif AROUND[t.text] or stop[t.text] or ended and t.word then break
      else k, ended = k + 1, t.word or t.value end
    end
    return k - 1
  end
  local function wrap(from, to, call)
    before[from] = "STRICT." .. call .. "(" .. (before[from] or "")
    after[to] = (after[to] or "") .. ")"
  end
  local LOGIC = set("and or")
  local function written(from, to) return from == to and list[from].value and list[from].text ~= "..." end
  -- Is this operand sure to be a plain true or false?
  local function answered(from, to)
    local k, sure = from, list[from].text == "not"
    while k <= to do
      local t = list[k]
      if LOGIC[t.text] or t.text == "function" then return false end
      if COMPARES[t.text] then sure = true end
      k = (OPENS[t.text] and t.pair or k) + 1
    end
    return sure
  end
  local function test(from, to) if not answered(from, to) then wrap(from, to, "truth") end end
  local TIGHT = set("and or == ~= < > <= >= + - * / % ^ ..")
  for i, t in ipairs(list) do
    if t.text == "==" or t.text == "~=" then
      for word in pairs(COMPARES) do LOGIC[word] = true end
      local from, to = leftOf(i, LOGIC), rightOf(i, LOGIC)
      if not (from == i - 1 and list[from].text == "nil" or to == i + 1 and list[to].text == "nil") then
        wrap(from, to, t.text == "==" and "eq" or "ne")
        instead[i] = ","
      end
      for word in pairs(COMPARES) do LOGIC[word] = nil end
    end
  end
  -- Around the comparisons, so after them.
  for i, t in ipairs(list) do
    if t.text == "and" then test(leftOf(i, LOGIC), i - 1)
    elseif t.text == "or" then test(leftOf(i, set("or")), i - 1)
    elseif t.text == "not" then test(i + 1, rightOf(i, TIGHT))
    elseif t.text == "if" or t.text == "elseif" or t.text == "while" then
      local last, depth = i + 1, 0
      while depth > 0 or list[last].text ~= "then" and list[last].text ~= "do" do
        local word = list[last].text
        if word == "function" or word == "if" then depth = depth + 1 elseif word == "end" then depth = depth - 1 end
        last = last + 1
      end
      test(i + 1, last - 1)
    elseif t.text == "until" then test(i + 1, rightOf(i, {})) end
  end
  -- Last: a key is the whole of what is between its brackets.
  for i, t in ipairs(list) do
    if t.text == "[" and t.pair and not written(i + 1, t.pair - 1) then wrap(i + 1, t.pair - 1, "key") end
  end
  local out, at = {}, 1
  for i, t in ipairs(list) do
    out[#out + 1] = source:sub(at, t.from - 1) .. (before[i] or "") .. (instead[i] or t.text) .. (after[i] or "")
    at = t.to + 1
  end
  out[#out + 1] = source:sub(at)
  return table.concat(out)
end

return strict
