# PadBank

Gamepad-first World of Warcraft unified bank replacement addon with full mouse & keyboard support — built for **WoW Forever (`16001`)**, **Classic Era (`1.15.9`)**, **TBC Anniversary (`2.5.6`)**, **WotLK Classic (`3.4.5` / `3.80.2`)**, **Cataclysm Classic (`4.4.2`)**, **MoP Classic (`5.5.0` / `5.5.4`)**, and **Retail (`12.1.5` / `12.1.7` / `12.2.0`)**. Version `0.1.17` (GPL-3.0).

Part of the **Pad Suite**: **[PadBag](https://github.com/Ironship/PadBag)** · **[PadMail](https://github.com/Ironship/PadMail)** · **[PadBank](https://github.com/Ironship/PadBank)** · **[ClassicConsoleGamepadUI](https://github.com/Ironship/ClassicConsoleGamepadUI)**.

> **Note:** Supports Classic bank bags, Reagent Bank, WoW Forever & Retail Character Bank Tabs (`C_Bank`), and Retail Warband Bank. **Guild Bank is not supported.**

## Features

- **Unified Bank Window & 4 Left Side Tabs** — Replaces Blizzard's default `BankFrame` with a native WoW-styled window featuring protruding Left Side Icon Tabs (`Vault | Transfer | Alts | Settings`, cycled with `LB`/`RB`), fixed window sizing across tabs and filters, Blizzard Options → AddOns launcher, Addon Compartment click, and a one-click **Blizzard UI** switch.
- **Scrollable Vault Grid & Sticky Bank Tab Bar** — Compact top bar with live search (tokens: `boe`, `soulbound`/`bop`, `reagent`/`trade`, `gear`, `junk`), 5 category icon pills (`All`, `Gear`, `Use`, `Trade`, `Quest`), and auto-dimmed utility buttons (`Match`, `Reagents`, `Withdraw Filtered`, `Sort`, `Group`, conditional `Buy Slot/Tab`, conditional `Warband`). Sticky Bank Tab filter bar sits above a **scrollable Vault grid** (mouse-wheel, D-Pad auto-scroll, `R-Stick` vertical scroll, `10–18` columns, `30–46px` slots, optional **Group by Category**).
- **Selected Item Inspector, Hover Icons & Item Actions Menu** — Full-width bottom Inspector shows item quality, subtype/iLvl, live `Bags: X | Bank: Y` counts, and tab/slot location. Borderless `26×26` cutout hover icons (`withdraw`/`deposit`) appear in mouse & keyboard mode. Press `[Y]` / `Middle-Click` / `Alt+Right-Click` for the right-docked Item Actions Menu (**Withdraw Stack**, **Withdraw 1**, **Withdraw Half**, **Bind to Action Bar**, **Link in Chat**, and MKB **Dress Up**).
- **Unified Transfer Tab (`→ Deposit` | `← Withdraw`)** — Segmented direction toggle (`[Y]` flips direction), `9×5` paged live grid, **Container Target Strip** (`Vault` / `Reagent` / `Warband`), 4 Quick Category batches (**Deposit:** `Trade`, `BoE Gear`, `Consumables`, `Soulbound`; **Withdraw:** `Trade`, `BoE Gear`, `Consumables`, `Quest`), `5×2` **9-profession icon tiles**, bottom Quick Pull (`Reagents` / `Soulbound`) or `Match` / `Reagents`, and 4-second double-confirmed Warband Gold controls (`+10g`, `+100g`, `+1000g`, `-10g`, `-100g`).
- **Lock-Safe Batch Engine & Auto-Deposit Chaining** — Waits cleanly for WoW item locks and stack merges (`keepFreeSlots` `0–16`, `transferInterval` `0.06–0.40s` with `0.16s` Warband floor), sorts via `Category`, `Quality`, or Blizzard native sort, guards Warband against soulbound items, and chains `autoDepositMatching` → `autoDepositReagents` automatically on bank open when both are enabled.
- **Offline Bank Viewer & Cross-Source Global Search** — Open `/pbank` anywhere in the world to inspect your cached bank, browse **All Characters (Unified)**, optional **Warband** row, or individual realm alts (supports WoW Forever `First Surname` names), and search across **Banks (`PadBank`) + Bags (`PadBag`) + Incoming Mail (`PadMail`)** with `Unify chars`, corner source badges, Source Legend, and `Shift+Click` chat links.
- **Themes, Typography & Pad Suite Synergy** — 4 live themes (Classic, Modern, Transparent, Midnight), opacity slider (`15–100%`), panel scale (`75–135%`), independent font size (`75–150%`), 5s double-confirm Reset (keeps cached banks/Warband), two-way `autoOpenBags` sync with **PadBag**, bag detection (`PadBag`, Blizzard, `Baganator`, `Bagnon`, `Combuctor`, `ElvUI`, `BetterBags`), side-by-side viewport docking, **ConsolePort** cursor registration, and **ClassicConsoleGamepadUI** on-screen keyboard yielding.
- **11 Translation Tables (14 WoW Locale Codes)** — `enUS`/`enGB`, `plPL`, `deDE`, `frFR`, `esES`/`esMX`, `ptBR`/`ptPT`, `itIT`, `ruRU`, `koKR`, `zhCN`, and `zhTW` with live switching and CJK font probing.

## Controls (Gamepad & Mouse)

- **D-Pad / Left Stick:** 2D spatial navigation with horizontal row wrap & vertical wrap
- **`A` (`PAD1`):** Activate / move / deposit / withdraw / inspect alt / step option
- **`B` (`PAD2`):** Layered back (clear EditBox → close menu → clear cursor → stop batch → clear filters → exit alt view → close bank)
- **`X` (`PAD3`):** Vault: Withdraw focused slot (else Deposit Matching) · Transfer: Deposit/Withdraw focused slot (else Reagents)
- **`Y` (`PAD4`):** Vault: Open Item Menu (else Sort) · Transfer: Bind to Action Bar / flip Deposit ↔ Withdraw
- **`LB` / `RB`:** Cycle the 4 side tabs
- **`LT` / `RT` / `R3`:** Toggle bags & switch gamepad focus between Bank and Bags
- **`L3`:** Quick zone jump (grid ↔ topBar/tabBar, or left ↔ right pane)
- **`R-Stick`:** Vault: Left/Right cycles categories & toolbar utilities, Up/Down scrolls grid `±64px` · Transfer/Alts: pages lists & grids
- **Mouse extras:** `Right-Click` withdraw, `Middle-Click`/`Alt+Right-Click` Item Menu, `Shift+Click` link / split stack, `Ctrl+Click` Dress Up, drag-and-drop, `MouseWheel` scroll/page, `Esc` close.

## Commands

- `/pbank` or `/padbank` (`show`, `toggle`) — Open PadBank (live at banker, offline cache elsewhere)
- `/pbank settings` (`config`, `opt`) — Open Settings
- `/pbank restack` (`match`) — Deposit items matching existing bank contents *(live bank)*
- `/pbank deposit` (`reagents`) — Deposit reagents *(live bank)*
- `/pbank sort` — Sort & restack bank *(live bank)*
- `/pbank blizzard` (`classic`) — Switch to Blizzard's default `BankFrame` for this visit *(live bank)*
- `/pbank stop` — Stop active batch transfer/sort
- `/pbank pad` — Print live gamepad binding diagnostics

## Supported Versions

Classic Era `1.15.9` (`11509`), WoW Forever (`16001`), TBC Anniversary `2.5.6` (`20506`), WotLK Classic `3.4.5`/`3.80.2` (`30405`, `38002`), Cataclysm Classic `4.4.2` (`40402`), MoP Classic `5.5.0`/`5.5.4` (`50500`, `50504`), Retail `12.1.5`/`12.1.7`/`12.2.0` (`120105`, `120107`, `120200`).

GPL-3.0 licence. Source & issues: [github.com/Ironship/PadBank](https://github.com/Ironship/PadBank)
