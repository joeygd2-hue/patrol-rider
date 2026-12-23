--!strict
--[[
	Signs — where sign gantries stand: before every deceleration lane and where
	it begins, none in a tunnel. Pure. Props/StreetFurniture builds them,
	Map/NoiseWalls keeps clear of their posts.

		for _, sign in Signs.list() do
			sign.road, sign.way, sign.u   -- distance along the traffic of `way`
			sign.s                        -- the same as a station of the centre line
			sign.title, sign.line         -- the ramp's destination, "EXIT RIGHT"
		end
]]

local Layout = require(script.Parent.Layout)

export type Sign = {
	road: Layout.Road,
	way: number,
	u: number,
	s: number,
	title: string,
	line: string,
}

local PLACES = {
	{ before = 1437, line = "EXIT 1/4 MILE" },
	{ before = 0, line = "EXIT RIGHT" },
}

local Signs = {}

function Signs.list(): { Sign }
	local list: { Sign } = {}
	for _, road in Layout.list do
		for _, aux in road.aux do
			if aux.kind ~= "off" or aux.drop then
				continue
			end
			local title = ""
			for _, ramp in Layout.ramps do
				if ramp.from.aux == aux.id then
					title = ramp.title
				end
			end
			for _, place in PLACES do
				local u = aux.u0 - place.before
				if not road.closed and u < 200 then
					continue
				end
				local s = Layout.station(road, aux.way, u)
				if not Layout.inTunnel(road, s) then
					table.insert(list, { road = road, way = aux.way, u = u, s = s, title = title, line = place.line })
				end
			end
		end
	end
	return list
end

return Signs
