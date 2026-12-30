# Upgrade from V2

## Update your imports

Back up your project first. V3 renames the Roblox folders and client module. Replace the old install in each service and update any scripts that reference these paths. Keep only one copy of each startup script.

| V2 | V3 |
| --- | --- |
| `ServerScriptService.PlayerData` | `ServerScriptService.DataFramework` |
| `ReplicatedStorage.PlayerDataShared` | `ReplicatedStorage.DataFrameworkShared` |
| `PlayerDataShared.Client.PlayerData` | `DataFrameworkShared.Client.DataClient` |
| `StarterPlayerScripts.PlayerDataClientInit` | `StarterPlayerScripts.DataFrameworkClientInit` |

In server scripts, update the root folder used for imports.

```lua
local ServerScriptService = game:GetService("ServerScriptService")
local DataFramework = ServerScriptService.DataFramework
local DataService = require(DataFramework.Data.DataService)
```

In LocalScripts, require `DataClient`. The client methods are unchanged. The bundled `DataFrameworkClientInit` already calls `Start()`.

```lua
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataClient = require(ReplicatedStorage.DataFrameworkShared.Client.DataClient)
DataClient.WaitUntilReady()
```

Avoid a project-wide replacement of `PlayerData`. The `PlayerData` type, deployed store names and remote names still use it.

## Move your schema

1. Compare your custom settings and handler registrations with the V3 files.
2. Move your player types, `SectionKeys`, `DEFAULT_DATA` and existing migration steps into `PlayerSchema`. Preserve your deployed store name, key prefix, namespaces and current schema version. The shipped defaults are `PlayerData`, `Player_` and version `1`.
3. Keep your private handlers. They default to the player schema. Use `Schema = DataSchema.Schemas.Player` to make the association explicit. Secondary sections keep their existing player-specific keys.
4. If you maintain your own bootstrap, use the adapter selection in `DataInit.server.luau` as a reference. With global handlers, Studio and custom player adapters require a global adapter factory as the fourth argument to `Start`. It receives each registered store name and returns a separate adapter.
5. Load a representative old profile in an isolated test experience. Verify the profile, secondary sections, save and rejoin before deploying.

The framework release number and each store's schema version are independent. Installing V3 alone does not require rewriting player records or bumping their version.

## Check existing profiles

A missing key creates a profile. An existing current-version record with a missing or non-table `Data` field is rejected. Inspect the stored version and restore the correct payload from a known good backup before retrying. Missing individual sections can still receive defaults.

Test with a copy of the oldest deployed profile and one from the current build. Verify that a failed migration leaves the source intact and that a newer record refuses the old server's writes.

For changed payloads, [write a migration](schemas.md).
