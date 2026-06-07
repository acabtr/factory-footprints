# Factory Footprints

Factory Footprints is a Factorio 2.0 mod that draws local footprint outlines for
nearby production buildings.

## Current Scope

- Factorio 2.0
- Toggleable player-local footprint outlines
- Runtime footprint overlays for supported production buildings
- No entity replacement or prototype graphics changes

## Local Install

Place this folder in the Factorio mods directory as `factory-footprints`, or zip
it as `factory-footprints_0.1.0.zip` for distribution.

## Design

Factory Footprints draws player-local footprint outlines with Factorio's rendering
API. It does not destroy, create, replace, or modify entities, so recipes,
inventories, circuit state, and mod-owned entity state are left alone.

The overlay marks each supported building's footprint without trying to
hide or alter the building sprite.
