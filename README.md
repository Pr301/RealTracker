# RealTracker

A World of Warcraft addon for **WoW Forever** that tracks which dungeon bosses gave you **Tarnished Undermine Real** today, grouped by dungeon. The list clears at the daily reset.

## Install

Copy this folder into `World of Warcraft/<client folder>/Interface/AddOns/RealTracker`.

If the addon shows as out of date, check your client's interface number with `/dump select(4, GetBuildInfo())` and update the `## Interface:` line in `RealTracker.toc`, or tick "Load out of date AddOns".

## Usage

| Command | What it does |
| --- | --- |
| `/reals` | Show or hide the tracker window (Escape closes it) |
| `/reals print` | Print today's list to chat |
| `/reals reset` | Clear today's list by hand |

## How it works

- Watches your own loot and currency messages for Tarnished Undermine Real, including amounts like `x3`.
- Works out the boss from the corpse you looted. If there's no corpse to go on, it uses the most recent boss kill, then the last creature that died.
- Groups bosses by instance name, with per-dungeon and daily totals.
- Reads the game's daily reset timer and clears the list at reset. The window shows a countdown.

## Limits

- English client only: the currency is matched by its English name.
- Only bosses that gave Reals are listed; it doesn't know which bosses you still have left.
