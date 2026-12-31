-- PadBank: Unified native WoW-styled Bank window replacing Blizzard's BankFrame (taint-free).
-- Supports Classic Bank, WoW Forever Character Bank Tabs, Retail Warband Bank, AND Offline Bank Cache!
local _, ns = ...

local Panel = {
  frame = nil,
  activeTab = "vault", -- "vault" | "transfer" | "alts" | "settings"
  transferDir = "deposit", -- "deposit" | "withdraw"
  depPageNum = 1,
  withPageNum = 1,
  filterCat = "all",
  filterTabIdx = nil,
  searchText = "",
  depSearchText = "",
  withSearchText = "",
  altGlobalSearch = "",
  altSearchPage = 1,
  selectedAlt = nil,
  altViewPage = 1,
  altViewSearch = "",
  altUnifyChars = false,
  altIncBags = true,
  altIncMail = true,
  searchIncBanks = true,
  searchIncBags = true,
  searchIncMail = true,
  searchUnifyChars = false,
  inspectedItem = nil,
  hoveredProf = nil,
  hoveredWithProf = nil,
  hoverTip = nil,
  showingBlizzard = false,
  blizzardSuppressed = false,
  bankHooksDone = false,
  bagFocus = false,
}
ns.Panel = Panel

local WHITE = "Interface\\Buttons\\WHITE8X8"
local WIN_WIDTH = 620
local WIN_HEIGHT = 512
local DUAL_WIN_WIDTH = 680
local DUAL_WIN_HEIGHT = 512
local RIGHT_PANE_W = 286
local TRANSFER_RIGHT_W = 228
local ALTS_RIGHT_W = 248
local INITIAL_BANK_SLOTS = 120
local DEP_SLOTS_PER_PAGE = 45 -- 9 x 5
local ALTS_PER_PAGE = 6
local SEARCH_RESULTS_PER_PAGE = 5

local COLOR = {
  gold    = { 1.00, 0.85, 0.30, 1.00 },
  cream   = { 0.96, 0.92, 0.84, 1.00 },
  muted   = { 0.85, 0.80, 0.70, 1.00 },
  green   = { 0.36, 0.92, 0.42, 1.00 },
  amber   = { 1.00, 0.68, 0.18, 1.00 },
  red     = { 0.96, 0.34, 0.32, 1.00 },
  blue    = { 0.42, 0.80, 1.00, 1.00 },
  rowBg   = { 0.19, 0.14, 0.09, 0.96 },
  rowHov  = { 0.31, 0.23, 0.10, 0.98 },
  rowBd   = { 0.42, 0.32, 0.18, 1.00 },
  hotBg   = { 0.31, 0.18, 0.07, 0.96 },
  hotBd   = { 0.90, 0.56, 0.14, 1.00 },
  emptyBg = { 0.14, 0.10, 0.06, 0.55 },
  emptyBd = { 0.30, 0.22, 0.12, 0.65 },
  slotBg  = { 0.09, 0.07, 0.04, 0.96 },
  slotBd  = { 0.52, 0.41, 0.24, 1.00 },
  barBg   = { 0.07, 0.05, 0.04, 0.94 },
  barBd   = { 0.36, 0.28, 0.18, 0.95 },
  insetBg = { 0.11, 0.08, 0.05, 0.95 },
  insetBd = { 0.42, 0.32, 0.18, 1.00 },
  pillBg  = { 0.09, 0.07, 0.05, 0.98 },
  pillBd  = { 0.55, 0.43, 0.24, 1.00 },
  paperBg = { 0.95, 0.89, 0.74, 0.55 },
  paperBd = { 0.32, 0.21, 0.09, 0.72 },
  popBg   = { 0.09, 0.07, 0.05, 0.98 },
  popBd   = { 0.86, 0.68, 0.28, 1.00 },
  ink     = { 0.14, 0.08, 0.02, 1.00 },
  inkRule = { 0.24, 0.15, 0.05, 0.60 },
}
Panel.COLOR = COLOR

local VALID_POINTS = {
  TOPLEFT = true, TOP = true, TOPRIGHT = true,
  LEFT = true, CENTER = true, RIGHT = true,
  BOTTOMLEFT = true, BOTTOM = true, BOTTOMRIGHT = true,
}

local function posDim(v, fallback)
  v = tonumber(v)
  return (v and v > 1) and v or fallback
end

local CATEGORIES = {
  { key = "all",        labelKey = "catAll",    icon = "Interface\\Icons\\INV_Box_01" },
  { key = "gear",       labelKey = "catGear",   icon = "Interface\\Icons\\INV_Chest_Chain_05" },
  { key = "consumable", labelKey = "catConsum", icon = "Interface\\Icons\\INV_Potion_54" },
  { key = "trade",      labelKey = "catTrade",  icon = "Interface\\Icons\\INV_Misc_Herb_07" },
  { key = "quest",      labelKey = "catQuest",  icon = "Interface\\Icons\\INV_Misc_Book_09" },
}

local GROUP_ORDER = {
  { key = "quest",      labelKey = "catQuest",  icon = "Interface\\Icons\\INV_Misc_Book_09" },
  { key = "gear",       labelKey = "catGear",   icon = "Interface\\Icons\\INV_Chest_Chain_05" },
  { key = "consumable", labelKey = "catConsum", icon = "Interface\\Icons\\INV_Potion_54" },
  { key = "trade",      labelKey = "catTrade",  icon = "Interface\\Icons\\INV_Misc_Herb_07" },
  { key = "misc",       labelKey = "catMisc",   icon = "Interface\\Icons\\INV_Misc_Gem_01" },
  { key = "junk",       labelKey = "catJunk",   icon = "Interface\\Icons\\INV_Misc_Coin_02" },
  { key = "empty",      labelKey = "catEmpty",  icon = "Interface\\Icons\\INV_Misc_Bag_07_Black" },
}

local function sortGroupItems(list, isEmpty)
  if isEmpty then
    table.sort(list, function(a, b)
      if (a.bag or 0) ~= (b.bag or 0) then return (a.bag or 0) < (b.bag or 0) end
      return (a.slot or 0) < (b.slot or 0)
    end)
    return
  end
  table.sort(list, function(a, b)
    local qa, qb = tonumber(a.quality) or 1, tonumber(b.quality) or 1
    if qa ~= qb then return qa > qb end
    local ia, ib = tonumber(a.ilvl) or 0, tonumber(b.ilvl) or 0
    if ia ~= ib then return ia > ib end
    local na, nb = ns.Compat.LowerUTF8(a.name or ""), ns.Compat.LowerUTF8(b.name or "")
    if na ~= nb then return na < nb end
    return (tonumber(a.count) or 1) > (tonumber(b.count) or 1)
  end)
end

local function buildCategoryGroups(entries)
  local buckets = {}
  for _, rec in ipairs(entries or {}) do
    local k = rec.empty and "empty" or (rec.category or "misc")
    if not buckets[k] then buckets[k] = {} end
    buckets[k][#buckets[k] + 1] = rec
  end
  local groups = {}
  local ordered = {}
  for _, def in ipairs(GROUP_ORDER) do
    local list = buckets[def.key]
    if list and #list > 0 then
      sortGroupItems(list, def.key == "empty")
      groups[#groups + 1] = { key = def.key, labelKey = def.labelKey, icon = def.icon, items = list }
      for _, rec in ipairs(list) do
        ordered[#ordered + 1] = rec
      end
    end
  end
  return groups, ordered
end

------------------------------------------------------------------------
-- Shared UI Builders
------------------------------------------------------------------------

local function setShadow(fs)
  if type(fs) == "table" and type(fs.SetShadowOffset) == "function" then
    fs:SetShadowOffset(1, -1)
    fs:SetShadowColor(0, 0, 0, 0.95)
  end
  return fs
end

local function makeWoWButton(parent, width, height, text, onClick)
  local ok, btn = pcall(CreateFrame, "Button", nil, parent, "UIPanelButtonTemplate")
  if not ok or type(btn) ~= "table" then btn = CreateFrame("Button", nil, parent) end
  btn:SetSize(width, height)
  if type(btn.SetText) == "function" then btn:SetText(text or "") end
  ns.Fonts:Button(btn, height <= 22)
  btn:SetScript("OnMouseDown", function()
    if ns.Compat and ns.Compat.NotifyInputActivity then ns.Compat.NotifyInputActivity(false) end
  end)
  btn:SetScript("OnClick", onClick)
  btn:HookScript("OnEnter", function(self)
    if self.pbkTip then
      Panel.hoverTip = self.pbkTip
      Panel:UpdateTrayText()
      if GameTooltip and not ns.Compat.IsGamepadMode() then
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        if self.pbkTipTitle then
          GameTooltip:SetText(self.pbkTipTitle, 1, 0.85, 0.30)
          GameTooltip:AddLine(self.pbkTip, 0.92, 0.90, 0.82, true)
        else
          GameTooltip:SetText(self.pbkTip, 1, 0.85, 0.30, 1, true)
        end
        GameTooltip:Show()
      end
    end
  end)
  btn:HookScript("OnLeave", function(self)
    if Panel.hoverTip == self.pbkTip then
      Panel.hoverTip = nil
      Panel:UpdateTrayText()
    end
    if GameTooltip and self.pbkTip then GameTooltip:Hide() end
  end)
  return btn
end

local function makeParchmentPane(parent)
  return ns.Compat.CreateParchmentPane(parent)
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

local function makeSearchBox(parent, placeholder, onChanged)
  local okBg, box = pcall(CreateFrame, "Frame", nil, parent, "BackdropTemplate")
  if not okBg or type(box) ~= "table" then box = CreateFrame("Frame", nil, parent) end
  box:SetHeight(24)
  if type(box.SetBackdrop) == "function" then
    box:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    box:SetBackdropColor(unpack(COLOR.pillBg))
    box:SetBackdropBorderColor(unpack(COLOR.pillBd))
    if ns.Compat and ns.Compat.RegisterThemedBackdrop then
      ns.Compat.RegisterThemedBackdrop(box, "pillBg", "pillBd")
    end
  end

  local clearBtn = ns.Compat.CreateClearButton(box, 16)
  clearBtn:SetPoint("RIGHT", -3, 0)
  clearBtn.pbkSkipPad = true
  clearBtn.pbkPadFocus = false
  clearBtn:HookScript("OnMouseDown", function()
    if ns.Compat and ns.Compat.NotifyInputActivity then ns.Compat.NotifyInputActivity(false) end
  end)
  clearBtn:Hide()

  local mag = box:CreateTexture(nil, "ARTWORK")
  mag:SetSize(12, 12)
  mag:SetPoint("LEFT", 6, -1)
  mag:SetTexture("Interface\\Common\\UI-Searchbox-Icon")
  mag:SetVertexColor(0.82, 0.74, 0.56, 0.85)

  local edit = CreateFrame("EditBox", nil, box)
  edit:SetPoint("TOPLEFT", 21, -2)
  edit:SetPoint("BOTTOMRIGHT", -22, 2)
  edit:SetAutoFocus(false)
  edit:SetMaxLetters(48)
  edit:SetFontObject(ns.Fonts.object.HighlightSmall or GameFontHighlightSmall)
  edit:SetTextColor(0.96, 0.92, 0.84)
  edit.pbkHighlightFrame = box
  edit:HookScript("OnMouseDown", function()
    if ns.Compat and ns.Compat.NotifyInputActivity then ns.Compat.NotifyInputActivity(false) end
  end)
  edit:HookScript("OnKeyDown", function(_, key)
    if type(key) == "string" and not key:match("^PAD") then
      if ns.Compat and ns.Compat.NotifyInputActivity then ns.Compat.NotifyInputActivity(false) end
    end
  end)

  local ph = setShadow(ns.Fonts:String(box, "OVERLAY", "HighlightSmall"))
  ph:SetPoint("LEFT", 22, 0)
  ph:SetPoint("RIGHT", -22, 0)
  ph:SetJustifyH("LEFT")
  ph:SetMaxLines(1)
  ph:SetWordWrap(false)
  ph:SetTextColor(unpack(COLOR.muted))
  ph:SetText(placeholder or "")

  edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  edit:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  edit:SetScript("OnEditFocusGained", function()
    if type(box.SetBackdropBorderColor) == "function" then box:SetBackdropBorderColor(1, 0.85, 0.30, 1) end
    if ns.Gamepad and ns.Gamepad.SyncBridge then ns.Gamepad:SyncBridge() end
  end)
  edit:SetScript("OnEditFocusLost", function()
    if type(box.SetBackdropBorderColor) == "function" then box:SetBackdropBorderColor(unpack(COLOR.pillBd)) end
    if ns.Gamepad and ns.Gamepad.SyncBridge then ns.Gamepad:SyncBridge() end
  end)
  edit:SetScript("OnTextChanged", function(self)
    local txt = self:GetText() or ""
    ph:SetShown(txt == "")
    clearBtn:SetShown(txt ~= "")
    if type(onChanged) == "function" then onChanged(txt) end
  end)
  clearBtn:SetScript("OnClick", function()
    edit:SetText("")
    edit:ClearFocus()
    ns.Compat.PlaySound("click")
  end)

  box.edit = edit
  box.placeholder = ph
  return box, edit
end

local function makeSlotFrame(parent, size)
  local okS, slot = pcall(CreateFrame, "Frame", nil, parent, "BackdropTemplate")
  if not okS or type(slot) ~= "table" then slot = CreateFrame("Frame", nil, parent) end
  slot:SetSize(size, size)
  if type(slot.SetBackdrop) == "function" then
    slot:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 2 })
    slot:SetBackdropColor(unpack(COLOR.slotBg))
    slot:SetBackdropBorderColor(unpack(COLOR.slotBd))
    if ns.Compat and ns.Compat.RegisterThemedBackdrop then
      ns.Compat.RegisterThemedBackdrop(slot, "slotBg", "slotBd", { onlyBg = true })
    end
  end
  slot.icon = slot:CreateTexture(nil, "ARTWORK")
  slot.icon:SetPoint("TOPLEFT", 2, -2)
  slot.icon:SetPoint("BOTTOMRIGHT", -2, 2)
  slot.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  slot.count = setShadow(ns.Fonts:String(slot, "OVERLAY", "Number"))
  slot.count:SetPoint("BOTTOMRIGHT", -2, 1)
  return slot
end

local function attachSlotHover(btn, visualParent)
  local host = visualParent or btn
  local hover = CreateFrame("Frame", nil, host)
  hover:SetAllPoints(host)
  hover:EnableMouse(false)
  if type(hover.SetFrameStrata) == "function" and type(host.GetFrameStrata) == "function" then
    pcall(hover.SetFrameStrata, hover, host:GetFrameStrata() or "MEDIUM")
  end
  if type(hover.SetFrameLevel) == "function" and type(host.GetFrameLevel) == "function" then
    pcall(hover.SetFrameLevel, hover, (host:GetFrameLevel() or 1) + 1)
  end

  local sheen = hover:CreateTexture(nil, "OVERLAY", nil, 4)
  sheen:SetPoint("TOPLEFT", 2, -2)
  sheen:SetPoint("BOTTOMRIGHT", -2, 2)
  sheen:SetColorTexture(1.0, 0.90, 0.55, 0.24)
  if type(sheen.SetBlendMode) == "function" then pcall(sheen.SetBlendMode, sheen, "ADD") end

  local function edge()
    local t = hover:CreateTexture(nil, "OVERLAY", nil, 6)
    t:SetColorTexture(1.0, 0.88, 0.32, 0.96)
    if type(t.SetSnapToPixelGrid) == "function" then pcall(t.SetSnapToPixelGrid, t, false) end
    if type(t.SetTexelSnappingBias) == "function" then pcall(t.SetTexelSnappingBias, t, 0) end
    return t
  end
  local top = edge()
  top:SetHeight(2)
  top:SetPoint("TOPLEFT", 0, 0)
  top:SetPoint("TOPRIGHT", 0, 0)

  local bot = edge()
  bot:SetHeight(2)
  bot:SetPoint("BOTTOMLEFT", 0, 0)
  bot:SetPoint("BOTTOMRIGHT", 0, 0)

  local left = edge()
  left:SetWidth(2)
  left:SetPoint("TOPLEFT", 0, -2)
  left:SetPoint("BOTTOMLEFT", 0, 2)

  local right = edge()
  right:SetWidth(2)
  right:SetPoint("TOPRIGHT", 0, -2)
  right:SetPoint("BOTTOMRIGHT", 0, 2)

  hover.sheen = sheen
  hover:Hide()
  if ns.Anim and ns.Anim.AttachHoverFade then
    local showHover, hideHover = ns.Anim:AttachHoverFade(hover, hover.sheen or hover)
    btn:HookScript("OnEnter", function() showHover() end)
    btn:HookScript("OnLeave", function() hideHover(false) end)
    btn:HookScript("OnHide", function() hideHover(true) end)
  else
    btn:HookScript("OnEnter", function() hover:Show() end)
    btn:HookScript("OnLeave", function() hover:Hide() end)
    btn:HookScript("OnHide", function() hover:Hide() end)
  end
  return hover
end

-- Dedicated non-interactive overlay host above pbkHover for external item badges
-- (e.g. DoesItDiePlus / UsefulPlatesAndTooltips upgrade arrows), matching PadBag's pbOverlayHost.
local function attachSlotOverlayHost(btn, visualParent)
  local host = visualParent or btn
  local overlay = CreateFrame("Frame", nil, host)
  overlay:SetAllPoints(host)
  overlay:EnableMouse(false)
  if type(overlay.SetFrameStrata) == "function" and type(host.GetFrameStrata) == "function" then
    pcall(overlay.SetFrameStrata, overlay, host:GetFrameStrata() or "MEDIUM")
  end
  if type(overlay.SetFrameLevel) == "function" and type(host.GetFrameLevel) == "function" then
    pcall(overlay.SetFrameLevel, overlay, (host:GetFrameLevel() or 1) + 2)
  end
  overlay:Show()
  return overlay
end

local function makeSolidRow(parent, height, slotSize, iconPath, onClick)
  local okTpl, btn = pcall(CreateFrame, "Button", nil, parent, "BackdropTemplate")
  if not okTpl or type(btn) ~= "table" then btn = CreateFrame("Button", nil, parent) end
  btn:SetHeight(height)
  if type(btn.SetBackdrop) == "function" then
    btn:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    btn:SetBackdropColor(unpack(COLOR.rowBg))
    btn:SetBackdropBorderColor(unpack(COLOR.rowBd))
    if ns.Compat and ns.Compat.RegisterThemedBackdrop then
      ns.Compat.RegisterThemedBackdrop(btn, "rowBg", "rowBd", { bgField = "pbkBaseBg", bdField = "pbkBaseBd" })
    end
  end

  local slot = makeSlotFrame(btn, slotSize)
  slot:SetPoint("LEFT", 6, 0)
  if iconPath then slot.icon:SetTexture(iconPath) end
  btn.slot = slot

  btn.topRight = setShadow(ns.Fonts:String(btn, "OVERLAY", "NormalSmall"))
  btn.topRight:SetPoint("TOPRIGHT", -7, -5)
  btn.topRight:SetJustifyH("RIGHT")

  btn.botRight = setShadow(ns.Fonts:String(btn, "OVERLAY", "HighlightSmall"))
  btn.botRight:SetPoint("BOTTOMRIGHT", -7, 4)
  btn.botRight:SetJustifyH("RIGHT")

  btn.title = setShadow(ns.Fonts:String(btn, "OVERLAY", "NormalSmall"))
  btn.title:SetPoint("TOPLEFT", slot, "TOPRIGHT", 7, -1)
  btn.title:SetPoint("RIGHT", btn.topRight, "LEFT", -4, 0)
  btn.title:SetJustifyH("LEFT")
  btn.title:SetMaxLines(1)
  btn.title:SetWordWrap(false)
  btn.title:SetTextColor(1, 0.88, 0.42)

  btn.sub = setShadow(ns.Fonts:String(btn, "OVERLAY", "HighlightSmall"))
  btn.sub:SetPoint("BOTTOMLEFT", slot, "BOTTOMRIGHT", 7, 1)
  btn.sub:SetPoint("RIGHT", btn.botRight, "LEFT", -4, 0)
  btn.sub:SetJustifyH("LEFT")
  btn.sub:SetMaxLines(1)
  btn.sub:SetWordWrap(false)
  btn.sub:SetTextColor(unpack(COLOR.cream))

  btn.pbkShowArrow = true
  btn:SetScript("OnEnter", function(self)
    if not self.pbkDisabled and type(self.SetBackdropColor) == "function" then
      self:SetBackdropColor(unpack(COLOR.rowHov))
      self:SetBackdropBorderColor(1, 0.85, 0.30, 1)
    end
    if self.pbkTip then
      Panel.hoverTip = self.pbkTip
      Panel:UpdateTrayText()
      if GameTooltip and not ns.Compat.IsGamepadMode() then
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(self.pbkTip, 1, 0.85, 0.30, 1, true)
        GameTooltip:Show()
      end
    end
  end)
  btn:SetScript("OnLeave", function(self)
    if type(self.SetBackdropColor) == "function" then
      self:SetBackdropColor(unpack(self.pbkBaseBg or COLOR.rowBg))
      self:SetBackdropBorderColor(unpack(self.pbkBaseBd or COLOR.rowBd))
    end
    if Panel.hoverTip == self.pbkTip then
      Panel.hoverTip = nil
      Panel:UpdateTrayText()
    end
    if GameTooltip and self.pbkTip then GameTooltip:Hide() end
  end)
  btn:SetScript("OnMouseDown", function()
    if ns.Compat and ns.Compat.NotifyInputActivity then ns.Compat.NotifyInputActivity(false) end
  end)
  btn:SetScript("OnClick", function(selfBtn, mouseBtn)
    if selfBtn.pbkDisabled then return end
    if type(onClick) == "function" then onClick(selfBtn, mouseBtn) end
  end)
  return btn
end

local function makeQuietToolBtn(parent, width, height, onClick)
  local okB, btn = pcall(CreateFrame, "Button", nil, parent, "BackdropTemplate")
  if not okB or type(btn) ~= "table" then btn = CreateFrame("Button", nil, parent) end
  btn:SetSize(width, height)
  btn.pbkBaseBg = COLOR.rowBg
  btn.pbkBaseBd = COLOR.rowBd
  if type(btn.SetBackdrop) == "function" then
    btn:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    btn:SetBackdropColor(unpack(COLOR.rowBg))
    btn:SetBackdropBorderColor(unpack(COLOR.rowBd))
    if ns.Compat and ns.Compat.RegisterThemedBackdrop then
      ns.Compat.RegisterThemedBackdrop(btn, "rowBg", "rowBd", { bgField = "pbkBaseBg", bdField = "pbkBaseBd" })
    end
  end
  btn.label = setShadow(ns.Fonts:String(btn, "OVERLAY", "HighlightSmall"))
  btn.label:SetPoint("LEFT", 4, 0)
  btn.label:SetPoint("RIGHT", -4, 0)
  btn.label:SetJustifyH("CENTER")
  btn.label:SetMaxLines(1)
  btn.label:SetWordWrap(false)
  btn.label:SetTextColor(unpack(COLOR.cream))
  btn:SetScript("OnEnter", function(self)
    if not self.pbkDisabled and type(self.SetBackdropColor) == "function" then
      self:SetBackdropColor(unpack(COLOR.rowHov))
      self:SetBackdropBorderColor(1, 0.85, 0.30, 1)
    end
    if self.pbkTip then
      Panel.hoverTip = self.pbkTip
      Panel:UpdateTrayText()
      if GameTooltip and not ns.Compat.IsGamepadMode() then
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(self.pbkTip, 1, 0.85, 0.30, 1, true)
        GameTooltip:Show()
      end
    end
  end)
  btn:SetScript("OnLeave", function(self)
    if type(self.SetBackdropColor) == "function" then
      self:SetBackdropColor(unpack(self.pbkBaseBg or COLOR.rowBg))
      self:SetBackdropBorderColor(unpack(self.pbkBaseBd or COLOR.rowBd))
    end
    if Panel.hoverTip == self.pbkTip then
      Panel.hoverTip = nil
      Panel:UpdateTrayText()
    end
    if GameTooltip and self.pbkTip then GameTooltip:Hide() end
  end)
  btn:SetScript("OnMouseDown", function()
    if ns.Compat and ns.Compat.NotifyInputActivity then ns.Compat.NotifyInputActivity(false) end
  end)
  btn:SetScript("OnClick", function(selfBtn, mouseBtn)
    if selfBtn.pbkDisabled then return end
    if type(onClick) == "function" then onClick(selfBtn, mouseBtn) end
  end)
  return btn
end

local function setWindowPortrait(f, texture)
  if type(f) ~= "table" then return end
  if type(f.SetPortraitShown) == "function" then pcall(f.SetPortraitShown, f, true) end
  if type(f.PortraitContainer) == "table" and type(f.PortraitContainer.Show) == "function" then
    f.PortraitContainer:Show()
  end
  local portrait = (type(f.GetPortrait) == "function" and f:GetPortrait())
    or (type(f.PortraitContainer) == "table" and f.PortraitContainer.portrait)
    or f.portrait
  local applied = false
  if type(f.SetPortraitToAsset) == "function" then
    applied = pcall(f.SetPortraitToAsset, f, texture)
  end
  if not applied and type(portrait) == "table" then
    if type(SetPortraitToTexture) == "function" then
      applied = pcall(SetPortraitToTexture, portrait, texture)
    end
    if not applied and type(portrait.SetTexture) == "function" then
      applied = pcall(portrait.SetTexture, portrait, texture)
      if type(portrait.GetParent) == "function" and type(portrait.AddMaskTexture) == "function" then
        local holder = portrait:GetParent()
        if type(holder) == "table" and type(holder.CreateMaskTexture) == "function" and not portrait._pbkMask then
          local mask = holder:CreateMaskTexture()
          mask:SetAllPoints(portrait)
          mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
          portrait:AddMaskTexture(mask)
          portrait._pbkMask = mask
        end
      end
    end
  end
  if type(portrait) == "table" then
    if type(portrait.Show) == "function" then portrait:Show() end
    if type(portrait.SetAlpha) == "function" then portrait:SetAlpha(1) end
  end
end

local function resolveSideTabTip(tipKey)
  if type(tipKey) == "function" then return tipKey() end
  return ns.L(tipKey)
end

local function makeSideTab(parent, iconPath, tipKey, onClick)
  local okTpl, btn = pcall(CreateFrame, "Button", nil, parent, "BackdropTemplate")
  if not okTpl or type(btn) ~= "table" then btn = CreateFrame("Button", nil, parent) end
  btn:SetSize(36, 36)
  btn:SetFrameLevel((parent:GetFrameLevel() or 46) + 4)
  if type(btn.SetBackdrop) == "function" then
    btn:SetBackdrop({
      bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
      edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
      tile = true, tileSize = 16, edgeSize = 10,
      insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
  end
  btn.accentBar = btn:CreateTexture(nil, "OVERLAY")
  btn.accentBar:SetWidth(3)
  btn.accentBar:SetPoint("TOPLEFT", btn, "TOPLEFT", 2, -5)
  btn.accentBar:SetPoint("BOTTOMLEFT", btn, "BOTTOMLEFT", 2, 5)
  btn.accentBar:SetColorTexture(1.0, 0.86, 0.30, 1.0)
  btn.accentBar:Hide()

  btn.icon = btn:CreateTexture(nil, "ARTWORK")
  btn.icon:SetSize(22, 22)
  btn.icon:SetPoint("CENTER", 0, 0)
  btn.icon:SetTexture(iconPath)
  btn.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

  btn.pbkTipKey = tipKey
  btn.pbkPadFocus = false
  btn:SetScript("OnMouseDown", function()
    if ns.Compat and ns.Compat.NotifyInputActivity then ns.Compat.NotifyInputActivity(false) end
  end)
  btn:SetScript("OnClick", onClick)
  btn:SetScript("OnEnter", function(selfBtn)
    local tip = resolveSideTabTip(selfBtn.pbkTipKey)
    Panel.hoverTip = tip
    Panel:UpdateTrayText()
    if not selfBtn.pbkIsActive and type(selfBtn.SetBackdropBorderColor) == "function" then
      selfBtn:SetBackdropBorderColor(0.95, 0.80, 0.30, 1.0)
    end
    if GameTooltip and tip then
      GameTooltip:SetOwner(selfBtn, "ANCHOR_LEFT")
      GameTooltip:SetText(tip, 1, 0.85, 0.30)
      GameTooltip:Show()
    end
  end)
  btn:SetScript("OnLeave", function(selfBtn)
    local tip = resolveSideTabTip(selfBtn.pbkTipKey)
    if Panel.hoverTip == tip then
      Panel.hoverTip = nil
      Panel:UpdateTrayText()
    end
    if not selfBtn.pbkIsActive and type(selfBtn.SetBackdropBorderColor) == "function" then
      selfBtn:SetBackdropBorderColor(unpack(COLOR.rowBd))
    end
    if GameTooltip then GameTooltip:Hide() end
  end)
  return btn
end

local function qualityBorder(quality)
  if tonumber(quality) and quality >= 2 then
    local r, g, b = ns.Compat.GetItemQualityColor(quality)
    if r and g and b then return r, g, b, 1 end
  elseif tonumber(quality) == 0 then
    return 0.52, 0.52, 0.52, 0.95
  end
  return unpack(COLOR.slotBd)
end

------------------------------------------------------------------------
-- Taint-free Blizzard BankFrame Suppression & Restoration
------------------------------------------------------------------------

local returnToPadBankBtn
local returnBtnHooked = false
local showReturnButton

local function ensureReturnBtnHook()
  local bank = _G.BankFrame
  if returnBtnHooked or type(bank) ~= "table" or type(bank.HookScript) ~= "function" then return end
  returnBtnHooked = true
  bank:HookScript("OnShow", function()
    if Panel.showingBlizzard then showReturnButton(true) end
  end)
  bank:HookScript("OnHide", function()
    showReturnButton(false)
  end)
end

showReturnButton = function(shown)
  if not shown or not Panel.showingBlizzard then
    if returnToPadBankBtn then returnToPadBankBtn:Hide() end
    return
  end
  ensureReturnBtnHook()
  local bank = _G.BankFrame
  if type(bank) ~= "table" or not (type(bank.IsVisible) == "function" and bank:IsVisible()) then
    if returnToPadBankBtn then returnToPadBankBtn:Hide() end
    return
  end
  if not returnToPadBankBtn then
    returnToPadBankBtn = makeWoWButton(UIParent, 94, 24, "PadBank", function()
      Panel.showingBlizzard = false
      showReturnButton(false)
      Panel:ShowForBank()
    end)
    returnToPadBankBtn:SetFrameStrata("HIGH")
  end
  returnToPadBankBtn:ClearAllPoints()
  -- Inside the BankFrame title bar (left of its close button) instead of floating above it.
  returnToPadBankBtn:SetPoint("TOPRIGHT", bank, "TOPRIGHT", -38, -5)
  returnToPadBankBtn:Show()
end

local function disableTreeMouse(root, saved)
  if type(root) ~= "table" then return end
  local function visit(node)
    if type(node) ~= "table" then return end
    if not (type(node.IsProtected) == "function" and node:IsProtected()) then
      if type(node.EnableMouse) == "function" then
        local was = (type(node.IsMouseEnabled) ~= "function") or node:IsMouseEnabled()
        if was and not saved[node] then
          saved[node] = true
          pcall(node.EnableMouse, node, false)
        end
      end
    end
    if type(node.GetChildren) == "function" then
      for _, child in ipairs({ node:GetChildren() }) do visit(child) end
    end
  end
  visit(root)
end

local function restoreTreeMouse(saved)
  if type(saved) ~= "table" then return end
  for node in pairs(saved) do
    if type(node) == "table" and type(node.EnableMouse) == "function"
        and not (type(node.IsProtected) == "function" and node:IsProtected()) then
      pcall(node.EnableMouse, node, true)
    end
    saved[node] = nil
  end
end

function Panel:SuppressBlizzardBank(suppress)
  local bank = _G.BankFrame
  self.suppressedMouseFrames = self.suppressedMouseFrames or {}
  if suppress then
    self.blizzardSuppressed = true
    if type(bank) == "table" then
      pcall(bank.SetAlpha, bank, 0)
      if not ns.Compat.InCombat() then disableTreeMouse(bank, self.suppressedMouseFrames) end
    end
    for i = 7, 13 do
      local cf = _G["ContainerFrame" .. i]
      if type(cf) == "table" then
        pcall(cf.SetAlpha, cf, 0)
        if not ns.Compat.InCombat() then disableTreeMouse(cf, self.suppressedMouseFrames) end
      end
    end
  elseif self.blizzardSuppressed then
    self.blizzardSuppressed = false
    restoreTreeMouse(self.suppressedMouseFrames)
    if type(bank) == "table" then
      pcall(bank.SetAlpha, bank, 1)
      if type(bank.EnableMouse) == "function" and not (type(bank.IsProtected) == "function" and bank:IsProtected()) then
        pcall(bank.EnableMouse, bank, true)
      end
    end
    for i = 7, 13 do
      local cf = _G["ContainerFrame" .. i]
      if type(cf) == "table" then pcall(cf.SetAlpha, cf, 1) end
    end
  end
end

function Panel:SwitchToBlizzardUI()
  self.showingBlizzard = true
  self:Hide()
  self:SuppressBlizzardBank(false)
  ensureReturnBtnHook()
  if ns.bankOpen then showReturnButton(true) end
end

function Panel:CloseBank()
  if ns.bankOpen then
    self:OnBankClosed()
    ns.Compat.CloseBank()
  else
    self:Hide()
  end
end

------------------------------------------------------------------------
-- Saved Position & Bag Focus Mode (R3 — just like PadMail!)
------------------------------------------------------------------------

function Panel:SavePosition()
  local f = self.frame
  if not f or not ns.db or type(f.GetPoint) ~= "function" then return end
  local point, _, relPoint, x, y = f:GetPoint(1)
  if VALID_POINTS[point] and type(x) == "number" and type(y) == "number" then
    ns.db.panelPos = {
      point = point,
      relPoint = VALID_POINTS[relPoint] and relPoint or point,
      x = x, y = y,
    }
  end
end

function Panel:ApplyPosition()
  local f = self.frame
  if not f then return end
  f:ClearAllPoints()
  local scale = (type(f.GetScale) == "function" and f:GetScale()) or 1
  if scale <= 0 then scale = 1 end
  local p = ns.db and ns.db.panelPos
  if type(p) == "table" and VALID_POINTS[p.point] and type(p.x) == "number" and type(p.y) == "number" then
    f:SetPoint(p.point, UIParent, VALID_POINTS[p.relPoint] and p.relPoint or p.point, p.x, p.y)
    ns.Compat.ClampFrameToViewport(f, 48, 8, 8, 48)
    return
  end
  -- Smart viewport-aware side-by-side centering: keeps PadBank's portrait + 42px Left Side Tabs
  -- AND PadBag's 42px Left Side Tabs 100% on-screen with zero clipping at any resolution/UI scale!
  if ns.Compat.IsAnyBagOpen() then
    local screenW = (type(UIParent) == "table" and type(UIParent.GetWidth) == "function" and UIParent:GetWidth()) or 1366
    local bankW = posDim(f:GetWidth(), WIN_WIDTH) * scale
    local bagF = _G.PadBagPanel
    local bagScale = (bagF and type(bagF.GetScale) == "function" and bagF:GetScale()) or 1
    if bagScale <= 0 then bagScale = 1 end
    local bagW = posDim(bagF and type(bagF.GetWidth) == "function" and bagF:GetWidth(), 584) * bagScale
    local gap = math.floor(52 * bagScale)
    local leftPx = math.max(math.floor(48 * scale), math.floor((screenW - (bankW + gap + bagW)) / 2))
    f:SetPoint("LEFT", UIParent, "LEFT", math.floor(leftPx / scale), 20)
  else
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
  end
  ns.Compat.ClampFrameToViewport(f, 48, 8, 8, 48)
end

function Panel:EnsureBagReturnCatcher()
  if self.bagReturnCatcher then return self.bagReturnCatcher end
  local c = CreateFrame("Frame", "PadBankBagReturnCatcher", UIParent)
  c:SetSize(1, 1)
  c:SetPoint("CENTER")
  c:SetFrameStrata("TOOLTIP")
  c:SetFrameLevel(9997)
  c:EnableMouse(false)
  c:Hide()
  if type(c.EnableGamePadButton) == "function" then
    c:SetScript("OnGamePadButtonDown", function(selfFrame, key)
      if ns.Compat.InCombat() then return end
      local typing = type(GetCurrentKeyBoardFocus) == "function" and GetCurrentKeyBoardFocus() ~= nil
      local isSwitchKey = (key == "PADLTRIGGER" or key == "PADRTRIGGER" or key == "PADRSTICK")
      local take = (not typing) and isSwitchKey
      if type(selfFrame.SetPropagateKeyboardInput) == "function" then
        pcall(selfFrame.SetPropagateKeyboardInput, selfFrame, not take)
      end
      if take then
        local now = GetTime()
        if not _G.PadSuiteFrameSwitchAt or (now - _G.PadSuiteFrameSwitchAt) >= 0.12 then
          _G.PadSuiteFrameSwitchAt = now
          Panel:SetBagFocus(false)
          ns.Compat.PlaySound("click")
        end
      end
    end)
    c:SetScript("OnGamePadButtonUp", function(selfFrame, key)
      if ns.Compat.InCombat() then return end
      local take = (key == "PADLTRIGGER" or key == "PADRTRIGGER" or key == "PADRSTICK")
      if type(selfFrame.SetPropagateKeyboardInput) == "function" then
        pcall(selfFrame.SetPropagateKeyboardInput, selfFrame, not take)
      end
    end)
  end
  self.bagReturnCatcher = c
  return c
end

function Panel:SetBagFocus(on, skipBagNotify)
  if not self.frame then return end
  local padBagOpen = type(_G.PadBagAPI) == "table" and type(_G.PadBagAPI.IsShown) == "function" and _G.PadBagAPI.IsShown()
  on = (on == true) and (not ns.Compat.InCombat())
  if on then
    if not skipBagNotify and not ns.Compat.IsAnyBagOpen() then
      ns.Compat.OpenBags()
      padBagOpen = type(_G.PadBagAPI) == "table" and type(_G.PadBagAPI.IsShown) == "function" and _G.PadBagAPI.IsShown()
    end
    self.bagFocus = true
    self.frame.pbkPadActive = false
    if self.reqUI and self.reqUI:IsShown() then self.reqUI:Close(true) end
    if self.itemMenu and self.itemMenu:IsShown() then self:CloseItemMenu(true) end
    ns.Gamepad:ClearSelection()
    ns.Gamepad:SyncFramePad()
    if padBagOpen then
      -- PadBag owns gamepad + handles [R3] to jump straight back to PadBank!
      if self.bagReturnCatcher and self.bagReturnCatcher:IsShown() then
        if not ns.Compat.InCombat() and type(self.bagReturnCatcher.EnableGamePadButton) == "function" then
          pcall(self.bagReturnCatcher.EnableGamePadButton, self.bagReturnCatcher, false)
        end
        self.bagReturnCatcher:Hide()
      end
      if not skipBagNotify and type(_G.PadBagAPI.SetPadActive) == "function" then
        pcall(_G.PadBagAPI.SetPadActive, true)
      end
    elseif ns.Compat.IsGamepadMode() then
      local c = self:EnsureBagReturnCatcher()
      c:Show()
      if type(c.EnableGamePadButton) == "function" then pcall(c.EnableGamePadButton, c, true) end
      if type(c.SetPropagateKeyboardInput) == "function" then pcall(c.SetPropagateKeyboardInput, c, true) end
    end
  else
    self.bagFocus = false
    if not skipBagNotify and padBagOpen and type(_G.PadBagAPI.SetPadActive) == "function" then
      pcall(_G.PadBagAPI.SetPadActive, false)
    end
    if self.bagReturnCatcher and self.bagReturnCatcher:IsShown() then
      if not ns.Compat.InCombat() and type(self.bagReturnCatcher.EnableGamePadButton) == "function" then
        pcall(self.bagReturnCatcher.EnableGamePadButton, self.bagReturnCatcher, false)
      end
      self.bagReturnCatcher:Hide()
    end
    if self.frame:IsShown() then
      self.frame.pbkPadActive = true
      ns.Gamepad:SyncFramePad()
      self:SelectInitialNode()
    end
  end
  self:UpdateChrome()
  self:UpdateTrayText()
  self:UpdatePromptBar()
end

function Panel:FocusSelf()
  if not (self.frame and self.frame:IsShown()) then return end
  if self.bagFocus or self.frame.pbkPadActive == false then
    self:SetBagFocus(false)
  end
end

function Panel:HandleBagsClick()
  if ns.Compat.IsGamepadMode() then
    if not ns.Compat.IsAnyBagOpen() then
      ns.Compat.OpenBags()
      self:SetBagFocus(true)
    else
      self:SetBagFocus(not self.bagFocus)
    end
  else
    ns.Compat.ToggleBags()
  end
  ns.Compat.PlaySound("click")
end

------------------------------------------------------------------------
-- Selected Item Inspector & Item Actions Popup ([Y])
------------------------------------------------------------------------

function Panel:UpdateInspector(rec)
  self.inspectedItem = rec
  local ins = self.vaultUI and self.vaultUI.inspector
  if not ins then return end

  if not rec or rec.empty then
    ins.slot.icon:SetTexture("Interface\\Icons\\INV_Box_01")
    ins.slot.icon:SetAlpha(0.35)
    ins.slot.icon:Show()
    ins.slot.count:SetText("")
    if type(ins.slot.SetBackdropBorderColor) == "function" then
      ins.slot:SetBackdropBorderColor(unpack(COLOR.emptyBd))
    end
    ins.name:SetText("|cffc4baa6" .. (rec and ns.L("inspEmptySlot") or ns.L("inspSelectItem")) .. "|r")
    local defaultHint = ns.Compat.ShouldShowGamepadHints()
      and ns.L("inspHintDefaultPad", ns.Compat.KeyGlyph("PAD3", 14), ns.Compat.KeyGlyph("PAD1", 14))
      or ns.L("inspHintDefaultMKB")
    ins.meta:SetText(rec and string.format("%s · #%d", rec.tabName or "Bank", rec.slot or 0) or defaultHint)
    ins.counts:SetText("")
    ins.loc:SetText("")
    return
  end

  ins.slot.icon:SetTexture(rec.icon)
  ins.slot.icon:SetAlpha(1)
  ins.slot.icon:Show()
  ins.slot.count:SetText(rec.count > 1 and tostring(rec.count) or "")
  if type(ins.slot.SetBackdropBorderColor) == "function" then
    ins.slot:SetBackdropBorderColor(qualityBorder(rec.quality))
  end

  local r, g, b = ns.Compat.GetItemQualityColor(rec.quality)
  ins.name:SetText(rec.name or "")
  ins.name:SetTextColor(r or 1, g or 1, b or 1)

  local parts = {}
  if rec.itemSubType and rec.itemSubType ~= "" then parts[#parts + 1] = rec.itemSubType
  elseif rec.itemType and rec.itemType ~= "" then parts[#parts + 1] = rec.itemType end
  if rec.ilvl and rec.ilvl > 1 then parts[#parts + 1] = "iLvl " .. rec.ilvl end
  if ns.Engine.vaultType ~= "warband" and ns.Requests and ns.Requests.GetItemSummary then
    local bind = (not rec.offline and ns.Compat.GetBagItemBindState)
      and ns.Compat.GetBagItemBindState(rec.bag, rec.slot, rec.isBound, rec.bindType, rec.link) or nil
    local isSoulbound = (rec.offline and (rec.isBound == true)) or (bind == "soulbound")
    if not isSoulbound then
      local sum = ns.Requests:GetItemSummary(rec.itemID, rec.name, rec.link)
      if sum and sum.othersQty > 0 then
        parts[#parts + 1] = "|cff5ce1ff" .. ns.Compat.IconMarkup("Interface\\Icons\\INV_Letter_15", 11) .. " " .. ns.L("reqShortTag", sum.othersQty) .. "|r"
      end
    end
  end
  if ns.bankOpen and not rec.offline and ns.Compat.ACTION_ICONS and ns.Compat.ACTION_ICONS.withdraw then
    parts[#parts + 1] = ns.Compat.IconMarkup(ns.Compat.ACTION_ICONS.withdraw, 12) .. " |cffffd200" .. ns.L("menuWithdrawAll") .. "|r"
  end
  ins.meta:SetText(table.concat(parts, " · "))

  local inBags = (ns.Engine.bagItemCounts and ns.Engine.bagItemCounts[rec.itemID]) or 0
  local inBank = (ns.Engine.bankItemCounts and ns.Engine.bankItemCounts[rec.itemID]) or (rec.count or 1)
  ins.counts:SetText(ns.L("inspCounts", inBags, inBank))
  ins.loc:SetText(string.format("%s · #%d", rec.tabName or "Bank", rec.slot or 0))
end

local function isCursorBusy()
  return (type(CursorHasItem) == "function" and CursorHasItem())
    or (type(CursorHasSpell) == "function" and CursorHasSpell())
    or (type(CursorHasMoney) == "function" and CursorHasMoney())
    or (type(CursorHasMacro) == "function" and CursorHasMacro())
end

local function positionCursorBadge(badge)
  if type(GetCursorPosition) ~= "function" then return end
  local cx, cy = GetCursorPosition()
  local scale = (UIParent and type(UIParent.GetEffectiveScale) == "function" and UIParent:GetEffectiveScale()) or 1
  if scale <= 0 then scale = 1 end
  if badge._lastCx == cx and badge._lastCy == cy and badge._lastScale == scale then return end
  badge._lastCx = cx
  badge._lastCy = cy
  badge._lastScale = scale
  badge:ClearAllPoints()
  badge:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", (cx / scale) + 14, (cy / scale) - 14)
end

local function ensureActionCursorBadge(panel)
  local badge = panel._cursorBadge
  if type(badge) == "table" then return badge end
  local f = CreateFrame("Frame", nil, UIParent)
  f:SetSize(26, 26)
  f:SetFrameStrata("TOOLTIP")
  f:SetFrameLevel(100)
  f:EnableMouse(false)
  f.shadow = f:CreateTexture(nil, "BORDER")
  f.shadow:SetPoint("TOPLEFT", 1.5, -1.5)
  f.shadow:SetPoint("BOTTOMRIGHT", 1.5, -1.5)
  f.shadow:SetTexCoord(0, 1, 0, 1)
  f.shadow:SetVertexColor(0, 0, 0, 0.55)
  f.icon = f:CreateTexture(nil, "ARTWORK")
  f.icon:SetAllPoints()
  f.icon:SetTexCoord(0, 1, 0, 1)
  f:Hide()
  panel._cursorBadge = f
  return f
end

local function hideActionCursorBadge(panel)
  local badge = panel._cursorBadge
  if type(badge) == "table" then
    badge:SetScript("OnUpdate", nil)
    badge:Hide()
  end
end

local function isItemMenuOpen(panel)
  return panel.itemMenu and panel.itemMenu:IsShown() and (not panel.itemMenu._paClosing)
end

local function cursorBadgeOnUpdate(selfB, elapsed)
  local slot = Panel._hoveredSlot
  if not Panel.frame or not Panel.frame:IsShown()
      or isItemMenuOpen(Panel)
      or (Panel.reqUI and Panel.reqUI:IsShown())
      or isCursorBusy()
      or Panel._lastPadMode == true
      or (slot and (not slot:IsVisible() or (type(slot.IsMouseOver) == "function" and not slot:IsMouseOver()))) then
    Panel._hoveredSlot = nil
    Panel:SetActionCursor(nil)
    return
  end
  local acc = (selfB._padCheckAcc or 0) + (tonumber(elapsed) or 0.016)
  if acc >= 0.2 then
    selfB._padCheckAcc = 0
    if ns.Compat.IsGamepadMode() or ns.Compat.ConsolePortActive() then
      Panel._hoveredSlot = nil
      Panel:SetActionCursor(nil)
      return
    end
  else
    selfB._padCheckAcc = acc
  end
  positionCursorBadge(selfB)
end

-- Borderless 26x26 transparent cutout icon beside the pointer in MKB mode
-- (matches PadBag's unified action-cutout style).
function Panel:SetActionCursor(iconPath, ownerSlot)
  if ownerSlot ~= nil then self._hoveredSlot = ownerSlot end
  local padLike = ns.Compat.IsGamepadMode() or ns.Compat.ConsolePortActive()
  local blocked = padLike or isCursorBusy()
    or isItemMenuOpen(self)
    or (self.reqUI and self.reqUI:IsShown())
    or (self.frame and not self.frame:IsShown())
  if type(iconPath) ~= "string" or iconPath == "" or blocked then
    hideActionCursorBadge(self)
    return
  end
  local badge = ensureActionCursorBadge(self)
  if self._cursorBadgeIcon ~= iconPath then
    badge.shadow:SetTexture(iconPath)
    badge.icon:SetTexture(iconPath)
    self._cursorBadgeIcon = iconPath
  end
  positionCursorBadge(badge)
  if not badge:IsShown() then
    badge._padCheckAcc = 0
    badge:Show()
    badge:SetScript("OnUpdate", cursorBadgeOnUpdate)
  end
end

function Panel:BuildItemMenu(host)
  local catcher = CreateFrame("Button", nil, UIParent)
  catcher:SetAllPoints(UIParent)
  catcher:SetFrameStrata("HIGH")
  catcher:SetFrameLevel(10)
  catcher:EnableMouse(true)
  catcher:Hide()
  catcher:SetScript("OnClick", function() Panel:CloseItemMenu() end)

  local okP, pop = pcall(CreateFrame, "Frame", "PadBankItemMenu", host, "BackdropTemplate")
  if not okP or type(pop) ~= "table" then pop = CreateFrame("Frame", "PadBankItemMenu", host) end
  if type(pop.SetFixedFrameStrata) == "function" then pcall(pop.SetFixedFrameStrata, pop, true) end
  pop:SetFrameStrata("DIALOG")
  pop:SetFrameLevel(20)
  pop:SetSize(240, 190)
  pop:SetClampedToScreen(true)
  pop:SetPoint("TOPRIGHT", host, "TOPRIGHT", -12, -66)
  pop:EnableMouse(true)
  if type(pop.SetBackdrop) == "function" then
    pop:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 2 })
    pop:SetBackdropColor(unpack(COLOR.popBg))
    pop:SetBackdropBorderColor(unpack(COLOR.popBd))
    if ns.Compat and ns.Compat.RegisterThemedBackdrop then
      ns.Compat.RegisterThemedBackdrop(pop, "popBg", "popBd")
    end
  end
  if ns.Anim and ns.Anim.AttachPopupAnim then
    ns.Anim:AttachPopupAnim(pop, 8, 0)
  end
  pop:SetScript("OnHide", function() catcher:Hide() end)
  pop:Hide()
  pop.catcher = catcher

  pop.title = setShadow(ns.Fonts:String(pop, "OVERLAY", "NormalSmall"))
  pop.title:SetPoint("TOPLEFT", 9, -8)
  pop.title:SetPoint("RIGHT", -30, 0)
  pop.title:SetJustifyH("LEFT")
  pop.title:SetMaxLines(1)
  pop.title:SetWordWrap(false)
  pop.title:SetTextColor(unpack(COLOR.gold))

  local closeBtn = ns.Compat.CreateCloseButton(pop, 22, function() Panel:CloseItemMenu() end)
  closeBtn:SetPoint("TOPRIGHT", -3, -3)
  closeBtn.pbkSkipPad = true
  closeBtn.pbkPadFocus = false
  pop.closeBtn = closeBtn

  pop.btns = {}
  for i = 1, 6 do
    local okB, b = pcall(CreateFrame, "Button", nil, pop, "BackdropTemplate")
    if not okB or type(b) ~= "table" then b = CreateFrame("Button", nil, pop) end
    b:SetHeight(24)
    b:SetPoint("TOPLEFT", 8, -30 - (i - 1) * 28)
    b:SetPoint("TOPRIGHT", -8, -30 - (i - 1) * 28)
    if type(b.SetBackdrop) == "function" then
      b:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
      b:SetBackdropColor(unpack(COLOR.rowBg))
      b:SetBackdropBorderColor(unpack(COLOR.rowBd))
      if ns.Compat and ns.Compat.RegisterThemedBackdrop then
        ns.Compat.RegisterThemedBackdrop(b, "rowBg", "rowBd", { bgField = "pbkBaseBg", bdField = "pbkBaseBd" })
      end
    end
    b.label = setShadow(ns.Fonts:String(b, "OVERLAY", "HighlightSmall"))
    b.label:SetPoint("LEFT", 8, 0)
    b.label:SetPoint("RIGHT", -8, 0)
    b.label:SetJustifyH("LEFT")
    b.label:SetTextColor(unpack(COLOR.cream))
    b.pbkShowArrow = true
    b:SetScript("OnEnter", function(self)
      if type(self.SetBackdropColor) == "function" then
        self:SetBackdropColor(unpack(COLOR.rowHov))
        self:SetBackdropBorderColor(1, 0.85, 0.30, 1)
      end
    end)
    b:SetScript("OnLeave", function(self)
      if type(self.SetBackdropColor) == "function" then
        self:SetBackdropColor(unpack(COLOR.rowBg))
        self:SetBackdropBorderColor(unpack(COLOR.rowBd))
      end
    end)
    b:SetScript("OnClick", function(self)
      if type(self.pbkRun) == "function" then self.pbkRun() end
    end)
    pop.btns[i] = b
  end
  self.itemMenu = pop
  return pop
end

local function bindRecToActionBar(rec)
  local status, slot = ns.Compat.PlaceBagItemOnActionBar(rec.bag, rec.slot, rec.itemID or rec.id)
  if status == "bound" then
    ns.Print(ns.L("chatBoundActionBar", rec.name or "", slot or 0))
    ns.Compat.PlaySound("done")
  elseif status == "already" then
    ns.Print(ns.L("chatActionBarAlready", rec.name or "", slot or 0))
  elseif status == "cursor" then
    ns.Print(ns.L("chatCursorBusy"))
  elseif status == "full" then
    ns.Print(ns.L("chatActionBarFull"))
  elseif status == "combat" then
    ns.Print(ns.L("chatCombatBlocked"))
  else
    ns.Print(ns.L("chatActionBarFail", rec.name or ""))
  end
  Panel:RequestRefresh()
end

function Panel:OpenItemMenu(rec, anchorNode)
  if not rec or rec.empty or not self.itemMenu then return end
  if self.reqUI and self.reqUI:IsShown() then self.reqUI:Close() end
  self._hoveredSlot = nil
  self:SetActionCursor(nil)
  local pop = self.itemMenu
  self.menuAnchorNode = anchorNode
  pop.title:SetText(ns.Compat.IconMarkup(rec.icon, 14) .. " " .. tostring(rec.name or ""))

  local actions = {}
  if ns.bankOpen and not rec.offline then
    actions[#actions + 1] = {
      text = "|cffffd200" .. ns.L("menuWithdrawAll") .. "|r",
      run = function()
        local ok, msg = ns.Engine:WithdrawSingle(rec.bag, rec.slot)
        if not ok and msg then ns.Engine.statusText = msg end
        Panel:CloseItemMenu()
        Panel:RequestRefresh()
      end,
    }
    if (rec.count or 1) > 1 then
      actions[#actions + 1] = {
        text = ns.L("menuWithdrawOne"),
        run = function()
          local ok, msg = ns.Engine:WithdrawSingle(rec.bag, rec.slot, 1)
          if not ok and msg then ns.Engine.statusText = msg end
          Panel:CloseItemMenu()
          Panel:RequestRefresh()
        end,
      }
      actions[#actions + 1] = {
        text = ns.L("menuWithdrawHalf", math.floor(rec.count / 2)),
        run = function()
          local ok, msg = ns.Engine:WithdrawSingle(rec.bag, rec.slot, math.max(1, math.floor(rec.count / 2)))
          if not ok and msg then ns.Engine.statusText = msg end
          Panel:CloseItemMenu()
          Panel:RequestRefresh()
        end,
      }
    end
    if rec.bag ~= nil and rec.slot ~= nil then
      local existingSlot = (rec.itemID or rec.id) and ns.Compat.FindItemActionSlot(rec.itemID or rec.id)
      local emptySlot = (not existingSlot) and ns.Compat.FindEmptyActionSlot()
      local bindText = existingSlot and ns.L("menuOnActionBar", existingSlot)
        or (emptySlot and ("|cffffd200" .. ns.L("menuBindActionBar", emptySlot) .. "|r") or ns.L("menuActionBarFull"))
      actions[#actions + 1] = {
        text = bindText,
        run = function()
          Panel:CloseItemMenu()
          bindRecToActionBar(rec)
        end,
      }
    end
  end
  if rec.link and (not ns.Compat.IsGamepadMode() or (type(ChatEdit_GetActiveWindow) == "function" and ChatEdit_GetActiveWindow() ~= nil)) then
    actions[#actions + 1] = {
      text = ns.L("menuLinkChat"),
      run = function()
        local box = type(ChatEdit_GetActiveWindow) == "function" and ChatEdit_GetActiveWindow() or nil
        if box and type(box.Insert) == "function" then
          pcall(box.Insert, box, rec.link)
        elseif not ns.Compat.IsGamepadMode() and type(ChatEdit_InsertLink) == "function" then
          pcall(ChatEdit_InsertLink, rec.link)
        end
        ns.Compat.PlaySound("click")
        Panel:CloseItemMenu()
      end,
    }
  end
  if not ns.Compat.IsGamepadMode() and rec.link and (rec.classID == 2 or rec.classID == 4) and type(DressUpItemLink) == "function" then
    actions[#actions + 1] = {
      text = ns.L("menuDressUp"),
      run = function()
        pcall(DressUpItemLink, rec.link)
        ns.Compat.PlaySound("click")
        Panel:CloseItemMenu()
      end,
    }
  end

  if #actions == 0 then return end
  for i = 1, #pop.btns do
    local b = pop.btns[i]
    local a = actions[i]
    if a then
      b.label:SetText(a.text)
      b.pbkRun = a.run
      b:Show()
    else
      b.pbkRun = nil
      b:Hide()
    end
  end
  pop:SetHeight(36 + #actions * 28)
  pop:ClearAllPoints()
  pop:SetPoint("TOPRIGHT", self.frame, "TOPRIGHT", -12, -66)
  if pop.catcher then
    pop.catcher:SetFrameStrata("HIGH")
    pop.catcher:SetFrameLevel(10)
    pop.catcher:Show()
  end
  pop:SetFrameStrata("DIALOG")
  pop:SetFrameLevel(20)
  pop:Show()
  if type(pop.Raise) == "function" then pcall(pop.Raise, pop) end
  if type(pop._animOpen) == "function" then pop:_animOpen() end
  self.frame.pbkPopup = pop
  if ns.Compat.IsGamepadMode() and not ns.Compat.ConsolePortActive() then
    local nodes = ns.Gamepad:CollectNodes(self.frame)
    if nodes[1] then ns.Gamepad:SelectNode(self.frame, nodes[1]) end
  end
end

function Panel:CloseItemMenu(instant)
  local pop = self.itemMenu
  if self.frame and self.frame.pbkPopup == pop then self.frame.pbkPopup = nil end
  if pop and pop.catcher then pop.catcher:Hide() end
  if pop and pop:IsShown() then
    if instant or ns.Compat.InCombat() or type(pop._animClose) ~= "function" then
      if type(pop._animSnapHide) == "function" then pop:_animSnapHide() else pop:Hide() end
    else
      pop:_animClose(false)
    end
  end
  if (not instant) and (not self.bagFocus) and self.frame and self.frame:IsShown()
      and self.frame.pbkPadActive ~= false
      and ns.Compat.IsGamepadMode() and not ns.Compat.ConsolePortActive() then
    local target = (self.menuAnchorNode and self.menuAnchorNode:IsVisible()) and self.menuAnchorNode or nil
    if not target then
      local nodes = ns.Gamepad:CollectNodes(self.frame)
      target = nodes[1]
    end
    if target then ns.Gamepad:SelectNode(self.frame, target) end
  end
end

------------------------------------------------------------------------
-- Pane Builders (Vault | Deposit | Alts | Settings)
------------------------------------------------------------------------

local function createBankSlotButton(parent)
  local okS, s = pcall(CreateFrame, "Button", nil, parent, "BackdropTemplate")
  if not okS or type(s) ~= "table" then s = CreateFrame("Button", nil, parent) end
  s:SetSize(36, 36)
  s:RegisterForClicks("LeftButtonUp", "RightButtonUp", "MiddleButtonUp")
  s:RegisterForDrag("LeftButton")
  if type(s.SetBackdrop) == "function" then
    s:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 2 })
    s:SetBackdropColor(unpack(COLOR.emptyBg))
    s:SetBackdropBorderColor(unpack(COLOR.emptyBd))
  end
  s.icon = s:CreateTexture(nil, "ARTWORK")
  s.icon:SetPoint("TOPLEFT", 2, -2)
  s.icon:SetPoint("BOTTOMRIGHT", -2, 2)
  s.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  s.icon:Hide()

  s.count = setShadow(ns.Fonts:String(s, "OVERLAY", "Number"))
  s.count:SetPoint("BOTTOMRIGHT", -2, 2)
  s.ilvl = setShadow(ns.Fonts:String(s, "OVERLAY", "Number"))
  s.ilvl:SetPoint("TOPLEFT", 2, -2)
  s.ilvl:SetTextColor(1, 0.90, 0.48)
  s.pbkBankSlot = true
  s.pbkPadFocus = false
  s:Hide()

  s:SetScript("OnDragStart", function(selfBtn)
    if ns.bankOpen and not ns.Compat.InCombat() and selfBtn.pbkRec and not selfBtn.pbkRec.empty and not selfBtn.pbkRec.offline then
      ns.Compat.PickupBagItem(selfBtn.pbkRec.bag, selfBtn.pbkRec.slot)
      Panel:RequestRefresh()
    end
  end)
  s:SetScript("OnReceiveDrag", function(selfBtn)
    if ns.bankOpen and not ns.Compat.InCombat() and selfBtn.pbkRec and not selfBtn.pbkRec.offline then
      ns.Compat.PickupBagItem(selfBtn.pbkRec.bag, selfBtn.pbkRec.slot)
      Panel:RequestRefresh()
    end
  end)
  s:SetScript("OnMouseDown", function()
    if ns.Compat and ns.Compat.NotifyInputActivity then ns.Compat.NotifyInputActivity(false) end
  end)
  s:SetScript("OnClick", function(selfBtn, mouseBtn)
    local rec = selfBtn.pbkRec
    if not rec then return end
    if rec.offline then
      if rec.link and IsShiftKeyDown() and type(ChatEdit_GetActiveWindow) == "function" and ChatEdit_GetActiveWindow() then
        local box = ChatEdit_GetActiveWindow()
        if box and type(box.Insert) == "function" then pcall(box.Insert, box, rec.link) end
      end
      return
    end
    local altHeld = type(IsAltKeyDown) == "function" and IsAltKeyDown()
    if (mouseBtn == "MiddleButton" or (mouseBtn == "RightButton" and altHeld))
        and not rec.empty and not ns.Compat.InCombat() then
      Panel:OpenItemMenu(rec, selfBtn)
      return
    end
    if mouseBtn == "RightButton" then
      if not rec.empty then
        local ok, msg = ns.Engine:WithdrawSingle(rec.bag, rec.slot)
        if not ok and msg then ns.Engine.statusText = msg end
        Panel:RequestRefresh()
      end
    else
      if not rec.empty then
        if IsShiftKeyDown() and rec.link then
          if type(ChatEdit_GetActiveWindow) == "function" and ChatEdit_GetActiveWindow() then
            local box = ChatEdit_GetActiveWindow()
            if box and type(box.Insert) == "function" then pcall(box.Insert, box, rec.link) end
            return
          elseif (rec.count or 1) > 1 and type(StackSplitFrame) == "table" and type(StackSplitFrame.OpenStackSplitFrame) == "function" then
            selfBtn.SplitStack = function(_, split) ns.Compat.SplitBagItem(rec.bag, rec.slot, split) end
            pcall(StackSplitFrame.OpenStackSplitFrame, StackSplitFrame, rec.count, selfBtn, "BOTTOMRIGHT", "TOPRIGHT")
            return
          elseif not ns.Compat.IsGamepadMode() and type(HandleModifiedItemClick) == "function" then
            pcall(HandleModifiedItemClick, rec.link)
            return
          end
        elseif IsControlKeyDown() and not ns.Compat.IsGamepadMode() and rec.link and type(DressUpItemLink) == "function" then
          pcall(DressUpItemLink, rec.link)
          return
        end
      end
      if ns.bankOpen and not ns.Compat.InCombat() then
        ns.Compat.PickupBagItem(rec.bag, rec.slot)
        ns.Compat.PlaySound("click")
        Panel:RequestRefresh()
      end
    end
  end)
  s:SetScript("OnEnter", function(selfBtn)
    local rec = selfBtn.pbkRec
    Panel:UpdateInspector(rec)
    if ns.bankOpen and rec and not rec.empty and not rec.offline and not rec.locked then
      Panel:SetActionCursor(ns.Compat.ACTION_ICONS and ns.Compat.ACTION_ICONS.withdraw, selfBtn)
    else
      Panel:SetActionCursor(nil)
    end
    if GameTooltip and rec and not rec.empty then
      GameTooltip:SetOwner(selfBtn, "ANCHOR_RIGHT")
      if rec.offline or not ns.bankOpen then
        if rec.link then pcall(GameTooltip.SetHyperlink, GameTooltip, rec.link) end
      elseif rec.bag == (BANK_CONTAINER or -1) and type(BankButtonIDToInvSlotID) == "function" then
        local ok = pcall(GameTooltip.SetInventoryItem, GameTooltip, "player", BankButtonIDToInvSlotID(rec.slot))
        if not ok and rec.link then pcall(GameTooltip.SetHyperlink, GameTooltip, rec.link) end
      elseif rec.bag == (REAGENTBANK_CONTAINER or -3) and type(ReagentBankButtonIDToInvSlotID) == "function" then
        local ok = pcall(GameTooltip.SetInventoryItem, GameTooltip, "player", ReagentBankButtonIDToInvSlotID(rec.slot))
        if not ok and rec.link then pcall(GameTooltip.SetHyperlink, GameTooltip, rec.link) end
      else
        local ok = pcall(GameTooltip.SetBagItem, GameTooltip, rec.bag, rec.slot)
        if not ok and rec.link then pcall(GameTooltip.SetHyperlink, GameTooltip, rec.link) end
      end
      if ns.Engine.vaultType ~= "warband" and ns.Requests and ns.Requests.AddTooltipLines then
        local bind = (not rec.offline and ns.Compat.GetBagItemBindState)
          and ns.Compat.GetBagItemBindState(rec.bag, rec.slot, rec.isBound, rec.bindType, rec.link) or nil
        local isSoulbound = (rec.offline and (rec.isBound == true)) or (bind == "soulbound")
        ns.Requests:AddTooltipLines(GameTooltip, rec.itemID, rec.name, isSoulbound, rec.link)
      end
      GameTooltip:Show()
    end
  end)
  s:SetScript("OnLeave", function(selfBtn)
    if Panel._hoveredSlot == selfBtn then Panel._hoveredSlot = nil end
    Panel:SetActionCursor(nil)
    if GameTooltip then GameTooltip:Hide() end
  end)
  s.pbkHover = attachSlotHover(s)
  s.pbkOverlayHost = attachSlotOverlayHost(s)
  if ns.Requests and ns.Requests.AttachBadge then ns.Requests:AttachBadge(s, "live") end
  return s
end

local function buildVaultHero(heroPane, topBar)
  local ui = {}
  Panel.vaultUI = ui
  local barHost = topBar or heroPane

  -- SINGLE-ROW ICON TOOLBAR (24px) inside topBar beside portrait: Search Box (flex) | [R-Stick] 5 Category Icon Pills | Match, Reag, WithdrawCat, Sort, Group, +Tab, Warband Icons
  local searchBox, searchEdit = makeSearchBox(barHost, ns.L("searchPlaceholder"), function(txt)
    Panel.searchText = txt
    Panel:Refresh()
  end)
  searchBox:SetHeight(24)
  searchBox:SetPoint("TOPLEFT", barHost, "TOPLEFT", 4, -3)
  ui.searchBox = searchBox
  ui.searchEdit = searchEdit

  ui.utilWarband = makeQuietToolBtn(barHost, 30, 24, function()
    local nextV = (ns.Engine.vaultType == "warband") and "character" or "warband"
    ns.Engine.vaultType = nextV
    Panel.filterTabIdx = nil
    ns.Compat.PlaySound("click")
    Panel:Refresh()
  end)
  ui.utilWarband:Hide()

  ui.utilBuy = makeQuietToolBtn(barHost, 30, 24, function()
    ns.Engine:HandleBuySlot()
  end)
  ui.utilBuy:Hide()

  ui.utilGroup = makeQuietToolBtn(barHost, 28, 24, function()
    ns.Set("groupByCategory", not (ns.db and ns.db.groupByCategory == true))
    ns.Compat.PlaySound("click")
  end)

  ui.utilSort = makeQuietToolBtn(barHost, 28, 24, function()
    ns.Engine:StartSort()
  end)

  ui.utilWithdraw = makeQuietToolBtn(barHost, 38, 24, function()
    ns.Engine:StartBatch("withdraw_filtered", nil, Panel.filterCat, Panel.searchText, Panel.filterTabIdx)
  end)

  ui.utilReq = makeQuietToolBtn(barHost, 40, 24, function()
    ns.Engine:StartBatch("withdraw_requested")
  end)
  ui.utilReq:Hide()

  ui.utilReag = makeQuietToolBtn(barHost, 38, 24, function()
    ns.Engine:StartBatch("deposit_reagents")
  end)

  ui.utilMatch = makeQuietToolBtn(barHost, 38, 24, function()
    ns.Engine:StartBatch("deposit_matching")
  end)

  ui.ltGlyph = setShadow(ns.Fonts:String(barHost, "OVERLAY", "HighlightSmall"))
  ui.ltGlyph:Hide()

  ui.catBtns = {}
  for i, c in ipairs(CATEGORIES) do
    local okC, b = pcall(CreateFrame, "Button", nil, barHost, "BackdropTemplate")
    if not okC or type(b) ~= "table" then b = CreateFrame("Button", nil, barHost) end
    b:SetSize(28, 24)
    if type(b.SetBackdrop) == "function" then
      b:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    end
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetSize(16, 16)
    b.icon:SetPoint("CENTER", 0, 1)
    b.icon:SetTexture(c.icon)
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.activeBar = b:CreateTexture(nil, "OVERLAY")
    b.activeBar:SetHeight(2)
    b.activeBar:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 2, 1)
    b.activeBar:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -2, 1)
    b.activeBar:SetColorTexture(1.0, 0.86, 0.28, 1.0)
    b.activeBar:Hide()
    b.pbkCatKey = c.key
    b.pbkLabelKey = c.labelKey
    b:SetScript("OnClick", function(selfBtn)
      if selfBtn.pbkDisabled then return end
      Panel.filterCat = selfBtn.pbkCatKey
      Panel.toolbarFocusIdx = i
      ns.Compat.PlaySound("click")
      Panel:Refresh()
    end)
    b:SetScript("OnEnter", function(selfBtn)
      local tip = ns.L(selfBtn.pbkLabelKey)
      Panel.hoverTip = tip
      Panel:UpdateTrayText()
      if GameTooltip and not ns.Compat.IsGamepadMode() and tip then
        GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
        GameTooltip:SetText(tip, 1, 0.85, 0.30)
        GameTooltip:Show()
      end
      if not selfBtn.pbkDisabled and type(selfBtn.SetBackdropBorderColor) == "function" and Panel.filterCat ~= selfBtn.pbkCatKey then
        selfBtn:SetBackdropBorderColor(0.95, 0.80, 0.30, 1)
      end
    end)
    b:SetScript("OnLeave", function(selfBtn)
      if Panel.hoverTip == ns.L(selfBtn.pbkLabelKey) then
        Panel.hoverTip = nil
        Panel:UpdateTrayText()
      end
      if GameTooltip then GameTooltip:Hide() end
      if type(selfBtn.SetBackdropBorderColor) == "function" then
        local active = (Panel.filterCat == selfBtn.pbkCatKey)
        selfBtn:SetBackdropBorderColor(unpack(active and COLOR.hotBd or COLOR.rowBd))
      end
    end)
    ui.catBtns[i] = b
  end

  -- Sticky Bank Tab / Classic Bag Slot Strip above ScrollFrame
  local tabBar = CreateFrame("Frame", nil, heroPane)
  tabBar:SetHeight(28)
  tabBar:SetPoint("TOPLEFT", heroPane, "TOPLEFT", 0, 0)
  tabBar:SetPoint("TOPRIGHT", heroPane, "TOPRIGHT", 0, 0)
  tabBar:Hide()
  ui.tabBar = tabBar

  local tabAllBtn = makeQuietToolBtn(tabBar, 46, 24, function()
    Panel.filterTabIdx = nil
    ns.Compat.PlaySound("click")
    Panel:Refresh()
  end)
  tabAllBtn:SetPoint("LEFT", tabBar, "LEFT", 0, 0)
  ui.tabAllBtn = tabAllBtn

  local tabBuyBtn = makeQuietToolBtn(tabBar, 96, 24, function()
    ns.Engine:HandleBuySlot()
  end)
  tabBuyBtn:SetPoint("RIGHT", tabBar, "RIGHT", 0, 0)
  tabBuyBtn:Hide()
  ui.tabBuyBtn = tabBuyBtn

  -- BOTTOM COMPACT FOOTER (46px): Full-width Inspector Strip
  local footer = CreateFrame("Frame", nil, heroPane)
  footer:SetHeight(46)
  footer:SetPoint("BOTTOMLEFT", heroPane, "BOTTOMLEFT", 0, 0)
  footer:SetPoint("BOTTOMRIGHT", heroPane, "BOTTOMRIGHT", 0, 0)
  ui.footer = footer

  -- Scrollable Vault Grid Viewport (handles 5-8 bank tabs / 588+ slots without overflowing off-screen)
  local scrollFrame = CreateFrame("ScrollFrame", nil, heroPane)
  scrollFrame:SetPoint("TOPLEFT", heroPane, "TOPLEFT", 0, -2)
  scrollFrame:SetPoint("BOTTOMRIGHT", footer, "TOPRIGHT", 0, 6)
  if type(scrollFrame.SetClipsChildren) == "function" then scrollFrame:SetClipsChildren(true) end
  scrollFrame:EnableMouseWheel(true)
  scrollFrame.pbkMaxScroll = 0
  scrollFrame.pbkScrollStep = 40
  scrollFrame:SetScript("OnMouseWheel", function(sf, delta)
    Panel:ScrollVaultBy(-((delta or 0) * (sf.pbkScrollStep or 40)))
  end)
  ui.scrollFrame = scrollFrame

  local scrollChild = CreateFrame("Frame", nil, scrollFrame)
  scrollChild:SetSize(560, 320)
  scrollFrame:SetScrollChild(scrollChild)
  ui.scrollChild = scrollChild

  local scrollTrack = CreateFrame("Frame", nil, heroPane)
  scrollTrack:SetWidth(5)
  scrollTrack:SetPoint("TOPRIGHT", scrollFrame, "TOPRIGHT", -1, -2)
  scrollTrack:SetPoint("BOTTOMRIGHT", scrollFrame, "BOTTOMRIGHT", -1, 2)
  scrollTrack.bg = scrollTrack:CreateTexture(nil, "BACKGROUND")
  scrollTrack.bg:SetAllPoints()
  scrollTrack.bg:SetColorTexture(unpack(COLOR.rowBg))
  scrollTrack.thumb = scrollTrack:CreateTexture(nil, "ARTWORK")
  scrollTrack.thumb:SetWidth(5)
  scrollTrack.thumb:SetPoint("TOP", scrollTrack, "TOP", 0, 0)
  scrollTrack.thumb:SetHeight(24)
  scrollTrack.thumb:SetColorTexture(unpack(COLOR.hotBd))
  if ns.Compat and ns.Compat.RegisterThemedCallback then
    ns.Compat.RegisterThemedCallback(function()
      if type(scrollTrack.bg.SetColorTexture) == "function" then
        scrollTrack.bg:SetColorTexture(unpack(COLOR.rowBg))
      end
      if type(scrollTrack.thumb.SetColorTexture) == "function" then
        scrollTrack.thumb:SetColorTexture(unpack(COLOR.hotBd))
      end
    end)
  end
  scrollTrack:Hide()
  ui.scrollTrack = scrollTrack

  -- Reusable section headers for grouped "All" category view (non-focusable)
  ui.groupHeaders = {}
  for i = 1, 8 do
    local h = CreateFrame("Frame", nil, scrollChild)
    h:SetHeight(16)
    h.pbkSkipPad = true
    h.label = ns.Fonts:Ink(h, "OVERLAY", "NormalSmall")
    h.label:SetPoint("LEFT", 1, 0)
    h.rule = h:CreateTexture(nil, "ARTWORK")
    h.rule:SetHeight(1)
    h.rule:SetPoint("BOTTOMLEFT", 0, 0)
    h.rule:SetPoint("BOTTOMRIGHT", 0, 0)
    h.rule:SetColorTexture(unpack(COLOR.inkRule))
    if ns.Compat and ns.Compat.RegisterThemedRule then ns.Compat.RegisterThemedRule(h.rule) end
    h:Hide()
    ui.groupHeaders[i] = h
  end

  -- Dynamic Bank Slot Pool (grows on demand inside ScrollFrame!)
  ui.slots = {}
  for i = 1, INITIAL_BANK_SLOTS do
    ui.slots[i] = createBankSlotButton(scrollChild)
  end

  ui.tabBtns = {}
  for i = 1, 8 do
    local okT, b = pcall(CreateFrame, "Button", nil, tabBar, "BackdropTemplate")
    if not okT or type(b) ~= "table" then b = CreateFrame("Button", nil, tabBar) end
    b:SetSize(48, 22)
    b.pbkBaseBg = COLOR.rowBg
    b.pbkBaseBd = COLOR.rowBd
    if type(b.SetBackdrop) == "function" then
      b:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
      b:SetBackdropColor(unpack(COLOR.rowBg))
      b:SetBackdropBorderColor(unpack(COLOR.rowBd))
      if ns.Compat and ns.Compat.RegisterThemedBackdrop then
        ns.Compat.RegisterThemedBackdrop(b, "rowBg", "rowBd", { bgField = "pbkBaseBg", bdField = "pbkBaseBd" })
      end
    end
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetSize(15, 15)
    b.icon:SetPoint("LEFT", 4, 0)
    b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    b.free = setShadow(ns.Fonts:String(b, "OVERLAY", "DisableSmall"))
    b.free:SetPoint("LEFT", b.icon, "RIGHT", 3, 0)
    b.free:SetPoint("RIGHT", -4, 0)
    b.free:SetJustifyH("RIGHT")
    b.free:SetTextColor(unpack(COLOR.cream))
    b:SetScript("OnClick", function(selfBtn)
      if not selfBtn.pbkTabIdx then return end
      if Panel.filterTabIdx == selfBtn.pbkTabIdx then Panel.filterTabIdx = nil
      else Panel.filterTabIdx = selfBtn.pbkTabIdx end
      ns.Compat.PlaySound("click")
      Panel:Refresh()
    end)
    b:SetScript("OnEnter", function(selfBtn)
      if selfBtn.pbkTabMeta then
        Panel.hoverTip = string.format("%s (%d / %d %s)", selfBtn.pbkTabMeta.name, selfBtn.pbkTabMeta.free or 0, selfBtn.pbkTabMeta.slots or 0, ns.L("lblFree"))
        Panel:UpdateTrayText()
        if GameTooltip and not ns.Compat.IsGamepadMode() then
          GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
          GameTooltip:SetText(selfBtn.pbkTabMeta.name, 1, 0.85, 0.30)
          GameTooltip:AddLine(string.format("%d / %d %s", selfBtn.pbkTabMeta.free or 0, selfBtn.pbkTabMeta.slots or 0, ns.L("lblFree")), 0.90, 0.88, 0.80)
          GameTooltip:Show()
        end
      end
    end)
    b:SetScript("OnLeave", function()
      Panel.hoverTip = nil
      Panel:UpdateTrayText()
      if GameTooltip then GameTooltip:Hide() end
    end)
    b.pbkHover = attachSlotHover(b)
    b:Hide()
    ui.tabBtns[i] = b
  end

  -- Classic bank bag slots (equipped, empty unlocked, and locked purchasable slots with padlock icon)
  ui.bagSlotBtns = {}
  for i = 1, 10 do
    local okB, b = pcall(CreateFrame, "Button", nil, tabBar, "BackdropTemplate")
    if not okB or type(b) ~= "table" then b = CreateFrame("Button", nil, tabBar) end
    b:SetSize(28, 26)
    b.pbkBaseBg = COLOR.rowBg
    b.pbkBaseBd = COLOR.rowBd
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:RegisterForDrag("LeftButton")
    if type(b.SetBackdrop) == "function" then
      b:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
      b:SetBackdropColor(unpack(COLOR.rowBg))
      b:SetBackdropBorderColor(unpack(COLOR.rowBd))
      if ns.Compat and ns.Compat.RegisterThemedBackdrop then
        ns.Compat.RegisterThemedBackdrop(b, "rowBg", "rowBd", { bgField = "pbkBaseBg", bdField = "pbkBaseBd" })
      end
    end
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetSize(20, 20)
    b.icon:SetPoint("CENTER", 0, 0)
    b.free = setShadow(ns.Fonts:String(b, "OVERLAY", "Number"))
    b.free:SetPoint("BOTTOMRIGHT", -1, 1)
    b.free:SetJustifyH("RIGHT")
    b.free:SetTextColor(unpack(COLOR.cream))
    b.pbkClassicBagSlot = true
    b:SetScript("OnMouseDown", function()
      if ns.Compat and ns.Compat.NotifyInputActivity then ns.Compat.NotifyInputActivity(false) end
    end)
    b:SetScript("OnDragStart", function(selfBtn)
      local meta = selfBtn.pbkBagSlotMeta
      if meta and meta.purchased and meta.hasBag and meta.invSlotID and ns.bankOpen and not ns.Compat.InCombat() then
        ns.Compat.InteractBankBagSlot(meta.invSlotID, true, true)
        Panel:RequestRefresh()
      end
    end)
    b:SetScript("OnReceiveDrag", function(selfBtn)
      local meta = selfBtn.pbkBagSlotMeta
      if meta and meta.purchased and meta.invSlotID and ns.bankOpen and not ns.Compat.InCombat() then
        ns.Compat.InteractBankBagSlot(meta.invSlotID, meta.hasBag, false)
        ns.Compat.PlaySound("click")
        Panel:RequestRefresh()
      end
    end)
    b:SetScript("OnClick", function(selfBtn)
      local meta = selfBtn.pbkBagSlotMeta
      if not meta then return end
      if not meta.purchased then
        ns.Engine:HandleBuySlot()
        return
      end
      if type(CursorHasItem) == "function" and CursorHasItem() and meta.invSlotID and ns.bankOpen then
        ns.Compat.InteractBankBagSlot(meta.invSlotID, meta.hasBag, false)
        ns.Compat.PlaySound("click")
        Panel:RequestRefresh()
        return
      end
      if meta.hasBag and meta.tabIndex then
        if Panel.filterTabIdx == meta.tabIndex then Panel.filterTabIdx = nil
        else Panel.filterTabIdx = meta.tabIndex end
        ns.Compat.PlaySound("click")
        Panel:Refresh()
        return
      end
      ns.Engine.statusText = ns.L("bankBagSlotEmptyTip")
      Panel:UpdateTrayText()
      ns.Compat.PlaySound("click")
    end)
    b:SetScript("OnEnter", function(selfBtn)
      local meta = selfBtn.pbkBagSlotMeta
      if not meta then return end
      if meta.purchased and meta.hasBag then
        local bName = meta.name or ("Bag " .. tostring(meta.slotIdx or ""))
        Panel.hoverTip = string.format("%s (%d / %d %s)", bName, meta.free or 0, meta.slots or 0, ns.L("lblFree"))
        Panel:UpdateTrayText()
        if GameTooltip and not ns.Compat.IsGamepadMode() then
          GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
          local okInv = meta.invSlotID and pcall(GameTooltip.SetInventoryItem, GameTooltip, "player", meta.invSlotID)
          if not okInv then GameTooltip:SetText(bName, 1, 0.85, 0.30) end
          GameTooltip:AddLine(string.format("%d / %d %s", meta.free or 0, meta.slots or 0, ns.L("lblFree")), 0.90, 0.88, 0.80)
          GameTooltip:AddLine(ns.L("bankBagSlotFilterTip"), 0.72, 0.86, 0.72)
          GameTooltip:Show()
        end
      elseif meta.purchased then
        local title = ns.L("bankBagSlotEmpty", meta.slotIdx or 0)
        Panel.hoverTip = title
        Panel:UpdateTrayText()
        if GameTooltip and not ns.Compat.IsGamepadMode() then
          GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
          GameTooltip:SetText(title, 1, 0.85, 0.30)
          GameTooltip:AddLine(ns.L("bankBagSlotEmptyTip"), 0.90, 0.88, 0.80, true)
          GameTooltip:Show()
        end
      else
        local buyInfo = ns.bankOpen and ns.Compat.GetNextBankPurchase(ns.Engine.vaultType) or nil
        local title = ns.L("bankBagSlotLocked")
        Panel.hoverTip = buyInfo and (title .. " (" .. ns.Compat.FormatMoneyCompact(buyInfo.cost) .. ")") or title
        Panel:UpdateTrayText()
        if GameTooltip and not ns.Compat.IsGamepadMode() then
          GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
          GameTooltip:SetText(title, 0.96, 0.40, 0.36)
          if buyInfo then
            GameTooltip:AddLine(ns.L("bankBagSlotLockedTip", ns.Compat.FormatMoney(buyInfo.cost)), 0.92, 0.88, 0.78)
            local money = (type(GetMoney) == "function" and GetMoney()) or 0
            if money >= (tonumber(buyInfo.cost) or 0) then
              GameTooltip:AddLine(ns.L("bankBagSlotBuyHint"), 0.45, 0.94, 0.50)
            else
              GameTooltip:AddLine(ns.L("statusNeedGold", ns.Compat.FormatMoney(buyInfo.cost)), 0.96, 0.34, 0.32)
            end
          end
          GameTooltip:Show()
        end
      end
      if type(selfBtn.SetBackdropBorderColor) == "function" then
        selfBtn:SetBackdropBorderColor(1, 0.85, 0.30, 1)
      end
    end)
    b:SetScript("OnLeave", function(selfBtn)
      Panel.hoverTip = nil
      Panel:UpdateTrayText()
      if GameTooltip then GameTooltip:Hide() end
      if type(selfBtn.SetBackdropBorderColor) == "function" and selfBtn.pbkBaseBd then
        selfBtn:SetBackdropBorderColor(unpack(selfBtn.pbkBaseBd))
      end
    end)
    b.pbkHover = attachSlotHover(b)
    b:Hide()
    ui.bagSlotBtns[i] = b
  end

  local okI, ins = pcall(CreateFrame, "Frame", nil, footer, "BackdropTemplate")
  if not okI or type(ins) ~= "table" then ins = CreateFrame("Frame", nil, footer) end
  ins:SetHeight(46)
  ins:SetPoint("BOTTOMLEFT", footer, "BOTTOMLEFT", 0, 0)
  ins:SetPoint("BOTTOMRIGHT", footer, "BOTTOMRIGHT", 0, 0)
  if type(ins.SetBackdrop) == "function" then
    ins:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    ins:SetBackdropColor(unpack(COLOR.insetBg))
    ins:SetBackdropBorderColor(unpack(COLOR.insetBd))
    if ns.Compat and ns.Compat.RegisterThemedBackdrop then
      ns.Compat.RegisterThemedBackdrop(ins, "insetBg", "insetBd")
    end
  end
  ins.slot = makeSlotFrame(ins, 34)
  ins.slot:SetPoint("LEFT", 6, 0)

  ins.counts = setShadow(ns.Fonts:String(ins, "OVERLAY", "HighlightSmall"))
  ins.counts:SetPoint("TOPRIGHT", -7, -6)
  ins.counts:SetJustifyH("RIGHT")
  ins.counts:SetTextColor(unpack(COLOR.gold))

  ins.loc = setShadow(ns.Fonts:String(ins, "OVERLAY", "DisableSmall"))
  ins.loc:SetPoint("BOTTOMRIGHT", -7, 6)
  ins.loc:SetJustifyH("RIGHT")
  ins.loc:SetTextColor(unpack(COLOR.muted))

  ins.name = setShadow(ns.Fonts:String(ins, "OVERLAY", "NormalSmall"))
  ins.name:SetPoint("TOPLEFT", ins.slot, "TOPRIGHT", 7, -1)
  ins.name:SetPoint("RIGHT", ins.counts, "LEFT", -6, 0)
  ins.name:SetJustifyH("LEFT")
  ins.name:SetMaxLines(1)
  ins.name:SetWordWrap(false)

  ins.meta = setShadow(ns.Fonts:String(ins, "OVERLAY", "HighlightSmall"))
  ins.meta:SetPoint("BOTTOMLEFT", ins.slot, "BOTTOMRIGHT", 7, 1)
  ins.meta:SetPoint("RIGHT", ins.loc, "LEFT", -6, 0)
  ins.meta:SetJustifyH("LEFT")
  ins.meta:SetMaxLines(1)
  ins.meta:SetWordWrap(false)
  ins.meta:SetTextColor(unpack(COLOR.cream))
  ui.inspector = ins
end

local function depositHeaderText()
  if ns.Compat.ShouldShowGamepadHints() then
    return ns.L("secYourBagsDepositPad", ns.Compat.KeyGlyph("PAD1", 15))
  end
  return ns.L("secYourBagsDepositMKB")
end

local function withdrawHeaderText()
  if ns.Compat.ShouldShowGamepadHints() then
    return ns.L("secYourBankWithdrawPad", ns.Compat.KeyGlyph("PAD1", 15))
  end
  return ns.L("secYourBankWithdrawMKB")
end

local function buildContainerTargetStrip(rightPane, isWithdraw)
  local strip = CreateFrame("Frame", nil, rightPane)
  strip:SetHeight(22)
  local vBtn = makeQuietToolBtn(strip, 68, 22, function()
    ns.Engine.vaultType = "character"
    Panel.filterTabIdx = nil
    ns.Compat.PlaySound("click")
    Panel:Refresh()
  end)
  local rBtn = makeQuietToolBtn(strip, 68, 22, function()
    ns.Engine:StartBatch(isWithdraw and "withdraw_reagents" or "deposit_reagents")
  end)
  local wBtn = makeQuietToolBtn(strip, 68, 22, function()
    ns.Engine.vaultType = "warband"
    Panel.filterTabIdx = nil
    ns.Compat.PlaySound("click")
    Panel:Refresh()
  end)
  rightPane.targetStrip = strip
  rightPane.targetVaultBtn = vBtn
  rightPane.targetReagBtn = rBtn
  rightPane.targetWarbandBtn = wBtn
end

local function layoutContainerTargetStrip(rp, rw)
  if not rp or not rp.targetStrip then return end
  local btns = {}
  if rp.targetVaultBtn and rp.targetVaultBtn:IsShown() then btns[#btns + 1] = rp.targetVaultBtn end
  if rp.targetReagBtn and rp.targetReagBtn:IsShown() then btns[#btns + 1] = rp.targetReagBtn end
  if rp.targetWarbandBtn and rp.targetWarbandBtn:IsShown() then btns[#btns + 1] = rp.targetWarbandBtn end
  if #btns == 0 then return end
  local gap = 4
  local w = math.floor((rw - gap * (#btns - 1)) / #btns)
  local rem = rw - (w * #btns + gap * (#btns - 1))
  for i, b in ipairs(btns) do
    b:ClearAllPoints()
    b:SetSize(w + (i == #btns and rem or 0), 22)
    b:SetPoint("LEFT", rp.targetStrip, "LEFT", (i - 1) * (w + gap), 0)
  end
end

local function updateContainerTargetStrip(rp, isWithdraw, stats)
  if not rp or not rp.targetStrip then return end
  local isWarband = (ns.Engine.vaultType == "warband")
  local hasWarband = (ns.Compat.HasWarbandBank and ns.Compat.HasWarbandBank() == true)
  local hasReagent = (type(IsReagentBankUnlocked) == "function")
    or (type(REAGENTBANK_CONTAINER) == "number" and ns.Compat.GetBagNumSlots(REAGENTBANK_CONTAINER) > 0)

  local icoVault = ns.Compat.IconMarkup("Interface\\Icons\\INV_Box_01", 12)
  local icoReag = ns.Compat.IconMarkup("Interface\\Icons\\INV_Misc_Bag_10_Blue", 12)
  local icoWb = ns.Compat.IconMarkup("Interface\\Icons\\INV_Misc_GroupLooking", 12)

  local vBtn = rp.targetVaultBtn
  vBtn.label:SetText(icoVault .. " " .. ns.L("tabVault"))
  vBtn.pbkTip = ns.L("vaultChar")
  vBtn.pbkDisabled = false
  vBtn.pbkSkipPad = false
  vBtn.pbkBaseBg = (not isWarband) and COLOR.hotBg or COLOR.rowBg
  vBtn.pbkBaseBd = (not isWarband) and COLOR.hotBd or COLOR.rowBd
  vBtn.label:SetTextColor(unpack((not isWarband) and COLOR.gold or COLOR.cream))
  if type(vBtn.SetBackdropColor) == "function" then
    vBtn:SetBackdropColor(unpack(vBtn.pbkBaseBg))
    vBtn:SetBackdropBorderColor(unpack(vBtn.pbkBaseBd))
  end
  vBtn:SetAlpha(1.0)
  vBtn:Show()

  local rBtn = rp.targetReagBtn
  if hasReagent then
    local reagLbl = _G.REAGENT_BANK or _G.BAG_FILTER_REAGENTS or "Reagent"
    local bankCats = ns.Engine.bankCatCounts or {}
    local rCnt = isWithdraw and (bankCats.reagents or 0) or ((stats and stats.reagentsInBags) or 0)
    local rOk = (ns.bankOpen == true) and (rCnt > 0)
    rBtn.label:SetText(icoReag .. " " .. reagLbl)
    rBtn.pbkTip = isWithdraw and ns.L("actWithdrawReagTip") or ns.L("actDepositReagTip")
    rBtn.pbkDisabled = not rOk
    rBtn.pbkSkipPad = not rOk
    rBtn.pbkBaseBg = COLOR.rowBg
    rBtn.pbkBaseBd = rOk and COLOR.blue or COLOR.rowBd
    rBtn.label:SetTextColor(unpack(rOk and COLOR.blue or COLOR.muted))
    if type(rBtn.SetBackdropColor) == "function" then
      rBtn:SetBackdropColor(unpack(rBtn.pbkBaseBg))
      rBtn:SetBackdropBorderColor(unpack(rBtn.pbkBaseBd))
    end
    rBtn:SetAlpha(rOk and 1.0 or 0.45)
    rBtn:Show()
  else
    rBtn.pbkDisabled = true
    rBtn.pbkSkipPad = true
    rBtn:Hide()
  end

  local wBtn = rp.targetWarbandBtn
  if hasWarband then
    wBtn.label:SetText(icoWb .. " " .. ns.L("vaultWarband"))
    wBtn.pbkTip = ns.L("vaultWarband")
    wBtn.pbkDisabled = false
    wBtn.pbkSkipPad = false
    wBtn.pbkBaseBg = isWarband and { 0.10, 0.22, 0.34, 0.96 } or COLOR.rowBg
    wBtn.pbkBaseBd = isWarband and COLOR.blue or COLOR.rowBd
    wBtn.label:SetTextColor(unpack(isWarband and COLOR.blue or COLOR.cream))
    if type(wBtn.SetBackdropColor) == "function" then
      wBtn:SetBackdropColor(unpack(wBtn.pbkBaseBg))
      wBtn:SetBackdropBorderColor(unpack(wBtn.pbkBaseBd))
    end
    wBtn:SetAlpha(1.0)
    wBtn:Show()
  else
    wBtn.pbkDisabled = true
    wBtn.pbkSkipPad = true
    wBtn:Hide()
  end
end

local function buildProfTiles(rightPane, opts)
  local tiles = {}
  for i, prof in ipairs(ns.PROFESSIONS) do
    local okT, tile = pcall(CreateFrame, "Button", nil, rightPane, "BackdropTemplate")
    if not okT or type(tile) ~= "table" then tile = CreateFrame("Button", nil, rightPane) end
    tile:SetSize(39, 34)
    tile.pbkBaseBg = COLOR.rowBg
    tile.pbkBaseBd = COLOR.rowBd
    if type(tile.SetBackdrop) == "function" then
      tile:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
      tile:SetBackdropColor(unpack(COLOR.rowBg))
      tile:SetBackdropBorderColor(unpack(COLOR.rowBd))
      if ns.Compat and ns.Compat.RegisterThemedBackdrop then
        ns.Compat.RegisterThemedBackdrop(tile, "rowBg", "rowBd", { bgField = "pbkBaseBg", bdField = "pbkBaseBd" })
      end
    end
    tile.ico = tile:CreateTexture(nil, "ARTWORK")
    tile.ico:SetSize(20, 20)
    tile.ico:SetPoint("CENTER", 0, 1)
    tile.ico:SetTexture(prof.icon)
    tile.ico:SetTexCoord(0.07, 0.93, 0.07, 0.93)

    tile.cnt = setShadow(ns.Fonts:String(tile, "OVERLAY", "DisableSmall"))
    tile.cnt:SetPoint("BOTTOMRIGHT", -2, 1)
    tile.cnt:SetTextColor(unpack(COLOR.green))

    tile.lbl = setShadow(ns.Fonts:String(tile, "OVERLAY", "DisableSmall"))
    tile.lbl:Hide()

    tile.pbkProfKey = prof.key
    tile:SetScript("OnEnter", function(selfBtn)
      Panel[opts.hoverField] = selfBtn.pbkProfKey
      opts.updateBanner(selfBtn.pbkProfKey)
      if GameTooltip and not ns.Compat.IsGamepadMode() then
        local pName = ns.L(prof.labelKey)
        local cntMap = ns.Engine[opts.countMapKey]
        local cnt = (cntMap and cntMap[prof.key]) or 0
        GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
        GameTooltip:SetText(pName, unpack(opts.tipTitleColor))
        GameTooltip:AddLine(ns.L(opts.countFmtKey, cnt), unpack(opts.tipCountColor))
        local tipHint = ns.bankOpen and (ns.Compat.ShouldShowGamepadHints()
          and ns.L(opts.hintPadKey, ns.Compat.KeyGlyph("PAD1", 15), pName)
          or ns.L(opts.hintMkbKey, pName)) or ns.L(opts.offlineHintKey)
        GameTooltip:AddLine(tipHint, 0.85, 0.82, 0.74, true)
        GameTooltip:Show()
      end
      if type(selfBtn.SetBackdropBorderColor) == "function" then
        selfBtn:SetBackdropBorderColor(unpack(opts.hoverBorderColor))
      end
    end)
    tile:SetScript("OnLeave", function(selfBtn)
      if Panel[opts.hoverField] == selfBtn.pbkProfKey then Panel[opts.hoverField] = nil end
      if GameTooltip then GameTooltip:Hide() end
      if type(selfBtn.SetBackdropBorderColor) == "function" and selfBtn.pbkBaseBd then
        selfBtn:SetBackdropBorderColor(unpack(selfBtn.pbkBaseBd))
      end
    end)
    tile:SetScript("OnMouseDown", function()
      if ns.Compat and ns.Compat.NotifyInputActivity then ns.Compat.NotifyInputActivity(false) end
    end)
    tile:SetScript("OnClick", function(selfBtn)
      ns.Engine:StartBatch(opts.batchMode, selfBtn.pbkProfKey)
    end)
    tiles[i] = tile
  end
  return tiles
end

local function updateProfTiles(tiles, counts, isWithdraw)
  if not tiles then return end
  local emptyBg = (ns.Compat and ns.Compat.GetThemeColor and ns.Compat.GetThemeColor("emptyBg")) or COLOR.emptyBg
  local emptyBd = (ns.Compat and ns.Compat.GetThemeColor and ns.Compat.GetThemeColor("emptyBd")) or COLOR.emptyBd
  local rowBg = (ns.Compat and ns.Compat.GetThemeColor and ns.Compat.GetThemeColor("rowBg")) or COLOR.rowBg
  local hotBd = (ns.Compat and ns.Compat.GetThemeColor and ns.Compat.GetThemeColor("hotBd")) or COLOR.hotBd
  local isDark = ns.Compat and ns.Compat.IsDarkTheme and ns.Compat.IsDarkTheme()
  for _, tile in ipairs(tiles) do
    local prof = ns.PROFESSION_BY_KEY[tile.pbkProfKey]
    if prof then
      local cnt = (counts and counts[prof.key]) or 0
      local active = cnt > 0 and ns.bankOpen
      tile.pbkDimmed = not active
      tile.pbkSkipPad = not active
      tile.cnt:SetText(cnt > 0 and tostring(cnt) or "")
      if type(tile.ico.SetDesaturated) == "function" then tile.ico:SetDesaturated(not active) end
      if active then
        if isWithdraw then
          local wb = tile._withBg or {}
          tile._withBg = wb
          if isDark then
            wb[1] = rowBg[1] * 0.65
            wb[2] = math.min(1, rowBg[2] * 1.25 + 0.08)
            wb[3] = rowBg[3] * 0.65
            wb[4] = rowBg[4] or 0.96
          else
            wb[1] = 0.11
            wb[2] = 0.21
            wb[3] = 0.12
            wb[4] = rowBg[4] or 0.96
          end
          tile.pbkBaseBg = wb
          tile.pbkBaseBd = COLOR.green
        else
          tile.pbkBaseBg = rowBg
          tile.pbkBaseBd = hotBd
        end
      else
        tile.pbkBaseBg = emptyBg
        tile.pbkBaseBd = emptyBd
      end
      tile:SetAlpha(active and 1.0 or 0.72)
      if type(tile.SetBackdropColor) == "function" then
        tile:SetBackdropColor(unpack(tile.pbkBaseBg))
        tile:SetBackdropBorderColor(unpack(tile.pbkBaseBd))
      end
    end
  end
end

local function updateProfBanner(profKey)
  local dr = Panel.depRight
  if not dr or not dr.profBanner then return end
  local prof = profKey and ns.PROFESSION_BY_KEY[profKey] or ns.PROFESSIONS[1]
  local pName = ns.L(prof.labelKey)
  local cnt = (ns.Engine.profCounts and ns.Engine.profCounts[prof.key]) or 0
  dr.profBanner.head:SetText(string.format("|cffffd966%s|r  —  %s", pName, ns.L("depProfCount", cnt)))
  if ns.bankOpen then
    if ns.Compat.ShouldShowGamepadHints() then
      dr.profBanner.sub:SetText(ns.L("depProfHintPad", ns.Compat.KeyGlyph("PAD1", 15), pName))
    else
      dr.profBanner.sub:SetText(ns.L("depProfHintMKB", pName))
    end
  else
    dr.profBanner.sub:SetText(ns.L("depOfflineHint"))
  end
end

local function buildDepositPanes(leftPane, rightPane)
  local ui = {}
  Panel.depUI = ui

  -- LEFT: Live Bags 9x5 Grid (1-click / [A] deposits directly to Bank!)
  leftPane:EnableMouseWheel(true)
  leftPane:SetScript("OnMouseWheel", function(_, delta)
    Panel:PageStep((delta or 0) > 0 and -1 or 1)
  end)
  ui.head = makeSection(leftPane, depositHeaderText())
  ui.head:SetPoint("TOPLEFT", 0, 0)
  ui.head:SetPoint("TOPRIGHT", 0, 0)

  local searchBox, searchEdit = makeSearchBox(leftPane, ns.L("searchBagsPlaceholder"), function(txt)
    Panel.depSearchText = txt
    Panel.depPageNum = 1
    Panel:Refresh()
  end)
  searchBox:SetPoint("TOPLEFT", ui.head, "BOTTOMLEFT", 0, -4)
  searchBox:SetPoint("TOPRIGHT", ui.head, "BOTTOMRIGHT", 0, -4)
  ui.searchBox = searchBox
  ui.searchEdit = searchEdit

  ui.slots = {}
  for i = 1, DEP_SLOTS_PER_PAGE do
    local okS, s = pcall(CreateFrame, "Button", nil, leftPane, "BackdropTemplate")
    if not okS or type(s) ~= "table" then s = CreateFrame("Button", nil, leftPane) end
    s:SetSize(44, 44)
    s:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    if type(s.SetBackdrop) == "function" then
      s:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 2 })
      s:SetBackdropColor(unpack(COLOR.slotBg))
      s:SetBackdropBorderColor(unpack(COLOR.slotBd))
      if ns.Compat and ns.Compat.RegisterThemedBackdrop then
        ns.Compat.RegisterThemedBackdrop(s, "slotBg", "slotBd", { onlyBg = true })
      end
    end
    s.icon = s:CreateTexture(nil, "ARTWORK")
    s.icon:SetPoint("TOPLEFT", 2, -2)
    s.icon:SetPoint("BOTTOMRIGHT", -2, 2)
    s.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    s.count = setShadow(ns.Fonts:String(s, "OVERLAY", "Number"))
    s.count:SetPoint("BOTTOMRIGHT", -3, 2)
    s:SetScript("OnMouseDown", function()
      if ns.Gamepad and ns.Gamepad.NotifyInputActivity then ns.Gamepad:NotifyInputActivity(false) end
    end)
    s:SetScript("OnClick", function(selfBtn)
      local rec = selfBtn.pbkBagRec
      if not rec then return end
      local ok, msg = ns.Engine:DepositSingle(rec.bag, rec.slot)
      if not ok and msg then
        ns.Engine.statusText = msg
        Panel:UpdateTrayText()
      end
      Panel:RequestRefresh()
    end)
    s:SetScript("OnEnter", function(selfBtn)
      local rec = selfBtn.pbkBagRec
      if ns.bankOpen and rec and not rec.locked then
        Panel:SetActionCursor(ns.Compat.ACTION_ICONS and ns.Compat.ACTION_ICONS.deposit, selfBtn)
      else
        Panel:SetActionCursor(nil)
      end
      if rec and GameTooltip then
        GameTooltip:SetOwner(selfBtn, "ANCHOR_RIGHT")
        pcall(GameTooltip.SetBagItem, GameTooltip, rec.bag, rec.slot)
        if ns.Requests and ns.Requests.AddTooltipLines then
          local bind = ns.Compat.GetBagItemBindState and ns.Compat.GetBagItemBindState(rec.bag, rec.slot, rec.isBound, rec.bindType, rec.link) or nil
          local isSoulbound = (bind == "soulbound") or (bind == nil and rec.isBound == true and rec.bindType ~= 7 and rec.bindType ~= 8 and rec.bindType ~= 9)
          ns.Requests:AddTooltipLines(GameTooltip, rec.itemID, rec.name, isSoulbound, rec.link)
        end
        GameTooltip:Show()
      end
    end)
    s:SetScript("OnLeave", function(selfBtn)
      if Panel._hoveredSlot == selfBtn then Panel._hoveredSlot = nil end
      Panel:SetActionCursor(nil)
      if GameTooltip then GameTooltip:Hide() end
    end)
    s.pbkHover = attachSlotHover(s)
    s.pbkOverlayHost = attachSlotOverlayHost(s)
    if ns.Requests and ns.Requests.AttachBadge then ns.Requests:AttachBadge(s, "live") end
    ui.slots[i] = s
  end

  local pager = CreateFrame("Frame", nil, leftPane)
  pager:SetHeight(24)
  pager:SetPoint("BOTTOMLEFT", 0, 0)
  pager:SetPoint("BOTTOMRIGHT", 0, 0)
  pager.prevBtn = makeWoWButton(pager, 82, 22, ns.L("btnPrev"), function() Panel:PageStep(-1) end)
  pager.prevBtn:SetPoint("LEFT", 0, 0)
  pager.nextBtn = makeWoWButton(pager, 82, 22, ns.L("btnNext"), function() Panel:PageStep(1) end)
  pager.nextBtn:SetPoint("RIGHT", 0, 0)
  pager.label = ns.Fonts:Ink(pager, "OVERLAY", "NormalSmall")
  pager.label:SetPoint("CENTER", 0, 0)
  ui.pager = pager

  -- RIGHT: Container Target Strip + Quick Deposit Categories (2x2) + Deposit by Profession (3x3) + Banner + Warband Gold / Restack
  buildContainerTargetStrip(rightPane, false)
  rightPane.catHead = makeSection(rightPane, ns.L("secQuickDeposit"))
  local catDefs = {
    { labelKey = "depTrade",  tipKey = "depTradeTip",  icon = "Interface\\Icons\\INV_Misc_Bag_10_Blue", mode = "deposit_trade" },
    { labelKey = "depBoE",    tipKey = "depBoETip",    icon = "Interface\\Icons\\INV_Chest_Chain_05",   mode = "deposit_boe" },
    { labelKey = "depConsum", tipKey = "depConsumTip", icon = "Interface\\Icons\\INV_Potion_54",        mode = "deposit_consumable" },
    { labelKey = "depBound",  tipKey = "depBoundTip",  icon = "Interface\\Icons\\INV_Chest_Plate06",    mode = "deposit_soulbound" },
  }
  rightPane.catBtns = {}
  for i, d in ipairs(catDefs) do
    local b = makeWoWButton(rightPane, 120, 26, ns.L(d.labelKey), function()
      ns.Engine:StartBatch(d.mode)
    end)
    b.pbkLabelKey = d.labelKey
    b.pbkTipKey = d.tipKey
    b.pbkIconPath = d.icon
    b.pbkMode = d.mode
    rightPane.catBtns[i] = b
  end

  rightPane.profHead = makeSection(rightPane, ns.L("secDepByProf"))
  rightPane.profTiles = buildProfTiles(rightPane, {
    hoverField = "hoveredProf",
    updateBanner = updateProfBanner,
    countMapKey = "profCounts",
    batchMode = "deposit_prof",
    tipTitleColor = { 1, 0.85, 0.30 },
    tipCountColor = { 0.45, 0.94, 0.50 },
    countFmtKey = "depProfCount",
    hintPadKey = "depProfHintPad",
    hintMkbKey = "depProfHintMKB",
    offlineHintKey = "depOfflineHint",
    hoverBorderColor = { 1, 0.85, 0.30, 1 },
  })

  local okB, banner = pcall(CreateFrame, "Frame", nil, rightPane, "BackdropTemplate")
  if not okB or type(banner) ~= "table" then banner = CreateFrame("Frame", nil, rightPane) end
  banner:SetHeight(56)
  if type(banner.SetBackdrop) == "function" then
    banner:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    banner:SetBackdropColor(unpack(COLOR.insetBg))
    banner:SetBackdropBorderColor(unpack(COLOR.insetBd))
    if ns.Compat and ns.Compat.RegisterThemedBackdrop then
      ns.Compat.RegisterThemedBackdrop(banner, "insetBg", "insetBd")
    end
  end
  banner.head = setShadow(ns.Fonts:String(banner, "OVERLAY", "HighlightSmall"))
  banner.head:SetPoint("TOPLEFT", 7, -5)
  banner.head:SetPoint("TOPRIGHT", -7, -5)
  banner.head:SetJustifyH("LEFT")
  banner.head:SetMaxLines(1)
  banner.head:SetWordWrap(false)
  banner.sub = setShadow(ns.Fonts:String(banner, "OVERLAY", "HighlightSmall"))
  banner.sub:SetPoint("TOPLEFT", banner.head, "BOTTOMLEFT", 0, -4)
  banner.sub:SetPoint("BOTTOMRIGHT", banner, "BOTTOMRIGHT", -7, 5)
  banner.sub:SetJustifyH("LEFT")
  banner.sub:SetJustifyV("TOP")
  banner.sub:SetMaxLines(3)
  banner.sub:SetWordWrap(true)
  banner.sub:SetTextColor(unpack(COLOR.muted))
  rightPane.profBanner = banner

  -- Bottom strip: Warband Gold (Retail Warband) OR Quick Restack/Withdraw (Character Bank)
  rightPane.bottomHead = makeSection(rightPane, ns.L("secWarbandGold"))
  rightPane.wbGoldBtns = {}
  local coinG = "|TInterface\\MoneyFrame\\UI-GoldIcon:12:12:0:0|t"
  for i, delta in ipairs({ 10, 100, 1000, -10, -100 }) do
    local lbl = (delta > 0 and ("+" .. delta) or tostring(delta)) .. coinG
    local b = makeWoWButton(rightPane, 46, 24, lbl, function()
      ns.Engine:HandleWarbandGold(delta)
    end)
    b.pbkDelta = delta
    rightPane.wbGoldBtns[i] = b
  end

  rightPane.restackBtn = makeWoWButton(rightPane, 120, 25, ns.L("actDepositMatch"), function()
    ns.Engine:StartBatch("deposit_matching")
  end)
  rightPane.reagBtn = makeWoWButton(rightPane, 120, 25, ns.L("actDepositReag"), function()
    ns.Engine:StartBatch("deposit_reagents")
  end)
end

local function updateWithProfBanner(profKey)
  local wr = Panel.withRight
  if not wr or not wr.profBanner then return end
  local prof = profKey and ns.PROFESSION_BY_KEY[profKey] or ns.PROFESSIONS[1]
  local pName = ns.L(prof.labelKey)
  local cnt = (ns.Engine.bankProfCounts and ns.Engine.bankProfCounts[prof.key]) or 0
  wr.profBanner.head:SetText(string.format("|cff6ef282%s|r  —  %s", pName, ns.L("withProfCount", cnt)))
  if ns.bankOpen then
    if ns.Compat.ShouldShowGamepadHints() then
      wr.profBanner.sub:SetText(ns.L("withProfHintPad", ns.Compat.KeyGlyph("PAD1", 15), pName))
    else
      wr.profBanner.sub:SetText(ns.L("withProfHintMKB", pName))
    end
  else
    wr.profBanner.sub:SetText(ns.L("withOfflineHint"))
  end
end

local function buildWithdrawPanes(leftPane, rightPane)
  local ui = {}
  Panel.withUI = ui

  -- LEFT: Live Vault 9x5 Grid (1-click / [A] withdraws directly to Bags!)
  leftPane:EnableMouseWheel(true)
  leftPane:SetScript("OnMouseWheel", function(_, delta)
    Panel:PageStep((delta or 0) > 0 and -1 or 1)
  end)
  ui.head = makeSection(leftPane, withdrawHeaderText())
  ui.head:SetPoint("TOPLEFT", 0, 0)
  ui.head:SetPoint("TOPRIGHT", 0, 0)

  local searchBox, searchEdit = makeSearchBox(leftPane, ns.L("searchPlaceholder"), function(txt)
    Panel.withSearchText = txt
    Panel.withPageNum = 1
    Panel:Refresh()
  end)
  searchBox:SetPoint("TOPLEFT", ui.head, "BOTTOMLEFT", 0, -4)
  searchBox:SetPoint("TOPRIGHT", ui.head, "BOTTOMRIGHT", 0, -4)
  ui.searchBox = searchBox
  ui.searchEdit = searchEdit

  ui.slots = {}
  for i = 1, DEP_SLOTS_PER_PAGE do
    local okS, s = pcall(CreateFrame, "Button", nil, leftPane, "BackdropTemplate")
    if not okS or type(s) ~= "table" then s = CreateFrame("Button", nil, leftPane) end
    s:SetSize(44, 44)
    s:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    if type(s.SetBackdrop) == "function" then
      s:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 2 })
      s:SetBackdropColor(unpack(COLOR.slotBg))
      s:SetBackdropBorderColor(unpack(COLOR.slotBd))
      if ns.Compat and ns.Compat.RegisterThemedBackdrop then
        ns.Compat.RegisterThemedBackdrop(s, "slotBg", "slotBd", { onlyBg = true })
      end
    end
    s.icon = s:CreateTexture(nil, "ARTWORK")
    s.icon:SetPoint("TOPLEFT", 2, -2)
    s.icon:SetPoint("BOTTOMRIGHT", -2, 2)
    s.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    s.count = setShadow(ns.Fonts:String(s, "OVERLAY", "Number"))
    s.count:SetPoint("BOTTOMRIGHT", -3, 2)
    s:SetScript("OnMouseDown", function()
      if ns.Gamepad and ns.Gamepad.NotifyInputActivity then ns.Gamepad:NotifyInputActivity(false) end
    end)
    s:SetScript("OnClick", function(selfBtn)
      local rec = selfBtn.pbkWithRec
      if not rec or rec.offline then return end
      local ok, msg = ns.Engine:WithdrawSingle(rec.bag, rec.slot)
      if not ok and msg then
        ns.Engine.statusText = msg
        Panel:UpdateTrayText()
      end
      Panel:RequestRefresh()
    end)
    s:SetScript("OnEnter", function(selfBtn)
      local rec = selfBtn.pbkWithRec
      if ns.bankOpen and rec and not rec.offline and not rec.locked then
        Panel:SetActionCursor(ns.Compat.ACTION_ICONS and ns.Compat.ACTION_ICONS.withdraw, selfBtn)
      else
        Panel:SetActionCursor(nil)
      end
      if rec and GameTooltip then
        GameTooltip:SetOwner(selfBtn, "ANCHOR_RIGHT")
        if rec.offline or not ns.bankOpen then
          if rec.link then pcall(GameTooltip.SetHyperlink, GameTooltip, rec.link) end
        elseif rec.bag == (BANK_CONTAINER or -1) and type(BankButtonIDToInvSlotID) == "function" then
          local ok = pcall(GameTooltip.SetInventoryItem, GameTooltip, "player", BankButtonIDToInvSlotID(rec.slot))
          if not ok and rec.link then pcall(GameTooltip.SetHyperlink, GameTooltip, rec.link) end
        elseif rec.bag == (REAGENTBANK_CONTAINER or -3) and type(ReagentBankButtonIDToInvSlotID) == "function" then
          local ok = pcall(GameTooltip.SetInventoryItem, GameTooltip, "player", ReagentBankButtonIDToInvSlotID(rec.slot))
          if not ok and rec.link then pcall(GameTooltip.SetHyperlink, GameTooltip, rec.link) end
        else
          local ok = pcall(GameTooltip.SetBagItem, GameTooltip, rec.bag, rec.slot)
          if not ok and rec.link then pcall(GameTooltip.SetHyperlink, GameTooltip, rec.link) end
        end
        if ns.Engine.vaultType ~= "warband" and ns.Requests and ns.Requests.AddTooltipLines then
          local bind = (not rec.offline and ns.Compat.GetBagItemBindState)
            and ns.Compat.GetBagItemBindState(rec.bag, rec.slot, rec.isBound, rec.bindType, rec.link) or nil
          local isSoulbound = (rec.offline and (rec.isBound == true)) or (bind == "soulbound")
          ns.Requests:AddTooltipLines(GameTooltip, rec.itemID, rec.name, isSoulbound, rec.link)
        end
        GameTooltip:Show()
      end
    end)
    s:SetScript("OnLeave", function(selfBtn)
      if Panel._hoveredSlot == selfBtn then Panel._hoveredSlot = nil end
      Panel:SetActionCursor(nil)
      if GameTooltip then GameTooltip:Hide() end
    end)
    s.pbkHover = attachSlotHover(s)
    s.pbkOverlayHost = attachSlotOverlayHost(s)
    if ns.Requests and ns.Requests.AttachBadge then ns.Requests:AttachBadge(s, "live") end
    ui.slots[i] = s
  end

  local pager = CreateFrame("Frame", nil, leftPane)
  pager:SetHeight(24)
  pager:SetPoint("BOTTOMLEFT", 0, 0)
  pager:SetPoint("BOTTOMRIGHT", 0, 0)
  pager.prevBtn = makeWoWButton(pager, 82, 22, ns.L("btnPrev"), function() Panel:PageStep(-1) end)
  pager.prevBtn:SetPoint("LEFT", 0, 0)
  pager.nextBtn = makeWoWButton(pager, 82, 22, ns.L("btnNext"), function() Panel:PageStep(1) end)
  pager.nextBtn:SetPoint("RIGHT", 0, 0)
  pager.label = ns.Fonts:Ink(pager, "OVERLAY", "NormalSmall")
  pager.label:SetPoint("CENTER", 0, 0)
  ui.pager = pager

  -- RIGHT: Container Target Strip + Quick Withdraw by Category (4 icons) + Withdraw by Profession (3x3) + Banner + Quick Pull
  buildContainerTargetStrip(rightPane, true)
  rightPane.catHead = makeSection(rightPane, ns.L("secQuickWithdraw"))
  local catDefs = {
    { labelKey = "withTrade",  tipKey = "withTradeTip",  icon = "Interface\\Icons\\INV_Misc_Bag_10_Blue", mode = "withdraw_trade",      cntKey = "trade" },
    { labelKey = "withBoE",    tipKey = "withBoETip",    icon = "Interface\\Icons\\INV_Chest_Chain_05",   mode = "withdraw_boe",        cntKey = "boe" },
    { labelKey = "withConsum", tipKey = "withConsumTip", icon = "Interface\\Icons\\INV_Potion_54",        mode = "withdraw_consumable", cntKey = "consumable" },
    { labelKey = "withQuest",  tipKey = "withQuestTip",  icon = "Interface\\Icons\\INV_Misc_Book_09",     mode = "withdraw_quest",      cntKey = "quest" },
  }
  rightPane.catBtns = {}
  for i, d in ipairs(catDefs) do
    local b = makeWoWButton(rightPane, 120, 26, "", function()
      ns.Engine:StartBatch(d.mode)
    end)
    b.pbkLabelKey = d.labelKey
    b.pbkTipKey = d.tipKey
    b.pbkIconPath = d.icon
    b.pbkMode = d.mode
    b.pbkCntKey = d.cntKey
    rightPane.catBtns[i] = b
  end

  rightPane.profHead = makeSection(rightPane, ns.L("secWithByProf"))
  rightPane.profTiles = buildProfTiles(rightPane, {
    hoverField = "hoveredWithProf",
    updateBanner = updateWithProfBanner,
    countMapKey = "bankProfCounts",
    batchMode = "withdraw_prof",
    tipTitleColor = { 0.43, 0.95, 0.51 },
    tipCountColor = { 1, 0.85, 0.30 },
    countFmtKey = "withProfCount",
    hintPadKey = "withProfHintPad",
    hintMkbKey = "withProfHintMKB",
    offlineHintKey = "withOfflineHint",
    hoverBorderColor = { 0.36, 0.92, 0.42, 1 },
  })

  local okB, banner = pcall(CreateFrame, "Frame", nil, rightPane, "BackdropTemplate")
  if not okB or type(banner) ~= "table" then banner = CreateFrame("Frame", nil, rightPane) end
  banner:SetHeight(56)
  if type(banner.SetBackdrop) == "function" then
    banner:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    banner:SetBackdropColor(0.10, 0.14, 0.09, 0.96)
    banner:SetBackdropBorderColor(0.32, 0.62, 0.36, 1)
    if ns.Compat and ns.Compat.RegisterThemedCallback then
      ns.Compat.RegisterThemedCallback(function(_, ua)
        if type(banner.SetBackdropColor) == "function" then
          if ns.Compat.IsDarkTheme() then
            local c = COLOR.insetBg
            banner:SetBackdropColor(c[1] * 0.75, math.min(1, c[2] * 1.25 + 0.05), c[3] * 0.75, math.max(0.22, c[4] or 0.9))
          else
            banner:SetBackdropColor(0.10, 0.14, 0.09, math.max(0.24, 0.96 * ua))
          end
          banner:SetBackdropBorderColor(0.32, 0.62, 0.36, 1)
        end
      end)
    end
  end
  banner.head = setShadow(ns.Fonts:String(banner, "OVERLAY", "HighlightSmall"))
  banner.head:SetPoint("TOPLEFT", 7, -5)
  banner.head:SetPoint("TOPRIGHT", -7, -5)
  banner.head:SetJustifyH("LEFT")
  banner.head:SetMaxLines(1)
  banner.head:SetWordWrap(false)
  banner.sub = setShadow(ns.Fonts:String(banner, "OVERLAY", "HighlightSmall"))
  banner.sub:SetPoint("TOPLEFT", banner.head, "BOTTOMLEFT", 0, -4)
  banner.sub:SetPoint("BOTTOMRIGHT", banner, "BOTTOMRIGHT", -7, 5)
  banner.sub:SetJustifyH("LEFT")
  banner.sub:SetJustifyV("TOP")
  banner.sub:SetMaxLines(3)
  banner.sub:SetWordWrap(true)
  banner.sub:SetTextColor(unpack(COLOR.muted))
  rightPane.profBanner = banner

  rightPane.bottomHead = makeSection(rightPane, ns.L("secQuickPull"))
  rightPane.reqBtn = makeWoWButton(rightPane, 240, 25, ns.L("reqWithdrawBtn", 0), function()
    ns.Engine:StartBatch("withdraw_requested")
  end)
  do
    local fs = type(rightPane.reqBtn.GetFontString) == "function" and rightPane.reqBtn:GetFontString() or nil
    if fs then
      if type(fs.SetMaxLines) == "function" then fs:SetMaxLines(1) end
      if type(fs.SetWordWrap) == "function" then fs:SetWordWrap(false) end
    end
  end
  rightPane.reqBtn:Hide()
  rightPane.reagBtn = makeWoWButton(rightPane, 120, 25, ns.L("actWithdrawReag"), function()
    ns.Engine:StartBatch("withdraw_reagents")
  end)
  rightPane.boundBtn = makeWoWButton(rightPane, 120, 25, ns.L("withBound"), function()
    ns.Engine:StartBatch("withdraw_soulbound")
  end)
end

local function formatRealmResultSub(it)
  local function srcTag(src)
    local hex = (ns.Compat.SOURCE_HEX and ns.Compat.SOURCE_HEX[src]) or "ffdc28"
    local lbl = src == "bank" and ns.L("srcBank") or (src == "mail" and ns.L("srcMail") or ns.L("srcBag"))
    return "|cff" .. hex .. lbl .. "|r"
  end
  if it.unified and type(it.holders) == "table" and #it.holders > 1 then
    local tags = {}
    if it.sources then
      if (it.sources.bag or 0) > 0 then tags[#tags + 1] = srcTag("bag") end
      if (it.sources.bank or 0) > 0 then tags[#tags + 1] = srcTag("bank") end
      if (it.sources.mail or 0) > 0 then tags[#tags + 1] = srcTag("mail") end
    end
    local seen, owners = {}, {}
    for _, h in ipairs(it.holders) do
      if not seen[h.owner] then
        seen[h.owner] = true
        owners[#owners + 1] = h.owner
      end
    end
    local who
    if #owners == 1 then
      local h1 = it.holders[1]
      local hex = h1.isWarband and "6bc8ff" or ns.Compat.ClassColorHex(h1.class)
      who = "|cff" .. hex .. owners[1] .. "|r"
    else
      who = ns.L("lblCharsCount", #owners)
    end
    return who .. " · " .. table.concat(tags, "/")
  end
  local ownerHex = it.isWarband and "6bc8ff" or ns.Compat.ClassColorHex(it.class)
  local src = it.source or "bank"
  return string.format("|cff%s%s|r · %s", ownerHex, tostring(it.owner or "?"), srcTag(src))
end

local function layoutFilterChecks(bar, checks, maxW)
  if not bar or not checks then return 0 end
  local x, y, rows = 0, 0, 1
  local rowH = 19
  local gapX = 6
  local shownAny = false
  for _, chk in ipairs(checks) do
    if chk and chk:IsShown() then
      shownAny = true
      local w = posDim(chk:GetWidth(), 60)
      if x > 0 and (x + w) > maxW then
        x = 0
        y = y + rowH
        rows = rows + 1
      end
      chk:ClearAllPoints()
      chk:SetPoint("TOPLEFT", bar, "TOPLEFT", x, -y)
      x = x + w + gapX
    end
  end
  local h = shownAny and (rows * rowH) or 0
  bar:SetHeight(math.max(1, h))
  bar:SetShown(shownAny)
  return h
end

local CORNER_TRI_TEX = "Interface\\AddOns\\PadBank\\Media\\CornerTri.tga"
local LEGEND_CORNERS = {
  { src = "bag",  corner = "TOPLEFT",    tc = { 0, 1, 0, 1 }, key = "chkSearchBags" },
  { src = "bank", corner = "TOPRIGHT",   tc = { 1, 0, 0, 1 }, key = "srcBank" },
  { src = "mail", corner = "BOTTOMLEFT", tc = { 0, 1, 1, 0 }, key = "chkSearchMail" },
}

local function makeSourceLegend(parent)
  local leg = CreateFrame("Frame", nil, parent)
  leg:SetHeight(14)
  leg.pbkSkipPad = true
  leg.items = {}
  for i, spec in ipairs(LEGEND_CORNERS) do
    local box = CreateFrame("Frame", nil, leg)
    box:SetSize(9, 9)
    local bg = box:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.10, 0.08, 0.05, 0.90)
    local tri = box:CreateTexture(nil, "ARTWORK")
    tri:SetSize(8, 8)
    tri:SetPoint(spec.corner, box, spec.corner, 0, 0)
    tri:SetTexture(CORNER_TRI_TEX)
    tri:SetTexCoord(unpack(spec.tc))
    local col = (ns.Compat and ns.Compat.SOURCE_COLORS and ns.Compat.SOURCE_COLORS[spec.src]) or { 1, 1, 1, 1 }
    tri:SetVertexColor(col[1], col[2], col[3], 1)
    local txt = ns.Fonts:Ink(leg, "OVERLAY", "DisableSmall")
    txt:SetPoint("LEFT", box, "RIGHT", 2, 0)
    txt:SetText(ns.L(spec.key))
    leg.items[i] = { box = box, txt = txt, key = spec.key }
  end
  function leg:UpdateLayout()
    local x = 0
    for i, item in ipairs(self.items) do
      item.txt:SetText(ns.L(item.key))
      item.box:ClearAllPoints()
      item.box:SetPoint("LEFT", self, "LEFT", x, 0)
      local tw = (type(item.txt.GetStringWidth) == "function" and item.txt:GetStringWidth()) or (#tostring(item.txt:GetText() or "") * 5)
      x = x + 9 + 2 + math.ceil(tw) + (i < #self.items and 7 or 0)
    end
    self:SetWidth(math.max(60, x))
  end
  leg:UpdateLayout()
  return leg
end

local function buildAltsPanes(leftPane, rightPane)
  local ui = {}
  Panel.altsUI = ui

  local listBox = CreateFrame("Frame", nil, leftPane)
  listBox:SetAllPoints(leftPane)
  listBox:EnableMouseWheel(true)
  listBox:SetScript("OnMouseWheel", function(_, delta)
    Panel.altListPage = math.max(1, (Panel.altListPage or 1) + ((delta or 0) > 0 and -1 or 1))
    Panel:Refresh()
  end)
  ui.listBox = listBox

  listBox.head = makeSection(listBox, ns.L("secCachedBanks"))
  listBox.head:SetPoint("TOPLEFT", 0, 0)
  listBox.head:SetPoint("TOPRIGHT", 0, 0)

  listBox.rows = {}
  for i = 1, ALTS_PER_PAGE do
    local r = makeSolidRow(listBox, 44, 30, "Interface\\Icons\\INV_Box_01", function(selfBtn)
      if selfBtn.pbkAltData then
        Panel._lastAltRowIdx = i
        Panel._lastAltKey = selfBtn.pbkAltData.isUnified and "__unified__"
          or (selfBtn.pbkAltData.isWarband and "__warband__" or selfBtn.pbkAltData.name)
        Panel.selectedAlt = selfBtn.pbkAltData
        Panel.altUnifyChars = (selfBtn.pbkAltData.isUnified == true)
        Panel.altViewPage = 1
        Panel.altViewSearch = ""
        if ui.altViewEdit then ui.altViewEdit:SetText("") end
        ns.Compat.PlaySound("click")
        ns.Gamepad:ClearSelection()
        Panel:LayoutPanes()
        Panel:Refresh()
        if ns.Anim and ns.Anim.PlayPaneReveal and ui.altView then ns.Anim:PlayPaneReveal(ui.altView) end
        Panel:SelectInitialNode()
      end
    end)
    r:SetPoint("TOPLEFT", listBox.head, "BOTTOMLEFT", 0, -(4 + (i - 1) * 48))
    r:SetPoint("TOPRIGHT", listBox.head, "BOTTOMRIGHT", 0, -(4 + (i - 1) * 48))
    listBox.rows[i] = r
  end

  local lpager = CreateFrame("Frame", nil, listBox)
  lpager:SetHeight(24)
  lpager:SetPoint("BOTTOMLEFT", 0, 0)
  lpager:SetPoint("BOTTOMRIGHT", 0, 0)
  lpager.prevBtn = makeWoWButton(lpager, 76, 22, ns.L("btnPrev"), function()
    Panel.altListPage = math.max(1, (Panel.altListPage or 1) - 1)
    Panel:Refresh()
  end)
  lpager.prevBtn:SetPoint("LEFT", 0, 0)
  lpager.nextBtn = makeWoWButton(lpager, 76, 22, ns.L("btnNext"), function()
    Panel.altListPage = (Panel.altListPage or 1) + 1
    Panel:Refresh()
  end)
  lpager.nextBtn:SetPoint("RIGHT", 0, 0)
  lpager.label = ns.Fonts:Ink(lpager, "OVERLAY", "NormalSmall")
  lpager.label:SetPoint("CENTER", lpager, "CENTER", 0, 0)
  lpager:Hide()
  listBox.pager = lpager

  listBox.emptyText = ns.Fonts:Ink(listBox, "OVERLAY", "HighlightSmall")
  listBox.emptyText:SetPoint("TOPLEFT", listBox.head, "BOTTOMLEFT", 4, -14)
  listBox.emptyText:SetPoint("TOPRIGHT", listBox.head, "BOTTOMRIGHT", -4, -14)
  listBox.emptyText:SetWordWrap(true)
  listBox.emptyText:Hide()

  -- Inline Cached Alt Bank / Cross-Source Browser
  local altView = CreateFrame("Frame", nil, leftPane)
  altView:SetAllPoints(leftPane)
  altView:EnableMouseWheel(true)
  altView:SetScript("OnMouseWheel", function(_, delta)
    Panel.altViewPage = math.max(1, (Panel.altViewPage or 1) + ((delta or 0) > 0 and -1 or 1))
    Panel:Refresh()
  end)
  altView:Hide()
  ui.altView = altView

  local okBan, banner = pcall(CreateFrame, "Frame", nil, altView, "BackdropTemplate")
  if not okBan or type(banner) ~= "table" then banner = CreateFrame("Frame", nil, altView) end
  banner:SetHeight(28)
  banner:SetPoint("TOPLEFT", altView, "TOPLEFT", 0, 0)
  banner:SetPoint("TOPRIGHT", altView, "TOPRIGHT", 0, 0)
  if type(banner.SetBackdrop) == "function" then
    banner:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    banner:SetBackdropColor(unpack(COLOR.barBg))
    banner:SetBackdropBorderColor(unpack(COLOR.barBd))
    if ns.Compat and ns.Compat.RegisterThemedBackdrop then
      ns.Compat.RegisterThemedBackdrop(banner, "barBg", "barBd")
    end
  end
  altView.banner = banner

  altView.backBtn = makeWoWButton(banner, 84, 22, ns.L("btnBack"), function()
    Panel:ExitAltView()
  end)
  altView.backBtn:SetPoint("LEFT", banner, "LEFT", 4, 0)

  altView.title = setShadow(ns.Fonts:String(banner, "OVERLAY", "NormalSmall"))
  altView.title:SetPoint("LEFT", altView.backBtn, "RIGHT", 8, 0)
  altView.title:SetPoint("RIGHT", banner, "RIGHT", -8, 0)
  altView.title:SetJustifyH("LEFT")
  altView.title:SetMaxLines(1)
  altView.title:SetWordWrap(false)

  local vBox, vEdit = makeSearchBox(altView, ns.L("searchPlaceholder"), function(txt)
    Panel.altViewSearch = txt
    Panel.altViewPage = 1
    Panel:Refresh()
  end)
  vBox:SetHeight(22)
  vBox:SetPoint("TOPLEFT", banner, "BOTTOMLEFT", 0, -4)
  vBox:SetPoint("TOPRIGHT", banner, "BOTTOMRIGHT", 0, -4)
  ui.altViewSearchBox = vBox
  ui.altViewEdit = vEdit

  local altFilterBar = CreateFrame("Frame", nil, altView)
  altFilterBar:SetPoint("TOPLEFT", vBox, "BOTTOMLEFT", 0, -4)
  altFilterBar:SetPoint("TOPRIGHT", vBox, "BOTTOMRIGHT", 0, -4)
  altFilterBar:SetHeight(19)
  altView.filterBar = altFilterBar

  altView.chkBags = ns.Compat.CreateMiniCheck(altFilterBar, ns.L("chkSearchBags"), function(on)
    Panel.altIncBags = on
    Panel.altViewPage = 1
    Panel:Refresh()
  end, "bag")
  altView.chkMail = ns.Compat.CreateMiniCheck(altFilterBar, ns.L("chkSearchMail"), function(on)
    Panel.altIncMail = on
    Panel.altViewPage = 1
    Panel:Refresh()
  end, "mail")
  altView.filterChecks = { altView.chkBags, altView.chkMail }

  altView.legend = makeSourceLegend(altFilterBar)
  altView.legend:SetPoint("TOPRIGHT", altFilterBar, "TOPRIGHT", 0, -2)

  altView.slots = {}
  for i = 1, 64 do -- dynamic responsive cached slots grid
    local okS, s = pcall(CreateFrame, "Button", nil, altView, "BackdropTemplate")
    if not okS or type(s) ~= "table" then s = CreateFrame("Button", nil, altView) end
    s:SetSize(44, 44)
    if type(s.SetBackdrop) == "function" then
      s:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 2 })
      s:SetBackdropColor(unpack(COLOR.slotBg))
      s:SetBackdropBorderColor(unpack(COLOR.slotBd))
      if ns.Compat and ns.Compat.RegisterThemedBackdrop then
        ns.Compat.RegisterThemedBackdrop(s, "slotBg", "slotBd", { onlyBg = true })
      end
    end
    s.icon = s:CreateTexture(nil, "ARTWORK")
    s.icon:SetPoint("TOPLEFT", 2, -2)
    s.icon:SetPoint("BOTTOMRIGHT", -2, 2)
    s.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    s.count = setShadow(ns.Fonts:String(s, "OVERLAY", "Number"))
    s.count:SetPoint("BOTTOMRIGHT", -3, 2)
    ns.Compat.AttachSourceBadges(s)
    if ns.Requests and ns.Requests.AttachBadge then ns.Requests:AttachBadge(s, "realm") end
    if type(s.RegisterForClicks) == "function" then s:RegisterForClicks("LeftButtonUp", "RightButtonUp") end
    s:SetScript("OnMouseDown", function()
      if ns.Gamepad and ns.Gamepad.NotifyInputActivity then ns.Gamepad:NotifyInputActivity(false) end
    end)
    s:SetScript("OnClick", function(selfBtn, mouseBtn)
      if mouseBtn == "RightButton" or (ns.Compat.IsGamepadMode() and mouseBtn == "LeftButton") then
        if selfBtn.pbkEntry and Panel.reqUI then
          Panel:CloseItemMenu()
          Panel.reqUI:OpenRealmItemMenu(selfBtn.pbkEntry, selfBtn)
          ns.Compat.PlaySound("click")
        end
        return
      end
      if selfBtn.pbkLink and IsShiftKeyDown() and not ns.Compat.IsGamepadMode() and type(ChatEdit_InsertLink) == "function" then
        pcall(ChatEdit_InsertLink, selfBtn.pbkLink)
      end
    end)
    s:SetScript("OnEnter", function(selfBtn)
      if GameTooltip and (selfBtn.pbkLink or selfBtn.pbkEntry) then
        GameTooltip:SetOwner(selfBtn, "ANCHOR_RIGHT")
        if selfBtn.pbkLink then
          pcall(GameTooltip.SetHyperlink, GameTooltip, selfBtn.pbkLink)
        elseif selfBtn.pbkEntry and selfBtn.pbkEntry.name then
          GameTooltip:SetText(selfBtn.pbkEntry.name, 1, 1, 1)
        end
        ns.Compat.AddSourceTooltipLines(GameTooltip, selfBtn.pbkEntry)
        GameTooltip:Show()
      end
    end)
    s:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    s.pbkHover = attachSlotHover(s)
    altView.slots[i] = s
  end

  local apager = CreateFrame("Frame", nil, altView)
  apager:SetHeight(24)
  apager:SetPoint("BOTTOMLEFT", 0, 0)
  apager:SetPoint("BOTTOMRIGHT", 0, 0)
  apager.prevBtn = makeWoWButton(apager, 76, 22, ns.L("btnPrev"), function()
    Panel.altViewPage = math.max(1, (Panel.altViewPage or 1) - 1)
    Panel:Refresh()
  end)
  apager.prevBtn:SetPoint("LEFT", 0, 0)
  apager.nextBtn = makeWoWButton(apager, 76, 22, ns.L("btnNext"), function()
    Panel.altViewPage = (Panel.altViewPage or 1) + 1
    Panel:Refresh()
  end)
  apager.nextBtn:SetPoint("RIGHT", 0, 0)
  apager.label = ns.Fonts:Ink(apager, "OVERLAY", "NormalSmall")
  apager.label:SetPoint("CENTER", 0, 0)
  altView.pager = apager

  -- RIGHT: Cross-Alt & Cross-Source Global Search
  rightPane:EnableMouseWheel(true)
  rightPane:SetScript("OnMouseWheel", function(_, delta)
    Panel.altSearchPage = math.max(1, (Panel.altSearchPage or 1) + ((delta or 0) > 0 and -1 or 1))
    Panel:Refresh()
  end)
  rightPane.head = makeSection(rightPane, ns.L("secGlobalSearch"))
  rightPane.head:SetPoint("TOPLEFT", 0, 0)
  rightPane.head:SetPoint("TOPRIGHT", 0, 0)

  local gBox, gEdit = makeSearchBox(rightPane, ns.L("globalSearchPh"), function(txt)
    Panel.altGlobalSearch = txt
    Panel.altSearchPage = 1
    Panel:Refresh()
  end)
  gBox:SetPoint("TOPLEFT", rightPane.head, "BOTTOMLEFT", 0, -4)
  gBox:SetPoint("TOPRIGHT", rightPane.head, "BOTTOMRIGHT", 0, -4)
  rightPane.searchBox = gBox
  rightPane.searchEdit = gEdit

  local rFilterBar = CreateFrame("Frame", nil, rightPane)
  rFilterBar:SetPoint("TOPLEFT", gBox, "BOTTOMLEFT", 0, -4)
  rFilterBar:SetPoint("TOPRIGHT", gBox, "BOTTOMRIGHT", 0, -4)
  rFilterBar:SetHeight(19)
  rightPane.filterBar = rFilterBar

  rightPane.chkBanks = ns.Compat.CreateMiniCheck(rFilterBar, ns.L("chkSearchBanks"), function(on)
    Panel.searchIncBanks = on
    Panel.altSearchPage = 1
    Panel:Refresh()
  end, "bank")
  rightPane.chkBags = ns.Compat.CreateMiniCheck(rFilterBar, ns.L("chkSearchBags"), function(on)
    Panel.searchIncBags = on
    Panel.altSearchPage = 1
    Panel:Refresh()
  end, "bag")
  rightPane.chkMail = ns.Compat.CreateMiniCheck(rFilterBar, ns.L("chkSearchMail"), function(on)
    Panel.searchIncMail = on
    Panel.altSearchPage = 1
    Panel:Refresh()
  end, "mail")
  rightPane.chkUnify = ns.Compat.CreateMiniCheck(rFilterBar, ns.L("chkUnifyChars"), function(on)
    Panel.searchUnifyChars = on
    Panel.altSearchPage = 1
    Panel:Refresh()
  end)
  rightPane.filterChecks = { rightPane.chkBanks, rightPane.chkBags, rightPane.chkMail, rightPane.chkUnify }

  rightPane.legendBar = makeSourceLegend(rightPane)
  rightPane.legendBar:SetPoint("TOPLEFT", rFilterBar, "BOTTOMLEFT", 2, -2)

  rightPane.rows = {}
  for i = 1, SEARCH_RESULTS_PER_PAGE do
    local r = makeSolidRow(rightPane, 38, 26, "Interface\\Icons\\INV_Misc_QuestionMark", function(selfBtn, mouseBtn)
      if mouseBtn == "RightButton" or (ns.Compat.IsGamepadMode() and mouseBtn == "LeftButton") then
        if selfBtn.pbkEntry and Panel.reqUI then
          Panel:CloseItemMenu()
          Panel.reqUI:OpenRealmItemMenu(selfBtn.pbkEntry, selfBtn)
          ns.Compat.PlaySound("click")
        end
        return
      end
      if selfBtn.pbkLink and IsShiftKeyDown() and not ns.Compat.IsGamepadMode() and type(ChatEdit_InsertLink) == "function" then
        pcall(ChatEdit_InsertLink, selfBtn.pbkLink)
      end
    end)
    if type(r.RegisterForClicks) == "function" then r:RegisterForClicks("LeftButtonUp", "RightButtonUp") end
    ns.Compat.AttachSourceBadges(r.slot)
    if ns.Requests and ns.Requests.AttachBadge then ns.Requests:AttachBadge(r.slot, "mini") end
    r:SetPoint("TOPLEFT", rightPane.legendBar, "BOTTOMLEFT", -2, -(4 + (i - 1) * 40))
    r:SetPoint("TOPRIGHT", rFilterBar, "BOTTOMRIGHT", 0, -(20 + (i - 1) * 40))
    r:HookScript("OnEnter", function(selfBtn)
      if GameTooltip and (selfBtn.pbkLink or selfBtn.pbkEntry) then
        GameTooltip:SetOwner(selfBtn, "ANCHOR_RIGHT")
        if selfBtn.pbkLink then
          pcall(GameTooltip.SetHyperlink, GameTooltip, selfBtn.pbkLink)
        elseif selfBtn.pbkEntry and selfBtn.pbkEntry.name then
          GameTooltip:SetText(selfBtn.pbkEntry.name, 1, 1, 1)
        end
        ns.Compat.AddSourceTooltipLines(GameTooltip, selfBtn.pbkEntry)
        GameTooltip:Show()
      end
    end)
    r:HookScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    rightPane.rows[i] = r
  end

  rightPane.hintText = ns.Fonts:Ink(rightPane, "OVERLAY", "HighlightSmall")
  rightPane.hintText:SetPoint("TOPLEFT", rightPane.legendBar, "BOTTOMLEFT", 2, -10)
  rightPane.hintText:SetPoint("TOPRIGHT", rFilterBar, "BOTTOMRIGHT", -4, -26)
  rightPane.hintText:SetWordWrap(true)

  local spager = CreateFrame("Frame", nil, rightPane)
  spager:SetHeight(24)
  spager:SetPoint("BOTTOMLEFT", 0, 0)
  spager:SetPoint("BOTTOMRIGHT", 0, 0)
  spager.prevBtn = ns.Compat.CreateArrowButton(spager, "left", 24, function()
    Panel.altSearchPage = math.max(1, (Panel.altSearchPage or 1) - 1)
    Panel:Refresh()
  end)
  spager.prevBtn:SetPoint("LEFT", 0, 0)
  spager.prevBtn:SetScript("OnMouseDown", function()
    if ns.Compat and ns.Compat.NotifyInputActivity then ns.Compat.NotifyInputActivity(false) end
  end)
  spager.nextBtn = ns.Compat.CreateArrowButton(spager, "right", 24, function()
    Panel.altSearchPage = (Panel.altSearchPage or 1) + 1
    Panel:Refresh()
  end)
  spager.nextBtn:SetPoint("RIGHT", 0, 0)
  spager.nextBtn:SetScript("OnMouseDown", function()
    if ns.Compat and ns.Compat.NotifyInputActivity then ns.Compat.NotifyInputActivity(false) end
  end)
  spager.label = ns.Fonts:Ink(spager, "OVERLAY", "NormalSmall")
  spager.label:SetPoint("CENTER", 0, 0)
  rightPane.pager = spager
end

function Panel:LayoutVaultToolbar(hasWarband, showBuy, withdrawN, reqN)
  if not self.vaultHero or not self.vaultUI then return end
  local ui = self.vaultUI
  local barHost = self.topBar or self.vaultHero
  local padX = (barHost == self.topBar) and 4 or 0
  local padY = (barHost == self.topBar) and -3 or 0
  local showPad = ns.Compat.ShouldShowGamepadHints()
  local st = ns.Engine.stats or {}
  local fScale = (ns.Fonts and tonumber(ns.Fonts.fontUserScale)) or 1.0
  local extraW = (fScale > 1.05) and math.min(12, math.ceil((fScale - 1.0) * 18)) or 0
  local matchHas = (st.matchingInBags or 0) > 0
  local reagHas = (st.reagentsInBags or 0) > 0
  local withHas = (tonumber(withdrawN) or 0) > 0
  local showReq = (tonumber(reqN) or 0) > 0 and ui.utilReq ~= nil

  local matchW = matchHas and (40 + extraW) or 28
  local reagW = reagHas and (40 + extraW) or 28
  local withW = withHas and (40 + extraW) or 28
  local reqW = 40 + extraW

  -- SINGLE-ROW ICON TOOLBAR (24px) inside self.topBar beside portrait: Search (flex) | [R-Stick] 5 Category Icons | Match, Reag, WithdrawCat, [WithdrawReq], Sort, Group, +Tab, Warband
  local rightBtns = {}
  if hasWarband then rightBtns[#rightBtns + 1] = { btn = ui.utilWarband, w = 30, minW = 24 } end
  if showBuy then rightBtns[#rightBtns + 1] = { btn = ui.utilBuy, w = 32, minW = 24 } end
  rightBtns[#rightBtns + 1] = { btn = ui.utilGroup, w = 28, minW = 24 }
  rightBtns[#rightBtns + 1] = { btn = ui.utilSort, w = 28, minW = 24 }
  if showReq then rightBtns[#rightBtns + 1] = { btn = ui.utilReq, w = reqW, minW = 34 } end
  rightBtns[#rightBtns + 1] = { btn = ui.utilWithdraw, w = withW, minW = withHas and 34 or 24 }
  rightBtns[#rightBtns + 1] = { btn = ui.utilReag, w = reagW, minW = reagHas and 34 or 24 }
  rightBtns[#rightBtns + 1] = { btn = ui.utilMatch, w = matchW, minW = matchHas and 34 or 24 }

  ui.utilWarband:SetShown(hasWarband == true)
  ui.utilBuy:SetShown(showBuy == true)
  if ui.utilReq then ui.utilReq:SetShown(showReq) end

  local uGap = 3
  local catGap = 7
  local catW = 28
  local glyphW = 0
  if showPad and ui.ltGlyph then
    ui.ltGlyph:SetText(ns.Compat.KeyGlyph("PADRSTICK", 16))
    glyphW = math.max(18, math.ceil((ui.ltGlyph:GetStringWidth() or 18))) + 9
  end
  local barW = posDim(barHost:GetWidth(), (self.stableWinW or WIN_WIDTH) - 68) - padX * 2
  local function computeRightUsed()
    local total = glyphW + catGap + (#ui.catBtns * catW) + math.max(0, #ui.catBtns - 1) * uGap
    for idx, item in ipairs(rightBtns) do
      total = total + item.w + (idx > 1 and uGap or 0)
    end
    return total
  end
  if (barW - computeRightUsed()) < 130 then
    uGap = 2
    catGap = 4
    catW = 24
    if (barW - computeRightUsed()) < 130 then
      for _, item in ipairs(rightBtns) do item.w = item.minW end
    end
    if (barW - computeRightUsed()) < 130 then
      catW = 22
    end
  end

  local prevBtn = nil
  for _, item in ipairs(rightBtns) do
    local b = item.btn
    b:ClearAllPoints()
    b:SetSize(item.w, 24)
    if not prevBtn then
      b:SetPoint("TOPRIGHT", barHost, "TOPRIGHT", -padX, padY)
    else
      b:SetPoint("RIGHT", prevBtn, "LEFT", -uGap, 0)
    end
    prevBtn = b
  end

  local catAnchor = prevBtn
  for i = #ui.catBtns, 1, -1 do
    local b = ui.catBtns[i]
    b:ClearAllPoints()
    b:SetSize(catW, 24)
    b:SetPoint("RIGHT", catAnchor, "LEFT", (i == #ui.catBtns) and -catGap or -uGap, 0)
    catAnchor = b
  end

  local rightOffset = -5
  if showPad and ui.ltGlyph then
    ui.ltGlyph:ClearAllPoints()
    ui.ltGlyph:SetPoint("RIGHT", catAnchor, "LEFT", -4, 0)
    ui.ltGlyph:Show()
    rightOffset = -glyphW
  elseif ui.ltGlyph then
    ui.ltGlyph:Hide()
  end

  ui.searchBox:ClearAllPoints()
  ui.searchBox:SetHeight(24)
  ui.searchBox:SetPoint("TOPLEFT", barHost, "TOPLEFT", padX, padY)
  ui.searchBox:SetPoint("TOPRIGHT", catAnchor, "TOPLEFT", rightOffset, 0)
end

function Panel:UpdateVaultScrollThumb()
  local vui = self.vaultUI
  if not vui or not vui.scrollFrame or not vui.scrollTrack then return end
  local sf = vui.scrollFrame
  local track = vui.scrollTrack
  local maxS = sf.pbkMaxScroll or 0
  if maxS <= 0 then
    track:Hide()
    return
  end
  track:Show()
  local viewH = sf.pbkViewH or posDim(sf:GetHeight(), 300)
  local contentH = viewH + maxS
  local trackH = math.max(24, posDim(track:GetHeight(), viewH) - 4)
  local thumbH = math.max(20, math.floor(trackH * (viewH / contentH)))
  local cur = math.max(0, math.min(maxS, sf:GetVerticalScroll() or 0))
  local offset = (maxS > 0) and math.floor((cur / maxS) * (trackH - thumbH)) or 0
  track.thumb:SetHeight(thumbH)
  track.thumb:ClearAllPoints()
  track.thumb:SetPoint("TOP", track, "TOP", 0, -offset)
end

local function vaultScrollTick(dt)
  local sf = Panel.vaultUI and Panel.vaultUI.scrollFrame
  if not (Panel.frame and Panel.frame:IsShown() and Panel.activeTab == "vault" and sf and sf:IsVisible()) then
    Panel._scrollTarget = nil
    return false
  end
  local maxS = sf.pbkMaxScroll or 0
  local tgt = math.max(0, math.min(maxS, Panel._scrollTarget or 0))
  local cur = sf:GetVerticalScroll() or 0
  local nxt = ns.Anim:StepExp(cur, tgt, 24, dt)
  if math.abs(nxt - tgt) < 0.5 then
    sf:SetVerticalScroll(tgt)
    Panel:UpdateVaultScrollThumb()
    Panel._scrollTarget = nil
    return false
  end
  sf:SetVerticalScroll(nxt)
  Panel:UpdateVaultScrollThumb()
  return true
end

function Panel:StopSmoothScroll()
  self._scrollTarget = nil
  if ns.Anim and ns.Anim.Unregister then ns.Anim:Unregister("pbkGridScroll") end
end

function Panel:SetVaultScrollTarget(targetPx, instant)
  local vui = self.vaultUI
  if not vui or not vui.scrollFrame then return end
  local sf = vui.scrollFrame
  local maxS = sf.pbkMaxScroll or 0
  local clamped = math.max(0, math.min(maxS, targetPx or 0))
  if instant or (not ns.Anim) or (not ns.Anim.IsEnabled) or (not ns.Anim:IsEnabled()) or ns.Compat.InCombat() then
    self:StopSmoothScroll()
    sf:SetVerticalScroll(clamped)
    self:UpdateVaultScrollThumb()
    return
  end
  self._scrollTarget = clamped
  ns.Anim:Register("pbkGridScroll", vaultScrollTick)
end

function Panel:ScrollVaultBy(deltaPx)
  local vui = self.vaultUI
  if not vui or not vui.scrollFrame then return end
  local sf = vui.scrollFrame
  local maxS = sf.pbkMaxScroll or 0
  if maxS <= 0 then return end
  local base = (self._scrollTarget ~= nil) and self._scrollTarget or (sf:GetVerticalScroll() or 0)
  local nextS = math.max(0, math.min(maxS, base + (deltaPx or 0)))
  if nextS ~= base or self._scrollTarget ~= nil then
    self:SetVaultScrollTarget(nextS, false)
  end
end

function Panel:EnsureVaultNodeVisible(node)
  if self.activeTab ~= "vault" or not node or not node.pbkBankSlot then return end
  local vui = self.vaultUI
  local sf = vui and vui.scrollFrame
  if not sf or (sf.pbkMaxScroll or 0) <= 0 then return end
  local sfTop = type(sf.GetTop) == "function" and sf:GetTop() or nil
  local sfBot = type(sf.GetBottom) == "function" and sf:GetBottom() or nil
  local nTop = type(node.GetTop) == "function" and node:GetTop() or nil
  local nBot = type(node.GetBottom) == "function" and node:GetBottom() or nil
  if not (sfTop and sfBot and nTop and nBot) then return end
  local maxS = sf.pbkMaxScroll or 0
  local cur = sf:GetVerticalScroll() or 0
  local pad = 4
  if nTop > (sfTop - pad) then
    local nextS = math.max(0, cur - (nTop - (sfTop - pad)))
    if vui.slots and node == vui.slots[1] then nextS = 0 end
    self:SetVaultScrollTarget(nextS, true)
  elseif nBot < (sfBot + pad) then
    local nextS = math.min(maxS, cur + ((sfBot + pad) - nBot))
    self:SetVaultScrollTarget(nextS, true)
  end
end

function Panel:ComputeStableSize(fullCapacity, groupedH)
  local cols = math.max(10, math.min(18, tonumber(ns.db and ns.db.bankCols) or 14))
  local slotSz = math.max(30, math.min(46, tonumber(ns.db and ns.db.slotSize) or 36))
  local gap = 4
  local topOffset = (self._showVaultTabBar == true) and 32 or 2
  local footerReserve = 52
  local maxGridH = 520

  local cap = tonumber(fullCapacity)
  if not cap or cap < 28 then cap = 56 end
  local useGrouped = (ns.db and ns.db.groupByCategory == true)
  local rows = math.max(4, math.ceil(cap / cols))
  local estH = tonumber(groupedH) or (rows * slotSz + (rows - 1) * gap + (useGrouped and 96 or 0))
  while estH > maxGridH and cols < 18 do
    cols = cols + 1
    rows = math.max(4, math.ceil(cap / cols))
    estH = tonumber(groupedH) or (rows * slotSz + (rows - 1) * gap + (useGrouped and 96 or 0))
  end
  while estH > maxGridH and slotSz > 26 do
    slotSz = slotSz - 2
    estH = tonumber(groupedH) or (rows * slotSz + (rows - 1) * gap + (useGrouped and 96 or 0))
  end
  estH = math.min(maxGridH, estH)

  local totalW = slotSz * cols + gap * (cols - 1)
  local innerW = math.max(584, totalW + 8)
  local innerH = math.max(388, topOffset + estH + footerReserve)
  local winW = innerW + 36 -- min 620 px, constant across ALL 5 tabs & ALL filters!
  local winH = innerH + 124 -- min 512 px, capped for ScrollFrame on 5-8 tab Retail vaults!
  return winW, winH, cols, slotSz
end

function Panel:LayoutPanes(slotCount, groups)
  if not self.frame or not self.vaultHero or not self.vaultUI then return end
  local gap = 4
  local topOffset = (self._showVaultTabBar == true) and 32 or 2
  local footerReserve = 52
  local maxGridH = 520
  local headerH = 18
  local groupGap = 6

  local st = ns.Engine.stats or {}
  local fullCap = tonumber(st.totalSlots) or 0
  if fullCap < 28 then fullCap = math.max(56, tonumber(slotCount) or 56) end

  local cols = math.max(10, math.min(18, tonumber(ns.db and ns.db.bankCols) or 14))
  local slotSz = math.max(30, math.min(46, tonumber(ns.db and ns.db.slotSize) or 36))
  local useGroups = (type(groups) == "table" and #groups > 0)
  local isUnfilteredAll = ((self.activeTab or "vault") == "vault" and self.filterCat == "all" and not self.filterTabIdx and (self.searchText or "") == "")

  local measuredGroupH = nil
  if useGroups then
    local function calcGroupedH(c, sz)
      local y = 0
      for gi, g in ipairs(groups) do
        if gi > 1 then y = y + groupGap end
        y = y + headerH
        local r = math.max(1, math.ceil(#g.items / c))
        y = y + r * sz + (r - 1) * gap
      end
      return y
    end
    while calcGroupedH(cols, slotSz) > maxGridH and cols < 18 do cols = cols + 1 end
    while calcGroupedH(cols, slotSz) > maxGridH and slotSz > 26 do slotSz = slotSz - 2 end
    measuredGroupH = calcGroupedH(cols, slotSz)
  end

  local cfgSig = string.format("%s:%d:%d:%d:%s:%s",
    tostring(ns.Engine.vaultType or "character"), fullCap,
    tonumber(ns.db and ns.db.bankCols) or 14, tonumber(ns.db and ns.db.slotSize) or 36,
    tostring(ns.db and ns.db.groupByCategory == true), tostring(self._showVaultTabBar == true))

  if self.stableCfgSig ~= cfgSig or not self.stableWinW then
    local w, h, c, sz = self:ComputeStableSize(fullCap, isUnfilteredAll and measuredGroupH or nil)
    self.stableCfgSig = cfgSig
    self.stableWinW = w
    self.stableWinH = h
    self.stableCols = c
    self.stableSlotSz = sz
  elseif isUnfilteredAll and measuredGroupH then
    local needH = math.max(512, topOffset + math.min(maxGridH, measuredGroupH) + footerReserve + 124)
    if needH > self.stableWinH then self.stableWinH = needH end
    self.stableCols = cols
    self.stableSlotSz = slotSz
  end

  local winW = self.stableWinW
  local winH = self.stableWinH
  cols = self.stableCols or cols
  slotSz = self.stableSlotSz or slotSz
  local innerW = winW - 36
  self.heroInnerW = innerW
  self.frame:SetSize(winW, winH)
  if self.focusGlow and type(self.focusGlow.OnBackdropSizeChanged) == "function" then
    pcall(self.focusGlow.OnBackdropSizeChanged, self.focusGlow)
  end

  -- Vault Grid inside ScrollFrame (constant viewport size — ZERO jump, scrolls smoothly for 5-8 tab Retail vaults!)
  if (self.activeTab or "vault") == "vault" then
    local vui = self.vaultUI
    if vui.tabBar then
      vui.tabBar:ClearAllPoints()
      vui.tabBar:SetPoint("TOPLEFT", self.vaultHero, "TOPLEFT", 0, 0)
      vui.tabBar:SetPoint("TOPRIGHT", self.vaultHero, "TOPRIGHT", 0, 0)
      vui.tabBar:SetHeight(28)
      vui.tabBar:SetShown(self._showVaultTabBar == true)
    end
    if vui.scrollFrame then
      vui.scrollFrame:ClearAllPoints()
      vui.scrollFrame:SetPoint("TOPLEFT", self.vaultHero, "TOPLEFT", 0, -topOffset)
      vui.scrollFrame:SetPoint("BOTTOMRIGHT", vui.footer, "TOPRIGHT", 0, 6)
    end
    local slotParent = vui.scrollChild or self.vaultHero
    local count = tonumber(slotCount) or self.lastVaultSlotCount or 56
    if count < 1 then count = 1 end
    self.lastVaultSlotCount = count

    while #vui.slots < count do
      vui.slots[#vui.slots + 1] = createBankSlotButton(slotParent)
    end

    local viewH = math.max(100, (winH - 124) - topOffset - footerReserve)
    local contentH = 0
    if useGroups then
      for gi, g in ipairs(groups) do
        if gi > 1 then contentH = contentH + groupGap end
        contentH = contentH + headerH
        local gRows = math.max(1, math.ceil(#g.items / cols))
        contentH = contentH + gRows * slotSz + (gRows - 1) * gap
      end
    else
      local gridRows = math.max(1, math.ceil(count / cols))
      contentH = gridRows * slotSz + (gridRows - 1) * gap
    end

    local needsScroll = contentH > viewH
    local availW = innerW - (needsScroll and 10 or 0)
    local totalW = slotSz * cols + gap * (cols - 1)
    local startX = math.max(0, math.floor((availW - totalW) / 2))
    local startY = 0

    if useGroups then
      local curY = startY
      local slotIdx = 0
      for gi, g in ipairs(groups) do
        if gi > 1 then curY = curY + groupGap end
        local hdr = vui.groupHeaders and vui.groupHeaders[gi]
        if hdr then
          hdr:ClearAllPoints()
          hdr:SetSize(totalW, 16)
          hdr:SetPoint("TOPLEFT", slotParent, "TOPLEFT", startX, -curY)
          local ico = g.icon and (ns.Compat.IconMarkup(g.icon, 13) .. " ") or ""
          hdr.label:SetText(string.format("%s%s (%d)", ico, ns.L(g.labelKey), #g.items))
          hdr:Show()
        end
        curY = curY + headerH
        local gRows = math.max(1, math.ceil(#g.items / cols))
        for itemIdx = 1, #g.items do
          slotIdx = slotIdx + 1
          local col = (itemIdx - 1) % cols
          local row = math.floor((itemIdx - 1) / cols)
          local s = vui.slots[slotIdx]
          s:ClearAllPoints()
          s:SetSize(slotSz, slotSz)
          s:SetPoint("TOPLEFT", slotParent, "TOPLEFT", startX + col * (slotSz + gap), -(curY + row * (slotSz + gap)))
          s:Show()
        end
        curY = curY + gRows * slotSz + (gRows - 1) * gap
      end
      for hi = #groups + 1, #(vui.groupHeaders or {}) do
        vui.groupHeaders[hi]:Hide()
      end
      for i = slotIdx + 1, #vui.slots do
        local s = vui.slots[i]
        s.pbkRec = nil
        s.pbkPadFocus = false
        s:Hide()
        if s._pbkHadOverlay then
          self:UpdateSlotOverlays(s, nil)
          s._pbkHadOverlay = false
        end
      end
    else
      for hi = 1, #(vui.groupHeaders or {}) do
        vui.groupHeaders[hi]:Hide()
      end
      for i = 1, #vui.slots do
        local s = vui.slots[i]
        if i <= count then
          local col = (i - 1) % cols
          local row = math.floor((i - 1) / cols)
          s:ClearAllPoints()
          s:SetSize(slotSz, slotSz)
          s:SetPoint("TOPLEFT", slotParent, "TOPLEFT", startX + col * (slotSz + gap), -(startY + row * (slotSz + gap)))
          s:Show()
        else
          s.pbkRec = nil
          s.pbkPadFocus = false
          s:Hide()
          if s._pbkHadOverlay then
            self:UpdateSlotOverlays(s, nil)
            s._pbkHadOverlay = false
          end
        end
      end
    end

    if vui.scrollFrame and vui.scrollChild then
      vui.scrollChild:SetSize(availW, math.max(viewH, contentH))
      local maxScroll = math.max(0, contentH - viewH)
      vui.scrollFrame.pbkViewH = viewH
      vui.scrollFrame.pbkMaxScroll = maxScroll
      vui.scrollFrame.pbkScrollStep = math.max(28, slotSz + gap)
      local curScroll = math.max(0, math.min(maxScroll, vui.scrollFrame:GetVerticalScroll() or 0))
      vui.scrollFrame:SetVerticalScroll(curScroll)
      if type(vui.scrollFrame.UpdateScrollChildRect) == "function" then
        vui.scrollFrame:UpdateScrollChildRect()
      end
      self:UpdateVaultScrollThumb()
    end
    return innerW
  end

  -- Dual-pane tabs (Deposit / Withdraw / Alts / Settings) keep the EXACT SAME stable window size!
  -- Deposit & Withdraw use TRANSFER_RIGHT_W (228px) and Alts uses ALTS_RIGHT_W (248px) so every
  -- left item grid fits cleanly inside leftOuter with zero overflow at any window width!
  local activeTab = self.activeTab or "vault"
  local isTransferTab = (activeTab == "transfer")
  local activeRightW = isTransferTab and TRANSFER_RIGHT_W or (activeTab == "alts" and ALTS_RIGHT_W or RIGHT_PANE_W)
  if self.leftOuter then
    self.leftOuter:ClearAllPoints()
    self.leftOuter:SetPoint("TOPLEFT", self.frame, "TOPLEFT", 10, -64)
    self.leftOuter:SetPoint("BOTTOMRIGHT", self.frame, "BOTTOMRIGHT", -(10 + activeRightW + 10), 44)
  end

  local transferLW = winW - 20 - TRANSFER_RIGHT_W - 10 - 14
  local transferRW = TRANSFER_RIGHT_W - 14
  local subGap = 4

  local function layoutDualGrid(parentPane, slots, paneW)
    if not (parentPane and slots) then return end
    local cols = math.max(5, math.min(9, math.floor((paneW + subGap) / (34 + subGap))))
    local sSz = math.max(26, math.min(40, math.floor((paneW - subGap * (cols - 1)) / cols)))
    local sTot = sSz * cols + subGap * (cols - 1)
    local sX = math.max(0, math.floor((paneW - sTot) / 2))
    for i = 1, DEP_SLOTS_PER_PAGE do
      local col = (i - 1) % cols
      local row = math.floor((i - 1) / cols)
      local s = slots[i]
      s:ClearAllPoints()
      s:SetSize(sSz, sSz)
      s:SetPoint("TOPLEFT", parentPane, "TOPLEFT", sX + col * (sSz + subGap), -(48 + row * (sSz + subGap)))
    end
  end

  local function layoutTransferRight(rp)
    if not rp then return end
    local rw = transferRW
    if rp.targetStrip then
      rp.targetStrip:ClearAllPoints()
      rp.targetStrip:SetPoint("TOPLEFT", rp, "TOPLEFT", 0, 0)
      rp.targetStrip:SetPoint("TOPRIGHT", rp, "TOPRIGHT", 0, 0)
      rp.targetStrip:SetHeight(22)
      layoutContainerTargetStrip(rp, rw)
    end
    local catTopY = rp.targetStrip and -28 or 0
    rp.catHead:ClearAllPoints()
    rp.catHead:SetPoint("TOPLEFT", rp, "TOPLEFT", 0, catTopY)
    rp.catHead:SetPoint("TOPRIGHT", rp, "TOPRIGHT", 0, catTopY)

    local aGapX = 4
    local cCount = #rp.catBtns
    local cW = math.floor((rw - aGapX * (cCount - 1)) / cCount)
    local cRem = rw - (cW * cCount + aGapX * (cCount - 1))
    for i, b in ipairs(rp.catBtns) do
      b:ClearAllPoints()
      b:SetSize(cW + (i == cCount and cRem or 0), 26)
      b:SetPoint("TOPLEFT", rp.catHead, "BOTTOMLEFT", (i - 1) * (cW + aGapX), -4)
    end

    local profTopY = catTopY - (15 + 4 + 26 + 8)
    rp.profHead:ClearAllPoints()
    rp.profHead:SetPoint("TOPLEFT", rp, "TOPLEFT", 0, profTopY)
    rp.profHead:SetPoint("TOPRIGHT", rp, "TOPRIGHT", 0, profTopY)

    -- Compact 5x2 square icon tiles (~39x34 px) instead of bulky 3x3 rectangles!
    local pCols, pGap, pH = 5, 4, 34
    local pW = math.floor((rw - pGap * (pCols - 1)) / pCols)
    local pRem = rw - (pW * pCols + pGap * (pCols - 1))
    local pRows = math.max(1, math.ceil(#rp.profTiles / pCols))
    for i, tile in ipairs(rp.profTiles) do
      local col = (i - 1) % pCols
      local row = math.floor((i - 1) / pCols)
      tile:ClearAllPoints()
      tile:SetSize(pW + (col == pCols - 1 and pRem or 0), pH)
      tile:SetPoint("TOPLEFT", rp.profHead, "BOTTOMLEFT", col * (pW + pGap), -(4 + row * (pH + pGap)))
    end

    rp.profBanner:ClearAllPoints()
    rp.profBanner:SetHeight(56)
    rp.profBanner:SetPoint("TOPLEFT", rp.profHead, "BOTTOMLEFT", 0, -(4 + pH * pRows + pGap * (pRows - 1) + 6))
    rp.profBanner:SetPoint("TOPRIGHT", rp.profHead, "BOTTOMRIGHT", 0, -(4 + pH * pRows + pGap * (pRows - 1) + 6))

    local hW = math.floor((rw - 6) / 2)
    local hRem = rw - (hW * 2 + 6)
    if rp.wbGoldBtns then
      local gCount, gGap = #rp.wbGoldBtns, 4
      local qW = math.floor((rw - gGap * (gCount - 1)) / gCount)
      local qRem = rw - (qW * gCount + gGap * (gCount - 1))
      for i, b in ipairs(rp.wbGoldBtns) do
        b:ClearAllPoints()
        b:SetSize(qW + (i == gCount and qRem or 0), 25)
        b:SetPoint("BOTTOMLEFT", rp, "BOTTOMLEFT", (i - 1) * (qW + gGap), 0)
      end
      rp.restackBtn:ClearAllPoints()
      rp.restackBtn:SetSize(hW, 25)
      rp.restackBtn:SetPoint("BOTTOMLEFT", rp, "BOTTOMLEFT", 0, 0)
      rp.reagBtn:ClearAllPoints()
      rp.reagBtn:SetSize(hW + hRem, 25)
      rp.reagBtn:SetPoint("BOTTOMRIGHT", rp, "BOTTOMRIGHT", 0, 0)
    elseif rp.reagBtn and rp.boundBtn then
      rp.reagBtn:ClearAllPoints()
      rp.reagBtn:SetSize(hW, 25)
      rp.reagBtn:SetPoint("BOTTOMLEFT", rp, "BOTTOMLEFT", 0, 0)
      rp.boundBtn:ClearAllPoints()
      rp.boundBtn:SetSize(hW + hRem, 25)
      rp.boundBtn:SetPoint("BOTTOMRIGHT", rp, "BOTTOMRIGHT", 0, 0)
      if rp.reqBtn and rp.reqBtn:IsShown() then
        rp.reqBtn:ClearAllPoints()
        rp.reqBtn:SetSize(rw, 25)
        rp.reqBtn:SetPoint("BOTTOMLEFT", rp, "BOTTOMLEFT", 0, 29)
      end
    end

    local headY = (rp.reqBtn and rp.reqBtn:IsShown()) and 58 or 29
    rp.bottomHead:ClearAllPoints()
    rp.bottomHead:SetPoint("BOTTOMLEFT", rp, "BOTTOMLEFT", 0, headY)
    rp.bottomHead:SetPoint("BOTTOMRIGHT", rp, "BOTTOMRIGHT", 0, headY)
  end

  if activeTab == "transfer" then
    if (self.transferDir or "deposit") == "withdraw" then
      layoutDualGrid(self.withLeft, self.withUI and self.withUI.slots, transferLW)
      layoutTransferRight(self.withRight)
    else
      layoutDualGrid(self.depLeft, self.depUI and self.depUI.slots, transferLW)
      layoutTransferRight(self.depRight)
    end
  end

  -- Alts Cached Grid (responsive columns & rows so slots NEVER overflow leftOuter!)
  if activeTab == "alts" and self.altsUI and self.altsUI.altView then
    local lw = winW - 20 - ALTS_RIGHT_W - 10 - 14
    local av = self.altsUI.altView
    local legW = (av.legend and av.legend:IsShown()) and (posDim(av.legend:GetWidth(), 120) + 8) or 0
    local fbH = 0
    if av.filterBar and av.filterChecks then
      fbH = layoutFilterChecks(av.filterBar, av.filterChecks, math.max(100, lw - legW))
      if fbH == 0 and av.legend and av.legend:IsShown() then
        fbH = 16
        av.filterBar:SetHeight(16)
        av.filterBar:Show()
      end
    end
    local altSig = string.format("%d:%d:%d", winW, winH, fbH)
    if self._lastAltLayoutSig ~= altSig then
      self._lastAltLayoutSig = altSig
      local topGridY = (fbH > 0) and (58 + fbH + 4) or 58
      local altGap = 4
      local altCols = math.max(5, math.min(9, math.floor((lw + altGap) / (34 + altGap))))
      local altSlot = math.max(26, math.min(40, math.floor((lw - altGap * (altCols - 1)) / altCols)))
      local altTotalW = altSlot * altCols + altGap * (altCols - 1)
      local altStartX = math.max(0, math.floor((lw - altTotalW) / 2))
      local availH = math.max(140, winH - 125 - 14 - topGridY - 28)
      local altRows = math.max(3, math.min(8, math.floor((availH + altGap) / (altSlot + altGap))))
      local perPage = math.min(#av.slots, altCols * altRows)
      self.altSlotsPerPage = perPage
      for i, s in ipairs(av.slots) do
        if i <= perPage then
          local col = (i - 1) % altCols
          local row = math.floor((i - 1) / altCols)
          s:ClearAllPoints()
          s:SetSize(altSlot, altSlot)
          s:SetPoint("TOPLEFT", av, "TOPLEFT", altStartX + col * (altSlot + altGap), -(topGridY + row * (altSlot + altGap)))
        else
          s:Hide()
        end
      end
    end
  end
  if activeTab == "alts" and self.altsRight and self.altsRight.filterBar and self.altsRight.filterChecks then
    layoutFilterChecks(self.altsRight.filterBar, self.altsRight.filterChecks, ALTS_RIGHT_W - 14)
  end
end

------------------------------------------------------------------------
-- Window Construction
------------------------------------------------------------------------

function Panel:Create()
  if self.frame then return self.frame end
  if ns.Compat and ns.Compat.ApplyTheme then ns.Compat.ApplyTheme() end

  local okTpl, f = pcall(CreateFrame, "Frame", "PadBankPanel", UIParent, "ButtonFrameTemplate")
  local nativeChrome = okTpl and type(f) == "table"
  if not nativeChrome then
    local okBg, fb = pcall(CreateFrame, "Frame", "PadBankPanel", UIParent, "BackdropTemplate")
    f = (okBg and type(fb) == "table") and fb or CreateFrame("Frame", "PadBankPanel", UIParent)
    if type(f.SetBackdrop) == "function" then
      f:SetBackdrop({
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 16,
        insets = { left = 4, right = 4, top = 4, bottom = 4 },
      })
      f:SetBackdropColor(0.11, 0.09, 0.07, 0.98)
      f:SetBackdropBorderColor(0.60, 0.48, 0.28, 1)
    end
  else
    if type(ButtonFrameTemplate_ShowPortrait) == "function" then pcall(ButtonFrameTemplate_ShowPortrait, f) end
    if type(ButtonFrameTemplate_HideButtonBar) == "function" then pcall(ButtonFrameTemplate_HideButtonBar, f) end
    if type(f.Inset) == "table" then f.Inset:Hide() end
    setWindowPortrait(f, "Interface\\Icons\\INV_Box_01")
    if type(f.CloseButton) == "table" then
      f.CloseButton.pbkSkipPad = true
      f.CloseButton:SetScript("OnClick", function() Panel:CloseBank() end)
    end
  end
  if type(f.CloseButton) ~= "table" then
    f.CloseButton = ns.Compat.CreateCloseButton(f, 24, function() Panel:CloseBank() end)
    f.CloseButton:SetPoint("TOPRIGHT", f, "TOPRIGHT", -2, -2)
    f.CloseButton.pbkSkipPad = true
    f.CloseButton.pbkPadFocus = false
  end

  f:SetSize(WIN_WIDTH, WIN_HEIGHT)
  f:SetFrameStrata("MEDIUM")
  f:SetFrameLevel(10)
  f:SetToplevel(true)
  f:SetClampedToScreen(true)
  f:EnableMouse(true)
  f:SetMovable(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", function(selfFrame)
    if type(selfFrame.StopMovingOrSizing) == "function" then selfFrame:StopMovingOrSizing() end
    Panel:SavePosition()
  end)
  f:Hide()
  self.frame = f
  if ns.Compat and ns.Compat.RegisterThemedWindow then ns.Compat.RegisterThemedWindow(f) end

  local okGlow, glow = pcall(CreateFrame, "Frame", nil, f, "BackdropTemplate")
  if not okGlow or type(glow) ~= "table" then glow = CreateFrame("Frame", nil, f) end
  glow:SetPoint("TOPLEFT", f, "TOPLEFT", -4, 4)
  glow:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 4, -4)
  glow:SetFrameLevel((f:GetFrameLevel() or 46) + 12)
  glow:EnableMouse(false)
  if type(glow.SetBackdrop) == "function" then
    glow:SetBackdrop({ edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 14 })
    glow:SetBackdropBorderColor(0.96, 0.80, 0.28, 0.92)
  end
  self.focusGlow = glow

  -- Top compact toolbar strip beside portrait (shown on Vault tab only — stats live at the bottom!)
  local okTop, topBar = pcall(CreateFrame, "Frame", nil, f, "BackdropTemplate")
  if not okTop or type(topBar) ~= "table" then topBar = CreateFrame("Frame", nil, f) end
  topBar:SetPoint("TOPLEFT", f, "TOPLEFT", 58, -29)
  topBar:SetPoint("TOPRIGHT", f, "TOPRIGHT", -10, -29)
  topBar:SetHeight(30)
  if type(topBar.SetBackdrop) == "function" then
    topBar:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    topBar:SetBackdropColor(unpack(COLOR.barBg))
    topBar:SetBackdropBorderColor(unpack(COLOR.barBd))
    if ns.Compat and ns.Compat.RegisterThemedBackdrop then
      ns.Compat.RegisterThemedBackdrop(topBar, "barBg", "barBd")
    end
  end
  self.topBar = topBar

  -- Transfer Direction Toggle Bar beside portrait (shown on Transfer tab only)
  local okTr, trBar = pcall(CreateFrame, "Frame", nil, f, "BackdropTemplate")
  if not okTr or type(trBar) ~= "table" then trBar = CreateFrame("Frame", nil, f) end
  trBar:SetPoint("TOPLEFT", f, "TOPLEFT", 58, -29)
  trBar:SetPoint("TOPRIGHT", f, "TOPRIGHT", -10, -29)
  trBar:SetHeight(30)
  if type(trBar.SetBackdrop) == "function" then
    trBar:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    trBar:SetBackdropColor(unpack(COLOR.barBg))
    trBar:SetBackdropBorderColor(unpack(COLOR.barBd))
    if ns.Compat and ns.Compat.RegisterThemedBackdrop then
      ns.Compat.RegisterThemedBackdrop(trBar, "barBg", "barBd")
    end
  end
  trBar:Hide()
  self.transferTopBar = trBar

  local function makeDirToggleBtn(parent, dir)
    local b = makeQuietToolBtn(parent, 124, 22, function()
      Panel:SetTransferDir(dir, true)
      ns.Compat.PlaySound("click")
    end)
    b.activeBar = b:CreateTexture(nil, "OVERLAY")
    b.activeBar:SetHeight(2)
    b.activeBar:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 2, 1)
    b.activeBar:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -2, 1)
    b.activeBar:SetColorTexture(1.0, 0.86, 0.28, 1.0)
    b.activeBar:Hide()
    return b
  end
  self.dirDepBtn = makeDirToggleBtn(trBar, "deposit")
  self.dirDepBtn:SetPoint("LEFT", trBar, "LEFT", 6, 0)
  self.dirWithBtn = makeDirToggleBtn(trBar, "withdraw")
  self.dirWithBtn:SetPoint("LEFT", self.dirDepBtn, "RIGHT", 4, 0)

  self.dirFlipHint = setShadow(ns.Fonts:String(trBar, "OVERLAY", "HighlightSmall"))
  self.dirFlipHint:SetPoint("RIGHT", trBar, "RIGHT", -8, 0)
  self.dirFlipHint:SetTextColor(unpack(COLOR.muted))
  self.dirFlipHint:Hide()

  -- Full-width parchment hero pane for Vault tab
  local heroOuter = makeParchmentPane(f)
  heroOuter:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -64)
  heroOuter:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -10, 44)
  self.heroOuter = heroOuter

  -- Dual parchment panes for Deposit, Withdraw, Alts & Settings tabs
  local leftOuter = makeParchmentPane(f)
  leftOuter:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -64)
  leftOuter:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -(10 + RIGHT_PANE_W + 10), 44)
  leftOuter:Hide()
  self.leftOuter = leftOuter

  local rightOuter = makeParchmentPane(f)
  rightOuter:SetPoint("TOPLEFT", leftOuter, "TOPRIGHT", 10, 0)
  rightOuter:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -10, 44)
  rightOuter:Hide()
  self.rightOuter = rightOuter

  local function inner(p, pad, hidden)
    local c = CreateFrame("Frame", nil, p)
    c:SetPoint("TOPLEFT", pad, -pad)
    c:SetPoint("BOTTOMRIGHT", -pad, pad)
    if type(c.SetClipsChildren) == "function" then c:SetClipsChildren(true) end
    local nsLvl = (type(p.NineSlice) == "table" and type(p.NineSlice.GetFrameLevel) == "function")
      and p.NineSlice:GetFrameLevel() or (p:GetFrameLevel() or 1)
    c:SetFrameLevel(math.max(p:GetFrameLevel() or 1, nsLvl) + 2)
    if hidden then c:Hide() end
    return c
  end

  self.vaultHero = inner(heroOuter, 8, false)
  self.depLeft = inner(leftOuter, 7, true)
  self.depRight = inner(rightOuter, 7, true)
  self.withLeft = inner(leftOuter, 7, true)
  self.withRight = inner(rightOuter, 7, true)
  self.altsLeft = inner(leftOuter, 7, true)
  self.altsRight = inner(rightOuter, 7, true)
  self.settingsLeft = inner(leftOuter, 7, true)
  self.settingsRight = inner(rightOuter, 7, true)

  buildVaultHero(self.vaultHero, self.topBar)
  if ns.Anim and ns.Anim.CreateSweepFX then
    self.sweepFX = ns.Anim:CreateSweepFX(self.vaultHero)
  end
  if ns.Anim and ns.Anim.CreateSlotFXPool then
    self.slotFX = ns.Anim:CreateSlotFXPool((self.vaultUI and self.vaultUI.scrollChild) or self.vaultHero, 12)
  end
  buildDepositPanes(self.depLeft, self.depRight)
  buildWithdrawPanes(self.withLeft, self.withRight)
  buildAltsPanes(self.altsLeft, self.altsRight)
  if ns.Settings and ns.Settings.BuildView then
    self.settingsView = ns.Settings:BuildView(self.settingsLeft, self.settingsRight, f)
  end
  self:BuildItemMenu(f)
  if ns.Requests and ns.Requests.CreatePopupController then
    self.reqUI = ns.Requests:CreatePopupController({
      host = f,
      prefix = "pbk",
      color = COLOR,
      onChanged = function() Panel:RequestRefresh() end,
    })
    if self.reqUI and self.reqUI.frame and type(self.reqUI.frame.HookScript) == "function" then
      self.reqUI.frame:HookScript("OnShow", function()
        Panel._hoveredSlot = nil
        Panel:SetActionCursor(nil)
        Panel:UpdatePromptBar()
      end)
      self.reqUI.frame:HookScript("OnHide", function()
        Panel:UpdatePromptBar()
      end)
    end
  end

  -- Unified Bottom Stats + Status + Progress Tray
  local okTray, tray = pcall(CreateFrame, "Frame", nil, f, "BackdropTemplate")
  if not okTray or type(tray) ~= "table" then tray = CreateFrame("Frame", nil, f) end
  tray:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 10, 8)
  tray:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -10, 8)
  tray:SetHeight(30)
  if type(tray.SetBackdrop) == "function" then
    tray:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    tray:SetBackdropColor(unpack(COLOR.barBg))
    tray:SetBackdropBorderColor(unpack(COLOR.barBd))
    if ns.Compat and ns.Compat.RegisterThemedBackdrop then
      ns.Compat.RegisterThemedBackdrop(tray, "barBg", "barBd")
    end
  end
  self.tray = tray

  tray.blizzBtn = makeWoWButton(tray, 32, 22, "", function() Panel:SwitchToBlizzardUI() end)
  tray.blizzBtn:SetPoint("RIGHT", -5, 0)

  tray.bagsBtn = makeWoWButton(tray, 32, 22, "", function() Panel:HandleBagsClick() end)
  tray.bagsBtn:SetPoint("RIGHT", tray.blizzBtn, "LEFT", -4, 0)

  tray.reqBtn = makeWoWButton(tray, 46, 22, "", function(selfBtn)
    if Panel.reqUI then
      Panel:CloseItemMenu(true)
      Panel.reqUI:OpenManager(selfBtn)
      ns.Compat.PlaySound("click")
    end
  end)
  tray.reqBtn:SetPoint("RIGHT", tray.bagsBtn, "LEFT", -4, 0)
  tray.reqBtn:Hide()

  tray.resetBtn = makeWoWButton(tray, 96, 22, ns.L("btnReset"), function()
    if ns.Settings and ns.Settings.HandleResetClick then ns.Settings:HandleResetClick() end
  end)
  tray.resetBtn:SetPoint("RIGHT", tray.bagsBtn, "LEFT", -6, 0)
  tray.resetBtn:Hide()

  tray.statsLeft = setShadow(ns.Fonts:String(tray, "OVERLAY", "HighlightSmall"))
  tray.statsLeft:SetPoint("LEFT", 10, 0)
  tray.statsLeft:SetJustifyH("LEFT")
  tray.statsLeft:SetWordWrap(false)
  if type(tray.statsLeft.SetMaxLines) == "function" then tray.statsLeft:SetMaxLines(1) end

  tray.statsRight = setShadow(ns.Fonts:String(tray, "OVERLAY", "HighlightSmall"))
  tray.statsRight:SetPoint("RIGHT", tray.bagsBtn, "LEFT", -10, 0)
  tray.statsRight:SetJustifyH("RIGHT")
  tray.statsRight:SetWordWrap(false)
  if type(tray.statsRight.SetMaxLines) == "function" then tray.statsRight:SetMaxLines(1) end

  tray.status = setShadow(ns.Fonts:String(tray, "OVERLAY", "HighlightSmall"))
  tray.status:SetPoint("LEFT", tray.statsLeft, "RIGHT", 10, 0)
  tray.status:SetPoint("RIGHT", tray.statsRight, "LEFT", -10, 0)
  tray.status:SetJustifyH("CENTER")
  tray.status:SetWordWrap(false)
  if type(tray.status.SetMaxLines) == "function" then tray.status:SetMaxLines(1) end

  local bar = CreateFrame("StatusBar", nil, tray)
  bar:SetPoint("TOPLEFT", 4, -4)
  bar:SetPoint("BOTTOMRIGHT", -82, 4)
  bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
  bar:SetStatusBarColor(0.86, 0.66, 0.14, 0.96)
  bar:SetMinMaxValues(0, 1)
  bar:SetValue(0)
  bar.bg = bar:CreateTexture(nil, "BACKGROUND")
  bar.bg:SetAllPoints()
  bar.bg:SetColorTexture(unpack(COLOR.pillBg))
  if ns.Compat and ns.Compat.RegisterThemedCallback then
    ns.Compat.RegisterThemedCallback(function()
      if type(bar.bg.SetColorTexture) == "function" then
        bar.bg:SetColorTexture(unpack(COLOR.pillBg))
      end
    end)
  end
  bar.text = setShadow(ns.Fonts:String(bar, "OVERLAY", "HighlightSmall"))
  bar.text:SetPoint("CENTER", 0, 0)
  bar:Hide()
  tray.bar = bar

  tray.stopBtn = makeWoWButton(tray, 72, 22, ns.L("actStop"), function() ns.Engine:Stop(true) end)
  tray.stopBtn:SetPoint("RIGHT", -5, 0)
  tray.stopBtn:Hide()

  -- Baganator-style Left Side Icon Tabs (Vault | Transfer | Alts | Settings)
  self.tabVault = makeSideTab(f, "Interface\\Icons\\INV_Box_01", "tabVault", function() Panel:SelectTab("vault") end)
  self.tabTransfer = makeSideTab(f, "Interface\\Icons\\INV_Misc_Bag_10_Blue", function()
    return ns.L("tabDeposit") .. " / " .. ns.L("tabWithdraw")
  end, function() Panel:SelectTab("transfer") end)
  self.tabAlts = makeSideTab(f, "Interface\\Icons\\INV_Misc_GroupLooking", "tabAlts", function() Panel:SelectTab("alts") end)
  self.tabSettings = makeSideTab(f, "Interface\\Icons\\Trade_Engineering", "tabSettings", function() Panel:SelectTab("settings") end)

  self.lbGlyph = setShadow(ns.Fonts:String(f, "OVERLAY", "Normal"))
  self.lbGlyph:SetPoint("BOTTOM", self.tabVault, "TOP", 0, 4)

  self.rbGlyph = setShadow(ns.Fonts:String(f, "OVERLAY", "Normal"))
  self.rbGlyph:SetPoint("TOP", self.tabSettings, "BOTTOM", 0, -4)

  -- Floating Gamepad Prompt Bar (docked flush beneath the window!)
  local okPrompt, prompt = pcall(CreateFrame, "Frame", nil, f, "BackdropTemplate")
  if not okPrompt or type(prompt) ~= "table" then prompt = CreateFrame("Frame", nil, f) end
  prompt:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 0, -6)
  prompt:SetPoint("TOPRIGHT", f, "BOTTOMRIGHT", 0, -6)
  prompt:SetHeight(36)
  if type(prompt.SetBackdrop) == "function" then
    prompt:SetBackdrop({
      bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
      edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
      tile = true, tileSize = 16, edgeSize = 12,
      insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    prompt:SetBackdropColor(unpack(COLOR.barBg))
    prompt:SetBackdropBorderColor(unpack(COLOR.barBd))
    if ns.Compat and ns.Compat.RegisterThemedBackdrop then
      ns.Compat.RegisterThemedBackdrop(prompt, "barBg", "barBd")
    end
  end
  prompt.text = setShadow(ns.Fonts:String(prompt, "OVERLAY", "Highlight"))
  prompt.text:SetPoint("CENTER", 0, 0)
  self.promptBar = prompt

  -- Use Blizzard's UISpecialFrames for Escape closing instead of EnableKeyboard(true),
  -- so WASD movement, action keys, and closing the bank are never blocked in combat.
  if type(_G.UISpecialFrames) == "table" then
    local exists = false
    for _, name in ipairs(_G.UISpecialFrames) do
      if name == "PadBankPanel" then exists = true break end
    end
    if not exists then table.insert(_G.UISpecialFrames, "PadBankPanel") end
  end

  f:HookScript("OnMouseDown", function()
    if ns.Compat and ns.Compat.NotifyInputActivity then ns.Compat.NotifyInputActivity(false) end
    Panel:FocusSelf()
  end)

  local hasModernInput = (type(C_InputInterfaceStyle) == "table" and type(C_InputInterfaceStyle.GetCurrentStyle) == "function")
  local watchAcc = 0
  local fallbackAcc = 0
  local padCursorX, padCursorY = nil, nil
  f:SetScript("OnUpdate", function(_, elapsed)
    local dt = elapsed or 0
    watchAcc = watchAcc + dt
    fallbackAcc = fallbackAcc + dt
    if watchAcc < 0.25 then return end
    watchAcc = 0

    local padNow = ns.Compat.IsGamepadMode()
    if padNow and not hasModernInput then
      local gpCur = type(IsGamePadCursorControlEnabled) == "function" and IsGamePadCursorControlEnabled()
      local gpFree = type(IsGamePadFreelookEnabled) == "function" and IsGamePadFreelookEnabled()
      if not gpCur and not gpFree and type(GetCursorPosition) == "function" then
        local cx, cy = GetCursorPosition()
        if padCursorX and padCursorY and cx and cy
            and (math.abs(cx - padCursorX) > 8 or math.abs(cy - padCursorY) > 8) then
          padCursorX, padCursorY = nil, nil
          ns.Compat.NotifyInputActivity(false)
          padNow = ns.Compat.IsGamepadMode()
        else
          padCursorX, padCursorY = cx, cy
        end
      else
        padCursorX, padCursorY = nil, nil
      end
    else
      padCursorX, padCursorY = nil, nil
    end

    if Panel._lastPadMode ~= nil and Panel._lastPadMode ~= padNow then
      Panel._lastPadMode = padNow
      Panel:OnInputModeChanged()
      if type(ns.UpdateInputHints) == "function" then ns.UpdateInputHints() end
    else
      Panel._lastPadMode = padNow
    end

    if Panel.bagFocus and not ns.Compat.IsAnyBagOpen() then
      Panel:SetBagFocus(false)
    elseif ns.Gamepad and ns.Gamepad.SyncBridge then
      if ns.Gamepad._bridgeDirty or (padNow and fallbackAcc >= 1.0) then
        fallbackAcc = 0
        ns.Gamepad:SyncBridge()
      elseif fallbackAcc >= 1.0 then
        fallbackAcc = 0
      end
    end
  end)

  f.pbkOnSelectNode = function(node)
    Panel:EnsureVaultNodeVisible(node)
  end

  f:SetScript("OnShow", function()
    Panel.bagFocus = false
    f.pbkPadActive = true
    Panel:ApplySettings()
    Panel:Refresh()
    Panel:ApplyPosition()
    if type(_G.PadBagAPI) == "table" and type(_G.PadBagAPI.IsShown) == "function" and _G.PadBagAPI.IsShown() then
      if type(_G.PadBagAPI.SetPadActive) == "function" then pcall(_G.PadBagAPI.SetPadActive, false) end
      if type(_G.PadBagAPI.SyncDock) == "function" then pcall(_G.PadBagAPI.SyncDock) end
    end
    ns.Gamepad:SyncFramePad()
  end)
  f:SetScript("OnHide", function()
    Panel:StopSmoothScroll()
    if Panel.slotFX and Panel.slotFX.StopAll then Panel.slotFX:StopAll() end
    Panel._hoveredSlot = nil
    Panel:SetActionCursor(nil)
    f.pbkPadActive = false
    Panel.bagFocus = false
    if Panel.bagReturnCatcher and Panel.bagReturnCatcher:IsShown() then
      if not ns.Compat.InCombat() and type(Panel.bagReturnCatcher.EnableGamePadButton) == "function" then
        pcall(Panel.bagReturnCatcher.EnableGamePadButton, Panel.bagReturnCatcher, false)
      end
      Panel.bagReturnCatcher:Hide()
    end
    Panel:CloseItemMenu(true)
    if Panel.reqUI and Panel.reqUI:IsShown() then Panel.reqUI:Close(true) end
    if ns.Gamepad.selectedHost == f then ns.Gamepad:ClearSelection() end
    ns.Gamepad:SyncFramePad()
    if type(_G.PadBagAPI) == "table" and type(_G.PadBagAPI.IsShown) == "function" and _G.PadBagAPI.IsShown() then
      if type(_G.PadBagAPI.Focus) == "function" then pcall(_G.PadBagAPI.Focus) end
      if type(_G.PadBagAPI.SyncDock) == "function" then pcall(_G.PadBagAPI.SyncDock) end
    end
  end)

  ns.Gamepad:Attach(f, function(_, key) return Panel:OnPadButton(key) end)
  self:ApplySettings()
  return f
end

function Panel:OnEngineSlotTouch(bag, slot, kind)
  if not (self.frame and self.frame:IsShown() and self.activeTab == "vault" and self.slotFX and self.vaultUI and self.vaultUI.slots) then
    return
  end
  for _, s in ipairs(self.vaultUI.slots) do
    if s:IsShown() and s.pbkRec and s.pbkRec.bag == bag and s.pbkRec.slot == slot then
      if kind == "sort" or kind == "combine" then
        self.slotFX:Play(s, 1.0, 0.85, 0.30, kind)
      elseif kind == "withdraw" then
        self.slotFX:Play(s, 0.40, 0.92, 0.48, "combine")
      else
        self.slotFX:Play(s, 0.42, 0.82, 1.00, "combine")
      end
      return
    end
  end
end

function Panel:OnEngineFinish(kind, reason)
  if reason == "silent" or reason == "stopped" then return end
  if not (self.frame and self.frame:IsShown() and self.activeTab == "vault" and self.sweepFX) then return end
  if kind == "withdraw" then
    self.sweepFX:Play(0.42, 0.94, 0.52)
  elseif kind == "deposit" then
    self.sweepFX:Play(0.42, 0.82, 1.00)
  else
    self.sweepFX:Play(1.00, 0.86, 0.34)
  end
end

------------------------------------------------------------------------
-- Tabs, Paging & Gamepad Handler
------------------------------------------------------------------------

local TAB_ORDER = { "vault", "transfer", "alts", "settings" }

local function isNodeInAncestor(node, ancestor)
  if type(node) ~= "table" or type(ancestor) ~= "table" then return false end
  local cur = node
  while cur do
    if cur == ancestor then return true end
    cur = type(cur.GetParent) == "function" and cur:GetParent() or nil
  end
  return false
end

local function firstVisibleNodeIn(container, preferred)
  if not Panel.frame or not container or not container:IsVisible() then return nil end
  local nodes = ns.Gamepad:CollectNodes(Panel.frame)
  if preferred and preferred:IsVisible() and isNodeInAncestor(preferred, container) then
    for _, n in ipairs(nodes) do
      if n == preferred then return preferred end
    end
  end
  for _, n in ipairs(nodes) do
    if isNodeInAncestor(n, container) then return n end
  end
  return nil
end

function Panel:SelectInitialNode()
  if not (self.frame and self.frame:IsShown() and ns.Compat.IsGamepadMode() and not ns.Compat.ConsolePortActive()) then
    return
  end
  if self.frame.pbkPopup and self.frame.pbkPopup:IsShown() then
    local nodes = ns.Gamepad:CollectNodes(self.frame)
    if nodes[1] then ns.Gamepad:SelectNode(self.frame, nodes[1]) end
    return
  end
  if self.activeTab == "vault" and self.vaultUI and self.vaultUI.slots then
    local first = self.vaultUI.slots[1]
    if first and first.pbkPadFocus and first:IsShown() then
      ns.Gamepad:SelectNode(self.frame, first)
      return
    end
  elseif self.activeTab == "transfer" then
    local tUI = (self.transferDir == "withdraw") and self.withUI or self.depUI
    if tUI and tUI.slots then
      local first = tUI.slots[1]
      if first and first.pbkPadFocus and first:IsShown() then
        ns.Gamepad:SelectNode(self.frame, first)
        return
      end
    end
  elseif self.activeTab == "alts" and self.altsUI then
    if self.selectedAlt and self.altsUI.altView then
      local first = self.altsUI.altView.slots and self.altsUI.altView.slots[1]
      local target = (first and first:IsShown()) and first or self.altsUI.altView.backBtn
      if target and target:IsVisible() then
        ns.Gamepad:SelectNode(self.frame, target)
        return
      end
    elseif self.altsUI.listBox and self.altsUI.listBox.rows then
      local first = self.altsUI.listBox.rows[1]
      if first and first:IsShown() then
        ns.Gamepad:SelectNode(self.frame, first)
        return
      end
    end
  end
  local nodes = ns.Gamepad:CollectNodes(self.frame)
  if nodes[1] then ns.Gamepad:SelectNode(self.frame, nodes[1]) end
end

function Panel:ExitAltView()
  if not self.selectedAlt then return end
  self.selectedAlt = nil
  self.altUnifyChars = false
  ns.Compat.PlaySound("click")
  if ns.Gamepad and ns.Gamepad.ClearSelection then ns.Gamepad:ClearSelection() end
  self:LayoutPanes()
  self:Refresh()
  if ns.Anim and ns.Anim.PlayPaneReveal and self.altsUI and self.altsUI.listBox then
    ns.Anim:PlayPaneReveal(self.altsUI.listBox)
  end
  if self.frame and self.frame:IsShown() and ns.Compat.IsGamepadMode() and not ns.Compat.ConsolePortActive() then
    local rows = self.altsUI and self.altsUI.listBox and self.altsUI.listBox.rows
    local restored = nil
    if rows then
      if self._lastAltKey then
        for _, r in ipairs(rows) do
          local d = r:IsShown() and r.pbkAltData
          if d then
            local k = d.isUnified and "__unified__" or (d.isWarband and "__warband__" or d.name)
            if k == self._lastAltKey then restored = r break end
          end
        end
      end
      if not restored and self._lastAltRowIdx and rows[self._lastAltRowIdx] and rows[self._lastAltRowIdx]:IsShown() then
        restored = rows[self._lastAltRowIdx]
      end
    end
    if restored then
      ns.Gamepad:SelectNode(self.frame, restored)
      return
    end
  end
  self:SelectInitialNode()
end

function Panel:SetTransferDir(dir, keepFocus)
  dir = (dir == "withdraw") and "withdraw" or "deposit"
  self.transferDir = dir
  self._hoveredSlot = nil
  self:SetActionCursor(nil)
  if self.activeTab ~= "transfer" then
    self:SelectTab("transfer")
    return
  end
  self.depLeft:SetShown(dir == "deposit")
  self.depRight:SetShown(dir == "deposit")
  if self.withLeft then self.withLeft:SetShown(dir == "withdraw") end
  if self.withRight then self.withRight:SetShown(dir == "withdraw") end
  self:LayoutPanes()
  self:Refresh()
  if self.frame and self.frame:IsShown() and ns.Anim and ns.Anim.PlayPaneReveal then
    if dir == "withdraw" then
      ns.Anim:PlayPaneReveal(self.withLeft)
      ns.Anim:PlayPaneReveal(self.withRight)
    else
      ns.Anim:PlayPaneReveal(self.depLeft)
      ns.Anim:PlayPaneReveal(self.depRight)
    end
  end
  if not keepFocus and self.frame and ns.Compat.IsGamepadMode() and not ns.Compat.ConsolePortActive() then
    local sel = ns.Gamepad.selectedNode
    if not sel or not sel:IsVisible() then
      self:SelectInitialNode()
    end
  end
end

function Panel:SelectTab(tab, skipRefresh)
  if tab == "deposit" or tab == "withdraw" then
    self.transferDir = tab
    tab = "transfer"
  end
  if tab ~= "vault" and tab ~= "transfer" and tab ~= "alts" and tab ~= "settings" then tab = "vault" end
  self:StopSmoothScroll()
  self._hoveredSlot = nil
  self:SetActionCursor(nil)
  self:CloseItemMenu(true)
  if self.reqUI and self.reqUI:IsShown() then self.reqUI:Close(true) end
  self.activeTab = tab
  if ns.Settings and ns.Settings.DisarmReset then ns.Settings:DisarmReset() end
  local isHero = (tab == "vault")
  local isTransfer = (tab == "transfer")
  local dir = (self.transferDir == "withdraw") and "withdraw" or "deposit"
  if self.topBar then self.topBar:SetShown(isHero) end
  if self.transferTopBar then self.transferTopBar:SetShown(isTransfer) end
  if self.heroOuter then self.heroOuter:SetShown(isHero) end
  if self.leftOuter then self.leftOuter:SetShown(not isHero) end
  if self.rightOuter then self.rightOuter:SetShown(not isHero) end
  self.depLeft:SetShown(isTransfer and dir == "deposit")
  self.depRight:SetShown(isTransfer and dir == "deposit")
  if self.withLeft then self.withLeft:SetShown(isTransfer and dir == "withdraw") end
  if self.withRight then self.withRight:SetShown(isTransfer and dir == "withdraw") end
  self.altsLeft:SetShown(tab == "alts")
  self.altsRight:SetShown(tab == "alts")
  self.settingsLeft:SetShown(tab == "settings")
  self.settingsRight:SetShown(tab == "settings")
  if not skipRefresh then
    self:LayoutPanes()
    self:Refresh()
    if self.frame and self.frame:IsShown() and ns.Anim and ns.Anim.PlayPaneReveal then
      if tab == "vault" then
        ns.Anim:PlayPaneReveal(self.vaultHero)
      elseif tab == "transfer" then
        if dir == "withdraw" then
          ns.Anim:PlayPaneReveal(self.withLeft)
          ns.Anim:PlayPaneReveal(self.withRight)
        else
          ns.Anim:PlayPaneReveal(self.depLeft)
          ns.Anim:PlayPaneReveal(self.depRight)
        end
      elseif tab == "alts" then
        ns.Anim:PlayPaneReveal(self.altsLeft)
        ns.Anim:PlayPaneReveal(self.altsRight)
      elseif tab == "settings" then
        ns.Anim:PlayPaneReveal(self.settingsLeft)
        ns.Anim:PlayPaneReveal(self.settingsRight)
      end
    end
    if self.frame then
      ns.Gamepad:ClearSelection()
      self:SelectInitialNode()
    end
  end
end

function Panel:StepTab(delta)
  local idx = 1
  for i, t in ipairs(TAB_ORDER) do if t == self.activeTab then idx = i break end end
  idx = ((idx - 1 + delta) % #TAB_ORDER) + 1
  self:SelectTab(TAB_ORDER[idx])
end

function Panel:StepToolbar(delta)
  if self.activeTab ~= "vault" or not self.vaultUI then return end
  local ui = self.vaultUI
  local seq = {}
  for i, c in ipairs(CATEGORIES) do
    seq[#seq + 1] = { kind = "cat", catKey = c.key, node = ui.catBtns[i] }
  end
  seq[#seq + 1] = { kind = "act", node = ui.utilMatch }
  seq[#seq + 1] = { kind = "act", node = ui.utilReag }
  seq[#seq + 1] = { kind = "act", node = ui.utilWithdraw }
  if ui.utilReq and ui.utilReq:IsShown() then
    seq[#seq + 1] = { kind = "act", node = ui.utilReq }
  end
  seq[#seq + 1] = { kind = "act", node = ui.utilSort }
  seq[#seq + 1] = { kind = "act", node = ui.utilGroup }
  if ui.utilBuy and ui.utilBuy:IsShown() then
    seq[#seq + 1] = { kind = "act", node = ui.utilBuy }
  end
  if ui.utilWarband and ui.utilWarband:IsShown() then
    seq[#seq + 1] = { kind = "act", node = ui.utilWarband }
  end

  local cur = self.toolbarFocusIdx
  if not cur then
    local sel = ns.Gamepad.selectedNode
    for i, item in ipairs(seq) do
      if item.node == sel then cur = i break end
    end
  end
  if not cur then
    for i, c in ipairs(CATEGORIES) do
      if c.key == self.filterCat then cur = i break end
    end
    cur = cur or 1
  end

  local nextIdx = ((cur - 1 + delta) % #seq) + 1
  self.toolbarFocusIdx = nextIdx
  local target = seq[nextIdx]
  ns.Compat.PlaySound("click")
  if target.kind == "cat" then
    self.filterCat = target.catKey
    self:Refresh()
    if self.frame and ns.Compat.IsGamepadMode() and not ns.Compat.ConsolePortActive() then
      local first = ui.slots and ui.slots[1]
      if first and first.pbkPadFocus and first:IsShown() then
        ns.Gamepad:SelectNode(self.frame, first)
      elseif target.node and target.node:IsVisible() then
        ns.Gamepad:SelectNode(self.frame, target.node)
      end
    end
  elseif target.node and self.frame and target.node:IsVisible() then
    ns.Gamepad:SelectNode(self.frame, target.node)
  end
end

function Panel:ZoneJump()
  if not self.frame or not self.frame:IsShown() then return false end
  local sel = ns.Gamepad and ns.Gamepad.selectedNode
  local target = nil
  if self.activeTab == "vault" and self.vaultUI then
    local vui = self.vaultUI
    local inTop = sel and (isNodeInAncestor(sel, self.topBar) or (vui.tabBar and isNodeInAncestor(sel, vui.tabBar)))
    if inTop then
      target = firstVisibleNodeIn(vui.scrollFrame or self.vaultHero, self._lastVaultGridNode or (vui.slots and vui.slots[1]))
    else
      if sel and sel.pbkBankSlot then self._lastVaultGridNode = sel end
      if vui.tabBar and vui.tabBar:IsShown() then
        target = firstVisibleNodeIn(vui.tabBar, vui.tabAllBtn)
      end
      if not target and self.topBar and self.topBar:IsShown() then
        target = firstVisibleNodeIn(self.topBar, vui.catBtns and vui.catBtns[1])
      end
    end
  elseif self.activeTab == "transfer" then
    local isW = (self.transferDir == "withdraw")
    local leftPane = isW and self.withLeft or self.depLeft
    local rightPane = isW and self.withRight or self.depRight
    local tUI = isW and self.withUI or self.depUI
    if isNodeInAncestor(sel, rightPane) then
      self._lastTransferRightNode = sel
      target = firstVisibleNodeIn(leftPane, self._lastTransferLeftNode or (tUI and tUI.slots and tUI.slots[1]))
    else
      if isNodeInAncestor(sel, leftPane) then self._lastTransferLeftNode = sel end
      target = firstVisibleNodeIn(rightPane, self._lastTransferRightNode)
    end
  elseif self.activeTab == "alts" then
    if isNodeInAncestor(sel, self.altsRight) then
      self._lastAltsRightNode = sel
      target = firstVisibleNodeIn(self.altsLeft, self._lastAltsLeftNode)
    else
      if isNodeInAncestor(sel, self.altsLeft) then self._lastAltsLeftNode = sel end
      target = firstVisibleNodeIn(self.altsRight, self._lastAltsRightNode or (self.altsRight and self.altsRight.searchEdit))
    end
  end
  if target then
    ns.Gamepad:SelectNode(self.frame, target)
    ns.Compat.PlaySound("click")
    return true
  end
  return false
end

function Panel:PageStep(delta)
  if self.activeTab == "vault" then
    self:StepToolbar(delta)
  elseif self.activeTab == "transfer" then
    if (self.transferDir or "deposit") == "withdraw" then
      local total = #(ns.Engine.withdrawEntries or {})
      local maxP = math.max(1, math.ceil(total / DEP_SLOTS_PER_PAGE))
      local nextP = math.max(1, math.min(maxP, (self.withPageNum or 1) + delta))
      if nextP ~= self.withPageNum then
        self.withPageNum = nextP
        ns.Compat.PlaySound("click")
        self:Refresh()
      end
    else
      local total = #(ns.Engine.bagEntries or {})
      local maxP = math.max(1, math.ceil(total / DEP_SLOTS_PER_PAGE))
      local nextP = math.max(1, math.min(maxP, (self.depPageNum or 1) + delta))
      if nextP ~= self.depPageNum then
        self.depPageNum = nextP
        ns.Compat.PlaySound("click")
        self:Refresh()
      end
    end
  elseif self.activeTab == "alts" then
    if self.selectedAlt then
      local perPage = self.altSlotsPerPage or 48
      local nextP = math.max(1, (self.altViewPage or 1) + delta)
      if nextP ~= self.altViewPage then
        self.altViewPage = nextP
        ns.Compat.PlaySound("click")
        self:Refresh()
      end
    elseif isNodeInAncestor(ns.Gamepad and ns.Gamepad.selectedNode, self.altsRight) then
      local nextP = math.max(1, (self.altSearchPage or 1) + delta)
      if nextP ~= self.altSearchPage then
        self.altSearchPage = nextP
        ns.Compat.PlaySound("click")
        self:Refresh()
      end
    else
      local nextP = math.max(1, (self.altListPage or 1) + delta)
      if nextP ~= self.altListPage then
        self.altListPage = nextP
        ns.Compat.PlaySound("click")
        self:Refresh()
      end
    end
  end
end

function Panel:OnPadButton(key)
  if self.reqUI and self.reqUI:IsShown() then
    local handled = self.reqUI:HandlePadButton(key)
    if not handled then
      handled = ns.Gamepad:Navigate(self.frame, key)
    end
    self:UpdatePromptBar()
    return handled
  end
  if key == "PAD2" then
    if isItemMenuOpen(self) then
      self:CloseItemMenu()
      ns.Compat.PlaySound("click")
    elseif type(CursorHasItem) == "function" and CursorHasItem() then
      if type(ClearCursor) == "function" then pcall(ClearCursor) end
      ns.Compat.PlaySound("click")
      self:RequestRefresh()
    elseif ns.Engine:IsRunning() then
      ns.Engine:Stop(true)
    elseif self.activeTab == "vault" and ((self.searchText and self.searchText ~= "") or (self.filterCat and self.filterCat ~= "all") or self.filterTabIdx ~= nil) then
      local hadSearch = (self.searchText and self.searchText ~= "")
      self.searchText = ""
      self.filterCat = "all"
      self.filterTabIdx = nil
      self.toolbarFocusIdx = nil
      if hadSearch and self.vaultUI and self.vaultUI.searchEdit and type(self.vaultUI.searchEdit.SetText) == "function" then
        self.vaultUI.searchEdit:SetText("")
      else
        self:Refresh()
      end
      ns.Compat.PlaySound("click")
    elseif self.activeTab == "alts" and self.selectedAlt then
      self:ExitAltView()
    else
      self:CloseBank()
    end
    return true
  elseif key == "PADLTRIGGER" or key == "PADRTRIGGER" or key == "PADRSTICK" then
    local now = GetTime()
    if not _G.PadSuiteFrameSwitchAt or (now - _G.PadSuiteFrameSwitchAt) >= 0.12 then
      _G.PadSuiteFrameSwitchAt = now
      self:HandleBagsClick()
    end
    return true
  elseif key == "PADLSTICK" then
    return self:ZoneJump()
  elseif key == "PADLSHOULDER" then
    self:StepTab(-1)
    ns.Compat.PlaySound("click")
    return true
  elseif key == "PADRSHOULDER" then
    self:StepTab(1)
    ns.Compat.PlaySound("click")
    return true
  elseif key == "PADRSTICKLEFT" then
    self:PageStep(-1)
    return true
  elseif key == "PADRSTICKRIGHT" then
    self:PageStep(1)
    return true
  elseif key == "PADRSTICKUP" or key == "PADRSTICKDOWN" then
    if self.activeTab == "vault" and self.ScrollVaultBy then
      self:ScrollVaultBy(key == "PADRSTICKUP" and -64 or 64)
      return true
    elseif self.activeTab == "transfer" or self.activeTab == "alts" then
      self:PageStep(key == "PADRSTICKUP" and -1 or 1)
      return true
    end
  elseif key == "PAD3" then
    local sel = ns.Gamepad.selectedNode
    if self.activeTab == "vault" then
      if sel and sel.pbkBankSlot and sel.pbkRec and not sel.pbkRec.empty and not sel.pbkRec.offline then
        local ok, msg = ns.Engine:WithdrawSingle(sel.pbkRec.bag, sel.pbkRec.slot)
        if not ok and msg then ns.Engine.statusText = msg end
        self:RequestRefresh()
      elseif ns.bankOpen then
        ns.Engine:StartBatch("deposit_matching")
      end
      return true
    elseif self.activeTab == "transfer" then
      if (self.transferDir or "deposit") == "withdraw" then
        if sel and sel.pbkWithRec and not sel.pbkWithRec.offline then
          local ok, msg = ns.Engine:WithdrawSingle(sel.pbkWithRec.bag, sel.pbkWithRec.slot)
          if not ok and msg then ns.Engine.statusText = msg end
          self:RequestRefresh()
        elseif ns.bankOpen then
          ns.Engine:StartBatch("withdraw_reagents")
        end
      else
        if sel and sel.pbkBagRec then
          local ok, msg = ns.Engine:DepositSingle(sel.pbkBagRec.bag, sel.pbkBagRec.slot)
          if not ok and msg then ns.Engine.statusText = msg end
          self:RequestRefresh()
        elseif ns.bankOpen then
          ns.Engine:StartBatch("deposit_reagents")
        end
      end
      return true
    end
  elseif key == "PAD4" then
    local sel = ns.Gamepad.selectedNode
    if self.activeTab == "vault" and sel and sel.pbkBankSlot and sel.pbkRec and not sel.pbkRec.empty then
      self:OpenItemMenu(sel.pbkRec, sel)
      ns.Compat.PlaySound("click")
      return true
    elseif self.activeTab == "vault" and sel and sel.pbkClassicBagSlot and sel.pbkBagSlotMeta and sel.pbkBagSlotMeta.hasBag and ns.bankOpen then
      ns.Compat.InteractBankBagSlot(sel.pbkBagSlotMeta.invSlotID, true, true)
      ns.Compat.PlaySound("click")
      self:RequestRefresh()
      return true
    elseif self.activeTab == "transfer" then
      local onDirToggle = (sel == self.dirDepBtn or sel == self.dirWithBtn)
      if not onDirToggle and (self.transferDir or "deposit") == "deposit" and sel and sel.pbkBagRec and not sel.pbkBagRec.empty then
        bindRecToActionBar(sel.pbkBagRec)
        return true
      elseif not onDirToggle and self.transferDir == "withdraw" and sel and sel.pbkWithRec and not sel.pbkWithRec.empty and not sel.pbkWithRec.offline then
        bindRecToActionBar(sel.pbkWithRec)
        return true
      else
        self:SetTransferDir((self.transferDir == "withdraw") and "deposit" or "withdraw", onDirToggle)
        ns.Compat.PlaySound("click")
        return true
      end
    elseif self.activeTab == "vault" and ns.bankOpen then
      ns.Engine:StartSort()
      return true
    elseif self.activeTab == "alts" and sel and sel.pbkEntry and self.reqUI then
      self:CloseItemMenu()
      self.reqUI:OpenRealmItemMenu(sel.pbkEntry, sel)
      ns.Compat.PlaySound("click")
      return true
    end
  end
  return ns.Gamepad:Navigate(self.frame, key)
end

------------------------------------------------------------------------
-- Refresh & Chrome
------------------------------------------------------------------------

function Panel:UpdateClampInsets()
  local f = self.frame
  if not f or type(f.SetClampRectInsets) ~= "function" then return end
  local bottomPad = (self.promptBar and self.promptBar:IsShown()) and -44 or -6
  f:SetClampRectInsets(-44, 4, 4, bottomPad)
end

function Panel:ApplySettings()
  local f = self.frame
  if not f or not ns.db then return end
  local scale = math.max(0.75, math.min(1.35, (tonumber(ns.db.panelScale) or 100) / 100))
  f:SetScale(scale)
  if self.reqUI and self.reqUI.SyncScale then self.reqUI:SyncScale() end
  if ns.Compat and ns.Compat.ApplyTheme then ns.Compat.ApplyTheme() end
  if ns.bankOpen and not self.showingBlizzard then
    self:SuppressBlizzardBank(ns.db.enabled and ns.db.replaceBlizzard ~= false)
  end
  self.stableCfgSig = nil
  self:LayoutPanes()
  self:UpdateChrome()
  self:UpdatePromptBar()
  self:UpdateClampInsets()
end

local function paintSideTab(btn, active, baseY)
  if not btn then return end
  btn.pbkIsActive = (active == true)
  btn:ClearAllPoints()
  if active then
    btn:SetSize(42, 38)
    btn:SetPoint("TOPRIGHT", btn:GetParent(), "TOPLEFT", 2, baseY + 1)
    if type(btn.SetBackdropColor) == "function" then
      btn:SetBackdropColor(unpack(COLOR.hotBg))
      btn:SetBackdropBorderColor(unpack(COLOR.hotBd))
    end
    if btn.icon then
      btn.icon:SetSize(24, 24)
      btn.icon:SetAlpha(1.0)
    end
    if btn.accentBar then btn.accentBar:Show() end
  else
    btn:SetSize(36, 36)
    btn:SetPoint("TOPRIGHT", btn:GetParent(), "TOPLEFT", 2, baseY)
    if type(btn.SetBackdropColor) == "function" then
      btn:SetBackdropColor(unpack(COLOR.rowBg))
      btn:SetBackdropBorderColor(unpack(COLOR.rowBd))
    end
    if btn.icon then
      btn.icon:SetSize(22, 22)
      btn.icon:SetAlpha(0.78)
    end
    if btn.accentBar then btn.accentBar:Hide() end
  end
end

function Panel:OnInputModeChanged()
  if not self.frame then return end
  local isPad = ns.Compat.IsGamepadMode()
  if not isPad then
    if self.bagFocus then self:SetBagFocus(false) end
    if ns.Gamepad then
      ns.Gamepad:ClearSelection()
      ns.Gamepad:SyncFramePad()
    end
  else
    if GameTooltip and GameTooltip:IsShown() then GameTooltip:Hide() end
  end
  if self.frame:IsShown() then
    self:Refresh()
    if isPad and ns.Gamepad then
      ns.Gamepad:SyncFramePad()
      if not self.bagFocus and not ns.Compat.ConsolePortActive() then
        self:SelectInitialNode()
      end
    end
  end
end

function Panel:UpdateChrome()
  if not self.frame then return end
  local showPad = ns.Compat.ShouldShowGamepadHints()
  local dir = (self.transferDir == "withdraw") and "withdraw" or "deposit"
  local titleStr = self.activeTab == "transfer" and (dir == "withdraw" and ns.L("titleWithdraw") or ns.L("titleDeposit"))
    or (self.activeTab == "alts" and ns.L("titleAlts")
    or (self.activeTab == "settings" and ns.L("titleSettings") or ns.L("titleVault")))
  if type(self.frame.SetTitle) == "function" then self.frame:SetTitle(titleStr)
  elseif type(self.frame.TitleText) == "table" then self.frame.TitleText:SetText(titleStr) end
  ns.Fonts:ApplyTitle(self.frame)

  if self.focusGlow then self.focusGlow:SetShown(ns.Compat.IsGamepadMode() and not self.bagFocus) end
  if type(self.frame.CloseButton) == "table" then
    self.frame.CloseButton:SetShown(ns.Compat.InCombat() or (not ns.Compat.IsGamepadMode()))
  end

  paintSideTab(self.tabVault, self.activeTab == "vault", -84)
  paintSideTab(self.tabTransfer, self.activeTab == "transfer", -128)
  paintSideTab(self.tabAlts, self.activeTab == "alts", -172)
  paintSideTab(self.tabSettings, self.activeTab == "settings", -216)

  if self.dirDepBtn and self.dirWithBtn then
    local function paintDirBtn(b, active, lbl)
      b.label:SetText(lbl)
      b.pbkBaseBg = active and COLOR.hotBg or COLOR.rowBg
      b.pbkBaseBd = active and COLOR.hotBd or COLOR.rowBd
      b.label:SetTextColor(unpack(active and COLOR.gold or COLOR.cream))
      if type(b.SetBackdropColor) == "function" then
        b:SetBackdropColor(unpack(b.pbkBaseBg))
        b:SetBackdropBorderColor(unpack(b.pbkBaseBd))
      end
      if b.activeBar then b.activeBar:SetShown(active) end
      local tw = (type(b.label.GetStringWidth) == "function" and b.label:GetStringWidth()) or 76
      b:SetWidth(math.max(96, math.min(160, math.ceil(tw) + 26)))
    end
    paintDirBtn(self.dirDepBtn, dir == "deposit", ns.Compat.IconMarkup(ns.Compat.ACTION_ICONS.deposit, 14) .. " " .. ns.L("tabDeposit"))
    paintDirBtn(self.dirWithBtn, dir == "withdraw", ns.Compat.IconMarkup(ns.Compat.ACTION_ICONS.withdraw, 14) .. " " .. ns.L("tabWithdraw"))
    if self.dirFlipHint then
      if showPad then
        self.dirFlipHint:SetText(ns.Compat.KeyGlyph("PAD4", 15) .. "  " .. ns.Compat.KeyGlyph("PADLSTICK", 15))
        self.dirFlipHint:Show()
      else
        self.dirFlipHint:Hide()
      end
    end
  end

  if self.lbGlyph and self.rbGlyph then
    if showPad then
      self.lbGlyph:SetText(ns.Compat.KeyGlyph("PADLSHOULDER", 22))
      self.rbGlyph:SetText(ns.Compat.KeyGlyph("PADRSHOULDER", 22))
      self.lbGlyph:ClearAllPoints()
      self.lbGlyph:SetPoint("BOTTOM", self.tabVault, "TOP", 0, 4)
      self.rbGlyph:ClearAllPoints()
      self.rbGlyph:SetPoint("TOP", self.tabSettings, "BOTTOM", 0, -4)
      self.lbGlyph:Show()
      self.rbGlyph:Show()
    else
      self.lbGlyph:Hide()
      self.rbGlyph:Hide()
    end
  end
end

function Panel:UpdateTrayText()
  if not self.tray then return end
  local eng = ns.Engine
  local running = eng:IsRunning()
  local isSet = self.activeTab == "settings"

  self.tray.bar:SetShown(running)
  local resetArmed = ns.Settings and ns.Settings.IsResetArmed and ns.Settings:IsResetArmed() or false
  local hideStatsForReset = (not running) and isSet and resetArmed

  local totalReqs = (ns.Requests and ns.Requests.GetTotalCount and ns.Requests:GetTotalCount()) or 0
  local ful = (totalReqs > 0 and ns.Requests and ns.Requests.GetCurrentCharFulfillment) and ns.Requests:GetCurrentCharFulfillment() or nil
  local holdBag = (ful and ful.totalBagTypes) or 0
  local holdBank = (ful and ful.totalBankTypes) or 0
  local showReqBtn = (not running) and (not isSet) and (totalReqs > 0)

  self.tray.stopBtn:SetShown(running)
  if self.tray.statsLeft then self.tray.statsLeft:SetShown((not running) and (not hideStatsForReset)) end
  if self.tray.statsRight then self.tray.statsRight:SetShown((not running) and (not hideStatsForReset)) end
  self.tray.status:SetShown(not running)
  self.tray.blizzBtn:SetShown((not running) and ns.bankOpen == true)
  self.tray.bagsBtn:SetShown(not running)
  self.tray.resetBtn:SetShown((not running) and isSet)

  self.tray.bagsBtn:ClearAllPoints()
  if ns.bankOpen then
    self.tray.bagsBtn:SetPoint("RIGHT", self.tray.blizzBtn, "LEFT", -6, 0)
  else
    self.tray.bagsBtn:SetPoint("RIGHT", -5, 0)
  end
  if self.tray.reqBtn then
    self.tray.reqBtn:ClearAllPoints()
    self.tray.reqBtn:SetPoint("RIGHT", self.tray.bagsBtn, "LEFT", -4, 0)
    self.tray.reqBtn:SetShown(showReqBtn)
    if showReqBtn then
      local cHex = (holdBag > 0 or holdBank > 0) and "6ef282" or "5ce1ff"
      self.tray.reqBtn:SetText(ns.Compat.IconMarkup("Interface\\Icons\\INV_Letter_15", 13) .. " |cff" .. cHex .. tostring(totalReqs) .. "|r")
      local fScale = (ns.Fonts and tonumber(ns.Fonts.fontUserScale)) or 1
      local fs = type(self.tray.reqBtn.GetFontString) == "function" and self.tray.reqBtn:GetFontString() or nil
      if fs then
        if type(fs.SetMaxLines) == "function" then fs:SetMaxLines(1) end
        if type(fs.SetWordWrap) == "function" then fs:SetWordWrap(false) end
      end
      local tw = (fs and type(fs.GetStringWidth) == "function" and fs:GetStringWidth()) or 30
      local minW = math.ceil(46 * math.max(1, math.min(1.35, fScale)))
      self.tray.reqBtn:SetWidth(math.max(minW, math.ceil(tw) + 16))
      self.tray.reqBtn.pbkTipTitle = ns.L("reqMgrTitle")
      self.tray.reqBtn.pbkTip = (holdBag > 0 or holdBank > 0)
        and ns.L("reqTrayHoldTip", holdBag, holdBank)
        or ns.L("reqTrayManageTip", totalReqs)
    end
  end
  self.tray.resetBtn:ClearAllPoints()
  self.tray.resetBtn:SetPoint("RIGHT", self.tray.bagsBtn, "LEFT", -6, 0)

  local rightAnchor = isSet and self.tray.resetBtn or (showReqBtn and self.tray.reqBtn or self.tray.bagsBtn)
  if self.tray.statsRight then
    self.tray.statsRight:ClearAllPoints()
    self.tray.statsRight:SetPoint("RIGHT", rightAnchor, "LEFT", -10, 0)
  end
  self.tray.status:ClearAllPoints()
  if (not hideStatsForReset) and self.tray.statsLeft and self.tray.statsRight then
    self.tray.status:SetPoint("LEFT", self.tray.statsLeft, "RIGHT", 10, 0)
    self.tray.status:SetPoint("RIGHT", self.tray.statsRight, "LEFT", -10, 0)
  else
    self.tray.status:SetPoint("LEFT", 10, 0)
    self.tray.status:SetPoint("RIGHT", rightAnchor, "LEFT", -8, 0)
  end

  if running then
    self._wasEngRunning = true
    local pct = eng:GetProgress()
    if ns.Anim and ns.Anim.SetBarValue then
      ns.Anim:SetBarValue(self.tray.bar, pct)
    else
      self.tray.bar:SetValue(pct)
    end
    self.tray.bar.text:SetText(eng.statusText or "")
    self.tray.stopBtn:SetText(ns.L("actStop"))
    return
  elseif self._wasEngRunning then
    self._wasEngRunning = false
    if ns.Anim and ns.Anim.SetBarValue then
      ns.Anim:SetBarValue(self.tray.bar, 0, true)
    else
      self.tray.bar:SetValue(0)
    end
  end

  self.tray.resetBtn:SetText(resetArmed and ns.L("resetArmedBtn") or ns.L("btnReset"))
  self.tray.bagsBtn:SetText(ns.Compat.IconMarkup("Interface\\Icons\\INV_Misc_Bag_08", 15))
  self.tray.bagsBtn.pbkTip = ns.L("btnBags")
  self.tray.blizzBtn:SetText(ns.Compat.IconMarkup("Interface\\Icons\\INV_Misc_Gear_01", 15))
  self.tray.blizzBtn.pbkTip = ns.L("btnBlizzardUI")

  if isSet then
    if resetArmed then
      self.tray.status:SetText(ns.L("resetArmedMsg"))
      self.tray.status:SetTextColor(unpack(COLOR.red))
    else
      self.tray.status:SetText("")
    end
  elseif self.hoverTip then
    self.tray.status:SetText(self.hoverTip)
    self.tray.status:SetTextColor(0.92, 0.88, 0.78)
  elseif eng.statusText then
    self.tray.status:SetText(eng.statusText)
    self.tray.status:SetTextColor(0.75, 0.94, 0.76)
  elseif not ns.bankOpen then
    self.tray.status:SetText(ns.L("statusOfflineTip"))
    self.tray.status:SetTextColor(unpack(COLOR.amber))
  else
    if not ns.Compat.ShouldShowGamepadHints() then
      if self.activeTab == "transfer" then
        self.tray.status:SetText((self.transferDir == "withdraw") and ns.L("hintMouseWithdraw") or ns.L("hintMouseDeposit"))
      elseif self.activeTab == "alts" then
        self.tray.status:SetText(ns.L("hintMouseAltsReq"))
      else
        self.tray.status:SetText(ns.L("hintMouseVault"))
      end
    else
      self.tray.status:SetText("")
    end
    self.tray.status:SetTextColor(unpack(COLOR.muted))
  end
end

local function backButtonLabel(showPad)
  local prefix = showPad
    and (ns.Compat.KeyGlyph("PAD2", 14) .. " ")
    or (ns.Compat.IconMarkup("Interface\\Buttons\\UI-SpellbookIcon-PrevPage-Up", 14) .. " ")
  return prefix .. ns.L("btnBack")
end

function Panel:UpdateInputHints()
  if not self.frame then return end
  if self.vaultUI and self.vaultUI.inspector and (not self.inspectedItem or self.inspectedItem.empty) then
    self:UpdateInspector(self.inspectedItem)
  end
  if self.depUI and self.depUI.head then
    self.depUI.head.label:SetText(depositHeaderText())
  end
  if self.depRight and self.depRight.profBanner then
    updateProfBanner(self.hoveredProf)
  end
  if self.withUI and self.withUI.head then
    self.withUI.head.label:SetText(withdrawHeaderText())
  end
  if self.withRight and self.withRight.profBanner then
    updateWithProfBanner(self.hoveredWithProf)
  end
  if self.altsUI and self.altsUI.altView and self.altsUI.altView.backBtn then
    local av = self.altsUI.altView
    local showPad = ns.Compat.ShouldShowGamepadHints()
    av.backBtn:SetText(backButtonLabel(showPad))
    av.backBtn:SetWidth(showPad and 94 or 88)
  end
  if self.settingsView and self.settingsView.UpdateInputHints then
    self.settingsView:UpdateInputHints()
  end
  if self.activeTab == "vault" and self.vaultUI then
    local hasWarband = (ns.bankOpen and ns.Compat.HasWarbandBank()) or (not ns.bankOpen and type(ns.db and ns.db.warband) == "table")
    local buyInfo = ns.bankOpen and ns.Compat.GetNextBankPurchase(ns.Engine.vaultType) or nil
    local showBuy = (buyInfo ~= nil and buyInfo.canBuy == true)
    self:LayoutVaultToolbar(hasWarband, showBuy and (not self._showVaultTabBar), self._lastWithdrawN or 0, self._lastReqBankN or 0)
  end
  self:UpdateChrome()
  self:UpdateTrayText()
  self:UpdatePromptBar()
end

function Panel:UpdatePromptBar()
  if not self.promptBar then return end
  if not ns.Compat.ShouldShowGamepadHints() then
    self.promptBar:Hide()
    self:UpdateClampInsets()
    return
  end
  local padBagOpen = type(_G.PadBagAPI) == "table" and type(_G.PadBagAPI.IsShown) == "function" and _G.PadBagAPI.IsShown()
  -- When PadBag is open AND currently focused, hide PadBank's prompt bar so only the active window displays prompts!
  if self.bagFocus and padBagOpen then
    self.promptBar:Hide()
    self:UpdateClampInsets()
    return
  end
  self.promptBar:Show()
  self:UpdateClampInsets()
  local G = ns.Compat.KeyGlyph
  local trigPair = G("PADLTRIGGER", 20) .. "/" .. G("PADRTRIGGER", 20)
  if self.bagFocus then
    self.promptBar.text:SetText(ns.L("bagFocusBanner", G("PADLTRIGGER", 20), G("PADRTRIGGER", 20)))
  elseif self.reqUI and self.reqUI:IsShown() then
    if self.reqUI.mode == "manager" then
      if self.reqUI.mgrTab == "mine" then
        self.promptBar.text:SetText(ns.L("reqMgrHintPad", G("PAD1", 22), G("PAD4", 22), G("PAD2", 22)))
      else
        self.promptBar.text:SetText(ns.L("reqMgrHintOthersPad", G("PAD4", 22), G("PAD2", 22)))
      end
    elseif self.reqUI.mode == "qty" then
      self.promptBar.text:SetText(ns.L("reqHintQtyPad", G("PAD1", 22), G("PAD2", 22)))
    else
      self.promptBar.text:SetText(ns.L("hintMenu", G("PAD1", 22), G("PAD2", 22)))
    end
  elseif isItemMenuOpen(self) then
    self.promptBar.text:SetText(ns.L("hintMenu", G("PAD1", 22), G("PAD2", 22)))
  elseif self.activeTab == "vault" then
    self.promptBar.text:SetText(ns.L("hintVault", G("PAD1", 22), G("PAD3", 22), G("PAD4", 22), trigPair, G("PAD2", 22)))
  elseif self.activeTab == "transfer" then
    if (self.transferDir or "deposit") == "withdraw" then
      self.promptBar.text:SetText(ns.L("hintWithdraw", G("PAD1", 22), G("PAD3", 22), trigPair, G("PAD2", 22)))
    else
      self.promptBar.text:SetText(ns.L("hintDeposit", G("PAD1", 22), G("PAD3", 22), trigPair, G("PAD2", 22)))
    end
  elseif self.activeTab == "alts" then
    self.promptBar.text:SetText(ns.L("hintAltsReq", G("PAD1", 22), G("PAD4", 22), G("PADLSHOULDER", 22), G("PADRSHOULDER", 22), G("PAD2", 22)))
  else
    self.promptBar.text:SetText(ns.L("hintSettings", G("PAD1", 22), G("PADDLEFT", 18), G("PADDRIGHT", 18), G("PAD2", 22)))
  end
end

function Panel:RefreshCursorUI()
  if not (self.frame and self.frame:IsShown()) then return end
  if self.activeTab == "vault" and self.vaultUI then
    self:UpdateInspector(self.inspectedItem)
    if self.vaultUI.bagSlotBtns and ns.bankOpen and (not ns.Compat.IsTabsBankClient()) and (ns.Engine.vaultType ~= "warband") then
      local cursorBag = ns.Compat.CursorHasBagItem()
      for _, b in ipairs(self.vaultUI.bagSlotBtns) do
        local slot = b:IsShown() and b.pbkBagSlotMeta
        if slot and slot.purchased and not slot.hasBag then
          b.pbkBaseBd = cursorBag and COLOR.gold or COLOR.emptyBd
          if type(b.SetBackdropBorderColor) == "function" then
            b:SetBackdropBorderColor(unpack(b.pbkBaseBd))
          end
        end
      end
    end
  end
  self:UpdateTrayText()
end

function Panel:RequestRefresh()
  if not (self.frame and self.frame:IsShown()) then return end
  if self._refreshQueued then return end
  if type(C_Timer) == "table" and type(C_Timer.After) == "function" then
    self._refreshQueued = true
    C_Timer.After(0, function()
      Panel._refreshQueued = false
      if Panel.frame and Panel.frame:IsShown() then Panel:Refresh() end
    end)
  else
    self:Refresh()
  end
end

function Panel:Refresh()
  if not self.frame then return end
  self._refreshQueued = false
  local tab = self.activeTab or "vault"
  local showPad = ns.Compat.ShouldShowGamepadHints()

  local entries, stats
  local isWarband = (ns.Engine.vaultType == "warband")
  local hasWarband = (ns.bankOpen and ns.Compat.HasWarbandBank()) or (not ns.bankOpen and type(ns.db and ns.db.warband) == "table")
  if tab == "vault" or tab == "transfer" then
    local showEmpty = not ns.db or ns.db.showEmptySlots ~= false
    entries, stats = ns.Engine:ScanVault(ns.Engine.vaultType, self.filterTabIdx, self.filterCat, self.searchText, showEmpty)
    if self.filterTabIdx ~= nil then
      local validTab = false
      for _, t in ipairs((stats and stats.tabs) or {}) do
        if (t.index or 0) == self.filterTabIdx then validTab = true break end
      end
      if not validTab then
        self.filterTabIdx = nil
        entries, stats = ns.Engine:ScanVault(ns.Engine.vaultType, nil, self.filterCat, self.searchText, showEmpty)
      end
    end
    isWarband = (ns.Engine.vaultType == "warband")
  end

  -- Bottom summary stats (moved from top into the unified bottom footer!)
  local freeBags = (stats and stats.bagFreeSlots) or ns.Compat.CountFreeBagSlots()
  local playerGold = (type(GetMoney) == "function" and GetMoney()) or 0
  if self.tray and self.tray.statsRight then
    if isWarband then
      local wbMoney = ns.bankOpen and ns.Compat.GetWarbandMoney() or (ns.db and ns.db.warband and ns.db.warband.money or 0)
      self.tray.statsRight:SetText(ns.Compat.IconMarkup("Interface\\Icons\\INV_Misc_GroupLooking", 13) .. " " .. ns.Compat.FormatMoneyCompact(wbMoney))
    else
      self.tray.statsRight:SetText(string.format("%s %d   %s",
        ns.Compat.IconMarkup("Interface\\Icons\\INV_Misc_Bag_08", 13), freeBags, ns.Compat.FormatMoneyCompact(playerGold)))
    end
    self.tray.statsRight:SetTextColor(unpack(COLOR.cream))
  end

  if tab == "settings" then
    local banks = ns.GetRealmBanks()
    if self.tray and self.tray.statsLeft then
      self.tray.statsLeft:SetText(string.format("|cffffd200PadBank|r v%s   |cffc8bca6%s|r   %s |cff5ceb6b%d|r",
        ns.VERSION, ns.RealmKey(), ns.Compat.IconMarkup("Interface\\Icons\\INV_Box_01", 13), #banks))
    end
    if self.settingsView then self.settingsView:Refresh() end
    self:UpdateChrome()
    self:UpdateTrayText()
    self:UpdatePromptBar()
    return
  elseif tab == "alts" then
    local banks, totalGold = ns.GetRealmBanks()
    if self.tray and self.tray.statsLeft then
      self.tray.statsLeft:SetText(string.format("%s |cffe2be68%d|r    %s",
        ns.Compat.IconMarkup("Interface\\Icons\\INV_Box_01", 14), #banks, ns.Compat.FormatMoney(totalGold)))
    end
  else
    local modeDot = ns.bankOpen
      and "|TInterface\\FriendsFrame\\StatusIcon-Online:13:13:0:0|t"
      or "|TInterface\\FriendsFrame\\StatusIcon-Away:13:13:0:0|t"
    local vaultIco = isWarband and ns.Compat.IconMarkup("Interface\\Icons\\INV_Misc_GroupLooking", 13) or ns.Compat.IconMarkup("Interface\\Icons\\INV_Box_01", 13)
    local freeColor = stats.freeSlots == 0 and "ff5550" or (stats.freeSlots <= 8 and "ffad2e" or "5ceb6b")
    if self.tray and self.tray.statsLeft then
      self.tray.statsLeft:SetText(string.format("%s %s %d/%d (|cff%s%d|r)",
        modeDot, vaultIco, stats.usedSlots, stats.totalSlots, freeColor, stats.freeSlots))
    end
  end

  if tab == "vault" then
    local ui = self.vaultUI
    local displayEntries = entries
    local groups = nil
    if ns.db and ns.db.groupByCategory == true and self.filterCat == "all" and #entries > 0 then
      groups, displayEntries = buildCategoryGroups(entries)
    end
    local total = #displayEntries
    local displayCount = total > 0 and total or 56
    -- Count how many non-empty items the Quick Withdraw button on Vault toolbar will pull
    local qText = tostring(self.searchText or ""):match("^%s*(.-)%s*$") or ""
    local withdrawN = 0
    local withdrawLabel = ns.L("withTrade")
    if self.filterCat == "all" and qText == "" then
      if self.filterTabIdx then
        for _, r in ipairs(displayEntries) do
          if not r.empty and (r.classID == 7 or r.isCraftingReagent) then
            withdrawN = withdrawN + 1
          end
        end
      else
        withdrawN = (ns.Engine.bankCatCounts and ns.Engine.bankCatCounts.reagents) or 0
      end
    else
      for _, r in ipairs(displayEntries) do
        if not r.empty then withdrawN = withdrawN + 1 end
      end
      for _, c in ipairs(CATEGORIES) do
        if c.key == self.filterCat then withdrawLabel = ns.L(c.labelKey) break end
      end
      if qText ~= "" then withdrawLabel = qText end
    end
    self._lastWithdrawN = withdrawN
    local filterSig = string.format("%s:%s:%s:%s",
      tostring(ns.Engine.vaultType or "character"), tostring(self.filterTabIdx or ""),
      tostring(self.filterCat or "all"), qText)
    if self._lastVaultFilterSig ~= filterSig then
      self._lastVaultFilterSig = filterSig
      self:SetVaultScrollTarget(0, true)
    end
    local tabs = (stats and stats.tabs) or {}
    local isClassicLiveBank = ns.bankOpen and (not ns.Compat.IsTabsBankClient()) and (not isWarband)
    local buyInfo = ns.bankOpen and ns.Compat.GetNextBankPurchase(ns.Engine.vaultType) or nil
    local showBuy = (buyInfo ~= nil and buyInfo.canBuy == true)
    self._showVaultTabBar = isClassicLiveBank or (#tabs > 1) or showBuy
    if not self._showVaultTabBar then self.filterTabIdx = nil end
    self:LayoutPanes(displayCount, groups)
    local _, reqBankTypes, reqBankUnits = ns.Engine:GetNeededRequestedFromBank()
    self._lastReqBankN = reqBankTypes or 0
    local showToolbarBuy = showBuy and (not self._showVaultTabBar)
    self:LayoutVaultToolbar(hasWarband, showToolbarBuy, withdrawN, reqBankTypes)
    ui.searchBox.placeholder:SetText(ns.L("searchPlaceholder"))

    local catCounts = (stats and stats.catCounts) or {}
    for _, b in ipairs(ui.catBtns) do
      local active = (self.filterCat == b.pbkCatKey)
      local cnt = tonumber(catCounts[b.pbkCatKey]) or 0
      local disabled = (cnt == 0) and (not active)
      b.pbkDisabled = disabled
      if type(b.SetBackdropColor) == "function" then
        b:SetBackdropColor(unpack(active and COLOR.hotBg or COLOR.rowBg))
        b:SetBackdropBorderColor(unpack(active and COLOR.hotBd or COLOR.rowBd))
      end
      if b.icon then
        b.icon:SetDesaturated(disabled)
        b.icon:SetAlpha(disabled and 0.55 or (active and 1.0 or 0.82))
      end
      if b.activeBar then
        b.activeBar:SetShown(active)
      end
      b:SetAlpha(disabled and 0.42 or 1.0)
    end

    -- Compact Icon-First Utility Buttons (Match | Reag | WithdrawCat | Sort | Group | +Tab/+Slot | Warband; greyed out when unavailable)
    local icoMatch = ns.Compat.IconMarkup("Interface\\Icons\\INV_Box_02", 14)
    local icoReag = ns.Compat.IconMarkup("Interface\\Icons\\INV_Misc_Bag_10_Blue", 14)
    local icoWith = ns.Compat.IconMarkup("Interface\\Icons\\INV_Misc_Bag_08", 14)
    local icoSort = ns.Compat.IconMarkup("Interface\\Icons\\Spell_ChargePositive", 14)
    local icoGroup = ns.Compat.IconMarkup("Interface\\Icons\\INV_Misc_Note_06", 15)
    local icoBuy = ns.Compat.IconMarkup("Interface\\Icons\\INV_Misc_Coin_02", 14)
    local icoWb = ns.Compat.IconMarkup("Interface\\Icons\\INV_Misc_GroupLooking", 15)

    local function applyToolState(btn, disabled, bg, bd, textColor)
      btn.pbkDisabled = (disabled == true)
      btn.pbkBaseBg = disabled and COLOR.rowBg or (bg or COLOR.rowBg)
      btn.pbkBaseBd = disabled and COLOR.rowBd or (bd or COLOR.rowBd)
      if btn.label then
        btn.label:SetTextColor(unpack(disabled and { 0.52, 0.50, 0.46, 1 } or (textColor or COLOR.cream)))
      end
      if type(btn.SetBackdropColor) == "function" then
        btn:SetBackdropColor(unpack(btn.pbkBaseBg))
        btn:SetBackdropBorderColor(unpack(btn.pbkBaseBd))
      end
      btn:SetAlpha(disabled and 0.40 or 1.0)
    end

    local inCombat = ns.Compat.InCombat()
    local engBusy = ns.Engine:IsRunning()

    local matchN = stats.matchingInBags or 0
    local matchHot = ns.bankOpen and matchN > 0 and (not inCombat) and (not engBusy)
    ui.utilMatch.label:SetText(matchN > 0 and (icoMatch .. " " .. tostring(matchN)) or icoMatch)
    applyToolState(ui.utilMatch, not matchHot, COLOR.hotBg, COLOR.hotBd, COLOR.gold)
    ui.utilMatch.pbkTip = ns.L("actDepositMatchTip")

    local reagN = stats.reagentsInBags or 0
    local reagHot = ns.bankOpen and reagN > 0 and (not inCombat) and (not engBusy)
    ui.utilReag.label:SetText(reagN > 0 and (icoReag .. " " .. tostring(reagN)) or icoReag)
    applyToolState(ui.utilReag, not reagHot, COLOR.rowBg, COLOR.blue, COLOR.blue)
    ui.utilReag.pbkTip = ns.L("actDepositReagTip")

    local withHot = ns.bankOpen and withdrawN > 0 and (not inCombat) and (not engBusy)
    ui.utilWithdraw.label:SetText(withdrawN > 0 and (icoWith .. " " .. tostring(withdrawN)) or icoWith)
    applyToolState(ui.utilWithdraw, not withHot, { 0.10, 0.24, 0.13, 0.96 }, COLOR.green, COLOR.green)
    ui.utilWithdraw.pbkTip = ns.L("actWithdrawCat", withdrawLabel) .. " — " .. ns.L("actWithdrawCatTip", withdrawLabel)

    if ui.utilReq and (reqBankTypes or 0) > 0 then
      local icoReq = ns.Compat.IconMarkup("Interface\\Icons\\INV_Letter_15", 14)
      local reqHot = ns.bankOpen and (not inCombat) and (not engBusy)
      ui.utilReq.label:SetText(icoReq .. " " .. tostring(reqBankTypes))
      applyToolState(ui.utilReq, not reqHot, { 0.06, 0.20, 0.28, 0.96 }, { 0.36, 0.88, 1.0, 1.0 }, { 0.55, 0.94, 1.0, 1.0 })
      ui.utilReq.pbkTip = ns.L("reqWithdrawTip", reqBankTypes, reqBankUnits or 0)
    end

    local canSort = ns.bankOpen and (not inCombat) and (not engBusy) and ns.Engine:NeedsSort()
    ui.utilSort.label:SetText(icoSort)
    applyToolState(ui.utilSort, not canSort, COLOR.rowBg, COLOR.rowBd, COLOR.cream)
    ui.utilSort.pbkTip = ns.L("actSortBankTip")

    local groupedOn = (ns.db and ns.db.groupByCategory == true)
    local groupDisabled = (self.filterCat ~= "all") or ((stats.usedSlots or 0) == 0)
    ui.utilGroup.label:SetText(icoGroup)
    applyToolState(ui.utilGroup, groupDisabled, groupedOn and COLOR.hotBg or COLOR.rowBg, groupedOn and COLOR.hotBd or COLOR.rowBd, groupedOn and COLOR.gold or COLOR.cream)
    ui.utilGroup.pbkTip = ns.L("setGroupByCategory")

    if showToolbarBuy then
      local armed = ns.Engine:IsBuyArmed()
      local canAfford = (type(GetMoney) ~= "function") or (GetMoney() >= (tonumber(buyInfo.cost) or 0))
      ui.utilBuy.label:SetText(armed and "|cffffd200!|r" or icoBuy)
      applyToolState(ui.utilBuy, false,
        armed and { 0.34, 0.10, 0.09, 0.98 } or COLOR.rowBg,
        armed and COLOR.red or (canAfford and COLOR.gold or COLOR.rowBd),
        COLOR.gold)
      ui.utilBuy:SetAlpha((canAfford or armed) and 1.0 or 0.72)
      ui.utilBuy.pbkTip = ns.L("actBuyTip") .. " (" .. ns.Compat.FormatMoneyCompact(buyInfo.cost) .. ")"
    end

    if hasWarband then
      ui.utilWarband.label:SetText(icoWb)
      ui.utilWarband.pbkBaseBg = isWarband and { 0.10, 0.22, 0.34, 0.96 } or COLOR.rowBg
      ui.utilWarband.pbkBaseBd = isWarband and COLOR.blue or COLOR.rowBd
      if type(ui.utilWarband.SetBackdropColor) == "function" then
        ui.utilWarband:SetBackdropColor(unpack(ui.utilWarband.pbkBaseBg))
        ui.utilWarband:SetBackdropBorderColor(unpack(ui.utilWarband.pbkBaseBd))
      end
      ui.utilWarband.pbkTip = isWarband and ns.L("vaultChar") or ns.L("vaultWarband")
    end

    -- Populate ALL visible vault slots dynamically (zero pagination!)
    for i = 1, displayCount do
      local s = ui.slots[i]
      local rec = displayEntries[i]
      if rec then
        s.pbkRec = rec
        s.pbkDimmed = false
        s.pbkPadFocus = true
        if not rec.empty then
          s.icon:SetTexture(rec.icon)
          s.icon:SetDesaturated(rec.locked == true)
          s.icon:SetAlpha(rec.locked and 0.55 or 1.0)
          s.icon:Show()
          s.count:SetText(rec.count > 1 and tostring(rec.count) or "")
          s.ilvl:SetText((ns.db and ns.db.showItemLevel ~= false and rec.ilvl and rec.ilvl > 1) and tostring(rec.ilvl) or "")
          if type(s.SetBackdropColor) == "function" then
            s:SetBackdropColor(unpack(COLOR.slotBg))
            s:SetBackdropBorderColor(qualityBorder(rec.quality))
          end
        else
          s.icon:Hide()
          s.count:SetText("")
          s.ilvl:SetText("")
          if type(s.SetBackdropColor) == "function" then
            s:SetBackdropColor(unpack(COLOR.emptyBg))
            s:SetBackdropBorderColor(unpack(COLOR.emptyBd))
          end
        end
        s:SetAlpha(1.0)
      else
        s.pbkRec = nil
        s.pbkDimmed = true
        s.pbkPadFocus = false
        s.icon:Hide()
        s.count:SetText("")
        s.ilvl:SetText("")
        if type(s.SetBackdropColor) == "function" then
          local eb, ed = COLOR.emptyBg, COLOR.emptyBd
          s:SetBackdropColor(eb[1], eb[2], eb[3], (eb[4] or 0.55) * 0.35)
          s:SetBackdropBorderColor(ed[1], ed[2], ed[3], (ed[4] or 0.65) * 0.45)
        end
        s:SetAlpha(0.35)
      end
      s:Show()
      if rec and not rec.empty then
        self:UpdateSlotOverlays(s, rec, isWarband)
        if not isWarband and ns.Requests and ns.Requests.UpdateBadge then
          local bind = (not rec.offline and ns.Compat.GetBagItemBindState)
            and ns.Compat.GetBagItemBindState(rec.bag, rec.slot, rec.isBound, rec.bindType, rec.link) or nil
          local isSoulbound = (rec.offline and (rec.isBound == true)) or (bind == "soulbound")
          ns.Requests:UpdateBadge(s, rec.itemID, rec.name, "live", isSoulbound, rec.link)
        elseif ns.Requests and ns.Requests.UpdateBadge then
          ns.Requests:UpdateBadge(s, nil)
        end
        s._pbkHadOverlay = true
      elseif s._pbkHadOverlay then
        self:UpdateSlotOverlays(s, nil)
        s._pbkHadOverlay = false
        if ns.Requests and ns.Requests.UpdateBadge then ns.Requests:UpdateBadge(s, nil) end
      elseif ns.Requests and ns.Requests.UpdateBadge then
        ns.Requests:UpdateBadge(s, nil)
      end
    end

    -- Sticky Bank Tabs / Classic Bag Slots Strip + Dedicated Buy Slot/Tab Button
    local armed = showBuy and ns.Engine:IsBuyArmed() or false
    local canAffordBuy = (not showBuy) or (type(GetMoney) ~= "function") or (GetMoney() >= (tonumber(buyInfo.cost) or 0))
    if ui.tabBuyBtn then
      if self._showVaultTabBar and showBuy then
        local buyLbl
        if armed then
          buyLbl = "|cffffd200" .. ns.L("btnBuyConfirmShort") .. "|r " .. ns.Compat.FormatMoneyColored(buyInfo.cost, true)
        else
          local shortKey = (buyInfo.mode == "tab") and "btnBuyTabShort" or "btnBuySlotShort"
          buyLbl = icoBuy .. " " .. ns.L(shortKey) .. " " .. ns.Compat.FormatMoneyColored(buyInfo.cost, canAffordBuy)
        end
        ui.tabBuyBtn.label:SetText(buyLbl)
        ui.tabBuyBtn.label:SetTextColor(unpack(COLOR.cream))
        ui.tabBuyBtn.pbkDisabled = false
        ui.tabBuyBtn.pbkBaseBg = armed and { 0.34, 0.10, 0.09, 0.98 } or (canAffordBuy and COLOR.hotBg or COLOR.rowBg)
        ui.tabBuyBtn.pbkBaseBd = armed and COLOR.red or (canAffordBuy and COLOR.gold or COLOR.rowBd)
        if type(ui.tabBuyBtn.SetBackdropColor) == "function" then
          ui.tabBuyBtn:SetBackdropColor(unpack(ui.tabBuyBtn.pbkBaseBg))
          ui.tabBuyBtn:SetBackdropBorderColor(unpack(ui.tabBuyBtn.pbkBaseBd))
        end
        ui.tabBuyBtn:SetAlpha((canAffordBuy or armed) and 1.0 or 0.85)
        ui.tabBuyBtn.pbkTip = ns.L(buyInfo.mode == "tab" and "actBuyTab" or "actBuySlot")
          .. " (" .. ns.Compat.FormatMoneyCompact(buyInfo.cost) .. ") — " .. ns.L("actBuyTip")
        local bw = (type(ui.tabBuyBtn.label.GetStringWidth) == "function" and ui.tabBuyBtn.label:GetStringWidth()) or 78
        ui.tabBuyBtn:SetSize(math.max(76, math.min(156, math.ceil(bw) + 18)), 24)
        ui.tabBuyBtn:ClearAllPoints()
        ui.tabBuyBtn:SetPoint("RIGHT", ui.tabBar, "RIGHT", 0, 0)
        ui.tabBuyBtn:Show()
      else
        ui.tabBuyBtn:Hide()
      end
    end

    if ui.tabAllBtn then
      ui.tabAllBtn.label:SetText(ns.L("catAll"))
      local allActive = (self.filterTabIdx == nil)
      ui.tabAllBtn.pbkBaseBg = allActive and COLOR.hotBg or COLOR.rowBg
      ui.tabAllBtn.pbkBaseBd = allActive and COLOR.gold or COLOR.rowBd
      ui.tabAllBtn.label:SetTextColor(unpack(allActive and COLOR.gold or COLOR.cream))
      if type(ui.tabAllBtn.SetBackdropColor) == "function" then
        ui.tabAllBtn:SetBackdropColor(unpack(ui.tabAllBtn.pbkBaseBg))
        ui.tabAllBtn:SetBackdropBorderColor(unpack(ui.tabAllBtn.pbkBaseBd))
      end
      local aw = (type(ui.tabAllBtn.label.GetStringWidth) == "function" and ui.tabAllBtn.label:GetStringWidth()) or 24
      ui.tabAllBtn:SetSize(math.max(42, math.min(64, math.ceil(aw) + 16)), 24)
      ui.tabAllBtn:ClearAllPoints()
      ui.tabAllBtn:SetPoint("LEFT", ui.tabBar, "LEFT", 0, 0)
      ui.tabAllBtn:SetShown(self._showVaultTabBar)
    end

    local allW = posDim(ui.tabAllBtn and ui.tabAllBtn:GetWidth(), 46)
    local buyReserveW = (self._showVaultTabBar and showBuy and ui.tabBuyBtn and ui.tabBuyBtn:IsShown())
      and (posDim(ui.tabBuyBtn:GetWidth(), 96) + 8) or 0
    local tGap = 3
    local availTabW = math.max(180, (self.heroInnerW or 584) - allW - 4 - buyReserveW)
    local prevTab = ui.tabAllBtn

    local function paintTabPill(b, t, idx, width, gapLeft)
      b.pbkTabIdx = t.index or idx
      b.pbkTabMeta = t
      b.icon:SetTexture(ns.Compat.ResolveBankTabIcon(t.icon, idx, isWarband))
      b.free:SetText(tostring(t.free or 0))
      local active = (self.filterTabIdx == b.pbkTabIdx)
      b.pbkBaseBg = active and COLOR.hotBg or COLOR.rowBg
      b.pbkBaseBd = active and COLOR.gold or COLOR.rowBd
      b.free:SetTextColor(unpack(active and COLOR.gold or COLOR.cream))
      if type(b.SetBackdropColor) == "function" then
        b:SetBackdropColor(unpack(b.pbkBaseBg))
        b:SetBackdropBorderColor(unpack(b.pbkBaseBd))
      end
      b:ClearAllPoints()
      b:SetSize(width, 24)
      b:SetPoint("LEFT", prevTab, "RIGHT", gapLeft, 0)
      b:Show()
      prevTab = b
    end

    if self._showVaultTabBar and isClassicLiveBank then
      local bagSlots, bagMeta = ns.Compat.GetClassicBankBagSlots(tabs)
      local mainID = (type(Enum) == "table" and type(Enum.BagIndex) == "table" and Enum.BagIndex.Bank) or BANK_CONTAINER or -1
      local mainTab, reagTab = nil, nil
      for _, t in ipairs(tabs) do
        if t.bagID == mainID and not mainTab then mainTab = t
        elseif t.isReagent and not reagTab then reagTab = t end
      end
      if not mainTab and tabs[1] and not tabs[1].isReagent then mainTab = tabs[1] end

      local nSlots = math.min(#bagSlots, #(ui.bagSlotBtns or {}))
      local mainW = mainTab and 42 or 0
      local reagW = reagTab and 42 or 0
      local fixedGaps = (mainTab and 4 or 0) + (nSlots > 0 and tGap or 0) + (reagTab and tGap or 0) + math.max(0, nSlots - 1) * tGap
      local slotW = (nSlots > 0) and math.max(24, math.min(28, math.floor((availTabW - mainW - reagW - fixedGaps) / nSlots))) or 28
      if (mainW + reagW + fixedGaps + nSlots * slotW) > availTabW then
        if mainTab then mainW = 36 end
        if reagTab then reagW = 36 end
      end

      if mainTab and ui.tabBtns[1] then
        paintTabPill(ui.tabBtns[1], mainTab, mainTab.index or 1, mainW, 4)
      elseif ui.tabBtns[1] then
        ui.tabBtns[1].pbkTabIdx = nil
        ui.tabBtns[1]:Hide()
      end

      local cursorBag = ns.Compat.CursorHasBagItem()
      for i = 1, #(ui.bagSlotBtns or {}) do
        local b = ui.bagSlotBtns[i]
        local slot = (i <= nSlots) and bagSlots[i] or nil
        if slot then
          b.pbkBagSlotMeta = slot
          b.pbkPadFocus = true
          if slot.purchased and slot.hasBag then
            b.icon:SetSize(20, 20)
            b.icon:SetTexture(slot.icon)
            b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
            b.icon:SetVertexColor(1, 1, 1, 1)
            b.free:SetText(tostring(slot.free or 0))
            local active = (slot.tabIndex ~= nil and self.filterTabIdx == slot.tabIndex)
            b.pbkBaseBg = active and COLOR.hotBg or COLOR.rowBg
            b.pbkBaseBd = active and COLOR.gold or COLOR.rowBd
            b.free:SetTextColor(unpack(active and COLOR.gold or COLOR.cream))
          elseif slot.purchased then
            b.icon:SetSize(20, 20)
            b.icon:SetTexture(slot.icon)
            b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
            b.icon:SetVertexColor(0.85, 0.80, 0.70, 0.85)
            b.free:SetText("")
            b.pbkBaseBg = COLOR.emptyBg
            b.pbkBaseBd = cursorBag and COLOR.gold or COLOR.emptyBd
          else
            local isNextArmed = armed and (i == ((bagMeta and bagMeta.numPurchased or 0) + 1))
            b.icon:SetSize(18, 18)
            b.icon:SetTexture(ns.Compat.LOCK_ICON)
            b.icon:SetTexCoord(0, 1, 0, 1)
            b.icon:SetVertexColor(0.95, 0.85, 0.65, 0.88)
            b.free:SetText("")
            b.pbkBaseBg = isNextArmed and { 0.34, 0.10, 0.09, 0.98 } or { 0.14, 0.09, 0.08, 0.85 }
            b.pbkBaseBd = isNextArmed and COLOR.red or { 0.45, 0.24, 0.20, 0.90 }
          end
          if type(b.SetBackdropColor) == "function" then
            b:SetBackdropColor(unpack(b.pbkBaseBg))
            b:SetBackdropBorderColor(unpack(b.pbkBaseBd))
          end
          b:ClearAllPoints()
          b:SetSize(slotW, 26)
          b:SetPoint("LEFT", prevTab, "RIGHT", (i == 1 and not mainTab) and 4 or tGap, 0)
          b:Show()
          prevTab = b
        else
          b.pbkBagSlotMeta = nil
          b.pbkPadFocus = false
          b:Hide()
        end
      end

      if reagTab and ui.tabBtns[2] then
        paintTabPill(ui.tabBtns[2], reagTab, reagTab.index or 2, reagW, tGap)
      elseif ui.tabBtns[2] then
        ui.tabBtns[2].pbkTabIdx = nil
        ui.tabBtns[2]:Hide()
      end
      for i = 3, #ui.tabBtns do
        ui.tabBtns[i].pbkTabIdx = nil
        ui.tabBtns[i]:Hide()
      end
    else
      for i = 1, #(ui.bagSlotBtns or {}) do
        local b = ui.bagSlotBtns[i]
        b.pbkBagSlotMeta = nil
        b.pbkPadFocus = false
        b:Hide()
      end
      local tCount = self._showVaultTabBar and math.min(#tabs, #ui.tabBtns) or 0
      local tW = (tCount > 0) and math.max(36, math.min(58, math.floor((availTabW - tGap * math.max(0, tCount - 1)) / tCount))) or 48
      for i = 1, #ui.tabBtns do
        local b = ui.tabBtns[i]
        local t = tabs[i]
        if self._showVaultTabBar and t and i <= tCount then
          paintTabPill(b, t, i, tW, (i == 1) and 4 or tGap)
        else
          b.pbkTabIdx = nil
          b:Hide()
        end
      end
    end

    -- Full-width Inspector in footer
    ui.inspector:ClearAllPoints()
    ui.inspector:SetPoint("BOTTOMLEFT", ui.footer, "BOTTOMLEFT", 0, 0)
    ui.inspector:SetPoint("BOTTOMRIGHT", ui.footer, "BOTTOMRIGHT", 0, 0)

    if ns.Gamepad.selectedNode and ns.Gamepad.selectedNode.pbkBankSlot then
      self:UpdateInspector(ns.Gamepad.selectedNode.pbkRec)
    else
      self:UpdateInspector(self.inspectedItem)
    end
  elseif tab == "transfer" and (self.transferDir or "deposit") ~= "withdraw" then
    local ui = self.depUI
    ui.head.label:SetText(depositHeaderText())
    ui.searchBox.placeholder:SetText(ns.L("searchBagsPlaceholder"))

    local bags = ns.Engine:ScanPlayerBagsForDeposit(self.depSearchText)
    local total = #bags
    local maxP = math.max(1, math.ceil(total / DEP_SLOTS_PER_PAGE))
    if self.depPageNum > maxP then self.depPageNum = maxP end
    local sIdx = (self.depPageNum - 1) * DEP_SLOTS_PER_PAGE

    for i = 1, DEP_SLOTS_PER_PAGE do
      local s = ui.slots[i]
      local rec = bags[sIdx + i]
      if rec then
        s.pbkBagRec = rec
        s.pbkDimmed = not rec.allowedInVault
        s.pbkPadFocus = rec.allowedInVault
        s.icon:SetTexture(rec.icon)
        s.icon:SetDesaturated(not rec.allowedInVault or rec.locked == true)
        s.icon:SetAlpha(rec.allowedInVault and 1.0 or 0.45)
        s.icon:Show()
        s.count:SetText(rec.count > 1 and tostring(rec.count) or "")
        if type(s.SetBackdropBorderColor) == "function" then
          s:SetBackdropBorderColor(qualityBorder(rec.quality))
        end
        s:SetAlpha(rec.allowedInVault and 1.0 or 0.55)
        s:Show()
        self:UpdateSlotOverlays(s, rec, false)
        if ns.Requests and ns.Requests.UpdateBadge then
          local bind = ns.Compat.GetBagItemBindState and ns.Compat.GetBagItemBindState(rec.bag, rec.slot, rec.isBound, rec.bindType, rec.link) or nil
          local isSoulbound = (bind == "soulbound") or (bind == nil and rec.isBound == true and rec.bindType ~= 7 and rec.bindType ~= 8 and rec.bindType ~= 9)
          ns.Requests:UpdateBadge(s, rec.itemID, rec.name, "live", isSoulbound, rec.link)
        end
        s._pbkHadOverlay = true
      else
        s.pbkBagRec = nil
        s.pbkDimmed = true
        s.pbkPadFocus = false
        s:Hide()
        if ns.Requests and ns.Requests.UpdateBadge then ns.Requests:UpdateBadge(s, nil) end
        if s._pbkHadOverlay then
          self:UpdateSlotOverlays(s, nil)
          s._pbkHadOverlay = false
        end
      end
    end

    ui.pager.prevBtn:SetText(ns.L("btnPrev"))
    ui.pager.nextBtn:SetText(ns.L("btnNext"))
    ui.pager.prevBtn:SetEnabled(self.depPageNum > 1)
    ui.pager.nextBtn:SetEnabled(self.depPageNum < maxP)
    ui.pager.label:SetText(ns.L("pageLabel", self.depPageNum, maxP, total))

    local dr = self.depRight
    updateContainerTargetStrip(dr, false, stats)
    layoutContainerTargetStrip(dr, TRANSFER_RIGHT_W - 14)
    dr.catHead.label:SetText(ns.L("secQuickDeposit"))
    dr.profHead.label:SetText(ns.L("secDepByProf"))
    local bCats = ns.Engine.bagCatCounts or {}
    local depModeKeyMap = { deposit_trade = "trade", deposit_boe = "boe", deposit_consumable = "consumable", deposit_soulbound = "soulbound" }
    for _, b in ipairs(dr.catBtns) do
      local cnt = bCats[depModeKeyMap[b.pbkMode] or ""] or 0
      local ico = ns.Compat.IconMarkup(b.pbkIconPath, 16)
      b:SetText(cnt > 0 and (ico .. " " .. tostring(cnt)) or ico)
      b.pbkTip = ns.L(b.pbkLabelKey) .. (cnt > 0 and (" (" .. cnt .. ")") or "") .. " — " .. ns.L(b.pbkTipKey)
      local disabled = (b.pbkMode == "deposit_soulbound" and isWarband) or (not ns.bankOpen) or (cnt == 0)
      b:SetEnabled(not disabled)
      b:SetAlpha(disabled and 0.45 or 1.0)
    end

    updateProfTiles(dr.profTiles, ns.Engine.profCounts, false)
    updateProfBanner(self.hoveredProf)

    local showWbGold = isWarband and ns.bankOpen and ns.Compat.HasWarbandBank()
    dr.bottomHead.label:SetText(showWbGold and ns.L("secWarbandGold") or ns.L("secQuickRestack"))
    for _, b in ipairs(dr.wbGoldBtns) do
      b:SetShown(showWbGold)
      local armed = (ns.Engine.goldArmedDelta == b.pbkDelta and (ns.Engine.goldArmedUntil or 0) > GetTime())
      if armed then b:SetText("OK?") else
        local coinG = "|TInterface\\MoneyFrame\\UI-GoldIcon:12:12:0:0|t"
        b:SetText((b.pbkDelta > 0 and ("+" .. b.pbkDelta) or tostring(b.pbkDelta)) .. coinG)
      end
    end
    dr.restackBtn:SetShown(not showWbGold)
    dr.reagBtn:SetShown(not showWbGold)
    dr.restackBtn:SetText(ns.Compat.IconMarkup("Interface\\Icons\\INV_Box_02", 14) .. " " .. ns.L("btnMatchShort"))
    dr.restackBtn.pbkTip = ns.L("actDepositMatchTip")
    dr.reagBtn:SetText(ns.Compat.IconMarkup("Interface\\Icons\\INV_Misc_Bag_10_Blue", 14) .. " " .. ns.L("btnReagShort"))
    dr.reagBtn.pbkTip = ns.L("actDepositReagTip")
    local matchOk = (ns.bankOpen == true) and ((stats.matchingInBags or 0) > 0)
    local reagOk = (ns.bankOpen == true) and ((stats.reagentsInBags or 0) > 0)
    dr.restackBtn:SetEnabled(matchOk)
    dr.restackBtn:SetAlpha(matchOk and 1.0 or 0.45)
    dr.reagBtn:SetEnabled(reagOk)
    dr.reagBtn:SetAlpha(reagOk and 1.0 or 0.45)
  elseif tab == "transfer" and self.transferDir == "withdraw" then
    local ui = self.withUI
    ui.head.label:SetText(withdrawHeaderText())
    ui.searchBox.placeholder:SetText(ns.L("searchPlaceholder"))

    local bankList = ns.Engine:ScanBankForWithdraw(self.withSearchText)
    local total = #bankList
    local maxP = math.max(1, math.ceil(total / DEP_SLOTS_PER_PAGE))
    if self.withPageNum > maxP then self.withPageNum = maxP end
    local sIdx = (self.withPageNum - 1) * DEP_SLOTS_PER_PAGE

    for i = 1, DEP_SLOTS_PER_PAGE do
      local s = ui.slots[i]
      local rec = bankList[sIdx + i]
      if rec then
        s.pbkWithRec = rec
        s.pbkDimmed = (rec.offline == true)
        s.pbkPadFocus = not rec.offline
        s.icon:SetTexture(rec.icon)
        s.icon:SetDesaturated(rec.locked == true)
        s.icon:SetAlpha(rec.offline and 0.70 or 1.0)
        s.icon:Show()
        s.count:SetText(rec.count > 1 and tostring(rec.count) or "")
        if type(s.SetBackdropBorderColor) == "function" then
          s:SetBackdropBorderColor(qualityBorder(rec.quality))
        end
        s:SetAlpha(rec.offline and 0.75 or 1.0)
        s:Show()
        self:UpdateSlotOverlays(s, rec, isWarband)
        if not isWarband and ns.Requests and ns.Requests.UpdateBadge then
          local bind = (not rec.offline and ns.Compat.GetBagItemBindState)
            and ns.Compat.GetBagItemBindState(rec.bag, rec.slot, rec.isBound, rec.bindType, rec.link) or nil
          local isSoulbound = (rec.offline and (rec.isBound == true)) or (bind == "soulbound")
          ns.Requests:UpdateBadge(s, rec.itemID, rec.name, "live", isSoulbound, rec.link)
        elseif ns.Requests and ns.Requests.UpdateBadge then
          ns.Requests:UpdateBadge(s, nil)
        end
        s._pbkHadOverlay = true
      else
        s.pbkWithRec = nil
        s.pbkDimmed = true
        s.pbkPadFocus = false
        s:Hide()
        if ns.Requests and ns.Requests.UpdateBadge then ns.Requests:UpdateBadge(s, nil) end
        if s._pbkHadOverlay then
          self:UpdateSlotOverlays(s, nil)
          s._pbkHadOverlay = false
        end
      end
    end

    ui.pager.prevBtn:SetText(ns.L("btnPrev"))
    ui.pager.nextBtn:SetText(ns.L("btnNext"))
    ui.pager.prevBtn:SetEnabled(self.withPageNum > 1)
    ui.pager.nextBtn:SetEnabled(self.withPageNum < maxP)
    ui.pager.label:SetText(ns.L("pageLabel", self.withPageNum, maxP, total))

    local wr = self.withRight
    updateContainerTargetStrip(wr, true, stats)
    layoutContainerTargetStrip(wr, TRANSFER_RIGHT_W - 14)
    wr.catHead.label:SetText(ns.L("secQuickWithdraw"))
    wr.profHead.label:SetText(ns.L("secWithByProf"))
    local bankCats = ns.Engine.bankCatCounts or {}
    for _, b in ipairs(wr.catBtns) do
      local cnt = bankCats[b.pbkCntKey or ""] or 0
      local ico = ns.Compat.IconMarkup(b.pbkIconPath, 16)
      b:SetText(cnt > 0 and (ico .. " " .. tostring(cnt)) or ico)
      b.pbkTip = ns.L(b.pbkLabelKey) .. (cnt > 0 and (" (" .. cnt .. ")") or "") .. " — " .. ns.L(b.pbkTipKey)
      local canWith = (ns.bankOpen == true) and (cnt > 0)
      b:SetEnabled(canWith)
      b:SetAlpha(canWith and 1.0 or 0.45)
    end

    updateProfTiles(wr.profTiles, ns.Engine.bankProfCounts, true)
    updateWithProfBanner(self.hoveredWithProf)

    wr.bottomHead.label:SetText(ns.L("secQuickPull"))
    if wr.reqBtn then
      local _, reqBankTypes, reqBankUnits = ns.Engine:GetNeededRequestedFromBank()
      local showWithReq = (reqBankTypes or 0) > 0
      local wasShown = wr.reqBtn:IsShown()
      wr.reqBtn:SetShown(showWithReq)
      if showWithReq then
        local reqOk = (ns.bankOpen == true) and (not ns.Compat.InCombat())
        wr.reqBtn:SetText(ns.Compat.IconMarkup("Interface\\Icons\\INV_Letter_15", 14) .. " |cff5ce1ff" .. ns.L("reqWithdrawBtn", reqBankTypes) .. "|r")
        wr.reqBtn.pbkTip = ns.L("reqWithdrawTip", reqBankTypes, reqBankUnits or 0)
        wr.reqBtn:SetEnabled(reqOk)
        wr.reqBtn:SetAlpha(reqOk and 1.0 or 0.45)
      end
      if wasShown ~= showWithReq then self:LayoutPanes() end
    end
    local rCnt = bankCats.reagents or 0
    local bCnt = bankCats.soulbound or 0
    local rOk = (ns.bankOpen == true) and (rCnt > 0)
    local bOk = (ns.bankOpen == true) and (bCnt > 0)
    wr.reagBtn:SetText(ns.Compat.IconMarkup("Interface\\Icons\\INV_Misc_Bag_10_Blue", 14) .. " " .. ns.L("btnReagShort") .. (rCnt > 0 and (" (" .. rCnt .. ")") or ""))
    wr.reagBtn.pbkTip = ns.L("actWithdrawReagTip")
    wr.reagBtn:SetEnabled(rOk)
    wr.reagBtn:SetAlpha(rOk and 1.0 or 0.45)
    wr.boundBtn:SetText(ns.Compat.IconMarkup("Interface\\Icons\\INV_Chest_Plate06", 14) .. " " .. ns.L("withBound") .. (bCnt > 0 and (" (" .. bCnt .. ")") or ""))
    wr.boundBtn.pbkTip = ns.L("withBoundTip")
    wr.boundBtn:SetEnabled(bOk)
    wr.boundBtn:SetAlpha(bOk and 1.0 or 0.45)
  elseif tab == "alts" then
    local ui = self.altsUI
    local hasPadBag = type(_G.PadBagAPI) == "table" and type(_G.PadBagAPI.GetCachedItems) == "function"
    local hasPadMail = type(_G.PadMailAPI) == "table" and type(_G.PadMailAPI.GetCachedItems) == "function"
    local hasCompanions = hasPadBag or hasPadMail
    local viewingAlt = self.selectedAlt ~= nil
    ui.listBox:SetShown(not viewingAlt)
    ui.altView:SetShown(viewingAlt)

    -- Sync filter checkboxes & layout on both panes
    local av = ui.altView
    local isWbView = self.selectedAlt and self.selectedAlt.isWarband == true
    av.chkBags:SetLabel(ns.L("chkSearchBags"))
    av.chkBags:SetChecked(self.altIncBags == true)
    av.chkBags:SetShown(hasPadBag and not isWbView)
    av.chkMail:SetLabel(ns.L("chkSearchMail"))
    av.chkMail:SetChecked(self.altIncMail == true)
    av.chkMail:SetShown(hasPadMail and not isWbView)
    if av.legend then
      av.legend:UpdateLayout()
      av.legend:SetShown(not isWbView)
    end

    local rp = self.altsRight
    if rp.legendBar then
      rp.legendBar:UpdateLayout()
      rp.legendBar:Show()
    end
    rp.chkBanks:SetLabel(ns.L("chkSearchBanks"))
    rp.chkBanks:SetChecked(self.searchIncBanks == true)
    rp.chkBanks:SetShown(hasCompanions)
    rp.chkBags:SetLabel(ns.L("chkSearchBags"))
    rp.chkBags:SetChecked(self.searchIncBags == true)
    rp.chkBags:SetShown(hasPadBag)
    rp.chkMail:SetLabel(ns.L("chkSearchMail"))
    rp.chkMail:SetChecked(self.searchIncMail == true)
    rp.chkMail:SetShown(hasPadMail)
    rp.chkUnify:SetLabel(ns.L("chkUnifyChars"))
    rp.chkUnify:SetChecked(self.searchUnifyChars == true)
    rp.chkUnify:Show()

    if viewingAlt then
      self:LayoutPanes()
    else
      layoutFilterChecks(rp.filterBar, rp.filterChecks, ALTS_RIGHT_W - 14)
    end

    if ui.altViewSearchBox and ui.altViewSearchBox.placeholder then
      ui.altViewSearchBox.placeholder:SetText(ns.L("searchPlaceholder"))
    end
    if not viewingAlt then
      ui.listBox.head.label:SetText(ns.L("secCachedBanks"))
      local banks, totalGold = ns.GetRealmBanks()
      local display = {}
      if #banks > 0 or type(ns.db and ns.db.warband) == "table" or hasCompanions then
        display[#display + 1] = {
          name = ns.L("lblAllCharsUnified"),
          isUnified = true,
          money = totalGold or 0,
          sub = ns.L("lblAllCharsSub"),
          icon = "Interface\\Icons\\INV_Misc_GroupLooking",
          charCount = #banks,
        }
      end
      if type(ns.db and ns.db.warband) == "table" then
        display[#display + 1] = {
          name = ns.L("vaultWarband"),
          class = nil,
          isWarband = true,
          icon = "Interface\\Icons\\INV_Misc_GroupLooking",
          money = tonumber(ns.db.warband.money) or 0,
          used = tonumber(ns.db.warband.used) or 0,
          total = tonumber(ns.db.warband.total) or 0,
          free = tonumber(ns.db.warband.free) or 0,
          items = ns.db.warband.items or {},
        }
      end
      for _, b in ipairs(banks) do display[#display + 1] = b end

      local maxLP = math.max(1, math.ceil(#display / ALTS_PER_PAGE))
      self.altListPage = math.max(1, math.min(maxLP, self.altListPage or 1))
      local lStart = (self.altListPage - 1) * ALTS_PER_PAGE
      for i = 1, ALTS_PER_PAGE do
        local r = ui.listBox.rows[i]
        local b = display[lStart + i]
        if b then
          r.pbkAltData = b
          r.slot.icon:SetTexture(b.icon or "Interface\\Icons\\INV_Box_01")
          if b.isUnified then
            r.title:SetText("|cffffd200" .. b.name .. "|r")
            r.sub:SetText(b.sub or "")
            r.topRight:SetText(ns.Compat.FormatMoneyCompact(b.money))
            r.topRight:SetTextColor(unpack(COLOR.gold))
            r.botRight:SetText(ns.L("lblCharsCount", b.charCount or 0))
            r.botRight:SetTextColor(unpack(COLOR.green))
          else
            local hex = b.isWarband and "66ccff" or ns.Compat.ClassColorHex(b.class)
            local myReqHere = (not b.isSelf and not b.isWarband and ns.Requests and ns.Requests.CountMyRequestedOnChar)
              and ns.Requests:CountMyRequestedOnChar(b.name) or 0
            local reqPrefix = myReqHere > 0 and ("|cff5ce1ff" .. ns.Compat.IconMarkup("Interface\\Icons\\INV_Letter_15", 11) .. " " .. ns.L("reqAltRowTag", myReqHere) .. "|r  ") or ""
            r.title:SetText(reqPrefix .. "|cff" .. hex .. b.name .. "|r" .. (b.isSelf and (" |cff5ceb6b(" .. ns.L("lblCurrent") .. ")|r") or ""))
            r.sub:SetText(string.format("%s: %d / %d (%d %s)", ns.L("tabVault"), b.used, b.total, b.free, ns.L("lblFree")))
            r.topRight:SetText(ns.Compat.FormatMoneyCompact(b.money))
            r.topRight:SetTextColor(unpack(COLOR.gold))
            r.botRight:SetText(ns.L("lblItemsCount", #(b.items or {})))
            r.botRight:SetTextColor(unpack(COLOR.muted))
          end
          r:Show()
        else
          r.pbkAltData = nil
          r:Hide()
        end
      end
      local lp = ui.listBox.pager
      if lp then
        lp:SetShown(maxLP > 1)
        lp.prevBtn:SetText(ns.L("btnPrev"))
        lp.nextBtn:SetText(ns.L("btnNext"))
        lp.prevBtn:SetEnabled(self.altListPage > 1)
        lp.nextBtn:SetEnabled(self.altListPage < maxLP)
        lp.label:SetText(string.format("%d / %d", self.altListPage, maxLP))
      end
      ui.listBox.emptyText:SetText(ns.L("altsEmpty"))
      ui.listBox.emptyText:SetShown(#display == 0)
    else
      local b = self.selectedAlt
      av.backBtn:SetText(backButtonLabel(showPad))
      av.backBtn:SetWidth(showPad and 94 or 88)
      local list
      local showBagBadge = (not isWbView) and ((hasPadBag and self.altIncBags) or self.altUnifyChars)
      if self.altUnifyChars or b.isUnified then
        list = ns.Compat.CollectRealmItems({
          query = self.altViewSearch,
          unifyChars = true,
          includeBanks = true,
          includeBags = hasPadBag and self.altIncBags,
          includeMail = hasPadMail and self.altIncMail,
          localSource = "bank",
          localGetter = ns.GetCachedBankItems,
        })
        av.title:SetText(string.format("|cffffd200%s|r · %s", ns.L("lblAllCharsUnified"), ns.L("lblItemsCount", #list)))
      elseif b.isWarband then
        local q = ns.Compat.LowerUTF8(tostring(self.altViewSearch or ""):match("^%s*(.-)%s*$") or "")
        list = {}
        for _, it in ipairs(b.items or {}) do
          if q == "" or (it.name and ns.Compat.LowerUTF8(it.name):find(q, 1, true)) then
            list[#list + 1] = {
              owner = b.name, isWarband = true, source = "bank", sources = { bank = tonumber(it.count) or 1 },
              id = it.id, name = it.name, icon = it.icon, link = it.link, quality = it.quality or 1, count = tonumber(it.count) or 1,
            }
          end
        end
        av.title:SetText(string.format("|cff66ccff%s|r · %d/%d  %s", b.name, b.used or 0, b.total or 0, ns.Compat.FormatMoneyCompact(b.money or 0)))
      else
        list = ns.Compat.CollectRealmItems({
          query = self.altViewSearch,
          charName = b.name,
          unifyChars = false,
          includeBanks = true,
          includeBags = hasPadBag and self.altIncBags,
          includeMail = hasPadMail and self.altIncMail,
          localSource = "bank",
          localGetter = ns.GetCachedBankItems,
        })
        local hex = ns.Compat.ClassColorHex(b.class)
        local realm = ns.RealmKey()
        local fullName = (realm and realm ~= "" and not tostring(b.name):find("-", 1, true)) and (b.name .. "-" .. realm) or b.name
        av.title:SetText(string.format("|cff%s%s|r · %d/%d  %s", hex, fullName, b.used or 0, b.total or 0, ns.Compat.FormatMoneyCompact(b.money or 0)))
      end

      local perPage = self.altSlotsPerPage or 48
      local maxP = math.max(1, math.ceil(#list / perPage))
      if self.altViewPage > maxP then self.altViewPage = maxP end
      local sIdx = (self.altViewPage - 1) * perPage
      for i = 1, #av.slots do
        local s = av.slots[i]
        local it = (i <= perPage) and list[sIdx + i] or nil
        if it then
          s.pbkLink = it.link
          s.pbkEntry = it
          s.icon:SetTexture(it.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
          s.icon:Show()
          s.count:SetText((tonumber(it.count) or 1) > 1 and tostring(it.count) or "")
          if type(s.SetBackdropBorderColor) == "function" then
            s:SetBackdropBorderColor(qualityBorder(it.quality))
          end
          ns.Compat.ApplySourceBadges(s, it, showBagBadge)
          if ns.Requests and ns.Requests.UpdateBadge then
            ns.Requests:UpdateBadge(s, it.id, it.name, "realm", false, it.link)
          end
          s:Show()
        else
          s.pbkLink = nil
          s.pbkEntry = nil
          ns.Compat.ApplySourceBadges(s, nil)
          if ns.Requests and ns.Requests.UpdateBadge then
            ns.Requests:UpdateBadge(s, nil)
          end
          s:Hide()
        end
      end
      av.pager.prevBtn:SetText(ns.L("btnPrev"))
      av.pager.nextBtn:SetText(ns.L("btnNext"))
      av.pager.prevBtn:SetEnabled(self.altViewPage > 1)
      av.pager.nextBtn:SetEnabled(self.altViewPage < maxP)
      av.pager.label:SetText(ns.L("pageLabel", self.altViewPage, maxP, #list))
    end

    -- Right Pane: Cross-Alt & Cross-Source Global Search
    rp.head.label:SetText(hasCompanions and ns.L("secGlobalSearchAll") or ns.L("secGlobalSearch"))
    rp.searchBox.placeholder:SetText(ns.L("globalSearchPh"))
    local hasQuery = (tostring(self.altGlobalSearch or ""):match("^%s*(.-)%s*$") or "") ~= ""
    local res = {}
    if hasQuery then
      res = ns.Compat.CollectRealmItems({
        query = self.altGlobalSearch,
        unifyChars = self.searchUnifyChars == true,
        includeBanks = (not hasCompanions) or (self.searchIncBanks == true),
        includeBags = hasPadBag and (self.searchIncBags == true),
        includeMail = hasPadMail and (self.searchIncMail == true),
        localSource = "bank",
        localGetter = ns.GetCachedBankItems,
      })
    end
    local maxSP = math.max(1, math.ceil(#res / SEARCH_RESULTS_PER_PAGE))
    if self.altSearchPage > maxSP then self.altSearchPage = maxSP end
    local rStart = (self.altSearchPage - 1) * SEARCH_RESULTS_PER_PAGE

    for i = 1, SEARCH_RESULTS_PER_PAGE do
      local r = rp.rows[i]
      local it = res[rStart + i]
      if it then
        local qr, qg, qb = ns.Compat.GetItemQualityColor(it.quality)
        r.pbkLink = it.link
        r.pbkEntry = it
        r.slot.icon:SetTexture(it.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
        ns.Compat.ApplySourceBadges(r.slot, it, true)
        if ns.Requests and ns.Requests.UpdateBadge then
          ns.Requests:UpdateBadge(r.slot, it.id, it.name, "mini", false, it.link)
        end
        r.title:SetText(it.name or "")
        r.title:SetTextColor(qr or 1, qg or 1, qb or 1)
        r.sub:SetText(formatRealmResultSub(it))
        r.topRight:SetText("x" .. tostring(it.count))
        r.topRight:SetTextColor(unpack(COLOR.gold))
        local rSum = ns.Requests and ns.Requests.GetItemSummary and ns.Requests:GetItemSummary(it.id, it.name, it.link) or nil
        if rSum and rSum.totalQty > 0 then
          local cHex = (rSum.myQty > 0) and "5ce1ff" or "6ef282"
          r.botRight:SetText("|cff" .. cHex .. ns.L("reqShortTag", rSum.myQty > 0 and rSum.myQty or rSum.othersQty) .. "|r")
        else
          r.botRight:SetText("")
        end
        r:Show()
      else
        r.pbkLink = nil
        r.pbkEntry = nil
        ns.Compat.ApplySourceBadges(r.slot, nil)
        if ns.Requests and ns.Requests.UpdateBadge then
          ns.Requests:UpdateBadge(r.slot, nil)
        end
        r:Hide()
      end
    end

    if not hasQuery then
      rp.hintText:SetText(hasCompanions and ns.L("globalSearchAllHint") or ns.L("globalSearchHint"))
      rp.hintText:Show()
    elseif #res == 0 then
      rp.hintText:SetText(ns.L("globalSearchNone"))
      rp.hintText:Show()
    else
      rp.hintText:Hide()
    end
    rp.pager:SetShown(maxSP > 1)
    rp.pager.prevBtn:SetEnabled(self.altSearchPage > 1)
    rp.pager.nextBtn:SetEnabled(self.altSearchPage < maxSP)
    rp.pager.label:SetText(string.format("%d / %d", self.altSearchPage, maxSP))
  end

  self:UpdateChrome()
  self:UpdateTrayText()
  self:UpdatePromptBar()
  if ns.Gamepad and ns.Gamepad.SyncSelection then
    local hadSel = ns.Gamepad.selectedNode ~= nil and ns.Gamepad.selectedHost == self.frame
    local ok = ns.Gamepad:SyncSelection()
    if hadSel and not ok and ns.Compat.IsGamepadMode() and not ns.Compat.ConsolePortActive() and self.frame.pbkPadActive ~= false and not self.bagFocus then
      self:SelectInitialNode()
    end
  end
end

function Panel:RegisterItemOverlay(id, callback)
  if type(id) ~= "string" or id == "" or type(callback) ~= "function" then return false end
  self.itemOverlays = self.itemOverlays or {}
  self.itemOverlays[id] = callback
  if self.frame and self.frame:IsShown() then
    self:RefreshItemOverlays()
  end
  return true
end

function Panel:UnregisterItemOverlay(id)
  if type(id) ~= "string" or not self.itemOverlays then return end
  local cb = self.itemOverlays[id]
  self.itemOverlays[id] = nil
  if type(cb) == "function" then
    local noMore = next(self.itemOverlays) == nil
    local function clearPool(pool)
      if type(pool) ~= "table" then return end
      for _, s in ipairs(pool) do
        pcall(cb, s, nil)
        if noMore then s._pbkHadOverlay = false end
      end
    end
    clearPool(self.vaultUI and self.vaultUI.slots)
    clearPool(self.depUI and self.depUI.slots)
    clearPool(self.withUI and self.withUI.slots)
  end
end

function Panel:UpdateSlotOverlays(slotBtn, rec, isWarband)
  if not self.itemOverlays or next(self.itemOverlays) == nil or not slotBtn then return end
  local data = nil
  if rec and not rec.empty then
    data = {
      bag = rec.bag,
      slot = rec.slot,
      itemID = rec.itemID,
      itemLink = rec.link,
      count = rec.count,
      quality = rec.quality,
      offline = rec.offline == true,
      isWarband = isWarband == true,
      host = slotBtn.pbkOverlayHost or slotBtn,
    }
  end
  for _, cb in pairs(self.itemOverlays) do
    if type(cb) == "function" then
      pcall(cb, slotBtn, data)
    end
  end
end

function Panel:RefreshItemOverlays()
  if not (self.itemOverlays and next(self.itemOverlays) ~= nil) then return end
  if not (self.frame and self.frame:IsShown()) then return end
  local tab = self.activeTab or "vault"
  local isWarband = (ns.Engine and ns.Engine.vaultType == "warband") == true
  if tab == "vault" and self.vaultUI and self.vaultUI.slots then
    for _, s in ipairs(self.vaultUI.slots) do
      if s:IsShown() then
        local rec = s.pbkRec
        local has = rec and not rec.empty
        self:UpdateSlotOverlays(s, has and rec or nil, isWarband)
        s._pbkHadOverlay = has == true
      elseif s._pbkHadOverlay then
        self:UpdateSlotOverlays(s, nil)
        s._pbkHadOverlay = false
      end
    end
  elseif tab == "transfer" and (self.transferDir or "deposit") ~= "withdraw" and self.depUI and self.depUI.slots then
    for _, s in ipairs(self.depUI.slots) do
      if s:IsShown() then
        local rec = s.pbkBagRec
        local has = rec and not rec.empty
        self:UpdateSlotOverlays(s, has and rec or nil, false)
        s._pbkHadOverlay = has == true
      elseif s._pbkHadOverlay then
        self:UpdateSlotOverlays(s, nil)
        s._pbkHadOverlay = false
      end
    end
  elseif tab == "transfer" and self.transferDir == "withdraw" and self.withUI and self.withUI.slots then
    for _, s in ipairs(self.withUI.slots) do
      if s:IsShown() then
        local rec = s.pbkWithRec
        local has = rec and not rec.empty
        self:UpdateSlotOverlays(s, has and rec or nil, isWarband)
        s._pbkHadOverlay = has == true
      elseif s._pbkHadOverlay then
        self:UpdateSlotOverlays(s, nil)
        s._pbkHadOverlay = false
      end
    end
  end
end

function Panel:Relocalize()
  if self.frame then self:Refresh() end
  if self.reqUI and self.reqUI.Relocalize then self.reqUI:Relocalize() end
end

------------------------------------------------------------------------
-- Blizzard BankFrame Hooks & Lifecycle
------------------------------------------------------------------------

function Panel:InstallBankHooks()
  if self.bankHooksDone then return end
  self.bankHooksDone = true
  local bank = _G.BankFrame
  if type(bank) == "table" and type(bank.HookScript) == "function" then
    bank:HookScript("OnShow", function()
      if Panel.showingBlizzard then
        showReturnButton(true)
      elseif not ns.bankOpen and ns.db and ns.db.enabled and ns.db.autoOpen and not Panel.showingBlizzard then
        ns.bankOpen = true
        ns.SaveLiveBankSnapshot()
        Panel:ShowForBank()
      elseif ns.bankOpen and ns.db and ns.db.enabled and ns.db.replaceBlizzard ~= false and not Panel.showingBlizzard then
        Panel:SuppressBlizzardBank(true)
      end
    end)
    bank:HookScript("OnHide", function()
      if ns.bankOpen then Panel:OnBankClosed() end
    end)
  end
end

local function preparePanelShow(self)
  if ns.Settings and ns.Settings.window and ns.Settings.window:IsShown() then
    ns.Settings.window:Hide()
  end
  if not self.frame then self:Create() end
  self.showingBlizzard = false
  self.bagFocus = false
  showReturnButton(false)
  ns.Engine.statusText = nil
end

local function showVaultTabCoalesced(self)
  local wasShown = self.frame:IsShown()
  self:SelectTab("vault", true)
  if not wasShown then
    self.frame:Show()
  else
    self:ApplySettings()
    self:Refresh()
    self:ApplyPosition()
  end
  if self.frame then
    ns.Gamepad:ClearSelection()
    self:SelectInitialNode()
  end
end

function Panel:ShowForBank()
  preparePanelShow(self)
  self:InstallBankHooks()
  self.filterTabIdx = nil

  if ns.db and ns.db.replaceBlizzard ~= false then
    self:SuppressBlizzardBank(true)
  end

  showVaultTabCoalesced(self)

  if type(C_Timer) == "table" and type(C_Timer.After) == "function" then
    C_Timer.After(0.05, function()
      if ns.bankOpen and Panel.frame and Panel.frame:IsShown() then
        if ns.db and ns.db.replaceBlizzard ~= false and not Panel.showingBlizzard then
          Panel:SuppressBlizzardBank(true)
        end
        if ns.db and ns.db.autoOpenBags ~= false and not ns.Compat.IsAnyBagOpen() then
          Panel.autoOpenedBags = ns.Compat.OpenBags()
          Panel:ApplyPosition()
        end
        if ns.Compat.IsGamepadMode() and not ns.Compat.ConsolePortActive() and not Panel.bagFocus then
          ns.Gamepad:SyncBridge()
          Panel:SelectInitialNode()
        end
      end
    end)
  end
end

function Panel:ShowOffline()
  preparePanelShow(self)
  showVaultTabCoalesced(self)
  if ns.Compat.IsGamepadMode() and not ns.Compat.ConsolePortActive() then
    ns.Gamepad:SyncBridge()
    self:SelectInitialNode()
  end
end

function Panel:OnBankClosed()
  if ns.bankOpen and ns.SaveLiveBankSnapshot then
    ns.SaveLiveBankSnapshot()
  end
  ns.bankOpen = false
  if ns.Engine and ns.Engine.OnBankClosed then ns.Engine:OnBankClosed() end
  self.showingBlizzard = false
  showReturnButton(false)
  if self.bagFocus then self:SetBagFocus(false) end
  if self.autoOpenedBags then
    self.autoOpenedBags = false
    ns.Compat.CloseBags()
  end
  self:SuppressBlizzardBank(false)
  self:Hide()
end

function Panel:Hide()
  if ns.Settings and ns.Settings.DisarmReset then ns.Settings:DisarmReset() end
  self:StopSmoothScroll()
  if self.slotFX and self.slotFX.StopAll then self.slotFX:StopAll() end
  self._hoveredSlot = nil
  if self.SetActionCursor then self:SetActionCursor(nil) end
  if self.bagFocus then self:SetBagFocus(false) end
  self:CloseItemMenu(true)
  if self.reqUI and self.reqUI:IsShown() then self.reqUI:Close(true) end
  if self.frame and self.frame:IsShown() then self.frame:Hide() end
end

function Panel:Toggle()
  if self.frame and self.frame:IsShown() then
    if ns.bankOpen then self:SwitchToBlizzardUI() else self:Hide() end
  else
    if ns.bankOpen then self:ShowForBank() else self:ShowOffline() end
  end
end
