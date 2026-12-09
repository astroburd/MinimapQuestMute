# Minimap Quest Mute

A small World of Warcraft: Forever addon. Hold a key while hovering the minimap to hide quest objectives, so the tooltip only shows gathering nodes and other blips. Let go and quest info comes back.

## How to use

1. Hover your mouse over the minimap.
2. Hold **ALT** (the default). Quest objectives disappear from the minimap tooltip and the minimap itself.
3. Let go of the key, or move the mouse off the minimap, and they come back.

## Options

Open the options with `/mqm` (or `/minimapquestmute`), or go to Options > AddOns > Minimap Quest Mute.

- **Hold key:** ALT (default), CTRL, SHIFT, or None.
- **Set keybind:** bind any other key or mouse button (for example mouse 4 or 5) as an extra hold key. It works together with the hold key above. Choose None as the hold key if you only want to use the keybind.

The keybind can also be found under Options > Keybindings > Minimap Quest Mute.

## How it works

The minimap tooltip text is protected by the game, so addons can't edit it. Instead, while the key is held, the addon switches off the minimap's built-in Quest POI tracking, and switches it back on when you let go.

It only undoes its own change. If you or another addon turned quest tracking off on purpose, Minimap Quest Mute leaves it alone. If the game closes while quest info is hidden, it is switched back on at your next login.

## Installing

Install from CurseForge. To install by hand, download this repository (Code > Download ZIP), unzip it, rename the folder to exactly `MinimapQuestMute` (GitHub adds `-main` to the name), and put it in:

```
World of Warcraft\_forever_\Interface\AddOns
```

## License

MIT. See [LICENSE](LICENSE). Made by AstroBurd.
