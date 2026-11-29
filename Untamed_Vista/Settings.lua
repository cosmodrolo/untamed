--------------------------------------------------------------------------------
-- Forever Vista: the graphics settings it manages, in plain words, and the four presets.
-- Option values come from the game's own Settings (Blizzard_SettingsDefinitions_Shared/Graphics.lua,
-- forever branch). Settings a computer or this client doesn't support are hidden or skipped at run time.
--   row = { cvar, label, what it does, cost (1 light .. 3 heavy), options = { { value, "label" } },
--           blizz = true when the game checks the value for this computer (IsGraphicsSettingValueSupported) }
--------------------------------------------------------------------------------

local _, ns = ...

local function Levels(n, first)
	local t = {}
	for i = 0, n - 1 do t[#t + 1] = { i, tostring(i + (first or 1)) } end
	return t
end

ns.PAGES = {
	{ key = "world", name = "World", rows = {
		{ cvar = "graphicsViewDistance", label = "View distance", desc = "How far the world is drawn before it fades out.", cost = 3, blizz = true, options = Levels(10) },
		{ cvar = "farclip", label = "Horizon", desc = "Pushes the far edge of the world out even further than View distance.", cost = 3,
			options = { { 800, "800 yd" }, { 1300, "1300 yd" }, { 2000, "2000 yd" }, { 3000, "3000 yd" }, { 5000, "5000 yd" }, { 10000, "10000 yd" } } },
		{ cvar = "graphicsEnvironmentDetail", label = "Environment detail", desc = "Trees, rocks and buildings: how many, and how detailed.", cost = 2, blizz = true, options = Levels(10) },
		{ cvar = "graphicsGroundClutter", label = "Grass and plants", desc = "How much grass, flowers and small plants cover the ground.", cost = 2, blizz = true, options = Levels(10) },
		{ cvar = "groundEffectDist", label = "Grass reach", desc = "How far away grass and plants still show.", cost = 2,
			options = { { 70, "Short" }, { 140, "Medium" }, { 260, "Long" }, { 370, "Very long" }, { 500, "Max" } } },
		{ cvar = "groundEffectDensity", label = "Grass thickness", desc = "How thick grass and plants grow.", cost = 2,
			options = { { 16, "Sparse" }, { 64, "Light" }, { 128, "Full" }, { 192, "Lush" }, { 256, "Max" } } },
		{ cvar = "entityLodDist", label = "Detail at range", desc = "Keeps characters and creatures detailed farther away.", cost = 2,
			options = { { 10, "Low" }, { 25, "Fair" }, { 50, "Good" }, { 75, "High" }, { 100, "Max" } } },
		{ cvar = "graphicsLiquidDetail", label = "Water", desc = "Reflections and detail on lakes, rivers and the sea.", cost = 2, blizz = true,
			options = { { 0, "Low" }, { 1, "Fair" }, { 2, "Good" }, { 3, "High" } } },
		{ cvar = "weatherDensity", label = "Weather", desc = "Rain, snow and dust storms.", cost = 1,
			options = { { 0, "Off" }, { 1, "Light" }, { 2, "Normal" }, { 3, "Full" } } },
	} },
	{ key = "light", name = "Light", rows = {
		{ cvar = "graphicsShadowQuality", label = "Shadows", desc = "Sharpness and reach of shadows from the sun and lights.", cost = 3, blizz = true,
			options = { { 0, "Low" }, { 1, "Fair" }, { 2, "Good" }, { 3, "High" }, { 4, "Ultra" }, { 5, "Ultra High" } } },
		{ cvar = "shadowSoft", label = "Soft shadow edges", desc = "Shadows fade at the edges instead of a hard line.", cost = 1,
			options = { { 0, "Off" }, { 1, "On" } } },
		{ cvar = "shadowrt", label = "Ray traced shadows", desc = "Most realistic shadows. Needs a ray tracing graphics card.", cost = 3,
			options = { { 0, "Off" }, { 1, "Fair" }, { 2, "Good" }, { 3, "High" } } },
		{ cvar = "graphicsSSAO", label = "Contact shadows", desc = "Soft shading where things meet: corners, under feet, folds.", cost = 2, blizz = true,
			options = { { 0, "Off" }, { 1, "Low" }, { 2, "Good" }, { 3, "High" }, { 4, "Ultra" } } },
		{ cvar = "graphicsLightMode", label = "Lighting", desc = "How many lights the scene uses, and how well they blend.", cost = 2, blizz = true,
			options = { { 0, "Fair" }, { 1, "Good" }, { 2, "High" }, { 3, "Ultra" } } },
		{ cvar = "sunShafts", label = "Sun rays", desc = "Beams of light through trees and clouds.", cost = 1,
			options = { { 0, "Off" }, { 1, "Low" }, { 2, "High" } } },
		{ cvar = "volumeFog", label = "Fog", desc = "Fog with depth that light shines through.", cost = 1,
			options = { { 0, "Off" }, { 1, "On" } } },
	} },
	{ key = "picture", name = "Picture", rows = {
		{ cvar = "Contrast", label = "Contrast", desc = "Darks darker and lights lighter. A little above normal makes colors and lighting pop.", cost = 0,
			options = { { 40, "Soft" }, { 45, "Low" }, { 50, "Normal" }, { 55, "Rich" }, { 60, "Vivid" }, { 65, "Strong" }, { 70, "Punchy" } } },
		{ cvar = "Brightness", label = "Brightness", desc = "The whole picture, lighter or darker, darks and lights alike.", cost = 0,
			options = { { 40, "Darker" }, { 45, "Dim" }, { 50, "Normal" }, { 55, "Bright" }, { 60, "Brighter" } } },
		{ cvar = "Gamma", label = "Gamma", desc = "Lifts dark areas without washing out bright ones. Raise it if nights are too dark.", cost = 0,
			options = { { 0.8, "Darker" }, { 0.9, "Dim" }, { 1.0, "Normal" }, { 1.1, "Bright" }, { 1.2, "Brighter" }, { 1.3, "Brightest" } } },
		{ cvar = "bloomUserMult", label = "Glow", desc = "Soft glow around bright light. Lower it if the world looks washed out.", cost = 1,
			options = { { 0, "Off" }, { 0.2, "Faint" }, { 0.4, "Light" }, { 0.6, "Medium" }, { 0.8, "Strong" }, { 1, "Full" } } },
		{ cvar = "ResampleSharpness", label = "Sharpening", desc = "Crisper edges and detail. Too much looks grainy.", cost = 1,
			options = { { 2, "Off" }, { 1.5, "Light" }, { 1.35, "Crisp" }, { 1, "Medium" }, { 0.5, "Strong" }, { 0, "Max" } } },
		{ cvar = "ResampleAlwaysSharpen", label = "Sharpen at full scale", desc = "Sharpening also works at a render scale of 100, not only below it.", cost = 1,
			options = { { 0, "Off" }, { 1, "On" } } },
	} },
	{ key = "clarity", name = "Clarity", rows = {
		{ cvar = "graphicsTextureResolution", label = "Textures", desc = "Detail of every surface. Uses video memory more than speed.", cost = 1, blizz = true,
			options = { { 0, "Low" }, { 1, "Fair" }, { 2, "High" } } },
		{ cvar = "textureFilteringMode", label = "Surface sharpness", desc = "Keeps roads and floors crisp when you look along them.", cost = 1,
			options = { { 0, "Bilinear" }, { 1, "Trilinear" }, { 2, "2x" }, { 3, "4x" }, { 4, "8x" }, { 5, "16x" } } },
		{ cvar = "RenderScale", label = "Render scale", desc = "Draw at more or less than your screen's resolution. Above 100 is sharper and much heavier.", cost = 3,
			options = { { 0.67, "67" }, { 0.8, "80" }, { 0.9, "90" }, { 1, "100" }, { 1.25, "125" }, { 1.5, "150" }, { 2, "200" } }, scale = true },
		{ cvar = "ResampleQuality", label = "Upscaling", desc = "How a render scale below 100 is stretched to your screen.", cost = 1,
			options = { { 0, "Point" }, { 1, "Bilinear" }, { 2, "Bicubic" }, { 3, "FidelityFX" } } },
		{ cvar = "ffxAntiAliasingMode", label = "Edge smoothing", desc = "Smooths jagged edges, cheaply.", cost = 1,
			options = { { 0, "Off" }, { 1, "FXAA Low" }, { 2, "FXAA High" }, { 3, "CMAA" }, { 4, "CMAA 2" } } },
		{ cvar = "MSAAQuality", label = "Multisampling", desc = "Smooths edges best, at a real cost.", cost = 3,
			options = { { "0,0", "Off" }, { "1,0", "2x" }, { "2,0", "4x" }, { "3,0", "8x" } } },
	} },
	{ key = "camera", name = "Camera", rows = {
		{ cvar = "cameraDistanceMaxZoomFactor", label = "Zoom out", desc = "How far the camera can pull back from your character.", cost = 0,
			options = { { 1, "Close" }, { 1.5, "Normal" }, { 2, "Far" }, { 2.6, "Very far" }, { 3.4, "Distant" }, { 4, "Max" } } },
		{ cvar = "cameraFov", label = "Field of view", desc = "How wide the camera sees.", cost = 1,
			options = { { 50, "50" }, { 55, "55" }, { 60, "60" }, { 65, "65" }, { 70, "70" }, { 75, "75" }, { 80, "80" }, { 85, "85" }, { 90, "90" } } },
		{ cvar = "CameraKeepCharacterCentered", label = "Keep me centered", desc = "Stops the camera drifting off your character (helps with motion sickness).", cost = 0,
			options = { { 0, "Off" }, { 1, "On" } } },
		{ cvar = "CameraReduceUnexpectedMovement", label = "Calmer camera", desc = "Less sudden camera movement, for example on mounts.", cost = 0,
			options = { { 0, "Off" }, { 1, "On" } } },
	} },
}

-- the presets: settings in order (the game's own levels first, then the extras on top of them)
ns.PRESETS = {
	{ key = "smooth", name = "Smooth", icon = "Interface\\Icons\\Ability_Rogue_Sprint", cost = 1,
		desc = "Steady frame rate in busy places. Shorter view, simple shadows.",
		set = {
			{ "graphicsViewDistance", 3 }, { "graphicsEnvironmentDetail", 3 }, { "graphicsGroundClutter", 2 },
			{ "graphicsShadowQuality", 1 }, { "graphicsSSAO", 0 }, { "graphicsLiquidDetail", 1 }, { "graphicsLightMode", 1 },
			{ "graphicsTextureResolution", 2 }, { "textureFilteringMode", 3 }, { "shadowSoft", 0 }, { "sunShafts", 0 },
			{ "weatherDensity", 1 }, { "volumeFog", 0 }, { "shadowrt", 0 },
		} },
	{ key = "balanced", name = "Balanced", icon = "Interface\\Icons\\INV_Misc_Spyglass_02", cost = 2,
		desc = "A good look that still runs well on most computers.",
		set = {
			{ "graphicsViewDistance", 6 }, { "graphicsEnvironmentDetail", 6 }, { "graphicsGroundClutter", 5 },
			{ "graphicsShadowQuality", 3 }, { "graphicsSSAO", 2 }, { "graphicsLiquidDetail", 2 }, { "graphicsLightMode", 2 },
			{ "graphicsTextureResolution", 2 }, { "textureFilteringMode", 4 }, { "shadowSoft", 1 }, { "sunShafts", 1 },
			{ "weatherDensity", 2 }, { "volumeFog", 1 }, { "shadowrt", 0 },
		} },
	{ key = "beautiful", name = "Beautiful", icon = "Interface\\Icons\\Spell_Holy_HolyBolt", cost = 3,
		desc = "The game's highest settings, everything on.",
		set = {
			{ "graphicsViewDistance", 9 }, { "graphicsEnvironmentDetail", 9 }, { "graphicsGroundClutter", 9 },
			{ "graphicsShadowQuality", 4 }, { "graphicsSSAO", 3 }, { "graphicsLiquidDetail", 3 }, { "graphicsLightMode", 3 },
			{ "graphicsTextureResolution", 2 }, { "textureFilteringMode", 5 }, { "shadowSoft", 1 }, { "sunShafts", 2 },
			{ "weatherDensity", 3 }, { "volumeFog", 1 },
		} },
	{ key = "breathtaking", name = "Breathtaking", icon = "Interface\\Icons\\Spell_Arcane_StarFire", cost = 4,
		desc = "Beyond the game's maximum: horizon, grass and detail pushed as far as they go.",
		set = {
			{ "graphicsViewDistance", 9 }, { "graphicsEnvironmentDetail", 9 }, { "graphicsGroundClutter", 9 },
			{ "graphicsShadowQuality", 5 }, { "graphicsSSAO", 4 }, { "graphicsLiquidDetail", 3 }, { "graphicsLightMode", 3 },
			{ "graphicsTextureResolution", 2 }, { "textureFilteringMode", 5 }, { "shadowSoft", 1 }, { "sunShafts", 2 },
			{ "weatherDensity", 3 }, { "volumeFog", 1 },
			{ "farclip", 10000 }, { "groundEffectDist", 500 }, { "groundEffectDensity", 256 }, { "entityLodDist", 100 },
		} },
	-- the picture players recommend: contrast a bit up, glow a few steps down, gentle sharpening
	-- (in-game Sharpening 0.65: the game's slider shows 2 minus this value). Doesn't touch any other look.
	{ key = "vivid", name = "Vivid", icon = "Interface\\Icons\\Spell_Nature_Rejuvenation", cost = 0,
		desc = "Richer colors, less haze, crisper edges. Goes on top of any look.",
		set = {
			{ "Contrast", 60 }, { "Brightness", 50 }, { "Gamma", 1.0 }, { "bloomUserMult", 0.6 },
			{ "ResampleAlwaysSharpen", 1 }, { "ResampleSharpness", 1.35 },
		} },
}

ns.COST = { [0] = { "No cost", { 0.6, 0.6, 0.66 } }, { "Light", { 0.37, 0.88, 0.48 } }, { "Medium", { 1, 0.82, 0.25 } },
	{ "Heavy", { 1, 0.55, 0.3 } }, { "Very heavy", { 1, 0.4, 0.4 } } }
