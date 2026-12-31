# Gulls of Vengeance

A seagull revenge game: fly over a city, aim, and drop Poop on Humans. Built with Godot 4.8 and GDScript.

## Setup

Install [mise](https://mise.jdx.dev), then:

```
mise install        # installs the pinned Godot 4.8-stable
mise run play       # play the game
mise run edit       # open the Godot editor
mise run test       # run the headless tests (add a word to filter by file name)
```

Scenes are the `.tscn` files under `my-game/`. In the editor, F5 plays the game.

## Controls

| Input | Action |
|---|---|
| W A S D or arrow keys | Fly: left, right, up, down |
| Mouse | Aim |
| Left-click | Drop Poop |
| Hold right-click | Lock on to the Human nearest the Reticle |
| Esc | Pause and free the mouse |

A Run lasts two minutes, or until the Gull is soaked five times. Pick Easy, Normal or Hard on the menu.

## Credits

Map data © OpenStreetMap contributors, available under the ODbL — openstreetmap.org/copyright

The Map is derived from OpenStreetMap; see [my-game/maps/LICENSE-ODbL.md](my-game/maps/LICENSE-ODbL.md) for its licence and source.
