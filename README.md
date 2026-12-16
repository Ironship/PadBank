# PadBank

Gamepad-first World of Warcraft unified bank replacement addon built on the [PadMail](https://github.com/Ironship/PadMail) architecture, with full mouse & keyboard support (WoW Forever `16001`, Classic Era `1.15.9`, TBC Anniversary `2.5.6`, WotLK Classic `3.4.5`/`3.80.2`, Cataclysm `4.4.2`, MoP `5.5.x`, and Retail `12.1`–`12.2`).

Part of the **Pad Suite**: **[PadMail](https://github.com/Ironship/PadMail)** · **[PadBag](https://github.com/Ironship/PadBag)** · **[PadBank](https://github.com/Ironship/PadBank)**.

## Features

- **Unified Cross-Client Bank Replacement** — Replaces Blizzard's default BankFrame with a native WoW-styled window featuring Baganator-style protruding Left Side Icon Tabs (`Vault | Deposit | Withdraw | Alts | Settings`, cycled with `LB`/`RB`), zero-jump fixed window sizing across all tabs and filters, and a one-click **Blizzard UI** toggle. Supports Classic bank bags, Reagent Bank, WoW Forever & Retail Character Bank Tabs (`C_Bank`), and Retail Warband Bank.
- **Dynamic Vault Grid & Instant Withdraw** — Displays all bank slots at once (no slot pagination) with configurable columns (`10–18`), slot size (`30–46px`), panel scale (`75–135%`), four live **Themes** (Classic parchment, Modern flat slate, Transparent glass, Midnight navy) with a `15–100%` panel opacity slider, optional **Group by Category** sections, live search, Bank Tab & Category filters (`R-Stick Left/Right`), Selected Item Inspector (with live In Bags / In Bank counts), 1-press Withdraw (`[X]` / right-click), and `[Y]` Item Actions (Withdraw Stack, Withdraw 1, Split Half, Bind to Action Bar, Link to Chat, Dress Up).
- **Lock-Safe 1-Click Batch Engine** — **Deposit Matching (Restack)**, **Deposit Reagents**, **Withdraw Filtered Category**, **Sort & Restack Bank**, and double-confirmed **Buy Bank Slot / Tab** — waits cleanly for WoW item locks and stack merges so one click moves the whole batch smoothly.
- **Dedicated Deposit & Withdraw Tabs** — Browse your live bags (Deposit) or live vault (Withdraw) right inside PadBank for 1-click transfers, run icon-first Quick Category batches with live item count badges (**Trade**, **BoE Gear**, **Consumables**, **Soulbound** / **Quest**), or use the compact `5x2` **Deposit / Withdraw by Profession** icon tiles (all 9 professions). Automatically skips soulbound items for Warband Bank and includes 4-second double-confirmed Warband Gold controls (`+10g`, `+100g`, `+1000g`, `-10g`, `-100g`).
- **Offline Bank Viewer & Cross-Alt Search** — Open `/pbank` anywhere in the world to inspect your cached bank, browse any realm alt's bank (full WoW Forever `First Surname` two-word name support), and search for any item across all characters' banks at once.
- **PadBag & PadMail Synergy** — Exposes `PadBankAPI` for instant right-click / `[X]` bag deposits from [PadBag](https://github.com/Ironship/PadBag), auto-opens bags at the banker, docks cleanly side-by-side inside the viewport with zero overlap, and switches gamepad focus between Bank and Bags with `LT`/`RT`/`R3`.
- **All 12 WoW Locales** — Full translations for English (`enUS`/`enGB`), Polish (`plPL`), German (`deDE`), French (`frFR`), Spanish (`esES`/`esMX`), Portuguese (`ptBR`/`ptPT`), Italian (`itIT`), Russian (`ruRU`), Korean (`koKR`), Simplified Chinese (`zhCN`), and Traditional Chinese (`zhTW`) with live language switching.

## Commands

- `/pbank` or `/padbank` — Open PadBank (live at Banker, or Offline Bank Cache anywhere)
- `/pbank settings` — Open Settings
- `/pbank restack` — Deposit items matching existing bank contents
- `/pbank deposit` — Deposit reagents & trade goods
- `/pbank sort` — Sort & restack bank
- `/pbank blizzard` — Switch to Blizzard's default BankFrame for this visit
- `/pbank stop` — Stop active batch transfer/sort
- `/pbank pad` — Print live gamepad binding diagnostics
