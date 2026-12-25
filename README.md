# Lunar Frontier

Build a permanent foothold on the Moon. Step out of the lander, establish power in the low polar Sun and turn the first ice haul into a working industrial settlement. Your final payload will fuel a Mars expedition.

This is an original offline, first-person PC game in production. See [current progress](docs/PRODUCTION.md), [game design](docs/DESIGN.md), [assets](docs/ASSETS.md) and [verification](docs/QA.md).

## Development

Use Godot 4.8 stable for the game and Blender 4.5.18 LTS for editable source art. Run from the project directory on Linux.

```sh
tools/lf --headless --import
tools/lf
```

The wrapper keeps development data under `~/.cache/lunar-frontier`. Set `LF_CACHE` to a different absolute directory to work with a separate profile. On either OS, open `project.godot` directly in Godot 4.8 to use the regular editor profile.

`tools/templates.sh` verifies the official Godot export template archive using the published SHA-512 digest and installs only the Linux and Windows x86-64 templates into the private tool cache. Built packages live outside source control.

The `art/` tree contains editable originals and generation tools. The engine consumes exports in `assets/`. Keep source masters separate from runtime imports. See each asset family's instructions for reproduction.

The current surface study uses a fixed camera. See [capture instructions](art/terrain/README.md). The campaign is in development.
