# RealTracker

A World of Warcraft addon for **WoW Forever**: a daily checklist of the dungeon bosses that award **Tarnished Undermine Real**, grouped by dungeon. The checklist clears at the daily reset.

## Install

Copy this folder into `World of Warcraft/_forever_/Interface/AddOns/RealTracker`. The folder must be named `RealTracker`.

The TOC declares interface `16001`. If a client patch changes it, check yours with `/dump select(4, GetBuildInfo())` and update the `## Interface:` line in `RealTracker.toc`.

## Usage

Click the **minimap icon** (drag it to move it around the minimap) or type `/reals` to open the checklist. Hover the icon for a per-dungeon summary.

- Every dungeon is listed with its Real-dropping bosses and how many Reals each gives.
- **Tick or untick any boss by hand.** Click a dungeon name to collapse or expand it.
- Bosses are also ticked automatically when a boss fight ends, or when Reals arrive after you loot a boss.
- Reals from a source that isn't in the list show under "Other Reals today".

| Command | What it does |
| --- | --- |
| `/reals` | Show or hide the checklist (Escape closes it) |
| `/reals print` | Print each dungeon's progress to chat |
| `/reals minimap` | Hide or show the minimap icon |
| `/reals reset` | Clear today's checklist by hand |

## Boss list

The bosses and amounts come from [Method's WoW Forever Reals guide](https://www.method.gg/wow-forever/tarnished-undermine-reals-in-wow-forever-how-to-farm-them-and-all-items) and live in [`Data.lua`](Data.lua). Bosses that guide lists as dropping no Reals are left out. Edit `Data.lua` to correct the list.

## How it works

WoW Forever uses the modern addon API, where the combat log is off-limits to addons. RealTracker watches the Real currency (ID 3469) go up. It credits each gain to the boss whose corpse you looted (when it's your target), or else to the most recent boss fight that ended. Only gains inside a dungeon count.

## Limits

- Boss names are matched in English.
- Automatic ticking depends on the in-game boss names matching the list; when they don't, tick the boss by hand.
- Not tested in game yet.
