# Client API

`DataFrameworkClientInit` calls `DataClient.Start()` once. Other LocalScripts can require the same module to read the latest replicated tables. Skip the client bootstrap for [global-only servers](global-records.md#global-only-servers).

## Methods

| Method | Purpose |
|---|---|
| `Get(key)` | Reads a replicated value. |
| `Changed(key, callback)` | Subscribes to changes for a replicated value. |
| `IsReady()` | Checks whether client replication is ready. |
| `WaitUntilReady()` | Waits until the client API is ready. |
| `Request(name, payload)` | Sends a request and receives its response. |
| `Send(name, payload)` | Sends a message without waiting for a response. |

## Watch a table

```lua
--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataClient = require(ReplicatedStorage.DataFrameworkShared.Client.DataClient)

DataClient.WaitUntilReady()
local function display(summary: unknown)
    print("Course summary", summary)
end

local disconnect = DataClient.Changed("CourseSummary", display)
display(DataClient.Get("CourseSummary"))
script.Destroying:Connect(disconnect)
```

Readiness means the first snapshot has arrived. A specific key can still be absent. The server chooses which fields each viewer receives.

## Send a request

`Request` yields and returns a result with `Success`, optional `Reason` and optional `Data`. Use `Send` for messages that need no reply.

```lua
local result = DataClient.Request("ReadBalance", {})
if result.Success and result.Data then
    print(result.Data.Coins)
else
    warn(result.Reason)
end
```

Register the [matching server route](replication.md#handle-a-request) before calling this example.
