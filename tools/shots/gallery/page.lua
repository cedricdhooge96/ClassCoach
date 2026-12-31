-- One page of the window, as one of nine classes: PAGE and CLASS are filled in by gallery.sh.
CCNS.C.journey = nil; CCNS.C.refreshNow()
CCNS.Panel.frame:Hide(); CCNS.Journey.frame:Hide()
if "PAGE" == "Action bars" then SetActionBarToggles(true, true, true, true, false); SlashCmdList.CLASSCOACH("bar reset") end
CCNS.Window.show("PAGE")
