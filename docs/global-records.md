# First global record

The example below tracks the best score for each course. A course can have many contributors across servers. The server computes the score and uses the course ID to choose the record.

## Define a schema

Create `Config/Schemas/CourseSchema.luau` under `ServerScriptService/DataFramework`. Import `SchemaTypes` directly to avoid a circular dependency with the registry.

```lua
--!strict
local SchemaTypes = require(script.Parent.Parent.SchemaTypes)

export type Course = { Best: number }

local schema: SchemaTypes.GlobalSchema<Course> = {
    StoreName = "CourseRecords",
    StoreType = "Global",
    Version = 1,
    Migrations = {},
    Decode = function(raw: unknown): Course?
        if type(raw) ~= "table" then
            return nil
        end
        local fields = raw :: { [string]: unknown }
        local best = fields.Best
        if type(best) ~= "number" or best < 0 or best > 1_000_000 or best % 1 ~= 0 then
            return nil
        end
        return { Best = best }
    end,
}

return schema
```

`Decode` receives the payload on reads and before writes. Return a valid, storable value or `nil` to reject it. The returned value becomes the stored payload, so include every field you intend to keep.

## Register the schema and handler

Add the `Course` entry to the existing table in `Config/DataSchema.luau`.

```lua
local schemas = {
    Player = PlayerSchema,
    Course = require(Config.Schemas.CourseSchema),
}
```

In `DataInit.server.luau`, add this alongside your private handler registrations, before startup.

```lua
local CourseSchema = require(DataFramework.Config.Schemas.CourseSchema)
local courseHandler: DataService.GlobalHandler<CourseSchema.Course> = {
    Namespace = "Course",
    Schema = DataSchema.Schemas.Course,
}
dataService:RegisterHandler(courseHandler)
```

The schema determines the physical store. The handler and ID determine the key. For example, ID `forest-1` maps to `Course_forest-1` in `CourseRecords`.

- Use a unique store name of 1–41 bytes. The framework reserves the player and incident store names and the `_LiveTest` suffix.
- Global namespaces use 1–48 letters or digits. IDs are nonempty strings containing letters, digits, underscores or hyphens. The complete key must fit within 50 characters.
- Keep the same handler instance for subsequent calls. Do not add player callbacks or repeat `StoreName` and `StoreType` on a global handler.

## Write and publish a score

Use this function in server code with access to the registered handler and running service. Pass a server-verified score and a loaded viewer who may see the result.

```lua
local function submitScore(viewer: Player, courseId: string, score: number)
    local status, record = dataService:CreateGlobal(courseHandler, courseId, { Best = score })

    if status == "Exists" then
        status, record = dataService:UpdateGlobal(courseHandler, courseId, function(current)
            return { Best = math.max(current.Best, score) }
        end)
    end

    if status == "Ok" and record then
        dataService:Replicate(viewer, "CourseSummary", {
            Id = courseId,
            Best = record.Best,
        })
    else
        warn("Could not save course score", courseId, status)
    end
end
```

## Operation status

For a display-only read, use `local status, record = dataService:GetGlobal(courseHandler, courseId)`. All three operations can yield. They return a status and a payload only on `"Ok"`.

| Status | Meaning |
|---|---|
| `Ok` | The read or write succeeded. |
| `Missing` | The requested read or update found no record. |
| `Exists` | Another record already occupies the key. This attempt left it untouched. An earlier attempt may have committed. |
| `Cancelled` | The update callback returned `nil` or shutdown refused a new write. |
| `InvalidId` | The ID is invalid or the resulting key is too long. |
| `InvalidData` | The stored record is malformed or the schema rejected a payload. |
| `TooNew` | The stored version exceeds this server's schema version. |
| `MigrationFailed` | A required upgrade step was missing or threw an error. |
| `Failed` | The operation exhausted its attempts. A write may have committed before its acknowledgement was lost. |

## Concurrent writes

The framework can rerun a transform against a newer value. Keep transforms, migrations and decoders deterministic, free of side effects and unable to yield. Taking the maximum makes replaying the same score safe. For additive rewards, check and store a stable operation ID alongside the change in the same record. Atomicity covers one key at a time.

## Client visibility

A global write does not broadcast or subscribe clients. Publish a table to each authorised viewer after success. On the client, use `DataClient.Get("CourseSummary")` and `DataClient.Changed("CourseSummary", callback)`. Publish `{}` to clear the display when access changes. The game decides when to refresh after writes on other servers.

After the store call yields, recheck any permissions that could have changed before sending sensitive fields. A successful write does not grant read access.

## Global-only servers

For a server that only needs shared records, remove the example private registration and keep the course registration, adapter factory and `Start` call. Disable or omit `DataFrameworkClientInit` in this configuration. There are no player sessions or client remotes, and `WaitForLoad` returns false.

Use the same handler with `GetGlobal`, `CreateGlobal` and `UpdateGlobal`. Skip the `Replicate` call in the example above. Register a private handler if you need the player lifecycle and client API.

## Read consistency

The default adapter uses Roblox's [four-second local read cache](https://create.roblox.com/docs/cloud-services/data-stores/versioning-listing-and-caching#caching). Another server's write may take time to appear in `GetGlobal`. Make decisions that change stored state inside `UpdateGlobal`, and use its returned payload after success.

On shutdown the service rejects new writes with `Cancelled` and waits for outstanding writes within the shared shutdown timeout. A timeout is logged as [409](errors.md).
