# Elephant Gauntlet — Game & Balance Guide

A human-friendly reference for everything in **Elephant Gauntlet**: waves, enemies, elephant leveling, shop items, and where to edit each part of the game.

**Quick Jump:**
[How the Game Flows](#1-how-the-game-flows) ·
[Elephant Stats & Leveling](#2-elephant-stats--leveling) ·
[Shop Items & Gear](#3-shop-items--gear) ·
[Shipping Defenses](#4-shipping-defenses) ·
[Enemies](#5-enemies) ·
[Waves & Game Modes](#6-waves--game-modes) ·
[Deck Layout & Controls](#7-deck-layout--controls) ·
[File Map](#8-file-map)

---

## 1. How the Game Flows

- **Main Menu** → **Play** opens a 3-tab hub:
  - **Battles:** Choose between **Shipping Valuables** (10 levels), **Endless Practice**, or **Search for Power** (3 XP trials).
  - **Shopping:** Buy new attacks, dashes, wearable gear, and ship defenses using Coins.
  - **Loadout:** Equip or unequip anything you own while viewing your elephant's live preview and stats.
- **Settings** (from Main Menu or Pause): Volume sliders, Fullscreen, Touch Controls (`Auto` / `On` / `Off`), Controls info, and Save Reset.

---

## 2. Elephant Stats & Leveling

> **Where to edit:** `scripts/game.gd`

Experience (XP) is **permanent**—you keep every point of XP and every Coin even if you lose a round.

### Level-Up Rules (Base Elephant, No Gear)
- **Starting Level:** `Lv. 0`
- **XP needed per level:** `100 × 1.2^lvl` (truncated) — starts at `100` for Lv. 0 → 1.
- **Max HP:** `100 × 1.1^lvl` (truncated) — starts at `100`.
- **Base Water Damage:** `10 × 1.1^lvl` (truncated) — starts at `10`.
- **Dash Cooldown:** Starts at `1.25s`, gets `0.05s` faster every **5 levels** (`1.25 - 0.05 × (lvl // 5)`), down to a `0.55s` base minimum.
- **Move Speed:** `215` px/s (only changed by gear).
- **Water Capacity & Regen:** `100` max water, refills at `26/sec` when not firing.

| Elephant Level | XP Needed for Next | Base Max HP | Base Water Damage | Base Dash Cooldown |
| :---: | :---: | :---: | :---: | :---: |
| **Lv. 0** | 100 XP | 100 | 10 | 1.25s |
| **Lv. 1** | 120 XP | 110 | 11 | 1.25s |
| **Lv. 2** | 144 XP | 121 | 12 | 1.25s |
| **Lv. 5** | 248 XP | 161 | 16 | 1.20s |
| **Lv. 10** | 619 XP | 259 | 25 | 1.15s |

---

## 3. Shop Items & Gear

> **Where to edit:** `scripts/shop_catalog.gd`

### Primary Attacks *(Replaces Water Gun)*
You start with **Water Gun** unlocked and equipped.

- **Water Gun** *(Default — Free)*
  - Fast single shots (`0.14s` between shots), `1.0×` damage, `7.5` water per shot.
  - Bolt speed `580`, size `7`, knockback `175`, no pierce.
- **Pressure Cannon** *(80 Coins)*
  - Slow, heavy cannonball (`0.42s` between shots), `2.1×` damage, `18` water per shot.
  - Bolt speed `640`, size `11`, huge knockback `340`, **pierces 1 extra enemy**.
- **Tidal Spread** *(120 Coins)*
  - Fires **3 bolts** in an `18°` fan (`0.26s` between shots), `0.78×` damage per bolt, `14` water per shot.
  - Bolt speed `540`, size `6.5`, knockback `150`, no pierce.

### Dash Abilities *(Replaces Invulnerable Dash)*
All dashes make you **completely invulnerable** while dashing. You start with **Invulnerable Dash**.

- **Invulnerable Dash** *(Default — Free)*
  - Speed `600` for `0.25s`, normal cooldown (`1.0×`).
- **Splash Slam Dash** *(100 Coins)*
  - Speed `580` for `0.25s`, slightly longer cooldown (`1.05×`).
  - **On arrival:** Unleashes a `95 px` water ring dealing `18` damage and `290` knockback to nearby enemies.
- **Jetstream Dash** *(140 Coins)*
  - Speed `760` for `0.28s`, **25% faster cooldown** (`0.75×`).

### Wearable Equipment *(1 per slot: Head, Body, Trunk)*

| Item | Slot | Cost | Stat Boosts |
| :--- | :---: | :---: | :--- |
| **Sailor Cap** | Head | 50 | `+20` Max HP, `+10%` Move Speed |
| **Brass Helmet** | Head | 130 | `+50` Max HP, `-10%` Dash Cooldown |
| **Canvas Saddle** | Body | 60 | `+25` Max HP, `+25%` Water Regen |
| **Ironclad Barding** | Body | 150 | `+65` Max HP, `+4` Attack Damage |
| **Copper Nozzle** | Trunk | 70 | `+5` Attack Damage |
| **Gale Valve** | Trunk | 140 | `+3` Attack Damage, `+35%` Water Regen |

---

## 4. Shipping Defenses

> **Where to edit:** `scripts/shop_catalog.gd` (costs/tiers) & `scripts/game.gd` (bonuses)

Each defense has **3 upgrade tiers** that permanently protect your Shipping Order:

| Upgrade | Tier 1 / 2 / 3 Cost | Effect Per Tier | Maxed (Tier 3) Total |
| :--- | :---: | :--- | :--- |
| **Reinforced Crates** | 60 / 110 / 180 | `+35` Order Max HP | `+105` Order Max HP |
| **Spiked Barricade** | 75 / 130 / 200 | `-15%` Order damage taken + `6` melee thorns | `-45%` damage taken + `18` thorns |
| **Deck Swabbers** | 80 / 140 / 220 | Repairs `+15` Order HP between waves | Repairs `+45` Order HP between waves |

---

## 5. Enemies

> **Where to edit:** `spawn_enemy()` and `_update_enemies()` in `scripts/ship_game.gd`

Enemies come in a **2 × 2 mix** (Melee vs. Ranged, targeting the Shipping Order vs. the Elephant):

| Enemy | Style & Target | HP | Speed | Damage & Rate | Reward | Behavior |
| :--- | :--- | :---: | :---: | :---: | :---: | :--- |
| **Deck Rusher** | Melee → **Order** | 28 | 115 | `10` every `1.0s` | 3 Coins, 10 XP | Runs straight to the cargo crates and hits them. |
| **Brawler** | Melee → **Elephant** | 45 | 95 | `14` every `1.1s` | 4 Coins, 12 XP | Chases you directly and swings up close. |
| **Bombardier** | Ranged → **Order** | 32 | 80 | `10` every `2.0s` | 5 Coins, 15 XP | Stops `230–320 px` from cargo, strafes, and lobs shots. |
| **Skirmisher** | Ranged → **Elephant** | 34 | 105 | `12` every `1.75s` | 5 Coins, 15 XP | Keeps `210–290 px` from you, strafes, and shoots. |

*Enemy projectiles move at `270` px/s and are blocked by the mast and walls. All enemies board from the right side of the ship.*

### Higher-Power (Elite) Variants *(Black Ring)*
Each of the 4 enemies also has a stronger **Elite** version marked by a **black ring** around it:
- **Stats:** **2× HP** and **2× Damage**; all other stats (speed, attack rate, radius, coins, XP) stay the same.
- **IDs:** `elite_rusher` (56 HP, 20 dmg), `elite_brawler` (90 HP, 28 dmg), `elite_bombardier` (64 HP, 20 dmg), `elite_skirmisher` (68 HP, 24 dmg).
- **Where they appear:** Shipping Valuables Levels 6–10, Search for Power Trials 2–3, and Endless Practice Wave 4+.

---

## 6. Waves & Game Modes

> **Where to edit:** `scripts/objectives.gd`

### A. Shipping Valuables (The 10 Main Levels)

| Level | Name | Waves | Enemies Per Wave | Spawn Gap | Order HP | Clear Reward | Enemy Mix |
| :---: | :--- | :---: | :--- | :---: | :---: | :--- | :--- |
| **1** | Calm Harbor Run | 2 | 4, 6 | 1.65s | 120 | 40 Coins, 35 XP | 70% Rusher, 30% Brawler |
| **2** | Spice Route | 3 | 5, 7, 9 | 1.50s | 120 | 65 Coins, 50 XP | 50% Rusher, 50% Brawler |
| **3** | Pelican Straits | 3 | 6, 8, 10 | 1.40s | 130 | 90 Coins, 65 XP | 40% Rusher, 30% Brawler, 30% Bombardier |
| **4** | Cobra Reef | 3 | 7, 10, 13 | 1.32s | 130 | 120 Coins, 85 XP | 35% Rusher, 25% Brawler, 15% Bombardier, 25% Skirmisher |
| **5** | Merchant's Crossing | 4 | 7, 10, 13, 16 | 1.25s | 140 | 160 Coins, 110 XP | 30% Rusher, 25% Brawler, 25% Bombardier, 20% Skirmisher |
| **6** | Gale Force | 4 | 8, 11, 14, 17 | 1.15s | 140 | 200 Coins, 135 XP | 25% Rusher, 20% Brawler, 30% Bombardier, 25% Skirmisher |
| **7** | Corsair Channel | 5 | 8, 11, 14, 17, 20 | 1.08s | 150 | 250 Coins, 165 XP | 30% Rusher, 35% Brawler, 15% Bombardier, 20% Skirmisher |
| **8** | Sunken Atoll | 5 | 9, 12, 15, 18, 21 | 1.00s | 150 | 310 Coins, 200 XP | 25% each (all 4 types equal) |
| **9** | Tempest Run | 6 | 10, 13, 16, 19, 22, 25 | 0.92s | 160 | 380 Coins, 240 XP | 30% Rusher, 20% Brawler, 30% Bombardier, 20% Skirmisher |
| **10** | Royal Charter | 6 | 12, 16, 20, 24, 28, 32 | 0.85s | 180 | 500 Coins, 320 XP | 25% each (all 4 types equal) |

### B. Endless Practice
- **Order Base HP:** `140` (plus Reinforced Crates)
- **Enemies per wave:** Starts at `5` on Wave 1, adds `+2` every wave (`5, 7, 9, 11, 13...`).
- **Spawn speed:** Starts at `1.55s` and speeds up by `0.06s` per wave (down to `0.65s`).
- **When enemies unlock:**
  - **Wave 1:** Rushers & Brawlers only.
  - **Wave 2+:** Bombardiers join in.
  - **Wave 3+:** Skirmishers join in (all 4 enemy types active).

### C. Search for Power (XP Farming Trials)

| Trial | Name | Waves | Enemies Per Wave | Spawn Gap | Order HP | XP Multiplier | Clear Reward |
| :---: | :--- | :---: | :--- | :---: | :---: | :---: | :--- |
| **1** | Tidal Awakening | 2 | 6, 9 | 1.25s | 140 | **2.0× XP/kill** | 30 Coins, 140 XP |
| **2** | Stormbreaker Gauntlet | 3 | 8, 11, 14 | 1.05s | 150 | **2.0× XP/kill** | 55 Coins, 260 XP |
| **3** | Abyssal Mastery | 4 | 10, 14, 18, 22 | 0.90s | 160 | **2.5× XP/kill** | 90 Coins, 420 XP |

---

## 7. Deck Layout & Controls

- **Ship Deck Grid (`stages/*.json` + `scripts/ship_game.gd`):**
  - Default `24 × 12` grid at `40 px` per cell (`960 × 480 px` deck centered in `1280 × 720`).
  - `player`: `{x, y}` elephant spawn cell.
  - `cargo` *(or `targets`)*: list of `{x, y}` cells for the Shipping Order crates.
  - `walls`: solid ship fixtures (masts, hatches) that block movement and projectiles.
  - `blocks`: destructible deck crates (`{x, y, hp}`) that block movement/shots until broken.
  - `spawners` *(or `portals`)*: `{x, y}` boarding points where enemies enter.
- **Controls (`project.godot`):**
  - **Move:** `WASD` or Arrow Keys (left stick on touch)
  - **Aim:** Mouse (right stick on touch)
  - **Attack:** Left Click or `J`
  - **Dash:** Right Click, `Space`, or `Shift` (`DASH` button on touch)
  - **Pause / Back:** `Esc`

---

## 8. File Map

| File | What It Does |
| :--- | :--- |
| `scripts/objectives.gd` | Wave counts, spawn speeds, rewards, and enemy weights for all 3 Battle modes |
| `scripts/shop_catalog.gd` | All Attacks, Dashes, Wearable Equipment, and Shipping Defenses |
| `scripts/game.gd` | Leveling math, stat totals, buying/equipping, and save/load (`user://elephant_gauntlet.cfg`) |
| `scripts/ship_game.gd` | Gameplay loop, deck bounds, enemy stats & AI, projectiles, and drawing |
| `scripts/ship_hud.gd` | In-game HP/Water/Dash bars, wave banners, pause menu, and end-of-round summary |
| `scripts/menu.gd` | Main Menu and the 3-tab hub (**Battles**, **Shopping**, **Loadout**) |
| `scripts/ui/shop_panel.gd` | Shopping & Loadout UI with live Elephant Preview and Stats sidebar |
| `scripts/ui/game_theme.gd` | Colors, borders, and button/panel styles shared across all screens |
| `scripts/ui/settings_panel.gd` | Volume, Fullscreen, Touch Controls, and Reset Save |
| `tests/smoke_test.gd` | Automated test script (`godot --headless --path . -s res://tests/smoke_test.gd`) |
| `stages/` | JSON `24 × 12` deck layouts (`stage_1.json`, `stage_2.json`, `stage_3.json`) |
| `assets/` | Key art images (`key_art_16bit.jpg`, `key_art_8bit_arcade.jpg`, `key_art_ram_arcade.jpg`) |
