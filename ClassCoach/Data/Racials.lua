-- The racial abilities you press, by the bar they belong on. A profile puts
-- "racial:fight" (or react, prep) in its bar layout; the bar gets the first one
-- of that list your spellbook has, so the right one for your race shows up and
-- other races keep the profile's next candidate. No race check is needed: a
-- racial is in your spellbook only when it is yours.
--
-- WoW Forever's own racials, from Icy Veins' Forever database
-- (db.icy-veins.com/wow-forever/spells/racial/, read 30 November 2026). Forever
-- has nine races: Human, Dwarf, Night Elf, Gnome, Skyborne, Orc, Undead,
-- Tauren and Troll. Passive racials (Touch of the Grave, Wind Blessed, The
-- Human Spirit, Plainsrunning, ...) need no button and are left out, and so is
-- Perception (Human: stealth detection only).
local _, ns = ...

-- Cooldowns of the fight racials, in seconds (for counting them in a fight).
ns.RacialCooldowns = { ["Berserking"] = 180, ["Blood Fury"] = 120, ["Eureka!"] = 120, ["Elune's Light"] = 180 }

ns.Racials = {
  -- a damage cooldown: press it with your other cooldowns, on tough fights
  fight = {
    "Berserking",        -- Troll: 10% faster casts and attacks for 15 s (3 min)
    "Blood Fury",        -- Orc: 10% more attack power and spell power for 15 s (2 min)
    "Eureka!",           -- Gnome: 10% more damage, 10% cheaper, for 8 s (2 min); one version per power type, all named this
    "Elune's Light",     -- Night Elf: 10% more critical strike chance for 15 s (3 min)
  },
  -- an emergency or an escape
  react = {
    "Will of the Forsaken", -- Undead: breaks charm, fear and sleep (2 min)
    "Will to Survive",   -- Human: breaks stuns (3 min)
    "Escape Artist",     -- Gnome: breaks slows and roots (2 min)
    "Stoneform",         -- Dwarf: removes bleeds, poisons and diseases, 10% less physical damage for 8 s (3 min)
    "Shatter Curse",     -- Orc: removes curses and banes, 5% less magic damage for 8 s (3 min)
    "War Stomp",         -- Tauren: stuns up to 5 enemies near you for 2 s (30 s)
    "Shadowmeld",        -- Night Elf: hide while standing still
  },
  -- between fights: rest and travel
  prep = {
    "Rapid Regeneration", -- Troll: half your health back over 6 s, out of a fight (3 min)
    "Cannibalize",       -- Undead: health and mana back from a corpse (2 min)
    "Read Leyline",      -- Skyborne: 50% faster health and mana regen for 15 s near a leyline (2 min)
    "Skysight",          -- Skyborne: faster movement from an elemental convergence (2 min)
    "Walk on Air",       -- Skyborne: glide down for 10 s (30 s)
    "Find Treasure",     -- Dwarf: treasure on the minimap
  },
}
