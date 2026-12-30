# Sessions and saves

A private handler maps one namespace to the server state it owns. The default primary key for user 42 is `Player_42` in `PlayerData`.

## Joining

1. The service acquires a lock in a DataStore update, checks the record version and applies any migrations.
2. It claims secondary sections and calls each available handler's `Sanitize` and `Load`.
3. Once the player has loaded, `OnPlayerLoaded` listeners can read their sections. A listener added later also receives already loaded players.

A fresh lock held by another server blocks acquisition. The framework can request a release through MessagingService. The default retry window is 10 seconds and a lock becomes stale after 300 seconds without refresh.

## Saving

| Operation | Use it when |
| --- | --- |
| `RequestSave(player)` | A change should enter the budget-aware queue. Repeated requests can be combined. |
| `SaveNow(player)` | The caller can yield and needs the immediate save result. |
| `SaveFailed` | You need to handle a failure or loss of session ownership, including a failed section save. |

Autosaves run on a 60–120 second schedule by default. Each handler reads its current server state in `Save`. If it fails, the previous section value is kept. A successful primary save can still fire `SaveFailed` for an individual section.

## Leaving and shutdown

A release saves data and clears the lock if the session still owns it. The service retries failed releases in the background. During shutdown, releases and outstanding global writes share the configured 25-second deadline. Check [error 409](errors.md) for incomplete work.

`Destroy()` disconnects resources for tests and hot swaps. It does **not** save loaded players or release their locks.

## Whole numbers and `SanitizeInt`

`BaseUtil.SanitizeInt` floors decimals instead of rounding them. Flooring never grants more than what was stored, which is the safe direction for currency and XP.

Float arithmetic can land just below a whole number: `0.57 * 100` is `56.99999999999999`, which floors to `56`. Store integers in your handlers (for example, whole coins rather than a computed decimal) and do any decimal maths before the final value is saved.

## Secondary namespaces

Secondary namespaces allow data to be stored separately from the primary player record where configured. Use them only when separate storage is useful for the data's lifecycle or size. Each additional namespace introduces its own failure and consistency considerations.

Set `Storage = "Secondary"` to store a section at a key such as `Player_42_Inventory`. Set `Required = true` if loading must stop when that key is unavailable. Primary and secondary writes are separate operations. Keep values that must change together in one record.
