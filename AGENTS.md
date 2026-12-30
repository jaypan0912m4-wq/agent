# AGENTS.md

A Roblox arena shooter in Luau. README.md has the controls, the weapons and the file map; this file has only what the code does not show.

## Before you call something done

```bash
node tests/run.mjs            # the real server, client and HUD on a simulated Roblox (needs `luau`, or its path in LUAU)
node tests/run.mjs client     # only the specs whose name contains "client"
python tests/proofs.py        # after touching Trigger.luau or State.ahead (needs z3-solver)
```

The simulation has no real physics, network or rendering. Movement, touch and anything visual still need a playtest in Studio; say so if you could not do one.

## HUD

Avoid unnecessary secondary labels and descriptions. Let the layout do the explaining.

- Hide what the moment does not need: no gun while the results are up, no fire button while dead.
- Name keys through `Input.key`, never in the text itself. It returns nothing on a touch screen.
- What is read or pressed goes in the `Hud` ScreenGui, clear of notches; the crosshair and full-screen colour go in `HudPicture`.
- Phones are in the overlap test. Add a new screen or state to `MOMENTS` in `tests/client.spec.luau`.

## State machines

| What | States | Where |
| --- | --- | --- |
| Round | Waiting → Playing → Ended → Playing, or Waiting when empty | `State.enter`, called only by `Match` |
| Fighter | dead → loading → alive → dead | `Fighters.enter`, `kill` in server `Combat` |
| Spawn shield | up → down after 1.5 s, or on the first shot | `Fighters.dropShield` |
| Gun | ready → cooling, empty → reloading, idle → charging | `Trigger`, run by the server and predicted by the client |
| Rage | calm → ready → raging → calm | `State.rage`, `State.canRage` |
| Frost | chilled 1–6 → frozen → immune → clear | `FIRE.Frost` in server `Combat` |
| Shot in the air | flying → bounced → landed; black holes then pull and burst | `stepShots`, `stepHoles` in server `Combat` |
| Jumping and dashing | ground → air → double jump used; dash → cooldown | client `Movement`, not checked by the server |

## Easy to break

- The server decides ammo, hits and score. The client only predicts; change `Trigger`, not one side.
- `os.clock()` differs between server and client. Send `workspace:GetServerTimeNow()` or a duration.
- Roblox does not promise which handler of a signal runs first. Specs with an even seed run them backwards.
- An effect part from `glow` goes back with `retire` exactly once.
- The arena size is in both `Config.ArenaHalf` and `studio/01-arena.luau`.
