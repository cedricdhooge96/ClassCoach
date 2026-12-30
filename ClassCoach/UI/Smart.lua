-- The smart key: one key that walks the coach's plan.
--
-- What the game allows, and what this is:
--   * One key press may do one thing. That never changes.
--   * An addon may not choose, during a fight, what your key will cast. So
--     the plan is loaded into a secure button BETWEEN fights (your level,
--     spells, demon, mana and usual kill time), as one /castsequence.
--   * The game's own cast sequence moves on only when the spell really went
--     off. A cast that fails (out of range, not ready, still casting) stays the
--     next step: press again. It starts over by itself on a new target and
--     after a fight, and after its last step.
--   * The coach reads where the sequence is (QueryCastSequence, the same
--     thing the game's own buttons read) and shows exactly that step.
--   * One key, picked on the setup page, with /coach smart 1, or in the game's
--     Keybindings screen. It will not cut off a spell you are channeling.
--
-- This is the same mechanism a /castsequence macro uses: one press, one action.
local _, ns = ...

local Smart = {}
ns.Smart = Smart

local NAME = "ClassCoachSmartButton"
Smart.NAME = NAME
local BIND = { next = "CLICK " .. NAME .. ":LeftButton" }

-- Names shown in the game's Keybindings screen
BINDING_HEADER_CLASSCOACH = "ClassCoach"
_G["BINDING_NAME_" .. BIND.next] = "Smart key"

-- Runs inside the game's secure environment on every key press, before the
-- press acts. It may only read what the game lets secure code read. It puts the
-- cast sequence on the button; the press then runs it.
-- (Secure code may not contain comments or define functions, so it has neither.)
local ON_CLICK = [[
  if not down then return end
  local text = self:GetAttribute("cc-text")
  if not text or button ~= "LeftButton" then
    self:SetAttribute("type", nil)
    return
  end
  if SecureCmdOptionParse("[channeling] hold; go") == "hold" then
    self:SetAttribute("type", nil)
    return
  end
  self:SetAttribute("type", "macro")
  self:SetAttribute("macrotext", text)
]]

local function inCombat() return InCombatLockdown and InCombatLockdown() end

-- Creates the secure button. Only possible out of combat.
function Smart.create()
  if Smart.button then return true end
  if inCombat() or not CreateFrame then return false end
  local ok, b = pcall(CreateFrame, "Button", NAME, UIParent, "SecureActionButtonTemplate,SecureHandlerStateTemplate")
  if not ok or not b then return false end
  local built, why = pcall(function()
    b:RegisterForClicks("AnyDown", "AnyUp")
    b:SetAttribute("useOnKeyDown", true)
    b:WrapScript(b, "OnClick", ON_CLICK)
  end)
  if not built then Smart.error = tostring(why) return false end
  Smart.button = b
  return true
end

-- built = { entries = { { key, label, text } }, sequence, macrotext } (Engine.smartSteps)
-- Out of combat only; returns true when the button now holds this sequence.
function Smart.load(built)
  local b = Smart.button
  if not b or inCombat() then return false end
  local text = built and built.macrotext
  local sig = text or ""
  if sig == Smart.signature then return true end
  local done = pcall(function()
    b:SetAttribute("cc-text", text)
  end)
  if not done then return false end
  Smart.signature, Smart.steps, Smart.sequence, Smart.combat = sig, built.entries or {}, built.sequence, built.combat
  return true
end

local function shortKey(key) return ns.API.shortKey(key) end

-- Where the key is right now: readable at any time, also in combat.
-- { ready, count, step, nextLabel, nextText, keys = { next } }
local keyCache, keysAt = {}, -100
function Smart.status()
  local b, steps = Smart.button, Smart.steps
  local now = GetTime and GetTime() or 0
  if now - keysAt > 2 or now < keysAt then
    keysAt, keyCache = now, {}
    for what, binding in pairs(BIND) do
      local found, key = pcall(GetBindingKey, binding)
      keyCache[what] = found and shortKey(key) or nil
    end
  end
  local keys = keyCache
  -- A key with only a fight spell (in a group with every buff and totem up there is
  -- nothing to do before the pull) is still ready: in a fight it casts that spell.
  local walks = steps ~= nil and #steps > 0 and Smart.sequence ~= nil
  local out = { ready = b ~= nil and (walks or Smart.combat ~= nil), count = steps and #steps or 0, keys = keys }
  if out.ready and Smart.combat and inCombat() then
    -- a key that walks the pull plan only out of a fight: in a fight it casts one spell
    out.nextLabel, out.nextText, out.nextWith = Smart.combat.label, Smart.combat.text, Smart.combat.with
  elseif out.ready and not walks then
    out.ready = false   -- out of a fight this key does nothing: the coach shows each spell's own key
  elseif out.ready then
    -- the game's own record of the sequence: the step its next press casts
    local fine, index = pcall(QueryCastSequence, Smart.sequence)
    if fine and type(index) == "number" and steps[index] then
      out.step = index
      out.nextLabel, out.nextText = steps[index].label, steps[index].text
    end
  end
  return out
end

-- "SHIFT-2" as a player says it: "Shift+2".
function Smart.pretty(key)
  return (key:gsub("(%u+)%-", function(m) return m:sub(1, 1) .. m:sub(2):lower() .. "+" end))
end
-- The key as the player says it, or nil when none is picked.
function Smart.key()
  local key = ns.API.plain(ns.API.try(GetBindingKey, BIND.next))
  return type(key) == "string" and Smart.pretty(key) or nil
end

-- What each key did before the smart key took it: { [key] = action, or false for nothing }. Kept
-- with the bindings it belongs to: set 1 is shared by the whole account, set 2 is this character's.
local ACCOUNT_SET = 1
local function taken()
  local db = GetCurrentBindingSet() == ACCOUNT_SET and ClassCoachDB or ClassCoachCharDB
  if type(db.smartKeyTook) ~= "table" then db.smartKeyTook = {} end
  return db.smartKeyTook
end
-- Every answer about keys goes through `plain`: they are table keys below, which a hidden value may not be.
local function actionOf(key) return ns.API.plain(ns.API.try(GetBindingAction, key)) end
local function smartKeys()
  local keys = {}
  for _, k in ipairs({ ns.API.try(GetBindingKey, BIND.next) }) do if ns.API.plain(k) then keys[#keys + 1] = k end end
  return keys
end
local function isSmart(action) return type(action) == "string" and action:find(NAME, 1, true) ~= nil end
-- What the key did before; nil when nobody wrote it down, as for every key taken before 1.0.
local BAR_KEYS = { "1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "-", "=" }
local function before(key)
  local did = taken()[key]
  -- a character's own set starts as a copy of the account's, with the smart key already in it
  if did == nil and type(ClassCoachDB.smartKeyTook) == "table" then did = ClassCoachDB.smartKeyTook[key] end
  if did ~= nil then return did end
  for i, k in ipairs(BAR_KEYS) do
    local button = "ACTIONBUTTON" .. i
    -- the game's own use of the key, and nearly always what was lost: only while no other key does it
    if k == key and ns.API.plain((ns.API.try(GetBindingKey, button))) == nil then return button end
  end
end
-- Without this a player who tried 1, 2 and 3 was left with two dead buttons on his bar. A key that
-- does something else by now was changed by the player: it stays his. Returns false when the key is
-- left without a use that nobody remembers: the player has to hear that.
local function giveBack(key)
  local known = true
  if isSmart(actionOf(key)) then
    local did = before(key)
    if did then SetBinding(key, did) else SetBinding(key) end
    known = did ~= nil
  end
  taken()[key] = nil
  return known
end

-- Without these keys the character cannot walk, the mouse cannot click, or the menu cannot open:
-- one wrong press on the setup page may not cost a beginner that.
local NEEDED = { MOVEFORWARD = true, MOVEBACKWARD = true, TURNLEFT = true, TURNRIGHT = true, STRAFELEFT = true, STRAFERIGHT = true,
  JUMP = true, TOGGLEGAMEMENU = true, CAMERAORSELECTORMOVE = true, TURNORACTION = true }
function Smart.mayTake(action) return not NEEDED[ns.API.plain(action) or ""] end

-- Puts the smart key on a key ("1", "SHIFT-2") and takes it off the one it had, or two keys
-- would go on casting. Returns true when the game took it: a word that is no key ("banana")
-- raises no error, so the binding is read back. Also returns the old keys that do nothing now.
function Smart.bind(key)
  if not Smart.button or inCombat() then return false end
  local dead = {}
  local ok, took = pcall(function()
    local old, action = smartKeys(), actionOf(key)
    if not Smart.mayTake(action) then return false end
    SetBindingClick(key, NAME, "LeftButton")
    local now = {}
    for _, k in ipairs(smartKeys()) do now[k] = true end
    if not now[key] then return false end
    if not isSmart(action) then taken()[key] = type(action) == "string" and action ~= "" and action end
    for _, k in ipairs(old) do if k ~= key and not giveBack(k) then dead[#dead + 1] = k end end
    SaveBindings(GetCurrentBindingSet())
    return true
  end)
  keysAt = -100   -- read the keys again
  return ok and took, dead
end

-- The smart key is switched off: its keys do again what they did before, and the button holds
-- nothing. Asked for at every look, not only at the switch: that can be flipped in a fight, and a
-- login finds the binding of the session before. Returns the keys that do again what they did, and
-- the ones that do nothing now.
function Smart.release()
  local freed, dead = {}, {}
  if inCombat() then return freed, dead end
  pcall(function()
    if Smart.button and Smart.signature then
      Smart.button:SetAttribute("cc-text", nil)
      Smart.signature, Smart.steps, Smart.sequence, Smart.combat = nil, nil, nil, nil
    end
    for _, k in ipairs(smartKeys()) do
      local list = giveBack(k) and freed or dead
      -- a key the game does not let go of is not told as freed, or it was said again at every look
      if not isSmart(actionOf(k)) then list[#list + 1] = k end
    end
    if #freed + #dead > 0 then SaveBindings(GetCurrentBindingSet()) end
  end)
  if #freed + #dead > 0 then keysAt = -100 end
  return freed, dead
end

-- For the chat: keys that lost their use, and where to give them one.
function Smart.deadKeys(dead)
  if #dead == 0 then return "" end
  local names = {}
  for i, k in ipairs(dead) do names[i] = Smart.pretty(k) end
  return (" %s %s nothing now, because it was not remembered what %s did before: pick a use in the game's Keybindings screen (Esc, Options)."):format(
    table.concat(names, " and "), #dead == 1 and "does" or "do", #dead == 1 and "it" or "they")
end

function Smart.describe()
  local lines = {}
  for i, st in ipairs(Smart.steps or {}) do
    local last = i == #Smart.steps
    lines[#lines + 1] = ("%d %s%s"):format(i, st.label, last and (Smart.combat and " (before the fight)" or " (then it starts over)") or "")
  end
  if Smart.combat then lines[#lines + 1] = "In a fight: " .. (Smart.combat.with and Smart.combat.with .. " and " or "") .. Smart.combat.label .. " when ready" end
  return lines
end
