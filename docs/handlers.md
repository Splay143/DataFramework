# Handlers and adapters

## Private handler contract

`DataService.PrivateHandler<T>` describes a player section. Existing `DataService.Handler<T>` and `BaseUtil.Handler<T>` annotations still work.

| Member | Purpose |
|---|---|
| `Namespace` | Unique name of the saved section. |
| `Schema` | Optional. Defaults to the registered player schema. |
| `Storage` | Defaults to `"Primary"`. Use `"Secondary"` for a separate player-owned key. |
| `Required` | Set to `true` for a secondary section that must load before the player can play. |
| `Default()` | Creates the default data value. |
| `Sanitize(raw)` | Converts stored input into valid data. |
| `Load(player, ctx, value)` | Applies loaded data to runtime systems. |
| `Save(player, ctx)` | Builds the data value to persist. |
| `Unload(player)` | Optional. Cleans up anything the handler created outside the framework (connections, tasks, instances) when the player leaves. |

A `DataService.GlobalHandler<T>` has just `Namespace` and `Schema`. Its schema owns validation and storage. See [Global records](global-records.md).

## Player context

`ctx.LeaderstatsAdapter` exposes `ShowInLeaderStats`, `Get` and `Set`. `ctx.PrivateAdapter` exposes `Show`, `Get` and `Set` for the player's private folder. Use `ctx.Replicate(key, value, private?)` to publish a scalar or a table from a handler.

## Storage adapters

The built-in `DataStoreAdapter` uses the named Roblox store. `MockAdapter` keeps an in-memory copy and supports simulated failures and conflicts. A custom adapter supplies `GetAsync(key)` and `UpdateAsync(key, transform)`. `GetBudget()` is optional.

- Return `nil` for a missing key. Throw on a storage failure so the service can retry it.
- Run the transform on the latest value. Returning `nil` must cancel the write.
- Return the committed record after an update. Keep adapters separate for each physical store.

Pass the player adapter as the first argument to `Start`. The fourth argument is a function that receives a global store name and returns an adapter. Studio and custom player adapters require that factory when global handlers are registered. See `DataInit` for the supplied factory.

## Cleaning up with `Unload`

Use `Unload` to disconnect listeners and stop tasks created by your handler. The framework cleans up leaderstats and private folders. For example, keep a `connections` table keyed by player and assign `Unload = CurrencyHandler.Unload` in your returned handler.

```lua
local connections: { [Player]: RBXScriptConnection } = {}

function CurrencyHandler.Unload(player: Player)
    local connection = connections[player]
    if connection then
        connection:Disconnect()
        connections[player] = nil
    end
end
```

- It runs after the player's save and release attempt, so it cannot change what is saved. Save data in `Save`, not here.
- It receives only the player, not `ctx`.
- If it throws, the error is caught and logged as a warning. It never blocks the release or other handlers' `Unload`.
- It runs for every player who leaves, including one who leaves or is kicked while joining. In that case `Load` may not have run, so `Unload` must tolerate having nothing to clean up. A player who leaves in the middle of joining can trigger `Unload` before `Load` runs.
- When a service is destroyed, `Unload` runs for every loaded player.
