-- PadBank: cross-client compatibility layer for Classic Bank, WoW Forever (16001) Character Bank Tabs,
-- Retail (12.x) Character + Warband Bank, bags, professions, gold formatting, and native controller glyphs.
local _, ns = ...

local Compat = {}
ns.Compat = Compat

local issecret = issecretvalue
local bitband = (type(bit) == "table" and type(bit.band) == "function") and bit.band or nil

function Compat.IsReadable(value)
  return not issecret or not issecret(value)
end

function Compat.InCombat()
  return type(InCombatLockdown) == "function" and InCombatLockdown() == true
end

-- Pure Lua 5.1 UTF-8 case-folding for ASCII, Cyrillic, Latin-1, and Polish.
local UTF8_LOWER_MAP = {
  ["\195\128"]="\195\160", ["\195\129"]="\195\161", ["\195\130"]="\195\162", ["\195\131"]="\195\163",
  ["\195\132"]="\195\164", ["\195\133"]="\195\165", ["\195\134"]="\195\166", ["\195\135"]="\195\167",
  ["\195\136"]="\195\168", ["\195\137"]="\195\169", ["\195\138"]="\195\170", ["\195\139"]="\195\171",
  ["\195\140"]="\195\172", ["\195\141"]="\195\173", ["\195\142"]="\195\174", ["\195\143"]="\195\175",
  ["\195\144"]="\195\176", ["\195\145"]="\195\177", ["\195\146"]="\195\178", ["\195\147"]="\195\179",
  ["\195\148"]="\195\180", ["\195\149"]="\195\181", ["\195\150"]="\195\182", ["\195\152"]="\195\184",
  ["\195\153"]="\195\185", ["\195\154"]="\195\186", ["\195\155"]="\195\187", ["\195\156"]="\195\188",
  ["\195\157"]="\195\189", ["\195\158"]="\195\190",
  ["\196\132"]="\196\133", ["\196\134"]="\196\135", ["\196\152"]="\196\153", ["\197\129"]="\197\130",
  ["\197\131"]="\197\132", ["\197\154"]="\197\155", ["\197\185"]="\197\186", ["\197\187"]="\197\188",
  ["\208\129"]="\209\145",
  ["\208\144"]="\208\176", ["\208\145"]="\208\177", ["\208\146"]="\208\178", ["\208\147"]="\208\179",
  ["\208\148"]="\208\180", ["\208\149"]="\208\181", ["\208\150"]="\208\182", ["\208\151"]="\208\183",
  ["\208\152"]="\208\184", ["\208\153"]="\208\185", ["\208\154"]="\208\186", ["\208\155"]="\208\187",
  ["\208\156"]="\208\188", ["\208\157"]="\208\189", ["\208\158"]="\208\190", ["\208\159"]="\208\191",
  ["\208\160"]="\209\128", ["\208\161"]="\209\129", ["\208\162"]="\209\130", ["\208\163"]="\209\131",
  ["\208\164"]="\209\132", ["\208\165"]="\209\133", ["\208\166"]="\209\134", ["\208\167"]="\209\135",
  ["\208\168"]="\209\136", ["\208\169"]="\209\137", ["\208\170"]="\209\138", ["\208\171"]="\209\139",
  ["\208\172"]="\209\140", ["\208\173"]="\209\141", ["\208\174"]="\209\142", ["\208\175"]="\209\143",
}

function Compat.LowerUTF8(str)
  if type(str) ~= "string" or str == "" then return "" end
  local low = str:lower()
  if not low:find("[\195\196\197\208]") then return low end
  return (low:gsub("[\195\196\197\208][\128-\191]", UTF8_LOWER_MAP))
end

------------------------------------------------------------------------
-- Gamepad Mode & Native Controller Glyphs
------------------------------------------------------------------------

Compat.livePadActive = nil

function Compat.SetLiveGamepadActive(active)
  if active == true or active == false then
    Compat.livePadActive = active
  end
end

function Compat.IsGamepadMode()
  if type(C_InputInterfaceStyle) == "table" and type(C_InputInterfaceStyle.GetCurrentStyle) == "function"
      and type(Enum) == "table" and type(Enum.InputDeviceInterfaceType) == "table" then
    local ok, style = pcall(C_InputInterfaceStyle.GetCurrentStyle)
    if ok and style ~= nil then
      return style == Enum.InputDeviceInterfaceType.Gamepad
    end
  end
  if type(InputUtil) == "table" and type(InputUtil.IsGamepadUIEnabled) == "function" then
    local ok, uiPad = pcall(InputUtil.IsGamepadUIEnabled)
    if ok and type(uiPad) == "boolean" then
      return uiPad
    end
  end
  if ConsolePort and type(ConsolePort.IsCursorActive) == "function" then
    local ok, active = pcall(ConsolePort.IsCursorActive, ConsolePort)
    if ok and active then return true end
  end
  if Compat.livePadActive ~= nil then
    return Compat.livePadActive == true
  end
  if type(C_GamePad) == "table" and type(C_GamePad.IsEnabled) == "function" then
    local ok, enabled = pcall(C_GamePad.IsEnabled)
    if ok and enabled then
      if type(IsGamePadFreelookEnabled) == "function" then
        local ok2, fl = pcall(IsGamePadFreelookEnabled)
        if ok2 and fl then return true end
      end
      if type(IsGamePadCursorControlEnabled) == "function" then
        local ok3, cur = pcall(IsGamePadCursorControlEnabled)
        if ok3 and cur then return true end
      end
    end
  end
  return false
end

function Compat.OnScreenKeyboardOpen()
  local kb = _G.ClassicConsoleGamepadUIKeyboard
  return type(kb) == "table" and type(kb.IsShown) == "function" and kb:IsShown() == true
end

function Compat.ConsolePortActive()
  return ConsolePort and type(ConsolePort.IsCursorActive) == "function" and ConsolePort:IsCursorActive() == true
end

local FALLBACK_GLYPHS = {
  PAD1 = "[A]", PAD2 = "[B]", PAD3 = "[X]", PAD4 = "[Y]",
  PADDUP = "[Up]", PADDDOWN = "[Dn]", PADDLEFT = "[Lt]", PADDRIGHT = "[Rt]",
  PADLSHOULDER = "[LB]", PADRSHOULDER = "[RB]",
  PADLTRIGGER = "[LT]", PADRTRIGGER = "[RT]",
  PADLSTICK = "[L3]", PADRSTICK = "[R3]",
}

function Compat.KeyGlyph(key, size)
  size = size or 18
  if type(InputIconTextureSetUtility) == "table"
      and type(InputIconTextureSetUtility.GetNormalActiveInputIconButtonTexture) == "function"
      and type(CreateAtlasMarkup) == "function" then
    local ok, atlas = pcall(InputIconTextureSetUtility.GetNormalActiveInputIconButtonTexture, key)
    if ok and type(atlas) == "string" and atlas ~= "" then
      return CreateAtlasMarkup(atlas, size, size)
    end
  end
  if ConsolePort and type(ConsolePort.GetFormattedButtonCombination) == "function" then
    local ok, glyph = pcall(ConsolePort.GetFormattedButtonCombination, ConsolePort, key, "")
    if ok and type(glyph) == "string" and glyph ~= "" then return glyph end
  end
  return FALLBACK_GLYPHS[key] or (type(GetBindingText) == "function" and GetBindingText(key, 1)) or tostring(key)
end

function Compat.ShouldShowGamepadHints()
  if ns.db and ns.db.alwaysShowHints then return true end
  return Compat.IsGamepadMode()
end

------------------------------------------------------------------------
-- Container / Bag / Item APIs
------------------------------------------------------------------------

function Compat.GetBagNumSlots(bag)
  if type(C_Container) == "table" and type(C_Container.GetContainerNumSlots) == "function" then
    return C_Container.GetContainerNumSlots(bag) or 0
  end
  if type(GetContainerNumSlots) == "function" then
    return GetContainerNumSlots(bag) or 0
  end
  return 0
end

function Compat.GetBagFreeSlots(bag)
  if type(C_Container) == "table" and type(C_Container.GetContainerNumFreeSlots) == "function" then
    return C_Container.GetContainerNumFreeSlots(bag)
  end
  if type(GetContainerNumFreeSlots) == "function" then
    return GetContainerNumFreeSlots(bag)
  end
  return 0, 0
end

function Compat.GetPlayerBagIDs()
  local list = { 0 }
  local maxBag = NUM_BAG_SLOTS or 4
  for b = 1, maxBag do list[#list + 1] = b end
  if type(Enum) == "table" and type(Enum.BagIndex) == "table" and type(Enum.BagIndex.ReagentBag) == "number" then
    local rb = Enum.BagIndex.ReagentBag
    if rb > maxBag and Compat.GetBagNumSlots(rb) > 0 then
      list[#list + 1] = rb
    end
  end
  return list
end

function Compat.CountFreeBagSlots()
  local total = 0
  local maxBag = NUM_BAG_SLOTS or 4
  for bag = 0, maxBag do
    local free, bagType = Compat.GetBagFreeSlots(bag)
    if type(free) == "number" and (bagType == nil or bagType == 0) then
      total = total + free
    end
  end
  return total
end

function Compat.GetBagItemInfo(bag, slot)
  if type(C_Container) == "table" and type(C_Container.GetContainerItemInfo) == "function" then
    local info = C_Container.GetContainerItemInfo(bag, slot)
    if type(info) == "table" and info.itemID then
      return {
        itemID = info.itemID,
        link = info.hyperlink,
        icon = info.iconFileID,
        count = tonumber(info.stackCount) or 1,
        locked = info.isLocked == true,
        isBound = info.isBound == true,
        quality = tonumber(info.quality) or 1,
        hasNoValue = info.hasNoValue == true,
      }
    end
    return nil
  end
  if type(GetContainerItemInfo) == "function" then
    local icon, count, locked, quality, _, _, link, _, noValue, itemID, isBound = GetContainerItemInfo(bag, slot)
    if itemID or link then
      return {
        itemID = itemID,
        link = link,
        icon = icon,
        count = tonumber(count) or 1,
        locked = locked == true,
        isBound = isBound == true,
        quality = tonumber(quality) or 1,
        hasNoValue = noValue == true,
      }
    end
  end
  return nil
end

function Compat.PickupBagItem(bag, slot)
  if type(C_Container) == "table" and type(C_Container.PickupContainerItem) == "function" then
    return C_Container.PickupContainerItem(bag, slot)
  end
  if type(PickupContainerItem) == "function" then
    return PickupContainerItem(bag, slot)
  end
end

function Compat.SplitBagItem(bag, slot, count)
  if type(C_Container) == "table" and type(C_Container.SplitContainerItem) == "function" then
    return C_Container.SplitContainerItem(bag, slot, count)
  end
  if type(SplitContainerItem) == "function" then
    return SplitContainerItem(bag, slot, count)
  end
end

function Compat.GetItemInfo(item)
  if type(C_Item) == "table" and type(C_Item.GetItemInfo) == "function" then return C_Item.GetItemInfo(item) end
  if type(GetItemInfo) == "function" then return GetItemInfo(item) end
  return nil
end

function Compat.GetItemInfoInstant(item)
  if type(C_Item) == "table" and type(C_Item.GetItemInfoInstant) == "function" then return C_Item.GetItemInfoInstant(item) end
  if type(GetItemInfoInstant) == "function" then return GetItemInfoInstant(item) end
  return nil
end

function Compat.GetItemFamily(item)
  if type(C_Item) == "table" and type(C_Item.GetItemFamily) == "function" then
    local ok, fam = pcall(C_Item.GetItemFamily, item)
    if ok and type(fam) == "number" then return fam end
  end
  if type(GetItemFamily) == "function" then
    local ok, fam = pcall(GetItemFamily, item)
    if ok and type(fam) == "number" then return fam end
  end
  return 0
end

function Compat.GetDetailedItemLevel(link)
  if not link then return nil end
  if type(C_Item) == "table" and type(C_Item.GetDetailedItemLevelInfo) == "function" then
    local ok, ilvl = pcall(C_Item.GetDetailedItemLevelInfo, link)
    if ok and type(ilvl) == "number" and ilvl > 0 then return ilvl end
  end
  if type(GetDetailedItemLevelInfo) == "function" then
    local ok, ilvl = pcall(GetDetailedItemLevelInfo, link)
    if ok and type(ilvl) == "number" and ilvl > 0 then return ilvl end
  end
  local _, _, _, ilvl = Compat.GetItemInfo(link)
  return tonumber(ilvl)
end

function Compat.GetItemQualityColor(quality)
  if type(C_Item) == "table" and type(C_Item.GetItemQualityColor) == "function" then
    return C_Item.GetItemQualityColor(quality)
  end
  if type(GetItemQualityColor) == "function" then return GetItemQualityColor(quality) end
  local q = type(ITEM_QUALITY_COLORS) == "table" and ITEM_QUALITY_COLORS[quality]
  if type(q) == "table" then return q.r, q.g, q.b end
  return 0.6, 0.5, 0.3
end

function Compat.CanItemFitBag(itemID, bagType, isReagent, isCraftingReagent)
  if isReagent then
    if isCraftingReagent then return true end
    local _, _, _, _, _, classID = Compat.GetItemInfoInstant(itemID)
    if classID == 7 then return true end
    if bagType and bagType ~= 0 and bitband then
      local fam = Compat.GetItemFamily(itemID)
      return fam ~= 0 and bitband(fam, bagType) ~= 0
    end
    return false
  end
  if not bagType or bagType == 0 then return true end
  if bitband then
    local fam = Compat.GetItemFamily(itemID)
    return fam ~= 0 and bitband(fam, bagType) ~= 0
  end
  return false
end

-- Hidden scanner tooltip for Soulbound vs Warbound/BoE checks (never touches GameTooltip).
local scanTip
local function ensureScanTip()
  if scanTip then return scanTip end
  scanTip = CreateFrame("GameTooltip", "PadBankScanTooltip", nil, "GameTooltipTemplate")
  scanTip:SetOwner(WorldFrame, "ANCHOR_NONE")
  return scanTip
end

local SOULBOUND_SET, WARBOUND_SET, BOE_SET, boundReady = {}, {}, {}, false
local function initBoundStrings()
  if boundReady then return end
  boundReady = true
  for _, g in ipairs({ "ITEM_SOULBOUND", "ITEM_BIND_ON_PICKUP", "ITEM_BIND_QUEST" }) do
    if type(_G[g]) == "string" and _G[g] ~= "" then SOULBOUND_SET[_G[g]] = true end
  end
  for _, g in ipairs({
    "ITEM_ACCOUNTBOUND", "ITEM_BNETACCOUNTBOUND", "ITEM_BIND_TO_ACCOUNT",
    "ITEM_BIND_TO_BNETACCOUNT", "ITEM_ACCOUNTBOUND_UNTIL_EQUIP", "ITEM_BIND_TO_ACCOUNT_UNTIL_EQUIP",
  }) do
    if type(_G[g]) == "string" and _G[g] ~= "" then WARBOUND_SET[_G[g]] = true end
  end
  for _, g in ipairs({ "ITEM_BIND_ON_EQUIP", "ITEM_BIND_ON_USE" }) do
    if type(_G[g]) == "string" and _G[g] ~= "" then BOE_SET[_G[g]] = true end
  end
end

function Compat.GetBagItemBindState(bag, slot, isBoundFlag, bindType)
  local loc = nil
  if type(ItemLocation) == "table" and type(ItemLocation.CreateFromBagAndSlot) == "function" then
    local okLoc, l = pcall(ItemLocation.CreateFromBagAndSlot, ItemLocation, bag, slot)
    if okLoc and l then loc = l end
  end
  if loc and type(C_Item) == "table" and type(C_Item.IsBoundToAccountUntilEquip) == "function" then
    local okW, isWuE = pcall(C_Item.IsBoundToAccountUntilEquip, loc)
    if okW and isWuE == true then return "warbound" end
  end

  initBoundStrings()
  local tip = ensureScanTip()
  tip:ClearLines()
  local ok = pcall(tip.SetBagItem, tip, bag, slot)
  if ok then
    local lines = tip:NumLines() or 0
    for i = 2, math.min(lines, 7) do
      local left = _G["PadBankScanTooltipTextLeft" .. i]
      local text = left and left:GetText()
      if type(text) == "string" then
        if WARBOUND_SET[text] then return "warbound" end
        if SOULBOUND_SET[text] then return "soulbound" end
        if BOE_SET[text] then return "boe" end
      end
    end
  end

  if isBoundFlag == true then return "soulbound" end
  if bindType == 2 or bindType == 3 then return "boe" end
  if bindType == 1 or bindType == 4 then return "soulbound" end
  return nil
end

------------------------------------------------------------------------
-- Universal Bank API (Classic Bank | Forever/Retail Character Tabs | Retail Warband Bank)
------------------------------------------------------------------------

function Compat.IsTabsBankClient()
  return type(C_Bank) == "table"
    and type(C_Bank.FetchPurchasedBankTabData) == "function"
    and type(Enum) == "table" and type(Enum.BankType) == "table"
end

function Compat.HasWarbandBank()
  if not Compat.IsTabsBankClient() then return false end
  if not Enum.BankType.Account then return false end
  if type(C_Bank.FetchBankLockedReason) == "function" then
    local okL, reason = pcall(C_Bank.FetchBankLockedReason, Enum.BankType.Account)
    if not okL or reason ~= nil then return false end
  end
  if type(C_Bank.CanViewBank) == "function" then
    local okV, canView = pcall(C_Bank.CanViewBank, Enum.BankType.Account)
    if okV and canView == false then return false end
  end
  local okT, tabs = pcall(C_Bank.FetchPurchasedBankTabData, Enum.BankType.Account)
  return okT and type(tabs) == "table" and #tabs > 0
end

local BANK_TAB_FALLBACK_ICONS = {
  "Interface\\Icons\\INV_Box_01",
  "Interface\\Icons\\INV_Misc_Bag_08",
  "Interface\\Icons\\INV_Box_02",
  "Interface\\Icons\\INV_Misc_Bag_10_Blue",
  "Interface\\Icons\\INV_Crate_01",
  "Interface\\Icons\\INV_Misc_Bag_17",
}

function Compat.ResolveBankTabIcon(rawIcon, idx, isWarband)
  idx = tonumber(idx) or 1
  if type(rawIcon) == "number" then
    if rawIcon ~= 0 and rawIcon ~= 134400 then return rawIcon end
  elseif type(rawIcon) == "string" and rawIcon ~= "" then
    local low = rawIcon:lower()
    if not low:find("questionmark", 1, true) and rawIcon ~= "0" and rawIcon ~= "134400" then
      return rawIcon
    end
  end
  if isWarband then
    return idx == 1 and "Interface\\Icons\\INV_Misc_Bag_10_Blue" or "Interface\\Icons\\INV_Box_02"
  end
  return BANK_TAB_FALLBACK_ICONS[((idx - 1) % #BANK_TAB_FALLBACK_ICONS) + 1]
end

function Compat.GetBankContainers(vaultType)
  local list = {}
  local isWarband = (vaultType == "warband")

  if Compat.IsTabsBankClient() then
    local bankType = isWarband and Enum.BankType.Account or Enum.BankType.Character
    if not bankType then return list end
    if isWarband and not Compat.HasWarbandBank() then return list end
    local ok, tabs = pcall(C_Bank.FetchPurchasedBankTabData, bankType)
    if ok and type(tabs) == "table" then
      for idx, tab in ipairs(tabs) do
        local fallbackEnum = isWarband
          and (Enum.BagIndex and Enum.BagIndex["AccountBankTab_" .. idx])
          or (Enum.BagIndex and Enum.BagIndex["CharacterBankTab_" .. idx])
        local bagID = tab.ID or fallbackEnum
        if type(bagID) == "number" then
          local slots = Compat.GetBagNumSlots(bagID)
          local free, bagType = Compat.GetBagFreeSlots(bagID)
          list[#list + 1] = {
            index = idx,
            bagID = bagID,
            name = (type(tab.name) == "string" and tab.name ~= "") and tab.name or ("Tab " .. idx),
            icon = Compat.ResolveBankTabIcon(tab.icon, idx, isWarband),
            slots = slots,
            free = tonumber(free) or 0,
            bagType = tonumber(bagType) or 0,
            isWarband = isWarband,
            isReagent = false,
          }
        end
      end
    end
    return list
  end

  if isWarband then return list end

  -- Classic Bank (-1) + Bank Bags (NUM_BAG_SLOTS + 1 .. NUM_BAG_SLOTS + numSlots) + optional Reagent Bank (-3)
  local mainID = (type(Enum) == "table" and type(Enum.BagIndex) == "table" and Enum.BagIndex.Bank) or BANK_CONTAINER or -1
  local mainSlots = Compat.GetBagNumSlots(mainID)
  local mainFree = Compat.GetBagFreeSlots(mainID)
  mainFree = tonumber(mainFree) or 0
  list[#list + 1] = {
    index = 1,
    bagID = mainID,
    name = _G.BANK or "Bank",
    icon = "Interface\\Icons\\INV_Box_01",
    slots = mainSlots,
    free = mainFree,
    bagType = 0,
    isWarband = false,
    isReagent = false,
  }

  local numPurchased = 0
  if type(GetNumBankSlots) == "function" then
    local n = GetNumBankSlots()
    numPurchased = tonumber(n) or 0
  end
  local baseBag = NUM_BAG_SLOTS or 4
  for i = 1, numPurchased do
    local bagID = baseBag + i
    local slots = Compat.GetBagNumSlots(bagID)
    if slots > 0 then
      local free, bagType = Compat.GetBagFreeSlots(bagID)
      local invID = (type(BankButtonIDToInvSlotID) == "function") and BankButtonIDToInvSlotID(i, 1) or nil
      local icon = (invID and type(GetInventoryItemTexture) == "function" and GetInventoryItemTexture("player", invID))
        or "Interface\\Icons\\INV_Misc_Bag_08"
      list[#list + 1] = {
        index = #list + 1,
        bagID = bagID,
        name = "Bag " .. i,
        icon = icon,
        slots = slots,
        free = tonumber(free) or 0,
        bagType = tonumber(bagType) or 0,
        isWarband = false,
        isReagent = false,
      }
    end
  end

  if type(IsReagentBankUnlocked) == "function" and IsReagentBankUnlocked() then
    local rbID = REAGENTBANK_CONTAINER or -3
    local rbSlots = Compat.GetBagNumSlots(rbID)
    if rbSlots > 0 then
      local rbFree = Compat.GetBagFreeSlots(rbID)
      rbFree = tonumber(rbFree) or 0
      list[#list + 1] = {
        index = #list + 1,
        bagID = rbID,
        name = _G.REAGENT_BANK or "Reagents",
        icon = "Interface\\Icons\\INV_Misc_Bag_10_Blue",
        slots = rbSlots,
        free = rbFree,
        bagType = 0,
        isWarband = false,
        isReagent = true,
      }
    end
  end

  return list
end

function Compat.GetNextBankPurchase(vaultType)
  local isWarband = (vaultType == "warband")
  if Compat.IsTabsBankClient() then
    local bankType = isWarband and Enum.BankType.Account or Enum.BankType.Character
    if not bankType then return nil end
    if type(C_Bank.CanPurchaseBankTab) == "function" then
      local okCan, can = pcall(C_Bank.CanPurchaseBankTab, bankType)
      if not okCan or not can then return nil end
    end
    if type(C_Bank.FetchNextPurchasableBankTabData) == "function" then
      local okD, data = pcall(C_Bank.FetchNextPurchasableBankTabData, bankType)
      if okD and type(data) == "table" and tonumber(data.tabCost) then
        return { canBuy = true, cost = tonumber(data.tabCost), mode = "tab", bankType = bankType }
      end
    end
    return nil
  end

  if isWarband then return nil end
  if type(GetNumBankSlots) == "function" and type(GetBankSlotCost) == "function" then
    local numSlots, full = GetNumBankSlots()
    if not full then
      local cost = GetBankSlotCost(numSlots)
      cost = tonumber(cost) or 0
      return { canBuy = true, cost = cost, mode = "slot" }
    end
  end
  return nil
end

function Compat.PurchaseNextBankSlot(vaultType)
  local info = Compat.GetNextBankPurchase(vaultType)
  if not info or not info.canBuy then return false end
  if info.mode == "tab" and type(C_Bank) == "table" and type(C_Bank.PurchaseBankTab) == "function" then
    return pcall(C_Bank.PurchaseBankTab, info.bankType)
  elseif info.mode == "slot" and type(PurchaseSlot) == "function" then
    return pcall(PurchaseSlot)
  end
  return false
end

function Compat.IsItemAllowedInWarband(bag, slot, isBound, bindType)
  if type(C_Bank) == "table" and type(C_Bank.IsItemAllowedInBankType) == "function"
      and type(Enum) == "table" and type(Enum.BankType) == "table" and Enum.BankType.Account
      and type(ItemLocation) == "table" and type(ItemLocation.CreateFromBagAndSlot) == "function" then
    local okLoc, loc = pcall(ItemLocation.CreateFromBagAndSlot, ItemLocation, bag, slot)
    if okLoc and loc then
      local okA, allowed = pcall(C_Bank.IsItemAllowedInBankType, Enum.BankType.Account, loc)
      if okA then return allowed == true end
    end
  end
  local bind = Compat.GetBagItemBindState(bag, slot, isBound, bindType)
  return bind ~= "soulbound"
end

function Compat.GetWarbandMoney()
  if Compat.HasWarbandBank() and type(C_Bank.FetchDepositedMoney) == "function" then
    local ok, m = pcall(C_Bank.FetchDepositedMoney, Enum.BankType.Account)
    if ok and type(m) == "number" then return m end
  end
  return 0
end

function Compat.DepositWarbandMoney(copper)
  if Compat.HasWarbandBank() and type(C_Bank.DepositMoney) == "function" then
    return pcall(C_Bank.DepositMoney, Enum.BankType.Account, copper)
  end
  return false
end

function Compat.WithdrawWarbandMoney(copper)
  if Compat.HasWarbandBank() and type(C_Bank.WithdrawMoney) == "function" then
    return pcall(C_Bank.WithdrawMoney, Enum.BankType.Account, copper)
  end
  return false
end

function Compat.HasNativeBankSort(vaultType)
  if vaultType == "warband" then
    return type(C_Container) == "table" and type(C_Container.SortAccountBankBags) == "function"
  end
  return (type(C_Container) == "table" and type(C_Container.SortBankBags) == "function")
    or type(SortBankBags) == "function"
end

function Compat.SortBankNative(vaultType)
  if vaultType == "warband" then
    if type(C_Container) == "table" and type(C_Container.SortAccountBankBags) == "function" then
      return pcall(C_Container.SortAccountBankBags)
    end
    return false
  end
  if type(C_Container) == "table" and type(C_Container.SortBankBags) == "function" then
    return pcall(C_Container.SortBankBags)
  end
  if type(SortBankBags) == "function" then
    return pcall(SortBankBags)
  end
  return false
end

function Compat.CloseBank()
  local bankType = type(Enum) == "table" and type(Enum.PlayerInteractionType) == "table"
    and Enum.PlayerInteractionType.Banker or nil
  if type(C_PlayerInteractionManager) == "table" and type(C_PlayerInteractionManager.ClearInteraction) == "function" then
    if bankType ~= nil then
      pcall(C_PlayerInteractionManager.ClearInteraction, bankType)
    else
      pcall(C_PlayerInteractionManager.ClearInteraction)
    end
  end
  if type(C_Bank) == "table" and type(C_Bank.CloseBankFrame) == "function" then
    pcall(C_Bank.CloseBankFrame)
  end
  if type(CloseBankFrame) == "function" then
    pcall(CloseBankFrame)
  end
  local bank = _G.BankFrame
  if not Compat.IsGamepadMode() and not Compat.InCombat()
      and type(bank) == "table" and type(bank.IsShown) == "function" and bank:IsShown() then
    if type(HideUIPanel) == "function" then
      pcall(HideUIPanel, bank)
    elseif type(bank.Hide) == "function" then
      pcall(bank.Hide, bank)
    end
  end
end

-- Universal bag open/close/toggle (PadBag first, then Baganator, Blizzard, etc.)
local function isFrameVisible(f)
  return type(f) == "table" and ((f.IsVisible and f:IsVisible()) or (not f.IsVisible and f.IsShown and f:IsShown())) == true
end

function Compat.IsAnyBagOpen()
  if type(_G.PadBagAPI) == "table" and type(_G.PadBagAPI.IsShown) == "function" then
    if _G.PadBagAPI.IsShown() then return true end
  end
  if type(_G.Baganator) == "table" then
    for k, v in pairs(_G) do
      if type(k) == "string" and k:match("^Baganator_.*BackpackViewFrame") and isFrameVisible(v) then
        return true
      end
    end
    return false
  end
  if isFrameVisible(_G.ContainerFrameCombinedBags) or isFrameVisible(_G.ContainerFrame1) then
    return true
  end
  return false
end

function Compat.OpenBags()
  if Compat.InCombat() or Compat.IsAnyBagOpen() then return false end
  if type(_G.PadBagAPI) == "table" and type(_G.PadBagAPI.Open) == "function" then
    pcall(_G.PadBagAPI.Open, true)
    return Compat.IsAnyBagOpen()
  end
  -- Never call Blizzard's OpenAllBags/ToggleAllBags in Gamepad Mode: taints FrameControlsManager.
  if Compat.IsGamepadMode() then return false end
  if type(_G.Baganator) == "table" and type(ToggleAllBags) == "function" then
    pcall(ToggleAllBags)
    return Compat.IsAnyBagOpen()
  end
  if type(OpenAllBags) == "function" then
    pcall(OpenAllBags)
    if Compat.IsAnyBagOpen() then return true end
  end
  if type(ToggleAllBags) == "function" then
    pcall(ToggleAllBags)
    return Compat.IsAnyBagOpen()
  end
  return false
end

function Compat.CloseBags()
  if Compat.InCombat() or not Compat.IsAnyBagOpen() then return end
  if type(_G.PadBagAPI) == "table" and type(_G.PadBagAPI.Close) == "function" and _G.PadBagAPI.IsShown() then
    pcall(_G.PadBagAPI.Close)
    return
  end
  if Compat.IsGamepadMode() then return end
  if type(_G.Baganator) == "table" and type(ToggleAllBags) == "function" then
    pcall(ToggleAllBags)
    return
  end
  if type(CloseAllBags) == "function" then pcall(CloseAllBags)
  elseif type(ToggleAllBags) == "function" then pcall(ToggleAllBags) end
end

function Compat.ToggleBags()
  if Compat.InCombat() then return end
  if type(_G.PadBagAPI) == "table" and type(_G.PadBagAPI.Toggle) == "function" then
    pcall(_G.PadBagAPI.Toggle)
  elseif Compat.IsGamepadMode() then
    return
  elseif type(ToggleAllBags) == "function" then
    pcall(ToggleAllBags)
  elseif Compat.IsAnyBagOpen() then
    Compat.CloseBags()
  else
    Compat.OpenBags()
  end
end

------------------------------------------------------------------------
-- Gold Formatting, Sounds, Class Colors & 9-Profession Registry (shared with PadMail)
------------------------------------------------------------------------

local ICON_GOLD   = "|TInterface\\MoneyFrame\\UI-GoldIcon:13:13:0:0|t"
local ICON_SILVER = "|TInterface\\MoneyFrame\\UI-SilverIcon:13:13:0:0|t"
local ICON_COPPER = "|TInterface\\MoneyFrame\\UI-CopperIcon:13:13:0:0|t"

function Compat.FormatMoney(copper)
  copper = math.floor(tonumber(copper) or 0)
  if copper <= 0 then return "|cffffffff0|r" .. ICON_COPPER end
  local g = math.floor(copper / 10000)
  local s = math.floor((copper % 10000) / 100)
  local c = copper % 100
  if g > 0 then
    return string.format("|cffffffff%d|r%s |cffffffff%d|r%s |cffffffff%d|r%s", g, ICON_GOLD, s, ICON_SILVER, c, ICON_COPPER)
  elseif s > 0 then
    return string.format("|cffffffff%d|r%s |cffffffff%d|r%s", s, ICON_SILVER, c, ICON_COPPER)
  end
  return string.format("|cffffffff%d|r%s", c, ICON_COPPER)
end

function Compat.FormatMoneyCompact(copper)
  copper = math.floor(tonumber(copper) or 0)
  if copper <= 0 then return "|cffa89f8f0|r" .. ICON_COPPER end
  local g = math.floor(copper / 10000)
  local s = math.floor((copper % 10000) / 100)
  local c = copper % 100
  if g >= 100 then
    return string.format("|cffffffff%d|r%s", g, ICON_GOLD)
  elseif g > 0 then
    return string.format("|cffffffff%d|r%s |cffffffff%d|r%s", g, ICON_GOLD, s, ICON_SILVER)
  elseif s > 0 then
    return string.format("|cffffffff%d|r%s |cffffffff%d|r%s", s, ICON_SILVER, c, ICON_COPPER)
  end
  return string.format("|cffffffff%d|r%s", c, ICON_COPPER)
end

function Compat.PlaySound(kind)
  if not (ns.db and ns.db.playSound) then return end
  if type(PlaySound) ~= "function" then return end
  local kit = SOUNDKIT
  if kind == "done" then
    pcall(PlaySound, kit and kit.IG_QUEST_LIST_COMPLETE or 878)
  elseif kind == "warn" then
    pcall(PlaySound, kit and kit.IG_QUEST_LOG_ABANDON_QUEST or 847)
  elseif kind == "coin" then
    pcall(PlaySound, kit and kit.LOOT_WINDOW_COIN_SOUND or 120)
  elseif kind == "click" then
    pcall(PlaySound, kit and kit.IG_MAINMENU_OPTION_CHECKBOX_ON or 856)
  end
end

function Compat.ClassColorHex(classToken)
  local colors = RAID_CLASS_COLORS
  local c = colors and classToken and colors[classToken]
  if type(c) == "table" and c.r and c.g and c.b then
    return string.format("%02x%02x%02x", math.floor(c.r * 255 + 0.5), math.floor(c.g * 255 + 0.5), math.floor(c.b * 255 + 0.5))
  end
  return "ffffff"
end

function Compat.IconMarkup(path, size)
  size = size or 14
  return string.format("|T%s:%d:%d:0:0:64:64:5:59:5:59|t", tostring(path), size, size)
end

ns.PROFESSIONS = {
  { key = "alchemy",        labelKey = "profAlchemy",        shortKey = "profAlchemyShort",        icon = "Interface\\Icons\\Trade_Alchemy",                  tradeSub = { [9] = true }, recipeSub = 6 },
  { key = "blacksmithing",  labelKey = "profBlacksmithing",  shortKey = "profBlacksmithingShort",  icon = "Interface\\Icons\\Trade_BlackSmithing",            tradeSub = { [7] = true }, recipeSub = 4 },
  { key = "enchanting",     labelKey = "profEnchanting",     shortKey = "profEnchantingShort",     icon = "Interface\\Icons\\Trade_Engraving",                tradeSub = { [12] = true }, recipeSub = 8 },
  { key = "engineering",    labelKey = "profEngineering",    shortKey = "profEngineeringShort",    icon = "Interface\\Icons\\Trade_Engineering",              tradeSub = { [1] = true, [2] = true, [3] = true, [7] = true }, recipeSub = 3 },
  { key = "leatherworking", labelKey = "profLeatherworking", shortKey = "profLeatherworkingShort", icon = "Interface\\Icons\\Trade_LeatherWorking",           tradeSub = { [6] = true }, recipeSub = 1 },
  { key = "tailoring",      labelKey = "profTailoring",      shortKey = "profTailoringShort",      icon = "Interface\\Icons\\Trade_Tailoring",                tradeSub = { [5] = true }, recipeSub = 2 },
  { key = "cooking",        labelKey = "profCooking",        shortKey = "profCookingShort",        icon = "Interface\\Icons\\INV_Misc_Food_15",               tradeSub = { [8] = true }, recipeSub = 5 },
  { key = "jewelcrafting",  labelKey = "profJewelcrafting",  shortKey = "profJewelcraftingShort",  icon = "Interface\\Icons\\INV_Misc_Gem_01",                tradeSub = { [4] = true }, itemClasses = { [3] = true }, recipeSub = 10 },
  { key = "inscription",    labelKey = "profInscription",    shortKey = "profInscriptionShort",    icon = "Interface\\Icons\\INV_Inscription_Tradeskill01",   tradeSub = { [16] = true }, recipeSub = 11 },
}

ns.PROFESSION_BY_KEY = {}
for _, p in ipairs(ns.PROFESSIONS) do
  ns.PROFESSION_BY_KEY[p.key] = p
end

------------------------------------------------------------------------
-- Character Names & Realm / Ruleset Identity (WoW Forever two-word names)
------------------------------------------------------------------------

function Compat.HasRegionalUniqueNames()
  return type(RegionalUniqueNamesEnabled) == "function" and RegionalUniqueNamesEnabled() == true
end

function Compat.NameSurnameSeparator()
  local sep = type(Constants) == "table"
    and type(Constants.CharacterNameSeparatorConsts) == "table"
    and Constants.CharacterNameSeparatorConsts.CHARACTERNAME_SURNAME_SEPARATOR
  return (type(sep) == "string" and sep ~= "") and sep or " "
end

function Compat.GetRegionalRuleset()
  if type(C_GameRules) == "table" and type(C_GameRules.IsGameRuleActive) == "function"
      and type(Enum) == "table" and type(Enum.GameRule) == "table" then
    local gr = Enum.GameRule
    if gr.PvPRuleset and C_GameRules.IsGameRuleActive(gr.PvPRuleset) then return "PvP" end
    if gr.RPRuleset and C_GameRules.IsGameRuleActive(gr.RPRuleset) then return "RP" end
    if gr.HardcoreRuleset and C_GameRules.IsGameRuleActive(gr.HardcoreRuleset) then return "HC" end
  end
  return "PvE"
end

function Compat.GetPlayerName()
  local first, second
  if type(UnitName) == "function" then first, second = UnitName("player") end
  if (not Compat.IsReadable(first) or type(first) ~= "string" or first == "")
      and type(UnitFullName) == "function" then
    first, second = UnitFullName("player")
  end
  if not Compat.IsReadable(first) or type(first) ~= "string" or first == "" then return nil, nil end

  local regional = Compat.HasRegionalUniqueNames()
  if (not Compat.IsReadable(second) or type(second) ~= "string" or second == "")
      and regional and type(UnitFullName) == "function" then
    local _, s2 = UnitFullName("player")
    if Compat.IsReadable(s2) and type(s2) == "string" and s2 ~= "" then second = s2 end
  end

  if Compat.IsReadable(second) and type(second) == "string" and second ~= "" then
    if regional then
      return first .. Compat.NameSurnameSeparator() .. second, first
    end
    local realm = type(GetRealmName) == "function" and GetRealmName() or nil
    local normRealm = type(GetNormalizedRealmName) == "function" and GetNormalizedRealmName() or nil
    if second ~= realm and second ~= normRealm then
      return first .. Compat.NameSurnameSeparator() .. second, first
    end
  end
  return first, first
end
