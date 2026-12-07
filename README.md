# RealTracker

A World of Warcraft addon for **WoW Forever** that tracks which dungeon bosses gave you **Tarnished Undermine Real** today, grouped by dungeon. The list clears at the daily reset.

## Install

Copy this folder into `World of Warcraft/_forever_/Interface/AddOns/RealTracker`. The folder must be named `RealTracker`.

The TOC declares interface `16001`. If a client patch changes it, check yours with `/dump select(4, GetBuildInfo())` and update the `## Interface:` line in `RealTracker.toc`.

## Usage

| Command | What it does |
| --- | --- |
| `/reals` | Show or hide the tracker window (Escape closes it) |
| `/reals print` | Print today's list to chat |
| `/reals reset` | Clear today's list by hand |

## How it works

WoW Forever uses the modern addon API, where the combat log is off-limits to addons. So RealTracker doesn't read chat or the combat log; it watches your Real count go up instead:

- If the Real is a **currency**, it uses the change the client reports.
- If it's a **bag item**, it learns the item from the loot window or your bags and compares counts after each bag update.

Only gains inside a dungeon or raid count. Each gain is credited to the boss whose corpse you looted (when it's your target). If it can't tell, the gain goes to the most recent boss encounter that ended, or to "Unknown boss". Bosses are grouped by instance name, with per-dungeon and daily totals. The list clears at the game's daily reset, and the window shows a countdown.

## Limits

- English client only: the Real is matched by its English name.
- Only bosses that gave Reals are listed; it doesn't know which bosses you still have left.
- Not tested in game yet.
