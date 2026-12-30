--!strict
--@Splay

local ServerScriptService = game:GetService("ServerScriptService")
local DataFramework = ServerScriptService.DataFramework
local DataService = require(DataFramework.Data.DataService)
local FakeEnvironment = require(DataFramework.Tests.FakeEnvironment)
local Harness = require(DataFramework.Tests.Harness)
local ProductionFixture = require(DataFramework.Tests.Production.ProductionFixture)
local SchemaTypes = require(DataFramework.Config.SchemaTypes)

return function(adapter: ProductionFixture.Adapter): boolean
	local t = Harness.new("Production6")
	local schema: SchemaTypes.GlobalSchema<number> = {
		StoreType = "Global",
		StoreName = "GlobalTest",
		Version = 1,
		Migrations = {},
		Decode = function(raw: unknown): number?
			return if type(raw) == "number" and math.abs(raw) < math.huge then raw else nil
		end,
	}
	local handler: DataService.GlobalHandler<number> = { Namespace = "GlobalTest", Schema = schema }
	local id = tostring(ProductionFixture.NewRunId())
	local world = FakeEnvironment.new(1000)
	local service = DataService.new(world.Environment, nil, { Test = schema })
	service:RegisterHandler(handler)
	service:Start(nil, nil, nil, function()
		return adapter
	end)

	t.Equal("Create a shared record", service:CreateGlobal(handler, id, 10), "Ok")
	t.Equal("Duplicate create preserves the score", service:CreateGlobal(handler, id, 100), "Exists")
	local status, value = service:UpdateGlobal(handler, id, function(score)
		return math.max(score, 20)
	end)
	t.Equal("Update the score", status, "Ok")
	t.Equal("Keep the higher score", value, 20)
	local readStatus, stored = service:GetGlobal(handler, id)
	t.Equal("Read the record", readStatus, "Ok")
	t.Equal("Read back the new score", stored, 20)
	service:Destroy()
	return t.Summary()
end
