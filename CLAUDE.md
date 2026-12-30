# Working on this game

`README.md` says what each folder is for. This is what the code does not make obvious.

## State

- The match, fighters, guns, laser charge, rage and frost have their states in `src/shared/States.luau`. Look there before adding a flag or a timestamp for any of them.
- `Phase` and `Life` are stored, and change only through `setPhase` in server `Match` and `Fighters.enter`. A line like `bot3 cannot go from Gone to Alive` in the Studio output means the caller has a bug. Add to the lists only for a move the game really should allow.
- Everything timed is worked out, never stored: keep the deadline, and add a function to `States` that says what it means. The client and the server must both ask that function, or the ammo on screen and the ammo that counts drift apart.
- States that only one file uses stay in that file: a bot's mood (`Bots`), dash, double jump and being frozen (client `Movement`), shots, black holes and strikes under way (the lists in server `Combat`).

## Checking a change

- `lune run tests/states` checks the state rules without Studio.
- `src` passes a strict type-check. Keep it that way: `rojo sourcemap --include-non-scripts -o sourcemap.json`, then `luau-lsp analyze --sourcemap=sourcemap.json --definitions=@roblox=globalTypes.d.luau src`, with `globalTypes.d.luau` from the luau-lsp repository. Do not commit those two files.
- The type-check reports a misspelled state where it is set, but not where it is compared.
- In a playtest, read the attribute `Phase` on `ReplicatedStorage`, and `Life` on each entry of `ReplicatedStorage.Fighters`.
