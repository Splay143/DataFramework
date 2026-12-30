# Schemas and migrations

Use one schema module per physical store. Import `SchemaTypes` from the module, then register the module once in `DataSchema`. Handlers refer to that exact instance. This keeps the registry free of circular dependencies.

| File under `DataFramework/Config` | Responsibility |
| --- | --- |
| `DataSchema` | Store registry, timing, retries, replication and security. |
| `Schemas/PlayerSchema` | Player keys, defaults, section order, repair and migrations. |
| `SchemaTypes` | Schema, decoder and migration contracts. |
| `Versioning` | Checks migration chains and runs upgrades in order. |

## Writing a migration

Global records have the shape `{ SchemaVersion = n, Data = payload }`. A migration receives a copy of the whole record. The handler and decoder work with the payload. Player records also include session and metadata fields.

For example, to upgrade a course record from `{ Best = 42 }` to `{ Best = 42, Attempts = 0 }`, update the payload type and decoder to validate and preserve both fields. Update creation and edit code too. Then use these fields in the course schema.

```lua
Version = 2,
Migrations = {
    [1] = function(record: SchemaTypes.Record)
        local data = record.Data
        assert(type(data) == "table", "Expected course data")
        local fields = data :: { [string]: unknown }
        fields.Attempts = 0
    end,
},
```

- Step `[1]` upgrades version 1 to 2. The runner advances `SchemaVersion` after each successful step. Keep the full chain from version 1 to the current version. Registration rejects gaps and duplicate store names.
- A failed step discards the working copy. Throw an error to stop an unsafe upgrade. A player migration that changes the session lock or loses the data table is rejected.
- `GetGlobal` upgrades in memory. The next successful `UpdateGlobal` upgrades the stored value and applies the edit in one operation. Reading alone leaves the stored record untouched.
- A newer record returns `TooNew`. Missing or malformed version fields are invalid. Plan an explicit import for unversioned records before using these APIs.
- Player acquisition and offline edits use the player migration chain. Player-specific repairs only run on player records. Secondary keys have their own storage path.

Test upgrades against representative old, malformed and newer records before deploying.

For a worked example, see [first global record](global-records.md).
