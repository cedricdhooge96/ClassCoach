-- The journey list as a level 25 Mage sees it, with one line open.
local ns = CCNS
local I = "Interface\\Icons\\"
ns.C.driver:SetScript("OnUpdate", nil)
Enum.StatusBarInterpolation = nil   -- the bar would slide, and the picture is taken on the way
ns.Journey.opened = "Your wand is old"
ns.Journey.render({ title = "Level 25", level = 25, xp = { pct = 64, restedPct = 13 }, away = {}, goals = {}, lines = {
  { kind = "where", text = "Quest in: Duskwood or Ashenvale", why = "Quest in two zones: one runs out of quests. Run each dungeon once, for its quests." },
  { kind = "do", text = "Out of water", hint = "Cast Conjure Water: it makes them for free.", icon = I .. "INV_Drink_07", key = "a", spell = "Conjure Water" },
  { kind = "do", text = "Your wand is old", hint = "It was made for level 17. Look in the auction house, or ask an enchanter.", icon = I .. "INV_Wand_04", key = "b" },
  { kind = "do", text = "Alchemy: train the next rank", icon = I .. "Trade_Alchemy", hint = "x", key = "c" },
  { kind = "info", text = "At level 26: Cone of Cold", short = "Cone of Cold", level = 26, icon = I .. "Spell_Frost_Glacier", hint = "x" },
  { kind = "do", text = "No food buff", hint = "x", icon = I .. "INV_Misc_Food_15" }, { kind = "do", text = "No healing potion", icon = I .. "INV_Potion_51" },
  { kind = "info", text = "Herbalism 63", icon = I .. "Trade_Herbalism" }, { kind = "info", text = "First Aid 60", icon = I .. "Spell_Holy_SealOfSacrifice" } } })

