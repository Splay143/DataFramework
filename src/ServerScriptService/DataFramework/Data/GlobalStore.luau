--!strict

local ServerScriptService = game:GetService("ServerScriptService")
local DataFramework = ServerScriptService.DataFramework
local DataSchema = require(DataFramework.Config.DataSchema)
local SchemaTypes = require(DataFramework.Config.SchemaTypes)
local StoreHandler = require(DataFramework.Data.StoreHandler)
local Versioning = require(DataFramework.Config.Versioning)

export type GlobalSchema<T> = SchemaTypes.GlobalSchema<T>

export type GlobalHandler<T> = {
	Schema: GlobalSchema<T>,
	Namespace: string,
	Load: nil,
	Storage: nil,
	Required: nil,
	StoreName: nil,
	StoreType: nil,
}

export type Status =
	"Ok"
	| "Missing"
	| "Exists"
	| "Cancelled"
	| "InvalidData"
	| "TooNew"
	| "MigrationFailed"
	| "InvalidId"
	| "Failed"
export type AdapterFactory = (storeName: string) -> StoreHandler.Adapter
export type Registration = { Handler: unknown, StoreName: string, Schema: DataSchema.Schema }
export type Stores = { [string]: StoreHandler.StoreHandler }

local GlobalStore = {}

function GlobalStore.Register<T>(handler: GlobalHandler<T>, schemas: { [string]: DataSchema.Schema }): Registration
	assert(handler.Storage == nil and handler.Required == nil, "Storage and Required are private handler options")
	assert(handler.StoreType == nil and handler.StoreName == nil, "Global storage is defined by the schema")
	assert(#handler.Namespace <= 48 and handler.Namespace:match("^%w+$"), "Expected an alphanumeric global namespace")
	local schema = handler.Schema
	assert(type(schema) == "table" and schema.StoreType == "Global", "Expected a global schema")
	assert(schemas[schema.StoreName] == schema, "Unregistered global schema")
	assert(type(schema.Decode) == "function", "Global schemas require Decode")
	return { Handler = handler, StoreName = schema.StoreName, Schema = schema }
end

function GlobalStore.Open(
	registrations: { [string]: Registration },
	factory: AdapterFactory,
	options: StoreHandler.Options?
): Stores
	local stores: Stores = {}
	for _, registration in registrations do
		local name = registration.StoreName
		if not stores[name] then
			local adapter = factory(name)
			assert(adapter ~= nil, "Missing global datastore adapter")
			stores[name] = StoreHandler.new(name, adapter, options)
		end
	end
	return stores
end

local function keyFor(namespace: string, id: string): string?
	if type(id) ~= "string" or #namespace + 1 + #id > 50 or not id:match("^[%w_%-]+$") then
		return nil
	end
	return namespace .. "_" .. id
end

-- The envelope is private to persistence. Handlers only receive the payload.
local function decodeRecord<T>(schema: GlobalSchema<T>, raw: unknown): (Status, T?)
	local status, record = Versioning.Upgrade(raw, schema.Version, schema.Migrations)
	if status == "TooNew" or status == "MigrationFailed" then
		return status, nil
	end
	if not record or record.Data == nil then
		return "InvalidData", nil
	end
	local value = schema.Decode(record.Data)
	if value == nil then
		return "InvalidData", nil
	end
	return "Ok", value
end

function GlobalStore.Get<T>(store: StoreHandler.StoreHandler, handler: GlobalHandler<T>, id: string): (Status, T?)
	local key = keyFor(handler.Namespace, id)
	if not key then
		return "InvalidId", nil
	end
	local status, raw: unknown = store:Get(key)
	if status ~= "Ok" then
		return "Failed", nil
	elseif raw == nil then
		return "Missing", nil
	end
	return decodeRecord(handler.Schema, raw)
end

-- Decode and transform must not yield or have side effects. Conflicts can replay
-- them, and a retry after an ambiguous commit requires an idempotent operation.
function GlobalStore.Write<T>(
	store: StoreHandler.StoreHandler,
	handler: GlobalHandler<T>,
	id: string,
	transform: ((T) -> T?)?,
	initial: T?
): (Status, T?)
	local key = keyFor(handler.Namespace, id)
	if not key then
		return "InvalidId", nil
	end
	local reason: Status = "Cancelled"
	local status, result: unknown = store:Update(key, function(raw: unknown): Versioning.Record?
		local candidate = initial
		if raw ~= nil then
			local readStatus, current = decodeRecord(handler.Schema, raw)
			if current == nil then
				reason = readStatus
				return nil
			end
			if not transform then
				reason = "Exists"
				return nil
			end
			candidate = transform(current)
			if candidate == nil then
				reason = "Cancelled"
				return nil
			end
		elseif transform then
			reason = "Missing"
			return nil
		end
		reason = "InvalidData"
		local value = handler.Schema.Decode(candidate)
		if value == nil then
			return nil
		end
		return { SchemaVersion = handler.Schema.Version, Data = value }
	end)
	if status == "Cancelled" then
		return reason, nil
	elseif status ~= "Ok" then
		return "Failed", nil
	end
	return decodeRecord(handler.Schema, result)
end

return GlobalStore
