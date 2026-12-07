--!strict

local Hex = require("../../src/Pure/Hex")
local Library = require("../../src/Pure/Library")
local Lists = require("../../src/Pure/Lists")

return {
	["hex accepts short, hashed and padded colors"] = function(expect)
		expect.equal(Hex.Parse(" #f80 "), "FF8800")
		expect.equal(Hex.Parse("ff8800"), "FF8800")
		expect.equal(Hex.Parse("nope"), nil)
		expect.equal(Hex.Parse("12345"), nil)
	end,

	["hex splits into channels"] = function(expect)
		local r, g, b = Hex.ToRgb("FF8001")

		expect.equal(r, 255)
		expect.equal(g, 128)
		expect.equal(b, 1)
	end,

	["lists change a copy and leave the original alone"] = function(expect)
		local list = { "a", "b", "c" }

		expect.equal(table.concat(Lists.Move(list, 1, 1), ""), "bac")
		expect.equal(table.concat(Lists.Move(list, 1, -1), ""), "abc")
		expect.equal(table.concat(Lists.Remove(list, 2), ""), "ac")
		expect.equal(table.concat(Lists.Add(list, "d"), ""), "abcd")
		expect.equal(table.concat(list, ""), "abc")
	end,

	["a taken name gets a number"] = function(expect)
		expect.equal(Lists.UniqueName({ "Mine", "Mine 2" }, "Mine"), "Mine 3")
		expect.equal(Lists.UniqueName({}, "Mine"), "Mine")
	end,

	["loading nothing gives no rules of its own"] = function(expect)
		local library = Library.Load(nil)

		expect.equal(#library.Custom, 0)
	end,

	["loading drops bad rules, duplicate names and unknown themes"] = function(expect)
		local library = Library.Load({
			Active = "Gone",
			Custom = {
				{ Name = "A", Rules = { { Text = "x", Hex = "#abc" }, { Text = "y", Hex = "zzz" }, 5 } },
				{ Name = "A", Rules = {} },
				{ Name = "StandardColored", Rules = {} },
			},
		})

		expect.equal(library.Active, "Default")
		expect.equal(#library.Custom, 1)
		expect.equal(#library.Custom[1].Rules, 1)
		expect.equal(library.Custom[1].Rules[1].Hex, "AABBCC")
	end,

	["old personal rules become a custom theme"] = function(expect)
		local library = Library.Load({
			Active = "StandardColored",
			Mine = { { Text = "Scri", Hex = "112233", Mode = "StartsWith" } },
		})

		expect.equal(library.Custom[1].Name, "My rules")
		expect.equal((Library.Match(library, "Props") :: any).Hex, "FBC02D")
		expect.equal(Library.Match(library, "Nothing"), nil)
	end,

	["an icon id keeps only its digits"] = function(expect)
		local library = Library.Load({
			Custom = { { Name = "A", Rules = { { Text = "Ui", Hex = "112233", Icon = "rbxassetid://123" } } } },
		})

		expect.equal(library.Custom[1].Rules[1].Icon, "123")
	end,

	["an rbxasset icon path is kept as is"] = function(expect)
		local path = "rbxasset://studio_svg_textures/Shared/InsertableObjects/Dark/Standard/Sound.png"
		local library = Library.Load({ Custom = { { Name = "A", Rules = { { Text = "sfx", Icon = path } } } } })

		expect.equal(library.Custom[1].Rules[1].Icon, path)
	end,

	["a fresh install starts on MaterialIcons, a lost theme falls back to Default"] = function(expect)
		expect.equal(Library.Load(nil).Active, "MaterialIcons")
		expect.equal(Library.Load({ Active = "" }).Active, "Default")
	end,

	["a rule may have no tint, but a bad tint is dropped"] = function(expect)
		local library = Library.Load({
			Custom = { { Name = "A", Rules = { { Text = "a", Icon = "1" }, { Text = "b", Hex = "zz" } } } },
		})

		expect.equal(#library.Custom[1].Rules, 1)
		expect.equal(library.Custom[1].Rules[1].Hex, nil)
	end,

	["Material gives specific icons first and keeps Roblox meanings"] = function(expect)
		local library = Library.Load({ Active = "MaterialIcons" })
		local function icon(name: string): string?
			local rule = Library.Match(library, name)

			return if rule then rule.Icon else nil
		end

		expect.equal(icon("Utils"), "86685110620403")
		expect.equal(icon("Backups"), "115647859824770")
		expect.equal(icon("Controllers"), "105886372340204")
		expect.equal(icon("Models"), "105841506432439")
		expect.equal(icon("ServerUtils"), "133142077124777")
		expect.equal(icon("Pure"), icon("Core"))
	end,

	["place presets load read-only with a suffix"] = function(expect)
		local place =
			Library.LoadPlace({ Themes = { { Name = "Ours", Rules = { { Text = "map", Hex = "112233" } } }, 5 } })
		local library = Library.Load(nil)
		library.Place = place

		expect.equal(#place, 1)
		expect.equal(place[1].Name, "Ours (place)")
		expect.equal(Library.Kind(library, "Ours (place)"), "Place")
		expect.equal(Library.Kind(library, "MaterialIcons"), "Built in")
		expect.equal(select(2, Library.Find(library, "Ours (place)")), true)
	end,

	["a theme you shared yourself is listed once"] = function(expect)
		local library = Library.Load({ Custom = { { Name = "Ours", Rules = {} } } })
		library.Me = 1
		library.Place = Library.LoadPlace({
			Themes = { { Name = "Ours", Rules = {}, Owner = 1 }, { Name = "Theirs", Rules = {}, Owner = 2 } },
		})

		local names = table.concat(Library.Names(library), ",")

		expect.equal(string.find(names, "Ours (place)", 1, true), nil)
		expect.equal(string.find(names, "Theirs (place)", 1, true) ~= nil, true)
	end,

	["a teammate's theme with your theme's name is still listed"] = function(expect)
		local library = Library.Load({ Custom = { { Name = "My theme", Rules = {} } } })
		library.Me = 1
		library.Place = Library.LoadPlace({ Themes = { { Name = "My theme", Rules = {}, Owner = 2 } } })

		local names = table.concat(Library.Names(library), ",")

		expect.equal(string.find(names, "My theme (place)", 1, true) ~= nil, true)
		expect.equal(Library.Kind(library, "My theme (place)"), "Place")
	end,

	["a name a teammate shares in the place is taken"] = function(expect)
		local library = Library.Load(nil)
		library.Me = 1
		library.Place = Library.LoadPlace({
			Themes = { { Name = "Theirs", Rules = {}, Owner = 2 }, { Name = "Ours", Rules = {}, Owner = 1 } },
		})

		expect.equal(Library.PlaceTaken(library, "Theirs"), true)
		expect.equal(Library.PlaceTaken(library, "Ours"), false)
		expect.equal(Library.PlaceTaken(library, "Free"), false)
	end,

	["place names lose their ending and only your own shares count"] = function(expect)
		expect.equal(Library.StripPlace("X (place)"), "X")
		expect.equal(Library.StripPlace("X"), "X")
		expect.equal(Library.StripPlace("(place) X"), "(place) X")

		local names = Library.SharedNames({
			{ Name = "Mine (place)", Rules = {}, Owner = 7 },
			{ Name = "Theirs (place)", Rules = {}, Owner = 8 },
			{ Name = "Nobody (place)", Rules = {} },
		}, 7, {})

		expect.equal(names.Mine, true)
		expect.equal(names.Theirs, nil)
		expect.equal(names.Nobody, nil)
	end,

	["renaming a theme changes only that theme, in a copy"] = function(expect)
		local custom = { { Name = "A", Rules = {} }, { Name = "B", Rules = {} } }
		local renamed = Library.Rename(custom, "A", "C")

		expect.equal(renamed[1].Name, "C")
		expect.equal(renamed[2], custom[2])
		expect.equal(custom[1].Name, "A")
	end,

	["a rename is refused for an empty, same, taken or shown name"] = function(expect)
		local library = {
			Active = "A",
			Custom = { { Name = "A", Rules = {} }, { Name = "B", Rules = {} } },
			Place = { { Name = "T (place)", Rules = {}, Owner = 8 } },
			Me = 7,
		}

		expect.equal(Library.CanRename(library, "A", "Z"), true)
		expect.equal(Library.CanRename(library, "A", ""), false)
		expect.equal(Library.CanRename(library, "A", "A"), false)
		expect.equal(Library.CanRename(library, "A", "B"), false)
		expect.equal(Library.CanRename(library, "A", "none"), false)
		expect.equal(Library.CanRename(library, "A", "T"), false)
		expect.equal(Library.CanRename(library, "A", "Z (place)"), false)
		expect.equal(Library.CanRename(library, "A", "b"), false)
		expect.equal(Library.CanRename(library, "A", "a"), true)
	end,

	["a name a teammate shares gets a free one"] = function(expect)
		local library = {
			Active = "T",
			Custom = { { Name = "T", Rules = {} } },
			Place = { { Name = "T (place)", Rules = {}, Owner = 8 } },
			Me = 7,
		}

		expect.equal(Library.FreeName(library, "T"), "T 2")
		expect.equal(Library.FreeName(library, "Free"), nil)
		expect.equal(Library.DisplayName("Default"), "None")
		expect.equal(Library.DisplayName("T (place)"), "T")
	end,

	["an entry with no owner is yours when you have a custom theme of that name"] = function(expect)
		local library = {
			Active = "Old",
			Custom = { { Name = "Old", Rules = {} } },
			Place = { { Name = "Old (place)", Rules = {} }, { Name = "Stray (place)", Rules = {} } },
			Me = 7,
		}
		local names = table.concat(Library.Names(library), ",")

		expect.equal(Library.SharedNames(library.Place, 7, library.Custom).Old, true)
		expect.equal(Library.SharedNames(library.Place, 7, library.Custom).Stray, nil)
		expect.equal(Library.PlaceTaken(library, "Old"), false)
		expect.equal(Library.PlaceTaken(library, "Stray"), true)
		expect.equal(string.find(names, "Old (place)", 1, true), nil)
		expect.equal(string.find(names, "Stray (place)", 1, true) ~= nil, true)
	end,

	["saving keeps another window's themes unless this session removed them"] = function(expect)
		local saved = { { Name = "A", Rules = {} }, { Name = "Other", Rules = {} }, { Name = "Gone", Rules = {} } }
		local mine = { { Name = "B", Rules = {} }, { Name = "A", Rules = { Library.NewRule() } } }
		local merged = Library.MergeCustom(saved, mine, { Gone = true })
		local names = {}

		for _, theme in merged do
			table.insert(names, theme.Name)
		end

		expect.equal(table.concat(names, ","), "B,A,Other")
		expect.equal(#merged[2].Rules, 1)
	end,

	["the applied theme resolves to yours, a teammate's, a built-in one or nothing"] = function(expect)
		local custom = { { Name = "Mine", Rules = {} } }
		local place = Library.LoadPlace({
			Themes = { { Name = "Mine", Rules = {}, Owner = 8 }, { Name = "Theirs", Rules = {}, Owner = 8 } },
		})

		expect.equal(Library.ResolveApplied({}, custom, place, 7), nil)
		expect.equal(Library.ResolveApplied({ Applied = "" }, custom, place, 7), "")
		expect.equal(Library.ResolveApplied({ Applied = "Default", AppliedOwner = 0 }, custom, place, 7), "Default")
		expect.equal(Library.ResolveApplied({ Applied = "Mine", AppliedOwner = 7 }, custom, place, 7), "Mine")
		expect.equal(Library.ResolveApplied({ Applied = "Mine", AppliedOwner = 8 }, custom, place, 7), "Mine (place)")
		expect.equal(
			Library.ResolveApplied({ Applied = "Theirs", AppliedOwner = 8 }, custom, place, 7),
			"Theirs (place)"
		)
		expect.equal(Library.ResolveApplied({ Applied = "Theirs", AppliedOwner = 9 }, custom, place, 7), "")
	end,
}
