-- The journey list of a level 25 Frost Mage with ten lines, and the tooltip of "+N more": what a player sent a screenshot of.
local ns = CCNS
local I = "Interface\\Icons\\"
do
  ns.C.driver:SetScript("OnUpdate", nil)
  ns.Panel.frame:Hide()
  ClassCoachCharDB.journeyPos = { "TOPLEFT", "BOTTOMLEFT", 560, 720 }; ns.Journey.place()
  ns.Journey.render({ title = "Level 25", xp = { pct = 64, restedPct = 13 }, shown = 5, away = {}, lines = {
    { kind = "where", text = "Quest in: Duskwood or Ashenvale", why = "Quest in two zones: one runs out of quests. Run each dungeon once, for its quests.", icon = I .. "INV_Misc_Map_01" },
    { kind = "do", text = "Out of water", hint = "Cast Conjure Water: it makes them for free.", icon = I .. "INV_Misc_Shell_01", key = "a" },
    { kind = "do", text = "Wand made for level 17: you are 25", icon = I .. "INV_Sword_04", hint = "x" },
    { kind = "do", text = "Alchemy 150 of 150: train the next rank", icon = I .. "Trade_Alchemy", hint = "x" },
    { kind = "info", text = "Counterspell", icon = I .. "Spell_Frost_IceShock", hint = "x" },
    { kind = "do", text = "No food buff", hint = "x" }, { kind = "info", text = "At level 26: Cone of Cold", icon = I .. "Spell_Frost_Glacier" }, { kind = "do", text = "No healing potion", icon = I .. "INV_Potion_51" },
    { kind = "info", text = "In a rest area" }, { kind = "info", text = "Herbalism 63: pick Peacebloom, Silverleaf and Earthroot in your starting zone", icon = I .. "Trade_Herbalism" }, { kind = "info", text = "First Aid 60: make Heavy Linen Bandage", icon = I .. "Spell_Holy_SealOfSacrifice" } } })
  ns.Journey.frame.more:GetScript("OnEnter")(ns.Journey.frame.more)
end
