--!strict
--[[
	TrafficCheck — diagnostics over a TrafficModel: oriented-footprint
	overlaps between cars (the "zero overlaps" invariant the specs assert and
	a debug overlay can show). Pure; allocation-free unless reporting.
]]

local TrafficConfig = require(script.Parent.Parent.Config.TrafficConfig)

local TrafficCheck = {}

-- Separating-axis test for two rectangles in the ground plane.
-- (x, z) centre, (dx, dz) unit forward, hl half length, hw half width.
function TrafficCheck.rectsOverlap(
	ax: number,
	az: number,
	adx: number,
	adz: number,
	ahl: number,
	ahw: number,
	bx: number,
	bz: number,
	bdx: number,
	bdz: number,
	bhl: number,
	bhw: number
): boolean
	local tx, tz = bx - ax, bz - az
	-- axes: a forward, a right, b forward, b right
	local function separated(ux: number, uz: number): boolean
		local distance = math.abs(tx * ux + tz * uz)
		local ra = ahl * math.abs(adx * ux + adz * uz) + ahw * math.abs(-adz * ux + adx * uz)
		local rb = bhl * math.abs(bdx * ux + bdz * uz) + bhw * math.abs(-bdz * ux + bdx * uz)
		return distance > ra + rb
	end
	if separated(adx, adz) or separated(-adz, adx) or separated(bdx, bdz) or separated(-bdz, bdx) then
		return false
	end
	return true
end

export type Overlap = { a: number, b: number, laneA: number, laneB: number, distance: number }

-- Pairs of cars whose footprints overlap (shrunk by `tolerance` studs on
-- each side). Returns the count and up to `limit` details.
function TrafficCheck.overlaps(model: any, tolerance: number?, limit: number?): (number, { Overlap })
	local shrink = tolerance or 0.05
	local halfWidth = TrafficConfig.CarWidth * 0.5 - shrink
	local slots = model.slots
	local posX, posY, posZ, dirX, dirZ, length =
		model.posX, model.posY, model.posZ, model.dirX, model.dirZ, model.length
	local count = 0
	local details: { Overlap } = {}
	local maxDetails = limit or 5
	for a = 1, #slots do
		local i = slots[a]
		local ix, iy, iz = posX[i], posY[i], posZ[i]
		for b = a + 1, #slots do
			local j = slots[b]
			local dx, dz = posX[j] - ix, posZ[j] - iz
			if dx * dx + dz * dz < 400 and math.abs(posY[j] - iy) < 8 then
				if
					TrafficCheck.rectsOverlap(
						ix,
						iz,
						dirX[i],
						dirZ[i],
						length[i] * 0.5 - shrink,
						halfWidth,
						posX[j],
						posZ[j],
						dirX[j],
						dirZ[j],
						length[j] * 0.5 - shrink,
						halfWidth
					)
				then
					count += 1
					if #details < maxDetails then
						table.insert(details, {
							a = i,
							b = j,
							laneA = model.laneId[i],
							laneB = model.laneId[j],
							distance = math.sqrt(dx * dx + dz * dz),
						})
					end
				end
			end
		end
	end
	return count, details
end

return TrafficCheck
