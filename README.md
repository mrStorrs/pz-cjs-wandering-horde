# CJS Wandering Horde

Project Zomboid B42 mod that periodically spawns a horde outside the player's view, paths it across the player's current position, and removes it after it reaches the far side if players are far enough away.

The playable package lives under `42/`, matching the local `cjsAdjustableSafehouse` structure.

## Behavior

- A spawn roll happens after a randomized in-game delay.
- With `Daylight Only` enabled, successful rolls outside the daylight window are banked and spawned during the next daylight window.
- The spawn point is selected outside, off-screen, and outside the configured minimum distance.
- User-defined no-spawn zones prevent this mod's horde zombies from being created inside protected footprints.
- The destination is chosen on the opposite side of the player, so the route crosses where the player was standing when the horde spawned.
- Horde size scales with the player's survived hours, plus random variance, up to the configured cap.
- Managed zombies are periodically re-pathed toward the destination unless they are actively targeting something.
- After the horde reaches the destination, it is removed only if no player is within the cleanup distance and the zombies are not visible.

## No-Spawn Zones

No-spawn zones are rectangular footprints stored separately in each save:

1. Right-click the first inside corner of the protected area.
2. Choose `Wandering Horde No-Spawn Zones` -> `Start Zone Here`.
3. Right-click the opposite inside corner and choose `Finish Zone Here`.

To remove a zone, right-click any square inside it and use its `Remove Zone` entry in the same submenu. Multiple zones and overlapping zones are supported.

The restriction applies only when this mod chooses the horde's initial square and each zombie's formation square. It does not change destinations or pathing, so horde zombies may still walk through a protected zone. It also does not affect vanilla zombies or zombies created by other mods.

## Tuning

Sandbox options are under `CJS Wandering Horde`.

The most useful defaults to tune are:

- `Minimum Spawn Delay` / `Maximum Spawn Delay`
- `Daylight Only` / `Daylight Start Hour` / `Daylight End Hour`
- `Minimum Spawn Distance` / `Maximum Spawn Distance`
- `Base Horde Size`
- `Hours Per Extra Zombie`
- `Maximum Horde Size`
- `Cleanup Distance`

## Compatibility Notes

This first version is built for B42-style local play. It avoids adding custom zombie types and uses vanilla `createZombie` plus `pathToLocation`, matching the lightweight patterns used by local B42 mods such as Wandering Zombies and Starving Zombies.
