-- Traffic engine shims: Workspace:BulkMoveTo (moves anchored parts by
-- assigning their CFrames, which is what the engine does without physics).
-- Calls are counted so specs can check that rendering batches its moves.

return {
	install = function(Env)
		Env.extend(function(ctx)
			local state = ctx.state
			ctx.defineMethods("Workspace", {
				BulkMoveTo = function(_workspace: any, parts: { any }, cframes: { any }, _mode: any)
					assert(#parts == #cframes, "BulkMoveTo: part and CFrame lists differ in length")
					for index, part in parts do
						part.CFrame = cframes[index]
					end
					state.bulkMoves = (state.bulkMoves or 0) + 1
				end,
			})
		end)
	end,
}
