-- In a fight, from the demo, with the Warlock's own spells.
CCNS.C.refreshNow()
CCNS.C.toggleDemo()
for _ = 1, 3 do CCNS.C.demo.untilTime = 0; CCNS.C.playDemo(GetTime(), CCNS.C.lastView) end
CCNS.C.driver:SetScript("OnUpdate", nil)
CCNS.Panel.setDemo(nil); CCNS.Panel.msgUntil = nil
CCNS.Panel.render(CCNS.C.demo.views[3][2])
CCNS.Journey.frame:Hide()
