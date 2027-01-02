# Enemy Radar

A simple upgradeable enemy radar with a mini-map for **Selaco**


## Features

- Dots show nearby enemies, the radar rotates with your view
- Enemies too far above or below you are hidden
- Mini-map of the walls you have already explored
- Faint distance rings every 500 units (can be turned off)
- Range upgrades bought with Weapon Parts
- Switch between your purchased ranges with one key
- Square or circle shape, adjustable position, size, opacity and colors

## Notes & Warnings
* Save Compatibility: Disabling this mod mid-playthrough may corrupt your save files (untested)
* Created with AI

## Installation

Load `enemy_radar.pk3` with the `-file` launch option (use the full path if the file is not in the game folder):

```
-file enemy_radar.pk3
```

Or copy it into Selaco's `Mods` folder.

## Controls

| Key | Action |
|---|---|
| F7 | Radar upgrade shop |
| N | Cycle radar range |

In the shop, press `Enter` to buy and `Esc` to close. Keys can be assigned either way:

- **In the settings:** Enemy Radar Options → `Open radar upgrades` / `Cycle radar range`
- **In the console:** with the `bind` command, see [Custom key bindings](#custom-key-bindings)

## Settings

Open the mod options menu and choose **Enemy Radar → Enemy Radar Options**.

| Setting | Default |
|---|---|
| Shape | Circle |
| Opacity | 0.8 |
| Corner | Top right |
| Horizontal / vertical offset | 30 / 30 |
| Size (% of screen height) | 10 |
| Update interval (ticks, 35 = 1 sec) | 10 |
| Mini-map | On |
| Wall opacity | 0.7 |
| Wall color | Dark blue |
| Max height difference | 128 |
| Player dot size / color | 4 / green |
| Enemy dot size / color | 4 / red |
| Distance rings | On |

## Upgrades

| Level | Range | Cost (Weapon Parts) |
|---|---|---|
| 0 | 750 | free |
| 1 | 1250 | 150 |
| 2 | 1750 | 250 |
| 3 | 2250 | 350 |

The range key cycles through the levels you own. A new upgrade applies right away if the radar is set to its maximum range.

## Custom key bindings

If F7 or N is already in use, the mod will not override it. Rebind the keys in the mod settings, or open the console and bind any keys you like:

```
bind f7 "openmenu radar_shop_menu"
bind n "netevent radar_zoom"
```

Replace `f7` / `n` with your own keys. This overwrites whatever was bound to them.

**Updating from an older version:** F8 no longer opens the settings. If it still does, the old binding is saved in your game config; remove it with `unbind f8`.

## Console commands

```
openmenu radar_shop_menu
openmenu enemy_radar_menu
netevent radar_zoom
```
