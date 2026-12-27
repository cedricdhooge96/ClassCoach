-- The pieces several class files need, so that their copies cannot drift apart. A change
-- here reaches every profile that uses the piece: tests/compare.sh shows which. Rotations,
-- bars and texts about one class do not belong here.
local _, ns = ...

local Kit = {}
ns.Kit = Kit

-- For tips: how often you cast a spell in the fight that just ended.
function Kit.count(fight, key) return fight.castCount[key] or 0 end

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
          or "Mana low: finish it in melee."
      end },
  }
end

-- Checklist entry, for the journey list: get a wand.
function Kit.wandTip(hint)
  return { tip = true, slot = 18, needs = "Shoot", minLevel = 5, label = "No wand", icon = "Interface\\Icons\\INV_Wand_01",
    hint = hint or "Get a wand (Lesser Magic Wand, level 5): your free damage while leveling." }
end

-- The CC Wand macro. The "!" keeps the wand firing when the key is pressed again.
--   first  function(s) returning a macro line to run before it, or nil; optional
function Kit.wandMacro(about, first)
  return { name = "CC Wand", about = about or "Starts your wand; pressing it again won't stop it.",
    body = function(s)
      if not s:known("Shoot") then return nil end
      local shoot, line = s.spells["Shoot"].name, first and first(s)
      return "#showtooltip " .. shoot .. "\n" .. (line and line .. "\n" or "") .. "/cast !" .. shoot
    end }
end
