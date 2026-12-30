--!strict
--@Splay
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataClient = require(ReplicatedStorage.DataFrameworkShared.Client.DataClient)

DataClient.Start()
