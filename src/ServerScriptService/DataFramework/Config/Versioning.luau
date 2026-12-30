--!strict
--@Splay

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local PlayerSchema = require(ServerScriptService.DataFramework.Config.Schemas.PlayerSchema)
local SchemaTypes = require(ServerScriptService.DataFramework.Config.SchemaTypes)
local TableUtil = require(ReplicatedStorage.DataFrameworkShared.Shared.TableUtil)

export type Record = SchemaTypes.Record
export type MigrateStatus = "Ok" | "TooNew" | "Invalid" | "MigrationFailed"
export type Migration = SchemaTypes.Migration
export type MigrationTable = SchemaTypes.MigrationTable

local Versioning = {}
Versioning.Migrations = PlayerSchema.Migrations

local function validVersion(value: unknown): boolean
	return type(value) == "number" and value >= 0 and value <= 2147483647 and value == math.floor(value)
end

function Versioning.Validate(target: number, steps: MigrationTable)
	assert(validVersion(target) and target >= 1, "Schema version must be a positive integer")
	assert(type(steps) == "table", "Expected a migration table")
	for version = 1, target - 1 do
		assert(type(steps[version]) == "function", ("Missing migration from version %d"):format(version))
	end
	for version, step in steps do
		assert(validVersion(version) and version < target and type(step) == "function", "Invalid migration step")
	end
end

function Versioning.IsTooNew(raw: unknown): boolean
	if type(raw) ~= "table" then
		return false
	end
	local version = (raw :: Record).SchemaVersion
	return type(version) == "number" and version > PlayerSchema.Version
end

-- The third result identifies the source version of a missing or failed step.
-- No player defaults or metadata are ever applied to other schemas.
function Versioning.Upgrade(raw: unknown, target: number, steps: MigrationTable): (MigrateStatus, Record?, number?)
	assert(validVersion(target), "Invalid target schema version")
	assert(type(steps) == "table", "Expected a migration table")
	if type(raw) ~= "table" then
		return "Invalid", nil, nil
	end
	local record = raw :: Record
	local version = record.SchemaVersion
	if type(version) ~= "number" or not validVersion(version) then
		return "Invalid", nil, nil
	elseif version > target then
		return "TooNew", nil, nil
	elseif version == target then
		return "Ok", record, nil
	end

	local working = TableUtil.DeepCopy(record)
	while version < target do
		local step = steps[version]
		if not step or not pcall(step, working) then
			return "MigrationFailed", nil, version
		end
		version += 1
		working.SchemaVersion = version
	end
	return "Ok", working, nil
end

-- Existing player entry point. Only player records receive structural repairs.
function Versioning.Migrate(raw: unknown, targetVersion: number?, migrations: MigrationTable?): (MigrateStatus, Record?)
	local status, record =
		Versioning.Upgrade(raw, targetVersion or PlayerSchema.Version, migrations or PlayerSchema.Migrations)
	if not record then
		return status, nil
	end
	-- Never let a migration change session ownership or let the repair pass
	-- turn an accidentally discarded player payload into a fresh profile.
	if record == raw then
		if type(record.Data) ~= "table" then
			return "Invalid", nil
		end
	elseif type(raw) == "table" then
		local source = raw :: Record
		if not TableUtil.DeepEqual(source.Lock, record.Lock) or type(record.Data) ~= "table" then
			return "MigrationFailed", nil
		end
	end
	PlayerSchema.Repair(record)
	return status, record
end

return Versioning
