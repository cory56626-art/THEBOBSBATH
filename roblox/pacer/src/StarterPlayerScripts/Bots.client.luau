-- The helper bots, on your screen: what they say goes in the chat (with their name, in their colour) and in a bubble
-- over their head, and you hear their footsteps on the carpet.

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")
local StarterGui = game:GetService("StarterGui")

local BotChatEv = RS:WaitForChild("PacerNet"):WaitForChild("BotChat")
local folder = workspace:WaitForChild("Bots")

local function escape(s: string): string
	return (s:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
end

local function botModel(id: number): Model?
	for _, m in folder:GetChildren() do
		if m:GetAttribute("BotId") == id then
			return m :: Model
		end
	end
	return nil
end

BotChatEv.OnClientEvent:Connect(function(id: number, name: string, text: string, color: string)
	local m = botModel(id)
	local head = m and m:FindFirstChild("Head") :: BasePart?
	if TextChatService.ChatVersion == Enum.ChatVersion.TextChatService then
		local channels = TextChatService:FindFirstChild("TextChannels")
		local general = channels and channels:FindFirstChild("RBXGeneral") :: TextChannel?
		if general then
			general:DisplaySystemMessage(`<font color="{color}">{escape(name)}:</font> <font color="#ffffff">{escape(text)}</font>`)
		end
		if head then
			pcall(function()
				TextChatService:DisplayBubble(head, text)
			end)
		end
	else
		pcall(function()
			StarterGui:SetCore("ChatMakeSystemMessage", { Text = `{name}: {text}`, Color = Color3.fromHex(color) })
		end)
		if head then
			pcall(function()
				game:GetService("Chat"):Chat(head, text)
			end)
		end
	end
end)

-- footsteps
local steps: { [Model]: number } = {}
local STEP = "rbxasset://sounds/action_footsteps_plastic.mp3"
RunService.Heartbeat:Connect(function()
	local now = os.clock()
	for _, m in folder:GetChildren() do
		local hrp = m:FindFirstChild("HumanoidRootPart") :: BasePart?
		local hum = m:FindFirstChildOfClass("Humanoid")
		if hrp and hum and hum.Health > 0 and not hrp.Anchored then
			local v = hrp.AssemblyLinearVelocity
			local s = math.sqrt(v.X * v.X + v.Z * v.Z)
			if s > 3 and now >= (steps[m :: Model] or 0) and math.abs(v.Y) < 4 then
				local run = s > 17
				steps[m :: Model] = now + (if run then 0.3 else 0.46)
				local snd = hrp:FindFirstChild("Step") :: Sound?
				if not snd then
					local ns = Instance.new("Sound")
					ns.Name = "Step"
					ns.SoundId = STEP
					ns.RollOffMaxDistance = 70
					ns.RollOffMinDistance = 6
					ns.Parent = hrp
					snd = ns
				end
				local sd = snd :: Sound
				sd.Volume = if run then 0.55 else 0.3
				sd.PlaybackSpeed = 0.85 + math.random() * 0.2
				sd.TimePosition = 0
				sd:Play()
			end
		end
	end
	for m in steps do
		if not m.Parent then
			steps[m] = nil
		end
	end
end)
