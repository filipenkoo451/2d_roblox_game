--!strict
-- Real sprite art uploaded to Roblox. A name listed here replaces its code-drawn
-- placeholder; anything missing falls back to PixelSprites' text grids.
-- Sources live in assets/sprites/. `flash` is a white silhouette of the same
-- sprite, used for the hit flash.

export type Sheet = { image: string, flash: string?, size: number }

local SpriteSheets: { [string]: Sheet } = {
	Ember = {
		image = "rbxassetid://107351735440021",
		flash = "rbxassetid://136679504415735",
		size = 128, -- px, square frame
	},
}

return SpriteSheets
