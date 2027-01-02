--!strict
-- The test menu, a page of the camcorder's menu (Deck): everybody who is here, places to go straight to, and whatever else there is to try.
-- Only the owner and whoever the owner has let in ever have it: it is only made when the server hands over the list (Spots.names), and the server asks again who you are
-- every time you pick something.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local Keys = require(script.Parent:WaitForChild("Keys"))
local Look = require(script.Parent:WaitForChild("Look"))
local Deck = require(script.Parent:WaitForChild("Deck"))
local Menu = { there = false }
local HIGH, GAP = 46, 6 -- of a button; between two
local KEYS = { Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three, Enum.KeyCode.Four, Enum.KeyCode.Five, Enum.KeyCode.Six, Enum.KeyCode.Seven, Enum.KeyCode.Eight, Enum.KeyCode.Nine, Enum.KeyCode.Zero,
	Enum.KeyCode.Minus, Enum.KeyCode.Equals, Enum.KeyCode.LeftBracket, Enum.KeyCode.RightBracket, Enum.KeyCode.Semicolon, Enum.KeyCode.Quote }
local SIGNS = { [10] = "0", [11] = "-", [12] = "=", [13] = "[", [14] = "]", [15] = ";", [16] = "'" }
local px = Look.px

-- how many next to each other on your screen, and how wide one is, in our measure
function Menu.sizes(): (number, number)
	local w = Deck.wide()
	local across = w >= 600 and 3 or 2
	return across, (w - GAP * (across - 1)) / across
end

-- names: the places, and kinds: the heading each of them is under.  go: you picked this one, or this player.  light: the lamps, darker or brighter
function Menu.load(names: { string }, kinds: { string }, go: (number | Player) -> (), light: (string) -> ())
	if Menu.there then return end
	Menu.there = true
	local function pick(i: number | Player)
		Deck.show(false)
		go(i)
	end
	Deck.add("test", "Test", 4, function(page: ScrollingFrame)
		local across, one = Menu.sizes()
		local keys = UserInputService.KeyboardEnabled
		local y, n = 2, 0
		local function head(words: string)
			if n > 0 then y += math.ceil(n / across) * (HIGH + GAP) + 10 end
			n = 0
			Look.text(page, words, px(20), { Name = "Head", TextColor3 = Look.WARM, Position = UDim2.fromOffset(0, px(y)), Size = UDim2.new(1, 0, 0, px(24)) })
			y += 30
		end
		local function press(name: string, words: string, what: () -> ())
			local b = Look.plate(page, name, words, px(20), { Position = UDim2.fromOffset(px(n % across * (one + GAP)), px(y + n // across * (HIGH + GAP))), Size = UDim2.fromOffset(px(one), px(HIGH)), TextTruncate = Enum.TextTruncate.AtEnd })
			b.Activated:Connect(what)
			n += 1
		end
		head("Go to a player")
		for _, p in Players:GetPlayers() do if p ~= Players.LocalPlayer then press("Player", p.DisplayName, function() pick(p) end) end end
		if n == 0 then
			Look.text(page, "Nobody else is here", px(20), { Name = "Alone", TextTransparency = 0.45, Position = UDim2.fromOffset(0, px(y)), Size = UDim2.new(1, 0, 0, px(24)) })
			y += 34
		end
		-- (each kind once, in the order they come in)
		local done: { [string]: boolean } = {}
		for _, kind in kinds do
			if done[kind] then continue end
			done[kind] = true
			head(kind)
			for i, name in names do if kinds[i] == kind then press(name, keys and i <= #KEYS and (SIGNS[i] or i) .. "  " .. name or name, function() pick(i) end) end end
		end
		head("Lamps")
		for _, name in { "Darker", "Normal", "Brighter" } do press(name, name, function() light(name) end) end
		y += math.ceil(n / across) * (HIGH + GAP) + 8
		page.AutomaticCanvasSize, page.CanvasSize = Enum.AutomaticSize.None, UDim2.fromOffset(0, px(y))
	end)
	local function again() Deck.again("test") end
	Players.PlayerAdded:Connect(again)
	Players.PlayerRemoving:Connect(function() task.defer(again) end)
	-- with a keyboard: T, and then the number
	UserInputService.InputBegan:Connect(function(input, used)
		if used or not Deck.can() then return end
		if Keys.is(input, "test") then
			Deck.turn("test")
			return
		end
		local i = Deck.open and Deck.page == "test" and not Keys.busy and table.find(KEYS, input.KeyCode)
		if i and names[i] then pick(i) end
	end)
end
return Menu
