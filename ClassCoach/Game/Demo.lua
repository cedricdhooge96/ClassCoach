local _, ns = ...
local C, API, Engine, say, safely = ns.C, ns.API, ns.Engine, ns.say, ns.safely

-- /coach demo: plays the coach's states with your own spells, out of combat,
-- so you can see and place it without fighting. It stops by itself when a
-- fight starts.
local function demoViews(real)
  local s, spells = C.lastState, C.profile.spells
  local plan = s and Engine.plan(C.profile, s, 6) or {}
  -- A new character has one attack, not three: each spell once, and a view without what it shows is left out.
  local step, wait, seen = {}, nil, {}
  for _, st in ipairs(plan) do
    if st.filler then wait = wait or st
    elseif #step < 3 and not seen[st.label] then seen[st.label] = true; step[#step + 1] = st end
  end
  local a, b, c = step[1] or wait, step[2], step[3]
  if not a then return {} end
  wait = wait or { key = "attack", label = "Attack", icon = "Interface\\Icons\\INV_Sword_04", filler = true, melee = true, why = "Auto attack costs no mana." }
  local function list(...)
    local out = {}
    for i = 1, select("#", ...) do
      local v = select(i, ...)
      if v then out[#out + 1] = v end
    end
    return out
  end
  local function with(st, extra)
    local out = {}
    for k, v in pairs(st) do out[k] = v end
    for k, v in pairs(extra) do out[k] = v end
    return out
  end
  -- only what stays on the enemy has seconds left
  local function lasts(st) return st and spells[st.key] and (spells[st.key].debuff or spells[st.key].mark) ~= nil end
  local function did(st, left, missed) return st and { label = st.label, icon = st.icon, left = lasts(st) and left or nil, missed = missed } end
  local function ticking(st, left, whole)
    return lasts(st) and { label = st.label, icon = st.icon, left = left, duration = whole, start = GetTime() + left - whole }
  end
  local over = lasts(b) and b or lasts(a) and a or lasts(c) and c
  local last = c or b or a
  local function view(fields)
    fields.usesMana, fields.drawMana, fields.manaExact = real.usesMana, false, true
    return fields
  end
  local drink = { text = "Mana 35%", hint = "Drink before the next pull.", icon = "Interface\\Icons\\INV_Drink_07", badge = "35" }
  return list(
    real.usesMana and { "Before a fight: what to fix first", view({ chain = list(a, b, c), planning = true, manaPct = 35, manaLevel = "medium",
      missing = { drink }, status = drink.hint, statusKind = "warn" }) },
    { "An enemy targeted: how to pull", view({ chain = list(with(a, { why = a.why or "Pull with this." }), b, c), manaPct = 100, manaLevel = "high" }) },
    b and { "In the fight: next step", view({ inCombat = true, chain = list(b, c, wait), done = list(did(a, 22)), manaPct = 86, manaLevel = "high" }) },
    { "The steady part of a fight", view({ inCombat = true, chain = list(wait, a ~= wait and with(b or a, { inSeconds = 6 })), done = list(did(a, 14), did(b, 6), did(c, 9)),
      dots = list(ticking(a, 14, 24), ticking(b, 6, 12), ticking(c, 9, 15)),
      manaPct = 62, manaLevel = "high" }) },
    over and { "A spell ran out: the ring pulses", view({ inCombat = true, chain = { with(over, { why = over.label .. " ran out: cast it again." }), wait },
      done = list(over ~= a and did(a, 8), did(over, 0), over ~= c and did(c, 3)), manaPct = 48, manaLevel = "medium" }) },
    last ~= wait and { "A spell was resisted", view({ inCombat = true, chain = { with(last, { retry = true, why = last.label .. " was resisted. Cast it again." }), wait },
      done = list(last ~= a and did(a, 5), last ~= b and did(b, 12), did(last, nil, "miss")), manaPct = 40, manaLevel = "medium" }) },
    real.usesMana and { "Low mana: the advice changes", view({ inCombat = true, chain = { wait }, done = list(did(a, 9), did(b, 4)), manaPct = 14, manaLevel = "low",
      status = "Mana is low: stop casting and finish with " .. wait.label .. ".", statusKind = "warn" }) })
end

-- The demo is over. Returns the page of the settings window it was started from, if any.
local function finish()
  local back = C.demo.back
  C.demo = nil
  ns.Panel.setDemo(nil)
  return back
end

function C.toggleDemo()
  if C.demo then
    local back = finish()
    if back then ns.Window.show(back) else say("Demo stopped.") end
    return false
  end
  if API.inCombat() then say("The demo only plays out of combat.") return false end
  -- The window would lie over what it wants to show: it steps aside, and the coach gets a button that brings it back.
  local back = ns.Window.isOpen() and ns.Window.current or nil
  if back then ns.Window.close() else say("Demo: the coach plays its states with your own spells. Type /coach demo again to stop.") end
  C.demo = { step = 0, untilTime = 0, back = back }
  ns.Panel.setDemo({ label = back and "Done, back to settings" or "Stop the demo", click = C.toggleDemo })
  return true
end

-- One refresh of the demo. Leaves the bar highlight and the click buttons alone: nothing in it is real.
function C.playDemo(now, real)
  local demo = C.demo
  if real.inCombat then
    finish()
    ns.Panel.render(real)
    return
  end
  if now >= demo.untilTime then
    demo.views = demo.views or demoViews(real)
    if #demo.views == 0 then
      finish()
      say("Demo: no spells to show yet.")
      ns.Panel.render(real)
      return
    end
    demo.step = demo.step % #demo.views + 1
    demo.untilTime = now + 3.5
    ns.Panel.flash({ demo.views[demo.step][1] .. "." }, 3.9, ("Demo %d of %d"):format(demo.step, #demo.views))
  end
  ns.BarGlow.hide()
  safely("click to cast", ns.Click.update, ns.Panel.frame, {}, ClassCoachDB)
  ns.Panel.render(demo.views[demo.step][2])
end
