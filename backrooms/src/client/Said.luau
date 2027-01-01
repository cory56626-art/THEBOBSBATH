--!strict
-- What the owner and the testers write in the chat goes into the notes of that session (server Tapes), so the owner can have it read afterwards.
-- Only their own words, sent by their own device, the way Roblox's filter let them through.  Nobody else's are ever looked at.  Testers are told so when they
-- come in, and /nolog turns it off for good (server Spots).
local Players = game:GetService("Players")
local TextChatService = game:GetService("TextChatService")
local Said = {}
function Said.load(said: any)
	TextChatService.MessageReceived:Connect(function(m: TextChatMessage)
		local from = m.TextSource
		if from and from.UserId == Players.LocalPlayer.UserId and m.Status == Enum.TextChatMessageStatus.Success then said:FireServer(m.Text) end
	end)
	said.OnClientEvent:Connect(function(words: string)
		local channels = TextChatService:WaitForChild("TextChannels", 20)
		local all = channels and channels:WaitForChild("RBXGeneral", 20)
		if all then (all :: TextChannel):DisplaySystemMessage(words) end
	end)
end
return Said
