-- A tiny fake WoW Forever client so ClassCoach can be loaded and exercised outside the game.
-- It offers only functions the Forever client has (no globals from other versions of
-- the game), so a call to anything else simply finds nothing here, as it would there.
-- What it hides follows Blizzard's own documentation of this client (build 1.60.1.71619,
-- Blizzard_APIDocumentationGenerated); tests/fixtures/secrecy.lua holds the flags and the
-- `secrecy` scenario compares. Whatever the game forbids with a hidden value raises an error here too (M.SECRETS, tests/strict.lua).
--   always       your health, your mana, rage and energy, your combo points
--   in combat    regen, attack speed, buffs (reading one raises an error), totems, cooldown times,
--                what UNIT_AURA says; an enemy's name and type
--   in a dungeon (P.instance) an enemy's id, name and type, also out of combat
-- A test that needs a kinder client says so: M.readable = { health = true, identity = true, auras = true,
-- power = true (rage and energy), points = true, mana = true, or "rest": readable out of combat only },
-- and one that needs a stricter one: { forms = false }: no word about your stance.
local M = { readable = {} }

-- A hidden value of each type. A userdata, because only that lets plain Lua object to #; `type` tells
-- what it stands for, as in the game. What Lua cannot object to by itself (==, a table key, a test of a
-- hidden boolean) goes through STRICT, which tests/strict.lua puts into the addon's source.
local TYPES = {}
-- Every breach is also written down, because the addon catches its own errors: a caught one costs the
-- player that piece of advice, and every scenario checks at its end that there was none.
M.breaches = {}
local function breach(what)
  M.breaches[#M.breaches + 1] = what .. " a secret value at " .. (debug.traceback("", 3):match("(ClassCoach/[^:]+:%d+)") or "a test")
  error(what .. " a secret value", 3)
end
local function secret(kind)
  local v = newproxy(true)
  local traps = getmetatable(v)
  traps.__tostring = function() return "SECRET" end
  for name, what in pairs({ __lt = "compared", __le = "compared", __add = "did arithmetic on", __sub = "did arithmetic on", __mul = "did arithmetic on",
    __div = "did arithmetic on", __mod = "did arithmetic on", __unm = "did arithmetic on", __index = "indexed", __newindex = "indexed", __call = "called", __len = "measured" }) do
    traps[name] = function() breach(what) end
  end
  TYPES[v] = kind
  return v
end
local SECRET, SECRET_TEXT, SECRET_FLAG = secret("number"), secret("string"), secret("boolean")
local SECRETS = { number = SECRET, string = SECRET_TEXT, boolean = SECRET_FLAG }
M.SECRET, M.SECRETS = SECRET, SECRETS
local function isSecret(v) return TYPES[v] ~= nil end   -- STRICT's own: a test may take the global away
issecretvalue = isSecret
local luaType = type
function type(...)
  local v = ...
  return TYPES[v] or luaType(...)
end
-- The addon's code calls these on nearly every line, so they were half of the time of the whole suite:
-- they look a value up once and call nothing. (Reading a table at nil is fine in Lua and gives nil.)
STRICT = {}
function STRICT.eq(a, b)
  local hiddenA, hiddenB = TYPES[a], TYPES[b]
  if (hiddenA or hiddenB) and (hiddenA or luaType(a)) == (hiddenB or luaType(b)) then breach("compared") end
  return a == b
end
function STRICT.ne(a, b)
  local hiddenA, hiddenB = TYPES[a], TYPES[b]
  if (hiddenA or hiddenB) and (hiddenA or luaType(a)) == (hiddenB or luaType(b)) then breach("compared") end
  return a ~= b
end
function STRICT.key(v) if TYPES[v] then breach("used as a table key") end return v end
function STRICT.truth(v) if v == SECRET_FLAG then breach("tested") end return v end

M.now = 1000
function GetTime() return M.now end
date = os.date
function time() return 1766800000 + M.now end
M.printed = {}
function print(...)
  local parts = {}
  for i = 1, select("#", ...) do parts[#parts + 1] = tostring(select(i, ...)) end
  M.printed[#M.printed + 1] = table.concat(parts, " ")
end

-- The player -------------------------------------------------------------
local P = {}
M.P = P
function M.player(t)
  for k in pairs(P) do P[k] = nil end
  P.class = t.class; P.className = t.className; P.level = t.level or 10
  P.powerType, P.ownPower = t.powerType or 0, t.powerType or 0
  P.mana, P.maxMana = t.mana or 300, t.maxMana or 300
  P.manaToo = t.manaToo            -- a Druid: his mana is still there in a form
  P.power = t.power or {}          -- { [1] = rage, [3] = energy }
  P.combat = false
  P.buffs, P.mainHand, P.totems, P.items, P.equipped = {}, false, {}, {}, t.equipped or {}
  P.target = nil
  P.spells = t.spells or {}        -- id -> { name, cost }
  P.book = t.book or {}            -- list of ids in the spellbook (all ranks)
  P.cooldowns = {}
  P.actions, P.bindings, P.moreKeys = t.actions or {}, t.bindings or {}, {}
  P.pet = t.pet                    -- nil = no pet, else { dead = bool }
  P.health, P.maxHealth = t.health or 200, t.maxHealth or 200
  P.knownIds = {}
  for _, id in ipairs(P.book) do P.knownIds[id] = true end
  if M.forms then M.forms({}); M.mainBar(nil) end   -- the last character's stance bar
end

local function secretOf(v) return SECRETS[type(v)] or SECRET end
local function hidden(v) if P.combat then return secretOf(v) end return v end

-- Who a unit token stands for. P.plates = { nameplate1 = enemy }: the enemies with a nameplate on screen.
-- P.party = { { class, level, role = "TANK", buffs, guid, away, dead } ... }; the same tables can be P.target.
local function unitOf(u)
  if u == "player" then return P end
  if u == "target" then return P.target end
  if u == "pet" then return P.pet end
  local i = type(u) == "string" and u:match("^party(%d)$")
  if i then return P.party and P.party[tonumber(i)] end
  return P.plates and P.plates[u]
end
local function isMember(who) for _, m in ipairs(P.party or {}) do if m == who then return true end end return false end
function UnitClass(u)
  if u == "player" then return P.className, P.class end
  local who = unitOf(u)
  if who and who.class then return who.class:sub(1, 1) .. who.class:sub(2):lower(), who.class end
end
function UnitGroupRolesAssigned(u) local who = unitOf(u); return who and who.role or "NONE" end
function UnitIsConnected(u) local who = unitOf(u); return who ~= nil and not who.away end
function UnitIsVisible(u) local who = unitOf(u); return who ~= nil and not who.away end
function UnitThreatSituation(_, u) local who = unitOf(u); return who and who.threat end   -- nil, or 0 to 3: 2 and 3 are "it attacks you"
function UnitLevel(u) local who = unitOf(u); return who and who.level end
function UnitPowerType() return P.powerType end
-- Mana is hidden out of combat too (the documentation, and Cedric's client).
local function mana(v)
  if M.readable.mana == true or M.readable.mana == "rest" and not P.combat then return v end
  return SECRET
end
function UnitPower(_, kind)
  if kind ~= 0 and kind ~= nil then return P.power[kind] == nil and 0 or M.readable.power and P.power[kind] or SECRET end
  return mana((P.powerType == 0 or P.manaToo) and P.mana or 0)
end
function GetComboPoints(_, u) local who = unitOf(u); return M.readable.points and (who and who.points or 0) or SECRET end
CurveConstants = { ScaleTo100 = "ScaleTo100" }
function UnitPowerPercent() return mana(P.maxMana > 0 and P.mana / P.maxMana * 100 or 0) end
function UnitPowerMax(_, kind)   -- your own maximum is never hidden
  if kind ~= 0 and kind ~= nil then return P.power[kind] and 100 or 0 end
  return (P.powerType == 0 or P.manaToo) and P.maxMana or 0
end
-- Mana per second back outside and inside the five-second rule (hidden in combat, like the rest).
function GetManaRegen() return hidden(P.regenIdle or 3), hidden(P.regenCasting or 0) end
-- What comes back of what you fight with now: energy as a cat, nothing as a bear (Camelot/PaperDollFrame.lua).
function GetPowerRegen()
  if P.powerType == 3 then return hidden(10), hidden(10) elseif P.powerType ~= 0 then return hidden(0), hidden(0) end
  return GetManaRegen()
end
-- P.target.fighting: somebody (the tank) already has it in a fight
function UnitAffectingCombat(u)
  if u == "player" then return P.combat or P.combatLingers == true end
  local who = unitOf(u)
  return who ~= nil and (who.fighting == true or (u == "target" and P.combat))
end
function InCombatLockdown() return P.combat end
function IsInRaid() return P.raid == true end
function IsInGroup() return P.group == true or P.party ~= nil end
function UnitExists(u) return unitOf(u) ~= nil end
function UnitHealth(u)
  if u == "player" and M.readable.health then return P.health end
  if unitOf(u) then return SECRET end
end
-- What the game draws from your health: M.healthCurve is the curve that was asked for.
C_CurveUtil = { CreateCurve = function()
  return { points = {}, SetType = function(self, kind) self.kind = kind end, AddPoint = function(self, x, y) self.points[#self.points + 1] = { x, y } end }
end }
function UnitHealthPercent(u, _, curve)
  assert(not M.healthRefused, "refused")
  if u == "player" then M.healthCurve = curve return SECRET end
end
function UnitHealthMax(u) if u == "player" then return P.maxHealth end end
function UnitCanAttack(_, u) local who = unitOf(u); return who ~= nil and who.hostile == true end
-- P.target.tapped: somebody outside your group hit it first. P.target.grey: no XP for you.
function UnitIsTapDenied(u) local who = unitOf(u); return who ~= nil and who.tapped == true end
function UnitPlayerControlled(u) local who = unitOf(u); return who ~= nil and (who == P or who == P.pet or who.player == true or isMember(who)) end
C_PlayerInfo = { GetContentDifficultyCreatureForPlayer = function(u) local who = unitOf(u); return who and (who.grey and 0 or 2) end }
function UnitIsDead(u) local who = unitOf(u); return who ~= nil and who.dead == true end
-- You: P.dead, P.ghost, P.taxi. M.readable.life = false: the game does not say.
local function ofYou(v) if M.readable.life == false then return SECRET_FLAG end return v == true end
function UnitIsDeadOrGhost(u) return u == "player" and ofYou(P.dead or P.ghost) or u ~= "player" and UnitIsDead(u) end
function UnitIsGhost(u) return u == "player" and ofYou(P.ghost) end
function UnitIsFeignDeath(u) return u == "player" and P.feign == true end
-- P.selfRes = { { name, canUse } }: a Soulstone or Reincarnation. Without one the client answers an empty list.
C_DeathInfo = { GetSelfResurrectOptions = function() return P.dead and P.selfRes or {} end }
-- P.instance: true (a dungeon), or "raid", "pvp", "arena"
function IsInInstance() return P.instance ~= nil and P.instance ~= false, P.instance == true and "party" or P.instance or "none" end
function UnitOnTaxi(u) return u == "player" and ofYou(P.taxi) end
-- Who an enemy is. Your group and other players are never hidden.
local function identity(who, v, always)
  if who == P or who.player or isMember(who) or M.readable.identity then return v end
  if P.instance or (P.combat and not always) then return SECRET_TEXT end
  return v
end
function UnitName(u)
  local who = unitOf(u)
  if who then return identity(who, who == P and "Marida" or who.name), who.realm end
end
function UnitIsPlayer(u) local who = unitOf(u); return who ~= nil and (who == P or who.player == true or isMember(who)) end
C_UI = { Reload = function() M.reloaded = (M.reloaded or 0) + 1 end }
C_AddOns = C_AddOns or {}
-- Other addons this player has: P.addons = { Bartender4 = true }
C_AddOns.IsAddOnLoaded = function(name) local on = P.addons ~= nil and P.addons[name] == true; return on, on end
C_AddOns.GetAddOnMetadata = function(addon, field) if addon == "ClassCoach" and field == "Version" then return "test" end end
function UnitGUID(u)
  local who = unitOf(u)
  if who then return identity(who, who.guid, true) end
end
-- Journey: XP, rested XP, talents, gear, bags
function UnitXP() return P.xp or 0 end
function UnitXPMax() return P.xpMax or 1000 end
function GetXPExhaustion() return P.rested end
function IsResting() return P.resting or false end
-- Talents live in Forever's traits system: one tree per class, holding every talent of its three
-- specs. P.tree = { { name, max, rank, staged } ... }; without it the game has nothing to say yet.
C_ClassTalents = {
  GetActiveConfigID = function() return 1 end,
  HasUnspentTalentPoints = function() return (P.talentPoints or 0) > 0 end,
  GetLastSelectedSavedConfigID = function(spec) M.learnLog[#M.learnLog + 1] = "saved config for spec " .. tostring(spec); return 5 end,
  -- Applies what was staged, as the talent window's Apply button does.
  CommitConfig = function(saved)
    M.learnLog[#M.learnLog + 1] = "commit " .. tostring(saved)
    if M.refuseCommit then return false end
    for _, t in ipairs(P.tree or {}) do
      if t.staged then
        P.talentPoints = math.max(0, (P.talentPoints or 0) - (t.staged - (t.rank or 0)))
        t.rank, t.staged = t.staged, nil
      end
    end
    return true
  end,
}
M.learnLog = {}
PlayerUtil = { GetCurrentSpecID = function() return 265 end }
C_Traits = {
  GetConfigInfo = function() return { treeIDs = { 77 } } end,
  GetTreeNodes = function()
    local nodes = {}
    for k = 1, #(P.tree or {}) do nodes[k] = 7000 + k end
    return nodes
  end,
  GetNodeInfo = function(_, node)
    local t = P.tree and P.tree[node - 7000]
    if not t then return nil end
    return { ID = node, ranksPurchased = t.rank or 0, currentRank = t.staged or t.rank or 0, maxRanks = t.max or 5,
      entryIDs = { node + 1000 }, isVisible = t.hidden ~= true }
  end,
  GetEntryInfo = function(_, entry) return { definitionID = entry + 1000 } end,
  GetDefinitionInfo = function(definition)
    local t = P.tree and P.tree[definition - 9000]
    if not t then return nil end
    M.names[definition + 10000] = t.name
    return { spellID = definition + 10000 }
  end,
  ConfigHasStagedChanges = function()
    for _, t in ipairs(P.tree or {}) do if t.staged then return true end end
    return false
  end,
  CanPurchaseRank = function(_, node)
    local t = P.tree and P.tree[node - 7000]
    return t ~= nil and (t.staged or t.rank or 0) < (t.max or 5) and (P.talentPoints or 0) > 0
  end,
  PurchaseRank = function(_, node)
    local t = P.tree and P.tree[node - 7000]
    if not t or (P.talentPoints or 0) <= 0 then return false end
    t.staged = (t.staged or t.rank or 0) + 1
    M.learnLog[#M.learnLog + 1] = "stage " .. t.name
    return true
  end,
  RollbackConfig = function()
    for _, t in ipairs(P.tree or {}) do t.staged = nil end
    M.learnLog[#M.learnLog + 1] = "rollback"
    return true
  end,
  GetTreeCurrencyInfo = function()
    if P.noTalentCount then return {} end
    return { { quantity = P.talentPoints or 0, spent = 0 } }
  end,
}
-- Legacy points: three more trees, each with a config of its own. P.legacy = { earned, ranks = { [node] = n },
-- clicked = { [node] = n } (not applied), activeIsApplied = true (activeRank leaves the clicks out; nobody has seen
-- which of the two the client does), done = { [achievement] = true } }; without it the account has no
-- point yet: the level is 0 and there is no config. The unlock rules are the client's (TraitCond and
-- TraitEdge, build 1.60.1.71619): { tree, ranks, points needed in the tree, the perk that must be full }.
local LEGACY = {
  [110290] = { 1187, 5, 0 }, [110291] = { 1187, 5, 0 }, [110286] = { 1187, 2, 5 }, [110292] = { 1187, 3, 5, 110291 }, [110289] = { 1187, 5, 5 },
  [110293] = { 1187, 2, 5 }, [110284] = { 1187, 1, 10, 110286 },
  [110301] = { 1188, 5, 0 }, [110296] = { 1188, 5, 0 }, [110298] = { 1188, 5, 5, 110301 }, [110304] = { 1188, 3, 5 }, [110303] = { 1188, 2, 5 },
  [110305] = { 1188, 2, 5 }, [110300] = { 1188, 1, 10, 110304 },
  [110313] = { 1189, 3, 0 }, [110315] = { 1189, 2, 0 }, [110318] = { 1189, 5, 0 }, [110319] = { 1189, 5, 5 }, [110314] = { 1189, 5, 5 },
  [110316] = { 1189, 2, 5, 110313 }, [110309] = { 1189, 1, 10, 110315 },
}
M.LEGACY = LEGACY
local LEGACY_CONFIG = 500000   -- + the tree's number
local function legacyRank(node, clicked) local l = P.legacy; return l.ranks[node] or 0, (l.ranks[node] or 0) + (clicked and l.clicked and l.clicked[node] or 0) end
local function legacySpent(tree, clicked)
  local all, inTree = 0, 0
  for node, rule in pairs(LEGACY) do
    local n = select(2, legacyRank(node, clicked))
    all = all + n
    if rule[1] == tree then inTree = inTree + n end
  end
  return all, inTree
end
C_MajorFactions = { GetCurrentRenownLevel = function(faction) return faction == 2802 and P.legacy and P.legacy.earned or 0 end }
C_Traits.GetConfigIDByTreeID = function(tree)
  if P.legacy and tree >= 1187 and tree <= 1189 then return LEGACY_CONFIG + tree end
end
local function legacyPoints(tree, clicked)
  local all, inTree = legacySpent(tree, clicked)
  return { { traitCurrencyID = 4225, quantity = math.min(P.legacy.earned, 16) - all, maxQuantity = 16, spent = all, spentInTree = inTree } }
end
local talentStaged = C_Traits.ConfigHasStagedChanges
C_Traits.ConfigHasStagedChanges = function(config)
  if config < LEGACY_CONFIG then return talentStaged(config) end
  for node in pairs(P.legacy and P.legacy.clicked or {}) do if LEGACY[node][1] == config - LEGACY_CONFIG then return true end end
  return false
end
local talentNode, talentPoints = C_Traits.GetNodeInfo, C_Traits.GetTreeCurrencyInfo
C_Traits.GetNodeInfo = function(config, node)
  local rule = LEGACY[node]
  if not rule then return talentNode(config, node) end
  if not P.legacy or config ~= LEGACY_CONFIG + rule[1] then return nil end
  local bought, now = legacyRank(node, true)
  local points = legacyPoints(rule[1], true)[1]
  local open = points.spentInTree >= rule[3] and (not rule[4] or select(2, legacyRank(rule[4], true)) >= LEGACY[rule[4]][2])
  return { ID = node, activeRank = P.legacy.activeIsApplied and bought or now, currentRank = now, ranksPurchased = now, maxRanks = rule[2], isVisible = true, isAvailable = open,
    canPurchaseRank = open and now < rule[2] and points.quantity > 0, entryIDs = { node + 1000 } }
end
C_Traits.GetTreeCurrencyInfo = function(config, tree, withoutClicks)
  if tree >= 1187 and tree <= 1189 then return P.legacy and config == LEGACY_CONFIG + tree and legacyPoints(tree, not withoutClicks) or {} end
  return talentPoints(config, tree, withoutClicks)
end
-- id, name, points, completed (by any character of the account), month, day, year, description, ..., wasEarnedByMe
function GetAchievementInfo(id)
  local done = P.legacy ~= nil and P.legacy.done ~= nil and P.legacy.done[id] == true
  return id, "Challenge " .. id, 0, done, nil, nil, nil, "", 0, 0, "Earn 1 Legacy Point.", false, done
end
C_GameRules = C_GameRules or {}
C_GameRules.IsHardcoreActive = function() return P.hardcore == true end
C_CVar = {
  SetCVar = function(name, value) M.cvars[name] = value end,
  GetCVar = function(name) return M.cvars[name] end,
}
M.cvars = { enableMouseoverCast = "0" }
-- The keys to hold, as chosen in the options; these are the ones the client starts with (Bindings_Camelot.xml).
M.held = { SELFCAST = "ALT", MOUSEOVERCAST = "NONE", FOCUSCAST = "NONE" }
function GetModifiedClick(action) return M.held[action] or "NONE" end
-- This is the Forever client: its project id, and no functions from other versions.
WOW_PROJECT_MAINLINE, WOW_PROJECT_CLASSIC, WOW_PROJECT_CAMELOT = 1, 2, 23
WOW_PROJECT_ID = WOW_PROJECT_CAMELOT
function GetInventoryItemBroken(_, slot) return P.broken ~= nil and P.broken[slot] == true end
function GetInventoryItemDurability(slot) if slot == 16 and P.durability then return P.durability, 100 end end
-- P.bag = { { id, count, class, sub, use } }: bag 0 holds everything
C_Container = {
  -- P.bagFree = { [1] = { free, family } }: bags of a kind; family 0 takes everything
  GetContainerNumFreeSlots = function(bag)
    if bag == 0 then return P.freeSlots or 10, 0 end
    local own = P.bagFree and P.bagFree[bag]
    if own then return own[1], own[2] end
    return 0, 0
  end,
  GetContainerNumSlots = function(bag) if bag == 0 then return #(P.bag or {}) end return P.bagSizes and P.bagSizes[bag] or 6 end,
  GetContainerItemInfo = function(bag, slot)
    local it = bag == 0 and P.bag and P.bag[slot]
    if it then return { itemID = it.id, stackCount = it.count, hyperlink = "item:" .. it.id } end
  end,
}
function UnitCreatureFamily(u) if u == "pet" and P.pet then return P.pet.family, P.pet.familyId end end   -- yours, so never hidden
function UnitIsUnit(a, b) return unitOf(a) ~= nil and rawequal(unitOf(a), unitOf(b)) end

-- Macros
M.macros = {}
-- Your own macros are numbered from 121 on, after the account's; M.macros counts from 1, and the tests use that.
local OWN_FROM = 120
local function macroAt(i) return M.macros[i > OWN_FROM and i - OWN_FROM or i] end
function GetMacroIndexByName(name) for i, m in ipairs(M.macros) do if m.name == name then return i end end return 0 end
function GetMacroBody(i) return macroAt(i) and macroAt(i).body end
function GetMacroInfo(i) return macroAt(i) and macroAt(i).name end
function GetNumMacros() return 0, #M.macros end
function CreateMacro(name, icon, body, perChar)
  assert(not P.combat, "macros cannot be made in combat")
  M.macros[#M.macros + 1] = { name = name, icon = icon, body = body, perChar = perChar }
  return #M.macros
end
function EditMacro(i, name, icon, body)
  assert(not P.combat, "macros cannot be changed in combat")
  M.macros[i].name, M.macros[i].body = name, body
  return i
end

C_SpellBook = {
  IsSpellKnown = function(id) return P.spells[id] ~= nil and P.knownIds and P.knownIds[id] or false end,
  GetNumSpellBookSkillLines = function() return 1 end,
  GetSpellBookItemTexture = function(i) local id = P.book[i]; return id and P.bookIcons and P.bookIcons[id] end,
  GetSpellBookSkillLineInfo = function() return { itemIndexOffset = 0, numSpellBookItems = #P.book } end,
  GetSpellBookItemInfo = function(i)
    local id = P.book[i]
    return id and { spellID = id, name = P.spells[id].name, isPassive = false, iconID = P.bookIcons and P.bookIcons[id] } or nil
  end,
}
-- Your own cast is never hidden. P.cast, P.channel = { id, from, ends, name } (times as GetTime gives them)
local function underWay(c) return c and M.now >= c.from and M.now < c.ends and (c.name or P.spells[c.id].name) end
-- P.target.casts = "cast" or "channel": then all is hidden but the number of its cast bar.
function UnitCastingInfo(u)
  if u == "target" and P.target and P.target.casts == "cast" then return SECRET_TEXT, SECRET_TEXT, SECRET, SECRET, SECRET, false, SECRET_TEXT, SECRET_FLAG, SECRET, 9, 0 end
  local c = u == "player" and P.cast
  local name = underWay(c)
  if name then return name, name, 136000 + c.id % 1000, c.from * 1000, c.ends * 1000, false, "cast-guid", false, c.id, 7, 0 end
end
function UnitChannelInfo(u)
  if u == "target" and P.target and P.target.casts == "channel" then return SECRET_TEXT, SECRET_TEXT, SECRET, SECRET, SECRET, false, SECRET_FLAG, SECRET, false, 0, 9 end
  local c = u == "player" and P.channel
  local name = underWay(c)
  if name then return name, name, 136000 + c.id % 1000, c.from * 1000, c.ends * 1000, false, false, c.id, false, 0, 7 end
end
-- Stances and forms. M.forms({ { id = 2457, bar = 1 }, { id = 768, bar = 1, power = 3 } }): each with its own
-- set of the main bar (bar) and what it fights with (power); the game shows them on the stance bar.
-- M.shape(2) takes the second, M.shape(nil) none; M.stealth(true, bar) hides you.
function M.forms(list)
  P.forms = list
  for i = 1, 10 do M.gameFrames["StanceButton" .. i].shown = list[i] ~= nil end
end
function M.mainBar(bar)
  P.bonusBar = bar
  for i = 1, 12 do M.gameFrames["ActionButton" .. i].action = (bar and (5 + bar) * 12 or 0) + i end
end
function M.shape(i)
  local form = i and P.forms[i] or {}
  P.form, P.powerType = i, form.power or P.ownPower
  M.mainBar(form.bar)
  M.fire("UPDATE_SHAPESHIFT_FORM"); M.fire("UPDATE_BONUS_ACTIONBAR")
end
function M.stealth(on, bar)
  P.stealthed = on == true
  M.mainBar(on and bar or nil)
  M.fire("UPDATE_STEALTH"); M.fire("UPDATE_BONUS_ACTIONBAR")
end
function IsStealthed() return P.stealthed == true end
function GetNumShapeshiftForms() return #(P.forms or {}) end
function GetShapeshiftFormInfo(i)
  local form = P.forms and P.forms[i]
  if form then return "Interface\\Icons\\form", M.readable.forms == false and SECRET_FLAG or i == P.form, true, form.id end
end
C_SpellActivationOverlay = { IsSpellOverlayed = function(id) return P.lit ~= nil and P.lit[id] == true end }
C_PetInfo = { GetPetHappiness = function() if P.pet and P.pet.happy then return P.pet.happy, 100, 0 end end }

-- What a spell of P.spells may say about itself besides name, cost (mana), cast, range and text:
--   rage, energy   what else it costs        form = { 1, 2 }   only in these of M.forms
--   stealth = true                           points = true     a finishing move
local function resource(s)
  if s.rage then return 1, s.rage end
  if s.energy then return 3, s.energy end
end
C_Spell = {
  IsCurrentSpell = function(id) return P.queued == id or P.cast ~= nil and P.cast.id == id and underWay(P.cast) ~= nil end,
  GetSpellInfo = function(id) local s = P.spells[id]; return s and { name = s.name, spellID = id, castTime = (s.cast or 0) * 1000, minRange = s.minRange or 0, maxRange = s.range or 0 } end,
  -- P.target.yards: how far away it is. nil: the game cannot say (as for a spell without a range).
  IsSpellInRange = function(id)
    local s = P.spells[id]
    if P.target and P.target.yards and s and s.range then return P.target.yards <= s.range and P.target.yards >= (s.minRange or 0) end
  end,
  IsAutoRepeatSpell = function(id) return P.repeating == id end,
  PickupSpell = function(id) M.cursor = P.spells[id] and { spell = id } or M.cursor end,   -- not a spell you do not have
  GetSpellDescription = function(id) return P.spells[id] and P.spells[id].text end,
  GetSpellName = function(id) return P.spells[id] and P.spells[id].name or M.names[id] end,
  GetSpellTexture = function(id) return "Interface\\Icons\\spell_" .. id end,
  GetSpellPowerCost = function(id)
    local s = P.spells[id]
    if not s then return {} end
    local costs, kind, amount = { { type = 0, cost = P.free and 0 or s.cost or 0 } }, resource(s)   -- P.free: the next cast takes no mana (Clearcasting)
    if kind then costs[2] = { type = kind, cost = amount } end
    return costs
  end,
  IsSpellUsable = function(id)
    local s = P.spells[id]
    if not s or not (P.knownIds and P.knownIds[id]) then return false, false end
    if P.unusable and P.unusable[id] then return false, false end   -- the game says no (Hammer of Wrath above 20%)
    if s.form then
      local right = false
      for _, i in ipairs(s.form) do right = right or i == P.form end
      if not right then return false, false end
    end
    if s.stealth and not P.stealthed then return false, false end
    if s.points and (not P.target or (P.target.points or 0) == 0) then return false, false end
    local kind, amount = resource(s)
    local short = not P.free and (s.cost or 0) > P.mana or kind ~= nil and amount > (P.power[kind] or 0)
    return not short, short
  end,
  -- P.locked: an enemy took your spells from you: true (a stun: all of them), or { [id] = true } (a silence)
  GetSpellLossOfControlCooldownInfo = function(id)
    return P.spells[id] and { isActive = P.locked == true or P.locked ~= nil and P.locked[id] == true, startTime = hidden(0), duration = hidden(0) } or nil
  end,
  GetSpellCooldown = function(id)
    local untilTime = P.cooldowns[id]
    local own = untilTime ~= nil and M.now < untilTime
    -- The global cooldown as Forever reports it in a fight: active, times hidden, and
    -- isOnGCD only to be trusted inside a SPELL_UPDATE_COOLDOWN event (outside it: M.gcdFlag, nil).
    -- WoW Forever may not know the game's "global cooldown" spell at all ("Returns nil if spell is not found")
    if id == 61304 and M.noGcdSpell then return nil end
    if not own and M.gcdUntil and M.now < M.gcdUntil then
      return { isActive = true, isOnGCD = M.cooldownEvent or M.gcdFlag, startTime = hidden(M.gcdUntil - 1.5), duration = hidden(1.5) }
    end
    if id == 61304 then return { isActive = false, isOnGCD = false, startTime = 0, duration = 0 } end
    if M.cooldownEvent then return { isActive = own, isOnGCD = false } end
    return { isActive = own, isOnGCD = M.gcdFlag }
  end,
}
M.names = { [430] = "Drink", [433] = "Food", [439] = "Healing Potion", [437] = "Restore Mana",
  [19705] = "Well Fed", [1243969] = "Well Fed XP Boost", [429959] = "Well-Rested", [1229741] = "Camp Benefits", [20217] = "Blessing of Kings", [1126] = "Mark of the Wild",
  [19740] = "Blessing of Might", [8076] = "Strength of Earth", [1459] = "Arcane Intellect", [24907] = "Moonkin Aura", [19742] = "Blessing of Wisdom",
  [1243] = "Power Word: Fortitude", [14752] = "Divine Spirit" }
-- The frame of a nameplate carries its unit as `unitToken` (Blizzard_NamePlateBase.lua).
C_NamePlate = { GetNamePlates = function()
  local list = {}
  for token in pairs(P.plates or {}) do list[#list + 1] = { unitToken = token } end
  return list
end }
-- An enemy's nameplate appears (walks up to you) or goes.
function M.plate(token, enemy)
  P.plates = P.plates or {}
  P.plates[token] = enemy
  M.fire(enemy and "NAME_PLATE_UNIT_ADDED" or "NAME_PLATE_UNIT_REMOVED", token)
end
-- 0 = never hidden, 1 = always, 2 = it depends (Enum.SecrecyLevel). M.secrecy = { power = { [4] = 0 }, spell = { [id] = 0 } }
M.secrecy = { power = {}, spell = {} }
local function spellSecrecy(id) return M.secrecy.spell[id] or 2 end
C_Secrets = {
  ShouldAurasBeSecret = function() return P.combat end,
  HasSecretRestrictions = function() return true end,
  GetPowerTypeSecrecy = function(kind) return M.secrecy.power[kind] or 1 end,
  GetSpellAuraSecrecy = spellSecrecy, GetSpellCastSecrecy = spellSecrecy, GetSpellCooldownSecrecy = spellSecrecy,
}
-- P.buffs = { [name] = true, or { left = seconds, lasts = seconds, spell = id, from = "party1", or false: out of sight } }
C_UnitAuras = {
  GetAuraDataByIndex = function(u, i)
    assert(not P.combat, "aura data cannot be read in combat")   -- RequiresUnitAuraAccess, failure mode "Error"
    local who, list = unitOf(u), {}
    for name in pairs(who and who.buffs or {}) do list[#list + 1] = name end
    table.sort(list)
    local name = list[i]
    if not name then return nil end
    local b = who.buffs[name]
    if b == true then b = {} end
    if b.left then b.ends = b.ends or M.now + b.left end
    return { name = name, expirationTime = b.ends or 0, duration = b.lasts or b.left or 0, applications = 0, spellId = b.spell,
      sourceUnit = b.from == nil and "player" or b.from or nil }
  end,
}
-- P.totems[slot] = true, or { from, lasts }: then the game also says how long it stands; "slot": the element has one, and nothing stands in it
function GetTotemInfo(slot)
  local t = P.totems[slot]
  if t == "slot" then return hidden(true), "", hidden(0), hidden(0) end
  if type(t) == "table" then
    if M.now >= t.from + t.lasts then return hidden(false), "", hidden(0), hidden(0) end
    return hidden(true), "Totem", hidden(t.from), hidden(t.lasts)
  end
  return hidden(t == true)
end
-- The client takes an item's number or its link
local function idOf(item) return tonumber(item) or tonumber(tostring(item):match("item:(%d+)")) or item end
C_Item = {
  GetItemCount = function(id) return P.items[id] or 0 end,   -- by id or by name
  -- P.coldItems: the client just started and has no item data yet
  -- P.itemData[id] = { name, level, min, quality }: an item a test made; without its level that part is not loaded yet
  GetItemInfo = function(id)
    if P.coldItems then return nil end
    id = idOf(id)
    local made = P.itemData and P.itemData[id]
    if made then return made.name, "item:" .. id, made.quality, made.level, made.min end
    for _, it in ipairs(P.bag or {}) do if it.id == id then return it.name or ("item " .. id), "", 1, it.min or 1, it.min or 1 end end
  end,
  GetDetailedItemLevelInfo = function(id)
    local made = not P.coldItems and P.itemData and P.itemData[idOf(id)]
    if made and made.level then return made.level, false, made.level end
  end,
  PickupItem = function(id) M.cursor = { item = id } end,
  GetItemSpell = function(id) if P.coldItems then return nil end for _, it in ipairs(P.bag or {}) do if it.id == id then return it.use end end end,
  -- one entry per enchant layer: the permanent enchant (type 1) and the imbue (type 3)
  GetWeaponEnchantInfo = function(slot)
    if slot ~= 0 and slot ~= 1 then return {} end
    local on = P.mainHand
    if slot == 1 then on = P.offHand end
    return {
      { hasEnchant = P.permanentEnchant == true, timeLeft = 0, charges = 0, enchantType = 1, enchantID = 1 },
      -- P.mainHand, P.offHand: true, or the number of the enchant
      { hasEnchant = on ~= false and on ~= nil, timeLeft = 1800000, charges = 0, enchantType = 3, enchantID = type(on) == "number" and on or 2 },
    }
  end,
  GetItemInfoInstant = function(id)
    for _, it in ipairs(P.bag or {}) do if it.id == id and it.class then return id, "", "", "", 0, it.class, it.sub end end
    local kind = P.itemClass and P.itemClass[id]   -- 2 (a weapon), or { 2, 15 } (a dagger), { 4, 6 } (a shield)
    if kind then return id, "", "", "", 0, type(kind) == "table" and kind[1] or kind, type(kind) == "table" and kind[2] or 0 end
  end,
}
-- What a character always has on, unless a test takes it off (P.equipped[10] = false): chest, waist, legs, feet, wrists, hands, back.
local CLOTHES = { [5] = 90005, [6] = 90006, [7] = 90007, [8] = 90008, [9] = 90009, [10] = 90010, [15] = 90015 }
function GetInventoryItemID(_, slot)
  if P.equipped[slot] == nil then return CLOTHES[slot] end
  return P.equipped[slot] or nil
end
function GetInventoryItemLink(unit, slot)
  local id = GetInventoryItemID(unit, slot)
  return id and "item:" .. tostring(id) or nil
end
-- An action button holds a spell id, or { macro = name }.
function GetActionInfo(slot)
  local a = P.actions[slot]
  if type(a) == "table" and a.item then return "item", a.item end
  if type(a) == "table" then return "macro", GetMacroIndexByName(a.macro) end
  if a then return "spell", a end
end
C_ActionBar = {
  GetActionTexture = function(slot)
    local a = P.actions[slot]
    if type(a) == "number" then return P.barIcons and P.barIcons[a] end
  end,
  GetActionText = function(slot) local a = P.actions[slot]; if type(a) == "table" then return a.macro end end,
  GetActionBarPage = function() return P.page or 1 end,
  SetActionBarPage = function(n) P.page = n end,
  -- P.specialBar = "HasVehicleActionBar": that bar stands in the place of the main one
  HasOverrideActionBar = function() return P.specialBar == "HasOverrideActionBar" end,
  HasVehicleActionBar = function() return P.specialBar == "HasVehicleActionBar" end,
  HasTempShapeshiftActionBar = function() return P.specialBar == "HasTempShapeshiftActionBar" end,
  HasBonusActionBar = function() return P.specialBar == "HasBonusActionBar" or P.bonusBar ~= nil end,
  GetBonusBarIndex = function() return 6 + (P.bonusBar or 0) end,
  GetBonusBarOffset = function() return P.bonusBar or 0 end,
}
Constants = { MacroConsts = { MAX_CHARACTER_MACROS = 30, MAX_ACCOUNT_MACROS = 120 } }
function ClearCursor() M.cursor = nil end
-- A key does one thing: what it did before has no key any more. An action can have more keys: the
-- ones after its first are in P.moreKeys = { [key] = action }, so that a test can still write P.bindings.
function GetBindingAction(key)
  for action, k in pairs(P.bindings) do if k == key then return action end end
  return P.moreKeys[key] or ""
end
function SetBinding(key, action)
  P.moreKeys[key] = nil
  for old, k in pairs(P.bindings) do
    if k == key then
      P.bindings[old] = nil
      for more, its in pairs(P.moreKeys) do if its == old then P.bindings[old], P.moreKeys[more] = more, nil break end end
    end
  end
  if action and P.bindings[action] then P.moreKeys[key] = action elseif action then P.bindings[action] = key end
  return true
end
function PickupMacro(name) if GetMacroIndexByName(name) > 0 then M.cursor = { macro = name } end end
M.mouse = { 0, 0 }
function GetCursorPosition() return M.mouse[1], M.mouse[2] end
function GetCursorInfo()
  local held = M.cursor
  if held then return held.spell and "spell" or held.item and "item" or held.macro and "macro" or "other" end
end
-- The second set of talents: P.talentSet = 2 while it is on, P.talentSets = 2 when it is bought
function GetNumSpecGroups() return P.talentSets or P.talentSet or 1 end
C_SpecializationInfo = { GetActiveSpecGroup = function() return P.talentSet or 1 end }
function PickupAction(slot)
  assert(not P.combat, "the action bar cannot change in combat")
  local a = P.actions[slot]
  M.cursor = a and (type(a) == "table" and a or { spell = a }) or nil
  P.actions[slot] = nil
end
function PlaceAction(slot)
  assert(not P.combat, "the action bar cannot change in combat")
  local held, was = M.cursor, P.actions[slot]
  M.cursor = was and (type(was) == "table" and was or { spell = was }) or nil   -- what was there ends up on the cursor
  if held then P.actions[slot] = held.spell or held end   -- a spell id, { macro = name } or { item = id }
end
function UnitClassification(u) if u == "target" and P.target then return P.target.elite and "elite" or "normal" end end
function UnitCreatureType(u) if u == "target" and P.target then return identity(P.target, P.target.kind), identity(P.target, P.target.kindId) end end
-- Forever's swing timer: nil without a target. In a fight the enemy stands in front of you, unless the test says otherwise.
C_SwingTimer = { IsTargetWithinSwingRange = function()
  if not P.target then return nil end
  if P.target.inMelee == nil then return P.combat end
  return P.target.inMelee
end }
function UnitAttackSpeed(u) if u == "player" then return hidden(P.swingSpeed or 3.6), nil end end
-- The game's talent window: PlayerSpellsFrame.TalentsFrame, one button per talent of P.tree.
function M.talentWindow(open)
  if open == nil then PlayerSpellsFrame = nil return end
  local buttons = {}
  for k = 1, #(P.tree or {}) do
    local node = 7000 + k
    -- like the game: talent buttons sit in a frame drawn at level 1000, far above the window itself
    buttons[k] = { GetNodeID = function() return node end, IsVisible = function() return P.tree[k].hidden ~= true end, node = node,
      GetFrameLevel = function(self) return self.level or 1001 end, GetFrameStrata = function() return "HIGH" end }
  end
  local talents = {
    open = open,
    IsVisible = function(self) return self.open == true end,
    EnumerateAllTalentButtons = function()
      local i = 0
      return function() i = i + 1; return buttons[i] end
    end,
    GetFrameStrata = function() return "HIGH" end,
    GetFrameLevel = function() return 10 end,
    -- where it sits: 860 wide in the middle of a 1365 wide screen, unless a test moves it
    GetLeft = function(self) return self.left or 252 end,
    GetRight = function(self) return self.right or 1112 end,
    GetEffectiveScale = function() return 1 end,
    buttons = buttons,
  }
  PlayerSpellsFrame = { TalentsFrame = talents }
  return talents
end
-- Secure environment
M.drivers = {}
-- A state driver lets the game show, hide or steer a frame by itself. On a frame of the game that would be the addon changing the game's interface.
function RegisterStateDriver(frame, state, conditions)
  local own = false
  for _, f in ipairs(M.frames) do if f == frame then own = true end end
  if not own then
    M.violations[#M.violations + 1] = "a state driver (" .. tostring(state) .. ") on a frame the addon did not make"
    error(M.violations[#M.violations], 2)
  end
  M.drivers[state] = { frame = frame, conditions = conditions }
end
function SaveBindings() end
function GetCurrentBindingSet() return 1 end
-- One mouse click on a secure button, by the client's own rules (SecureTemplates.lua: an addon's button acts on
-- the way down when useOnKeyDown says so, or without that attribute the player's setting). drag: the mouse
-- moves in between. Returns what was cast, in order: { "Corruption" }.
M.mouse = {}
function IsMouseButtonDown(button) return M.mouse[button] == true end
function M.click(b, button, drag)
  local cast = {}
  local function moves(down)
    local wanted = false
    for _, c in ipairs(rawget(b, "clicks") or { "LeftButtonUp" }) do
      wanted = wanted or c == button .. (down and "Down" or "Up") or c == (down and "AnyDown" or "AnyUp")
    end
    local onDown = b:GetAttribute("useOnKeyDown")
    if onDown == nil then onDown = M.cvars.ActionButtonUseKeyDown == "1" end
    local kind = b:GetAttribute("type")
    if wanted and onDown == down and kind then cast[#cast + 1] = b:GetAttribute(kind) end
  end
  M.mouse[button] = true
  moves(true)
  if drag then b.scripts.OnDragStart(b); drag(); b.scripts.OnDragStop(b) end
  M.mouse[button] = nil
  moves(false)
  return cast
end
-- Seven switches, Action Bar 2 first. Bars 2 and 3 are on and the rest is off, unless a test says otherwise: P.bars = { false, true, true }
function GetActionBarToggles()
  local b = P.bars or {}
  return b[1] ~= false, b[2] ~= false, b[3] == true, b[4] == true, b[5] == true, b[6] == true, b[7] == true
end
-- P.professions = { { name, skill, max } }: the first two are the primary ones, as GetProfessions returns them.
function GetProfessions()
  local list = P.professions or {}
  return list[1] and 1 or nil, list[2] and 2 or nil, nil, list[3] and 3 or nil, list[4] and 4 or nil
end
function GetProfessionInfo(i)
  local p = (P.professions or {})[i]
  if p then return p.name, "Interface\\Icons\\Trade_" .. p.name, p.skill, p.max, 0, 0, p.line or 100 + i end
end
function UnitFactionGroup() return P.faction or "Alliance" end
function GetLocale() return P.locale or "enUS" end
function GetMoney() return P.money end   -- in copper; nil: unknown
function GetBindLocation() return P.home or "" end
C_InputInterfaceStyle = { GetCurrentStyle = function() return P.gamepad and 1 or 0 end }
C_MerchantFrame = { IsSellAllJunkEnabled = function() return P.junkButton == true end, GetNumJunkItems = function() return P.junk or 0 end }
-- P.map = its number, P.taxi = { { name, faction, isUndiscovered } }; without P.taxi the map shows no flight points
C_Map = { GetBestMapForUnit = function() return P.map end }
C_TaxiMap = { ShouldMapShowTaxiNodes = function() return P.taxi ~= nil end, GetTaxiNodesForMap = function() return P.taxi or {} end }
function UnitRace() return P.race, P.race end
function CanMerchantRepair() return P.vendorRepairs == true end
function GetBindingKey(b)
  local keys = { P.bindings[b] }
  for key, action in pairs(P.moreKeys) do if action == b then keys[#keys + 1] = key end end
  return unpack(keys)
end
C_Texture = { GetAtlasInfo = function() return not M.noArt and { width = 64, height = 64 } or nil end }   -- M.noArt: a client that lost its art
function GetBuildInfo() return "1.60.1", "99999", "Nov 2026", 16001 end
Enum = { SpellBookSpellBank = { Player = 0 }, LuaCurveType = { Linear = 0, Step = 1 } }

-- Frames ------------------------------------------------------------------
M.frames = {}
-- Which kind of object has which methods, from Blizzard's documentation (tests/fixtures/widgets.lua, written by
-- tools/secrecy.lua). Anything else is nil, as in the game: a method that kind does not have, or a field nobody set.
local PARTS = dofile("tests/fixtures/widgets.lua")
local ANY = "SimpleFrameScriptObjectAPI SimpleObjectAPI SimpleScriptRegionAPI SimpleScriptRegionResizingAPI SimpleAnimatableObjectAPI "
local FRAME, DRAWN = ANY .. "SimpleFrameAPI ", ANY .. "SimpleRegionAPI "
local HAS = {
  Frame = FRAME, Button = FRAME .. "SimpleButtonAPI", StatusBar = FRAME .. "SimpleStatusBarAPI", Slider = FRAME .. "SimpleSliderAPI",
  EditBox = FRAME .. "SimpleEditBoxAPI", ScrollFrame = FRAME .. "SimpleScrollFrameAPI", GameTooltip = FRAME .. "FrameAPITooltip", Cooldown = FRAME .. "FrameAPICooldown",
  Texture = DRAWN .. "SimpleTextureBaseAPI SimpleTextureAPI", MaskTexture = DRAWN .. "SimpleTextureBaseAPI SimpleMaskTextureAPI",
  Line = DRAWN .. "SimpleTextureBaseAPI SimpleLineAPI", FontString = DRAWN .. "SimpleFontStringAPI",
}
for kind, parts in pairs(HAS) do
  local all = {}
  for part in parts:gmatch("%S+") do for name in PARTS[part]:gmatch("%S+") do all[name] = true end end
  HAS[kind] = all
end
-- Not in the documentation, but the client's own code calls them.
for _, name in ipairs({ "SetOwner", "SetText", "AddLine" }) do HAS.GameTooltip[name] = true end
local function nothing() end

-- One table for every widget: a login makes about eighty, and a set of functions for each was most of its cost.
local widget
local METHODS = {
  SetScript = function(self, name, fn) self.scripts[name] = fn end,
  GetScript = function(self, name) return self.scripts[name] end,
  RegisterEvent = function(self, e) self.events[e] = true end,
  RegisterUnitEvent = function(self, e) self.events[e] = true end,
  UnregisterEvent = function(self, e) self.events[e] = nil end,
  CreateTexture = function() return widget("Texture") end,
  CreateFontString = function(self, name, layer, template)
    local fs = widget("FontString")
    rawset(fs, "template", template)
    return fs
  end,
  SetFontObject = function(self, object) rawset(self, "fontObject", object) end,
  GetFont = function() return "Fonts\\FRIZQT__.TTF", 12, "" end,
  CreateMaskTexture = function() return widget("MaskTexture") end,
  CreateLine = function() return widget("Line") end,
  SetFrameLevel = function(self, l) rawset(self, "frameLevel", l) end,
  GetFrameLevel = function(self) return rawget(self, "frameLevel") end,
  GetFrameStrata = function(self) return rawget(self, "strata") end,
  GetThumbTexture = function(self) local t = rawget(self, "thumb") or widget("Texture"); rawset(self, "thumb", t); return t end,
  AddMaskTexture = function(self, mask) rawset(self, "mask", mask) end,
  SetShown = function(self, on) self.shown = on and true or false end,
  SetSize = function(self, w, h) rawset(self, "width", w); rawset(self, "height", h) end,
  SetWidth = function(self, w) rawset(self, "width", w) end,
  SetHeight = function(self, h) rawset(self, "height", h) end,
  GetWidth = function(self) return rawget(self, "width") end,
  GetCenter = function(self) return rawget(self, "cx") or 683, rawget(self, "cy") or 240 end,
  IsVisible = function(self) return self.shown end,
  SetAlpha = function(self, a) rawset(self, "alpha", a) end,
  SetStatusBarColor = function(self, r, g, b) rawset(self, "barColor", { r, g, b }) end,
  SetVertexColor = function(self, r, g, b, a) rawset(self, "color", { r, g, b, a }) end,
  SetText = function(self, t) self.text = t end,
  SetFormattedText = function(self, fmt, v)
    if issecretvalue(v) then self.text, self.secretText = fmt, true else self.text, self.secretText = fmt:format(v), false end
  end,
  SetMinMaxValues = function(self, lo, hi) self.min, self.max = lo, hi end,
  GetText = function(self) return self.text end,
  GetStringHeight = function() return 12 end,
  IsShown = function(self) return self.shown end,
  Show = function(self) self.shown = true end,
  Hide = function(self) self.shown = false end,
  GetPoint = function() return "CENTER", nil, "CENTER", 0, 0 end,
  SetValue = function(self, v) self.value = v end,
  SetTexture = function(self, t) self.texture = t end,
  -- geometry, for panel placement: a test sets .left / .bottom / .top
  GetLeft = function(self) return rawget(self, "left") end,
  GetBottom = function(self) return rawget(self, "bottom") end,
  GetTop = function(self) return rawget(self, "top") end,
  GetHeight = function(self) return rawget(self, "height") end,
  GetScale = function(self) return rawget(self, "scale") or 1 end,
  SetScale = function(self, v) rawset(self, "scale", v) end,
  SetFrameStrata = function(self, v) rawset(self, "strata", v) end,
  EnableMouse = function(self, v) rawset(self, "mouse", v); rawset(self, "mouseClicks", v) end,
  SetMouseClickEnabled = function(self, v) rawset(self, "mouseClicks", v) end,
  SetPoint = function(self, ...) rawset(self, "point", { ... }) end,
  -- secure buttons: attributes may not change in combat, like the real thing
  SetAttribute = function(self, k, v)
    assert(not P.combat, "attributes cannot change in combat")
    if not rawget(self, "attrs") then rawset(self, "attrs", {}) end
    self.attrs[k] = v
  end,
  RegisterForClicks = function(self, ...) rawset(self, "clicks", { ... }) end,
  GetAttribute = function(self, k) local a = rawget(self, "attrs"); return a and a[k] end,
}
local META = {}
for kind, has in pairs(HAS) do
  META[kind] = { __index = function(_, k) if has[k] then return METHODS[k] or nothing end end }
end
function widget(kind)
  local meta = assert(META[kind], "the fake client has no such object yet")
  return setmetatable({ scripts = {}, events = {}, shown = true, text = "" }, meta)
end
M.violations = {}
UIParent = widget("Frame")
UIParent.height = 768
UIParent.name = "UIParent"
-- The whole interface hangs under UIParent: an addon may read it and parent to it, never change it.
for _, method in ipairs({ "Hide", "Show", "SetShown", "SetScale", "SetAlpha", "SetPoint", "ClearAllPoints", "SetAllPoints", "SetParent", "SetSize" }) do
  rawset(UIParent, method, function()
    M.violations[#M.violations + 1] = "the addon used UIParent:" .. method
    error(M.violations[#M.violations], 2)
  end)
end
-- Secure frames (a template starting with "Secure") follow the game's rule: they
-- cannot be made, shown, hidden, moved or resized while a fight is on.
local PROTECTED = { "Show", "Hide", "SetPoint", "ClearAllPoints", "SetSize", "SetScale", "SetShown" }
function CreateFrame(kind, name, parent, template)
  local f = widget(kind)
  f.kind, f.name, f.template = kind, name, template
  if type(template) == "string" and template:find("Secure") then
    assert(not P.combat, "a secure frame cannot be created in combat")
    f.secure = true
    for _, method in ipairs(PROTECTED) do
      local plain = f[method]
      rawset(f, method, function(...)
        assert(not P.combat, method .. " on a secure frame in combat")
        return plain(...)
      end)
    end
  end
  if name then _G[name] = f end
  M.frames[#M.frames + 1] = f
  return f
end

-- The game's own font objects. Forever is not known to have every one, so two are left out on purpose.
for _, name in ipairs({ "GameFontHighlightSmall", "GameFontHighlight", "GameFontHighlightLarge", "GameFontHighlightSmallOutline", "GameFontNormal" }) do
  _G[name] = { name = name, GetFont = function() return "Fonts\\FRIZQT__.TTF", 12, "" end }
end

M.sounds = {}
function PlaySound(id, channel) M.sounds[#M.sounds + 1] = id; return true end
SOUNDKIT = { IG_MAINMENU_OPTION_CHECKBOX_ON = 856, READY_CHECK = 8960 }

-- The game's own bars and buttons. An addon may LOOK at them and anchor its own
-- frames to them. It may never change them: hiding, moving, resizing,
-- re-parenting, fading or writing a field on one of these is how an addon
-- makes a player's action bars vanish. Every such attempt is recorded in
-- M.violations and raises an error, in every scenario.
M.gameFrames = {}
local LOOKS = { IsShown = true, IsVisible = true, GetWidth = true, GetHeight = true, GetFrameStrata = true, GetFrameLevel = true,
  GetName = true, GetParent = true, GetAlpha = true, GetNumPoints = true, GetScale = true, GetEffectiveScale = true, GetCenter = true, GetAttribute = true }
local function violation(text)
  M.violations[#M.violations + 1] = text
  error(text, 3)
end
function M.gameFrame(name, parent, more)
  local state = { name = name, shown = true, alpha = 1, points = 1, width = 45, height = 45, parent = parent, strata = "MEDIUM", level = 2 }
  for k, v in pairs(more or {}) do state[k] = v end
  local proxy
  local function visible(st)
    while st do
      if not st.shown then return false end
      st = st.parent and M.gameFrames[st.parent]
    end
    return true
  end
  local fields = state.fields or {}   -- what else a test lets the addon read (a spellbook's spell, its page)
  local reads = {
    IsShown = function() return state.shown end, IsVisible = function() return visible(state) end,
    GetWidth = function() return state.width end, GetHeight = function() return state.height end,
    GetFrameStrata = function() return state.strata end, GetFrameLevel = function() return state.level end,
    GetName = function() return state.name end, GetParent = function() return state.parent and _G[state.parent] or nil end,
    GetAlpha = function() return state.alpha end, GetNumPoints = function() return state.points end,
    GetScale = function() return 1 end, GetEffectiveScale = function() return 1 end, GetCenter = function() return 683, 384 end,
    GetAttribute = function(_, name) return state.attributes and state.attributes[name] end,
  }
  proxy = setmetatable({}, {
    __index = function(_, k)
      if k == "action" then return state.action end
      if LOOKS[k] then return reads[k] end
      if fields[k] ~= nil then return fields[k] end
      violation(("the addon used %s:%s - the game's bars may be looked at, never changed"):format(name, tostring(k)))
    end,
    __newindex = function(_, k) violation(("the addon wrote the field %s.%s on a frame of the game"):format(name, tostring(k))) end,
  })
  M.gameFrames[name] = state
  _G[name] = proxy
  return state
end
-- What Edit Mode made of a bar (EditModeSystemTemplates.lua): plain fields on its frame.
local function editMode() return { visibility = "Always", numButtonsShowable = 12 } end
M.gameFrame("MainActionBar", "UIParent", { width = 600, fields = editMode() })
for bar, parent in pairs({ ActionButton = "MainActionBar", MultiBarBottomLeftButton = "MultiBarBottomLeft", MultiBarBottomRightButton = "MultiBarBottomRight",
  MultiBarRightButton = "MultiBarRight", MultiBarLeftButton = "MultiBarLeft", MultiBar5Button = "MultiBar5", MultiBar6Button = "MultiBar6", MultiBar7Button = "MultiBar7" }) do
  if parent ~= "MainActionBar" then M.gameFrame(parent, "UIParent", { width = 600, fields = editMode() }) end
  for i = 1, 12 do M.gameFrame(bar .. i, parent) end
end
M.gameFrame("StanceBar", "UIParent", { width = 300 })
for i = 1, 10 do M.gameFrame("StanceButton" .. i, "StanceBar", { shown = false }) end
-- The game's spellbook: PlayerSpellsFrame.SpellBookFrame, its page of spells (PagedSpellsFrame) and,
-- on each, the spell it shows. Look-only, like the bars. names: the spells on the open page.
function M.spellbook(open, names)
  local frames = {}
  for i, name in ipairs(names or {}) do
    M.gameFrame("MockSpellButton" .. i, nil, { width = 36, height = 36, strata = "HIGH", level = 300 })
    M.gameFrame("MockSpellItem" .. i, nil, { fields = { spellBookItemInfo = { name = name }, Button = _G["MockSpellButton" .. i] } })
    frames[i] = _G["MockSpellItem" .. i]
  end
  M.gameFrame("MockSpellPage", nil, { fields = { EnumerateFrames = function()
    local i = 0
    return function() i = i + 1; if frames[i] then return i, frames[i] end end
  end } })
  M.gameFrame("MockSpellBook", nil, { shown = open == true, fields = { PagedSpellsFrame = _G.MockSpellPage } })
  PlayerSpellsFrame = PlayerSpellsFrame or {}
  PlayerSpellsFrame.SpellBookFrame = _G.MockSpellBook
end

-- The game's Legacy window: LegacySystemFrame.TreePage.LegacyTreeTraitPanel, with the buttons of the one tree it
-- shows (1187 to 1189). Look-only, like the bars. Without arguments: not loaded yet. page = "challenges": another tab.
-- One set of buttons for the three trees, as in the game: after a change of tree the same button shows another perk.
local perkOn = {}   -- which perk each button shows now
function M.legacyWindow(open, tree, page)
  if open == nil then LegacySystemFrame = nil return end
  local nodes, buttons = {}, {}
  for node, rule in pairs(LEGACY) do if rule[1] == tree then nodes[#nodes + 1] = node end end
  table.sort(nodes)
  for i, node in ipairs(nodes) do
    if not perkOn[i] then M.gameFrame("MockPerk" .. i, "MockLegacyPanel", { strata = "HIGH", level = 1001, fields = { GetNodeID = function() return perkOn[i] end } }) end
    perkOn[i] = node
    buttons[i] = _G["MockPerk" .. i]
  end
  M.gameFrame("MockLegacyPanel", "MockLegacyPage", { width = 775, height = 550, fields = { GetTalentTreeID = function() return tree end,
    EnumerateAllTalentButtons = function()
      local i = 0
      return function() i = i + 1; return buttons[i] end
    end } })
  M.gameFrame("MockLegacyPage", "LegacySystemFrame", { shown = page ~= "challenges", fields = { LegacyTreeTraitPanel = _G.MockLegacyPanel } })
  M.gameFrame("MockLegacyTab", "LegacySystemFrame", { width = 55 })
  local where = { left = 35, right = 955 }
  M.gameFrame("LegacySystemFrame", "UIParent", { shown = open, width = 920, height = 575, fields = { TreePage = _G.MockLegacyPage, LegacyTreeTab = _G.MockLegacyTab,
    GetLeft = function() return where.left end, GetRight = function() return where.right end } })
  return where
end

function M.fire(event, ...)
  if event == "UNIT_AURA" and P.combat and not M.readable.auras then return M.send(event, SECRET_TEXT, SECRET) end
  if event == "UNIT_COMBAT" then
    local unit, action, text, _, school = ...
    return M.send(event, unit, action, text, SECRET, school)
  end
  M.cooldownEvent = event == "SPELL_UPDATE_COOLDOWN" or nil
  M.send(event, ...)
  M.cooldownEvent = nil
end
function M.send(event, ...)
  for _, f in ipairs(M.frames) do
    if (f.events[event] or event == "ADDON_LOADED") and f.scripts.OnEvent then f.scripts.OnEvent(f, event, ...) end
  end
end

M.timers = {}
C_Timer = {
  After = function(sec, fn) M.timers[#M.timers + 1] = { at = M.now + sec, fn = fn } end,
  NewTicker = function(sec, fn) M.tickers = M.tickers or {}; M.tickers[#M.tickers + 1] = { every = sec, fn = fn } end,
}
-- milliseconds since the client started; a test can make a refresh look slow with M.profileStep
M.clockMs = 0
function debugprofilestop() M.clockMs = M.clockMs + (M.profileStep or 0.5); return M.clockMs end
function M.advance(sec)
  M.now = M.now + sec
  local due, keep = {}, {}
  for _, t in ipairs(M.timers) do if t.at <= M.now then due[#due + 1] = t else keep[#keep + 1] = t end end
  M.timers = keep
  for _, t in ipairs(due) do t.fn() end
end

SlashCmdList = {}
GameTooltip = widget("GameTooltip")

-- The game's own options page: a category, and buttons on it.
M.settings = { buttons = {}, opened = nil }
Settings = {
  RegisterVerticalLayoutCategory = function(name)
    return { name = name, GetID = function() return 77 end }, { AddInitializer = function(_, init) M.settings.buttons[#M.settings.buttons + 1] = init end }
  end,
  RegisterAddOnCategory = function(category) M.settings.category = category end,
  OpenToCategory = function(id) M.settings.opened = id end,
}
function CreateSettingsButtonInitializer(name, text, onClick, tip, searchable)
  assert(searchable ~= nil, "the game asserts on this one")
  return { button = name, text = text, click = onClick }
end

return M
