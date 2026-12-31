-- PadBank: Live & offline vault scanner, bag scanner, smart single/batch deposit & withdraw engine,
-- stack combiner, deterministic bank sorter, and double-confirmed purchase & Warband gold safety.
local _, ns = ...

local Engine = {
  vaultType = "character", -- "character" | "warband"
  running = false,
  mode = nil,
  profKey = nil,
  lastActionTime = 0,
  stepsDone = 0,
  stepsTotal = 1,
  opsCount = 0,
  maxOps = 260,
  skipped = {},
  statusText = nil,
  lastSummary = nil,
  bankEntries = {},
  bagEntries = {},
  withdrawEntries = {},
  bankItemCounts = {},
  bagItemCounts = {},
  profCounts = {},
  bankProfCounts = {},
  bagCatCounts = {},
  bankCatCounts = {},
  failCounts = {},
  pendingMove = nil,
  _bankRev = 0,
  _needsSortKey = nil,
  _needsSortVal = false,
  filterCat = "all",
  filterSearch = "",
  stats = {
    totalSlots = 0,
    usedSlots = 0,
    freeSlots = 0,
    matchingInBags = 0,
    reagentsInBags = 0,
    bagFreeSlots = 0,
    tabs = {},
    offline = true,
  },
  buyArmedUntil = 0,
  goldArmedDelta = nil,
  goldArmedUntil = 0,
}
ns.Engine = Engine

local CATEGORY_ORDER = {
  quest = 1,
  gear = 2,
  consumable = 3,
  trade = 4,
  misc = 5,
  junk = 6,
}

local function classifyItem(classID, quality, hasNoValue, isReagent)
  if classID == 12 then return "quest" end
  if quality == 0 and not hasNoValue then return "junk" end
  if classID == 2 or classID == 4 then return "gear" end
  if classID == 0 then return "consumable" end
  if classID == 7 or classID == 9 or classID == 3 or isReagent then return "trade" end
  return "misc"
end

local function buildOfflineRecord(it)
  return {
    bag = it.bag,
    slot = it.slot,
    empty = false,
    offline = true,
    isBound = it.isBound == true,
    itemID = it.id,
    link = it.link,
    name = it.name or ("Item #" .. tostring(it.id)),
    icon = it.icon or "Interface\\Icons\\INV_Misc_QuestionMark",
    count = tonumber(it.count) or 1,
    quality = tonumber(it.quality) or 1,
    classID = it.classID or -1,
    subClassID = it.subClassID or 0,
    itemType = it.itemType or "",
    itemSubType = it.itemSubType or "",
    ilvl = it.ilvl,
    sellPrice = tonumber(it.sellPrice) or 0,
    category = classifyItem(it.classID or -1, it.quality or 1, false, false),
    tabIndex = it.tabIndex or 1,
    tabName = it.tabName or "Bank",
  }
end

local function itemMatchesProfession(prof, classID, subClassID)
  if type(prof) ~= "table" then return false end
  if classID == 7 and type(prof.tradeSub) == "table" and prof.tradeSub[subClassID] then return true end
  if classID == 9 and prof.recipeSub and subClassID == prof.recipeSub then return true end
  if type(prof.itemClasses) == "table" and prof.itemClasses[classID] then return true end
  return false
end

function Engine:BuildLiveRecord(bag, slot, containerMeta)
  local info = ns.Compat.GetBagItemInfo(bag, slot)
  if not info then
    return {
      bag = bag,
      slot = slot,
      empty = true,
      offline = false,
      tabIndex = containerMeta and containerMeta.index or 1,
      tabName = containerMeta and containerMeta.name or "",
      bagType = containerMeta and containerMeta.bagType or 0,
      isReagentContainer = containerMeta and containerMeta.isReagent or false,
    }
  end

  local name, _, infoQuality, baseIlvl, _, itemType, itemSubType, maxStack, _, infoIcon, sellPrice, classID, subClassID, bindType, _, _, isCraftingReagent =
    ns.Compat.GetItemInfo(info.link or info.itemID)
  if classID == nil then
    local _, _, _, _, instIcon, instClassID, instSubClassID = ns.Compat.GetItemInfoInstant(info.link or info.itemID)
    classID = instClassID
    subClassID = instSubClassID
    infoIcon = infoIcon or instIcon
  end

  local quality = info.quality
  if quality == nil or quality < 0 then quality = infoQuality or 1 end
  local ilvl = (classID == 2 or classID == 4) and (ns.Compat.GetDetailedItemLevel(info.link) or tonumber(baseIlvl)) or nil
  local category = classifyItem(classID, quality, info.hasNoValue, isCraftingReagent)

  return {
    bag = bag,
    slot = slot,
    empty = false,
    offline = false,
    itemID = info.itemID,
    link = info.link,
    name = name or (info.link and info.link:match("%[(.-)%]")) or ("Item #" .. tostring(info.itemID)),
    icon = info.icon or infoIcon or "Interface\\Icons\\INV_Misc_QuestionMark",
    count = info.count or 1,
    maxStack = tonumber(maxStack) or 1,
    quality = quality,
    locked = info.locked,
    isBound = info.isBound,
    hasNoValue = info.hasNoValue,
    sellPrice = tonumber(sellPrice) or 0,
    classID = classID or -1,
    subClassID = subClassID or 0,
    itemType = itemType or "",
    itemSubType = itemSubType or "",
    bindType = bindType,
    isCraftingReagent = isCraftingReagent == true,
    ilvl = ilvl,
    category = category,
    tabIndex = containerMeta and containerMeta.index or 1,
    tabName = containerMeta and containerMeta.name or "",
    bagType = containerMeta and containerMeta.bagType or 0,
    isReagentContainer = containerMeta and containerMeta.isReagent or false,
  }
end

local function matchesSearch(rec, q)
  if q == "" then return true end
  if rec.empty then return false end
  if q == "boe" then return rec.bindType == 2 and not rec.isBound end
  if q == "soulbound" or q == "bop" then return rec.isBound == true end
  if q == "reagent" or q == "trade" then return rec.category == "trade" or rec.isCraftingReagent end
  if q == "gear" then return rec.category == "gear" end
  if q == "junk" then return rec.quality == 0 end
  if ns.Compat.LowerUTF8(rec.name):find(q, 1, true) then return true end
  if rec.itemType ~= "" and ns.Compat.LowerUTF8(rec.itemType):find(q, 1, true) then return true end
  if rec.itemSubType ~= "" and ns.Compat.LowerUTF8(rec.itemSubType):find(q, 1, true) then return true end
  return false
end

function Engine:ScanVault(vaultType, filterTabIdx, category, searchText, showEmpty)
  vaultType = vaultType or self.vaultType or "character"
  if vaultType == "warband" and ns.bankOpen and not ns.Compat.HasWarbandBank() then
    vaultType = "character"
  end
  self.vaultType = vaultType

  local q = ns.Compat.LowerUTF8(tostring(searchText or ""):match("^%s*(.-)%s*$") or "")
  local cat = category or "all"
  local filtered = {}
  local bankItemCounts = {}
  local bankProfCounts = {}
  local bankCatCounts = { trade = 0, boe = 0, consumable = 0, soulbound = 0, gear = 0, quest = 0, reagents = 0 }
  local stats = {
    totalSlots = 0,
    usedSlots = 0,
    freeSlots = 0,
    matchingInBags = 0,
    reagentsInBags = 0,
    catCounts = { all = 0, gear = 0, trade = 0, consumable = 0, quest = 0 },
    bagFreeSlots = ns.Compat.CountFreeBagSlots(),
    tabs = {},
    offline = not ns.bankOpen,
  }

  local function tallyBankItem(rec)
    if rec.classID == 7 then bankCatCounts.trade = bankCatCounts.trade + 1 end
    if rec.classID == 7 or rec.isCraftingReagent then bankCatCounts.reagents = bankCatCounts.reagents + 1 end
    if (rec.classID == 2 or rec.classID == 4) then
      bankCatCounts.gear = bankCatCounts.gear + 1
      if (rec.quality or 0) >= 2 and rec.bindType == 2 and not rec.isBound then
        bankCatCounts.boe = bankCatCounts.boe + 1
      end
      if rec.isBound == true then
        bankCatCounts.soulbound = bankCatCounts.soulbound + 1
      end
    end
    if rec.classID == 0 then bankCatCounts.consumable = bankCatCounts.consumable + 1 end
    if rec.classID == 12 then bankCatCounts.quest = bankCatCounts.quest + 1 end
    for _, prof in ipairs(ns.PROFESSIONS) do
      if itemMatchesProfession(prof, rec.classID, rec.subClassID) then
        bankProfCounts[prof.key] = (bankProfCounts[prof.key] or 0) + 1
      end
    end
  end

  if ns.bankOpen then
    local containers = ns.Compat.GetBankContainers(vaultType)
    stats.tabs = containers
    local firstEmpty = nil
    for _, c in ipairs(containers) do
      stats.totalSlots = stats.totalSlots + (c.slots or 0)
      stats.freeSlots = stats.freeSlots + (c.free or 0)
      local includeTab = (filterTabIdx == nil) or (filterTabIdx == c.index)
      for slot = 1, (c.slots or 0) do
        local rec = self:BuildLiveRecord(c.bagID, slot, c)
        if not rec.empty then
          stats.usedSlots = stats.usedSlots + 1
          bankItemCounts[rec.itemID] = (bankItemCounts[rec.itemID] or 0) + (rec.count or 1)
          tallyBankItem(rec)
          if includeTab then
            stats.catCounts.all = (stats.catCounts.all or 0) + 1
            if rec.category and stats.catCounts[rec.category] ~= nil then
              stats.catCounts[rec.category] = stats.catCounts[rec.category] + 1
            end
            local catOk = (cat == "all") or (rec.category == cat)
            if catOk and matchesSearch(rec, q) then
              filtered[#filtered + 1] = rec
            end
          end
        elseif includeTab then
          if not firstEmpty then firstEmpty = rec end
          if showEmpty and cat == "all" and q == "" then
            filtered[#filtered + 1] = rec
          end
        end
      end
    end
    if not showEmpty and cat == "all" and q == "" and firstEmpty then
      filtered[#filtered + 1] = firstEmpty
    end
  else
    -- Offline cached bank snapshot!
    local snap = (vaultType == "warband") and (ns.db and ns.db.warband) or ns.GetCachedBank()
    if type(snap) == "table" then
      stats.totalSlots = tonumber(snap.total) or 0
      stats.usedSlots = tonumber(snap.used) or #(snap.items or {})
      stats.freeSlots = tonumber(snap.free) or math.max(0, stats.totalSlots - stats.usedSlots)
      stats.tabs = type(snap.tabs) == "table" and snap.tabs or {}
      for _, it in ipairs(snap.items or {}) do
        bankItemCounts[it.id] = (bankItemCounts[it.id] or 0) + (tonumber(it.count) or 1)
        local includeTab = (filterTabIdx == nil) or (filterTabIdx == (it.tabIndex or 1))
        local rec = buildOfflineRecord(it)
        tallyBankItem(rec)
        if includeTab then
          stats.catCounts.all = (stats.catCounts.all or 0) + 1
          if rec.category and stats.catCounts[rec.category] ~= nil then
            stats.catCounts[rec.category] = stats.catCounts[rec.category] + 1
          end
          if ((cat == "all") or (rec.category == cat)) and matchesSearch(rec, q) then
            filtered[#filtered + 1] = rec
          end
        end
      end
    end
  end

  self.bankItemCounts = bankItemCounts
  self.bankProfCounts = bankProfCounts
  self.bankCatCounts = bankCatCounts

  -- Scan player bags to populate counts & matching/reagent eligibility
  local bagCounts, profCounts = {}, {}
  local bagCatCounts = { trade = 0, boe = 0, consumable = 0, soulbound = 0, reagents = 0 }
  local isWarband = (vaultType == "warband")
  for _, bag in ipairs(ns.Compat.GetPlayerBagIDs()) do
    local n = ns.Compat.GetBagNumSlots(bag)
    for slot = 1, n do
      local rec = self:BuildLiveRecord(bag, slot, nil)
      if not rec.empty then
        bagCounts[rec.itemID] = (bagCounts[rec.itemID] or 0) + (rec.count or 1)
        local allowed = (not isWarband) or ns.Compat.IsItemAllowedInWarband(bag, slot, rec.isBound, rec.bindType, rec.link)
        if allowed then
          if bankItemCounts[rec.itemID] and bankItemCounts[rec.itemID] > 0 then
            stats.matchingInBags = stats.matchingInBags + 1
          end
          if rec.classID == 7 then bagCatCounts.trade = bagCatCounts.trade + 1 end
          if rec.classID == 7 or rec.isCraftingReagent then
            stats.reagentsInBags = stats.reagentsInBags + 1
            bagCatCounts.reagents = bagCatCounts.reagents + 1
          end
          if (rec.classID == 2 or rec.classID == 4) then
            if (rec.quality or 0) >= 2 and rec.bindType == 2 and not rec.isBound then
              bagCatCounts.boe = bagCatCounts.boe + 1
            end
            if rec.isBound == true then
              bagCatCounts.soulbound = bagCatCounts.soulbound + 1
            end
          end
          if rec.classID == 0 then bagCatCounts.consumable = bagCatCounts.consumable + 1 end
          for _, prof in ipairs(ns.PROFESSIONS) do
            if itemMatchesProfession(prof, rec.classID, rec.subClassID) then
              profCounts[prof.key] = (profCounts[prof.key] or 0) + 1
            end
          end
        end
      end
    end
  end

  self.bagItemCounts = bagCounts
  self.profCounts = profCounts
  self.bagCatCounts = bagCatCounts
  self.stats = stats
  self.bankEntries = filtered
  return filtered, stats
end

function Engine:ScanPlayerBagsForDeposit(searchText)
  local q = ns.Compat.LowerUTF8(tostring(searchText or ""):match("^%s*(.-)%s*$") or "")
  local isWarband = (self.vaultType == "warband")
  local list = {}
  for _, bag in ipairs(ns.Compat.GetPlayerBagIDs()) do
    local n = ns.Compat.GetBagNumSlots(bag)
    for slot = 1, n do
      local rec = self:BuildLiveRecord(bag, slot, { index = bag, name = "Bag " .. bag })
      if not rec.empty and matchesSearch(rec, q) then
        rec.allowedInVault = (not isWarband) or ns.Compat.IsItemAllowedInWarband(bag, slot, rec.isBound, rec.bindType, rec.link)
        list[#list + 1] = rec
      end
    end
  end
  self.bagEntries = list
  return list
end

function Engine:ScanBankForWithdraw(searchText)
  local q = ns.Compat.LowerUTF8(tostring(searchText or ""):match("^%s*(.-)%s*$") or "")
  local list = {}
  if ns.bankOpen then
    local containers = ns.Compat.GetBankContainers(self.vaultType)
    for _, c in ipairs(containers) do
      for slot = 1, (c.slots or 0) do
        local rec = self:BuildLiveRecord(c.bagID, slot, c)
        if not rec.empty and matchesSearch(rec, q) then
          list[#list + 1] = rec
        end
      end
    end
  else
    local snap = (self.vaultType == "warband") and (ns.db and ns.db.warband) or ns.GetCachedBank()
    if type(snap) == "table" then
      for _, it in ipairs(snap.items or {}) do
        local rec = buildOfflineRecord(it)
        if matchesSearch(rec, q) then
          list[#list + 1] = rec
        end
      end
    end
  end
  self.withdrawEntries = list
  return list
end

------------------------------------------------------------------------
-- Smart Single Deposit & Withdraw (Partial Stacks First, Bag-Family Safe!)
------------------------------------------------------------------------

function Engine:FindDepositTarget(itemID, stackCount, maxStack, isCraftingReagent, vaultType)
  local containers = ns.Compat.GetBankContainers(vaultType or self.vaultType)
  local emptyFallback = nil
  local reagentEmpty = nil

  for _, c in ipairs(containers) do
    local canFit = ns.Compat.CanItemFitBag(itemID, c.bagType, c.isReagent, isCraftingReagent)
    if canFit then
      for slot = 1, (c.slots or 0) do
        local info = ns.Compat.GetBagItemInfo(c.bagID, slot)
        if info then
          if not info.locked and info.itemID == itemID and (maxStack or 1) > 1 and (info.count or 1) < maxStack then
            return c.bagID, slot
          end
        else
          if c.isReagent and not reagentEmpty then
            reagentEmpty = { c.bagID, slot }
          elseif not emptyFallback then
            emptyFallback = { c.bagID, slot }
          end
        end
      end
    end
  end

  if reagentEmpty then return reagentEmpty[1], reagentEmpty[2] end
  if emptyFallback then return emptyFallback[1], emptyFallback[2] end
  return nil, nil
end

function Engine:FindWithdrawTarget(itemID, maxStack, isCraftingReagent, minFitCount)
  local keepFree = (ns.db and tonumber(ns.db.keepFreeSlots)) or 0
  local freeGeneral = ns.Compat.CountFreeBagSlots()
  local emptySlot = nil
  local needFit = tonumber(minFitCount) or 1

  for _, bag in ipairs(ns.Compat.GetPlayerBagIDs()) do
    local n = ns.Compat.GetBagNumSlots(bag)
    local _, bagType = ns.Compat.GetBagFreeSlots(bag)
    local isReag = type(Enum) == "table" and type(Enum.BagIndex) == "table" and bag == Enum.BagIndex.ReagentBag
    if ns.Compat.CanItemFitBag(itemID, bagType, isReag, isCraftingReagent) then
      for slot = 1, n do
        local info = ns.Compat.GetBagItemInfo(bag, slot)
        if info then
          -- Merge onto an existing partial stack only when it can fit the incoming split (or any merge if full stack).
          if not info.locked and info.itemID == itemID and (maxStack or 1) > 1
              and (info.count or 1) < maxStack
              and (minFitCount == nil or ((maxStack - (info.count or 1)) >= needFit)) then
            return bag, slot
          end
        elseif not emptySlot then
          if isReag or freeGeneral > keepFree then
            emptySlot = { bag, slot }
          end
        end
      end
    end
  end

  if emptySlot then return emptySlot[1], emptySlot[2] end
  return nil, nil
end

local function getNeededCountForRec(needed, rec)
  if not needed or not rec or rec.empty then return 0 end
  local ck = (ns.Requests and ns.Requests.CanonicalItemKey)
    and ns.Requests:CanonicalItemKey(rec.itemID, rec.name, rec.link) or ""
  if ck ~= "" and needed.byKey and (needed.byKey[ck] or 0) > 0 then
    return tonumber(needed.byKey[ck]) or 0
  end
  if rec.itemID and rec.itemID ~= 82800 and (ck == "" or not ck:find(":", 1, true))
      and needed.byID and (needed.byID[rec.itemID] or 0) > 0 then
    return tonumber(needed.byID[rec.itemID]) or 0
  end
  if needed.byName and next(needed.byName) ~= nil then
    local cleanName = tostring(rec.name or ""):match("^%s*(.-)%s*$") or ""
    if cleanName ~= "" then
      local nl = ns.Compat.LowerUTF8(cleanName)
      if (needed.byName[nl] or 0) > 0 then
        return tonumber(needed.byName[nl]) or 0
      end
    end
  end
  return 0
end

function Engine:GetNeededRequestedFromBank(forceRefresh)
  if self.vaultType == "warband" or not (ns.Requests and ns.Requests.GetCurrentCharFulfillment) then
    return { byKey = {}, byID = {}, byName = {} }, 0, 0
  end
  local ful = ns.Requests:GetCurrentCharFulfillment(forceRefresh)
  local byKey = (ful and ful.neededFromBankByKey) or {}
  local byID = (ful and ful.neededFromBankByID) or {}
  local byName = (ful and ful.neededFromBankByName) or {}
  local types, units = 0, 0
  if ful and type(ful.totalBankTypes) == "number" then
    types = ful.totalBankTypes
    units = tonumber(ful.totalBankUnits) or 0
  else
    for _, n in pairs(byKey) do
      if n > 0 then
        types = types + 1
        units = units + n
      end
    end
  end
  return { byKey = byKey, byID = byID, byName = byName }, types, units
end

function Engine:DepositSingle(bag, slot)
  if not ns.bankOpen or ns.Compat.InCombat() then return false, ns.L("chatNeedBank") end
  local rec = self:BuildLiveRecord(bag, slot, nil)
  if rec.empty or rec.locked then return false end
  if self.vaultType == "warband" and not ns.Compat.IsItemAllowedInWarband(bag, slot, rec.isBound, rec.bindType, rec.link) then
    ns.Compat.PlaySound("warn")
    return false, ns.L("statusWarbandSoulbound")
  end
  local dstBag, dstSlot = self:FindDepositTarget(rec.itemID, rec.count, rec.maxStack, rec.isCraftingReagent, self.vaultType)
  if not dstBag then
    ns.Compat.PlaySound("warn")
    return false, ns.L("statusBankFull")
  end
  if type(ClearCursor) == "function" then pcall(ClearCursor) end
  ns.Compat.PickupBagItem(bag, slot)
  ns.Compat.PickupBagItem(dstBag, dstSlot)
  if type(ClearCursor) == "function" then pcall(ClearCursor) end
  ns.Compat.PlaySound("click")
  return true
end

function Engine:WithdrawSingle(bankBag, bankSlot, amount)
  if not ns.bankOpen or ns.Compat.InCombat() then return false, ns.L("chatNeedBank") end
  local rec = self:BuildLiveRecord(bankBag, bankSlot, nil)
  if rec.empty or rec.locked then return false end
  local dstBag, dstSlot = self:FindWithdrawTarget(rec.itemID, rec.maxStack, rec.isCraftingReagent)
  if not dstBag then
    ns.Compat.PlaySound("warn")
    return false, ns.L("statusBagsFullReserve")
  end
  if type(ClearCursor) == "function" then pcall(ClearCursor) end
  if amount and amount > 0 and amount < (rec.count or 1) then
    ns.Compat.SplitBagItem(bankBag, bankSlot, amount)
  else
    ns.Compat.PickupBagItem(bankBag, bankSlot)
  end
  ns.Compat.PickupBagItem(dstBag, dstSlot)
  if type(ClearCursor) == "function" then pcall(ClearCursor) end
  ns.Compat.PlaySound("click")
  return true
end

------------------------------------------------------------------------
-- Throttled Batch Transfer & Bank Sort State Machine
------------------------------------------------------------------------

local ticker = CreateFrame("Frame")
ticker:Hide()

function Engine:IsRunning()
  return self.running == true
end

function Engine:GetProgress()
  if not self.running then return 0, 0, 1 end
  local total = math.max(1, self.stepsTotal or 1)
  return math.max(0, math.min(1, (self.stepsDone or 0) / total)), self.stepsDone or 0, total
end

local function isWithdrawMode(mode)
  return type(mode) == "string" and mode:sub(1, 9) == "withdraw_"
end

function Engine:Finish(reason, customSummary)
  local wasRunning = self.running
  local mode = self.mode
  local moved = self.stepsDone or 0
  self.running = false
  self.mode = nil
  self.profKey = nil
  self.pendingMove = nil
  ticker:Hide()

  if not wasRunning then return end

  local summary = customSummary
  if reason == "stopped" then
    summary = ns.L("statusStopped")
  elseif reason == "bankfull" then
    summary = ns.L("statusBankFullCount", moved)
  elseif reason == "bagsfull" then
    summary = ns.L("statusBagsFullCount", moved)
  elseif not summary then
    if mode == "sort_bank" then
      summary = ns.L("statusBankSorted")
    elseif isWithdrawMode(mode) then
      summary = moved > 0 and ns.L("statusWithdrew", moved) or ns.L("statusNothingMatch")
    else
      summary = moved > 0 and ns.L("statusDeposited", moved) or ns.L("statusNothingMatch")
    end
  end

  if summary and reason ~= "silent" then
    self.lastSummary = summary
    self.statusText = summary
    if ns.db and ns.db.printSummary then ns.Print(summary) end
    ns.Compat.PlaySound((reason == "bankfull" or reason == "bagsfull") and "warn" or "done")
  end

  local chainMode = self._chainNextMode
  self._chainNextMode = nil
  self:InvalidateSortCache()
  if ns.Requests and ns.Requests.InvalidateCache then ns.Requests:InvalidateCache() end
  local kind = (mode == "sort_bank") and "sort" or (isWithdrawMode(mode) and "withdraw" or "deposit")
  if ns.Panel and ns.Panel.OnEngineFinish then ns.Panel:OnEngineFinish(kind, reason) end
  if ns.Panel and ns.Panel.RequestRefresh then ns.Panel:RequestRefresh() end
  if chainMode and reason == "done" and ns.bankOpen and not ns.Compat.InCombat() then
    ns.ScheduleOnce("pbk_chain_next", 0.15, function()
      if ns.bankOpen and not Engine:IsRunning() then
        Engine:StartBatch(chainMode)
      end
    end)
  end
end

function Engine:Stop(notify)
  if not self.running then return end
  self:Finish(notify and "stopped" or "silent")
end

function Engine:InvalidateSortCache()
  self._bankRev = (self._bankRev or 0) + 1
  self._needsSortKey = nil
end

function Engine:OnBankClosed()
  self.buyArmedUntil = 0
  self.goldArmedUntil = 0
  self.goldArmedDelta = nil
  self.pendingMove = nil
  self._chainNextMode = nil
  self:InvalidateSortCache()
  if self.running then self:Finish("silent") end
end

local function slotStateChanged(bag, slot, oldItemID, oldCount)
  local cur = ns.Compat.GetBagItemInfo(bag, slot)
  if oldItemID == nil then
    return cur ~= nil
  end
  return (not cur) or (cur.itemID ~= oldItemID) or (cur.count ~= oldCount)
end

local function checkPendingMove(pm, event)
  if not pm then return true, true end
  local srcChanged = slotStateChanged(pm.bag, pm.slot, pm.itemID, pm.count)
  if not srcChanged then return false, false end
  if pm.dstBag ~= nil and pm.dstSlot ~= nil then
    local dstChanged = slotStateChanged(pm.dstBag, pm.dstSlot, pm.dstItemID, pm.dstCount)
    if dstChanged then return true, true end
    if pm.isWithdraw then
      if event == "BAG_UPDATE_DELAYED" then
        pm.bagDelayedAfterSrc = true
      end
      if pm.bagDelayedAfterSrc then return true, true end
    end
    return false, true
  end
  return true, true
end

function Engine:OnBankUpdate(event)
  self:InvalidateSortCache()
  -- Gently advance step timer only once BOTH source and (for withdraws) destination bag state have settled.
  if self.running and self.pendingMove then
    local pm = self.pendingMove
    local confirmed = checkPendingMove(pm, event)
    if confirmed then
      self.pendingMove = nil
      self.failCounts[pm.key] = nil
      if pm.isWithdraw and ns.Requests and ns.Requests.InvalidateCache then
        ns.Requests:InvalidateCache()
      end
      self.lastActionTime = math.min(self.lastActionTime or 0, GetTime() - 0.04)
    end
  end
end

function Engine:OnBagUpdate()
  self:OnBankUpdate("BAG_UPDATE_DELAYED")
end

local function matchesBatchDeposit(rec, mode, profKey, bankCounts)
  if mode == "deposit_matching" then
    return (bankCounts[rec.itemID] or 0) > 0
  elseif mode == "deposit_reagents" then
    return rec.classID == 7 or rec.isCraftingReagent
  elseif mode == "deposit_trade" then
    return rec.classID == 7
  elseif mode == "deposit_boe" then
    return (rec.classID == 2 or rec.classID == 4) and (rec.quality or 0) >= 2 and rec.bindType == 2 and not rec.isBound
  elseif mode == "deposit_consumable" then
    return rec.classID == 0
  elseif mode == "deposit_soulbound" then
    return (rec.classID == 2 or rec.classID == 4) and rec.isBound == true
  elseif mode == "deposit_prof" then
    return itemMatchesProfession(ns.PROFESSION_BY_KEY[profKey], rec.classID, rec.subClassID)
  end
  return false
end

local function matchesBatchWithdraw(rec, mode, profKey, filterCat, filterSearch)
  if mode == "withdraw_reagents" then
    return rec.classID == 7 or rec.isCraftingReagent
  elseif mode == "withdraw_trade" then
    return rec.classID == 7
  elseif mode == "withdraw_boe" then
    return (rec.classID == 2 or rec.classID == 4) and (rec.quality or 0) >= 2 and rec.bindType == 2 and not rec.isBound
  elseif mode == "withdraw_consumable" then
    return rec.classID == 0
  elseif mode == "withdraw_soulbound" then
    return (rec.classID == 2 or rec.classID == 4) and rec.isBound == true
  elseif mode == "withdraw_gear" then
    return rec.classID == 2 or rec.classID == 4
  elseif mode == "withdraw_quest" then
    return rec.classID == 12
  elseif mode == "withdraw_prof" then
    return itemMatchesProfession(ns.PROFESSION_BY_KEY[profKey], rec.classID, rec.subClassID)
  elseif mode == "withdraw_filtered" then
    local cat = filterCat or "all"
    local q = ns.Compat.LowerUTF8(tostring(filterSearch or ""):match("^%s*(.-)%s*$") or "")
    if cat == "all" and q == "" then
      return rec.classID == 7 or rec.isCraftingReagent
    end
    local catOk = (cat == "all") or (rec.category == cat)
    return catOk and matchesSearch(rec, q)
  end
  return false
end

local function anyLockedInContainers(bagIDs)
  for _, bag in ipairs(bagIDs) do
    local n = ns.Compat.GetBagNumSlots(bag)
    for slot = 1, n do
      local info = ns.Compat.GetBagItemInfo(bag, slot)
      if info and info.locked then return true end
    end
  end
  return false
end

local function isReagentContainer(c)
  return c.isReagent == true or c.bagID == (REAGENTBANK_CONTAINER or -3)
end

local function getCombineBucket(c)
  if isReagentContainer(c) then return "reagent" end
  return c.bagType or 0
end

local function getLowName(rec)
  if not rec._lowName then
    rec._lowName = ns.Compat.LowerUTF8(rec.name or "")
  end
  return rec._lowName
end

local function isSameSortSlot(a, b)
  return (not a.empty) and (not b.empty)
    and a.itemID == b.itemID
    and a.count == b.count
    and a.quality == b.quality
    and (a.ilvl or 0) == (b.ilvl or 0)
end

function Engine:FindNextBankCombine(ignoreSkipped)
  local containers = ns.Compat.GetBankContainers(self.vaultType)
  local partialsByBucket = {}
  for _, c in ipairs(containers) do
    local bucket = getCombineBucket(c)
    local partials = partialsByBucket[bucket]
    if not partials then
      partials = {}
      partialsByBucket[bucket] = partials
    end
    for slot = 1, (c.slots or 0) do
      local info = ns.Compat.GetBagItemInfo(c.bagID, slot)
      if info and info.itemID and not info.locked then
        local _, _, _, _, _, _, _, maxStack = ns.Compat.GetItemInfo(info.link or info.itemID)
        maxStack = tonumber(maxStack) or 1
        if maxStack > 1 and info.count < maxStack then
          local prev = partials[info.itemID]
          if prev then
            local key = string.format("%d:%d:%d>%d:%d", c.bagID, slot, info.itemID, prev.bag, prev.slot)
            if ignoreSkipped or not self.skipped[key] then
              return c.bagID, slot, prev.bag, prev.slot, key, info.itemID, info.count
            end
          else
            partials[info.itemID] = { bag = c.bagID, slot = slot }
          end
        end
      end
    end
  end
  return nil
end

local function sortComparator(a, b, mode)
  if mode == "quality" then
    if a.quality ~= b.quality then return a.quality > b.quality end
    local na, nb = getLowName(a), getLowName(b)
    if na ~= nb then return na < nb end
    local ia, ib = a.ilvl or 0, b.ilvl or 0
    if ia ~= ib then return ia > ib end
    if a.itemID ~= b.itemID then return a.itemID < b.itemID end
    return a.count > b.count
  end
  local ca = CATEGORY_ORDER[a.category] or 5
  local cb = CATEGORY_ORDER[b.category] or 5
  if ca ~= cb then return ca < cb end
  if a.quality ~= b.quality then return a.quality > b.quality end
  local ia, ib = a.ilvl or 0, b.ilvl or 0
  if ia ~= ib then return ia > ib end
  local na, nb = getLowName(a), getLowName(b)
  if na ~= nb then return na < nb end
  if a.itemID ~= b.itemID then return a.itemID < b.itemID end
  return a.count > b.count
end

function Engine:FindNextBankSortSwap(ignoreSkipped)
  local containers = ns.Compat.GetBankContainers(self.vaultType)
  local slots, items = {}, {}
  for _, c in ipairs(containers) do
    if (c.bagType or 0) == 0 and not isReagentContainer(c) then
      for slot = 1, (c.slots or 0) do
        local rec = self:BuildLiveRecord(c.bagID, slot, c)
        slots[#slots + 1] = rec
        if not rec.empty then items[#items + 1] = rec end
      end
    end
  end
  if #items <= 1 then return nil end

  local sortMode = (ns.db and ns.db.sortMode) or "category"
  local desired = {}
  for i = 1, #items do desired[i] = items[i] end
  table.sort(desired, function(a, b) return sortComparator(a, b, sortMode) end)

  for rank = 1, #desired do
    local dst = slots[rank]
    local want = desired[rank]
    if not isSameSortSlot(dst, want) then
      for j = rank + 1, #slots do
        local s = slots[j]
        if not s.empty and not s.locked and not dst.locked and isSameSortSlot(s, want) then
          local key = string.format("%d:%d:%d<>%d:%d", s.bag, s.slot, s.itemID, dst.bag, dst.slot)
          if ignoreSkipped or not self.skipped[key] then
            return s.bag, s.slot, dst.bag, dst.slot, key, s.itemID, s.count
          end
        end
      end
    end
  end
  return nil
end

function Engine:NeedsSort()
  if not ns.bankOpen or self.running then return false end
  local mode = (ns.db and ns.db.sortMode) or "category"
  if mode == "native" and ns.Compat.HasNativeBankSort(self.vaultType) then
    return ((self.stats and self.stats.usedSlots) or 0) > 1
  end
  local cacheKey = string.format("%s:%s:%d", tostring(self.vaultType), tostring(mode), tonumber(self._bankRev) or 0)
  if self._needsSortKey == cacheKey then
    return self._needsSortVal == true
  end

  local needs = false
  local containers = ns.Compat.GetBankContainers(self.vaultType)
  local partialsByBucket = {}
  local seenEmpty = false
  local prevItem = nil

  for _, c in ipairs(containers) do
    local bucket = getCombineBucket(c)
    local partials = partialsByBucket[bucket]
    if not partials then
      partials = {}
      partialsByBucket[bucket] = partials
    end
    local sortable = (c.bagType or 0) == 0 and not isReagentContainer(c)
    for slot = 1, (c.slots or 0) do
      local info = ns.Compat.GetBagItemInfo(c.bagID, slot)
      if not info then
        if sortable then seenEmpty = true end
      else
        if info.itemID and not info.locked then
          local _, _, _, _, _, _, _, maxStack = ns.Compat.GetItemInfo(info.link or info.itemID)
          maxStack = tonumber(maxStack) or 1
          if maxStack > 1 and info.count < maxStack then
            if partials[info.itemID] then
              needs = true
              break
            end
            partials[info.itemID] = true
          end
        end
        if sortable then
          if seenEmpty then
            needs = true
            break
          end
          local rec = self:BuildLiveRecord(c.bagID, slot, c)
          if prevItem and sortComparator(rec, prevItem, mode) then
            needs = true
            break
          end
          prevItem = rec
        end
      end
    end
    if needs then break end
  end

  self._needsSortKey = cacheKey
  self._needsSortVal = needs
  return needs
end

function Engine:Step()
  if not self.running or not ns.bankOpen or ns.Compat.InCombat() then
    self:Finish("silent")
    return
  end
  local now = GetTime()
  local interval = math.max(0.06, (ns.db and tonumber(ns.db.transferInterval)) or 0.10)
  if self.vaultType == "warband" then interval = math.max(interval, 0.16) end
  if now - (self.lastActionTime or 0) < interval then return end

  -- 1. If a previous move is still awaiting server confirmation, verify it resolved first!
  if self.pendingMove then
    local pm = self.pendingMove
    local confirmed, srcChanged = checkPendingMove(pm, nil)
    if confirmed then
      -- Confirmed! Notice we do NOT skip pm.key when count merely decreased (partial stack merge),
      -- so the remaining stack in this slot automatically finishes depositing/withdrawing next tick!
      self.pendingMove = nil
      self.failCounts[pm.key] = nil
      if pm.isWithdraw and ns.Requests and ns.Requests.InvalidateCache then
        ns.Requests:InvalidateCache()
      end
    else
      if (now - pm.at) < 0.45 then
        self.lastActionTime = now
        return -- still waiting on server destination slot / BAG_UPDATE_DELAYED
      end
      self.pendingMove = nil
      if srcChanged then
        -- Source bank slot changed and 0.45s fallback elapsed: treat as settled without skipping.
        self.failCounts[pm.key] = nil
        if pm.isWithdraw and ns.Requests and ns.Requests.InvalidateCache then
          ns.Requests:InvalidateCache()
        end
      else
        -- Timed out with zero change: retry once, then skip genuinely unmovable slot
        self.failCounts[pm.key] = (self.failCounts[pm.key] or 0) + 1
        if self.failCounts[pm.key] >= 2 then
          self.skipped[pm.key] = true
        end
      end
    end
  end

  local bankContainers = ns.Compat.GetBankContainers(self.vaultType)
  local bankIDs = {}
  for _, c in ipairs(bankContainers) do bankIDs[#bankIDs + 1] = c.bagID end
  local bagIDs = ns.Compat.GetPlayerBagIDs()

  -- 2. Wait cleanly if any bag or bank slot is currently locked by the server (never prematurely finish!).
  if anyLockedInContainers(bankIDs) or (self.mode ~= "sort_bank" and anyLockedInContainers(bagIDs)) then
    if not self.lockWaitSince then self.lockWaitSince = now end
    if (now - self.lockWaitSince) < 1.5 then
      self.lastActionTime = now
      return
    end
  end
  self.lockWaitSince = nil

  self.opsCount = (self.opsCount or 0) + 1
  if self.opsCount > self.maxOps then
    self:Finish("done")
    return
  end

  if self.mode == "sort_bank" then
    if type(ClearCursor) == "function" then pcall(ClearCursor) end

    local sB, sS, dB, dS, pKey, pItemID, pCount = self:FindNextBankCombine()
    if sB then
      self.lastActionTime = now
      self.pendingMove = { bag = sB, slot = sS, itemID = pItemID, count = pCount, key = pKey, at = now }
      ns.Compat.PickupBagItem(sB, sS)
      ns.Compat.PickupBagItem(dB, dS)
      if type(ClearCursor) == "function" then pcall(ClearCursor) end
      self.stepsDone = self.stepsDone + 1
      self.statusText = ns.L("statusSortingBank", self.stepsDone)
      if ns.Panel and ns.Panel.OnEngineSlotTouch then ns.Panel:OnEngineSlotTouch(dB, dS, "combine") end
      if ns.Panel and ns.Panel.UpdateTrayText then ns.Panel:UpdateTrayText() end
      return
    end
    local aB, aS, bB, bS, sKey, sItemID, sCount = self:FindNextBankSortSwap()
    if not aB then
      self:Finish("done")
      return
    end
    self.lastActionTime = now
    self.pendingMove = { bag = aB, slot = aS, itemID = sItemID, count = sCount, key = sKey, at = now }
    ns.Compat.PickupBagItem(aB, aS)
    ns.Compat.PickupBagItem(bB, bS)
    if type(ClearCursor) == "function" then pcall(ClearCursor) end
    self.stepsDone = self.stepsDone + 1
    self.stepsTotal = math.max(self.stepsTotal, self.stepsDone + 4)
    self.statusText = ns.L("statusSortingBank", self.stepsDone)
    if ns.Panel and ns.Panel.OnEngineSlotTouch then ns.Panel:OnEngineSlotTouch(bB, bS, "sort") end
    if ns.Panel and ns.Panel.UpdateTrayText then ns.Panel:UpdateTrayText() end
    return
  end

  -- 3. Batch Withdraw modes (reagents, category, profession, requested, or active Vault filter!)
  if self.mode == "withdraw_requested" then
    local needed = self:GetNeededRequestedFromBank(true)
    local sawBagFull = false
    for _, c in ipairs(bankContainers) do
      for slot = 1, (c.slots or 0) do
        local rec = self:BuildLiveRecord(c.bagID, slot, c)
        if not rec.empty and not rec.locked and rec.itemID then
          local need = getNeededCountForRec(needed, rec)
          if need > 0 then
            local bind = ns.Compat.GetBagItemBindState and ns.Compat.GetBagItemBindState(c.bagID, slot, rec.isBound, rec.bindType, rec.link) or nil
            local key = c.bagID .. ":" .. slot .. ":" .. rec.itemID
            if bind ~= "soulbound" and not self.skipped[key] then
              local wantSplit = (rec.count or 1) > need
              local dB, dS = self:FindWithdrawTarget(rec.itemID, rec.maxStack, rec.isCraftingReagent, wantSplit and need or nil)
              if not dB then
                sawBagFull = true
              else
                local dstInfo = ns.Compat.GetBagItemInfo(dB, dS)
                self.lastActionTime = now
                self.pendingMove = {
                  bag = c.bagID, slot = slot, itemID = rec.itemID, count = rec.count,
                  dstBag = dB, dstSlot = dS,
                  dstItemID = dstInfo and dstInfo.itemID or nil,
                  dstCount = dstInfo and dstInfo.count or 0,
                  isWithdraw = true,
                  key = key, at = now,
                }
                if type(ClearCursor) == "function" then pcall(ClearCursor) end
                if wantSplit then
                  ns.Compat.SplitBagItem(c.bagID, slot, need)
                else
                  ns.Compat.PickupBagItem(c.bagID, slot)
                end
                ns.Compat.PickupBagItem(dB, dS)
                if type(ClearCursor) == "function" then pcall(ClearCursor) end
                self.stepsDone = self.stepsDone + 1
                self.statusText = ns.L("statusWithdrawing", self.stepsDone)
                if ns.Panel and ns.Panel.OnEngineSlotTouch then ns.Panel:OnEngineSlotTouch(c.bagID, slot, "withdraw") end
                if ns.Panel and ns.Panel.UpdateTrayText then ns.Panel:UpdateTrayText() end
                return
              end
            end
          end
        end
      end
    end
    self:Finish(sawBagFull and "bagsfull" or "done")
    return
  end

  if isWithdrawMode(self.mode) then
    local sawBagFull = false
    for _, c in ipairs(bankContainers) do
      if (not self.filterTabIdx) or c.index == self.filterTabIdx then
      for slot = 1, (c.slots or 0) do
        local rec = self:BuildLiveRecord(c.bagID, slot, c)
        if not rec.empty and not rec.locked and matchesBatchWithdraw(rec, self.mode, self.profKey, self.filterCat, self.filterSearch) then
          local key = c.bagID .. ":" .. slot .. ":" .. rec.itemID
          if not self.skipped[key] then
            local dB, dS = self:FindWithdrawTarget(rec.itemID, rec.maxStack, rec.isCraftingReagent)
            if not dB then
              sawBagFull = true
            else
              local dstInfo = ns.Compat.GetBagItemInfo(dB, dS)
              self.lastActionTime = now
              self.pendingMove = {
                bag = c.bagID, slot = slot, itemID = rec.itemID, count = rec.count,
                dstBag = dB, dstSlot = dS,
                dstItemID = dstInfo and dstInfo.itemID or nil,
                dstCount = dstInfo and dstInfo.count or 0,
                isWithdraw = true,
                key = key, at = now,
              }
              if type(ClearCursor) == "function" then pcall(ClearCursor) end
              ns.Compat.PickupBagItem(c.bagID, slot)
              ns.Compat.PickupBagItem(dB, dS)
              if type(ClearCursor) == "function" then pcall(ClearCursor) end
              self.stepsDone = self.stepsDone + 1
              self.statusText = ns.L("statusWithdrawing", self.stepsDone)
              if ns.Panel and ns.Panel.OnEngineSlotTouch then ns.Panel:OnEngineSlotTouch(c.bagID, slot, "withdraw") end
              if ns.Panel and ns.Panel.UpdateTrayText then ns.Panel:UpdateTrayText() end
              return
            end
          end
        end
      end
      end
    end
    self:Finish(sawBagFull and "bagsfull" or "done")
    return
  end

  -- 4. Batch Deposit modes (single-click reliable, lock-safe, partial-stack complete!)
  local isWarband = (self.vaultType == "warband")
  local bankCounts = self.bankItemCounts or {}
  for _, bag in ipairs(bagIDs) do
    local n = ns.Compat.GetBagNumSlots(bag)
    for slot = 1, n do
      local rec = self:BuildLiveRecord(bag, slot, nil)
      if not rec.empty and not rec.locked and matchesBatchDeposit(rec, self.mode, self.profKey, bankCounts) then
        local key = bag .. ":" .. slot .. ":" .. rec.itemID
        if not self.skipped[key] then
          if isWarband and not ns.Compat.IsItemAllowedInWarband(bag, slot, rec.isBound, rec.bindType, rec.link) then
            self.skipped[key] = true
          else
            local dstBag, dstSlot = self:FindDepositTarget(rec.itemID, rec.count, rec.maxStack, rec.isCraftingReagent, self.vaultType)
            if not dstBag then
              self:Finish("bankfull")
              return
            end
            self.lastActionTime = now
            self.pendingMove = { bag = bag, slot = slot, itemID = rec.itemID, count = rec.count, key = key, at = now }
            if type(ClearCursor) == "function" then pcall(ClearCursor) end
            ns.Compat.PickupBagItem(bag, slot)
            ns.Compat.PickupBagItem(dstBag, dstSlot)
            if type(ClearCursor) == "function" then pcall(ClearCursor) end
            self.stepsDone = self.stepsDone + 1
            self.statusText = ns.L("statusDepositing", self.stepsDone, math.max(self.stepsTotal, self.stepsDone))
            if ns.Panel and ns.Panel.OnEngineSlotTouch then ns.Panel:OnEngineSlotTouch(dstBag, dstSlot, "deposit") end
            if ns.Panel and ns.Panel.UpdateTrayText then ns.Panel:UpdateTrayText() end
            return
          end
        end
      end
    end
  end

  self:Finish("done")
end

ticker:SetScript("OnUpdate", function()
  if Engine.running then Engine:Step() else ticker:Hide() end
end)

function Engine:StartBatch(mode, profKey, filterCat, filterSearch, filterTabIdx)
  if not ns.bankOpen then
    ns.Print(ns.L("chatNeedBank"))
    return false
  end
  if ns.Compat.InCombat() then
    ns.Print(ns.L("chatCombatBlocked"))
    return false
  end
  if mode == "deposit_soulbound" and self.vaultType == "warband" then
    ns.Compat.PlaySound("warn")
    self.statusText = ns.L("statusWarbandSoulbound")
    if ns.Panel and ns.Panel.UpdateTrayText then ns.Panel:UpdateTrayText() end
    return false
  end
  if self.running then
    if self.mode == mode and self.profKey == profKey then
      self:Stop(true)
      return false
    end
    self:Stop(false)
  end

  -- Refresh bank item counts first so deposit_matching & withdraw counts are 100% up to date.
  self:ScanVault(self.vaultType, nil, "all", "", false)

  local totalMatch = 0
  if mode == "withdraw_requested" then
    local needed = self:GetNeededRequestedFromBank(true)
    for _, c in ipairs(ns.Compat.GetBankContainers(self.vaultType)) do
      for slot = 1, (c.slots or 0) do
        local rec = self:BuildLiveRecord(c.bagID, slot, c)
        if not rec.empty and rec.itemID and getNeededCountForRec(needed, rec) > 0 then
          local bind = ns.Compat.GetBagItemBindState and ns.Compat.GetBagItemBindState(c.bagID, slot, rec.isBound, rec.bindType, rec.link) or nil
          if bind ~= "soulbound" then
            totalMatch = totalMatch + 1
          end
        end
      end
    end
  elseif isWithdrawMode(mode) then
    for _, c in ipairs(ns.Compat.GetBankContainers(self.vaultType)) do
      if (not filterTabIdx) or c.index == filterTabIdx then
        for slot = 1, (c.slots or 0) do
          local rec = self:BuildLiveRecord(c.bagID, slot, c)
          if not rec.empty and matchesBatchWithdraw(rec, mode, profKey, filterCat, filterSearch) then
            totalMatch = totalMatch + 1
          end
        end
      end
    end
  else
    local bankCounts = self.bankItemCounts or {}
    local isWarband = (self.vaultType == "warband")
    for _, bag in ipairs(ns.Compat.GetPlayerBagIDs()) do
      for slot = 1, ns.Compat.GetBagNumSlots(bag) do
        local rec = self:BuildLiveRecord(bag, slot, nil)
        if not rec.empty and matchesBatchDeposit(rec, mode, profKey, bankCounts) then
          if (not isWarband) or ns.Compat.IsItemAllowedInWarband(bag, slot, rec.isBound, rec.bindType, rec.link) then
            totalMatch = totalMatch + 1
          end
        end
      end
    end
  end

  if totalMatch == 0 then
    self.statusText = ns.L("statusNothingMatch")
    self.lastSummary = self.statusText
    ns.Compat.PlaySound("warn")
    if ns.Panel and ns.Panel.UpdateTrayText then ns.Panel:UpdateTrayText() end
    return false
  end

  self.running = true
  self.mode = mode
  self.profKey = profKey
  self.filterCat = filterCat or "all"
  self.filterSearch = filterSearch or ""
  self.filterTabIdx = filterTabIdx
  self.opsCount = 0
  self.stepsDone = 0
  self.stepsTotal = math.max(1, totalMatch)
  self.skipped = {}
  self.failCounts = {}
  self.pendingMove = nil
  self.lockWaitSince = nil
  self.lastActionTime = 0
  self.statusText = isWithdrawMode(mode) and ns.L("statusWithdrawing", 0) or ns.L("statusDepositing", 0, totalMatch)
  ticker:Show()
  self:Step()
  return true
end

function Engine:StartSort()
  if not ns.bankOpen then
    ns.Print(ns.L("chatNeedBank"))
    return false
  end
  if ns.Compat.InCombat() then
    ns.Print(ns.L("chatCombatBlocked"))
    return false
  end
  if self.running then self:Stop(false) end

  local sortMode = (ns.db and ns.db.sortMode) or "category"
  if sortMode == "native" and ns.Compat.HasNativeBankSort(self.vaultType) then
    ns.Compat.SortBankNative(self.vaultType)
    self.lastSummary = ns.L("statusBankSorted")
    self.statusText = self.lastSummary
    if ns.db and ns.db.printSummary then ns.Print(self.lastSummary) end
    ns.Compat.PlaySound("done")
    if ns.Panel and ns.Panel.OnEngineFinish then ns.Panel:OnEngineFinish("sort", "done") end
    if ns.Panel and ns.Panel.RequestRefresh then ns.Panel:RequestRefresh() end
    return true
  end

  self.running = true
  self.mode = "sort_bank"
  self.profKey = nil
  self.opsCount = 0
  self.stepsDone = 0
  self.stepsTotal = math.max(8, (self.stats and self.stats.usedSlots) or 12)
  self.skipped = {}
  self.failCounts = {}
  self.pendingMove = nil
  self.lastActionTime = 0
  self.statusText = ns.L("statusSortingBank", 0)
  ticker:Show()
  self:Step()
  return true
end

------------------------------------------------------------------------
-- Double-Confirmed Bank Slot Purchase & Warband Gold Transfers
------------------------------------------------------------------------

function Engine:IsBuyArmed()
  return (self.buyArmedUntil or 0) > GetTime()
end

function Engine:HandleBuySlot()
  if not ns.bankOpen then return false end
  local info = ns.Compat.GetNextBankPurchase(self.vaultType)
  if not info or not info.canBuy then return false end
  local money = (type(GetMoney) == "function" and GetMoney()) or 0
  if money < info.cost then
    self.buyArmedUntil = 0
    ns.Compat.PlaySound("warn")
    self.statusText = ns.L("statusNeedGold", ns.Compat.FormatMoney(info.cost))
    if ns.Panel and ns.Panel.UpdateTrayText then ns.Panel:UpdateTrayText() end
    if ns.Panel and ns.Panel.RequestRefresh then ns.Panel:RequestRefresh() end
    return false
  end
  local now = GetTime()
  if self:IsBuyArmed() then
    self.buyArmedUntil = 0
    local ok = ns.Compat.PurchaseNextBankSlot(self.vaultType)
    if ok then
      ns.Compat.PlaySound("coin")
      self.lastSummary = ns.L("statusBoughtSlot")
      self.statusText = self.lastSummary
      if ns.Panel and ns.Panel.RequestRefresh then ns.Panel:RequestRefresh() end
      ns.ScheduleOnce("pbk_buy_refresh", 0.15, function()
        if ns.Panel and ns.Panel.RequestRefresh then ns.Panel:RequestRefresh() end
      end)
      return true
    end
    return false
  end
  self.buyArmedUntil = now + 4.0
  ns.Compat.PlaySound("warn")
  local armMsg = ns.L("statusConfirmBuy", ns.Compat.FormatMoney(info.cost))
  self.statusText = armMsg
  ns.ScheduleOnce("pbk_buy_confirm", 4.1, function()
    if Engine.buyArmedUntil > 0 and GetTime() >= Engine.buyArmedUntil then
      Engine.buyArmedUntil = 0
      if Engine.statusText == armMsg then Engine.statusText = nil end
      if ns.Panel and ns.Panel.Refresh then ns.Panel:Refresh() end
    end
  end)
  if ns.Panel and ns.Panel.Refresh then ns.Panel:Refresh() end
  return false
end

function Engine:HandleWarbandGold(goldDelta)
  if not ns.bankOpen or not ns.Compat.HasWarbandBank() then return false end
  local copper = math.abs(goldDelta) * 10000
  local isDeposit = goldDelta > 0
  local avail = isDeposit
    and ((type(GetMoney) == "function" and GetMoney()) or 0)
    or (ns.Compat.GetWarbandMoney() or 0)
  if avail < copper then
    self.goldArmedDelta = nil
    self.goldArmedUntil = 0
    ns.Compat.PlaySound("warn")
    self.statusText = ns.L("statusNeedGold", ns.Compat.FormatMoney(copper))
    if ns.Panel and ns.Panel.UpdateTrayText then ns.Panel:UpdateTrayText() end
    return false
  end
  local now = GetTime()

  if self.goldArmedDelta == goldDelta and now < (self.goldArmedUntil or 0) then
    self.goldArmedDelta = nil
    self.goldArmedUntil = 0
    local ok = isDeposit and ns.Compat.DepositWarbandMoney(copper) or ns.Compat.WithdrawWarbandMoney(copper)
    if not ok then
      ns.Compat.PlaySound("warn")
      self.statusText = ns.L("statusNeedGold", ns.Compat.FormatMoney(copper))
      if ns.Panel and ns.Panel.UpdateTrayText then ns.Panel:UpdateTrayText() end
      return false
    end
    self.lastSummary = ns.L(isDeposit and "statusWbGoldDep" or "statusWbGoldWith", ns.Compat.FormatMoney(copper))
    self.statusText = self.lastSummary
    ns.Compat.PlaySound("coin")
    if ns.Panel and ns.Panel.RequestRefresh then ns.Panel:RequestRefresh() end
    return true
  end

  self.goldArmedDelta = goldDelta
  self.goldArmedUntil = now + 4.0
  ns.Compat.PlaySound("warn")
  local armMsg = ns.L(isDeposit and "statusConfirmWbDep" or "statusConfirmWbWith", ns.Compat.FormatMoney(copper))
  self.statusText = armMsg
  ns.ScheduleOnce("pbk_wbgold_confirm", 4.1, function()
    if Engine.goldArmedDelta and GetTime() >= (Engine.goldArmedUntil or 0) then
      Engine.goldArmedDelta = nil
      Engine.goldArmedUntil = 0
      if Engine.statusText == armMsg then Engine.statusText = nil end
      if ns.Panel and ns.Panel.Refresh then ns.Panel:Refresh() end
    end
  end)
  if ns.Panel and ns.Panel.Refresh then ns.Panel:Refresh() end
  return false
end
