# Offline edits

`dataService:EditUnlocked(userId, edit)` changes a player's stored data when they are not currently in any server, for example to correct a known balance from an admin tool.

```lua
local status = dataService:EditUnlocked(userId, function(data)
    local currency = data.Currency
    if type(currency) ~= "table" then
        return false -- nothing to edit, cancel
    end

    currency.Coins = 100 -- set a verified balance
    return true -- commit the change
end)

if status == "Edited" then
    print("Balance corrected")
elseif status == "Locked" then
    -- The player is in a server (or left very recently). Try again later.
end
```

**How it works.** The framework reads the stored record, checks that no session lock exists, runs your `edit` function on the record's data, and writes it back in a single DataStore update. If a server locks the player between the read and the write, the update reruns, sees the lock, and cancels. This is why no lock has to be taken first.

## Edit callback

- Receives the stored `Data`, keyed by namespace, as a plain table. Change it in place.
- Return `true` to save the change. Return `false` to cancel. The status is `Rejected`.
- If it throws, the status is `Rejected` and nothing is written.
- Must not yield. It runs inside a DataStore transform.
- May run more than once, so keep it free of side effects other than editing `data`. If a write succeeds but the acknowledgement is lost, a retry can see the changed balance. Deduplicate additive grants using a stable operation ID in the same record.

## Return values

| Status | Meaning |
|---|---|
| `Edited` | The change was written. |
| `Locked` | A session lock exists, so the player is online somewhere or left very recently. Nothing was written. Even a stale lock counts, because the old server may still be alive. |
| `Missing` | The player has no saved record. One is never created for a player who has not played. |
| `Rejected` | Your function returned `false` or threw. |
| `TooNew` | The record was written by a newer version of the game. It is left untouched. |
| `Failed` | The DataStore failed or the record could not be migrated. |

## Limits

- It only edits the primary record. Namespaces with `Storage = "Secondary"` are stored under their own keys and are not reachable here.
- The function receives raw stored data and your handler's `Sanitize` does not run on it. Write valid shapes. `Sanitize` still runs the next time the player loads, which cleans up mistakes, but do not rely on that.
- It calls the DataStore, so it yields. Call it from a thread that can wait.
- `Locked` is a normal result. This does not queue or retry for you.
- Call it only from server code you control. If you call it from a request handler, validate who is allowed to trigger it and what they can change. A client must never choose the `userId` or the edit.
