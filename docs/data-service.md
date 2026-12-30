# DataService

Require `ServerScriptService.DataFramework.Data.DataService` from server code. Use a single instance per running game server and keep references to your registered handler tables.

## Startup

1. Create the service with `DataService.new()`. The optional arguments are the environment, logger and schema registry, in that order.
2. Register handlers and any custom ban handler. You can connect lifecycle listeners before startup.
3. Call `Start` once. Register client routes after startup in a service with player profiles.

## Methods

| Method | Purpose |
|---|---|
| `DataService.new()` | Creates a service instance. |
| `RegisterHandler(handler)` | Registers a data handler before startup. |
| `Start(adapter?, storeOptions?, incidentAdapter?, globalAdapterFactory?)` | Starts the service once. The included bootstrap selects the adapters. |
| `GetGlobal(handler, id)` | Reads a shared record by string ID. |
| `CreateGlobal(handler, id, value)` | Creates a record only if the key is absent. |
| `UpdateGlobal(handler, id, transform)` | Updates an existing record atomically. Return `nil` to cancel. |
| `Get(player, handler)` | Returns a deep copy of a loaded section or `nil`. |
| `IsLoaded(player)` | Checks whether the player's data has finished loading. |
| `WaitForLoad(player)` | Waits for the player's data-loading lifecycle. |
| `OnPlayerLoaded(callback)` | Registers a callback for successfully loaded player data. |
| `RequestSave(player)` | Requests a save through the framework's save pipeline. |
| `SaveNow(player)` | Yields and returns whether the primary save succeeded. Watch `SaveFailed` for section failures. |
| `GetLastSaved(player)` | Returns the last save timestamp or `nil` while unloaded. |
| `GetMeta(player)` | Gets the player's record meta (`CreatedAt`, `LastLogin`, `SchemaVersion`) as loaded, or `nil` until the player has loaded. |
| `Replicate(player, key, value, private?)` | Replicates a supported value to the client. |
| `RegisterRequest(name, callback)` | Registers a client request that expects a response. |
| `RegisterSend(name, callback)` | Registers a client message that does not expect a response. |
| `Destroy()` | Disconnects resources. It does not save or release loaded players. |
| `EditUnlocked(userId, edit)` | Edits a stored player's data while that player is not in any server. Yields. |
| `RegisterHoneypot(route)` | Registers a trap route. Any client call to it is treated as tampering. Call after `Start()`. |
| `SetBanHandler(handler)` | Replaces the built-in Roblox ban with your own. Call before `Start()`. |
| `ReportViolation(player, kind, severity, detail?)` | Reports cheating only your game can see. Call after `Start()`. |
| `GetDiagnosticCounts()` | Returns how many times each error code has been logged. |

## Global operations

All three global methods yield and return `(GlobalStatus, T?)`. Only `Ok` supplies a payload. See the [status table and retry rules](global-records.md#operation-status).

## Signals

| Signal | Callback arguments | When it fires |
| --- | --- | --- |
| `PlayerLoaded` | `player` | The player's data finished loading. `OnPlayerLoaded` also covers players already loaded. |
| `SaveFailed` | `player, reason` | A save failed or session ownership was lost. Reasons are `Failed` and `Lost`. |
| `Diagnostic` | `event` | An incident passes the configured [logging](logging.md) filters. |

```lua
local connection = dataService.SaveFailed:Connect(function(player, reason)
    warn("Save failed", player.UserId, reason)
end)
```

Call `connection:Disconnect()` when the listener's owner is destroyed.
