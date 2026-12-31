-- Put before every gallery scene: a player alone, and nothing of the game in the way of what the picture is about.
CCNS.API.inGroup = function() return false end
for _, name in ipairs({ "ChatFrame1", "GeneralDockManager", "PartyFrame", "CompactPartyFrame", "CompactRaidFrameManager", "PlayerFrame", "ChatFrame1EditBox", "BuffFrame", "ObjectiveTrackerFrame", "QuickJoinToastButton", "ChatFrameChannelButton", "ChatFrameMenuButton", "ChatFrame1Tab", "ChatFrame2Tab",
  "MultiBar5", "MultiBar6", "MultiBar7" }) do
  if _G[name] then pcall(_G[name].Hide, _G[name]) end
end
CCNS.Journey.place()
