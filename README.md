# Dungeon Tele Sync (DTS)

**Coordinate dungeon teleport spells across your party members in real-time!**

## Overview

Dungeon Tele Sync is a World of Warcraft addon that helps coordinate dungeon teleportation spells within your party or raid group. It provides a clean, intuitive tracker that shows who has cast teleports, their cooldown status, and spell availability - ensuring everyone gets to the dungeon efficiently.

## Features

### Real-Time Tracking
- **Live Teleport Monitoring**: Automatically detects when party members cast dungeon teleport spells
- **Cooldown Synchronization**: Shows real-time cooldown timers for all group members
- **Cast Progress Bars**: Displays casting progress when players are channeling teleport spells
- **Spell Availability**: Shows which players have learned specific teleport spells

### Smart User Interface
- **Compact Tracker Window**: Clean, moveable interface that doesn't clutter your screen
- **Role Icons**: Displays tank/healer/DPS icons next to player names
- **Class Colors**: Player names appear in their respective class colors
- **Interactive Spell Icons**: Click on spell icons in the tracker to cast the same teleport
- **Auto-Hide**: Automatically hides when all players reach the dungeon instance

### Comprehensive Spell Support
Supports teleport spells from all expansions:
- **Cataclysm**: Vortex Pinnacle, Throne of the Tides, Grim Batol
- **Mists of Pandaria**: All dungeon teleports including Temple of Jade Serpent, Stormstout Brewery
- **Warlords of Draenor**: Complete Draenor dungeon collection
- **Legion**: Darkheart Thicket, Black Rook Hold, Halls of Valor, and more
- **Battle for Azeroth**: Atal'Dazar, Freehold, MOTHERLODE!!, Waycrest Manor
- **Shadowlands**: Mists of Tirna Scithe, Necrotic Wake, De Other Side, and all others
- **Dragonflight**: Ruby Life Pools, Azure Vault, Algeth'ar Academy, and season dungeons
- **The War Within**: Latest dungeons including Priory of Sacred Flame, The Rookery, Stonevault

## How It Works

1. **Automatic Detection**: The addon monitors combat logs to detect teleport spell usage
2. **Group Communication**: Shares spell usage and cooldown data with other addon users in your group
3. **Status Updates**: Provides real-time updates on who's ready, on cooldown, or doesn't have the spell
4. **Smart Display**: Only shows the tracker when there's actual teleport activity

## Usage

### Basic Operation
- The addon works automatically once installed - no configuration needed
- When someone in your group casts a dungeon teleport, the tracker appears
- The tracker shows all group members and their teleport status

### Slash Commands
- `/dts` or `/dungeontele` - Show help commands
- `/dts show` - Manually show the tracker
- `/dts hide` - Hide the tracker
- `/dts clear` - Clear all tracking data
- `/dts test` - Show a test message

### Tracker Interface
- **Clear Button**: Clears all tracking data (top-left of tracker)
- **Close Button**: Hides the tracker (top-right)
- **Drag to Move**: Click and drag the title bar to reposition
- **Click Spell Icons**: Cast the same teleport spell (if you know it)

## Status Indicators

The tracker shows various status messages for each player:
- **"Spell Name - Ready"** (Green): Player can cast the teleport now
- **"Spell Name (Xm Ys)"** (Orange): Player's spell is on cooldown
- **"Spell Name - Not learned"** (Gray): Player doesn't know this teleport
- **"Spell Name - Cannot use here"** (Orange): Spell can't be used in current location
- **"Spell Name - Not enough mana"** (Blue): Player lacks mana to cast
- **"Casting Spell Name"** (Cast bar): Player is currently casting

## Installation

1. Download the addon
2. Extract to your `World of Warcraft\_retail_\Interface\AddOns\` folder
3. Restart World of Warcraft or reload UI (`/reload`)
4. The addon will automatically announce its presence to your group

## Compatibility

- **Game Version**: World of Warcraft Retail (The War Within and later)
- **Group Requirement**: Works in parties and raids
- **Other Addon Users**: Enhanced functionality when multiple group members have the addon
- **Solo Play**: Basic functionality available for personal use

## Privacy & Communication

- Only communicates with other addon users in your group
- Uses secure addon message channels
- No external servers or data collection
- Respects Blizzard's addon communication guidelines

## Support & Feedback

Found a bug or have a suggestion? Please report issues on the addon's project page. The addon includes debug functionality for troubleshooting if needed.

---

*Dungeon Tele Sync makes coordinating group teleports effortless - spend less time waiting and more time running dungeons!*
