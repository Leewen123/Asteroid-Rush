-- Remote objects, created by the server and waited for by clients.
--   Request (RemoteFunction): client intents -> (ok, result)
--   Squad (RemoteEvent): server -> client launch-pad squad events (see PadService)
--   Race (RemoteEvent): race queue/start/positions/results, and the client's position (RaceService)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Remotes = {}

local folder
if RunService:IsServer() then
	folder = ReplicatedStorage:FindFirstChild("Remotes") or Instance.new("Folder")
	folder.Name = "Remotes"
	folder.Parent = ReplicatedStorage
	if not folder:FindFirstChild("Request") then
		Instance.new("RemoteFunction", folder).Name = "Request"
	end
	if not folder:FindFirstChild("Squad") then
		Instance.new("RemoteEvent", folder).Name = "Squad"
	end
	if not folder:FindFirstChild("Race") then
		Instance.new("RemoteEvent", folder).Name = "Race"
	end
else
	folder = ReplicatedStorage:WaitForChild("Remotes")
end

Remotes.Request = folder:WaitForChild("Request") :: RemoteFunction
Remotes.Squad = folder:WaitForChild("Squad") :: RemoteEvent
Remotes.Race = folder:WaitForChild("Race") :: RemoteEvent -- races, both ways (see RaceService)

return Remotes
