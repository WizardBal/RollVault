# Changelog

## v1.0.5

- **Strict per-drop roll isolation:** Tightened late roll matching so a player's roll on one copy of a multi-drop raid item can never bleed onto another copy that just finished rolling.

## v1.0.4

- **Multi-copy raid loot fix:** Fixed receiving a won item from one copy of a raid drop prematurely closing another copy still being rolled on, extended raid roll tracking to cover full 5-minute 40-player rolls, and automatically cleans up previously mixed-up multi-drop raid entries on reload.

## v1.0.3

- **Raid multi-drop roll fix:** Fixed duplicate and mixed-up roll cards when a raid boss drops multiple copies of the same item at once (such as Tier helms on Onyxia) so every copy tracks its own votes and winner cleanly.
- **Reliable 40-player raid winners:** Opening the Loot Window or finishing a burst of raid rolls now automatically fills in any winners that arrived during heavy raid chat traffic instead of leaving items stuck as unresolved.

## v1.0.2

- **All-Pass duplicate fix:** Fixed an issue where items everyone passed on (including Auto-Pass items) could appear twice in your Loot Window and loot roll history. Existing duplicates from recent runs are cleaned up automatically on reload.

## v1.0.1

- **Raid run history fix:** Fixed raid runs (such as The Barrow Deeps) splitting into multiple entries during the same raid after wipes, corpse runs, breaks, or loading screens—raids now stay grouped cleanly by your raid lockout.

## v1.0.0

- Initial standalone release of **RollVault** for World of Warcraft: Forever, extracted from **ReadyToWork**.
- Modern and High-Contrast movable loot roll cards (enabled out of the box) with live party votes, accidental-click guard, automatic Bind on Pickup confirmation, and queued Need / Greed / Pass keybinds.
- Per-character Auto-Greed and Auto-Pass rules with a searchable rules manager and one-click rule toggling from roll cards or history.
- Compact expandable chat rolls with hover previews, plus an optional 4-edge searchable, animated Loot Window with translucent loot notifications and per-run dungeon, raid, and world loot history (5–100 runs).
- Clean Settings window with Smart Undo, draggable minimap button (compatible with Minimap Fan), and Blizzard Options / Keybindings integration.
- Automatically imports existing loot roll settings, rules, and history from ReadyToWork on first login, while ReadyToWork stands down cleanly if both are enabled.
