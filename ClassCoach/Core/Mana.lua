-- Works out roughly how much mana you have when the game won't say.
--
-- The mana BAR on the panel is always true: the game draws it for us. But the
-- addon may not read the number, so to plan (what to cast, when to drink) it
-- keeps its own count, the ledger below.
-- Pure Lua with no game calls, so it can be tested outside the game.
local _, ns = ...

local Mana = {}
ns.Mana = Mana

-- probes: list of { cost = number, affordable = boolean }
-- Returns floor (you have at least this much) and ceiling (less than this), or nil.
function Mana.bracket(probes)
  local floor, ceiling = 0, nil
  for _, p in ipairs(probes or {}) do
    if p.cost and p.cost > 0 then
      if p.affordable then
        if p.cost > floor then floor = p.cost end
      elseif not ceiling or p.cost < ceiling then
        ceiling = p.cost
      end
    end
  end
  return floor, ceiling
end

-- The ledger: ClassCoach's own running count of your mana, for a client that
-- hides it (Forever hides it in combat, and on some clients out of combat too).
--   spent      what each of your casts cost (exact: the game says what a spell costs)
--   given      what Life Tap and the like give back
--   regen      mana comes back once five seconds have passed since you last spent
--              any (the "five-second rule"); faster while you drink
--   bracket    which spells the game says you can still afford fences it in
-- L = { mana, known, max, at, lastSpend }. After a login nobody knows how much you have: the
-- count then starts at nothing, as the least you can have, and is only `known` once there is
-- something to go on: a reading, a spell you cannot pay for, or a rest or drink that fills any bar.
-- (It used to start at full, and said "Ready to pull" to somebody with a quarter of his mana.)
local FSR = 5
Mana.FALLBACK_REGEN = 0.006    -- share of your maximum per second, when the game won't say
local DRINK_SECONDS = 20       -- water for your level fills you up in about this long

function Mana.ledger() return { mana = 0, known = false } end

-- An exact reading: the count starts again from it.
function Mana.set(L, now, mana, max)
  if max then L.max = max end
  L.mana, L.known, L.at = mana, true, now
end

-- A level-up fills your mana, and the new maximum may not be told yet: more than anybody can have,
-- which the next tick brings down to it. (Not math.huge: that cannot be saved at a logout.)
function Mana.fill(L, now) L.mana, L.known, L.at = 1e6, true, now end
-- Back from the dead: some mana, and nobody knows how much.
function Mana.forget(L, now) L.mana, L.known, L.at = 0, false, now end

-- One of your casts. cost and given are mana points.
function Mana.spend(L, now, cost, given)
  if (cost or 0) > 0 then L.lastSpend = now end
  L.mana = math.max(0, L.mana - (cost or 0)) + (given or 0)
  if L.max and L.mana > L.max then L.mana = L.max end
end

-- A channel that gives `amount` over `seconds` (Evocation). Counted all at once at its start, the
-- game still said that dear spells cannot be paid, the fence pulled the count down again, and at the
-- end of the channel the ring sent a Mage with full mana to his wand.
function Mana.pour(L, now, amount, seconds) L.pour = { rate = amount / seconds, from = now, ends = now + seconds } end

-- Brings the count up to `now`. rates = { idle = per second outside the rule, casting = per
-- second inside it, drink = per second from drinking (true: the amount is unknown), channelling }.
function Mana.tick(L, now, rates)
  rates = rates or {}
  local from = L.at or now
  L.at = now
  if not L.max or L.max <= 0 then return end
  local dt = math.min(now - from, 900)
  if dt <= 0 then return end
  local idle = rates.idle or L.max * Mana.FALLBACK_REGEN
  local casting = rates.casting or 0
  local quietFrom = (L.lastSpend or -math.huge) + FSR   -- when the rule stops holding regen back
  local inside = math.max(0, math.min(now, quietFrom) - from)
  local gain = inside * casting + (dt - inside) * idle
  if rates.drink then gain = gain + dt * (type(rates.drink) == "number" and rates.drink or L.max / DRINK_SECONDS) end
  local pour = L.pour
  if pour then
    -- The channel is gone before its time: you moved or were stopped. Half a second before is its normal
    -- end, and in its first half second the game may not call it a channel yet.
    local on = rates.channelling or now < pour.from + 0.5
    local cut = not on and now < pour.ends - 0.5
    if not cut then gain = gain + math.max(0, math.min(now, pour.ends) - math.max(from, pour.from)) * pour.rate end
    if not on or now >= pour.ends then L.pour = nil end
  end
  L.mana = math.min(L.max, L.mana + gain)
  if L.mana == L.max then L.known = true end
end

-- The game hides how much mana you have, but not that it changed. Mana that comes back by itself is told again and again, and
-- when that stops while nothing holds it back, the bar is full. Without this the count only knew what it could add up itself:
-- a free cast, a shield or a totem that gave mana, and it asked a Shaman with a full bar to drink at "53%".
-- Only on a client that was seen telling it at all: one that never does would be "full" all the time.
local SEEN, SILENCE = 2, 5
function Mana.changed(L, now)
  L.toldAt = now
  if now - (L.lastSpend or -math.huge) > 1 then L.told = (L.told or 0) + 1 end   -- your own cast is a change too, and proves nothing
end
function Mana.quiet(L, now)
  if not L.max or (L.told or 0) < SEEN or L.mana >= L.max then return end
  if now - L.toldAt >= SILENCE and now - (L.lastSpend or -math.huge) >= FSR + SILENCE then Mana.set(L, now, L.max) end
end

-- Keeps the count between what you can and cannot afford (see Mana.bracket).
function Mana.fence(L, floor, ceiling)
  if ceiling and (L.mana >= ceiling or not L.known) then L.mana, L.known = ceiling - 1, true end
  if floor and L.mana < floor then L.mana = floor end
end

-- The count as a percentage of your maximum, or nil while it is unknown.
function Mana.pct(L)
  if L.known and L.max and L.max > 0 then return math.max(0, math.min(100, L.mana / L.max * 100)) end
end

-- "high", "medium" or "low". The level only rises again once you are `pad` percent clear of
-- the line, so it doesn't flicker. In a fight the count is a guess that goes up between casts:
-- a wide line there keeps a dropped spell from coming back at once, and still lets Life Tap, a
-- mana gem or a long wand phase count. (Holding the lowest level of the fight instead made the
-- coach ask for Life Tap to the end, also at full mana.)
Mana.PAD, Mana.FIGHT_PAD = 4, 15
function Mana.level(pct, thresholds, previous, pad)
  if not pct then return previous or "high" end
  pad = pad or Mana.PAD
  local was = previous or "high"
  if pct < (thresholds.low or 25) + (was == "low" and pad or 0) then return "low" end
  if pct < (thresholds.medium or 55) + (was ~= "high" and pad or 0) then return "medium" end
  return "high"
end
