--!nonstrict
--[[
	DevLook (Studio only, never shipped): holds the night look that matched the owner's reference
	recording, so the preview place shows it while the game's own values are still the old ones.
	The numbers are the ones sent to the cloud session (coordination/from-local.md, 2026-12-22 13:40):
	yellow comes from the lamps, the ambient light is neutral and low, bloom starts late.
	Switch off: Workspace attribute DevLook = false.
]]
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")

if not RunService:IsStudio() or workspace:GetAttribute("DevLook") == false then
	return
end

local LOOK = {
	exposure = 0.3,
	ambient = Color3.fromRGB(40, 40, 46),
	outdoor = Color3.fromRGB(52, 52, 60),
	bloomIntensity = 0.5,
	bloomSize = 24,
	bloomThreshold = 1.45,
	tint = Color3.fromRGB(255, 252, 240),
	saturation = -0.08,
	contrast = 0.14,
}

RunService:BindToRenderStep("DevLook", Enum.RenderPriority.Last.Value + 50, function()
	if workspace:GetAttribute("DevLook") == false then
		return
	end
	local clock = Lighting.ClockTime
	if clock > 6.5 and clock < 18.5 then
		return -- daytime keeps the game's own look
	end
	Lighting.ExposureCompensation = LOOK.exposure
	Lighting.Ambient = LOOK.ambient
	Lighting.OutdoorAmbient = LOOK.outdoor
	for _, effect in Lighting:GetChildren() do
		if effect:IsA("BloomEffect") then
			effect.Intensity = LOOK.bloomIntensity
			effect.Size = LOOK.bloomSize
			effect.Threshold = LOOK.bloomThreshold
		elseif effect:IsA("ColorCorrectionEffect") then
			effect.TintColor = LOOK.tint
			effect.Saturation = LOOK.saturation
			effect.Contrast = LOOK.contrast
		end
	end
end)
