-- PadBank: Shared DRY Settings UI (embedded as Tab 4 AND standalone /pbank settings window),
-- plus Blizzard Options > AddOns launcher.
local _, ns = ...

local Settings = {
  views = {},
  window = nil,
  optionsRegistered = false,
}
ns.Settings = Settings

local WHITE = "Interface\\Buttons\\WHITE8X8"
local WIN_W = 740
local WIN_H = 512
local RIGHT_W = 296

local COLOR = {
  gold    = { 1.00, 0.85, 0.30, 1.00 },
  cream   = { 0.96, 0.92, 0.84, 1.00 },
  muted   = { 0.85, 0.80, 0.70, 1.00 },
  green   = { 0.36, 0.92, 0.42, 1.00 },
  rowBg   = { 0.19, 0.14, 0.09, 0.96 },
  rowHov  = { 0.31, 0.23, 0.10, 0.98 },
  rowBd   = { 0.42, 0.32, 0.18, 1.00 },
  hotBg   = { 0.26, 0.18, 0.09, 0.98 },
  hotBd   = { 0.80, 0.62, 0.28, 1.00 },
  barBg   = { 0.07, 0.05, 0.04, 0.94 },
  barBd   = { 0.36, 0.28, 0.18, 0.95 },
  insetBg = { 0.11, 0.08, 0.05, 0.95 },
  insetBd = { 0.42, 0.32, 0.18, 1.00 },
  pillBg  = { 0.09, 0.07, 0.05, 0.98 },
  pillBd  = { 0.55, 0.43, 0.24, 1.00 },
  ink     = { 0.14, 0.08, 0.02, 1.00 },
  inkRule = { 0.24, 0.15, 0.05, 0.60 },
}
Settings.COLOR = COLOR

local SORT_MODES = { "category", "quality", "native" }
local ANIM_MODES = { "off", "subtle", "full" }

local function setShadow(fs)
  if type(fs) == "table" and type(fs.SetShadowOffset) == "function" then
    fs:SetShadowOffset(1, -1)
    fs:SetShadowColor(0, 0, 0, 0.95)
  end
  return fs
end

local function makeSection(parent, text)
  local row = CreateFrame("Frame", nil, parent)
  row:SetHeight(15)
  row.label = ns.Fonts:Ink(row, "OVERLAY", "NormalSmall")
  row.label:SetPoint("LEFT", 0, 0)
  row.label:SetText(text)
  row.rule = row:CreateTexture(nil, "ARTWORK")
  row.rule:SetColorTexture(unpack(COLOR.inkRule))
  if ns.Compat and ns.Compat.RegisterThemedRule then ns.Compat.RegisterThemedRule(row.rule) end
  row.rule:SetHeight(1)
  row.rule:SetPoint("LEFT", row.label, "RIGHT", 6, 0)
  row.rule:SetPoint("RIGHT", row, "RIGHT", 0, 0)
  return row
end

local function makeWoWButton(parent, w, h, text, onClick)
  local ok, btn = pcall(CreateFrame, "Button", nil, parent, "UIPanelButtonTemplate")
  if not ok or type(btn) ~= "table" then btn = CreateFrame("Button", nil, parent) end
  btn:SetSize(w, h)
  if type(btn.SetText) == "function" then btn:SetText(text or "") end
  ns.Fonts:Button(btn, h <= 22)
  btn:SetScript("OnClick", onClick)
  btn:HookScript("OnMouseDown", function()
    if ns.Compat and ns.Compat.NotifyInputActivity then ns.Compat.NotifyInputActivity(false) end
  end)
  return btn
end

local function setRowHovered(row, hovered)
  if type(row.SetBackdropColor) ~= "function" then return end
  if hovered then
    row:SetBackdropColor(unpack(COLOR.rowHov))
    row:SetBackdropBorderColor(1, 0.85, 0.30, 1)
  else
    row:SetBackdropColor(unpack(row.pbkBaseBg))
    row:SetBackdropBorderColor(unpack(row.pbkBaseBd))
  end
end

local function makeRowButton(parent, height, isHighlight, onClick)
  local ok, btn = pcall(CreateFrame, "Button", nil, parent, "BackdropTemplate")
  if not ok or type(btn) ~= "table" then btn = CreateFrame("Button", nil, parent) end
  btn:SetHeight(height)
  btn.pbkBaseBg = isHighlight and COLOR.hotBg or COLOR.rowBg
  btn.pbkBaseBd = isHighlight and COLOR.hotBd or COLOR.rowBd
  if type(btn.SetBackdrop) == "function" then
    btn:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    btn:SetBackdropColor(unpack(btn.pbkBaseBg))
    btn:SetBackdropBorderColor(unpack(btn.pbkBaseBd))
    if ns.Compat and ns.Compat.RegisterThemedBackdrop then
      ns.Compat.RegisterThemedBackdrop(btn, isHighlight and "hotBg" or "rowBg", isHighlight and "hotBd" or "rowBd", { bgField = "pbkBaseBg", bdField = "pbkBaseBd" })
    end
  end
  btn:SetScript("OnClick", onClick)
  btn:HookScript("OnMouseDown", function()
    if ns.Compat and ns.Compat.NotifyInputActivity then ns.Compat.NotifyInputActivity(false) end
  end)
  btn:SetScript("OnEnter", function(self) setRowHovered(self, true) end)
  btn:SetScript("OnLeave", function(self) setRowHovered(self, false) end)
  return btn
end

local function makeToggleRow(parent, height, isHighlight, labelKey, getVal, setVal)
  local chk
  local function toggleValue()
    setVal(not getVal())
    if chk and type(chk.SetChecked) == "function" then
      chk:SetChecked(getVal() == true)
    end
    ns.Compat.PlaySound("click")
  end

  local row = makeRowButton(parent, height, isHighlight, toggleValue)
  row.label = setShadow(ns.Fonts:String(row, "OVERLAY", "HighlightSmall"))
  row.label:SetPoint("LEFT", 8, 0)
  row.label:SetPoint("RIGHT", -34, 0)
  row.label:SetJustifyH("LEFT")
  row.label:SetMaxLines(1)
  row.label:SetWordWrap(false)
  row.label:SetTextColor(unpack(isHighlight and COLOR.gold or COLOR.cream))

  local chkSz = math.max(18, math.min(22, (height or 24) - 2))
  chk = ns.Compat.CreateCheckButton(row, chkSz)
  chk:SetPoint("RIGHT", row, "RIGHT", -5, 0)
  chk.pbkSkipPad = true
  chk.pbkPadFocus = false
  chk:SetScript("OnClick", toggleValue)
  chk:SetScript("OnMouseDown", function()
    if ns.Compat and ns.Compat.NotifyInputActivity then ns.Compat.NotifyInputActivity(false) end
  end)
  chk:SetScript("OnEnter", function() setRowHovered(row, true) end)
  chk:SetScript("OnLeave", function()
    if not (type(row.IsMouseOver) == "function" and row:IsMouseOver()) then
      setRowHovered(row, false)
    end
  end)
  row:HookScript("OnEnter", function()
    if type(chk.LockHighlight) == "function" then chk:LockHighlight() end
  end)
  row:HookScript("OnLeave", function()
    if type(chk.UnlockHighlight) == "function" then chk:UnlockHighlight() end
  end)
  row.chk = chk

  row.pbkRefresh = function()
    if type(row.SetBackdropColor) == "function" then
      row:SetBackdropColor(unpack(row.pbkBaseBg))
      row:SetBackdropBorderColor(unpack(row.pbkBaseBd))
    end
    row.label:SetText(ns.L(labelKey))
    if type(chk.SetChecked) == "function" then
      chk:SetChecked(getVal() == true)
    end
  end
  return row
end

local function makeStepperRow(parent, height, labelKey, stepFn, formatFn, canStepFn, pillW)
  local row = makeRowButton(parent, height, false, function(_, mouseBtn)
    stepFn(mouseBtn == "RightButton" and -1 or 1)
    ns.Compat.PlaySound("click")
  end)
  row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  local arrSz = math.max(16, math.min(20, (height or 24) - 4))
  local pillH = math.max(15, math.min(18, (height or 24) - 5))

  local nextBtn = ns.Compat.CreateArrowButton(row, "right", arrSz, function()
    stepFn(1)
    ns.Compat.PlaySound("click")
  end)
  nextBtn:SetPoint("RIGHT", row, "RIGHT", -4, 0)
  nextBtn.pbkSkipPad = true
  nextBtn.pbkPadFocus = false

  local okP, pill = pcall(CreateFrame, "Frame", nil, row, "BackdropTemplate")
  if not okP or type(pill) ~= "table" then pill = CreateFrame("Frame", nil, row) end
  pill:SetSize(pillW or 74, pillH)
  pill:SetPoint("RIGHT", nextBtn, "LEFT", -2, 0)
  if type(pill.SetBackdrop) == "function" then
    pill:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    pill:SetBackdropColor(unpack(COLOR.pillBg))
    pill:SetBackdropBorderColor(unpack(COLOR.pillBd))
    if ns.Compat and ns.Compat.RegisterThemedBackdrop then
      ns.Compat.RegisterThemedBackdrop(pill, "pillBg", "pillBd")
    end
  end
  pill.text = setShadow(ns.Fonts:String(pill, "OVERLAY", "HighlightSmall"))
  pill.text:SetPoint("LEFT", 3, 0)
  pill.text:SetPoint("RIGHT", -3, 0)
  pill.text:SetJustifyH("CENTER")
  pill.text:SetMaxLines(1)
  pill.text:SetWordWrap(false)
  pill.text:SetTextColor(unpack(COLOR.gold))
  row.pill = pill

  local prevBtn = ns.Compat.CreateArrowButton(row, "left", arrSz, function()
    stepFn(-1)
    ns.Compat.PlaySound("click")
  end)
  prevBtn:SetPoint("RIGHT", pill, "LEFT", -2, 0)
  prevBtn.pbkSkipPad = true
  prevBtn.pbkPadFocus = false

  for _, ab in ipairs({ prevBtn, nextBtn }) do
    ab:HookScript("OnMouseDown", function()
      if ns.Compat and ns.Compat.NotifyInputActivity then ns.Compat.NotifyInputActivity(false) end
    end)
    ab:HookScript("OnEnter", function() setRowHovered(row, true) end)
    ab:HookScript("OnLeave", function()
      if not (type(row.IsMouseOver) == "function" and row:IsMouseOver()) then
        setRowHovered(row, false)
      end
    end)
  end
  row.prevBtn = prevBtn
  row.nextBtn = nextBtn

  row.label = setShadow(ns.Fonts:String(row, "OVERLAY", "HighlightSmall"))
  row.label:SetPoint("LEFT", 8, 0)
  row.label:SetPoint("RIGHT", prevBtn, "LEFT", -6, 0)
  row.label:SetJustifyH("LEFT")
  row.label:SetMaxLines(1)
  row.label:SetWordWrap(false)
  row.label:SetTextColor(unpack(COLOR.cream))

  row.pbkStepChoice = function(dir)
    stepFn(dir)
    ns.Compat.PlaySound("click")
  end
  row.pbkRefresh = function()
    if type(row.SetBackdropColor) == "function" then
      row:SetBackdropColor(unpack(row.pbkBaseBg))
      row:SetBackdropBorderColor(unpack(row.pbkBaseBd))
    end
    row.label:SetText(ns.L(labelKey))
    pill.text:SetText(tostring(formatFn()))
    if type(canStepFn) == "function" then
      prevBtn:SetEnabled(canStepFn(-1) ~= false)
      nextBtn:SetEnabled(canStepFn(1) ~= false)
    else
      prevBtn:SetEnabled(true)
      nextBtn:SetEnabled(true)
    end
  end
  return row
end

local function makeSliderRow(parent, height, labelKey, minV, maxV, stepV, getVal, setVal, fmtFn)
  local row = makeRowButton(parent, height, false, function() end)
  local pillH = math.max(15, (height or 23) - 5)

  local okP, pill = pcall(CreateFrame, "Frame", nil, row, "BackdropTemplate")
  if not okP or type(pill) ~= "table" then pill = CreateFrame("Frame", nil, row) end
  pill:SetSize(42, pillH)
  pill:SetPoint("RIGHT", row, "RIGHT", -4, 0)
  if type(pill.SetBackdrop) == "function" then
    pill:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    pill:SetBackdropColor(unpack(COLOR.pillBg))
    pill:SetBackdropBorderColor(unpack(COLOR.pillBd))
    if ns.Compat and ns.Compat.RegisterThemedBackdrop then
      ns.Compat.RegisterThemedBackdrop(pill, "pillBg", "pillBd")
    end
  end
  pill.text = setShadow(ns.Fonts:String(pill, "OVERLAY", "HighlightSmall"))
  pill.text:SetAllPoints(pill)
  pill.text:SetJustifyH("CENTER")
  pill.text:SetMaxLines(1)
  pill.text:SetWordWrap(false)
  pill.text:SetTextColor(unpack(COLOR.gold))
  row.pill = pill

  local okT, track = pcall(CreateFrame, "Frame", nil, row, "BackdropTemplate")
  if not okT or type(track) ~= "table" then track = CreateFrame("Frame", nil, row) end
  track:SetSize(80, 6)
  track:SetPoint("RIGHT", pill, "LEFT", -6, 0)
  track:EnableMouse(false)
  if type(track.SetFrameLevel) == "function" and type(row.GetFrameLevel) == "function" then
    track:SetFrameLevel((row:GetFrameLevel() or 1) + 1)
  end
  if type(track.SetBackdrop) == "function" then
    track:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    track:SetBackdropColor(unpack(COLOR.pillBg))
    track:SetBackdropBorderColor(unpack(COLOR.pillBd))
    if ns.Compat and ns.Compat.RegisterThemedBackdrop then
      ns.Compat.RegisterThemedBackdrop(track, "pillBg", "pillBd")
    end
  end

  local fill = track:CreateTexture(nil, "ARTWORK")
  fill:SetPoint("TOPLEFT", track, "TOPLEFT", 1, -1)
  fill:SetPoint("BOTTOMLEFT", track, "BOTTOMLEFT", 1, 1)
  fill:SetWidth(1)
  if type(fill.SetColorTexture) == "function" then
    fill:SetColorTexture(0.92, 0.74, 0.22, 0.96)
  else
    fill:SetTexture(WHITE)
    fill:SetVertexColor(0.92, 0.74, 0.22, 0.96)
  end

  local okS, slider = pcall(CreateFrame, "Slider", nil, row)
  if not okS or type(slider) ~= "table" then slider = CreateFrame("Slider", nil, row) end
  slider:SetSize(80, height or 23)
  slider:SetPoint("CENTER", track, "CENTER", 0, 0)
  if type(slider.SetFrameLevel) == "function" and type(track.GetFrameLevel) == "function" then
    slider:SetFrameLevel((track:GetFrameLevel() or 2) + 2)
  end
  if type(slider.SetOrientation) == "function" then slider:SetOrientation("HORIZONTAL") end
  if type(slider.SetMinMaxValues) == "function" then slider:SetMinMaxValues(minV, maxV) end
  if type(slider.SetValueStep) == "function" then slider:SetValueStep(stepV) end
  if type(slider.SetObeyStepOnDrag) == "function" then slider:SetObeyStepOnDrag(true) end
  slider:EnableMouse(true)
  slider:EnableMouseWheel(true)
  slider.pbkSkipPad = true
  slider.pbkPadFocus = false
  slider.track = track
  slider.fill = fill

  if type(slider.SetThumbTexture) == "function" then
    slider:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
    local thumb = type(slider.GetThumbTexture) == "function" and slider:GetThumbTexture() or nil
    if type(thumb) == "table" then thumb:SetSize(20, 20) end
  end

  local function snap(v)
    v = tonumber(v) or minV
    local n = math.floor(((v - minV) / stepV) + 0.5) * stepV + minV
    return math.max(minV, math.min(maxV, n))
  end

  local function updateVisual(v)
    local span = math.max(0.0001, maxV - minV)
    local frac = math.max(0, math.min(1, (v - minV) / span))
    local tw = (track and type(track.GetWidth) == "function" and track:GetWidth()) or 0
    if tw < 4 then tw = 80 end
    local fw = math.floor((tw - 2) * frac + 0.5)
    if fw <= 0 then
      fill:Hide()
    else
      fill:SetWidth(fw)
      fill:Show()
    end
    pill.text:SetText(tostring(fmtFn and fmtFn(v) or v))
  end

  slider:SetScript("OnSizeChanged", function() updateVisual(snap(getVal())) end)
  slider:SetScript("OnValueChanged", function(selfS, val)
    local sv = snap(val)
    updateVisual(sv)
    if not selfS._updating and sv ~= snap(getVal()) then
      setVal(sv)
    end
  end)
  slider:SetScript("OnMouseDown", function()
    if ns.Compat and ns.Compat.NotifyInputActivity then ns.Compat.NotifyInputActivity(false) end
    setRowHovered(row, true)
  end)
  slider:SetScript("OnMouseUp", function() ns.Compat.PlaySound("click") end)
  slider:SetScript("OnMouseWheel", function(_, delta)
    local cur = snap(getVal())
    local nv = snap(cur + ((delta or 0) > 0 and 1 or -1) * stepV)
    if nv ~= cur then
      setVal(nv)
      ns.Compat.PlaySound("click")
    end
  end)
  slider:HookScript("OnEnter", function() setRowHovered(row, true) end)
  slider:HookScript("OnLeave", function()
    if not (type(row.IsMouseOver) == "function" and row:IsMouseOver()) then
      setRowHovered(row, false)
    end
  end)
  row.slider = slider

  row.label = setShadow(ns.Fonts:String(row, "OVERLAY", "HighlightSmall"))
  row.label:SetPoint("LEFT", 8, 0)
  row.label:SetPoint("RIGHT", slider, "LEFT", -8, 0)
  row.label:SetJustifyH("LEFT")
  row.label:SetMaxLines(1)
  row.label:SetWordWrap(false)
  row.label:SetTextColor(unpack(COLOR.cream))

  row.pbkStepChoice = function(dir)
    local cur = snap(getVal())
    local nv = snap(cur + dir * stepV)
    if nv ~= cur then
      setVal(nv)
      ns.Compat.PlaySound("click")
    end
  end
  row.pbkRefresh = function()
    if type(row.SetBackdropColor) == "function" then
      row:SetBackdropColor(unpack(row.pbkBaseBg))
      row:SetBackdropBorderColor(unpack(row.pbkBaseBd))
    end
    row.label:SetText(ns.L(labelKey))
    local v = snap(getVal())
    slider._updating = true
    if type(slider.SetValue) == "function" then slider:SetValue(v) end
    slider._updating = false
    updateVisual(v)
  end
  return row
end

function Settings:BuildView(leftPane, rightPane, hostFrame)
  local view = {
    hostFrame = hostFrame,
    leftPane = leftPane,
    rightPane = rightPane,
    rows = {},
  }

  local secBank = makeSection(leftPane, ns.L("setSecBank"))
  secBank:SetPoint("TOPLEFT", 0, 0)
  secBank:SetPoint("TOPRIGHT", 0, 0)
  view.secBank = secBank

  local leftDefs = {
    { kind = "toggle", hot = true, key = "setReplaceBlizzard",
      get = function() return ns.db and ns.db.replaceBlizzard ~= false end,
      set = function(v) ns.Set("replaceBlizzard", v) end },
    { kind = "toggle", key = "setAutoOpenBags",
      get = function() return ns.db and ns.db.autoOpenBags ~= false end,
      set = function(v) ns.Set("autoOpenBags", v) end },
    { kind = "toggle", key = "setAutoDepositMatching",
      get = function() return ns.db and ns.db.autoDepositMatching == true end,
      set = function(v) ns.Set("autoDepositMatching", v) end },
    { kind = "toggle", key = "setAutoDepositReagents",
      get = function() return ns.db and ns.db.autoDepositReagents == true end,
      set = function(v) ns.Set("autoDepositReagents", v) end },
    { kind = "step", key = "setKeepFreeSlots",
      step = function(d) ns.Set("keepFreeSlots", math.max(0, math.min(16, (ns.db.keepFreeSlots or 0) + d))) end,
      canStep = function(d) local v = (ns.db and ns.db.keepFreeSlots) or 0; return d < 0 and v > 0 or v < 16 end,
      fmt  = function() return tostring(ns.db and ns.db.keepFreeSlots or 0) end },
    { kind = "step", key = "setTransferSpeed",
      step = function(d)
        local v = math.floor(((ns.db.transferInterval or 0.10) + d * 0.02) * 100 + 0.5) / 100
        ns.Set("transferInterval", math.max(0.06, math.min(0.40, v)))
      end,
      canStep = function(d) local v = (ns.db and ns.db.transferInterval) or 0.10; return d < 0 and v > 0.065 or v < 0.395 end,
      fmt  = function() return string.format("%.2fs", ns.db and ns.db.transferInterval or 0.10) end },
    { kind = "toggle", key = "setGroupByCategory",
      get = function() return ns.db and ns.db.groupByCategory == true end,
      set = function(v) ns.Set("groupByCategory", v) end },
    { kind = "toggle", key = "setShowEmptySlots",
      get = function() return ns.db and ns.db.showEmptySlots ~= false end,
      set = function(v) ns.Set("showEmptySlots", v) end },
    { kind = "toggle", key = "setShowItemLevel",
      get = function() return ns.db and ns.db.showItemLevel ~= false end,
      set = function(v) ns.Set("showItemLevel", v) end },
    { kind = "toggle", key = "setPrintSummary",
      get = function() return ns.db and ns.db.printSummary ~= false end,
      set = function(v) ns.Set("printSummary", v) end },
  }

  local y = -18
  for _, d in ipairs(leftDefs) do
    local r = d.kind == "step"
      and makeStepperRow(leftPane, 24, d.key, d.step, d.fmt, d.canStep, d.pillW)
      or makeToggleRow(leftPane, 24, d.hot, d.key, d.get, d.set)
    r:SetPoint("TOPLEFT", 0, y)
    r:SetPoint("TOPRIGHT", 0, y)
    y = y - 28
    view.rows[#view.rows + 1] = r
  end

  local secUI = makeSection(rightPane, ns.L("setSecAppearance"))
  secUI:SetPoint("TOPLEFT", 0, 0)
  secUI:SetPoint("TOPRIGHT", 0, 0)
  view.secUI = secUI

  local rightDefs = {
    { kind = "step", key = "setSortMode",
      step = function(d)
        local cur = (ns.db and ns.db.sortMode) or "category"
        local idx = 1
        for i, m in ipairs(SORT_MODES) do if m == cur then idx = i break end end
        idx = ((idx - 1 + d) % #SORT_MODES) + 1
        ns.Set("sortMode", SORT_MODES[idx])
      end,
      fmt = function()
        local cur = (ns.db and ns.db.sortMode) or "category"
        if cur == "quality" then return ns.L("sortModeQuality")
        elseif cur == "native" then return ns.L("sortModeNative") end
        return ns.L("sortModeCategory")
      end },
    { kind = "step", key = "setLanguage",
      step = function(d)
        local list = (ns.GetAvailableLocales and ns.GetAvailableLocales()) or ns.LOCALE_LIST or { { code = "auto" } }
        local cur = ns.db and ns.db.language or "auto"
        local idx = 1
        for i, c in ipairs(list) do if c.code == cur then idx = i break end end
        idx = ((idx - 1 + d) % #list) + 1
        ns.Set("language", list[idx].code)
      end,
      fmt = function()
        local list = (ns.GetAvailableLocales and ns.GetAvailableLocales()) or ns.LOCALE_LIST or {}
        local cur = ns.db and ns.db.language or "auto"
        for _, c in ipairs(list) do
          if c.code == cur then return c.label or ns.L("langAuto") end
        end
        return ns.L("langAuto")
      end },
    { kind = "step", key = "setPanelScale",
      step = function(d) ns.Set("panelScale", math.max(75, math.min(135, (ns.db.panelScale or 100) + d * 5))) end,
      canStep = function(d) local v = (ns.db and ns.db.panelScale) or 100; return d < 0 and v > 75 or v < 135 end,
      fmt  = function() return tostring(ns.db and ns.db.panelScale or 100) .. "%" end },
    { kind = "step", key = "setFontScale",
      step = function(d) ns.Set("fontScale", math.max(75, math.min(150, (ns.db.fontScale or 100) + d * 5))) end,
      canStep = function(d) local v = (ns.db and ns.db.fontScale) or 100; return d < 0 and v > 75 or v < 150 end,
      fmt  = function() return tostring(ns.db and ns.db.fontScale or 100) .. "%" end },
    { kind = "step", key = "setTheme", pillW = 100,
      step = function(d)
        local order = (ns.Compat and ns.Compat.THEME_ORDER) or { "classic", "modern", "transparent", "midnight" }
        local cur = (ns.db and ns.db.theme) or "classic"
        local idx = 1
        for i, name in ipairs(order) do if name == cur then idx = i break end end
        idx = ((idx - 1 + d) % #order) + 1
        ns.Set("theme", order[idx])
      end,
      fmt  = function() return ns.L("theme_" .. ((ns.db and ns.db.theme) or "classic")) end },
    { kind = "slider", key = "setPanelAlpha", min = 15, max = 100, step = 5,
      get  = function() return (ns.db and ns.db.panelAlpha) or 94 end,
      set  = function(v) ns.Set("panelAlpha", v) end,
      fmt  = function(v) return tostring(v) .. "%" end },
    { kind = "step", key = "setUiAnimations", pillW = 86,
      step = function(d)
        local cur = (ns.db and ns.db.uiAnimations) or "subtle"
        local idx = 2
        for i, m in ipairs(ANIM_MODES) do if m == cur then idx = i break end end
        idx = ((idx - 1 + d) % #ANIM_MODES) + 1
        ns.Set("uiAnimations", ANIM_MODES[idx])
      end,
      fmt = function()
        local cur = (ns.db and ns.db.uiAnimations) or "subtle"
        if cur == "off" then return ns.L("animOff")
        elseif cur == "full" then return ns.L("animFull") end
        return ns.L("animSubtle")
      end },
    { kind = "step", key = "setBankCols",
      step = function(d) ns.Set("bankCols", math.max(10, math.min(18, (ns.db.bankCols or 14) + d))) end,
      canStep = function(d) local v = (ns.db and ns.db.bankCols) or 14; return d < 0 and v > 10 or v < 18 end,
      fmt  = function() return tostring(ns.db and ns.db.bankCols or 14) end },
    { kind = "step", key = "setSlotSize",
      step = function(d) ns.Set("slotSize", math.max(30, math.min(46, (ns.db.slotSize or 36) + d * 2))) end,
      canStep = function(d) local v = (ns.db and ns.db.slotSize) or 36; return d < 0 and v > 30 or v < 46 end,
      fmt  = function() return tostring(ns.db and ns.db.slotSize or 36) .. "px" end },
    { kind = "toggle", key = "setAlwaysShowHints",
      get = function() return ns.db and ns.db.alwaysShowHints == true end,
      set = function(v) ns.Set("alwaysShowHints", v) end },
    { kind = "toggle", key = "setPlaySound",
      get = function() return ns.db and ns.db.playSound ~= false end,
      set = function(v) ns.Set("playSound", v) end },
  }

  local ry = -18
  for _, d in ipairs(rightDefs) do
    local r
    if d.kind == "slider" then
      r = makeSliderRow(rightPane, 22, d.key, d.min, d.max, d.step, d.get, d.set, d.fmt)
    elseif d.kind == "step" then
      r = makeStepperRow(rightPane, 22, d.key, d.step, d.fmt, d.canStep, d.pillW)
    else
      r = makeToggleRow(rightPane, 22, false, d.key, d.get, d.set)
    end
    r:SetPoint("TOPLEFT", 0, ry)
    r:SetPoint("TOPRIGHT", 0, ry)
    ry = ry - 25
    view.rows[#view.rows + 1] = r
  end

  local okCard, card = pcall(CreateFrame, "Frame", nil, rightPane, "BackdropTemplate")
  if not okCard or type(card) ~= "table" then card = CreateFrame("Frame", nil, rightPane) end
  card:SetPoint("BOTTOMLEFT", 0, 2)
  card:SetPoint("BOTTOMRIGHT", 0, 2)
  card:SetHeight(82)
  if type(card.SetBackdrop) == "function" then
    card:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    card:SetBackdropColor(unpack(COLOR.insetBg))
    card:SetBackdropBorderColor(unpack(COLOR.insetBd))
    if ns.Compat and ns.Compat.RegisterThemedBackdrop then
      ns.Compat.RegisterThemedBackdrop(card, "insetBg", "insetBd")
    end
  end
  card.text = setShadow(ns.Fonts:String(card, "OVERLAY", "HighlightSmall"))
  card.text:SetPoint("TOPLEFT", 8, -7)
  card.text:SetPoint("BOTTOMRIGHT", -8, 7)
  card.text:SetJustifyH("LEFT")
  card.text:SetJustifyV("TOP")
  card.text:SetWordWrap(true)
  card.text:SetTextColor(unpack(COLOR.cream))
  view.legendCard = card

  function view:UpdateInputHints()
    if not self.legendCard then return end
    local showPad = ns.Compat.ShouldShowGamepadHints()
    if showPad then
      local G = ns.Compat.KeyGlyph
      self.legendCard:SetHeight(82)
      self.legendCard.text:SetJustifyV("TOP")
      self.legendCard.text:SetText(ns.L("setControlsLegend", G("PAD1", 16), G("PAD3", 16), G("PAD4", 16), G("PADRSTICK", 16)))
    else
      self.legendCard:SetHeight(34)
      self.legendCard.text:SetJustifyV("MIDDLE")
      self.legendCard.text:SetText(ns.L("setControlsOfflineNote"))
    end
    self.legendCard:Show()
  end

  function view:Refresh()
    self.secBank.label:SetText(ns.L("setSecBank"))
    self.secUI.label:SetText(ns.L("setSecAppearance"))
    for _, r in ipairs(self.rows) do
      if r.pbkRefresh then r.pbkRefresh() end
    end
    self:UpdateInputHints()
  end

  self.views[#self.views + 1] = view
  view:Refresh()
  return view
end

function Settings:IsResetArmed()
  return self.resetArmedUntil ~= nil and GetTime() < self.resetArmedUntil
end

function Settings:DisarmReset()
  self.resetArmedUntil = 0
end

function Settings:HandleResetClick()
  local now = GetTime()
  if self:IsResetArmed() then
    self:DisarmReset()
    ns.ResetDefaults()
    ns.Compat.PlaySound("done")
    return
  end
  self.resetArmedUntil = now + 5
  ns.Compat.PlaySound("warn")
  self:RefreshStandaloneChrome()
  if ns.Panel and ns.Panel.UpdateTrayText then ns.Panel:UpdateTrayText() end
  ns.ScheduleOnce("pbk_reset_confirm", 5.05, function()
    Settings:DisarmReset()
    Settings:RefreshStandaloneChrome()
    if ns.Panel and ns.Panel.UpdateTrayText then ns.Panel:UpdateTrayText() end
  end)
end

function Settings:ApplyStandaloneScale()
  local w = self.window
  if not w then return end
  local scale = math.max(0.75, math.min(1.35, (ns.db and ns.db.panelScale or 100) / 100))
  w:SetScale(scale)
  if ns.Compat and ns.Compat.ApplyWindowTheme then ns.Compat.ApplyWindowTheme(w) end
end

function Settings:UpdateInputHints()
  for _, v in ipairs(self.views) do
    if v.UpdateInputHints then v:UpdateInputHints() end
  end
  if self.window and self.window:IsShown() then self:RefreshStandaloneChrome() end
end

function Settings:Refresh()
  for _, v in ipairs(self.views) do v:Refresh() end
  self:ApplyStandaloneScale()
  if self.window and self.window:IsShown() then self:RefreshStandaloneChrome() end
end

function Settings:Relocalize()
  self:Refresh()
  if self.optionsDesc then self.optionsDesc:SetText(ns.L("addonSummary")) end
  if self.optionsOpenBtn then self.optionsOpenBtn:SetText(ns.L("btnOpenSettings")) end
end

local function makeParchment(parent)
  return ns.Compat.CreateParchmentPane(parent)
end

function Settings:RefreshStandaloneChrome()
  local w = self.window
  if not w then return end
  if type(w.SetTitle) == "function" then w:SetTitle(ns.L("titleSettings"))
  elseif type(w.TitleText) == "table" then w.TitleText:SetText(ns.L("titleSettings")) end
  ns.Fonts:ApplyTitle(w)
  local banks = ns.GetRealmBanks()
  w.stripText:SetText(string.format("|cffffd200PadBank|r v%s   |cffc8bca6%s|r   |cff5ceb6b%s|r",
    ns.VERSION, ns.RealmKey(), ns.L("settingsBanksCount", #banks)))
  local armed = self:IsResetArmed()
  w.resetBtn:SetText(armed and ns.L("resetArmedBtn") or ns.L("btnReset"))
  local hintKey = ns.Compat.ShouldShowGamepadHints() and "settingsTrayHint" or "settingsTrayHintMKB"
  w.trayText:SetText(armed and ("|cffff6655" .. ns.L("resetArmedMsg") .. "|r") or ns.L(hintKey))
end

function Settings:EnsureStandalone()
  if self.window then return self.window end
  if ns.Compat and ns.Compat.ApplyTheme then ns.Compat.ApplyTheme() end
  local ok, w = pcall(CreateFrame, "Frame", "PadBankSettingsWindow", UIParent, "ButtonFrameTemplate")
  if not ok or type(w) ~= "table" then w = CreateFrame("Frame", "PadBankSettingsWindow", UIParent) end
  w:SetSize(WIN_W, WIN_H)
  local pos = ns.db and ns.db.window
  if type(pos) == "table" and pos.point then
    w:SetPoint(pos.point, UIParent, pos.relPoint or pos.point, pos.x or 0, pos.y or 0)
  else
    w:SetPoint("CENTER")
  end
  w:SetFrameStrata("MEDIUM")
  w:SetClampedToScreen(true)
  w:SetMovable(true)
  w:EnableMouse(true)
  w:RegisterForDrag("LeftButton")
  w:SetScript("OnDragStart", function(selfFrame) selfFrame:StartMoving() end)
  w:SetScript("OnDragStop", function(selfFrame)
    selfFrame:StopMovingOrSizing()
    if ns.db and type(selfFrame.GetPoint) == "function" then
      local pt, _, relPt, x, y = selfFrame:GetPoint()
      if pt then ns.db.window = { point = pt, relPoint = relPt, x = x, y = y } end
    end
  end)
  if type(ButtonFrameTemplate_ShowPortrait) == "function" then pcall(ButtonFrameTemplate_ShowPortrait, w) end
  if type(ButtonFrameTemplate_HideButtonBar) == "function" then pcall(ButtonFrameTemplate_HideButtonBar, w) end
  if type(w.Inset) == "table" and type(w.Inset.Hide) == "function" then w.Inset:Hide() end
  if ns.Compat and ns.Compat.RegisterThemedWindow then ns.Compat.RegisterThemedWindow(w) end
  if type(w.SetPortraitShown) == "function" then pcall(w.SetPortraitShown, w, true) end
  if type(w.SetPortraitToAsset) == "function" then
    pcall(w.SetPortraitToAsset, w, "Interface\\Icons\\INV_Misc_Gear_01")
  else
    local portrait = (type(w.GetPortrait) == "function" and w:GetPortrait())
      or (type(w.PortraitContainer) == "table" and w.PortraitContainer.portrait)
      or w.portrait
    if type(portrait) == "table" then
      if type(SetPortraitToTexture) == "function" then
        pcall(SetPortraitToTexture, portrait, "Interface\\Icons\\INV_Misc_Gear_01")
      elseif type(portrait.SetTexture) == "function" then
        pcall(portrait.SetTexture, portrait, "Interface\\Icons\\INV_Misc_Gear_01")
      end
    end
  end
  if type(w.CloseButton) == "table" then
    w.CloseButton:SetScript("OnClick", function() w:Hide() end)
    w.CloseButton.pbkSkipPad = true
    w.CloseButton.pbkPadFocus = false
  else
    w.CloseButton = ns.Compat.CreateCloseButton(w, 24, function() w:Hide() end)
    w.CloseButton:SetPoint("TOPRIGHT", w, "TOPRIGHT", -2, -2)
    w.CloseButton.pbkSkipPad = true
    w.CloseButton.pbkPadFocus = false
  end

  local okS, strip = pcall(CreateFrame, "Frame", nil, w, "BackdropTemplate")
  if not okS or type(strip) ~= "table" then strip = CreateFrame("Frame", nil, w) end
  strip:SetPoint("TOPLEFT", 58, -28)
  strip:SetPoint("TOPRIGHT", -12, -28)
  strip:SetHeight(28)
  if type(strip.SetBackdrop) == "function" then
    strip:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    strip:SetBackdropColor(unpack(COLOR.barBg))
    strip:SetBackdropBorderColor(unpack(COLOR.barBd))
    if ns.Compat and ns.Compat.RegisterThemedBackdrop then
      ns.Compat.RegisterThemedBackdrop(strip, "barBg", "barBd")
    end
  end
  w.stripText = setShadow(ns.Fonts:String(strip, "OVERLAY", "HighlightSmall"))
  w.stripText:SetPoint("LEFT", 10, 0)

  local rightOuter = makeParchment(w)
  rightOuter:SetPoint("TOPRIGHT", -10, -64)
  rightOuter:SetPoint("BOTTOMRIGHT", -10, 44)
  rightOuter:SetWidth(RIGHT_W)

  local leftOuter = makeParchment(w)
  leftOuter:SetPoint("TOPLEFT", 10, -64)
  leftOuter:SetPoint("BOTTOMLEFT", 10, 44)
  leftOuter:SetPoint("RIGHT", rightOuter, "LEFT", -8, 0)

  local function makeInner(outer)
    local c = CreateFrame("Frame", nil, outer)
    c:SetPoint("TOPLEFT", 7, -7)
    c:SetPoint("BOTTOMRIGHT", -7, 7)
    if type(c.SetClipsChildren) == "function" then c:SetClipsChildren(true) end
    local nsLvl = (type(outer.NineSlice) == "table" and type(outer.NineSlice.GetFrameLevel) == "function")
      and outer.NineSlice:GetFrameLevel() or (outer:GetFrameLevel() or 1)
    c:SetFrameLevel(math.max(outer:GetFrameLevel() or 1, nsLvl) + 2)
    return c
  end

  local leftInner = makeInner(leftOuter)
  local rightInner = makeInner(rightOuter)

  local okT, tray = pcall(CreateFrame, "Frame", nil, w, "BackdropTemplate")
  if not okT or type(tray) ~= "table" then tray = CreateFrame("Frame", nil, w) end
  tray:SetPoint("BOTTOMLEFT", 10, 8)
  tray:SetPoint("BOTTOMRIGHT", -10, 8)
  tray:SetHeight(30)
  if type(tray.SetBackdrop) == "function" then
    tray:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    tray:SetBackdropColor(unpack(COLOR.barBg))
    tray:SetBackdropBorderColor(unpack(COLOR.barBd))
    if ns.Compat and ns.Compat.RegisterThemedBackdrop then
      ns.Compat.RegisterThemedBackdrop(tray, "barBg", "barBd")
    end
  end

  w.resetBtn = makeWoWButton(tray, 110, 22, ns.L("btnReset"), function() Settings:HandleResetClick() end)
  w.resetBtn:SetPoint("RIGHT", -5, 0)

  w.trayText = setShadow(ns.Fonts:String(tray, "OVERLAY", "HighlightSmall"))
  w.trayText:SetPoint("LEFT", 10, 0)
  w.trayText:SetPoint("RIGHT", w.resetBtn, "LEFT", -8, 0)
  w.trayText:SetJustifyH("LEFT")

  w.view = self:BuildView(leftInner, rightInner, w)

  w:HookScript("OnMouseDown", function()
    if ns.Compat and ns.Compat.NotifyInputActivity then ns.Compat.NotifyInputActivity(false) end
  end)

  -- Register in UISpecialFrames so Esc closes PadBankSettingsWindow cleanly even in combat
  -- without ever calling EnableKeyboard(true) or swallowing WASD / action keys.
  if type(_G.UISpecialFrames) == "table" then
    local exists = false
    for _, name in ipairs(_G.UISpecialFrames) do
      if name == "PadBankSettingsWindow" then exists = true break end
    end
    if not exists then table.insert(_G.UISpecialFrames, "PadBankSettingsWindow") end
  end

  w:SetScript("OnShow", function()
    w.pbkPadActive = true
    Settings:ApplyStandaloneScale()
    Settings:Refresh()
    if ns.Compat.IsGamepadMode() and not ns.Compat.ConsolePortActive() then
      ns.Gamepad:SyncBridge()
      local nodes = ns.Gamepad:CollectNodes(w)
      if nodes[1] then ns.Gamepad:SelectNode(w, nodes[1]) end
    end
  end)
  w:SetScript("OnHide", function()
    w.pbkPadActive = false
    Settings:DisarmReset()
    ns.Gamepad:SyncBridge()
  end)

  ns.Gamepad:Attach(w, function(_, key)
    if key == "PAD2" then w:Hide(); return true end
    return ns.Gamepad:Navigate(w, key)
  end)

  w:Hide()
  self.window = w
  self:ApplyStandaloneScale()
  return w
end

function Settings:Open()
  if ns.Panel and ns.Panel.frame and ns.Panel.frame:IsShown() then
    ns.Panel:SelectTab("settings")
    return
  end
  self:EnsureStandalone():Show()
end

function Settings:Toggle()
  if ns.Panel and ns.Panel.frame and ns.Panel.frame:IsShown() then
    ns.Panel:SelectTab(ns.Panel.activeTab == "settings" and "vault" or "settings")
    return
  end
  local w = self:EnsureStandalone()
  if w:IsShown() then w:Hide() else w:Show() end
end

function Settings:RegisterOptionsLauncher()
  if self.optionsRegistered then return end
  self.optionsRegistered = true

  local panel = CreateFrame("Frame")
  panel.name = "PadBank"

  local title = ns.Fonts:String(panel, "OVERLAY", "NormalLarge")
  title:SetPoint("TOPLEFT", 16, -16)
  title:SetText("PadBank  v" .. ns.VERSION)

  local desc = ns.Fonts:String(panel, "OVERLAY", "Highlight")
  desc:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -10)
  desc:SetWidth(520)
  desc:SetJustifyH("LEFT")
  desc:SetWordWrap(true)
  desc:SetText(ns.L("addonSummary"))
  self.optionsDesc = desc

  local openBtn = makeWoWButton(panel, 170, 26, ns.L("btnOpenSettings"), function()
    -- Never call HideUIPanel() in Gamepad Mode (taints FrameControlsManager / InputBindingManager).
    if not ns.Compat.IsGamepadMode() then
      if HideUIPanel and SettingsPanel and SettingsPanel:IsShown() then
        pcall(HideUIPanel, SettingsPanel)
      elseif HideUIPanel and InterfaceOptionsFrame and InterfaceOptionsFrame:IsShown() then
        pcall(HideUIPanel, InterfaceOptionsFrame)
      end
    end
    Settings:Open()
  end)
  openBtn:SetPoint("TOPLEFT", desc, "BOTTOMLEFT", 0, -16)
  self.optionsOpenBtn = openBtn

  if _G.Settings and type(_G.Settings.RegisterCanvasLayoutCategory) == "function" then
    local okCat, cat = pcall(_G.Settings.RegisterCanvasLayoutCategory, panel, panel.name)
    if okCat and cat and type(_G.Settings.RegisterAddOnCategory) == "function" then
      pcall(_G.Settings.RegisterAddOnCategory, cat)
    end
  elseif type(InterfaceOptions_AddCategory) == "function" then
    pcall(InterfaceOptions_AddCategory, panel)
  end
end
