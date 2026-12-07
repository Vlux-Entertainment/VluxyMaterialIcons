--!strict

--[=[
	Collects the images a place uses, for the icon picker's "In place" tab: each image once, with the
	names of a few instances that use it. No Roblox API is used here.

	@class PlaceImages
]=]

local Rules = require("./Rules")

--[=[
	@interface Found
	@within PlaceImages
	.List { Image } -- the images in the order they were found
	.Seen { [string]: Image } -- each image by its cleaned icon
	.Skip { [string]: boolean } -- cleaned icons to leave out
	.Cap number -- the most images to keep
]=]
export type Image = { Icon: string, Names: { string } }
export type Found = { List: { Image }, Seen: { [string]: Image }, Skip: { [string]: boolean }, Cap: number }

local MAX_NAMES = 5

local PlaceImages = {}

--[=[
	@param skip { [string]: boolean } -- cleaned icons to leave out, such as the plugin's own
	@param cap number
	@return Found -- an empty collection
]=]
function PlaceImages.New(skip: { [string]: boolean }, cap: number): Found
	return { List = {}, Seen = {}, Skip = skip, Cap = cap }
end

--[=[
	@param found Found
	@param raw string -- an image property as read, such as "rbxassetid://123"
	@param name string -- the name of the instance that uses it
	@return boolean -- false once the collection is full
]=]
function PlaceImages.Add(found: Found, raw: string, name: string): boolean
	local icon = Rules.CleanIcon(raw)

	if not icon or found.Skip[icon] then
		return #found.List < found.Cap
	end

	local image = found.Seen[icon]

	if image then
		if #image.Names < MAX_NAMES and not table.find(image.Names, name) then
			table.insert(image.Names, name)
		end
	elseif #found.List < found.Cap then
		local added: Image = { Icon = icon, Names = { name } }
		found.Seen[icon] = added
		table.insert(found.List, added)
	end

	return #found.List < found.Cap
end

return PlaceImages
