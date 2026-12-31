# Changelog

## 0.1.20

- **Cross-Alt Item Requests & One-Click Withdraw Requested**:
  - Request items for your current character directly from **Alts** and **Global Search** (with exact stack quantities) and manage requests in the shared **Requests** popup synced live with PadBag and PadMail.
  - Added a **Withdraw Requested** button in the Vault toolbar to automatically pull items requested by your other alts out of your bank (including partial splits, random-suffix gear, caged battle pets, and name-only requests), with safe two-sided move verification so stacks are never double-withdrawn.
  - Added requested item badges and tooltips across Vault, Transfer → Deposit bags, Alts, and Global Search, plus a login reminder in chat when holding requested items.
- **Lightweight UI Animations (`Off / Subtle / Full`)**:
  - Added a new **UI Animations** setting in Settings (defaults to **Subtle**, zero idle CPU): smooth pane reveals, soft slot hover fades, gliding gamepad selection cursor, smooth batch progress bar with completion sweep, gentle request badge pulse, animated item menu/request popups, and smooth vault scrolling.
- **Bank Bind Detection, Layout & Gamepad Fixes**:
  - Fixed Classic/Forever/MoP main bank and reagent bank bind-state scanning (using inventory slot IDs with Warbound/BoA priority) and preserved `isBound` in offline `/pbank` vault views so soulbound items never show request badges.
  - Improved narrow-window (`620 px`) toolbar and Alts list layout, live scale/theme/language sync, gamepad `[B]` handling in the quantity input, and expanded UTF-8 search folding.

## 0.1.19

- **Public Item Overlay API (`PadBankAPI`)**:
  - Added non-interactive `pbkOverlayHost` frames on **Vault**, **Transfer → Deposit**, and **Transfer → Withdraw** item slots, matching `PadBag`'s `pbOverlayHost` contract.
  - Exposed `PadBankAPI.RegisterItemOverlay(id, callback)`, `PadBankAPI.UnregisterItemOverlay(id)`, and `PadBankAPI.RefreshItemOverlays()` so companion addons such as **DoesItDiePlus / UsefulPlatesAndTooltips** can render green upgrade / red downgrade arrows across live & offline bank grids and deposit bag grids (passing `bag`, `slot`, `itemID`, `itemLink`, `count`, `quality`, `offline`, `isWarband`, and `host`).
  - Automatically updates and clears overlays on tab switches, search/category filters, pagination, slot emptying, and Warband/Character vault switching.

## 0.1.18

- **Fixed Broken Icons & Missing Glyphs**:
  - Replaced unsupported `→` (`U+2192`) and `←` (`U+2190`) glyphs in the Transfer direction toggles and Alts *Back* button with crisp texture icons (`Media/Actions/deposit.tga`, `Media/Actions/withdraw.tga`, and `UI-SpellbookIcon-PrevPage-Up`) so Western WoW fonts no longer show missing-glyph boxes.
  - Replaced `•` (`U+2022`) in Alts view titles with the Latin-1 `·` (`U+00B7`) separator used across the suite.
  - Switched the Inscription profession tile icon to `INV_Scroll_03` on pre-WotLK clients (`< 30000`) instead of `INV_Inscription_Tradeskill01` (fixing the missing green square on Classic Era, WoW Forever, and TBC Anniversary).
  - Updated `Compat.IconMarkup` to keep all `Media/` custom TGA icons uncropped.
- **Classic Bank Bag Slots Bar & Dedicated Buy Slot/Tab Button**:
  - Added a custom 64×64 warm-bronze padlock icon (`Media/Lock.tga`) and a full Classic bank bag slots bar in the Vault header showing equipped bank bags (with free-slot counts and click-to-filter), empty unlocked bag slots (highlighting gold when dragging/holding a bag), and locked unpurchased slots.
  - Supports equipping, swapping, and picking up/unequipping bank bags via drag-and-drop, click with cursor bag, or gamepad `[Y]` (`PAD4`).
  - Added a dedicated right-aligned **Buy Slot / Tab** button with live colored gold cost (red when short on gold, double-click/press confirmation, and clickable even when unaffordable so the status tray shows the required cost).
  - Hardened hybrid Classic vs. `C_Bank` tabs detection, added `BANK_BAG_SLOT_FLAGS_UPDATED` handling, added stale `filterTabIdx` reset when unequipping a filtered bag, and added localized strings across all 11 locale tables.

## 0.1.17

- **Unified 4-Tab Layout (`Vault | Transfer | Alts | Settings`)**:
  - Merged the *Deposit* and *Withdraw* side tabs into a single **Transfer** tab with a segmented `→ Deposit` / `← Withdraw` direction toggle in the top bar (preserving `"deposit"`/`"withdraw"` aliases in `SelectTab`).
  - Added a **Container Target Strip** (*Vault* / *Reagent* / *Warband*) above the Transfer profession tiles and switched profession tile styling to theme-aware palette colors.
- **Scrollable 588-Slot Vault, Sticky Bank Tabs, Alt Banner & Action Drawer**:
  - Wrapped the Vault grid in a `ScrollFrame` (mouse wheel, D-Pad auto-scroll, and Right-Stick scrolling) capped to fit comfortably on-screen for 5–8 bank tab / 588-slot layouts.
  - Moved the Bank Tab filter strip (with an *All* pill) to a sticky bar at the top of the Vault pane above the scroll viewport, giving the bottom item inspector full width.
  - Styled the Alt view header as a sticky banner with class-colored character name, capacity, and `[B]` Back button (restoring focus to the selected alt row on exit), docked the item action menu on the right edge, and added the unified `CornerTri.tga` Source Legend to *Alts* / *Global Search*.
- **Gamepad UX**:
  - Added **`L3` (`PADLSTICK`)** quick zone jump across *Vault*, *Transfer*, and *Alts*, **Right-Stick vertical** paging/scrolling, layered **`B` (`PAD2`)** filter/alt back before closing the bank, **`Y` (`PAD4`)** direction flip on *Transfer* when not focused on an occupied slot, horizontal row wrapping on D-Pad edges, skipping of inactive `0`-count profession tiles, and kept the `CloseButton` accessible in combat.
- **Performance, Memory/GC & Engine Fixes**:
  - Rewrote `Engine:NeedsSort()` as an `O(N)` cached pass, throttled `lastActionTime` during `pendingMove`/lock waits in `Engine:Step()`, added `ilvl` tie-breaking to *Quality* sorting, and protected Reagent Bank (`-3`) from having reagents pulled out during regular bank combines.
  - Cached `GetBagItemBindState`, upgraded `realmIndexCache` to a 4-entry LRU, replaced 18-strip corner badges with 2-texture `Media/CornerTri.tga` badges, reused scratch tables in `Gamepad:CollectNodes()` (fixing `nil` comparator ordering), throttled `SyncBridge`, coalesced double bank open/close refreshes, registered `GET_ITEM_INFO_RECEIVED`, removed dead `ns.SearchAllBanks`, and guarded `GetWidth()`/`GetHeight()` fallbacks with `posDim` to prevent first-open layout glitches.

## 0.1.16

- **Grey Out Unavailable Buttons Across Vault, Deposit & Withdraw**:
  - Vault category filters now grey out whenever the current vault/tab has `0` items in that category.
  - Vault utility buttons (*Deposit Matching*, *Deposit Reagents*, *Withdraw Category*, *Sort Bank* via `Engine:NeedsSort()`, *Group*, and *Buy Slot/Tab*) plus Deposit/Withdraw category & quick buttons now desaturate / grey out whenever the bank is closed, no items match, sorting isn't needed, or funds are insufficient.
  - Fixed Classic theme parchment ignoring the **Panel opacity** slider (`SetVertexColor` alpha) and read `ns.VERSION` dynamically from `PadBank.toc`.

## 0.1.15

- **Buttons, Bag Sync, Tooltips & Settings Audit Fixes**:
  - Updated `Compat.IsAnyBagOpen` / `OpenBags` / `CloseBags` / `ToggleBags` to respect `PadBagAPI.IsReplacing()` / `IsEnabled()`, check `ContainerFrame1..6` and cached addon bag frames (instead of scanning `_G` every 0.2s), and fall through cleanly when PadBag is disabled or in Blizzard UI mode.
  - Fixed Classic main bank (`BANK_CONTAINER = -1`) and Reagent Bank (`-3`) item tooltips in Vault and Withdraw tabs via `BankButtonIDToInvSlotID` / `ReagentBankButtonIDToInvSlotID` with hyperlink fallback.
  - Added Prev/Next pagination + MouseWheel to the Alts character list, passed active `filterTabIdx` to Vault Quick Withdraw, chained `autoDepositReagents` after `autoDepositMatching` when both are enabled, and flushed the final bank snapshot before closing the bank (`CloseBank` / `OnBankClosed`).
  - Fixed `HandleBuySlot` and `HandleWarbandGold` tray status updates, 4s arm expiry clearing, and balance validation; added `pendingMove` tracking and item-scoped skip keys to `sort_bank` (plus `printSummary` on native sort); stopped clipping the embedded Settings Reset warning and Vault Withdraw count on `UpdateInputHints()`; aligned `transferInterval` floor to `0.06s` and `panelAlpha` default to `95`; themed Deposit/Withdraw/AltView slot backdrops and relocalized the AltView search placeholder; exposed `PadBankAPI.GetAutoOpenBags` / `SetAutoOpenBags` for two-way sync with PadBag.

## 0.1.14

- **Borderless Cutout Action Icons on Hover (Suite Parity with PadBag)**:
  - Added crisp 64×64 transparent cutout icons (`Media/Actions/withdraw.tga`, `Media/Actions/deposit.tga`) matching PadBag's unified style.
  - Hovering a live bank item in **Vault** or **Withdraw** now displays a borderless 26×26 satchel cutout (Withdraw to bag) beside the pointer and appends the Withdraw action icon to the inspector meta line; hovering a bag item in **Deposit** displays the banker-sacks cutout (Deposit to bank), with guaranteed hide on leave, drag, popup menu, tab switch, gamepad mode, and window hide.

## 0.1.13

- **Themes & Transparent Chrome Rework**:
  - Replaced recursive NineSlice BFS with direct per-window chrome snapshotting so `Transparent` hides `Bg`, `TopTileStreaks`, `TitleBg`, and explicit center fills while preserving and tinting the 8 outer window border slices (restoring Classic parchment/grain/vignettes cleanly at the chosen opacity).
  - Updated `InsetFrameTemplate` panes to hide legacy template borders in non-classic themes and draw crisp 1px pixel-aligned borders with scaled translucent fills.
  - Added dark/transparent drop-shadowed cream ink in `Fonts.lua`, registered all previously hardcoded brown bars/inputs/popups/banners/rules/slots (`itemMenu` stays opaque `popBg`, `utilSort` repaints on refresh, dim slots and Withdraw banner follow the active theme/opacity), and applied theme/opacity updates on startup, `ns.Set`, `ResetDefaults`, and standalone Settings creation.
- **Real Panel Opacity Slider & Settings Spacing**:
  - Replaced the stepper for **Panel opacity** with a real draggable, clickable, scroll-wheel, and gamepad-steppable `Slider` (15–100%, step 5%), widened the **Theme** value pill (`100px`), bumped window height to `512px` (`RIGHT_PANE_W = 286px`), and adjusted row pitches/control sizes for crisp, non-overlapping spacing.

## 0.1.12

- **Transparent Theme: More Robust NineSlice Handling**:
  - The window/pane NineSlice frame is now located recursively (children up to 3 levels deep, not only direct children/properties); non-classic themes hide the center fill of panes while keeping borders, with the whole-NineSlice fallback limited to Transparent.

## 0.1.11

- **Panel Opacity Slider & Transparent Border Fix**:
  - New **Panel opacity** setting (15–100%) exposes the existing `panelAlpha` value and scales pane/window alphas in every theme (previously clamped to a minimum of 50%/80%).
  - NineSlice center detection now also walks child frames and identifies the center fill by its opposite-corner anchors, so window/pane borders survive in the Transparent theme instead of the whole NineSlice disappearing.

## 0.1.10

- **Transparent Theme Fix (pane fills)**:
  - The previous fix only addressed the outer window frame. The inset panes have their **own opaque NineSlice center fill**, which kept the window looking solid in the Transparent theme. Transparent now hides the NineSlice center fill of every pane and window (identified by name or by large geometry, with a whole-NineSlice fallback), restoring it for Classic/Modern/Midnight.

## 0.1.9

- **Transparent Theme Is Transparent Now**:
  - The Transparent theme now also makes the outer window frame translucent: the opaque NineSlice center fill of the main window (and standalone settings window) is hidden in this theme so the world actually shows through, and the pane/row/slot/bar alphas are lowered (pane 0.48 → 0.30). Borders, portrait and close button remain; switching back to any other theme restores the fill.

## 0.1.8

- **Visual Themes (Settings → Theme)**:
  - Added four live-switchable themes shared across the Pad suite: **Classic** (parchment, default), **Modern** (flat dark slate), **Transparent** (semi-transparent dark glass), and **Midnight** (deep navy/violet). Switching repaints panes, rows, slots, bars and section ink instantly — no `/reload` needed.

## 0.1.7

- **Bind Items to the Action Bar**:
  - Added **Bind to Action Bar #N** to the vault Item Menu (`[Y]`), matching Blizzard bags where Triangle/Y on an item puts it on the hotbar, and pressing `[Y]` on a live item in the Deposit or Withdraw tabs now binds it directly.
- **Font Size Setting**:
  - Added **Settings → Font size (75–150%)**, an independent live text-size stepper (Panel scale still sizes the window).
- **Blizzard UI Return Button Fix**:
  - The **PadBank** return button now sits inside the BankFrame title bar instead of floating above the window, and hides automatically when the Blizzard bank closes.

## 0.1.6

- **Item Slot Mouse Hover Highlight**:
  - Added a crisp 2px golden hover border and soft additive icon sheen across Vault / Warband / Reagent Bank slots, Deposit & Withdraw item slots, Alts tab item slots, and bank bag/tab selector buttons so hovered items stand out immediately.
- **Item Menu Popup Layering Fix**:
  - Raised `PadBankItemMenu` to `DIALOG` strata (`SetFixedFrameStrata(true)` + `Raise()`) above its `HIGH` click-outside catcher so `SetToplevel(true)` can never push the menu underneath its catcher.

## 0.1.5

- **Bottom Stats Footer & Top-Bar Vault Toolbar**:
  - Moved all summary statistics (live/offline status dot, vault used/total/free slots, alt totals, version/realm on Settings, free bag slots, and character/Warband gold) out of the top header into the unified bottom footer bar (`self.tray`), with centered transient status/tips and clean full-width progress bar takeover during batch transfers/sorting.
  - Moved the Vault tab single-row Search, Category, and Utility toolbar up into the compact top bar beside the portrait (hidden on Deposit, Withdraw, Alts & Settings) with `620px` minimum width for generous Search bar breathing room and extra vertical space inside the vault grid parchment.

## 0.1.4

- **Pixel-Exact Rounded Selection Highlight & Search Anchor Fix**:
  - Replaced `BackdropTemplate` (`UI-Tooltip-Border`) on the gamepad selection cursor with a pure GPU-anchored `2px` rounded golden frame (`+2px` hug, `3px` smooth rounded corner bevels, subtle amber outer glow) so every vault slot, toolbar icon, profession tile, search box, and settings row is highlighted at its exact real dimensions with zero `BackdropTemplate` size glitches.
  - Fixed Vault toolbar & Alts search box anchors (`TOPLEFT` + `TOPRIGHT`, eliminating vertical squashing next to the `R-Stick` glyph), refreshed `focusGlow` on window resize, and added live `Gamepad:SyncSelection()` re-anchoring after every layout/refresh pass.

## 0.1.3

- **Bank Escape Reopen & Interaction Manager Fix**:
  - Closing the live bank with `Escape` (or `[B]`) now calls `C_PlayerInteractionManager.ClearInteraction(Enum.PlayerInteractionType.Banker)` alongside `C_Bank.CloseBankFrame()` / `CloseBankFrame()` and cleanly dismisses Blizzard's `BankFrame` without taint, plus `PLAYER_INTERACTION_MANAGER_FRAME_SHOW` / `BankFrame:OnShow` reopen guards so talking to the banker again always reopens `PadBank`.
- **Automatic Gamepad vs Keyboard/Mouse Mode Detection**:
  - Fixed `Compat.IsGamepadMode()` false positives when `GamePadEnable` CVar is set while playing with mouse & keyboard; added `InputUtil.IsGamepadUIEnabled` and live `GAME_PAD_ACTIVE_CHANGED` / `INPUT_DEVICE_INTERFACE_TRANSITION` switching (`Panel:OnInputModeChanged`) to cleanly adapt chrome, focus glow, prompt bar, and `[X]` close button.
- **Keyboard & Mouse UX Polish**:
  - Added `Ctrl+F` search focus across Vault, Deposit, Withdraw, and Alts/Global Search, safe `Alt+1..5` tab switching (never steals `WASD` or `1..9` action bars), **Middle-Click** (or `Alt+Right-Click`) on Vault slots to open the Item Actions popup, mouse-wheel paging across Deposit, Withdraw, and Alts lists, native `GameTooltip` hover popups on toolbar/category/bank-tab/profession icon buttons, and contextual MKB hints in the status tray.

## 0.1.2

- **Modal & Loot Window Stacking Fix**:
  - Lowered `PadBankPanel` and `PadBankSettingsWindow` from `DIALOG` to standard `MEDIUM` strata (and `[Y]` item menu to `HIGH`) so `LootFrame`, `StackSplitFrame`, `StaticPopup` confirmations, and `GameMenuFrame` always appear on top of `PadBank`.
  - Added automatic gamepad focus yield on `LOOT_OPENED` / `LOOT_CLOSED` and Blizzard modal overlays so modal popups cleanly receive controller input and return focus to `PadBank` when dismissed.

## 0.1.1

- **Alts Viewer Layout & Focus Fix**:
  - Replaced hardcoded 9-column alt bank grid (and Deposit/Withdraw left grids) with responsive column/row sizing (up to 64 slots/page) and balanced Alts right pane (`248px`) so cached alt items fit cleanly inside the left parchment pane with zero overflow at any window width.
  - Added single-line truncation on the alt header title and fixed stale gamepad selection highlight remaining on hidden character list rows when opening or leaving an alt's cached bank.

## 0.1.0

- Initial release of **PadBank**: gamepad-first unified World of Warcraft bank replacement built on the [PadMail](https://github.com/Ironship/PadMail) architecture with full mouse & keyboard support across Classic Era (`1.15.9`), WoW Forever (`16001`), TBC (`2.5.6`), WotLK (`3.4.5`/`3.80.2`), Cataclysm (`4.4.2`), MoP (`5.5.x`), and Retail (`12.1`–`12.2`).
- **Full Cross-Client Bank Support**: Classic Bank (`BANK_CONTAINER` + bank bags + Reagent Bank), WoW Forever (`16001`) & Retail (`12.1`–`12.2`) Character Bank Tabs (`C_Bank`, with automatic crisp icon fallbacks for default `?` tabs), and Retail Warband / Account Bank with live vault switcher and 4-second double-confirmed Warband gold controls.
- **5-Tab Unified Window & Left Side Tabs**: Baganator-style protruding Left Side Icon Tabs (`Vault | Deposit | Withdraw | Alts | Settings`, cycled with `LB`/`RB`), flush floating gamepad prompt bar, zero-jump locked window sizing across all 5 tabs and category filters, and a one-click **Blizzard UI** switch.
- **Dynamic Vault Grid & Category Grouping**: Shows all bank slots at once (no slot pagination!) with configurable columns (`10–18`), slot size (`30–46px`), and panel scale (`75–135%`), optional **Group by Category** sections, live search, Bank Tab & Category filters (`R-Stick Left/Right`), Selected Item Inspector (with live In Bags / In Bank counts), 1-press Withdraw (`[X]` / right-click), `[Y]` Item Actions popup, **Deposit Matching**, **Deposit Reagents**, **Withdraw Filtered Category**, **Sort & Restack Bank**, and double-confirmed **Buy Bank Slot / Tab**.
- **Lock-Safe 1-Click Batch Transfer Engine**: Waits cleanly on container item locks (`ITEM_LOCK_CHANGED` / `BAG_UPDATE_DELAYED`) and verifies partial-stack merges so one click moves an entire category or profession batch reliably without needing repeated clicks.
- **Dedicated Deposit & Symmetric Withdraw Tabs**: Live bag & vault item browsers with 1-click/1-press transfers, Quick Category batch buttons with live item counts, and compact **`5x2` Deposit / Withdraw by Profession** icon tiles (all 9 professions) with Warband soulbound safety filtering.
- **Offline Bank Cache & Cross-Alt Search**: Open `/pbank` anywhere in the world to browse your Character or Warband bank offline, inspect any realm alt's bank (full WoW Forever two-word name support), and search across all characters' banks at once.
- **PadBag Synergy, Smart Docking & 12 Locales**: Viewport-aware side-by-side centering alongside [PadBag](https://github.com/Ironship/PadBag), seamless `LT`/`RT`/`R3` gamepad Bag Focus switching, rounded golden focus highlights, ConsolePort & `ClassicConsoleGamepadUI` OSK compatibility, and full translations for all 12 WoW client locales.
