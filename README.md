# WoE (WoW Edit Mode)

Retail / Forever-style UI **Edit Mode** for **World of Warcraft 3.3.5a (WotLK)**.

## Features
- **Interactive Edit Mode:** Move frames with grid snapping, center guidelines, scale (40%–200%), opacity, hide/show, and pixel nudging.
- **Group & Individual Moving:** Move the entire bottom cluster (Action Bar 1, Bottom Left/Right Bars, Bag Bar, Micro Menu, XP/Rep Bars), Party Frames (1–4), Unit/Cast Frames, and **Chat Frame (`ChatFrame1`)** together **or** separately without position jumps.
- **Hide Bar Artwork:** Automatically hides Blizzard's bottom stone bar textures, gryphons, and stance/pet backgrounds (toggleable anytime).
- **Multiple Layouts:** Create, duplicate, rename, delete, reset, and switch between saved profiles.
- **Export / Import:** Safe pure-Lua Base64 sharing strings (`!WoE1!...`) with checksum verification.
- **Quick Access:** Minimap button, `ESC → Interface → AddOns → WoE (Edit Mode)`, optional ESC menu button, and `/woe` commands.
- **Auto Updater:** Run `Update_WoE.bat` to pull the latest version from GitHub while preserving your config and `SavedVariables`.

## Installation
1. Download or clone this repository into:
   ```text
   World of Warcraft\Interface\AddOns\WoE
   ```
2. Ensure `WoE.toc` is directly inside `AddOns\WoE\WoE.toc`.
3. Launch WoW 3.3.5a and enable **WoE (WoW Edit Mode)** in the AddOns list.

## Slash Commands
| Command | Action |
| --- | --- |
| `/woe` | Toggle Edit Mode |
| `/woe config` | Open settings panel |
| `/woe layout <name>` | Switch active layout |
| `/woe group` | Toggle bottom bar Group / Individual mode |
| `/woe hideart` | Toggle bottom bar background & gryphons |
| `/woe export` / `/woe import` | Export or import layout strings |
| `/woe version` | Check installed version & update status |
| `/woe minimap` | Toggle minimap button |
| `/woe reset` | Reset active layout to defaults |

## Updating
Double-click `Update_WoE.bat` inside the `WoE` folder, then run `/reload` in-game.

## Author & Contact
- **Copyright:** © 2026 **palozhen**. All rights reserved.
- **Discord:** `palozhen`
- **Telegram:** `@palozhen_0`
