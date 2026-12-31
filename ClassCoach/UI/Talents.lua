-- Guides you through your build inside the game's own talent window.
--
-- Forever's talent window is PlayerSpellsFrame.TalentsFrame; each talent is a
-- button that knows which talent it shows. The marks on them and the card beside
-- the window come from UI/Guide.lua. This file says what they show, and adds:
--   a dark veil over talents that are not part of your build,
--   on the card, the level each of the next five points comes at, and (when you turn it on) "Learn now".
-- A level-up toast names the talent to take when you get a point.
--
-- A talent is only ever learned when you click "Learn now".
local _, ns = ...

local S, C = ns.Style, ns.Style.COLORS

local VEILS = 80         -- talents dimmed at most

local Talents
Talents = ns.Guide.new({
  name = "Talent", label = "talent window", saved = "talentCardPos",
  window = function()
    local spells = _G.PlayerSpellsFrame
    local talents = type(spells) == "table" and spells.TalentsFrame
    if type(talents) ~= "table" or type(talents.EnumerateAllTalentButtons) ~= "function" then return nil end
    return talents
  end,
  made = function(holder)
    holder.veils = {}
    holder.card.learn = S.button(holder.card, "Learn now")
    S.on(holder.card.learn, "OnClick", function() Talents.learn() end)
  end,
})
ns.Talents = Talents

local function newVeil(holder)
  local v = holder:CreateTexture(nil, "OVERLAY")
  v:SetColorTexture(0, 0, 0, 0.55)
  v:Hide()
  return v
end

-- A veil over every talent that is not part of the build.
local function veil(holder, outside)
  local veiled = 0
  for node in pairs(outside) do
    local button = Talents.buttons[node]
    if button and veiled < VEILS and ns.Guide.visible(button) then
      veiled = veiled + 1
      local v = holder.veils[veiled] or newVeil(holder)
      holder.veils[veiled] = v
      v:ClearAllPoints()
      v:SetPoint("TOPLEFT", button, "TOPLEFT", 3, -3)
      v:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -3, 3)
      v:Show()
    end
  end
  for i = veiled + 1, #holder.veils do holder.veils[i]:Hide() end
  Talents.veiled = veiled
end

local function warning(plan)
  if not plan.readable then return nil end
  if plan.extra == 1 then return "1 of your points is in a talent this build never takes." end
  if plan.extra > 0 then return ("%d of your points are in talents this build never takes."):format(plan.extra) end
  if plan.ahead == 1 then return "1 of your points is in a talent this build takes later." end
  if plan.ahead > 0 then return ("%d of your points are in talents this build takes later."):format(plan.ahead) end
end

local function nextLine(plan)
  local step = Talents.nextStep
  if not plan.readable then return "The coach cannot read your talents, so nothing is marked. It only knows their English names." end
  if not step then return "This build is complete." end
  if not step.known then return "Next: " .. tostring(step.label) .. "  (not in your talent window)" end
  return "Next: " .. ns.Engine.nextTalent(plan)
end

-- What the card says. Its `text` is all of it in one line.
local function cardSays(card, state, db, level)
  local plan, rows = state.plan, {}
  local schedule = plan.readable and ns.Engine.talentSchedule(plan, level, ns.Guide.ROWS, state.unspent) or {}
  for i, e in ipairs(schedule) do
    -- the one word that makes a name too long for the card
    rows[i] = { icon = e.icon, name = #e.name > 26 and e.name:gsub("Specialization$", "Spec.") or e.name, detail = ns.Engine.describeTalentRow(e),
      due = e.due, unknown = not e.known }
  end
  local line, warn = nextLine(plan), warning(plan)
  card.text = warn and (line .. "  " .. warn) or line
  -- Learn now: only when you turned it on, out of combat, with a point to spend on the talent that is next
  local first = schedule[1]
  local points = type(state.unspent) == "number" and state.unspent or 0
  local canLearn = db.learnNow == true and points > 0 and first and first.due and first.known and first.node and not ns.API.inCombat()
  if canLearn then card.learn.label:SetText("Learn " .. first.name) end
  card.learn.node = canLearn and first.node or nil
  card.learn:SetShown(canLearn and true or false)
  return { title = tostring(state.build and state.build.name or "your build"),
    about = state.how == "auto" and "The build that fits your talents best" or "Your build",
    taken = plan.taken or 0, total = #plan.steps, progress = ("%d of %d points"):format(plan.taken or 0, #plan.steps),
    rows = rows, line = warn or #rows == 0 and line or nil, warn = warn ~= nil, foot = canLearn and card.learn or nil }
end

-- state = { build = { name }, plan, how, have }, see ClassCoach.lua. Returns true while marks are up.
function Talents.update(state, db, level)
  if not Talents.open() or not state or not state.plan or (db and db.talentMarks == false) then
    Talents.hide()
    return false
  end
  local plan = state.plan
  local holder = Talents.start(db)
  local nextStep = plan.next and plan.steps[plan.next]
  Talents.nextStep = nextStep
  local wanted = {}
  if nextStep and nextStep.known and nextStep.node then
    wanted[1] = { node = nextStep.node, role = "next", text = "Next" }
  end
  for _, up in ipairs(ns.Engine.upcomingTalents(plan, ns.Guide.ROWS - 1)) do
    wanted[#wanted + 1] = { node = up.node, role = "later", text = tostring(up.order) }
  end
  -- the glow means "spend a point here now": with no point to spend, only the Next tag shows
  Talents.mark(wanted, state.unspent == nil or state.unspent > 0)
  veil(holder, plan.readable and ns.Engine.outsideBuild(plan, state.have) or {})
  Talents.show(cardSays(holder.card, state, db, level or 1))
  return true
end

---------------------------------------------------------------------------
-- Learn now (opt-in)
---------------------------------------------------------------------------

local LEARN_SAYS = {
  combat = "Talents can only be learned out of combat.",
  pending = "Your talent window has changes you have not applied. Apply or undo them first.",
  cannot = "The game would not learn that talent now. Click it in the talent window yourself.",
  failed = "The game did not take it. Click the talent in the talent window yourself.",
}

-- The node to learn: the card's button, else the toast's.
function Talents.learn(node)
  node = node or (Talents.holder and Talents.holder.card.learn.node) or Talents.toastNode
  if not node then return nil end
  local result = ns.API.learnTalent(node)
  if Talents.onLearn then Talents.onLearn(result, LEARN_SAYS[result]) end
  return result
end

---------------------------------------------------------------------------
-- The level-up toast
---------------------------------------------------------------------------

local TOAST_SECONDS = 9

local function makeToast()
  local f = CreateFrame("Frame", "ClassCoachToast", UIParent)
  f:SetSize(340, 64)
  f:SetPoint("TOP", UIParent, "TOP", 0, -150)
  f:SetFrameStrata("MEDIUM")
  S.plate(f)
  f.icon = S.icon(f, 40)
  f.icon:SetPoint("LEFT", 14, 0)
  f.kicker = S.text(f, 10, C.muted)
  f.kicker:SetPoint("TOPLEFT", 66, -11)
  f.name = S.text(f, 15, C.accent)
  f.name:SetPoint("TOPLEFT", f.kicker, "BOTTOMLEFT", 0, -3)
  f.name:SetWordWrap(true)
  f.name:SetMaxLines(2)
  f.detail = S.text(f, 10, C.muted)
  f.detail:SetPoint("TOPLEFT", f.name, "BOTTOMLEFT", 0, -3)
  f.learn = S.button(f, "Learn", 70)
  f.learn:SetPoint("RIGHT", -12, 0)
  S.on(f.learn, "OnClick", function()
    local result = Talents.learn(Talents.toastNode)
    if result == "learned" then f:Hide() end
  end)
  f:EnableMouse(true)
  S.on(f, "OnMouseUp", function(self) self:Hide() end)   -- a click anywhere else on it puts it away
  S.on(f, "OnUpdate", function(self)
    local left = (self.untilT or 0) - GetTime()
    if self:IsMouseOver() then self.untilT = GetTime() + 2 return end   -- reading it: keep it
    if left <= 0 then self:Hide() return end
    self:SetAlpha(left < 1 and left or 1)
  end)
  f:Hide()
  return f
end

-- At a level-up with a talent point: which talent to take, with Learn when you turned that on.
-- entry: the first line of Engine.talentSchedule. Returns true when shown.
function Talents.toast(entry, db, level)
  if not entry then return false end
  local f = Talents.toastFrame or makeToast()
  Talents.toastFrame = f
  f.icon.set(entry.icon)
  f.kicker:SetText(("Level %d: a talent point to spend"):format(level))
  f.name:SetText(entry.name)
  f.detail:SetText(("Rank %d of %d in your build"):format(entry.fromRank, entry.max))
  Talents.toastNode = entry.known and entry.due and entry.node or nil
  local learn = db.learnNow == true and Talents.toastNode ~= nil and not ns.API.inCombat()
  f.learn:SetShown(learn)
  -- "Two-Handed Weapon Specialization" needs the whole card, or a second line beside the button
  f.name:SetWidth(learn and 180 or 262)
  f:SetHeight(46 + math.max(18, f.name:GetStringHeight() or 0))
  f.untilT = GetTime() + TOAST_SECONDS
  f:SetAlpha(1)
  f:Show()
  return true
end
