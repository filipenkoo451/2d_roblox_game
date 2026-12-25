--!strict
-- What App hands to the HUD and every screen.

local Kit = require(script.Parent:WaitForChild("Kit"))
local Store = require(script.Parent:WaitForChild("Store"))
local Types = require(script.Parent:WaitForChild("Types"))

export type Changed = { [string]: boolean }

export type Context = {
	kit: Kit.Kit,
	store: Store.Store,
	act: (name: string, ...any) -> (), -- sends a request to the server
	saveVolumes: (music: number, effects: number) -> (),
	saveAmbient: (on: boolean) -> (),
	open: (screen: string, arg: any?) -> (),
	toggle: (screen: string) -> (),
	now: () -> number, -- server time
	onTick: (() -> ()) -> (), -- runs now and then 4 times a second while the owner is on screen
	findDragon: (uid: string?) -> Types.Dragon?,
	isSurprise: (dragon: Types.Dragon) -> boolean, -- its hatch scene is still to come, so don't show it yet
	-- Small window on top of this one. Returns its content frame and a close function.
	dialog: (title: string, w: number, h: number) -> (Frame, () -> ()),
	arg: any?, -- what open() was called with
}

-- A screen fills `content` (WIDTH x HEIGHT art pixels) and returns its refresh.
export type Screen = {
	title: string,
	icon: string,
	winter: boolean?, -- drawn in the winter event's own look (UI/Winter)
	build: (ctx: Context, content: Frame) -> (changed: Changed?) -> (),
}

return { WIDTH = 570, HEIGHT = 240 }
