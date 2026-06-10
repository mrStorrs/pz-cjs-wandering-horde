# CJS Wandering Horde

Project Zomboid B42 mod that periodically spawns a horde outside the player's view, paths it across the player's current position, and removes it after it reaches the far side if players are far enough away.

The root `mod.info` exists for Project Zomboid's mod discovery. The playable B42 package is mirrored under both `42/` and `42.0/` because this local mod folder contains both conventions.

## Behavior

- A spawn roll happens after a randomized in-game delay.
- The spawn point is selected outside, off-screen, and outside the configured minimum distance.
- The destination is chosen on the opposite side of the player, so the route crosses where the player was standing when the horde spawned.
- Horde size scales with the player's survived hours, plus random variance, up to the configured cap.
- Managed zombies are periodically re-pathed toward the destination unless they are actively targeting something.
- After the horde reaches the destination, it is removed only if no player is within the cleanup distance and the zombies are not visible.

## Tuning

Sandbox options are under `CJS Wandering Horde`.

The most useful defaults to tune are:

- `Minimum Spawn Delay` / `Maximum Spawn Delay`
- `Minimum Spawn Distance` / `Maximum Spawn Distance`
- `Base Horde Size`
- `Hours Per Extra Zombie`
- `Maximum Horde Size`
- `Cleanup Distance`

## Compatibility Notes

This first version is built for B42-style local play. It avoids adding custom zombie types and uses vanilla `createZombie` plus `pathToLocation`, matching the lightweight patterns used by local B42 mods such as Wandering Zombies and Starving Zombies.
