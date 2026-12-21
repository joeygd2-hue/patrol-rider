-- World engine shims: collision groups on Workspace (WorldRoot), which the
-- core harness only provides on the deprecated PhysicsService. The
-- collidable matrix is recorded so specs can assert it.

return {
	install = function(Env)
		Env.extend(function(ctx)
			local state = ctx.state
			local function pairKey(a: string, b: string): string
				if a > b then
					a, b = b, a
				end
				return a .. "|" .. b
			end
			-- one matrix per DataModel (each env gets a fresh one)
			local matrices = setmetatable({}, { __mode = "k" })
			local function matrix(): { [string]: boolean }
				local found = matrices[state.game]
				if not found then
					found = {}
					matrices[state.game] = found
				end
				return found
			end
			ctx.defineMethods("Workspace", {
				RegisterCollisionGroup = function(_workspace: any, name: string)
					if name == "Default" then
						error("cannot register the Default collision group", 2)
					end
					state.collisionGroups[name] = true
				end,
				IsCollisionGroupRegistered = function(_workspace: any, name: string): boolean
					return state.collisionGroups[name] == true
				end,
				CollisionGroupSetCollidable = function(_workspace: any, a: string, b: string, collidable: boolean)
					if not state.collisionGroups[a] or not state.collisionGroups[b] then
						error("collision group not registered: " .. a .. " / " .. b, 2)
					end
					matrix()[pairKey(a, b)] = collidable
				end,
				CollisionGroupsAreCollidable = function(_workspace: any, a: string, b: string): boolean
					local value = matrix()[pairKey(a, b)]
					if value == nil then
						return true
					end
					return value
				end,
				GetRegisteredCollisionGroups = function(): { any }
					local list = {}
					for name in state.collisionGroups do
						table.insert(list, { name = name, mask = 0 })
					end
					return list
				end,
			})
		end)
	end,
}
