--!strict
-- One push model for robots on the server and for characters on their own client.

local Knock = {}

-- A push starts at full speed and fades; total travel is speed * Tau.
Knock.Tau = 0.28
Knock.Stop = 0.25

function Knock.decay(vx: number, vz: number, dt: number): (number, number)
	local keep = math.exp(-dt / Knock.Tau)
	vx *= keep
	vz *= keep
	if vx * vx + vz * vz < Knock.Stop * Knock.Stop then
		return 0, 0
	end
	return vx, vz
end

function Knock.travel(speed: number): number
	return speed * Knock.Tau
end

function Knock.speedFor(distance: number): number
	return distance / Knock.Tau
end

return Knock
