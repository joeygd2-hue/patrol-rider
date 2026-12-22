-- Engine mesh API shims: AssetService EditableMesh / MeshPart creation. The EditableMesh
-- here checks what the class reference promises (ids, attribute kinds,
-- limits, no face using a vertex twice) and counts what was added.
--
-- Failure switches live on `env.game:GetService("AssetService")` attributes:
--   MeshDenied  CreateEditableMesh throws (setting off in a published game)
--   MeshBudget  number of EditableMeshes that may be alive; more return nil
--   OpaqueFails CreateDataModelContentAsync returns PermissionDenied
--   PartFails   CreateMeshPartAsync throws
--   ImageDenied CreateEditableImage throws; ImageBudget: number of images, more return nil
-- An image's last pixels: `Env.images[label.ImageContent.Uri]`.

return {
	install = function(Env)
		Env.extend(function(ctx)
			local roblox = ctx.roblox
			local Enum, Vector3 = roblox.Enum, roblox.Vector3
			local contents = setmetatable({}, { __mode = "k" }) -- Content -> editable
			local alive = setmetatable({}, { __mode = "k" }) -- DataModel -> count

			local function newEditable(game)
				local mesh = { ClassName = "EditableMesh", kinds = {}, values = {}, faces = {}, destroyed = false }
				local nextId = 0
				local function check()
					if mesh.destroyed then
						error("EditableMesh was destroyed", 3)
					end
				end
				function mesh:BatchAdd(attribute, data, alphas)
					check()
					local ids = {}
					for index, value in data do
						if attribute == Enum.MeshAttribute.Face then
							local a, b, c = value[1], value[2], value[3]
							if a == b or b == c or a == c then
								error("a face uses a vertex twice", 2)
							end
							for _, id in { a, b, c } do
								if mesh.kinds[id] ~= Enum.MeshAttribute.Vertex then
									error("face corner is not a vertex id", 2)
								end
							end
						elseif attribute == Enum.MeshAttribute.Color then
							if typeof(value) ~= "Color3" and roblox.Color3 == nil then
								error("expected Color3", 2)
							end
							if type(alphas) ~= "table" or type(alphas[index]) ~= "number" then
								error("BatchAdd(Color) needs an array of alphas", 2)
							end
						end
						nextId += 1
						mesh.kinds[nextId] = attribute
						mesh.values[nextId] = value
						if attribute == Enum.MeshAttribute.Face then
							mesh.faces[nextId] = {}
						end
						ids[index] = nextId
					end
					return ids
				end
				function mesh:BatchSetFaceAttributes(faceIds, lists)
					check()
					for index, faceId in faceIds do
						local kind = mesh.kinds[lists[index][1]]
						for _, id in lists[index] do
							if mesh.kinds[id] ~= kind then
								error("mixed attribute kinds", 2)
							end
						end
						mesh.faces[faceId][kind.Name] = lists[index]
					end
				end
				function mesh:count(attribute)
					local n = 0
					for _, kind in mesh.kinds do
						if kind == attribute then
							n += 1
						end
					end
					return n
				end
				function mesh:Destroy()
					if not mesh.destroyed then
						mesh.destroyed = true
						alive[game] -= 1
					end
				end
				return mesh
			end

			Env.images = Env.images or {}
			ctx.defineMethods("AssetService", {
				CreateEditableImage = function(self, options)
					if self:GetAttribute("ImageDenied") then
						error("EditableImage is not enabled for this experience", 2)
					end
					local count = self:GetAttribute("ImagesCreated") or 0
					if count >= (self:GetAttribute("ImageBudget") or math.huge) then
						return nil
					end
					self:SetAttribute("ImagesCreated", count + 1)
					local image = { ClassName = "EditableImage", Size = options.Size }
					function image:WritePixelsBuffer(position, size, pixels)
						if buffer.len(pixels) ~= size.X * size.Y * 4 or position + size ~= image.Size then
							error("the buffer does not fit the image", 2)
						end
						image.pixels = pixels
					end
					return image
				end,
				CreateEditableMesh = function(self)
					if self:GetAttribute("MeshDenied") then
						error("EditableMesh is not enabled for this experience", 2)
					end
					local game = ctx.state.game
					alive[game] = alive[game] or 0
					local budget = self:GetAttribute("MeshBudget")
					if budget and alive[game] >= budget then
						return nil
					end
					alive[game] += 1
					self:SetAttribute("MeshesCreated", (self:GetAttribute("MeshesCreated") or 0) + 1)
					return newEditable(game)
				end,
				CreateDataModelContentAsync = function(self, content)
					if self:GetAttribute("OpaqueFails") then
						return Enum.CreateContentResult.PermissionDenied, nil
					end
					local editable = contents[content]
					if not editable then
						error("content does not wrap an EditableMesh", 2)
					end
					local opaque = { opaque = true }
					contents[opaque] = editable
					return Enum.CreateContentResult.Success, opaque
				end,
				CreateMeshPartAsync = function(self, content, options)
					if self:GetAttribute("PartFails") then
						error("mesh processing failed", 2)
					end
					local editable = contents[content]
					if not editable then
						error("content does not wrap an EditableMesh", 2)
					end
					local vertices = editable:count(Enum.MeshAttribute.Vertex)
					local faces = editable:count(Enum.MeshAttribute.Face)
					if vertices > 60000 or faces > 20000 then
						error("mesh over the EditableMesh limits", 2)
					end
					if options.CollisionFidelity == nil or options.RenderFidelity == nil then
						error("missing options", 2)
					end
					local part = roblox.Instance.new("MeshPart")
					local lo, hi
					for id, kind in editable.kinds do
						if kind == Enum.MeshAttribute.Vertex then
							local v = editable.values[id]
							lo = if lo then lo:Min(v) else v
							hi = if hi then hi:Max(v) else v
						end
					end
					part.Size = Vector3.new(
						math.max(hi.X - lo.X, 0.001),
						math.max(hi.Y - lo.Y, 0.001),
						math.max(hi.Z - lo.Z, 0.001)
					)
					part:SetAttribute("TestTriangles", faces)
					part:SetAttribute("TestColored", editable:count(Enum.MeshAttribute.Color) > 0)
					local whole = true
					for _, face in editable.faces do
						whole = whole and face.Normal ~= nil
					end
					part:SetAttribute("TestNormals", whole)
					self:SetAttribute("PartsCreated", (self:GetAttribute("PartsCreated") or 0) + 1)
					return part
				end,
			})

			-- Content.fromObject only takes engine objects in Lune
			ctx.state.extraGlobals.Content = {
				none = { none = true },
				fromObject = function(object)
					if object.ClassName == "EditableImage" then
						local uri = "test://image/" .. tostring(object)
						Env.images[uri] = object
						return roblox.Content.fromUri(uri)
					end
					local content = { live = true }
					contents[content] = object
					return content
				end,
				fromUri = roblox.Content.fromUri,
				fromAssetId = roblox.Content.fromAssetId,
			}
		end)
	end,
}
