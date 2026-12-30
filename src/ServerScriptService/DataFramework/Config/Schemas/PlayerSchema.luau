--!strict
--@Splay

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local SchemaTypes = require(ServerScriptService.DataFramework.Config.SchemaTypes)
local TableUtil = require(ReplicatedStorage.DataFrameworkShared.Shared.TableUtil)

local PlayerSchema = {}

export type Lock = {
	ServerId: string,
	SessionId: string,
	Time: number,
}

export type Meta = {
	CreatedAt: number,
	LastSaved: number,
	LastLogin: number,
}

--[[
	Define your player data sections here.

	Example:

		Currency: CurrencyData,
		Inventory: InventoryData,
		Progression: ProgressionData,
]]
export type PlayerData = {
	[string]: any,
	--[[ Put your data tables in load order here. ]]
}

export type PlayerRecord = {
	SchemaVersion: number,
	Lock: Lock?,
	Data: PlayerData,
	Meta: Meta,
}

-- Increment this when the persistent data structure changes and add the
-- corresponding migration to PlayerSchema.Migrations.
PlayerSchema.Version = 1

-- Keep this name stable across schema upgrades so existing records remain reachable.
PlayerSchema.StoreName = "PlayerData"
PlayerSchema.StoreType = "Private" :: "Private"
PlayerSchema.KEY_PREFIX = "Player_"
PlayerSchema.MaxSecondaryNamespaceLength = 24

-- A step at [n] upgrades a copy of the record from n to n + 1.
-- Never yield or perform external work. The migration runner advances SchemaVersion.
local migrations: SchemaTypes.MigrationTable = {}
PlayerSchema.Migrations = migrations

--[[
	Keep these in the same order as the PlayerData type above.

	Example:

		"Currency",
		"Inventory",
		"Progression",
]]
local SectionKeys: { string } = {
	--[[ Put your section names here in load order. ]]
}
PlayerSchema.SectionKeys = SectionKeys

--[[
	Define the default value for every PlayerData section here.

	Example:

		Currency = {
			Coins = 0,
		},

		Inventory = {
			Items = {},
		},
]]
local DEFAULT_DATA: PlayerData = {
	--[[ Put your default data here. ]]
}

PlayerSchema.DEFAULT_DATA = DEFAULT_DATA

local function isWholeNumber(value: number): boolean
	return value == math.floor(value) and value > -math.huge and value < math.huge
end

function PlayerSchema.KeyFor(userId: number): string
	assert(isWholeNumber(userId), "PlayerSchema.KeyFor: userId must be a whole number")

	return PlayerSchema.KEY_PREFIX .. tostring(userId)
end

function PlayerSchema.SecondaryKeyFor(userId: number, namespace: string): string
	assert(
		type(namespace) == "string" and namespace ~= "",
		"PlayerSchema.SecondaryKeyFor: namespace must be a non-empty string"
	)
	assert(
		#namespace <= PlayerSchema.MaxSecondaryNamespaceLength,
		"PlayerSchema.SecondaryKeyFor: namespace is too long for a DataStore key"
	)

	return PlayerSchema.KeyFor(userId) .. "_" .. namespace
end

function PlayerSchema.NewData(): PlayerData
	return TableUtil.DeepCopy(DEFAULT_DATA)
end

function PlayerSchema.NewSection(key: string): any
	local template = DEFAULT_DATA[key]

	assert(type(template) == "table", "PlayerSchema.NewSection: unknown section " .. tostring(key))

	return TableUtil.DeepCopy(template)
end

function PlayerSchema.NewRecord(now: number): PlayerRecord
	assert(isWholeNumber(now), "PlayerSchema.NewRecord: now must be a whole number (os.time())")

	return {
		SchemaVersion = PlayerSchema.Version,
		Lock = nil,
		Data = PlayerSchema.NewData(),
		Meta = {
			CreatedAt = now,
			LastSaved = 0,
			LastLogin = now,
		},
	}
end

function PlayerSchema.Repair(record: SchemaTypes.Record)
	assert(type(record.Data) == "table", "PlayerSchema.Repair: missing player data")
	local data = record.Data :: { [string]: unknown }
	for _, key in SectionKeys do
		if type(data[key]) ~= "table" then
			data[key] = PlayerSchema.NewSection(key)
		end
	end

	if type(record.Meta) ~= "table" then
		record.Meta = {}
	end

	local meta = record.Meta :: { [string]: unknown }
	if type(meta.CreatedAt) ~= "number" then
		meta.CreatedAt = 0
	end

	if type(meta.LastSaved) ~= "number" then
		meta.LastSaved = 0
	end

	if type(meta.LastLogin) ~= "number" then
		meta.LastLogin = 0
	end
end

local function validateSections()
	local sectionSet: { [string]: boolean } = {}

	for _, key in SectionKeys do
		assert(type(key) == "string" and key ~= "", "PlayerSchema: SectionKeys contains an invalid section name")

		assert(not sectionSet[key], "PlayerSchema: duplicate section key " .. key)

		assert(DEFAULT_DATA[key] ~= nil, "PlayerSchema: SectionKeys contains section without default data: " .. key)

		sectionSet[key] = true
	end

	for key in DEFAULT_DATA do
		assert(sectionSet[key], "PlayerSchema: default data section is missing from SectionKeys: " .. key)
	end
end

validateSections()
return PlayerSchema
