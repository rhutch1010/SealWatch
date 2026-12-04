# SealWatch

A lightweight **World of Warcraft: Forever** (`Interface: 16001`) addon for Paladins that tracks your active **Seal** and **Unsealed Wrath Echo stacks** cleanly around the center of your screen.

## Features

- **Active Seal Icon (Left):** Shows your currently active Paladin Seal with default WoW cooldown swipe & remaining duration timer.
- **No Seal Combat Warning:** Displays a pulsing red **NO SEAL** alert on the left icon if you are in combat without an active Seal.
- **Echo Stacks Icon (Right):** Displays your stored **Unsealed Wrath** Echo icon, stack count (`1`–`3`), and remaining duration timer.
- **3-Stack Swap Glow:** Automatically lights up with a pulsing golden glow when you hit **3 Echo stacks** so you know it's time to switch Seals and consume them.
- **Combat-Only by Default:** Stays hidden out of combat to keep your screen clean (configurable in Options).
- **Draggable, Resizable & Symmetrical:** Unlock to drag each icon independently, resize via corner grip, scroll wheel, or slider, and click **Align Icons** to mirror Echo Stacks evenly opposite your Active Seal.
- **Minimap Button:** Left-click for Settings, right-click to unlock/lock, Shift + Left-click for preview, drag around the rim.

## Slash Commands

| Command | Action |
|---|---|
| `/seal` or `/sealwatch` | Open the SealWatch Options panel |
| `/seal unlock` | Unlock icons to drag & resize (right-click an icon to lock) |
| `/seal lock` | Lock icons in place |
| `/seal align` | Align & mirror Echo Stacks to Active Seal |
| `/seal size <28-128>` | Set icon size in pixels (default: `56`) |
| `/seal test` | Preview active Seal + 3-stack glowing Echo |
| `/seal test noseal` | Preview the in-combat No Seal warning |
| `/seal minimap` | Toggle the minimap button |
| `/seal reset` | Reset icon positions and size to defaults |
| `/seal debug` | Print your active player buffs & Spell IDs to chat |

## Local Testing (Windows)

Double-click `deploy.bat` (or run `.\scripts\deploy.ps1` from PowerShell), then restart WoW on first install (or type `/reload` for updates).

## Publishing to CurseForge

See [PUBLISHING.md](PUBLISHING.md) for the step-by-step guide to creating your CurseForge project and enabling automated GitHub releases.
