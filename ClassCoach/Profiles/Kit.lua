-- The pieces several class files need, so that their copies cannot drift apart. A change
-- here reaches every profile that uses the piece: tests/compare.sh shows which. Rotations,
-- bars and texts about one class do not belong here.
local _, ns = ...

local Kit = {}
ns.Kit = Kit

-- For tips: how often you cast a spell in the fight that just ended.
function Kit.count(fight, key) return fight.castCount[key] or 0 end

-- For tips: had your mana gone low (the profile's line, in %) before your last cast? Until then the ring itself
-- asks for spells, and a dear one can end far under that line: no reason to blame the player.
function Kit.wentLow(fight, line)
  local dearest = 0
  for _, c in ipairs(fight.casts or {}) do dearest = math.max(dearest, c.mana / math.max(1, c.count)) end
  return (fight.endPct or 100) + 100 * dearest / (fight.manaMax or math.huge) < line
end

-- A fight worth your big cooldowns and totems: an elite, or a group.
function Kit.tough(s) return s.inGroup or (s.target and s.target.elite) end

-- What does the free damage, for a sentence ("then wand", "then melee").
function Kit.wandOrMelee(s) return s.hasWand and "wand" or "melee" end

-- The spells of one spec: `base` (shared by the class) and what this spec adds. Always a
-- copy, because RegisterProfile writes into the table it gets.
function Kit.spells(base, extra)
  local out = {}
  for _, list in ipairs({ base, extra or {} }) do
    for key, spell in pairs(list) do
      out[key] = {}
      for field, value in pairs(spell) do out[key][field] = value end
    end
  end
  return out
end

-- One list out of several, for lists that specs share. An entry with a spell or a word of its own may stand
-- between the lists. A new table each time: RegisterProfile adds the racials to the one it gets.
function Kit.join(...)
  local out = {}
  for _, part in ipairs({ ... }) do
    if part.spell or part.label then out[#out + 1] = part
    else for _, entry in ipairs(part) do out[#out + 1] = entry end end
  end
  return out
end

-- Your points in a talent. While the game does not show your talents it counts as not taken: only for
-- a talent that changes a number or a wording.
function Kit.rank(s, talent) return s:talent(talent) or 0 end

-- Do you have this talent? The talents can be unreadable for a while after a login: then by the level at
-- which the build of the profile takes it.
function Kit.took(s, talent, level)
  local points = s:talent(talent)
  if points == nil then return s.level >= level end
  return points > 0
end

-- What a macro calls a spell: the game's own name for it, in the player's language.
function Kit.name(s, key) return s.spells[key].name end

-- The line at low mana of a caster who fights alone.
function Kit.lowMana(s) return ("Mana low: finish it with your %s, then drink."):format(s.hasWand and "wand" or "weapon") end

-- The filler of a class that can carry a wand: the wand; without one `spell`; then swings.
--   wandWhy  why the wand is right for this spec
--   more     function(s) returning a sentence to add to the line about `spell`; optional
function Kit.wandFiller(spell, wandWhy, more)
  return {
    { spell = "Shoot", when = function(s) return s.hasWand end, why = wandWhy },
    { spell = spell, mana = "medium", when = function(s) return not s.hasWand end,
      why = function(s) return ("No wand yet: %s while you have mana."):format(spell) .. (more and more(s) or "") end },
    { label = "Melee", why = function(s)
        if s.hasWand then return "Hit it with your weapon." end
        return s.level >= 5 and "Mana low and no wand: melee it down. Buy a Lesser Magic Wand."
          or "Mana low: finish it with your weapon."
      end },
  }
end

-- Checklist entry, for the journey list: get a wand. From 12 on: until then the milestone below asks for it.
function Kit.wandTip(hint)
  return { tip = true, slot = 18, needs = "Shoot", minLevel = 12, label = "No wand", icon = "Interface\\Icons\\INV_Wand_01",
    hint = hint or "Your free damage. From an enchanter or the auction house: Greater Magic Wand from level 13." }
end

-- The same as a milestone. The names are the ones to look for in the auction house.
function Kit.wandMilestone()
  return { level = 1, text = "Get a wand", icon = "Interface\\Icons\\INV_Wand_01", done = function(s) return s.hasWand end,
    hint = "Free damage. From an enchanter or the auction house: Novice's Practice Wand at level 1, Lesser Magic Wand at 5, Greater Magic Wand at 13." }
end

-- The CC Wand macro. The "!" keeps the wand firing when the key is pressed again.
--   first  function(s) returning a macro line to run before it, or nil; optional
function Kit.wandMacro(about, first)
  return { name = "CC Wand", about = about or "Starts your wand.",
    why = "On the plain button a second press stops the wand.",
    body = function(s)
      if not s:known("Shoot") then return nil end
      local shoot, line = s.spells["Shoot"].name, first and first(s)
      return "#showtooltip " .. shoot .. "\n" .. (line and line .. "\n" or "") .. "/cast !" .. shoot
    end }
end

-- A text that differs by side of the war: the game says which one you are (API.faction), so nobody reads the other's cities.
function Kit.side(alliance, horde) return function(s) return s.faction == "Horde" and horde or alliance end end
