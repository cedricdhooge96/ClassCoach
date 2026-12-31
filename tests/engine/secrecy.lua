-- Is the fake client as strict as the real one, and not stricter? Everything it answers in a fight in
-- a dungeon is compared with Blizzard's documentation (tests/fixtures/secrecy.lua, written by
-- tools/secrecy.lua). A test on a kinder client proves nothing: three features passed that could
-- never work in the game.
local T = ...
local M, ROOT = T.M, T.ROOT
local check = T.check
local flags = dofile(ROOT .. "/tests/fixtures/secrecy.lua").flags

M.player({ class = "SHAMAN", className = "Shaman", level = 20, mana = 200, maxMana = 300, spells = { [403] = { name = "Lightning Bolt", cost = 15 } }, book = { 403 },
  pet = { family = "Wolf" } })
local boar = { name = "Boar", kind = "Beast", level = 20, hostile = true, guid = "Creature-1" }
M.P.combat, M.P.instance, M.P.target, M.P.plates, M.P.totems, M.P.race = true, true, boar, { nameplate1 = boar }, { true }, "Dwarf"
M.P.power, M.P.party, boar.casts = { [1] = 20 }, { { class = "PRIEST", role = "HEALER" } }, "cast"
M.P.cast, M.P.channel = { id = 403, from = M.now, ends = M.now + 2 }, { id = 403, from = M.now, ends = M.now + 2 }

-- What each flag means for the questions the coach asks (Blizzard_APIDocumentationGenerated,
-- SecretPredicatesDocumentation.lua): hidden for an enemy, not for you or your pet.
local ASKED = {
  { "UnitHealth", "hidden", "player" }, { "UnitHealth", "hidden", "target" }, { "UnitHealthMax", "readable", "player" }, { "UnitHealthPercent", "hidden", "player" },
  { "UnitPower", "hidden", "player", 0 }, { "UnitPowerPercent", "hidden", "player", 0 }, { "UnitPowerMax", "readable", "player", 0 },
  { "UnitPower", "hidden", "player", 1 }, { "UnitPowerMax", "readable", "player", 1 }, { "GetComboPoints", "hidden", "player", "target" },
  { "UnitThreatSituation", "nothing", "player", "target" }, { "UnitGroupRolesAssigned", "readable", "party1" }, { "UnitClass", "readable", "party1" },
  { "UnitCastingInfo", "hidden", "target" },
  { "GetManaRegen", "hidden" }, { "UnitAttackSpeed", "hidden", "player" }, { "GetTotemInfo", "hidden", 1 },
  { "UnitName", "hidden", "target" }, { "UnitGUID", "hidden", "target" }, { "UnitCreatureType", "hidden", "target" },
  { "UnitClass", "readable", "player" }, { "UnitRace", "readable", "player" }, { "UnitCreatureFamily", "readable", "pet" }, { "UnitIsUnit", "readable", "target", "nameplate1" },
  { "UnitCastingInfo", "readable", "player" }, { "UnitChannelInfo", "readable", "player" },
  { "C_UnitAuras.GetAuraDataByIndex", "an error", "player", 1, "HELPFUL" },   -- RequiresUnitAuraAccess
}
local function fn(name)
  local space, key = name:match("^(.-)%.(.+)$")
  if space then return _G[space] and _G[space][key] end
  return _G[name]
end
local function answer(name, ...)
  local r = { pcall(fn(name), ...) }
  if not r[1] then return "an error" end
  if r[2] == nil then return "nothing" end
  for i = 2, 12 do if issecretvalue(r[i]) then return "hidden" end end
  return "readable"
end
local asked = { ["C_Spell.GetSpellCooldown"] = true, ["C_Spell.GetSpellLossOfControlCooldownInfo"] = true }
for _, a in ipairs(ASKED) do
  asked[a[1]] = true
  local got = answer(a[1], a[3], a[4], a[5])
  check(("%s(%s): %s"):format(a[1], tostring(a[3]), a[2]), got == a[2], got)
end
check("that a target casts is told: the number of its cast bar", select(10, UnitCastingInfo("target")) == 9)
M.gcdUntil = M.now + 1
local cooldown = C_Spell.GetSpellCooldown(403)
check("a cooldown: its times hidden, isActive never", issecretvalue(cooldown.startTime) and issecretvalue(cooldown.duration) and cooldown.isActive == true)
M.P.locked = true
local lock = C_Spell.GetSpellLossOfControlCooldownInfo(403)
check("a lock on a spell: the same", issecretvalue(lock.startTime) and issecretvalue(lock.duration) and lock.isActive == true)

-- The other way round: nothing is hidden that the documentation leaves open
local source = io.open(ROOT .. "/ClassCoach/Core/API.lua"):read("*a"):match("local NEEDS = (%b{})")
local unlisted, noQuestion, tooStrict = {}, {}, {}
for name in source:gmatch('"([%w_%.]+)"') do
  if flags[name] == nil then unlisted[#unlisted + 1] = name
  elseif flags[name] and flags[name] ~= "" then
    if not asked[name] then noQuestion[#noQuestion + 1] = name .. " (" .. flags[name] .. ")" end
  elseif name:find("^Unit") or name:find("%.?Get%w+$") or name:find("%.?Is%w+$") or name:find("%.?Has%w+$") then
    for _, arg in ipairs({ "player", "target", 403, 1, 0 }) do
      if fn(name) and answer(name, arg) == "hidden" then tooStrict[#tooStrict + 1] = name .. "(" .. arg .. ")" end
    end
  end
end
check("every function the addon needs was looked up (else run tools/secrecy.lua)", #unlisted == 0, table.concat(unlisted, " "))
check("each one that can be hidden has a question above", #noQuestion == 0, table.concat(noQuestion, " "))
check("the fake client hides nothing the documentation leaves open", #tooStrict == 0, table.concat(tooStrict, " "))

-- Events
local got
local f = CreateFrame("Frame")
f:SetScript("OnEvent", function(_, _, ...) got = { ... } end)
for _, e in ipairs({ "UNIT_AURA", "UNIT_COMBAT", "UNIT_SPELLCAST_SUCCEEDED", "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_SENT" }) do f:RegisterEvent(e); asked[e] = true end
M.fire("UNIT_AURA", "player", {})
check("UNIT_AURA says nothing in a fight", issecretvalue(got[1]) and issecretvalue(got[2]))
M.fire("UNIT_COMBAT", "target", "RESIST", "", 12, 32)
check("UNIT_COMBAT hides the amount only", got[2] == "RESIST" and issecretvalue(got[4]) and got[5] == 32)
M.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 403)
check("your own casts are told", got[3] == 403)
M.fire("UNIT_SPELLCAST_SENT", "player", "", "guid", 403)
check("...also at the moment you press them", got[4] == 403)
local eventsWithout = {}
for name, flag in pairs(flags) do if flag and flag ~= "" and not asked[name] then eventsWithout[#eventsWithout + 1] = name .. " (" .. flag .. ")" end end
check("no other event or function of the addon can be hidden", #eventsWithout == 0, table.concat(eventsWithout, " "))
