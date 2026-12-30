# Enemy Radar

A simple upgradeable enemy radar for **Selaco 0.92c**.
Сreated with AI


## Features

- Red dots show nearby enemies, the radar rotates with your view
- Faint distance rings every 500 units
- Range upgrades bought with Weapon Parts
- Square or circle shape, adjustable position, size and opacity

## Notes & Warnings
* **Save Compatibility:** Disabling this mod mid-playthrough may corrupt your save files (untested).
* **Platform:** Tested on Linux.

## Installation

Load `enemy_radar.pk3` with the `-file` launch option (use the full path if the file is not in the game folder):

```
-file enemy_radar.pk3
```

## Controls

| Key | Action |
|---|---|
| F7 | Radar upgrade shop |
| F8 | Radar settings |

In the shop, press `Enter` to buy and `Esc` to close. Settings are also available in **Options → Enemy Radar**.

## Upgrades

| Level | Range | Cost (Weapon Parts) |
|---|---|---|
| 0 | 750 | free |
| 1 | 1250 | 150 |
| 2 | 1750 | 250 |
| 3 | 2250 | 350 |

## Custom key bindings

If F7 or F8 is already in use, the mod will not override it. Open the console and bind any keys you like:

```
bind f7 "openmenu radar_shop_menu"
bind f8 "openmenu enemy_radar_menu"
```

Replace `f7` / `f8` with your own keys. This overwrites whatever was bound to them.

## Open from the console

```
openmenu radar_shop_menu
openmenu enemy_radar_menu
```
