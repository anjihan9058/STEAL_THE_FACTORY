--!strict
-- Replicated world state: plot displays, node layout and robot positions. Visual models are built by clients.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")

local RobloxWorld = {}

function RobloxWorld.new(root: Folder): any
	local plots = root:WaitForChild("Plots")
	local bots = Instance.new("Folder")
	bots.Name = "Bots"
	bots.Parent = root
	local proxies: { [string]: BasePart } = {}
	local shown: { [string]: CFrame } = {}
	local last: { [number]: string } = {}

	local world = {}

	function world.publishPlot(_self: any, seat: number, display: { [string]: any })
		local text = HttpService:JSONEncode(display)
		if last[seat] ~= text then
			last[seat] = text
			local plot = plots:FindFirstChild("Plot" .. seat)
			if plot then
				plot:SetAttribute("Display", text)
			end
		end
	end

	function world.placeNodes(_self: any, rotation: number)
		root:SetAttribute("NodeTurn", rotation)
	end

	function world.spawnBot(_self: any, actor: any)
		local part = Instance.new("Part")
		part.Name = "Bot" .. actor.seatId
		part.Size = Vector3.new(2, 5, 2)
		part.Transparency = 1
		part.Anchored = true
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.CastShadow = false
		part:SetAttribute("Seat", actor.seatId)
		part:SetAttribute("Generation", actor.generation)
		part:SetAttribute("BotName", actor.name)
		part:SetAttribute("Hidden", false)
		part.Parent = bots
		proxies[actor.actorId] = part
	end

	function world.removeBot(_self: any, actor: any)
		local part = proxies[actor.actorId]
		if part then
			part:Destroy()
			proxies[actor.actorId] = nil
			shown[actor.actorId] = nil
		end
	end

	function world.setVisible(_self: any, actor: any, visible: boolean)
		if actor.kind == "bot" then
			local part = proxies[actor.actorId]
			if part then
				part:SetAttribute("Hidden", not visible)
			end
		else
			local player = Players:GetPlayerByUserId(actor.userId)
			if player then
				player:SetAttribute("Hidden", not visible)
			end
		end
	end

	function world.syncBots(_self: any, actors: { [string]: any })
		for actorId, part in proxies do
			local actor = actors[actorId]
			if actor then
				local at = actor.pos + Vector3.new(0, 2.5, 0)
				local frame = CFrame.lookAt(at, at + actor.facing)
				local before = shown[actorId]
				if not before or (before.Position - frame.Position).Magnitude > 0.02 or before.LookVector:Dot(frame.LookVector) < 0.999 then
					shown[actorId] = frame
					part.CFrame = frame
				end
				if part:GetAttribute("Action") ~= actor.action then
					part:SetAttribute("Action", actor.action)
				end
			end
		end
	end

	return world
end

return RobloxWorld
