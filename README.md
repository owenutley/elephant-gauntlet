# Elephant Gauntlet

Top-down ship-defense action game built with Godot 4.7.

## How It Plays
- **Setting:** You are an elephant aboard a sailing ship, defending the **Shipping Order** cargo on deck across **10 progressive voyages**.
- **Abilities:**
  - **Water Attack (Left Click / `J`):** Blast water bolts from your trunk to damage and knock back boarders. Uses Water Pressure (recharges automatically).
  - **Invulnerable Dash (Right Click / `Space` / `Shift`):** Surge across the deck with brief invulnerability frames to dodge projectiles and melee attacks.
- **Opponents:** Four animal archetypes combining **Melee vs. Projectile** and **Target Ship vs. Target Elephant**:
  - **Deck Rusher** (Melee → Shipping Order)
  - **Brawler** (Melee → Elephant)
  - **Bombardier** (Projectile → Shipping Order)
  - **Skirmisher** (Projectile → Elephant)
- **Permanent Progression:**
  - **Elephant Level & XP:** Earned from defeating enemies and completing voyages, and **kept even if you lose a round**. Leveling up permanently boosts max HP, water damage, and dash cooldown.
  - **Currency (Coins):** Small drops per enemy destroyed, with the largest payouts awarded for completing shipping objectives.

## Controls
- **Move:** `WASD` or Arrow Keys (or left virtual stick on touch devices)
- **Aim:** Mouse cursor (or right virtual stick on touch devices)
- **Water Attack:** Left Click or `J`
- **Invulnerable Dash:** Right Click, `Space`, or `Shift`
- **Pause / Back:** `Esc`

## Project Layout
- `scripts/game.gd` – Autoload `Game`: persistent XP/level, currency, objective unlocks, settings, and scene fades
- `scripts/objectives.gd` – 10 progressive shipping objectives
- `scripts/ui/game_theme.gd` – Consistent nautical UI palette and control builders
- `scripts/ui/settings_panel.gd` – Reusable Settings page (audio, fullscreen, touch controls, reset save)
- `scenes/menu.tscn`, `scripts/menu.gd` – Main Menu, Voyage Select (1–10), and Settings
- `scenes/ship_game.tscn`, `scripts/ship_game.gd` – Sailing deck, elephant controller, water attack, dash, and animal AI
- `scripts/ship_hud.gd` – Consistent HUD, pause menu, end-of-round summary, and touch joysticks
- `tests/smoke_test.gd` – Headless verification script

## Running Smoke Tests
```powershell
godot --headless --path . -s res://tests/smoke_test.gd
```
