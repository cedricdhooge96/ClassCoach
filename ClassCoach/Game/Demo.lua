local _, ns = ...
local C, API, Engine, say, safely = ns.C, ns.API, ns.Engine, ns.say, ns.safely

-- /coach demo: plays the coach's states with your own spells, out of combat,
-- so you can see and place it without fighting. It stops by itself when a
-- fight starts.
local function demoViews(real)
  local s = C.lastState
  local plan = s and Engine.plan(C.profile, s, 6) or {}
  local step, wait = {}, nil
  for _, st in ipairs(plan) do
    if st.filler then wait = wait or st elseif #step < 3 then step[#step + 1] = st end
  end
  local a = step[1] or wait
  if not a then return {} end
  local b, c = step[2] or a, step[3] or step[2] or a
  wait = wait or { key = "attack", label = "Attack", icon = "Interface\\Icons\\INV_Sword_04", filler = true, melee = true, why = "Auto attack costs no mana." }
  local function with(st, extra)
    local out = {}
    for k, v in pairs(st) do out[k] = v end
    for k, v in pairs(extra or {}) do out[k] = v end
    return out
  end
  local function did(st, left, missed) return { label = st.label, icon = st.icon, left = left, missed = missed } end
  -- a spell ticking on the enemy, for the icons above the ring
  local function ticking(st, left, lasts) return { label = st.label, icon = st.icon, left = left, duration = lasts, start = GetTime() + left - lasts } end
  local base = { usesMana = real.usesMana, drawMana = false, manaExact = true }
  local function view(fields)
    local v = {}
    for k, v0 in pairs(base) do v[k] = v0 end
    for k, v0 in pairs(fields) do v[k] = v0 end
    return v
  end
  local drink = { text = "Mana 35%", hint = "Drink before the next pull.", icon = "Interface\\Icons\\INV_Drink_07", badge = "35" }
  return {
    { "Before a fight: what to fix first", view({ chain = { a, b, c }, planning = true, manaPct = 35, manaLevel = "medium",
      missing = { drink }, status = drink.hint, statusKind = "warn" }) },
    { "An enemy targeted: how to pull", view({ chain = { with(a, { why = a.why or "Pull with this." }), b, c }, manaPct = 100, manaLevel = "high" }) },
    { "In the fight: next step", view({ inCombat = true, chain = { b, c, wait }, done = { did(a, 22) }, manaPct = 86, manaLevel = "high" }) },
    { "The steady part of a fight", view({ inCombat = true, chain = { wait, with(b, { inSeconds = 6 }) }, done = { did(a, 14), did(b, 6), did(c, 9) },
      dots = { ticking(a, 14, 24), ticking(b, 6, 12), ticking(c, 9, 15) },
      manaPct = 62, manaLevel = "high" }) },
    { "A spell ran out: the ring pulses", view({ inCombat = true, chain = { with(b, { why = b.label .. " ran out: cast it again." }), wait },
      done = { did(a, 8), did(b, 0), did(c, 3) }, manaPct = 48, manaLevel = "medium" }) },
    { "A spell was resisted", view({ inCombat = true, chain = { with(c, { retry = true, why = c.label .. " was resisted. Cast it again." }), wait },
      done = { did(a, 5), did(b, 12), did(c, nil, "miss") }, manaPct = 40, manaLevel = "medium" }) },
    { "Low mana: the advice changes", view({ inCombat = true, chain = { wait }, done = { did(b, 9), did(c, 4) }, manaPct = 14, manaLevel = "low",
      status = "Mana is low: stop casting and finish with " .. wait.label .. ".", statusKind = "warn" }) },
  }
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
    ns.Panel.flash({ ("Demo %d of %d: %s"):format(demo.step, #demo.views, demo.views[demo.step][1]) }, 3.9)
  end
  ns.BarGlow.hide()
  safely("click to cast", ns.Click.update, ns.Panel.frame, {}, ClassCoachDB)
  ns.Panel.render(demo.views[demo.step][2])
end
