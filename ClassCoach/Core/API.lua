-- Everything that talks to the game client lives here.
--
-- ClassCoach is written for World of Warcraft: Forever and nothing else
-- (patch 1.60.x, interface 160xx; the game calls this version "Camelot").
-- Every call below is one the Forever client has. There are no fallbacks for
-- Classic Era, Season of Discovery, the Classic expansions or retail, and on
-- any of those the addon switches itself off (see API.forever).
--
-- WoW Forever hides many values from addons during combat ("secret values").
-- Comparing or doing maths on a secret raises an error, so every read goes
-- through pcall and is checked with issecretvalue before use. A failed read
-- means "unknown" (nil), never "false".
local _, ns = ...

local API = {}
ns.API = API

-- Is this the Forever client? The game's own project id decides when it has
-- one; otherwise the interface number does (16001 = 1.60.1; Classic Era is
-- 115xx, the Classic expansions 2xxxx and up, retail 12xxxx).
local function isForever()
  if type(issecretvalue) ~= "function" then return false end
  if WOW_PROJECT_ID ~= nil and WOW_PROJECT_CAMELOT ~= nil then return WOW_PROJECT_ID == WOW_PROJECT_CAMELOT end
  local ok, _, _, _, interface = pcall(GetBuildInfo)
  return ok and type(interface) == "number" and interface >= 16000 and interface < 20000
end
API.forever = isForever()
API.NOT_FOREVER = "ClassCoach is made for World of Warcraft: Forever only. It does nothing on this version of the game."

-- Forever's function groups. A group the client lacks reads as empty, so a
-- call into it means "unknown" instead of an error.
local function group(name)
  local t = _G[name]
  return type(t) == "table" and t or {}
end
local C_Spell, C_SpellBook, C_Item, C_Container = group("C_Spell"), group("C_SpellBook"), group("C_Item"), group("C_Container")
local C_ActionBar, C_UnitAuras, C_Secrets = group("C_ActionBar"), group("C_UnitAuras"), group("C_Secrets")
local C_ClassTalents, C_Traits, C_CVar = group("C_ClassTalents"), group("C_Traits"), group("C_CVar")
local C_PetInfo, C_SpellActivationOverlay, C_GameRules = group("C_PetInfo"), group("C_SpellActivationOverlay"), group("C_GameRules")
local C_MajorFactions, C_AddOns, C_DeathInfo = group("C_MajorFactions"), group("C_AddOns"), group("C_DeathInfo")
local C_SpecializationInfo, C_CurveUtil, C_PlayerInfo = group("C_SpecializationInfo"), group("C_CurveUtil"), group("C_PlayerInfo")
local C_MerchantFrame, C_InputInterfaceStyle, C_Map, C_TaxiMap = group("C_MerchantFrame"), group("C_InputInterfaceStyle"), group("C_Map"), group("C_TaxiMap")

local issecret = issecretvalue or function() return true end   -- never on Forever; elsewhere the addon is off

-- A value we may safely compare, or nil when it is secret.
local function plain(v)
  if issecret(v) then return nil end
  return v
end
API.plain = plain

-- A count the game gave us, made safe to loop over: a whole number between
-- 0 and `most`. A hidden value, text, a negative, "not a number" or an absurdly
-- large value all become something a loop finishes at once.
local function upTo(n, most)
  n = plain(n)
  if type(n) ~= "number" or n ~= n or n < 0 then return 0 end
  if n > most then return most end
  return math.floor(n)
end
API.upTo = upTo

-- Calls a game function; returns nothing if it is missing or errors.
local function try(fn, ...)
  if type(fn) ~= "function" then return nil end
  local ok, a, b, c, d, e, f, g, h = pcall(fn, ...)
  if ok then return a, b, c, d, e, f, g, h end
  return nil
end
API.try = try

-- Reads one field of a table the game returned.
local function index(t, k) return t[k] end   -- one function for every read, not a new one each time
local function field(t, k)
  if type(t) ~= "table" then return nil end
  local ok, v = pcall(index, t, k)
  if ok then return plain(v) end
  return nil
end

API.log = function() end   -- replaced by ClassCoach.lua once saved variables exist

---------------------------------------------------------------------------
-- Player basics
---------------------------------------------------------------------------

function API.classToken()
  local _, token = try(UnitClass, "player")
  return plain(token)
end

-- A realm where death is final. nil when the game won't say.
function API.hardcore() return plain(try(C_GameRules.IsHardcoreActive)) end
function API.level() return plain(try(UnitLevel, "player")) or 1 end

function API.usesMana()
  local kind = plain(try(UnitPowerType, "player"))
  if kind ~= nil and kind ~= 0 then
    -- Only a Druid in a form has mana under its rage or energy. Asked for its maximum, a client may name one for a Warrior too.
    if API.classToken() ~= "DRUID" then return false end
    local max = plain(try(UnitPowerMax, "player", 0))
    return max ~= nil and max > 0
  end
  return true
end

-- The resources a class fights with, by the game's own numbers.
local POWER = { [1] = "rage", [3] = "energy" }

-- Rage or energy: how much you have, the most you can have (both nil when hidden), and which of
-- the two. A Druid's changes with his form, so it is what the game says now, else `usual`.
function API.power(usual)
  local kind = plain(try(UnitPowerType, "player"))
  if not POWER[kind] then
    kind = nil
    for number, name in pairs(POWER) do if name == usual then kind = number end end
    if not kind then return nil end
  end
  local cur, max = plain(try(UnitPower, "player", kind)), plain(try(UnitPowerMax, "player", kind))
  return type(cur) == "number" and cur or nil, type(max) == "number" and max > 0 and max or nil, POWER[kind]
end

-- Combo points on your target, or nil while the game hides them. Not UnitPower: that one keeps the
-- points of the last target after a switch.
function API.comboPoints()
  local n = plain(try(GetComboPoints, "player", "target"))
  return type(n) == "number" and n or nil
end

-- Exact mana when the game lets us read it (usually only out of combat).
function API.mana()
  local cur = plain(try(UnitPower, "player", 0))
  local max = plain(try(UnitPowerMax, "player", 0))
  if type(max) ~= "number" or max <= 0 then return nil end
  return type(cur) == "number" and cur or nil, max
end

-- Exact mana percent, when this client lets addons read it. In combat the
-- game usually hides it; then this returns nil.
function API.manaPct()
  local curve = CurveConstants and CurveConstants.ScaleTo100
  if not UnitPowerPercent or not curve then return nil end
  local v = plain(try(UnitPowerPercent, "player", 0, false, curve))
  if type(v) ~= "number" then return nil end
  return v
end

-- Mana per second coming back: outside the five-second rule and inside it
-- (while casting). nil for a number the game hides or that makes no sense. Not GetPowerRegen: for
-- a Druid in a form that is his energy or his rage.
function API.manaRegen()
  local idle, casting = try(GetManaRegen)
  idle, casting = plain(idle), plain(casting)
  local function sane(v) return type(v) == "number" and v == v and v >= 0 and v < 10000 and v or nil end
  return sane(idle), sane(casting)
end

-- Draws your real mana on a status bar. The addon may not read the hidden
-- number in combat, but the game accepts it for drawing: the bar is always
-- true. Returns false if the game refuses.
function API.drawMana(bar, label)
  local drawn = pcall(function()
    bar:SetMinMaxValues(0, UnitPowerMax("player", 0))
    bar:SetValue(UnitPower("player", 0))
  end)
  if not drawn then return false end
  if label then
    local curve = CurveConstants and CurveConstants.ScaleTo100
    local written = false
    if UnitPowerPercent and curve then
      written = pcall(function()
        label:SetFormattedText("%.0f%%", UnitPowerPercent("player", 0, false, curve))
      end)
    end
    if not written then label:SetText("") end
  end
  return true
end

-- In combat, or the game has locked protected things (bars, macros, secure
-- buttons). Either one counts: the two can differ for a moment at the start
-- and end of a fight, and with a pet fighting, and touching protected things
-- in that moment is what makes the game block an addon.
function API.inCombat()
  return API.locked() or plain(try(UnitAffectingCombat, "player")) == true
end

-- Only the lock on protected things: it goes on and off with the events that start and end a fight.
function API.locked() return plain(try(InCombatLockdown)) == true end

-- Every Forever function ClassCoach calls. /coach check lists the ones this
-- client does not have, so a change in a Forever patch shows up by name.
local NEEDS = {
  "issecretvalue", "C_Texture.GetAtlasInfo", "GetTime", "time", "GetBuildInfo", "PlaySound", "GetProfessions", "GetProfessionInfo", "InCombatLockdown", "IsInGroup", "IsInInstance", "IsInRaid", "IsResting", "GetXPExhaustion", "GetTotemInfo",
  "GetInventoryItemID", "GetInventoryItemDurability", "GetInventoryItemBroken", "GetInventoryItemLink", "CanMerchantRepair", "GetActionInfo", "GetActionBarToggles", "PlaceAction", "PickupAction",
  "PickupMacro", "ClearCursor", "CreateMacro", "EditMacro", "GetMacroBody", "GetMacroIndexByName", "GetMacroInfo", "GetNumMacros",
  "GetBindingKey", "GetBindingAction", "SetBinding", "SaveBindings", "GetCurrentBindingSet", "RegisterStateDriver",
  "UnitAffectingCombat", "UnitAttackSpeed", "UnitCanAttack", "UnitCastingInfo", "UnitChannelInfo", "UnitClass", "UnitClassification", "UnitCreatureFamily", "UnitCreatureType", "UnitExists", "UnitFactionGroup",
  "UnitGUID", "UnitHealth", "UnitHealthMax", "UnitHealthPercent", "C_CurveUtil.CreateCurve", "UnitIsTapDenied", "UnitPlayerControlled", "C_PlayerInfo.GetContentDifficultyCreatureForPlayer", "UnitIsDead", "UnitIsDeadOrGhost", "UnitIsFeignDeath", "UnitIsGhost", "C_DeathInfo.GetSelfResurrectOptions", "UnitOnTaxi", "UnitIsPlayer", "UnitIsUnit", "UnitLevel", "UnitName", "UnitPower", "UnitPowerMax",
  "UnitRace", "C_UI.Reload", "C_AddOns.GetAddOnMetadata", "C_AddOns.IsAddOnLoaded", "C_CVar.GetCVar", "C_GameRules.IsHardcoreActive", "GetCursorPosition",
  "UnitPowerPercent", "UnitPowerType", "UnitXP", "UnitXPMax", "GetManaRegen", "GetComboPoints", "IsStealthed", "GetNumShapeshiftForms", "GetShapeshiftFormInfo",
  "UnitThreatSituation", "UnitGroupRolesAssigned", "UnitIsConnected", "UnitIsVisible", "C_PetInfo.GetPetHappiness", "C_SpellActivationOverlay.IsSpellOverlayed",
  "C_ActionBar.GetActionBarPage", "C_ActionBar.HasOverrideActionBar", "C_ActionBar.HasVehicleActionBar",
  "C_ActionBar.HasTempShapeshiftActionBar", "C_ActionBar.HasBonusActionBar", "C_ActionBar.GetBonusBarIndex", "C_ActionBar.GetBonusBarOffset", "C_ActionBar.GetActionText", "C_ActionBar.GetActionTexture",
  "C_ClassTalents.GetActiveConfigID", "C_ClassTalents.HasUnspentTalentPoints",
  "C_ClassTalents.CommitConfig", "C_ClassTalents.GetLastSelectedSavedConfigID", "C_Traits.PurchaseRank", "C_Traits.CanPurchaseRank",
  "C_Traits.ConfigHasStagedChanges", "C_Traits.RollbackConfig",
  "C_Container.GetContainerItemInfo", "C_Container.GetContainerNumFreeSlots", "C_Container.GetContainerNumSlots",
  "C_Item.GetDetailedItemLevelInfo", "C_Item.GetItemCount", "C_Item.GetItemInfo", "C_Item.GetItemInfoInstant", "C_Item.GetItemSpell", "C_Item.GetWeaponEnchantInfo",
  "C_Item.PickupItem", "C_Secrets.ShouldAurasBeSecret", "C_Secrets.HasSecretRestrictions", "C_Secrets.GetPowerTypeSecrecy",
  "C_Secrets.GetSpellAuraSecrecy", "C_Secrets.GetSpellCastSecrecy", "C_Secrets.GetSpellCooldownSecrecy",
  "C_Spell.GetSpellCooldown", "C_Spell.GetSpellLossOfControlCooldownInfo", "C_Spell.GetSpellDescription", "C_Spell.GetSpellInfo", "C_Spell.GetSpellName", "C_Spell.GetSpellPowerCost",
  "C_Spell.GetSpellTexture", "C_Spell.IsAutoRepeatSpell", "C_Spell.IsCurrentSpell", "C_Spell.IsSpellInRange", "C_Spell.IsSpellUsable", "C_Spell.PickupSpell",
  "C_SpellBook.GetNumSpellBookSkillLines", "C_SpellBook.GetSpellBookItemInfo", "C_SpellBook.GetSpellBookItemTexture",
  "C_SpellBook.GetSpellBookSkillLineInfo", "C_SpellBook.IsSpellKnown", "C_SwingTimer.IsTargetWithinSwingRange", "C_Timer.After", "C_Timer.NewTicker", "debugprofilestop",
  "Settings.RegisterVerticalLayoutCategory", "Settings.RegisterAddOnCategory", "CreateSettingsButtonInitializer",
  "C_Traits.GetConfigInfo", "C_Traits.GetDefinitionInfo", "C_Traits.GetEntryInfo", "C_Traits.GetNodeInfo",
  "C_Traits.GetTreeCurrencyInfo", "C_Traits.GetTreeNodes", "C_Traits.GetConfigIDByTreeID", "C_MajorFactions.GetCurrentRenownLevel", "GetAchievementInfo",
  "C_UnitAuras.GetAuraDataByIndex", "PlayerUtil.GetCurrentSpecID", "C_SpecializationInfo.GetActiveSpecGroup", "GetNumSpecGroups",
  "GetCursorInfo", "IsMouseButtonDown", "GetModifiedClick", "GetLocale", "GetMoney", "GetBindLocation", "C_InputInterfaceStyle.GetCurrentStyle",
  "C_MerchantFrame.IsSellAllJunkEnabled", "C_MerchantFrame.GetNumJunkItems", "C_Map.GetBestMapForUnit", "C_TaxiMap.ShouldMapShowTaxiNodes", "C_TaxiMap.GetTaxiNodesForMap",
}
function API.missing()
  local out = {}
  for _, name in ipairs(NEEDS) do
    local space, fn = name:match("^(.-)%.(.+)$")
    local found
    if space then found = type(_G[space]) == "table" and _G[space][fn] else found = _G[name] end
    if type(found) ~= "function" then out[#out + 1] = name end
  end
  return out
end

-- Also a ghost. Not a Hunter who plays dead: whether the client calls him dead too, nobody confirmed.
function API.dead()
  if plain(try(UnitIsFeignDeath, "player")) == true then return false end
  return plain(try(UnitIsDeadOrGhost, "player"))
end
-- What brings you back on the spot (a Soulstone, Reincarnation), as the game's own window names it; nil: nothing, or unknown.
function API.selfRes()
  for _, option in ipairs(plain(try(C_DeathInfo.GetSelfResurrectOptions)) or {}) do
    if plain(option.canUse) == true then return plain(option.name) end
  end
end
function API.ghost() return plain(try(UnitIsGhost, "player")) end
function API.flying() return plain(try(UnitOnTaxi, "player")) end       -- on a flight path

function API.inGroup() return plain(try(IsInGroup)) == true end
-- "none" outside, "party" in a dungeon, "raid", "pvp", "arena"; nil when the game does not say.
function API.place()
  local _, kind = try(IsInInstance)
  return plain(kind)
end

-- Your pet: { out, dead, happy = 1 unhappy, 2 content, 3 happy }; a part the game will not say is
-- nil. Not hidden in a fight, so a pet that dies there is seen.
function API.pet()
  local pet = { out = plain(try(UnitExists, "pet")) }
  if pet.out then
    pet.dead = plain(try(UnitIsDead, "pet"))
    pet.happy = plain((try(C_PetInfo.GetPetHappiness)))
  end
  return pet
end
-- Is a living pet at your side? true / false / nil (unknown)
function API.hasPet()
  local pet = API.pet()
  if pet.out and pet.dead then return false end
  return pet.out
end

-- Health in percent when readable (usually only out of combat).
function API.healthPct()
  local cur, max = plain(try(UnitHealth, "player")), plain(try(UnitHealthMax, "player"))
  if type(cur) ~= "number" or type(max) ~= "number" or max <= 0 then return nil end
  return cur / max * 100
end

-- Shows `frame` only while your health is under `below` (0 to 1). The game hides the number, out of a fight too, but it
-- takes it for drawing: nobody here learns whether the frame can be seen, so nothing may depend on it. false: it was refused.
local hurtCurves = {}
function API.drawHurt(frame, below)
  return (pcall(function()
    local curve = hurtCurves[below]
    if not curve then
      curve = C_CurveUtil.CreateCurve()
      curve:SetType(Enum.LuaCurveType.Linear)   -- not Step: which side of a point it belongs to, nobody wrote down
      for _, p in ipairs({ { 0, 1 }, { below - 0.001, 1 }, { below, 0 }, { 1, 0 } }) do curve:AddPoint(p[1], p[2]) end
      hurtCurves[below] = curve
    end
    frame:SetAlpha(UnitHealthPercent("player", true, curve))
  end))
end

-- The kinds of enemy by the game's own number (client table CreatureType, build 1.60.1.71619). The name comes in the
-- client's language: a German Paladin was never told to use Exorcism on an "Untoter".
local KINDS = { "Beast", "Dragonkin", "Demon", "Elemental", "Giant", "Undead", "Humanoid", "Critter", "Mechanical", "Not specified", "Totem" }

function API.target()
  local t = { exists = plain(try(UnitExists, "target")) == true }
  if not t.exists then return t end
  local can = plain(try(UnitCanAttack, "player", "target"))
  t.hostile, t.friend = can == true, can == false
  t.you, t.player = plain(try(UnitIsUnit, "target", "player")) == true, plain(try(UnitIsPlayer, "target")) == true
  t.dead = plain(try(UnitIsDead, "target")) == true
  t.fighting = plain(try(UnitAffectingCombat, "target"))   -- somebody has it in a fight; nil when unknown
  t.name = plain(try(UnitName, "target"))
  -- Somebody outside your group hit it first: no experience, no loot, no quest for you. The game only turns its name grey.
  t.tapped = plain(try(UnitPlayerControlled, "target")) == false and plain(try(UnitIsTapDenied, "target")) == true
  t.level = plain(try(UnitLevel, "target"))
  -- 0 is RelativeContentDifficulty.Trivial, which the game's target frame paints grey: the coach never contradicts that colour.
  t.grey = t.hostile and plain(try(C_PlayerInfo.GetContentDifficultyCreatureForPlayer, "target")) == 0
  local class = plain(try(UnitClassification, "target"))
  t.elite = class == "elite" or class == "rareelite" or class == "worldboss"
  local kind, id = try(UnitCreatureType, "target")
  t.kind = KINDS[plain(id) or 0] or plain(kind)   -- nil when hidden
  return t
end

-- Is your target casting? Only that: which spell, and whether it can be stopped, is hidden. The
-- number of its cast bar is not.
function API.targetCasting()
  local function casts(fn, barAt)
    local r = { pcall(fn, "target") }   -- not `try`: the number comes after the eighth answer
    if not r[1] then return nil end
    if plain(r[barAt + 1]) ~= nil then return true end
    if issecret(r[2]) then return nil end
    return r[2] ~= nil
  end
  local cast, channel = casts(UnitCastingInfo, 10), casts(UnitChannelInfo, 11)
  if cast or channel then return true end
  if cast == false and channel == false then return false end
end

-- Does your target attack you? true / false, nil when it has nothing against you yet, or unknown.
function API.tanking()
  local threat = plain(try(UnitThreatSituation, "player", "target"))
  if type(threat) == "number" then return threat >= 2 end
end

local ROLE = { TANK = "tank", HEALER = "heal", DAMAGER = "damage" }
-- The role you have in your group ("tank", "heal", "damage"), or nil: many groups choose none.
function API.role() return ROLE[plain(try(UnitGroupRolesAssigned, "player"))] end
-- Somebody of your side: { class = "PRIEST", role = "tank" / "heal" / "damage" or nil, level,
-- isPlayer, you }, or nil for a creature, or one who is away or dead. Never a name.
-- look: also his buffs, as has = { [spell name] = "you" / "other" }: who gave it. Only where the game
-- shows buffs (API.aurasReadable), so not in a fight. In doubt it is yours: then nothing is asked.
function API.person(unit, look)
  if plain(try(UnitIsPlayer, unit)) ~= true or plain(try(UnitIsConnected, unit)) == false or plain(try(UnitIsDead, unit)) == true
    or plain(try(UnitIsVisible, unit)) == false then return nil end
  local _, class = try(UnitClass, unit)
  local who = { class = plain(class), role = ROLE[plain(try(UnitGroupRolesAssigned, unit))], level = plain(try(UnitLevel, unit)),
    you = plain(try(UnitIsUnit, unit, "player")) == true, isPlayer = true, has = look and {} or nil }
  for name, buff in pairs(look and API.buffs(unit) or {}) do who.has[name] = buff.mine == false and "other" or "you" end
  return who
end
-- Which classes the others in your group are and whether one of them is a living tank; the game tells both
-- in a fight too: { classes = { WARRIOR = true }, tank = true / false / nil, whole = nobody is missing, top = the highest level }. In a
-- raid only your own part of it can be read.
function API.groupKinds()
  local out = { classes = {} }
  -- in a group and nobody there: the game has not loaded them yet
  if plain(try(IsInRaid)) == false and plain(try(UnitExists, "party1")) == true then out.whole, out.tank = true, false end
  for i = 1, 4 do
    local unit = "party" .. i
    if plain(try(UnitExists, unit)) == true then
      local _, class = try(UnitClass, unit)
      class = plain(class)
      if type(class) == "string" then out.classes[class] = true else out.whole = false end
      out.top = math.max(out.top or 0, plain(try(UnitLevel, unit)) or 0)
      local role = ROLE[plain(try(UnitGroupRolesAssigned, unit)) or ""]
      if role == "tank" then out.tank = out.tank or plain(try(UnitIsDeadOrGhost, unit)) ~= true elseif not role and not out.tank then out.tank = nil end
    end
  end
  return out
end
-- The people in your group (in a raid: in your part of it), each with their `unit`.
function API.party()
  local list, look = {}, API.aurasReadable(false)
  for i = 1, 4 do
    local who = API.person("party" .. i, look)
    if who then who.unit = "party" .. i; list[#list + 1] = who end
  end
  return list
end

-- Who of your group a cast went to, by the name the game gives with it: "you", a key as API.targetKey makes it, or nil
-- for nobody here, a hidden name, or two people with the same one. Callers may keep the answer, never the name.
function API.unitNamed(name)
  name = plain(name)
  if type(name) ~= "string" or name == "" then return nil end
  local found
  for i = 0, 4 do
    local unit = i == 0 and "player" or "party" .. i
    local own, realm = try(UnitName, unit)
    own, realm = plain(own), plain(realm)
    if own and (own == name or realm and own .. "-" .. realm == name) then
      local guid = plain(try(UnitGUID, unit))
      if found or i > 0 and type(guid) ~= "string" then return nil end
      found = i == 0 and "you" or "g:" .. guid
    end
  end
  return found
end

-- Seconds between your main-hand swings as the game says now (haste included, so
-- a haste buff makes it read faster), and the main-hand item's id. nil when unknown.
function API.weaponSpeed()
  local speed = plain(try(UnitAttackSpeed, "player"))
  if type(speed) ~= "number" or speed <= 0 then return nil end
  return speed, plain(try(GetInventoryItemID, "player", 16))
end

-- A key that tells enemies apart, so damage-over-time timers stay with the
-- right one. Three ways, best first; `mode` says which one worked:
--   "guid"      the game gave us the enemy's id
--   "nameplate" we matched your target to one of the visible nameplates
--   "count"     neither is readable: every target change counts as a new enemy
-- The nameplates are known from the game's own event, so no field of a frame of the game is
-- needed (the field read before 1.0 did not exist in this client, and this never worked).
local plateGen, targetSeq = {}, 0
-- Enemies with a nameplate on screen that are in a fight with you. In a group: with anybody, since
-- the tank holds them. Alone only the ones that have something against you, or a stranger's fight
-- nearby would count.
function API.enemiesFighting()
  local n, group = 0, API.inGroup()
  for token in pairs(plateGen) do
    if plain(try(UnitExists, token)) and plain(try(UnitCanAttack, "player", token)) == true and plain(try(UnitIsDead, token)) ~= true then
      local fighting = group and plain(try(UnitAffectingCombat, token)) == true
      if fighting or plain(try(UnitThreatSituation, "player", token)) ~= nil then n = n + 1 end
    end
  end
  return n
end
function API.targetChanged() targetSeq = targetSeq + 1 end
function API.plateAdded(token)
  token = plain(token)
  if type(token) == "string" then plateGen[token] = (plateGen[token] or 0) + 1 end
end
-- The keys an enemy with a nameplate can have here, once he is surely dead; else nil. Both, because which one he was
-- given depends on what the game told when you targeted him.
function API.deadPlate(token)
  token = plain(token)
  if type(token) ~= "string" or plain(try(UnitExists, token)) ~= true or plain(try(UnitIsDead, token)) ~= true then return nil end
  local guid = plain(try(UnitGUID, token))
  return "np:" .. token .. ":" .. (plateGen[token] or 0), type(guid) == "string" and "g:" .. guid or nil
end
function API.eachPlate(see) for token in pairs(plateGen) do see(token) end end
function API.targetKey()
  local guid = plain(try(UnitGUID, "target"))
  if type(guid) == "string" then return "g:" .. guid, "guid" end
  for token, seen in pairs(plateGen) do
    if plain(try(UnitIsUnit, "target", token)) == true then return "np:" .. token .. ":" .. seen, "nameplate" end
  end
  return "t:" .. targetSeq, "count"
end

-- A Warlock's demons by the game's own number (client table CreatureFamily, build 1.60.1.71619): the name comes in the client's language.
local DEMONS = { [15] = "Felhunter", [16] = "Voidwalker", [17] = "Succubus", [23] = "Imp", [302] = "Incubus" }
-- Your pet's kind ("Imp", "Voidwalker", ...) when the game tells us. A Hunter's pet: in the client's language.
function API.petFamily()
  local family, id = try(UnitCreatureFamily, "pet")
  family = DEMONS[plain(id) or 0] or plain(family)
  if type(family) ~= "string" or family == "" then return nil end
  return family
end

-- The text can be empty just after the login and is not English for everybody. Then these count: the only two spells of the
-- profiles whose ranks do not last equally long (client tables SpellMisc and SpellDuration, build 1.60.1.71619).
-- For every other spell, and for the ranks left out here, the profile's one number is right.
local RANK_LASTS = { [172] = 12, [6222] = 15,   -- Corruption
  [772] = 9, [6546] = 12, [6548] = 18, [11572] = 21, [11573] = 21, [11574] = 21 }   -- Rend
-- How long a spell's damage over time lasts: its text first ("... over 18 sec"), because a talent changes it there. nil: go by the profile.
function API.dotDuration(id)
  local text = plain(try(C_Spell.GetSpellDescription, id))
  local seconds = type(text) == "string" and tonumber(text:match("over (%d+) sec"))
  if seconds and seconds >= 3 and seconds <= 120 then return seconds end
  return RANK_LASTS[id]
end

-- Mana per second a drink gives, from its buff's text ("Restores 151 mana over 18 sec"). nil when the text says no such thing.
function API.drinkRate(id)
  local text = plain(try(C_Spell.GetSpellDescription, id))
  if type(text) ~= "string" then return nil end
  local mana, seconds = text:match("([%d,]+) mana over (%d+) sec")
  mana, seconds = tonumber(mana and (mana:gsub(",", ""))), tonumber(seconds)
  return mana and seconds and seconds > 0 and mana / seconds or nil
end

-- Mana a potion gives at once, from its text ("Restores 140 to 180 mana"): the least of it, since
-- too much in the count costs you a spell you cannot pay for. nil for a spell that says no such thing.
function API.manaGift(id)
  local text = plain(try(C_Spell.GetSpellDescription, id))
  local least = type(text) == "string" and text:match("[Rr]estores ([%d,]+) to [%d,]+ mana")
  return least and tonumber((least:gsub(",", ""))) or nil
end

---------------------------------------------------------------------------
-- Macros (the game only lets addons create or change them out of combat)
---------------------------------------------------------------------------

-- Makes a macro of your character, or gives the one you have another text. Whether that text may go
-- is not asked here: C.saveMacro does. Returns "created", "updated", "full", "combat" or nil on failure.
function API.saveMacro(name, body)
  if API.inCombat() then return "combat" end
  local index = plain(try(GetMacroIndexByName, name)) or 0
  if index > 0 then
    return plain(try(EditMacro, index, name, nil, body)) and "updated" or nil
  end
  if API.macroRoom() == 0 then return "full" end
  return plain(try(CreateMacro, name, "INV_MISC_QUESTIONMARK", body, true)) and "created" or nil
end

-- How many macros of its own this character has; nil when the game won't say.
function API.ownMacros()
  local _, own = try(GetNumMacros)
  own = plain(own)
  return type(own) == "number" and own or nil
end

-- How many it can still get; as many as you like when the game won't say.
function API.macroRoom()
  local own, most = API.ownMacros(), field(Constants and Constants.MacroConsts, "MAX_CHARACTER_MACROS")
  return own and most and math.max(0, most - own) or math.huge
end

function API.macroExists(name)
  return (plain(try(GetMacroIndexByName, name)) or 0) > 0
end

-- ClassCoach's version, from its .toc.
function API.addonVersion()
  local v = plain(try(C_AddOns.GetAddOnMetadata, "ClassCoach", "Version"))
  return type(v) == "string" and v or "?"
end

-- The text of a macro, yours or the coach's, or nil.
function API.macroBody(name)
  local index = plain(try(GetMacroIndexByName, name)) or 0
  if index <= 0 then return nil end
  local body = plain(try(GetMacroBody, index))
  return type(body) == "string" and body or nil
end

---------------------------------------------------------------------------
-- Spells
---------------------------------------------------------------------------

local function isKnownId(id)
  return plain(try(C_SpellBook.IsSpellKnown, id)) == true
end

-- Can you ride? nil when the game won't say. The client has two spells called Apprentice Riding.
function API.riding()
  local unknown
  for _, id in ipairs({ 33388, 33389 }) do
    local known = plain(try(C_SpellBook.IsSpellKnown, id))
    if known == true then return true end
    if known == nil then unknown = true end
  end
  if not unknown then return false end
end

-- The faster mount. Named apart from API.riding: at 60 it is the largest thing left to buy.
function API.fastRiding() return plain(try(C_SpellBook.IsSpellKnown, 33391)) end

-- Do the map and the enemies show where your quests are? The "Classic" look of the options leaves it off.
function API.questMarkers()
  local on = plain(try(C_CVar.GetCVar, "questPOI"))
  if on == "0" then return false elseif on == "1" then return true end
end

function API.spellName(id)
  local name = plain(try(C_Spell.GetSpellName, id))
  return type(name) == "string" and name or nil
end

-- Has the client this piece of its own art? A patch can take one away, and SetAtlas then shows nothing.
local art = {}
function API.hasArt(name)
  if art[name] == nil then art[name] = type(try(C_Texture.GetAtlasInfo, name)) == "table" end
  return art[name]
end

function API.texture(id)
  if not id then return nil end
  return plain(try(C_Spell.GetSpellTexture, id))
end

-- The icon the game itself shows for a spell. Its own id can carry different
-- art from what you see in game, so the picture on your action bar button comes
-- first, then the one in your spellbook, and only then the id's own.
API.barIcons, API.bookIcons = {}, {}
local function picture(v)
  v = plain(v)
  if (type(v) == "number" and v == v and v > 0) or (type(v) == "string" and v ~= "") then return v end
end
function API.iconFor(name, id)
  return (name and (API.barIcons[name] or API.bookIcons[name])) or API.texture(id)
end

-- What a spell costs: its mana, then its rage or energy and which of the two. nil for none.
function API.cost(id)
  local costs = try(C_Spell.GetSpellPowerCost, id)
  if type(costs) ~= "table" then return nil end
  local mana, power, name
  pcall(function()
    for _, c in ipairs(costs) do
      local kind, cost = field(c, "type"), field(c, "cost")
      if type(cost) == "number" and cost > 0 then
        if kind == 0 then mana = mana or cost
        elseif POWER[kind] then power, name = cost, POWER[kind] end
      end
    end
  end)
  return mana, power, name
end

-- Every spell in the spellbook by (localized) name: { id, ids = {all ranks} }.
function API.scanSpellbook()
  local byName, icons = {}, {}
  API.bookIcons = icons
  local function add(id, name, icon)
    id, name = plain(id), plain(name)
    if not id or not name then return end
    icons[name] = picture(icon) or icons[name]
    local entry = byName[name]
    if not entry then entry = { ids = {} }; byName[name] = entry end
    entry.ids[#entry.ids + 1] = id
    entry.id = id
  end
  pcall(function()
    local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or 0
    for line = 1, upTo(C_SpellBook.GetNumSpellBookSkillLines(), 40) do
      local info = C_SpellBook.GetSpellBookSkillLineInfo(line)
      local first = upTo(field(info, "itemIndexOffset"), 5000)
      local count = upTo(field(info, "numSpellBookItems"), 1000)
      for i = first + 1, first + count do
        local item = C_SpellBook.GetSpellBookItemInfo(i, bank)
        local id = field(item, "spellID")
        if id and not field(item, "isPassive") and isKnownId(id) then
          add(id, field(item, "name") or API.spellName(id),
            field(item, "iconID") or try(C_SpellBook.GetSpellBookItemTexture, i, bank))
        end
      end
    end
  end)
  return byName
end

-- Resolves one profile spell to what this character actually knows.
-- spec = { ids = {rank ids, lowest first}, name = "English name" }
function API.resolveSpell(spec, book)
  local known = {}
  for _, id in ipairs(spec.ids or {}) do
    if isKnownId(id) then known[#known + 1] = id end
  end
  local display = (spec.ids and spec.ids[1] and API.spellName(spec.ids[1])) or spec.name
  if #known == 0 then
    -- Not found by id (new Forever spell, or ids changed): look it up by name.
    local entry = book[display] or book[spec.name]
    if entry then
      for _, id in ipairs(entry.ids) do known[#known + 1] = id end
      display = display or spec.name
    end
  end
  if #known == 0 then return nil end
  local id = known[#known]
  local mana, power, powerKind = API.cost(id)
  local near, far = API.fromTo(id)
  return {
    id = id,                     -- highest known rank
    lowest = known[1],           -- rank 1, cheap for interrupts
    name = API.spellName(id) or display or spec.name,
    cost = mana,
    power = power, powerKind = powerKind,   -- rage or energy, and which
    lowestCost = (API.cost(known[1])),
    icon = API.texture(id),
    cast = API.castTime(id),
    minRange = near, maxRange = far,   -- yards; nil for a spell that also works close by
  }
end

-- How long a spell takes to cast, in seconds; nil for an instant one or when the game won't say.
-- A channel has no cast time: the profile gives its length.
function API.castTime(id)
  local ms = field(try(C_Spell.GetSpellInfo, id), "castTime")
  return type(ms) == "number" and ms > 0 and ms <= 20000 and ms / 1000 or nil
end

-- Has a spell lost its cast time for now (Nightfall)? nil when the game won't say.
function API.instant(id)
  local ms = field(try(C_Spell.GetSpellInfo, id), "castTime")
  if type(ms) == "number" then return ms <= 0 end
end

-- From how many yards to how many a spell works, for one that does not work close by (a bow); else nil.
function API.fromTo(id)
  local info = try(C_Spell.GetSpellInfo, id)
  local near, far = field(info, "minRange"), field(info, "maxRange")
  if type(near) == "number" and type(far) == "number" and near > 0 and far > near then return near, far end
end

-- Is this auto-repeating spell (wand, auto shot) firing right now? true / false / nil
function API.repeating(id)
  local on = plain(try(C_Spell.IsAutoRepeatSpell, id))
  if type(on) ~= "boolean" then return nil end
  return on
end

-- Is this attack waiting for your next swing (Heroic Strike, Maul)? true / false / nil
function API.queued(id) return plain(try(C_Spell.IsCurrentSpell, id)) end

-- Does the game light up this spell's button (a proc)? true / false / nil
function API.lit(id) return plain(try(C_SpellActivationOverlay.IsSpellOverlayed, id)) end

-- usable: true/false/nil, short: true when "not enough mana" (or rage, or energy)
function API.usable(id)
  local usable, short = try(C_Spell.IsSpellUsable, id)
  return plain(usable), plain(short)
end

-- The game's "global cooldown" spell: its cooldown is the one every spell shares.
local GCD_SPELL = 61304

-- Whether the game reports the global cooldown at all (for /coach check).
function API.gcdReadable()
  return type(try(C_Spell.GetSpellCooldown, GCD_SPELL)) == "table"
end

-- What you are casting or channelling right now: { id, name, icon, channel, left = seconds }, or nil.
-- The game hides casts, but never your own.
function API.casting(now)
  local function read(fn, idAt)
    local r = { pcall(fn, "player") }   -- not `try`: the spell's id comes after the eighth answer
    local name, id, ends = plain(r[2]), plain(r[idAt + 1]), plain(r[6])
    if not (r[1] and type(name) == "string" and type(id) == "number") then return nil end
    return { id = id, name = name, icon = plain(r[4]), left = type(ends) == "number" and math.max(0, ends / 1000 - now) or nil }
  end
  local c = read(UnitChannelInfo, 8)
  if c then c.channel = true return c end
  return read(UnitCastingInfo, 9)
end

-- true when off cooldown (the global cooldown doesn't count), nil when unknown.
-- In a fight Forever hides a cooldown's times, and its isOnGCD flag is only to be
-- trusted inside a SPELL_UPDATE_COOLDOWN event (the game's own documentation). So a
-- spell that reads "active" while the global cooldown runs (every wand shot starts
-- one) cannot be told apart from a real cooldown: that is "unknown", never "not ready".
-- When you last cast anything (a wand shot too): the global cooldown follows it.
local lastCastAt = -100
function API.noteCast(now) lastCastAt = now end

-- The spells whose own cooldown runs, as the game last said. To be called in SPELL_UPDATE_COOLDOWN
-- only: Blizzard's documentation says isOnGCD means nothing outside it. The event may name no
-- spell, so all are read. isOnGCD nil (unknown) is not noted.
local ownCooldown = {}
function API.noteCooldowns(ids)
  for _, id in ipairs(ids) do
    local info = try(C_Spell.GetSpellCooldown, id)
    ownCooldown[id] = field(info, "isActive") == true and field(info, "isOnGCD") == false or nil
  end
end

function API.ready(id)
  local info = try(C_Spell.GetSpellCooldown, id)
  if type(info) == "table" then
    local active = field(info, "isActive")
    local duration = tonumber(field(info, "duration"))
    if active ~= nil then
      if not active then return true end
      if ownCooldown[id] then return false end
      if duration then return duration <= 1.5 end
      local gcd = try(C_Spell.GetSpellCooldown, GCD_SPELL)
      if type(gcd) == "table" then
        if field(gcd, "isActive") == true then return nil end
      elseif GetTime and GetTime() - lastCastAt <= 1.6 then
        -- this client does not know the global-cooldown spell: right after a cast, it is that
        return nil
      end
      return false
    end
    local start = field(info, "startTime")
    if start and duration then return start == 0 or duration <= 1.5 end
  end
  return nil
end

-- Has an enemy taken this spell from you for a moment (a silence, a stopped cast, a stun)? The lock the game draws on
-- its button, told in a fight too. true / false / nil
function API.lockedOut(id) return field(try(C_Spell.GetSpellLossOfControlCooldownInfo, id), "isActive") end

---------------------------------------------------------------------------
-- Buffs, weapon buffs, totems, items (reliable out of combat only)
---------------------------------------------------------------------------

-- What the game itself says about hiding things, for /coach check: 0 never, 1 always, 2 it depends
-- (its SecrecyLevel list), or nil. The same for every character on this client. Diagnostics only:
-- the coach goes by what each read returns, since a hidden value reads as unknown anyway.
function API.hidesValues() return plain(try(C_Secrets.HasSecretRestrictions)) end
function API.powerSecrecy(powerType) return plain(try(C_Secrets.GetPowerTypeSecrecy, powerType)) end
-- as a buff or debuff, its cast, its cooldown
function API.spellSecrecy(id)
  return plain(try(C_Secrets.GetSpellAuraSecrecy, id)), plain(try(C_Secrets.GetSpellCastSecrecy, id)), plain(try(C_Secrets.GetSpellCooldownSecrecy, id))
end

function API.aurasReadable(inCombat)
  if inCombat then return false end
  local secret = try(C_Secrets.ShouldAurasBeSecret)
  return plain(secret) ~= true
end

-- Is this buff yours? nil when the game hides who cast it. Without a caster it is not: he is out of
-- sight, and you never are.
local function castByYou(aura)
  local fine, source = pcall(index, aura, "sourceUnit")
  if not fine or issecret(source) then return nil end
  return source ~= nil and plain(try(UnitIsUnit, source, "player")) == true
end

-- The buffs on somebody, by name: { ends = when it runs out (math.huge: never), lasts = its whole
-- length or nil, id = its spell id, mine = API's castByYou }. The end times of your own are what the
-- coach goes on with in a fight, when buffs are hidden.
function API.buffs(unit)
  local buffs = {}
  pcall(function()
    for i = 1, 40 do
      local aura = C_UnitAuras.GetAuraDataByIndex(unit, i, "HELPFUL")
      if type(aura) ~= "table" then break end
      local name = field(aura, "name")
      if name then
        local ends, lasts = field(aura, "expirationTime"), field(aura, "duration")
        local timed = type(ends) == "number" and ends > 0
        buffs[name] = { ends = timed and ends or math.huge, lasts = timed and type(lasts) == "number" and lasts > 0 and lasts or nil,
          id = field(aura, "spellId"), mine = castByYou(aura) }
      end
    end
  end)
  return buffs
end

---------------------------------------------------------------------------
-- Stances, forms and stealth
---------------------------------------------------------------------------

function API.stealthed() return plain(try(IsStealthed)) end

-- The two other signs the client gives of a form: the bar that stands in the main bar's place, and
-- the resource you fight with. (The numbers are the client's own, SpellShapeshiftForm.)
local FORM_BAR = { battle = 1, defensive = 2, berserker = 3, cat = 1, bear = 3, stealth = 1 }
local FORM_POWER = { cat = 3, bear = 1 }
local BY_SIGN = { "battle", "defensive", "berserker", "cat", "bear" }   -- not stealth: a cat that prowls keeps the cat's bar

-- Your form or stance by the profile's name for it, "none", or nil when the game does not say.
--   nameOf  function(spell id) -> the form that spell brings, or nil
--   forms   the forms of this profile: { [name] = anything }
function API.form(nameOf, forms)
  local count = plain(try(GetNumShapeshiftForms))
  local sure = type(count) == "number"
  for i = 1, upTo(count, 10) do
    local _, active, _, id = try(GetShapeshiftFormInfo, i)
    if issecret(active) then sure = false
    elseif active then
      local name = plain(id) and nameOf(id)
      if name then return name end
    end
  end
  if sure then return "none" end
  local bar, power = plain(try(C_ActionBar.GetBonusBarOffset)), plain(try(UnitPowerType, "player"))
  for _, name in ipairs(BY_SIGN) do
    if forms[name] then
      if FORM_POWER[name] then if FORM_POWER[name] == power then return name end
      elseif FORM_BAR[name] == bar then return name end
    end
  end
end

-- Is your target within reach of your main-hand swing? true / false / nil (the
-- game can't say: no target, no weapon). Forever's own swing timer.
function API.inMeleeRange()
  if type(C_SwingTimer) ~= "table" then return nil end
  local hand = Enum and Enum.PlayerSwingType and Enum.PlayerSwingType.MainHand or 0
  local v = plain(try(C_SwingTimer.IsTargetWithinSwingRange, hand))
  if type(v) ~= "boolean" then return nil end
  return v
end

-- Does this spell reach your target? true / false / nil (the game can't say: no target, or a
-- spell without a range). Its documentation does not call the answer hidden.
function API.inRange(id)
  local v = plain(try(C_Spell.IsSpellInRange, id, "target"))
  if type(v) == "boolean" then return v end
end

-- Is a temporary buff on a weapon (a Shaman imbue, a poison, a stone, an oil)?
-- hand: 0 = main hand, 1 = off hand. true / false / nil (unknown, or no weapon in the off
-- hand: a shield cannot be missing one). Forever answers with a list, one entry per enchant
-- layer: { hasEnchant, enchantType (1 = the permanent enchant, which does not count), enchantID, timeLeft }.
-- The game's documentation does not call it hidden, also not in a fight.
-- Further answers, when there is one: the enchant's number and its seconds left.
function API.weaponBuff(hand)
  if hand == 1 then
    local item = plain(try(GetInventoryItemID, "player", 17))
    local _, _, _, _, _, class = try(C_Item.GetItemInfoInstant, item or 0)
    if plain(class) ~= 2 then return nil end   -- 2 = a weapon
  end
  local list = plain(try(C_Item.GetWeaponEnchantInfo, hand))
  if type(list) ~= "table" then return nil end
  local found, readable, id, left = false, true, nil, nil
  pcall(function()
    for i = 1, upTo(#list, 8) do
      local has, kind = field(list[i], "hasEnchant"), field(list[i], "enchantType")
      if has == nil then readable = false
      elseif has == true and kind ~= 1 then found, id, left = true, field(list[i], "enchantID"), field(list[i], "timeLeft") end
    end
  end)
  if found then return true, id, left end
  if not readable then return nil end
  return false
end

-- slot 1 fire, 2 earth, 3 water, 4 air
API.TOTEM_SLOT = { fire = 1, earth = 2, water = 3, air = 4 }
-- Does a totem of this element stand? true / false / nil. Second answer: its seconds left, when the game says.
function API.totemUp(element)
  local slot = API.TOTEM_SLOT[element]
  if not slot then return nil end
  local have, _, from, lasts = try(GetTotemInfo, slot)
  have, from, lasts = plain(have), plain(from), plain(lasts)
  if have == nil then return nil end
  local left = type(from) == "number" and type(lasts) == "number" and lasts > 0 and from + lasts - GetTime() or nil
  -- The game's own totem frame shows nothing for a totem of 0 seconds: a "yes" with it says that the slot exists, not that one stands.
  return have == true and lasts ~= 0, left
end

function API.itemCount(itemID)
  return plain(try(C_Item.GetItemCount, itemID))
end

---------------------------------------------------------------------------
-- Out-of-combat status for the journey panel
---------------------------------------------------------------------------

-- cur, max, rested (0 when none), resting. Any may be nil.
function API.xp()
  local cur, max = plain(try(UnitXP, "player")), plain(try(UnitXPMax, "player"))
  local rested = plain(try(GetXPExhaustion))
  if type(cur) ~= "number" or type(max) ~= "number" then return nil end
  return { cur = cur, max = max, rested = type(rested) == "number" and rested or 0, resting = plain(try(IsResting)) == true }
end

-- Calls fn(config, treeID) for your talent tree: on Forever one per class, with all three specs.
local function eachTalentTree(fn)
  pcall(function()
    local config = plain(C_ClassTalents.GetActiveConfigID())
    if type(config) ~= "number" then return end
    local trees = field(C_Traits.GetConfigInfo(config), "treeIDs")
    if type(trees) ~= "table" then return end
    for i = 1, upTo(#trees, 6) do
      local tree = plain(trees[i])
      if type(tree) == "number" then fn(config, tree) end
    end
  end)
end

-- Learns one rank of a talent, the way the talent window does: stage it, then
-- apply. Only ever called when you click "Learn now" (out of combat, opt-in).
-- Returns "learned", or why not: "combat", "pending" (the talent window holds
-- changes you have not applied), "cannot" (the game says no) or "failed".
function API.learnTalent(node)
  if API.inCombat() then return "combat" end
  local config = plain(try(C_ClassTalents.GetActiveConfigID))
  if type(config) ~= "number" or type(node) ~= "number" then return "failed" end
  if plain(try(C_Traits.ConfigHasStagedChanges, config)) == true then return "pending" end
  local entries = field(try(C_Traits.GetNodeInfo, config, node), "entryIDs")
  local entry = type(entries) == "table" and plain(entries[1]) or nil
  if plain(try(C_Traits.CanPurchaseRank, config, node, entry)) == false then return "cannot" end
  if plain(try(C_Traits.PurchaseRank, config, node)) ~= true then
    try(C_Traits.RollbackConfig, config)
    return "cannot"
  end
  local spec = PlayerUtil and plain(try(PlayerUtil.GetCurrentSpecID)) or nil
  local saved = type(spec) == "number" and plain(try(C_ClassTalents.GetLastSelectedSavedConfigID, spec)) or nil
  if plain(try(C_ClassTalents.CommitConfig, saved)) ~= true then
    try(C_Traits.RollbackConfig, config)
    return "failed"
  end
  return "learned"
end

-- Talent points waiting to be spent: a number, true (some, count unknown),
-- 0, or nil when the game won't say.
function API.unspentTalents()
  local has = plain(try(C_ClassTalents.HasUnspentTalentPoints))
  if has == false then return 0 end
  if has ~= true then return nil end
  local count = 0
  eachTalentTree(function(config, tree)
    local list = C_Traits.GetTreeCurrencyInfo(config, tree, false)
    if type(list) ~= "table" then return end
    for i = 1, upTo(#list, 8) do
      local n = field(list[i], "quantity")
      if type(n) == "number" and n > 0 and n <= 60 then count = count + n end
    end
  end)
  return count > 0 and count or true
end

-- By the game's own number (client table SkillLine, build 1.60.1.71619): the name comes in the client's language, and
-- somebody with "Erste Hilfe" was told to learn First Aid.
local PROFESSIONS = { [129] = "First Aid", [164] = "Blacksmithing", [165] = "Leatherworking", [171] = "Alchemy", [182] = "Herbalism", [185] = "Cooking",
  [186] = "Mining", [197] = "Tailoring", [202] = "Engineering", [333] = "Enchanting", [356] = "Fishing", [393] = "Skinning" }

-- Your professions: { { name, icon, skill, max } }, or nil when the game won't say.
function API.professions()
  local out = {}
  -- "readable" is whether the game answered at all: only then does an empty list mean "none learned".
  local answer = { pcall(GetProfessions) }
  API.professionsReadable = answer[1] == true
  if not answer[1] then return out end
  for i = 1, 8 do
    local index = plain(answer[i + 1])
    if type(index) == "number" then
      local name, icon, skill, max, _, _, line = try(GetProfessionInfo, index)
      name, skill, max = PROFESSIONS[plain(line) or 0] or plain(name), plain(skill), plain(max)
      if type(name) == "string" and type(skill) == "number" and skill >= 0 and skill <= 450 then
        -- the game lists your two main professions first, then the secondary ones
        out[#out + 1] = { name = name, icon = picture(icon), skill = skill, max = (type(max) == "number" and max >= skill) and max or nil,
          primary = i <= 2 }
      else
        API.professionsReadable = false   -- a slot is filled but would not say with what
      end
    end
  end
  return out
end

-- Lowest durability of anything you wear, in percent.
function API.durability()
  local lowest
  for slot = 1, 18 do
    local cur, max = try(GetInventoryItemDurability, slot)
    cur, max = plain(cur), plain(max)
    if type(cur) == "number" and type(max) == "number" and max > 0 then
      local pct = cur / max * 100
      if not lowest or pct < lowest then lowest = pct end
    end
  end
  return lowest
end

local WEAPONS = { [0] = "axe", [1] = "axe", [2] = "bow", [3] = "gun", [4] = "mace", [5] = "mace", [6] = "polearm", [7] = "sword", [8] = "sword",
  [10] = "staff", [13] = "fist", [15] = "dagger", [16] = "thrown", [18] = "crossbow", [19] = "wand", [20] = "fishing pole" }
local BOTH_HANDS = { [1] = true, [5] = true, [6] = true, [8] = true, [10] = true, [20] = true }

-- A weapon by its link: { id, link, name, level (the item's), minLevel, quality, kind, sub }. nil for another item, and while
-- the client has not loaded everything about it: half of the facts would call a good weapon old.
local function weaponFacts(id, link)
  local _, _, _, _, _, class, sub = try(C_Item.GetItemInfoInstant, id)
  class, sub = plain(class), plain(sub)
  if class ~= 2 or not WEAPONS[sub] or plain(link) == nil then return nil end
  local name, _, quality, _, minLevel = try(C_Item.GetItemInfo, link)
  local level = plain((try(C_Item.GetDetailedItemLevelInfo, link)))
  name, quality, minLevel = plain(name), plain(quality), plain(minLevel)
  if name and quality and type(minLevel) == "number" and type(level) == "number" and level > 0 then
    return { id = id, link = link, name = name, level = level, minLevel = minLevel, quality = quality, kind = WEAPONS[sub], sub = sub }
  end
end

-- What you wear, by slot: { id, broken, weapon = weaponFacts }, false for an empty slot. A slot the game does not tell about is left out.
function API.worn()
  local worn, any = {}, false
  for slot = 1, 18 do
    local ok, id = pcall(GetInventoryItemID, "player", slot)
    if ok and not issecret(id) then
      worn[slot] = id ~= nil and { id = id, broken = plain(try(GetInventoryItemBroken, "player", slot)) == true }
      any = any or id ~= nil
    end
  end
  for _, slot in ipairs({ 16, 18 }) do
    if worn[slot] then worn[slot].weapon = weaponFacts(worn[slot].id, try(GetInventoryItemLink, "player", slot)) end
  end
  return any and worn or {}   -- nothing on at all: the client has not loaded it yet
end

function API.freeBagSlots()
  local free, any = 0, false
  for bag = 0, 4 do
    local slots, family = try(C_Container.GetContainerNumFreeSlots, bag)
    slots, family = plain(slots), plain(family)
    if type(slots) == "number" then
      any = true
      if (family or 0) == 0 then free = free + slots end   -- a quiver or a soul bag takes no loot
    end
  end
  if not any then return nil end
  return free
end

-- How many of your four bag slots have no bag in them. nil when the game won't say.
function API.emptyBagSlots()
  local empty, any = 0, false
  for bag = 1, 4 do
    local slots = plain(try(C_Container.GetContainerNumSlots, bag))
    if type(slots) == "number" then
      any = true
      if slots == 0 then empty = empty + 1 end
    end
  end
  if not any then return nil end
  return empty
end

-- Whole gold pieces; nil when the game won't say.
function API.gold()
  local copper = plain(try(GetMoney))
  return type(copper) == "number" and math.floor(copper / 10000) or nil
end

-- Grey items the open shop would take with one click; nil while the game does not offer that button.
function API.junk()
  if plain(try(C_MerchantFrame.IsSellAllJunkEnabled)) ~= true then return nil end
  local n = plain(try(C_MerchantFrame.GetNumJunkItems))
  return type(n) == "number" and n or nil
end

-- Where your Hearthstone brings you, in the client's language: to show, never to compare.
function API.home()
  local place = plain(try(GetBindLocation))
  return type(place) == "string" and place ~= "" and place or nil
end

-- "Alliance" / "Horde", asked again and again: a Skyborne picks a side after the first login. When the game does not say,
-- your race does; a Skyborne can be either, so then it is nil.
local SIDE_OF = { Human = "Alliance", Dwarf = "Alliance", Gnome = "Alliance", NightElf = "Alliance", Orc = "Horde", Troll = "Horde", Tauren = "Horde", Scourge = "Horde" }
function API.faction()
  local side = plain((try(UnitFactionGroup, "player")))
  if side == "Alliance" or side == "Horde" then return side end
  return SIDE_OF[API.race() or ""]
end

-- A flight point of the zone you are in that you do not have yet, by name, picked as the game's own map picks them
-- (FlightPointDataProvider.lua). nil: none, or unknown. Not yet seen in the game: whether isUndiscovered is right for the old zones.
local FLIGHT_SIDE = { [1] = "Horde", [2] = "Alliance" }   -- Enum.FlightPathFaction; 0 is for both
function API.newFlightPoint()
  local map, side = plain(try(C_Map.GetBestMapForUnit, "player")), API.faction()
  if type(map) ~= "number" or not side or plain(try(C_TaxiMap.ShouldMapShowTaxiNodes, map)) ~= true then return nil end
  local nodes = plain(try(C_TaxiMap.GetTaxiNodesForMap, map))
  if type(nodes) ~= "table" then return nil end
  for i = 1, upTo(#nodes, 40) do
    local name, whose = field(nodes[i], "name"), field(nodes[i], "faction")
    if field(nodes[i], "isUndiscovered") == true and type(name) == "string" and name ~= "" and (whose == 0 or FLIGHT_SIDE[whose] == side) then return name end
  end
end

-- Your race by the client's own name for it ("NightElf", "Scourge" for an Undead), the same in every language.
function API.race()
  local file = plain((select(2, try(UnitRace, "player"))))
  return type(file) == "string" and file or nil
end

-- What you carry for the road. Returns
--   { food = n, drink = n, best = { food = item, drink = item, bandage = item, healthstone = item, hearth = item,
--     healingpotion = item, manapotion = item, tea = item }, kindOf = { [itemID] = kind }, weapons = { weaponFacts } }       item = { id, name, level }
-- "best" is the strongest one you can use at your level. The game marks food
-- and water alike as "Food & Drink". What an item is: the name of its use
-- ("Drink", "Food"), else its name in the coach's vendor lists (`known`:
-- { drinks = { [name] = true }, foods = ... }). An item still unknown counts in
-- both totals (so "out of water" is never claimed wrongly) but is never called
-- the best of either: cooked food whose use the game did not name was once
-- offered as "your water" (Blood Sausage, in game). In another language the
-- client's own names of these spells are asked (WORD_OF): up to 1.7 all water
-- counted as food there, and the list said "Out of water" to who had plenty.
-- Alchemy's "Discolored" healing potions are left out: they heal at a price.
local WORD_OF = { drink = 430, food = 433, healing = 439, mana = 437 }
local HEARTHSTONE, THISTLE_TEA = 6948, 7676
-- Every rank, also those of the talent that makes them stronger (client table ItemSparse, build 1.60.1.71619).
local HEALTHSTONES = { [9421] = true }
for id = 5509, 5512 do HEALTHSTONES[id] = true end
for id = 19004, 19013 do HEALTHSTONES[id] = true end
local DRINK_USE = { Drink = true }
local FOOD_USE = { Food = true }
local BOTH_USE = { ["Food & Drink"] = true, Refreshment = true }
function API.supplies(playerLevel, known)
  known = known or {}
  if not C_Container or not C_Container.GetContainerNumSlots then return nil end
  -- unnamed: items the game could not describe yet, as happens after a cold start of the client
  local out = { food = 0, drink = 0, best = {}, kindOf = {}, weapons = {}, unnamed = 0 }
  local any = false
  local word = {}   -- asked at every reading: just after a login a name can still be missing
  for what, id in pairs(WORD_OF) do word[what] = API.spellName(id) end
  local function consider(kind, id, name, level)
    out.kindOf[id] = out.kindOf[id] or kind
    local best = out.best[kind]
    if not best or level > best.level then out.best[kind] = { id = id, name = name, level = level } end
  end
  for bag = 0, 4 do
    for slot = 1, upTo(try(C_Container.GetContainerNumSlots, bag), 200) do
      local info = try(C_Container.GetContainerItemInfo, bag, slot)
      local id, count = plain(field(info, "itemID")), plain(field(info, "stackCount")) or 1
      if id then
        any = true
        local _, _, _, _, _, classID, subID = try(C_Item.GetItemInfoInstant, id)
        classID, subID = plain(classID), plain(subID)
        local name, _, _, _, minLevel = try(C_Item.GetItemInfo, id)
        name, minLevel = plain(name), plain(minLevel) or 0
        if name == nil then out.unnamed = out.unnamed + 1 end
        local usable = not playerLevel or minLevel <= playerLevel
        if id == HEARTHSTONE then
          consider("hearth", id, name or "Hearthstone", 0)
        elseif id == THISTLE_TEA then
          if usable then consider("tea", id, name or "Thistle Tea", minLevel) end
        elseif classID == 2 then
          out.weapons[#out.weapons + 1] = weaponFacts(id, field(info, "hyperlink"))
        elseif classID == 0 and subID == 5 then
          local use = plain(try(C_Item.GetItemSpell, id))
          local isDrink, isFood
          if use ~= nil and (DRINK_USE[use] or use == word.drink) then isDrink = true
          elseif use ~= nil and (FOOD_USE[use] or use == word.food) then isFood = true
          elseif use ~= nil and BOTH_USE[use] then isDrink, isFood = true, true
          elseif name and known.drinks and known.drinks[name] then isDrink = true
          elseif name and known.foods and known.foods[name] then isFood = true
          elseif type(use) == "string" and word.drink == "Drink" then isFood = true   -- a use with another name ("Well Fed"): food. Only sure where water is called by a name we know
          end
          local sure = isDrink or isFood
          if isFood or not sure then out.food = out.food + count end
          if isDrink or not sure then out.drink = out.drink + count end
          if usable and isFood then consider("food", id, name, minLevel) end
          if usable and isDrink then consider("drink", id, name, minLevel) end
        elseif classID == 0 and subID == 7 then
          if usable then consider("bandage", id, name, minLevel) end
        elseif classID == 0 and subID == 1 and type(name) == "string" then
          local use = plain(try(C_Item.GetItemSpell, id))
          if usable and not name:find("Discolored", 1, true) and (name:find("Healing Potion", 1, true) or use ~= nil and use == word.healing) then
            consider("healingpotion", id, name, minLevel)
          elseif usable and (name:find("Mana Potion", 1, true) or use ~= nil and use == word.mana) then
            consider("manapotion", id, name, minLevel)
          end
        elseif type(name) == "string" and (HEALTHSTONES[id] or name:find("Healthstone$")) then
          consider("healthstone", id, name, minLevel)
        end
      end
    end
  end
  if not any then return nil end
  return out
end

-- Two other addons that know more about gear, asked only when the player has them. Neither is a game function, so not in NEEDS.
-- Pawn: is this item no upgrade? Only a clear "no" counts: it answers nil when it is not sure, and reports a failure when it is asked before it is ready.
function API.pawnRefuses(link)
  if type(_G.PawnIsReady) == "function" and plain(try(_G.PawnIsReady)) ~= true then return false end
  return plain(try(_G.PawnShouldItemLinkHaveUpgradeArrow, link, true)) == false
end
-- GearQuest promises no functions to other addons, so only that it is there is used.
function API.hasGearQuest() return type(_G.GearQuest) == "table" end

function API.canRepair()
  return plain(try(CanMerchantRepair)) == true
end

---------------------------------------------------------------------------
-- Action bar (out of combat only)
---------------------------------------------------------------------------

-- The bars by the number the game's menu gives them. first: of its twelve action slots; keys: what the
-- game calls its key bindings. Only the main bar moves to other slots (API.mainBar).
local BARS = {
  { frame = "MainActionBar", button = "ActionButton", keys = "ACTIONBUTTON" },
  { frame = "MultiBarBottomLeft", first = 61, keys = "MULTIACTIONBAR1BUTTON" },
  { frame = "MultiBarBottomRight", first = 49, keys = "MULTIACTIONBAR2BUTTON" },
  { frame = "MultiBarRight", first = 25, keys = "MULTIACTIONBAR3BUTTON" },
  { frame = "MultiBarLeft", first = 37, keys = "MULTIACTIONBAR4BUTTON" },
  { frame = "MultiBar5", first = 145, keys = "MULTIACTIONBAR5BUTTON" },
  { frame = "MultiBar6", first = 157, keys = "MULTIACTIONBAR6BUTTON" },
  { frame = "MultiBar7", first = 169, keys = "MULTIACTIONBAR7BUTTON" },
}
for _, bar in ipairs(BARS) do bar.button = bar.button or bar.frame .. "Button" end

-- The words of the game's own menus. In a German client "Action Bars" is on no screen, so the
-- game's text is asked first.
local WORDS = {
  options = { "GAMEMENU_OPTIONS", "Options" }, bars = { "ACTIONBARS_LABEL", "Action Bars" }, bar = { "OPTION_SHOW_ACTION_BAR", "Action Bar %d" },
  editMode = { "HUD_EDIT_MODE_MENU", "Edit Mode" }, icons = { "HUD_EDIT_MODE_SETTING_ACTION_BAR_NUM_ICONS", "# of Icons" },
  visible = { "HUD_EDIT_MODE_SETTING_ACTION_BAR_VISIBLE_SETTING", "Bar Visible" },
  keybindings = { "SETTINGS_KEYBINDINGS_LABEL", "Keybindings" }, quickKeys = { "SETTINGS_QUICK_KEYBIND_BUTTON", "Quick Keybind Mode" },
  preset = { "PRESET_LABEL", "Preset" }, questMarkers = { "OPTIONS_MENU_QUEST_POIS_TEXT", "the box about quests on the map" },
  always = { "HUD_EDIT_MODE_SETTING_ACTION_BAR_VISIBLE_SETTING_ALWAYS", "Always Visible" },
  sellJunk = { "SELL_ALL_JUNK_ITEMS", "Sell All Junk Items" },
}
function API.word(name)
  local text = plain(_G[WORDS[name][1]])
  return type(text) == "string" and text ~= "" and text or WORDS[name][2]
end

-- The first slot of the main bar. In a stance or a form, and in stealth, the game puts another set
-- of twelve in its place; this is its own rule (ActionBarController_UpdateAll). Second answer: it did.
function API.mainBar()
  if plain(try(C_ActionBar.HasBonusActionBar)) == true and (API.barPage() or 1) == 1 then
    local page = plain(try(C_ActionBar.GetBonusBarIndex))
    if type(page) == "number" and page >= 1 and page <= 15 then return (page - 1) * 12 + 1, true end
  end
  return 1, false
end
-- The first slot of the main bar of a form that you may not be in now ("none": without one). The six
-- pages before it are the bars themselves. Bartender4's table for Forever has the same numbers.
function API.formBar(form) return form == "none" and 1 or FORM_BAR[form] and (5 + FORM_BAR[form]) * 12 + 1 or nil end

-- One bar: its first slot, its name, and how many buttons it draws (Edit Mode can take that down to
-- six; nobody sees a spell on a button after those).
function API.barInfo(bar)
  local size = not API.barAddon() and plain(field(_G[BARS[bar].frame], "numButtonsShowable"))
  return {
    first = BARS[bar].first or (API.mainBar()),
    name = bar == 1 and "your main bar" or (API.word("bar"):gsub("%%[%d$]*d", tostring(bar))),
    size = type(size) == "number" and size >= 1 and size < 12 and math.floor(size) or 12,
  }
end

-- Why nobody can see that bar: "off" in the game's options, "hidden" by its Edit Mode. nil: you can,
-- or the game won't say. Second answer: the game says that it is on. Never by IsShown: the game replaced
-- it, and it says yes for a hidden bar.
function API.barTrouble(bar)
  if bar == 1 then return nil, true end
  if API.barAddon() then return nil end   -- the switch is of a bar that the addon hid
  local on = plain((select(bar - 1, try(GetActionBarToggles))))
  if on == false then return "off", false end
  if plain(field(_G[BARS[bar].frame], "visibility")) == "Hidden" then return "hidden", false end
  return nil, on == true
end

-- The addons that draw the bars themselves and hide the game's own: Bartender4, Dominos, ElvUI. All three keep the
-- game's slots and the names of its key bindings. button: the name of their button number i, of 180 at most.
local DRAWN_BY = {
  { name = "Bartender4", button = function(i) return "BT4Button" .. i end },
  { name = "Dominos", button = function(i) return "DominosActionButton" .. i end },
  { name = "ElvUI", button = function(i) return ("ElvUI_Bar%dButton%d"):format(math.ceil(i / 12), (i - 1) % 12 + 1) end },
}
local function drawnBy()
  if API.onScreen(_G.MainActionBar) then return nil end   -- ElvUI runs with its bars switched off too: then the game draws them
  for _, addon in ipairs(DRAWN_BY) do if plain((try(C_AddOns.IsAddOnLoaded, addon.name))) == true then return addon end end
end
function API.barAddon() local addon = drawnBy(); return addon and addon.name end
-- The slot such a button shows now, when it is on screen.
local function slotOf(button)
  if not API.onScreen(button) then return nil end
  local kind, slot = plain(try(button.GetAttribute, button, "type")), plain(try(button.GetAttribute, button, "action"))
  return (kind == nil or kind == "action") and tonumber(slot) or nil
end
-- Their button for a slot. A change of stance gives their buttons other slots: then all are read again, once a second at most.
local others, othersAt = {}, -math.huge
local function otherButton(slot)
  if slotOf(others[slot]) == slot then return others[slot] end
  local addon, now = drawnBy(), plain(try(GetTime)) or 0
  if not addon or now - othersAt < 1 then return nil end
  others, othersAt = {}, now
  for i = 1, 180 do
    local button = _G[addon.button(i)]
    local shows = slotOf(button)
    if shows then others[shows] = button end
  end
  return others[slot]
end

-- Which page your main bar shows (1 is the normal one). Shift+number and the
-- small arrows next to the bar switch pages; pages 2-6 are usually empty.
function API.barPage()
  local page = plain(try(C_ActionBar.GetActionBarPage))
  return type(page) == "number" and page or nil
end

local function saveBindings() try(SaveBindings, plain(try(GetCurrentBindingSet)) or 1) end
local function rebind(key, did) if did then try(SetBinding, key, did) else try(SetBinding, key) end end
-- Do your key bindings belong to this character? Else to the account.
function API.ownBindings() return plain(try(GetCurrentBindingSet)) == 2 end

-- Shift+1 to 6 for the first six buttons of Action Bar 2: by the guides that bar starts without keys, and an
-- emergency that has to be clicked comes too late. Only a key that still turns the pages of the main
-- bar, or does nothing, and only for a button without a key. Out of combat only.
-- Returns what each key it took did before, { ["SHIFT-1"] = "ACTIONPAGE1" or false }, and the keys that do something else.
local SHIFTED = 6
function API.shiftKeys()
  local took, busy = {}, {}
  if API.inCombat() then return took, busy end
  for i = 1, SHIFTED do
    local key, wanted = "SHIFT-" .. i, BARS[2].keys .. i
    local does = plain(try(GetBindingAction, key))
    if does == "" or does == "ACTIONPAGE" .. i then
      if plain((try(GetBindingKey, wanted))) == nil then
        try(SetBinding, key, wanted)
        if plain(try(GetBindingAction, key)) == wanted then took[key] = does ~= "" and does end
      end
    elseif does ~= wanted then busy[#busy + 1] = key end
  end
  if next(took) then saveBindings() end
  return took, busy
end
-- Gives them back what they did. A key you gave another job since keeps that.
function API.unshiftKeys(took)
  if API.inCombat() then return false end
  for i = 1, SHIFTED do
    local key = "SHIFT-" .. i
    if took[key] ~= nil and plain(try(GetBindingAction, key)) == BARS[2].keys .. i then rebind(key, took[key]) end
  end
  saveBindings()
  return true
end
-- Does one of them still press an emergency? Not after a reset of all keys in the game's menu.
function API.shiftKeysOn(took)
  for i = 1, SHIFTED do
    local key = "SHIFT-" .. i
    if took[key] ~= nil and plain(try(GetBindingAction, key)) == BARS[2].keys .. i then return true end
  end
  return false
end
-- Has one of the first six buttons of this bar a key?
function API.barHasKeys(bar)
  for i = 1, SHIFTED do if plain((try(GetBindingKey, BARS[bar].keys .. i))) ~= nil then return true end end
  return false
end
-- Does the main bar show another page? Then none of its twelve buttons is on the screen. The coach never turns it back itself: the
-- game then runs the code that made the main bar vanish in fights (WoWUIBugs 888). A bar addon has pages of its own.
function API.otherPage() return (API.barPage() or 1) ~= 1 and not API.barAddon() end

-- For a button of ClassCoach that is gone (named `button`): its keys would do nothing for ever, since
-- the game keeps a binding without asking whether its button still exists.
--   took  what each key did before: { [key] = action, or false for nothing }; a key that is not in it was not written down
-- Returns the keys that do again what they did, the ones that did nothing before and do nothing now, and the ones
-- that lost a use nobody wrote down. Out of combat only.
local BAR_KEYS = { "1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "-", "=" }
function API.giveBackKeys(button, took)
  local freed, unused, dead, keys = {}, {}, {}, {}
  if API.inCombat() then return freed, unused, dead end
  local function bound(key)
    local action = plain(try(GetBindingAction, key))
    return type(action) == "string" and action:find("CLICK " .. button .. ":", 1, true) == 1
  end
  for _, click in ipairs({ "LeftButton", "RightButton", "MiddleButton" }) do
    for _, key in ipairs({ try(GetBindingKey, "CLICK " .. button .. ":" .. click) }) do keys[#keys + 1] = plain(key) end
  end
  -- also asked key by key: whether the game still lists the keys of an action no addon declares is not known
  for key in pairs(took) do keys[#keys + 1] = key end
  local ofBar = {}
  for i, key in ipairs(BAR_KEYS) do keys[#keys + 1], ofBar[key] = key, "ACTIONBUTTON" .. i end
  for _, key in ipairs(keys) do
    if bound(key) then
      local did = took[key]
      -- the game's own use of the key, and nearly always what was lost: only while no other key does it
      if did == nil and ofBar[key] and plain((try(GetBindingKey, ofBar[key]))) == nil then did = ofBar[key] end
      rebind(key, type(did) == "string" and did)
      if not bound(key) then
        local list = did and freed or did == false and unused or dead
        list[#list + 1] = key
      end
    end
  end
  if #freed + #unused + #dead > 0 then saveBindings() end
  return freed, unused, dead
end

-- The item on an action button, if it holds one.
function API.slotItem(slot)
  local kind, id = try(GetActionInfo, slot)
  if plain(kind) == "item" then return plain(id) end
end

-- The picture the game shows on a button now, whatever stands there.
function API.slotPicture(slot) return picture(try(C_ActionBar.GetActionTexture, slot)) or nil end

function API.slotEmpty(slot)
  return plain((try(GetActionInfo, slot))) == nil
end

-- Something hangs on your mouse: a spell you are dragging to another button. Putting anything on a
-- bar now would drop it, and its old button is empty already.
function API.cursorBusy() return plain((try(GetCursorInfo))) ~= nil end

-- Is the left mouse button held down? In doubt it is not.
function API.mouseHeld() return plain(try(IsMouseButtonDown, "LeftButton")) == true end

-- The key you hold to cast on yourself ("SELFCAST") or on who is under your mouse ("MOUSEOVERCAST"), as you
-- chose it in the game's options: "Alt", false for no key, nil when the game won't say.
local HELD = { ALT = "Alt", CTRL = "Ctrl", SHIFT = "Shift", NONE = false }
function API.castKey(action)
  local key = plain(try(GetModifiedClick, action))
  if type(key) ~= "string" then return nil end
  return HELD[key]
end
-- Is Mouseover Cast on in the game's options? true / false / nil
function API.mouseoverCast()
  local on = plain(try(C_CVar.GetCVar, "enableMouseoverCast"))
  if on == "1" then return true elseif on == "0" then return false end
end

-- Which of your two talent sets is on (1 or 2); 1 when the game won't say.
function API.talentSet()
  local set = plain(try(C_SpecializationInfo.GetActiveSpecGroup))
  return set == 2 and 2 or 1
end

-- Did you buy a second set of talents? nil when the game won't say.
function API.twoTalentSets()
  local sets = plain(try(GetNumSpecGroups))
  if type(sets) == "number" then return sets > 1 end
end

local function macroOn(slot, id)
  local name = plain(try(C_ActionBar.GetActionText, slot))
  if not name and id then name = plain(try(GetMacroInfo, id)) end
  return type(name) == "string" and name ~= "" and name or nil
end
-- A spell counts by its name too: the game may put another rank on the button than was asked for.
local function holds(slot, what)
  local kind, id = try(GetActionInfo, slot)
  kind, id = plain(kind), plain(id)
  if what.item then return kind == "item" and id == what.item end
  if what.macro then return kind == "macro" and macroOn(slot, id) == what.macro end
  return kind == "spell" and id ~= nil and (id == what.spell or API.spellName(id) ~= nil and API.spellName(id) == API.spellName(what.spell))
end

-- Puts a spell (by id) or a macro (by name) on an action button.
-- Whatever was there is removed. Returns true when the button holds it now: a spell of other
-- talents or a deleted macro can not be picked up, and the button then keeps what it had.
function API.placeAction(slot, what)
  if API.inCombat() then return false end
  try(ClearCursor)
  if what.item then
    try(C_Item.PickupItem, what.item)
  elseif what.macro then
    try(PickupMacro, what.macro)
  else
    try(C_Spell.PickupSpell, what.spell)
  end
  try(PlaceAction, slot)
  try(ClearCursor)
  return holds(slot, what)
end

-- Two buttons change places, whatever they hold: a mount, an old rank and one of two macros with the same name too. Returns true when they did.
local function sameButton(slot, kind, id)
  local nowKind, nowId = try(GetActionInfo, slot)
  return plain(nowKind) == kind and (kind ~= "spell" or plain(nowId) == id)   -- the game numbers a macro as it likes
end
function API.swapActions(a, b)
  if API.inCombat() then return false end
  local kindA, idA = try(GetActionInfo, a)
  local kindB, idB = try(GetActionInfo, b)
  kindA, idA, kindB, idB = plain(kindA), plain(idA), plain(kindB), plain(idB)
  local hadA, hadB = API.slotContent(a), API.slotContent(b)
  try(ClearCursor)
  try(PickupAction, a)
  try(PlaceAction, b)     -- what stood there is on the mouse now
  try(PlaceAction, a)
  try(ClearCursor)
  if sameButton(a, kindB, idB) and sameButton(b, kindA, idA) then return true end
  for slot, had in pairs({ [a] = hadA or false, [b] = hadB or false }) do   -- halfway is worse than not at all
    if had and not had.other then API.placeAction(slot, had) elseif not had then API.clearAction(slot) end
  end
  return false
end

-- Empties an action button. Returns true when it is empty afterwards.
function API.clearAction(slot)
  if API.inCombat() then return false end
  try(ClearCursor)
  try(PickupAction, slot)
  try(ClearCursor)   -- dropping what was picked up removes it from the bar; the spell, macro or item itself stays yours
  return API.slotEmpty(slot)
end

-- Players name macros " " to keep their buttons clean. A macro can only be picked up by its name or
-- by its number, and the number changes when a macro is made or deleted: of two with one name,
-- nobody can say later which one it was.
local function oneOfSeveral(name)
  local account, own = try(GetNumMacros)
  local ownFrom = upTo(field(Constants and Constants.MacroConsts, "MAX_ACCOUNT_MACROS"), 1000)
  local n = 0
  for i = 1, upTo(account, 1000) do if plain(try(GetMacroInfo, i)) == name then n = n + 1 end end
  for i = ownFrom + 1, ownFrom + upTo(own, 1000) do if plain(try(GetMacroInfo, i)) == name then n = n + 1 end end
  return n > 1
end

-- What an action button holds, in the form API.placeAction takes: { spell = id },
-- { macro = name } or { item = id }. Anything else (a mount, one of two macros with the same name)
-- comes back as { other = kind }: it can be seen and cleared, not put back.
-- nil for an empty button.
function API.slotContent(slot)
  local kind, id = try(GetActionInfo, slot)
  kind, id = plain(kind), plain(id)
  if kind == nil then return nil end
  if kind == "spell" and id then return { spell = id } end
  if kind == "item" and id then return { item = id } end
  if kind == "macro" then
    local name = macroOn(slot, id)
    if name and not oneOfSeveral(name) then return { macro = name } end
  end
  return { other = tostring(kind) }
end

-- Do you carry an item with this name? (true / false)
function API.hasItem(name)
  local count = API.itemCount(name)
  return type(count) == "number" and count > 0
end

-- Something equipped in a slot (18 = ranged/wand).
function API.equipped(slot)
  local id = plain(try(GetInventoryItemID, "player", slot))
  return id ~= nil
end

-- What kind of weapon a slot holds (16 main hand, 17 off hand, 18 ranged): "dagger", "sword",
-- "shield"..., and whether it takes both hands. nil: nothing, something else, or unknown.
function API.weapon(slot)
  local item = plain(try(GetInventoryItemID, "player", slot))
  if not item then return nil end
  local _, _, _, _, _, class, sub = try(C_Item.GetItemInfoInstant, item)
  class, sub = plain(class), plain(sub)
  if class == 4 and sub == 6 then return "shield", false end
  if class == 2 and WEAPONS[sub] then return WEAPONS[sub], BOTH_HANDS[sub] == true end
end

---------------------------------------------------------------------------
-- Talents
---------------------------------------------------------------------------

-- A talent name reduced to letters and digits, so "Improved Life Tap" from a
-- guide and from the game compare equal whatever the spacing or punctuation.
-- Remembered: the rules of a profile ask for the same few names on every refresh.
local talentKeys = {}
function API.talentKey(name)
  name = tostring(name)
  local key = talentKeys[name]
  if not key then
    key = name:lower():gsub("[^%a%d]", "")
    talentKeys[name] = key
  end
  return key
end

-- The builds are lists of English names. In another language none of them matches, and up to 1.9 every point was called
-- wrong and every talent dimmed: better to know nothing. An unknown language counts as English.
local function englishClient()
  local locale = plain(try(GetLocale))
  return type(locale) ~= "string" or locale:find("^en") ~= nil
end

-- Every talent in your talent window, by name:
--   { list = { { node, name, rank, bought, max, icon } }, byName = { [key] = entry }, spent = points }
-- `rank` includes points you have clicked but not applied yet; `bought` does not.
-- nil when the game won't say, or when its language is not English.
local talentNames, talentIcons = {}, {}   -- node id -> name, icon (a talent keeps both for the whole session)
function API.talents()
  if not englishClient() then return nil end
  local out = { list = {}, byName = {}, spent = 0 }
  eachTalentTree(function(config, tree)
    local nodes = C_Traits.GetTreeNodes(tree)
    if type(nodes) ~= "table" then return end
    for n = 1, upTo(#nodes, 400) do
      pcall(function()
        local node = plain(nodes[n])
        if type(node) ~= "number" then return end
        local info = C_Traits.GetNodeInfo(config, node)
        if type(info) ~= "table" or field(info, "isVisible") == false then return end
        local name = talentNames[node]
        if not name then
          local entries = field(info, "entryIDs")
          local entry = type(entries) == "table" and plain(entries[1])
          if type(entry) ~= "number" then return end
          local definition = field(C_Traits.GetEntryInfo(config, entry), "definitionID")
          if type(definition) ~= "number" then return end
          local def = C_Traits.GetDefinitionInfo(definition)
          local spell = field(def, "spellID") or field(def, "overriddenSpellID")
          name = field(def, "overrideName")
          if type(name) ~= "string" or name == "" then
            name = type(spell) == "number" and API.spellName(spell) or nil
          end
          if type(name) ~= "string" or name == "" then return end
          talentNames[node] = name
          talentIcons[node] = type(spell) == "number" and plain(try(C_Spell.GetSpellTexture, spell)) or nil
        end
        local bought, current, max = field(info, "ranksPurchased"), field(info, "currentRank"), field(info, "maxRanks")
        bought = (type(bought) == "number" and bought > 0 and bought <= 10) and bought or 0
        local rank = (type(current) == "number" and current > bought and current <= 10) and current or bought
        local e = { node = node, name = name, rank = rank, bought = bought, icon = talentIcons[node],
          max = (type(max) == "number" and max >= 1 and max <= 10) and max or 1 }
        out.list[#out.list + 1] = e
        out.byName[API.talentKey(name)] = e
        out.spent = out.spent + bought
      end)
    end
  end)
  if #out.list == 0 then return nil end
  return out
end

---------------------------------------------------------------------------
-- Legacy points
---------------------------------------------------------------------------

-- What the game says about your Legacy points; a part it does not say is nil. data: ns.LegacyData.
--   earned   points your account earned; 0 while the Legacy window is still closed
--   free, spent, cap   of this character, cap = the most one character may spend
--   perks    { [id] = { rank, can (you could buy the next rank now), name, icon } }
--   done     { [achievement] = true / false }, for the whole account
--   clicked  true when a perk is clicked and still waits for Apply
-- Such a click counts as spent, in the ranks and in the points alike: the game's own Legacy window counts it
-- so. Mixing the two ways counts a click twice. Which of the two rank fields holds the click is not
-- documented, so the higher one stands.
-- Not C_ClassTalents: these three trees each have a config of their own.
function API.legacy(data)
  local function count(v, most) return type(v) == "number" and v >= 0 and v <= most and math.floor(v) or nil end
  local out = { earned = count(plain(try(C_MajorFactions.GetCurrentRenownLevel, data.account)), 1000), perks = {}, done = {} }
  local config = {}
  for name, tree in pairs(data.trees) do
    local id = plain(try(C_Traits.GetConfigIDByTreeID, tree))
    config[name] = type(id) == "number" and id or nil
    if config[name] and plain(try(C_Traits.ConfigHasStagedChanges, id)) == true then out.clicked = true end
  end
  local ranks = 0
  for id, perk in pairs(data.perks) do
    local info = config[perk.tree] and try(C_Traits.GetNodeInfo, config[perk.tree], perk.node)
    local active, bought = count(field(info, "activeRank"), perk.max), count(field(info, "ranksPurchased"), perk.max)
    local got = { rank = active and bought and math.max(active, bought), can = field(info, "canPurchaseRank"), name = API.spellName(perk.spell),
      icon = API.texture(perk.spell) }
    ranks = ranks + (got.rank or 0)
    out.perks[id] = got
  end
  -- one currency for the three trees: any of them has the answer
  for name, tree in pairs(data.trees) do
    local points = config[name] and field(try(C_Traits.GetTreeCurrencyInfo, config[name], tree, false), 1)
    local free = count(field(points, "quantity"), 1000)
    if free then
      out.free, out.spent, out.cap = free, count(field(points, "spent"), 1000), count(field(points, "maxQuantity"), 1000)
      break
    end
  end
  -- Nobody has seen yet whether "spent" is of this tree or of all three, nor whether "quantity" stops at the cap.
  if out.spent then out.spent = math.max(out.spent, ranks) end
  if out.free and out.spent and out.cap then out.free = math.min(out.free, math.max(0, out.cap - out.spent)) end
  for _, id in ipairs(data.achievements) do
    local _, _, _, completed = try(GetAchievementInfo, id)
    completed = plain(completed)
    if type(completed) == "boolean" then out.done[id] = completed end
  end
  return out
end

---------------------------------------------------------------------------
-- Keybinds: which key each spell sits on
---------------------------------------------------------------------------

-- The bar that shows this slot, and which of its buttons. main: the first slot of the main bar now. Its
-- other sets are not on screen: nil.
local function barOf(slot, main)
  for i, bar in ipairs(BARS) do
    local first = i == 1 and main or bar.first
    if slot >= first and slot < first + 12 then return bar, slot - first + 1 end
  end
end

-- A key as short as a bar button shows it: SHIFT-1 is S1, the mouse wheel WU and WD.
local function shortKey(key)
  key = plain(key)
  if type(key) ~= "string" or key == "" then return nil end
  key = key:gsub("SHIFT%-", "S"):gsub("CTRL%-", "C"):gsub("ALT%-", "A")
  key = key:gsub("NUMPAD", "N"):gsub("MOUSEWHEELUP", "WU"):gsub("MOUSEWHEELDOWN", "WD"):gsub("BUTTON", "M")
  return key
end

-- What a button holds, as the coach calls it, and the id of its spell. Nil: nothing it has a name for.
local function nameOn(slot)
  local kind, id = try(GetActionInfo, slot)
  kind, id = plain(kind), plain(id)
  if kind == "spell" and id then return API.spellName(id), id end
  if kind == "item" and id then return "item:" .. id end
  if kind == "macro" then
    local name = plain(try(C_ActionBar.GetActionText, slot)) or id and plain(try(GetMacroInfo, id))
    return name and "macro:" .. name
  end
end
local function eachStance(fn)
  for i = 1, upTo(try(GetNumShapeshiftForms), 10) do
    local _, _, _, id = try(GetShapeshiftFormInfo, i)
    local name, button = plain(id) and API.spellName(plain(id)), "StanceButton" .. i
    if name and API.onScreen(_G[button]) then fn(name, "SHAPESHIFTBUTTON" .. i, button) end
  end
end
-- What stands on the twelve buttons from this slot on: { [name] = true }. Without one: on every bar that
-- stays when your form changes, the game's stance bar too. Of a bar that is off or hidden only what has a
-- key: whoever turns Action Bar 4 off again has no other way to reach what stood there.
function API.namesOn(first)
  local out = {}
  local function take(from, keys)
    for i = 1, 12 do
      local name = nameOn(from + i - 1)
      if name and (not keys or plain((try(GetBindingKey, keys .. i))) ~= nil) then out[name] = true end
    end
  end
  if first then take(first) return out end
  for i, bar in ipairs(BARS) do if bar.first then take(bar.first, API.barTrouble(i) and bar.keys) end end
  eachStance(function(name) out[name] = true end)
  return out
end

-- What every button holds, all the sets of the main bar included: { [slot] = { name, icon, spell = id } }, with
-- "item:<id>" and "macro:<name>" (so its key can stand in for the spells inside it) as names.
-- Read out of a fight. A change of stance in a fight then only looks at another part of it.
local held = {}
function API.scanKeys()
  held = {}
  for slot = 1, 180 do
    local name, spell = nameOn(slot)
    if name then held[slot] = { name = name, spell = spell, icon = spell and picture(try(C_ActionBar.GetActionTexture, slot)) or nil } end
  end
  return API.keysNow()
end

-- The game's own interface for a controller hides the keyboard bars and draws others, which the coach does not know.
local GAMEPAD = 1   -- Enum.InputDeviceInterfaceType.Gamepad
function API.gamepad() return plain(try(C_InputInterfaceStyle.GetCurrentStyle)) == GAMEPAD end

-- name -> key text, for what is on a bound button of the bars you see now. Also fills
-- API.barIcons and API.barSlots (name -> slot, or the name of a button of the stance bar).
function API.keysNow()
  local keys, icons, slots, main = {}, {}, {}, API.mainBar()
  API.barIcons, API.barSlots = icons, slots
  local pad, away = API.gamepad(), API.otherPage()   -- with another page on, a key of page 1 presses something else
  local function add(name, binding, where, icon)
    if keys[name] ~= nil then return end
    keys[name], icons[name] = not pad and shortKey(plain(try(GetBindingKey, binding))) or false, icon
    if not name:find("^item:") then slots[name] = where end
  end
  local function take(slot)
    if not held[slot] then return end
    local bar, i = barOf(slot, main)
    if bar and not (away and bar == BARS[1]) then add(held[slot].name, bar.keys .. i, slot, held[slot].icon) end
  end
  for slot = main, main + 11 do take(slot) end   -- first: a key of the main bar wins over the same spell elsewhere
  for slot = 1, 180 do take(slot) end
  -- a stance or a form also sits on the game's own stance bar
  eachStance(add)
  return keys
end

-- Is this macro on any button, the bars of your other stances included?
function API.macroOnBar(name)
  for _, on in pairs(held) do if on.name == "macro:" .. name then return true end end
  return false
end

-- The spells on the bars you see now, each rank by its own id: { [id] = true }.
function API.spellsOnBars()
  local out, main = {}, API.mainBar()
  for slot, on in pairs(held) do if on.spell and barOf(slot, main) then out[on.spell] = true end end
  return out
end

function API.onScreen(frame) return type(frame) == "table" and plain(try(frame.IsVisible, frame)) == true end

-- The button for an action slot, when it is on screen right now: the game's own, or one of a bar addon.
function API.barButton(slot)
  if type(slot) == "string" then return API.onScreen(_G[slot]) and _G[slot] or nil end   -- of the stance bar
  if type(slot) ~= "number" then return nil end
  local bar, i = barOf(slot, (API.mainBar()))
  local button = bar and _G[bar.button .. i]
  -- the main bar shows another page's buttons while it is switched away from page 1
  if not API.onScreen(button) then return otherButton(slot) end
  if slot <= 12 and (API.barPage() or 1) ~= 1 then return nil end
  -- a last look at the button itself: only light one that really shows this slot
  local showing = plain(button.action)
  if type(showing) == "number" and showing ~= slot then return nil end
  return button
end

-- Where the mouse is, in the units of the screen.
function API.cursor()
  local x, y = try(GetCursorPosition)
  local scale = plain(try(UIParent.GetEffectiveScale, UIParent)) or 1
  x, y = plain(x), plain(y)
  if type(x) == "number" and type(y) == "number" and scale > 0 then return x / scale, y / scale end
end

-- A short sound for the coach's cue. The warning is another sound: "it attacks you" is no new key to press.
function API.warn() pcall(PlaySound, type(SOUNDKIT) == "table" and SOUNDKIT.ALARM_CLOCK_WARNING_2 or 12867, "Master") end
function API.click() pcall(PlaySound, type(SOUNDKIT) == "table" and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or 856, "Master") end

---------------------------------------------------------------------------
-- Are the game's action bars on screen? (read only)
---------------------------------------------------------------------------
-- ClassCoach never hides, moves, resizes or re-parents the game's bars. This
-- only LOOKS at them, so that when they vanish the addon can say which frame
-- went and what the game was doing. Walks from a bar's first button up to
-- the screen and names the first frame that is hidden, transparent or has
-- lost its place.
local WATCHED = 3   -- the main bar and the two bars above it

local function frameName(f)
  local name = f.GetName and plain(try(f.GetName, f))
  return type(name) == "string" and name or "a frame without a name"
end

-- One bar: { name, there = the bar exists, visible, why = "MainActionBar is hidden" }.
local function lookAt(buttonName, barName)
  local out = { name = barName, there = false, visible = false }
  local f = _G[buttonName]
  if type(f) ~= "table" then return out end
  out.there = true
  out.visible = plain(try(f.IsVisible, f)) == true
  if out.visible then return out end
  for _ = 1, 8 do   -- a button is never more than a few frames below the screen
    if type(f) ~= "table" or f == UIParent then break end
    local shown = f.IsShown and plain(try(f.IsShown, f))
    local alpha = f.GetAlpha and plain(try(f.GetAlpha, f))
    local points = f.GetNumPoints and plain(try(f.GetNumPoints, f))
    if shown == false then out.why = frameName(f) .. " is hidden" break end
    if type(alpha) == "number" and alpha < 0.05 then out.why = frameName(f) .. " is transparent" break end
    if points == 0 then out.why = frameName(f) .. " has lost its place on screen (no anchor)" break end
    f = f.GetParent and try(f.GetParent, f)
  end
  out.why = out.why or "the game does not say why"
  return out
end

-- Every watched bar, plus what the game says about special bars. Safe in combat.
function API.barState()
  local bars = {}
  for i = 1, WATCHED do bars[i] = lookAt(BARS[i].button .. 1, i == 1 and "main bar" or API.barInfo(i).name) end
  local flags = {}
  for _, name in ipairs({ "HasOverrideActionBar", "HasVehicleActionBar", "HasTempShapeshiftActionBar", "HasBonusActionBar" }) do
    if plain(try(C_ActionBar[name])) == true then flags[#flags + 1] = name end
  end
  return { bars = bars, flags = flags, page = API.barPage(), combat = API.inCombat() }
end
