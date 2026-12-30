--!strict
--@Splay

export type Adapter = {
	GetAsync: (self: Adapter, key: string) -> any,
	UpdateAsync: (self: Adapter, key: string, transform: (any?) -> any?) -> any?,
	GetBudget: ((self: Adapter) -> number)?,
}

return {}
