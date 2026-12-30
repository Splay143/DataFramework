--!strict

-- Schema modules import these contracts without loading the registry or services.
-- Global records persist as { SchemaVersion = n, Data = payload }. Each step
-- [n] edits a copy of that record in place before the runner advances to n + 1.
-- Do not yield, publish changes or touch external state. Throw to reject an upgrade.
export type Record = { [string]: unknown }
export type Migration = (record: Record) -> ()
export type MigrationTable = { [number]: Migration }

export type Schema = {
	StoreName: string,
	Version: number,
	Migrations: MigrationTable,
}

export type GlobalSchema<T> = Schema & {
	StoreType: "Global",
	-- Decode validates the payload on both read and write. Return nil on invalid input.
	Decode: (raw: unknown) -> T?,
}

return {}
