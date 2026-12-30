# Release notes

## V3.0.0

DataFramework supports both private player profiles and shared records. V3 changes the Roblox folder names and client import path. Existing player store names and key prefixes stay the same.

- Register versioned schemas and use `GetGlobal`, `CreateGlobal` and `UpdateGlobal` for shared records.
- Start a global-only service without opening player profiles.
- Reject damaged player payloads and protect newer records from older sessions.
- Wait for global writes during shutdown and report incomplete work through code 409.
- Use the new Luau type solver for the read-only public types.

See [upgrade from V2](upgrade.md) before replacing a deployed copy.

## V2.1.0

Added `GetMeta` for player metadata. See the [tagged source](https://github.com/Splay143/PlayerDataFramework/tree/V2.1.0) for the previous API.
