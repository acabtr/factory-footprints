# Factory Footprints

Factory Footprints is a Factorio 2.0 mod that draws footprint outlines and
logistics glyphs where large visible buildings may hide factory entities.

## Current Scope

- Factorio 2.0
- Toggleable player-local footprint outlines
- Default `Ctrl + Shift + P` toggle key, rebindable in Factorio's Controls menu
- Runtime footprint overlays for supported production buildings and their ghosts
- Runtime glyphs for belts, inserters, pipes, and power poles in occluded areas
- No entity replacement or prototype graphics changes

## Local Install

Place this folder in the Factorio mods directory as `factory-footprints`, or zip
it as `factory-footprints_0.1.0.zip` for distribution.

## Development

Check Lua syntax:

```powershell
.\scripts\check-lua.ps1
```

Deploy once to the default Factorio mods folder:

```powershell
.\scripts\deploy-mod.ps1
```

Watch the repo and redeploy after each mod file change:

```powershell
.\scripts\watch-deploy.ps1
```

Run the screenshot scenario and copy its screenshot into `output/factorio/`:

```powershell
.\scripts\run-screenshot-scenario.ps1 -FactorioPath "C:\Path\To\factorio.exe"
```

## Design

Factory Footprints draws player-local footprint outlines with Factorio's rendering
API. It finds large buildings in the current viewport, projects an area one
building-size north of each, and merges nearby areas to avoid flickering across
small gaps. It does not destroy, create, replace, or modify entities, so recipes,
inventories, circuit state, and mod-owned entity state are left alone.

The overlay marks each visible supported building or matching entity ghost
footprint without trying to hide or alter the building sprite. Smaller logistics
entities inside the merged occlusion areas use compact runtime glyphs instead of
footprint rectangles.
