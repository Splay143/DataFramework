--!strict
--@Splay

local ServerScriptService = game:GetService("ServerScriptService")
local Config = ServerScriptService.DataFramework.Config
local PlayerSchema = require(Config.Schemas.PlayerSchema)
local SchemaTypes = require(Config.SchemaTypes)
local Versioning = require(Config.Versioning)

local DataSchema = {}

-- Register each schema once here. Handlers reference these modules by identity.
-- Schema modules must not require DataSchema.
local schemas = {
	Player = PlayerSchema,
	-- Example = require(Config.Schemas.ExampleSchema),
}

-- Keep the existing player API while the schema owns its data and key format.
export type Lock = PlayerSchema.Lock
export type Meta = PlayerSchema.Meta
export type PlayerData = PlayerSchema.PlayerData
export type PlayerRecord = PlayerSchema.PlayerRecord

DataSchema.CURRENT_VERSION = PlayerSchema.Version
DataSchema.STORE_NAME = PlayerSchema.StoreName
DataSchema.KEY_PREFIX = PlayerSchema.KEY_PREFIX
DataSchema.SectionKeys = PlayerSchema.SectionKeys
DataSchema.DEFAULT_DATA = PlayerSchema.DEFAULT_DATA
DataSchema.KeyFor = PlayerSchema.KeyFor
DataSchema.SecondaryKeyFor = PlayerSchema.SecondaryKeyFor
DataSchema.NewData = PlayerSchema.NewData
DataSchema.NewSection = PlayerSchema.NewSection
DataSchema.NewRecord = PlayerSchema.NewRecord

DataSchema.Timing = {
	StaleLockSeconds = 300,
	AutosaveMinSeconds = 60,
	AutosaveMaxSeconds = 120,
	MinSaveGapSeconds = 15,
	PlayerGuiWaitSeconds = 30,

	AcquireRetryWindowSeconds = 10,
	AcquireRetryIntervalSeconds = 2,

	UnreleasedRetryBaseSeconds = 5,
	UnreleasedRetryMaxSeconds = 30,
	UnreleasedRetryWindowSeconds = 600,
	UnreleasedRetryTickSeconds = 1,
	LogFlushTickSeconds = 5,

	ReleaseWaitSeconds = 10, -- how long a prev rejoining player waits for release
	ShutdownTimeoutSeconds = 25,
}

-- Retry/backoff for StoreHandler.
-- MaxAttempts includes the initial attempt.
DataSchema.Store = {
	MaxAttempts = 5,
	BaseBackoffSeconds = 1,
	MaxBackoffSeconds = 8,

	SaveQueueTickSeconds = 5,
	SaveQueueBudgetFraction = 0.5, -- spend at most half the available budget per tick; Acquire/Release share the same pool
	SaveQueueCooldownSeconds = 10, -- pause the whole queue after a real save failure
}

DataSchema.IncidentStore = {
	Enabled = false, --opt in: spends datastore requests
	StoreName = "PlayerDataIncidents",
	KeyPrefix = "Incident_",
	QueueCapacity = 50,
	MaxWritesPerMinute = 10,
	BudgetReserve = 50,
	MaxAttempts = 3,
	FinalFlushMaxWrites = 10, -- at shutdown the caps are ignored, but this bounds how long the flush can take
}

DataSchema.IncidentWebhook = {
	Enabled = false, -- turn on only after setting Url, which must be an https:// relay
	Url = "", -- relay url; keep this a secret.
	BanLogWebhook = {
		Enabled = false,
		Url = "", -- relay url; keep this a secret.
	},
	QueueCapacity = 50,
	MaxPostsPerMinute = 10,
	MaxAttempts = 3,
	FinalFlushMaxPosts = 3,
}

DataSchema.Limits = {
	MaxInt = 2147483647,
	MaxIdLength = 64,
	FutureTimeSkewSeconds = 300,
	MaxSecondaryNamespaceLength = PlayerSchema.MaxSecondaryNamespaceLength,
}

DataSchema.Messaging = {
	MaxPayloadBytes = 900,
	MaxTopicLength = 80,
}

DataSchema.Replication = {
	IntervalSeconds = 0.1,

	SnapshotRequestCapacity = 3,
	SnapshotRequestRefillPerSecond = 0.5,
}

DataSchema.Requests = {
	RequestCapacity = 10,
	RequestRefillPerSecond = 5,
	SendCapacity = 30,
	SendRefillPerSecond = 15,
}

-- Security: how rejected client calls are scored. ViolationClassifier explains each reason.
DataSchema.Security = {
	--Off: ignore everything. LogOnly: Log what would happen. Enforce: Act
	Mode = "LogOnly",

	--Kick-and-after flag offences that reach this many flags = ban. Live in server memory
	BanAfterFlags = 3,

	--1 day by default. Passed all tests in testing, production safety can't be guaranteed.
	--Keep this short until it has been proven safe in production.
	BanDurationSeconds = 86400, -- -1 = perm
	BanAltAccounts = true,
	ApplyDeviceBlock = false,
	--Any devs
	ExemptUserIds = {} :: { number },

	--This many players hitting same unknown route inside the window is not an attack
	MassTriggerPlayers = 3,
	MassTriggerWindowSeconds = 60,

	-- Reasons: own client can never produce (extra arguments, a malformed route or payload, an unknown route).
	-- true: acted on at once.
	--false: they only add InstantFallbackWeight, for games whose client code
	-- calls the remotes directly instead of going through DataClient.Request and DataClient.Send.
	InstantActions = true,
	InstantFallbackWeight = 25,

	-- Reasons that only matter when they keep happening.
	Weights = {
		RateLimited = 2, -- lag and double clicks look the same
		SnapshotRateLimited = 2,
		InvalidPayload = 25, -- NaN, infinity or an oversized payload; a dev bug can cause these
	},

	SeverityWeights = {
		Low = 5,
		Medium = 25,
		High = 50,
	},

	-- A player reaches the action at StrikeThreshold; the score drains by StrikeDecayPerSecond.
	StrikeThreshold = 100,
	StrikeDecayPerSecond = 0.5,
}

export type Schema = SchemaTypes.Schema

-- Index a registry by physical store so two schemas cannot own the same keys.
function DataSchema.IndexSchemas(registry: { [string]: Schema }): { [string]: Schema }
	local index: { [string]: Schema } = {}
	for _, schema in registry do
		local name = schema.StoreName
		assert(type(name) == "string" and #name > 0 and #name <= 41, "Invalid store name including _LiveTest suffix")
		assert(not name:match("_LiveTest$"), "Live test store names are reserved")
		assert(name ~= DataSchema.IncidentStore.StoreName, "Reserved store name")
		assert(name ~= PlayerSchema.StoreName or schema == PlayerSchema, "Reserved player store")
		assert(index[name] == nil, "Duplicate store name: " .. name)
		Versioning.Validate(schema.Version, schema.Migrations)
		index[name] = schema
	end
	return table.freeze(index)
end

DataSchema.ByStore = DataSchema.IndexSchemas(schemas)
DataSchema.Schemas = table.freeze(schemas)

return DataSchema
