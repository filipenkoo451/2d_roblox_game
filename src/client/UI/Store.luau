--!strict
-- Holds the latest state and tells screens which parts changed.

local Types = require(script.Parent:WaitForChild("Types"))

local Store = {}
Store.__index = Store

type Changed = { [string]: boolean }
type Data = { state: Types.State, listeners: { [number]: (Changed) -> () }, nextId: number }
export type Store = typeof(setmetatable({} :: Data, Store))

function Store.new(state: Types.State): Store
	return setmetatable({ state = state, listeners = {}, nextId = 0 } :: Data, Store)
end

-- Replaces whole top-level parts, e.g. patch({ player = newPlayer, eggs = newEggs }).
function Store.patch(self: Store, parts: { [string]: any })
	local changed: Changed = {}
	for key, value in parts do
		(self.state :: any)[key] = value
		changed[key] = true
	end
	for _, listener in table.clone(self.listeners) do
		listener(changed)
	end
end

-- Returns a function that stops listening.
function Store.onChange(self: Store, listener: (Changed) -> ()): () -> ()
	self.nextId += 1
	local id = self.nextId
	self.listeners[id] = listener
	return function()
		self.listeners[id] = nil
	end
end

return Store
