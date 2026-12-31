-- PadBank: SavedVariables, defaults, offline Character & Warband bank cache, events, slash commands, and PadBankAPI.
local ADDON, ns = ...

ns.ADDON = ADDON
ns.VERSION = (type(C_AddOns) == "table" and type(C_AddOns.GetAddOnMetadata) == "function" and C_AddOns.GetAddOnMetadata(ADDON, "Version"))
  or (type(GetAddOnMetadata) == "function" and GetAddOnMetadata(ADDON, "Version"))
  or "0.1.20"

local DEFAULTS = {
  enabled = true,
  replaceBlizzard = true,     -- replace Blizzard BankFrame with unified PadBank window (taint-free)
  language = "auto",          -- "auto" | "enUS" | "plPL" | ...
  autoOpen = true,            -- open PadBank on BANKFRAME_OPENED
  autoOpenBags = true,        -- automatically open bags when visiting a bank

  -- Bank & transfers
  autoDepositMatching = false, -- auto-restack matching items into bank on open (off by default)
  autoDepositReagents = false, -- auto-deposit reagents/trade goods on open (off by default)
  keepFreeSlots = 0,           -- 0..16 bag slots reserved when withdrawing
  transferInterval = 0.10,     -- 0.06..0.40s throttled batch interval
  groupByCategory = false,     -- visually group & sort bank items by category in All view
  showEmptySlots = true,       -- show empty bank slots in All view
  showItemLevel = true,        -- show iLvl on armor/weapons
  sortMode = "category",       -- "category" | "quality" | "native"
  printSummary = true,
  playSound = true,

  -- Gamepad & appearance
  alwaysShowHints = false,
  panelScale = 100,            -- 75..135 (%)
  fontScale = 100,             -- 75..150 (%) text-only size, independent of panelScale
  theme = "classic",           -- "classic" | "modern" | "transparent" | "midnight"
  uiAnimations = "subtle",     -- "off" | "subtle" | "full"
  bankCols = 14,               -- 10..18 columns in dynamic vault grid
  slotSize = 36,               -- 30..46 px slot size
  panelAlpha = 95,             -- 15..100 (%)

  -- Persistent state (preserved on ResetDefaults)
  window = nil,
  panelPos = nil,
  banks = {},                  -- [realmKey][charName] = { class, money, used, total, free, lastSeen, items = {...}, tabs = {...} }
  warband = nil,               -- { money, used, total, free, lastSeen, items = {...}, tabs = {...} }
  itemRequests = { rev = 0, updatedAt = 0, realms = {} },
}

ns.DEFAULTS = DEFAULTS

local function copyTable(src)
  local out = {}
  for k, v in pairs(src) do
    out[k] = type(v) == "table" and copyTable(v) or v
  end
  return out
end

local function ensureDB()
  if ns.db and ns.db == PadBankDB then return end
  if type(PadBankDB) ~= "table" then PadBankDB = {} end
  for k, v in pairs(DEFAULTS) do
    if PadBankDB[k] == nil then
      PadBankDB[k] = type(v) == "table" and copyTable(v) or v
    end
  end
  if type(PadBankDB.banks) ~= "table" then PadBankDB.banks = {} end
  ns.db = PadBankDB
  if ns.Requests and ns.Requests.Register then
    ns.Requests:Register(PadBankDB, function()
      if ns.Panel then
        if ns.Panel.reqUI and ns.Panel.reqUI.OnExternalChange then ns.Panel.reqUI:OnExternalChange() end
        if ns.Panel.frame and ns.Panel.frame:IsShown() then ns.Panel:RequestRefresh() end
      end
    end)
  end
end

function ns.Print(msg)
  if type(DEFAULT_CHAT_FRAME) == "table" and type(DEFAULT_CHAT_FRAME.AddMessage) == "function" then
    DEFAULT_CHAT_FRAME:AddMessage(ns.L("chatPrefix") .. tostring(msg))
  end
end

local scheduleGen = {}
function ns.ScheduleOnce(tag, delay, fn)
  local gen = (scheduleGen[tag] or 0) + 1
  scheduleGen[tag] = gen
  if type(fn) ~= "function" then return end
  if type(C_Timer) == "table" and type(C_Timer.After) == "function" then
    C_Timer.After(delay, function()
      if scheduleGen[tag] == gen then fn() end
    end)
  end
end

function ns.RealmKey()
  local realm = type(GetNormalizedRealmName) == "function" and GetNormalizedRealmName() or nil
  if type(realm) ~= "string" or realm == "" then
    realm = type(GetRealmName) == "function" and GetRealmName() or nil
  end
  if type(realm) ~= "string" or realm == "" then
    if ns.Compat and ns.Compat.HasRegionalUniqueNames and ns.Compat.HasRegionalUniqueNames() then
      local region = type(GetCurrentRegionName) == "function" and GetCurrentRegionName() or ""
      local ruleset = ns.Compat.GetRegionalRuleset()
      realm = (type(region) == "string" and region ~= "") and (region .. "-" .. ruleset) or ruleset
    else
      realm = "Default"
    end
  end
  local faction = (type(UnitFactionGroup) == "function" and UnitFactionGroup("player")) or "Neutral"
  return tostring(realm) .. ":" .. tostring(faction)
end

-- Saves a live bank snapshot for offline browsing and cross-alt global search.
function ns.SaveLiveBankSnapshot()
  if not ns.db or not ns.bankOpen then return end
  local name = ns.Compat.GetPlayerName()
  if type(name) ~= "string" or name == "" then return end

  local classToken = "PRIEST"
  if type(UnitClass) == "function" then
    local _, tok = UnitClass("player")
    if ns.Compat.IsReadable(tok) and type(tok) == "string" and tok ~= "" then classToken = tok end
  end

  local function captureVault(vaultType)
    local containers = ns.Compat.GetBankContainers(vaultType)
    local items, tabs = {}, {}
    local total, free, used = 0, 0, 0
    for _, c in ipairs(containers) do
      total = total + (c.slots or 0)
      free = free + (c.free or 0)
      tabs[#tabs + 1] = { index = c.index, bagID = c.bagID, name = c.name, icon = c.icon, slots = c.slots, free = c.free }
      for slot = 1, (c.slots or 0) do
        local info = ns.Compat.GetBagItemInfo(c.bagID, slot)
        if info and info.itemID then
          used = used + 1
          local itemName, _, q, ilvl, _, itemType, itemSubType, _, _, _, sellPrice, classID, subClassID, bindType =
            ns.Compat.GetItemInfo(info.link or info.itemID)
          local bindState = ns.Compat.GetBagItemBindState and ns.Compat.GetBagItemBindState(c.bagID, slot, info.isBound, bindType, info.link) or nil
          local isSoulbound = (bindState == "soulbound") or (bindState == nil and info.isBound == true and bindType ~= 7 and bindType ~= 8 and bindType ~= 9)
          items[#items + 1] = {
            id = info.itemID,
            link = info.link,
            icon = info.icon,
            count = info.count,
            quality = info.quality or q or 1,
            isBound = isSoulbound,
            name = type(itemName) == "string" and itemName or (info.link and info.link:match("%[(.-)%]")) or ("Item #" .. info.itemID),
            itemType = itemType or "",
            itemSubType = itemSubType or "",
            classID = classID or -1,
            subClassID = subClassID or 0,
            ilvl = tonumber(ilvl),
            sellPrice = tonumber(sellPrice) or 0,
            bag = c.bagID,
            slot = slot,
            tabIndex = c.index,
            tabName = c.name,
          }
        end
      end
    end
    return {
      used = used,
      free = free,
      total = total,
      tabs = tabs,
      items = items,
      lastSeen = type(time) == "function" and time() or 0,
    }
  end

  local key = ns.RealmKey()
  ns.db.banks[key] = ns.db.banks[key] or {}
  local charSnap = captureVault("character")
  -- Guard against wiping bank cache when bank container access is torn down (e.g. on BANKFRAME_CLOSED)
  if (charSnap.total or 0) > 0 then
    charSnap.class = classToken
    charSnap.money = (type(GetMoney) == "function" and GetMoney()) or 0
    ns.db.banks[key][name] = charSnap
    ns._bankDirty = false
    ns._snapQueued = false
    ns._cacheRev = (ns._cacheRev or 0) + 1
  end

  if ns.Compat.HasWarbandBank() then
    local wbSnap = captureVault("warband")
    if (wbSnap.total or 0) > 0 then
      wbSnap.money = ns.Compat.GetWarbandMoney()
      ns.db.warband = wbSnap
      ns._cacheRev = (ns._cacheRev or 0) + 1
    end
  end
end

function ns.GetCachedBank(charName)
  if not ns.db then return nil end
  local key = ns.RealmKey()
  local bucket = ns.db.banks[key] or {}
  local target = charName or ns.Compat.GetPlayerName()
  return target and bucket[target] or nil
end

function ns.GetRealmBanks()
  if not ns.db then return {}, 0 end
  local bucket = ns.db.banks[ns.RealmKey()] or {}
  local current = ns.Compat.GetPlayerName()
  local list = {}
  local totalGold = 0
  for charName, data in pairs(bucket) do
    if type(data) == "table" then
      local money = tonumber(data.money) or 0
      totalGold = totalGold + money
      list[#list + 1] = {
        name = charName,
        class = data.class or "PRIEST",
        money = money,
        used = tonumber(data.used) or 0,
        free = tonumber(data.free) or 0,
        total = tonumber(data.total) or 0,
        lastSeen = tonumber(data.lastSeen) or 0,
        items = type(data.items) == "table" and data.items or {},
        tabs = type(data.tabs) == "table" and data.tabs or {},
        isSelf = (current ~= nil and charName == current),
      }
    end
  end
  table.sort(list, function(a, b)
    if a.isSelf ~= b.isSelf then return a.isSelf end
    if a.used ~= b.used then return a.used > b.used end
    return ns.Compat.LowerUTF8(a.name) < ns.Compat.LowerUTF8(b.name)
  end)
  return list, totalGold
end

function ns.UpdateInputHints()
  if ns.Panel and ns.Panel.UpdateInputHints then
    ns.Panel:UpdateInputHints()
  elseif ns.Panel and ns.Panel.frame and ns.Panel.frame:IsShown() then
    if ns.Panel.UpdateChrome then ns.Panel:UpdateChrome() end
    if ns.Panel.UpdateTrayText then ns.Panel:UpdateTrayText() end
    if ns.Panel.UpdatePromptBar then ns.Panel:UpdatePromptBar() end
  end
  if ns.Settings and ns.Settings.UpdateInputHints then
    ns.Settings:UpdateInputHints()
  elseif ns.Settings and ns.Settings.Refresh then
    ns.Settings:Refresh()
  end
  if ns.Gamepad and ns.Gamepad.SyncBridge then
    ns.Gamepad:SyncBridge()
  end
end

function ns.Set(key, value)
  if not ns.db then return end
  if key == "uiAnimations" then
    if value ~= "off" and value ~= "subtle" and value ~= "full" then
      value = "subtle"
    end
  end
  ns.db[key] = value
  if key == "language" then
    ns.UpdateLanguage()
    if ns.Settings and ns.Settings.Relocalize then ns.Settings:Relocalize() end
    if ns.Panel and ns.Panel.Relocalize then ns.Panel:Relocalize() end
  elseif key == "alwaysShowHints" then
    ns.UpdateInputHints()
  elseif key == "fontScale" then
    if ns.Fonts and ns.Fonts.Update then ns.Fonts:Update() end
  elseif key == "theme" or key == "panelAlpha" then
    if ns.Compat and ns.Compat.ApplyTheme then ns.Compat.ApplyTheme() end
  elseif key == "uiAnimations" then
    if ns.Anim then
      ns.Anim:StopAll()
      ns.Anim:SyncLoops()
    end
  elseif key == "autoOpenBags" then
    if not ns._syncingCompanionAutoOpen and type(_G.PadBagAPI) == "table" and type(_G.PadBagAPI.SetAutoOpen) == "function" then
      ns._syncingCompanionAutoOpen = true
      pcall(_G.PadBagAPI.SetAutoOpen, "bank", value == true)
      ns._syncingCompanionAutoOpen = nil
    end
  elseif key == "enabled" then
    if not value then
      if ns.Engine and ns.Engine.Stop then ns.Engine:Stop(false) end
      if ns.Panel and ns.Panel.Hide then ns.Panel:Hide() end
      if ns.Panel and ns.Panel.SuppressBlizzardBank then ns.Panel:SuppressBlizzardBank(false) end
    elseif ns.bankOpen and ns.db.autoOpen and ns.Panel and ns.Panel.ShowForBank then
      ns.Panel:ShowForBank()
    end
  end
  if ns.Panel and ns.Panel.ApplySettings then ns.Panel:ApplySettings() end
  if ns.Panel and ns.Panel.Refresh then ns.Panel:Refresh() end
  if ns.Settings and ns.Settings.Refresh then ns.Settings:Refresh() end
end

function ns.ResetDefaults()
  if not ns.db then return end
  local keepBanks = ns.db.banks
  local keepWarband = ns.db.warband
  local keepRequests = ns.db.itemRequests
  for k, v in pairs(DEFAULTS) do
    if k ~= "banks" and k ~= "warband" and k ~= "itemRequests" then
      ns.db[k] = type(v) == "table" and copyTable(v) or v
    end
  end
  ns.db.banks = keepBanks
  ns.db.warband = keepWarband
  ns.db.itemRequests = keepRequests
  ns.UpdateLanguage()
  if ns.Fonts and ns.Fonts.Update then ns.Fonts:Update() end
  if ns.Compat and ns.Compat.ApplyTheme then ns.Compat.ApplyTheme() end
  if ns.Anim then
    ns.Anim:StopAll()
    ns.Anim:SyncLoops()
  end
  if ns.Settings and ns.Settings.Relocalize then ns.Settings:Relocalize() end
  if ns.Panel and ns.Panel.Relocalize then ns.Panel:Relocalize() end
  if ns.Panel and ns.Panel.ApplySettings then ns.Panel:ApplySettings() end
  if ns.Panel and ns.Panel.frame and ns.Panel.frame:IsShown() and ns.Panel.ApplyPosition then
    ns.Panel:ApplyPosition()
  end
  if ns.Settings and ns.Settings.window and ns.Settings.window:IsShown() then
    ns.Settings.window:ClearAllPoints()
    ns.Settings.window:SetPoint("CENTER")
  end
  if ns.Panel and ns.Panel.Refresh then ns.Panel:Refresh() end
  if ns.Settings and ns.Settings.Refresh then ns.Settings:Refresh() end
  ns.UpdateInputHints()
end

------------------------------------------------------------------------
-- Event Hub
------------------------------------------------------------------------

local events = CreateFrame("Frame")
local registeredEvents = {
  "ADDON_LOADED",
  "PLAYER_LOGIN",
  "PLAYER_ENTERING_WORLD",
  "PLAYER_LOGOUT",
  "BANKFRAME_OPENED",
  "BANKFRAME_CLOSED",
  "PLAYER_INTERACTION_MANAGER_FRAME_SHOW",
  "PLAYER_INTERACTION_MANAGER_FRAME_HIDE",
  "PLAYERBANKSLOTS_CHANGED",
  "PLAYERBANKBAGSLOTS_CHANGED",
  "BANK_BAG_SLOT_FLAGS_UPDATED",
  "PLAYERREAGENTBANKSLOTS_CHANGED",
  "BANK_TABS_CHANGED",
  "BANK_TAB_SETTINGS_UPDATED",
  "ACCOUNT_MONEY",
  "BAG_UPDATE_DELAYED",
  "ITEM_LOCK_CHANGED",
  "GET_ITEM_INFO_RECEIVED",
  "PLAYER_MONEY",
  "CURSOR_CHANGED",
  "LOOT_OPENED",
  "LOOT_CLOSED",
  "PLAYER_REGEN_DISABLED",
  "PLAYER_REGEN_ENABLED",
  "INPUT_DEVICE_INTERFACE_TRANSITION",
  "GAME_PAD_ACTIVE_CHANGED",
}

for _, ev in ipairs(registeredEvents) do
  pcall(events.RegisterEvent, events, ev)
end

local function queueSnapshot()
  if not ns.bankOpen then return end
  ns._bankDirty = true
  if ns._snapQueued then return end
  ns._snapQueued = true
  ns.ScheduleOnce("pbk_snapshot", 0.35, function()
    ns._snapQueued = false
    if ns.bankOpen then ns.SaveLiveBankSnapshot() end
  end)
end

events:SetScript("OnEvent", function(_, event, arg1, arg2)
  if event == "ADDON_LOADED" then
    if arg1 ~= ADDON then return end
    events:UnregisterEvent("ADDON_LOADED")
    ensureDB()
    ns.UpdateLanguage()
    if ns.Compat and ns.Compat.ApplyTheme then ns.Compat.ApplyTheme() end
    if ns.Settings and ns.Settings.RegisterOptionsLauncher then
      ns.Settings:RegisterOptionsLauncher()
    end
    return
  end

  if event == "PLAYER_LOGIN" or event == "PLAYER_ENTERING_WORLD" then
    ensureDB()
    if ns.Compat and ns.Compat.livePadActive == nil and ns.Compat.InitInputMode then
      ns.Compat.InitInputMode()
    end
    if event == "PLAYER_LOGIN" or not ns._loginInitialized then
      ns._loginInitialized = true
      ns.UpdateLanguage()
      if ns.Compat and ns.Compat.ApplyTheme then ns.Compat.ApplyTheme() end
    end
    if event == "PLAYER_ENTERING_WORLD" and ns.Requests and ns.Requests.ScheduleLoginNotice then
      ns.Requests:ScheduleLoginNotice()
    end
    return
  end

  local function isBankInteraction(interType)
    local bankType = (type(Enum) == "table" and type(Enum.PlayerInteractionType) == "table"
      and Enum.PlayerInteractionType.Banker) or 8
    return interType == bankType
  end

  if event == "BANKFRAME_OPENED" or (event == "PLAYER_INTERACTION_MANAGER_FRAME_SHOW" and isBankInteraction(arg1)) then
    local wasOpen = ns.bankOpen
    local alreadyShown = wasOpen and ns.Panel and ns.Panel.frame and ns.Panel.frame:IsShown()
    ns.bankOpen = true
    if not wasOpen then
      if ns.Compat and ns.Compat.InvalidateBindCache then ns.Compat.InvalidateBindCache() end
      if ns.Engine and ns.Engine.InvalidateSortCache then ns.Engine:InvalidateSortCache() end
      ns.SaveLiveBankSnapshot()
    end
    if ns.Requests and ns.Requests.InvalidateCache then ns.Requests:InvalidateCache() end
    if alreadyShown then
      return
    end
    if wasOpen and ns.Panel and ns.Panel.showingBlizzard then
      return
    end
    if ns.db and ns.db.enabled and ns.db.autoOpen and ns.Panel and ns.Panel.ShowForBank then
      ns.Panel:ShowForBank()
    end
    if ns.db and ns.db.enabled and ns.Engine then
      if ns.db.autoDepositMatching then
        ns.ScheduleOnce("pbk_automatch", 0.35, function()
          if ns.bankOpen and ns.db and ns.db.autoDepositMatching and not ns.Engine:IsRunning() then
            local chainReag = (ns.db.autoDepositReagents == true)
            ns.Engine._chainNextMode = chainReag and "deposit_reagents" or nil
            local started = ns.Engine:StartBatch("deposit_matching")
            if not started and chainReag and ns.bankOpen and not ns.Engine:IsRunning() then
              ns.Engine._chainNextMode = nil
              ns.Engine:StartBatch("deposit_reagents")
            end
          end
        end)
      elseif ns.db.autoDepositReagents then
        ns.ScheduleOnce("pbk_autoreag", 0.35, function()
          if ns.bankOpen and ns.db and ns.db.autoDepositReagents and not ns.Engine:IsRunning() then
            ns.Engine:StartBatch("deposit_reagents")
          end
        end)
      end
    end
    return
  end

  if event == "BANKFRAME_CLOSED" or (event == "PLAYER_INTERACTION_MANAGER_FRAME_HIDE" and isBankInteraction(arg1)) then
    if not ns.bankOpen then return end
    ns.SaveLiveBankSnapshot()
    ns.bankOpen = false
    if ns.Engine and ns.Engine.OnBankClosed then ns.Engine:OnBankClosed() end
    if ns.Panel and ns.Panel.OnBankClosed then ns.Panel:OnBankClosed() end
    return
  end

  if event == "PLAYER_LOGOUT" then
    if ns.bankOpen and (ns._bankDirty or ns._snapQueued) then
      ns.SaveLiveBankSnapshot()
    end
    return
  end

  if event == "PLAYERBANKSLOTS_CHANGED" or event == "PLAYERBANKBAGSLOTS_CHANGED"
      or event == "BANK_BAG_SLOT_FLAGS_UPDATED" or event == "PLAYERREAGENTBANKSLOTS_CHANGED"
      or event == "BANK_TABS_CHANGED" or event == "BANK_TAB_SETTINGS_UPDATED" or event == "BAG_UPDATE_DELAYED" then
    local panelShown = ns.Panel and ns.Panel.frame and ns.Panel.frame:IsShown()
    if ns.Compat and ns.Compat.InvalidateBindCache then ns.Compat.InvalidateBindCache() end
    if ns.Requests and ns.Requests.InvalidateCache then ns.Requests:InvalidateCache() end
    if not ns.bankOpen and not panelShown then return end
    if ns.bankOpen then queueSnapshot() end
    if ns.Engine and ns.Engine.OnBankUpdate then ns.Engine:OnBankUpdate(event) end
    if panelShown then
      ns.Panel:RequestRefresh()
    end
    return
  end

  if event == "GET_ITEM_INFO_RECEIVED" then
    if arg2 == false then return end
    local panelShown = ns.Panel and ns.Panel.frame and ns.Panel.frame:IsShown()
    if not ns.bankOpen and not panelShown then return end
    if ns.Compat and ns.Compat.InvalidateBindCache then ns.Compat.InvalidateBindCache() end
    if ns.Engine and ns.Engine.InvalidateSortCache then ns.Engine:InvalidateSortCache() end
    if ns.bankOpen then queueSnapshot() end
    if panelShown then
      ns.ScheduleOnce("pbk_iteminfo", 0.10, function()
        if ns.Panel and ns.Panel.frame and ns.Panel.frame:IsShown() then
          ns.Panel:RequestRefresh()
        end
      end)
    end
    return
  end

  if event == "ITEM_LOCK_CHANGED" then
    local panelShown = ns.Panel and ns.Panel.frame and ns.Panel.frame:IsShown()
    if not ns.bankOpen and not panelShown then return end
    if ns.Engine and ns.Engine.OnBankUpdate then ns.Engine:OnBankUpdate(event) end
    if panelShown and ns.Panel.activeTab == "vault" then
      ns.Panel:RequestRefresh()
    end
    return
  end

  if event == "CURSOR_CHANGED" then
    if ns.Panel and ns.Panel.frame and ns.Panel.frame:IsShown() then
      if ns.Panel.RefreshCursorUI then
        ns.Panel:RefreshCursorUI()
      else
        ns.Panel:RequestRefresh()
      end
    end
    return
  end

  if event == "ACCOUNT_MONEY" or event == "PLAYER_MONEY" then
    if ns.bankOpen then queueSnapshot() end
    if ns.Panel and ns.Panel.frame and ns.Panel.frame:IsShown() then
      ns.Panel:RequestRefresh()
    end
    return
  end

  if event == "LOOT_OPENED" or event == "LOOT_CLOSED" then
    ns.lootOpen = (event == "LOOT_OPENED")
    if ns.Gamepad and ns.Gamepad.SyncBridge then
      ns.Gamepad:SyncBridge()
    end
    return
  end

  if event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_REGEN_ENABLED" then
    local inCombat = (event == "PLAYER_REGEN_DISABLED")
    if inCombat and ns.Engine and ns.Engine.Stop then ns.Engine:Stop(false) end
    if ns.Gamepad and ns.Gamepad.OnCombatChanged then
      ns.Gamepad:OnCombatChanged(inCombat)
    end
    if inCombat and ns.Panel then
      if type(GetCurrentKeyBoardFocus) == "function" then
        local focus = GetCurrentKeyBoardFocus()
        if focus and ns.Panel.frame and type(focus.IsDescendantOf) == "function"
            and pcall(focus.IsDescendantOf, focus, ns.Panel.frame)
            and type(focus.ClearFocus) == "function" then
          pcall(focus.ClearFocus, focus)
        end
      end
      if ns.Panel.CloseItemMenu then pcall(ns.Panel.CloseItemMenu, ns.Panel, true) end
      if ns.Panel.reqUI and ns.Panel.reqUI.Close then pcall(ns.Panel.reqUI.Close, ns.Panel.reqUI, true) end
    end
    if ns.Panel and ns.Panel.frame and ns.Panel.frame:IsShown() then
      if ns.Panel.UpdateChrome then pcall(ns.Panel.UpdateChrome, ns.Panel) end
      if ns.Panel.UpdateTrayText then pcall(ns.Panel.UpdateTrayText, ns.Panel) end
    end
    return
  end

  if event == "INPUT_DEVICE_INTERFACE_TRANSITION" or event == "GAME_PAD_ACTIVE_CHANGED" then
    if event == "GAME_PAD_ACTIVE_CHANGED" and ns.Compat.SetLiveGamepadActive then
      ns.Compat.SetLiveGamepadActive(arg1 == true)
    end
    if ns.Panel and ns.Panel.OnInputModeChanged then
      ns.Panel:OnInputModeChanged()
    end
    ns.UpdateInputHints()
    return
  end
end)

------------------------------------------------------------------------
-- Public Cross-Addon API (for PadBag integration)
------------------------------------------------------------------------

function ns.GetCachedBankItems(charName)
  ensureDB()
  -- Atomic flush: never serve stale bank data while bank is open during cross-source reads!
  if ns.bankOpen and (ns._bankDirty or ns._snapQueued) then
    ns.SaveLiveBankSnapshot()
  end
  local out = {}
  local bucket = ns.db and ns.db.banks and ns.db.banks[ns.RealmKey()] or {}
  local targetLow = type(charName) == "string" and charName ~= "" and ns.Compat.LowerUTF8(charName) or nil
  for name, data in pairs(bucket) do
    if type(data) == "table" and (not targetLow or ns.Compat.LowerUTF8(name) == targetLow) then
      for _, it in ipairs(data.items or {}) do
        if type(it) == "table" and (it.id or it.name) then
          out[#out + 1] = {
            owner = name,
            class = data.class or "PRIEST",
            isWarband = false,
            source = "bank",
            id = it.id,
            name = it.name,
            icon = it.icon,
            link = it.link,
            quality = tonumber(it.quality) or 1,
            count = tonumber(it.count) or 1,
            isBound = it.isBound == true,
          }
        end
      end
    end
  end
  if not targetLow and type(ns.db and ns.db.warband) == "table" then
    for _, it in ipairs(ns.db.warband.items or {}) do
      if type(it) == "table" and (it.id or it.name) then
        out[#out + 1] = {
          owner = ns.L("vaultWarband"),
          class = nil,
          isWarband = true,
          source = "bank",
          id = it.id,
          name = it.name,
          icon = it.icon,
          link = it.link,
          quality = tonumber(it.quality) or 1,
          count = tonumber(it.count) or 1,
        }
      end
    end
  end
  return out
end

function ns.GetCacheRev()
  if ns.bankOpen and (ns._bankDirty or ns._snapQueued) then
    ns.SaveLiveBankSnapshot()
  end
  local b = ns.db and ns.db.banks and ns.db.banks[ns.RealmKey()]
  local wb = ns.db and ns.db.warband
  return tostring(ns._cacheRev or 0) .. ":" .. tostring(b) .. ":" .. tostring(wb)
end

_G.PadBankAPI = {
  Open = function()
    ensureDB()
    if ns.Panel then
      if ns.bankOpen then ns.Panel:ShowForBank() else ns.Panel:ShowOffline() end
    end
  end,
  Close = function()
    if ns.Panel and ns.Panel.CloseBank then ns.Panel:CloseBank() end
  end,
  Toggle = function()
    ensureDB()
    if ns.Panel and ns.Panel.Toggle then ns.Panel:Toggle() end
  end,
  IsShown = function()
    return ns.Panel and ns.Panel.frame and ns.Panel.frame:IsShown() == true or false
  end,
  GetCachedItems = function(charName)
    return ns.GetCachedBankItems(charName)
  end,
  GetCacheRev = function()
    return ns.GetCacheRev()
  end,
  IsEnabled = function()
    ensureDB()
    return ns.db and ns.db.enabled == true and ns.db.autoOpen ~= false
  end,
  GetAutoOpenBags = function()
    ensureDB()
    return ns.db and ns.db.autoOpenBags ~= false
  end,
  SetAutoOpenBags = function(on)
    ensureDB()
    if ns._syncingCompanionAutoOpen then return end
    ns._syncingCompanionAutoOpen = true
    ns.Set("autoOpenBags", on == true)
    ns._syncingCompanionAutoOpen = nil
  end,
  IsLiveOpen = function()
    return ns.bankOpen == true
  end,
  DepositBagSlot = function(bag, slot)
    if not ns.bankOpen or not ns.Engine then return false end
    return ns.Engine:DepositSingle(bag, slot)
  end,
  SetPadActive = function(on)
    if not (ns.Panel and ns.Panel.frame) then return end
    if ns.Panel.SetBagFocus then
      ns.Panel:SetBagFocus(not on, true)
    end
  end,
  Focus = function()
    if ns.Panel and ns.Panel.FocusSelf then ns.Panel:FocusSelf() end
  end,
  SyncDock = function()
    if ns.Panel and ns.Panel.frame and ns.Panel.frame:IsShown() and ns.Panel.ApplyPosition then
      ns.Panel:ApplyPosition()
    end
  end,
  RegisterItemOverlay = function(id, callback)
    ensureDB()
    if ns.Panel and ns.Panel.RegisterItemOverlay then
      return ns.Panel:RegisterItemOverlay(id, callback)
    end
    return false
  end,
  UnregisterItemOverlay = function(id)
    if ns.Panel and ns.Panel.UnregisterItemOverlay then
      ns.Panel:UnregisterItemOverlay(id)
    end
  end,
  RefreshItemOverlays = function()
    if ns.Panel and ns.Panel.RefreshItemOverlays then
      ns.Panel:RefreshItemOverlays()
    end
  end,
}

------------------------------------------------------------------------
-- Slash Commands & Addon Compartment
------------------------------------------------------------------------

SLASH_PADBANK1 = "/pbank"
SLASH_PADBANK2 = "/padbank"

SlashCmdList.PADBANK = function(msg)
  ensureDB()
  local cmd = (tostring(msg or ""):match("^%s*(%S+)") or ""):lower()
  if cmd == "" or cmd == "show" or cmd == "toggle" then
    if ns.Panel and ns.Panel.Toggle then ns.Panel:Toggle() end
  elseif cmd == "config" or cmd == "settings" or cmd == "opt" then
    if ns.Settings and ns.Settings.Toggle then ns.Settings:Toggle() end
  elseif cmd == "restack" or cmd == "match" then
    if not ns.bankOpen then ns.Print(ns.L("chatNeedBank")); return end
    ns.Engine:StartBatch("deposit_matching")
  elseif cmd == "deposit" or cmd == "reagents" then
    if not ns.bankOpen then ns.Print(ns.L("chatNeedBank")); return end
    ns.Engine:StartBatch("deposit_reagents")
  elseif cmd == "sort" then
    if not ns.bankOpen then ns.Print(ns.L("chatNeedBank")); return end
    ns.Engine:StartSort()
  elseif cmd == "blizzard" or cmd == "classic" then
    if ns.bankOpen and ns.Panel and ns.Panel.SwitchToBlizzardUI then
      ns.Panel:SwitchToBlizzardUI()
    else
      ns.Print(ns.L("chatNeedBank"))
    end
  elseif cmd == "stop" then
    if ns.Engine and ns.Engine.Stop then ns.Engine:Stop(true) end
  elseif cmd == "pad" then
    if ns.Gamepad and ns.Gamepad.DebugPrint then ns.Gamepad:DebugPrint() end
  else
    ns.Print(ns.L("chatHelp"))
  end
end

function PadBank_OnAddonCompartmentClick()
  ensureDB()
  if ns.Panel and ns.Panel.Toggle then ns.Panel:Toggle() end
end
