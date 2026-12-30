--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local DataFramework = ServerScriptService.DataFramework
local ClientStore = require(ReplicatedStorage.DataFrameworkShared.Client.ClientStore)
local DataSchema = require(DataFramework.Config.DataSchema)
local DataService = require(DataFramework.Data.DataService)
local FakeEnvironment = require(DataFramework.Tests.FakeEnvironment)
local Harness = require(DataFramework.Tests.Harness)
local MockAdapter = require(DataFramework.Adapters.MockAdapter)
local SchemaTypes = require(DataFramework.Config.SchemaTypes)

type Record = { Count: number, Internal: string }

local function schema(name: string): SchemaTypes.GlobalSchema<Record>
	return {
		Version = 1,
		Migrations = {},
		StoreType = "Global",
		StoreName = name,
		Decode = function(raw: unknown): Record?
			if type(raw) ~= "table" then
				return nil
			end
			local fields = raw :: { [string]: unknown }
			local count = fields.Count
			local internal = fields.Internal
			if type(count) == "number" and count >= 0 and count < math.huge and type(internal) == "string" then
				return { Count = count, Internal = internal }
			end
			return nil
		end,
	}
end

local function handler(
	namespace: string,
	definition: SchemaTypes.GlobalSchema<Record>
): DataService.GlobalHandler<Record>
	return { Namespace = namespace, Schema = definition }
end

return function(): boolean
	local t = Harness.new("Phase17")
	local world = FakeEnvironment.new(1000)
	local one = schema("TestA")
	local two = schema("TestB")
	t.Check("Reject duplicate store ownership", not pcall(function()
		DataSchema.IndexSchemas({ A = one, B = schema(one.StoreName) })
	end))
	t.Check(
		"Player schema registered by identity",
		DataSchema.ByStore[DataSchema.STORE_NAME] == DataSchema.Schemas.Player
	)
	two.Version = 3
	t.Check("Reject incomplete chain at registration", not pcall(function()
		DataSchema.IndexSchemas({ B = two })
	end))
	two.Migrations[1] = function(record: SchemaTypes.Record)
		local legacy = record.Data
		assert(type(legacy) == "number", "Expected legacy count")
		record.Data = legacy + 1
	end
	two.Migrations[2] = function(record: SchemaTypes.Record)
		assert(record.SchemaVersion == 2, "Expected the second migration step")
		record.Data = { Count = record.Data, Internal = "upgraded" }
	end
	local service = DataService.new(world.Environment, nil, { First = one, Second = two })
	t.Check("Reject unregistered schema with matching store name", not pcall(function()
		service:RegisterHandler(handler("Unknown", schema(one.StoreName)))
	end))
	local private: DataService.PrivateHandler<number> = {
		Namespace = "Local",
		Default = function()
			return 0
		end,
		Sanitize = function(raw: unknown)
			return if type(raw) == "number" then raw else 0
		end,
		Load = function() end,
		Save = function()
			return 0
		end,
	}
	local first = handler("First", one)
	local other = handler("Other", two)
	local shared = handler("Shared", one)
	service:RegisterHandler(private)
	service:RegisterHandler(first)
	service:RegisterHandler(other)
	service:RegisterHandler(shared)
	t.Check("Reserved store rejected", not pcall(function()
		DataSchema.IndexSchemas({ Bad = schema(DataSchema.STORE_NAME) })
	end))
	t.Check("Duplicate namespace rejected", not pcall(function()
		service:RegisterHandler(handler(private.Namespace, one))
	end))
	local players = MockAdapter.new()
	local a, b = MockAdapter.new(), MockAdapter.new()
	local opened = 0
	service:Start(players, { MaxAttempts = 2, Wait = function() end }, MockAdapter.new(), function(name)
		opened += 1
		return if name == one.StoreName then a else b
	end)
	t.Equal("One adapter per named store", opened, 2)
	t.Check("Registration uses identity", not pcall(function()
		service:GetGlobal(handler(first.Namespace, one), "1")
	end))
	t.Equal("Invalid ID", service:GetGlobal(first, ""), "InvalidId")
	t.Equal("Oversized key", service:GetGlobal(first, string.rep("a", 45)), "InvalidId")
	t.Equal("Invalid keys never hit the store", a:CallCount(), 0)
	local original = { Count = 1, Internal = "server only" }
	local function increment(record: Record): Record
		return { Count = record.Count + 1, Internal = record.Internal }
	end
	t.Equal("Read missing", service:GetGlobal(first, "1"), "Missing")
	t.Equal("Update cannot create", service:UpdateGlobal(first, "1", increment), "Missing")
	t.Equal("Create", service:CreateGlobal(first, "1", original), "Ok")
	t.Equal("Duplicate create", service:CreateGlobal(first, "1", increment(original)), "Exists")
	t.Equal("First physical store", a:Peek("First_1"), { SchemaVersion = 1, Data = original })
	t.Equal("Distinct namespace", service:GetGlobal(shared, "1"), "Missing")
	t.Equal("Independent store", service:CreateGlobal(other, "1", original), "Ok")
	t.Equal("Second physical store", b:Peek("Other_1"), { SchemaVersion = 3, Data = original })
	t.Equal("No player persistence", players:CallCount(), 0)

	local legacy = { SchemaVersion = 1, Data = 6 }
	b:UpdateAsync("Other_old", function()
		return legacy
	end)
	local migratedStatus, migrated = service:GetGlobal(other, "old")
	t.Equal("Read upgrades older schema", migratedStatus, "Ok")
	t.Equal("Steps run in order", migrated, { Count = 7, Internal = "upgraded" })
	t.Equal("Reads leave the stored version alone", b:Peek("Other_old"), legacy)
	t.Equal("Atomic upgrade and edit", service:UpdateGlobal(other, "old", increment), "Ok")
	t.Equal("Global upgrade has no player metadata", b:Peek("Other_old"), {
		SchemaVersion = 3,
		Data = { Count = 8, Internal = "upgraded" },
	})
	local broken = { SchemaVersion = 1, Data = "broken" }
	b:UpdateAsync("Other_broken", function()
		return broken
	end)
	t.Equal("Throwing migration", service:UpdateGlobal(other, "broken", increment), "MigrationFailed")
	t.Equal("Migration failure preserves source", b:Peek("Other_broken"), broken)
	local newer = { SchemaVersion = 2, Data = original }
	a:UpdateAsync("First_newer", function()
		return newer
	end)
	t.Equal("Future read blocked", service:GetGlobal(first, "newer"), "TooNew")
	t.Equal("Future edit blocked", service:UpdateGlobal(first, "newer", increment), "TooNew")
	t.Equal("Future record preserved", a:Peek("First_newer"), newer)

	-- Simulate a committed write whose acknowledgement never reaches the caller.
	local update = b.UpdateAsync
	local attempts = 0
	b.UpdateAsync = function(self, key, transform)
		local committed = update(self, key, transform)
		attempts += 1
		if attempts == 1 then
			error("lost write acknowledgement")
		end
		return committed
	end
	local replayStatus, replayed = service:UpdateGlobal(other, "1", function(current: Record): Record
		if current.Internal == "operation-1" then
			return current
		end
		return { Count = current.Count + 1, Internal = "operation-1" }
	end)
	t.Equal("Write retried after commit", attempts, 2)
	t.Equal("Idempotent retry succeeded", replayStatus, "Ok")
	t.Equal("Contribution applied once", replayed, { Count = 2, Internal = "operation-1" })

	t.Equal(
		"Cancel",
		service:UpdateGlobal(first, "1", function()
			return nil
		end),
		"Cancelled"
	)
	t.Equal(
		"Reject invalid output",
		service:UpdateGlobal(first, "1", function()
			return { Count = -1, Internal = "invalid" }
		end),
		"InvalidData"
	)
	a:BeforeCommit(function()
		service:UpdateGlobal(first, "1", increment)
	end)
	local status, result = service:UpdateGlobal(first, "1", increment)
	t.Equal("Concurrent update succeeds", status, "Ok")
	t.Equal("Both increments preserved", result, { Count = 3, Internal = original.Internal })
	a:UpdateAsync("First_bad", function()
		return "malformed"
	end)
	t.Equal("Reject corrupt read", service:GetGlobal(first, "bad"), "InvalidData")
	t.Equal("Reject corrupt write", service:UpdateGlobal(first, "bad", increment), "InvalidData")
	t.Equal("Preserve corrupt record", a:Peek("First_bad"), "malformed")
	a:FailNext(2)
	t.Equal("Retry exhaustion", service:UpdateGlobal(first, "1", increment), "Failed")
	a:FailNext(1)
	local readStatus, record = service:GetGlobal(first, "1")
	t.Equal("Transient failure recovered", readStatus, "Ok")
	assert(record, "Expected a recovered record")

	local viewer = world.Join("Viewer", 1)
	local outsider = world.Join("Outsider", 2)
	assert(service:WaitForLoad(viewer) and service:WaitForLoad(outsider), "Viewers failed to load")
	local replication = assert(service._replicationService, "Missing replication service")
	local client = ClientStore.new()
	local second = ClientStore.new()
	service:Replicate(viewer, "Summary", { Count = record.Count })
	world.Remotes:SimulateSnapshotRequest(viewer)
	world.Remotes:SimulateSnapshotRequest(outsider)
	replication:Flush()
	client:Apply(world.Remotes:ReplicatedTo(viewer)[1])
	second:Apply(world.Remotes:ReplicatedTo(outsider)[1])
	t.Equal("Only selected fields", client:Get("Summary"), { Count = 3 })
	t.Equal("Only selected viewer", second:Get("Summary"), nil)
	local updated, latest = service:UpdateGlobal(first, "1", increment)
	assert(updated == "Ok" and latest, "Expected an updated record")
	service:Replicate(viewer, "Summary", { Count = latest.Count })
	replication:Flush()
	client:Apply(world.Remotes:ReplicatedTo(viewer)[2])
	t.Equal("Delta", client:Get("Summary"), { Count = 4 })
	service:Replicate(viewer, "Summary", {})
	replication:Flush()
	client:Apply(world.Remotes:ReplicatedTo(viewer)[3])
	t.Equal("Access revoked", client:Get("Summary"), {})
	t.Equal("No unrelated deltas", #world.Remotes:ReplicatedTo(outsider), 1)
	service:Destroy()
	t.Check("Reject use after destroy", not pcall(function()
		service:GetGlobal(first, "1")
	end))

	local server = FakeEnvironment.new(1000)
	local globals = DataService.new(server.Environment, nil, { First = one })
	globals:RegisterHandler(first)
	globals:Start(players, nil, nil, function()
		return a
	end)
	local guest = server.Join("Guest", 3)
	t.Check("Global-only startup skips player loads", not globals:WaitForLoad(guest))
	t.Check("Global-only startup creates no remotes", globals._remotes == nil)
	t.Equal("Global-only read", globals:GetGlobal(first, "1"), "Ok")

	local completed = false
	a:BeforeCommit(function()
		task.wait()
	end)
	task.spawn(function()
		completed = globals:CreateGlobal(first, "pending", original) == "Ok"
	end)
	server.CloseServer()
	t.Check("Shutdown waits for outstanding writes", completed)
	t.Equal("Pending record persisted", a:Peek("First_pending"), { SchemaVersion = 1, Data = original })
	local calls = a:CallCount()
	t.Equal("Reject creates during shutdown", globals:CreateGlobal(first, "late", original), "Cancelled")
	t.Equal("Reject updates during shutdown", globals:UpdateGlobal(first, "1", increment), "Cancelled")
	t.Equal("Late writes never hit the store", a:CallCount(), calls)
	globals:Destroy()

	return t.Summary()
end
