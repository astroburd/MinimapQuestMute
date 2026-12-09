--[[
	Minimap Quest Mute
	Hold a key while your mouse is over the minimap to hide quest objectives,
	so the tooltip only shows gathering nodes and other minimap blips.

	How it works:
	The minimap tooltip text is a "secret" value, so addons can't edit it.
	Instead we switch off the minimap's hidden "Quest POIs" tracking filter
	while the key is held, and switch it back on as soon as it's released.

	We only ever undo our OWN change: if something else (another addon) has
	turned Quest POIs off, we leave it alone.

	Mouse buttons: keybinds on mouse buttons don't fire while the cursor is
	over the minimap, and the minimap doesn't receive extra buttons like
	mouse 4/5 either. So for mouse buttons we simply ask the game whether
	the bound button is physically held down (IsMouseButtonDown).
]]

local ADDON_NAME = ...

local DEFAULT_MODIFIER = "ALT"
local SECTION_NAME = "Minimap Quest Mute" -- also the keybinding section name in Bindings.xml

-- Text shown for our entry in Options > Keybindings (looked up by name).
BINDING_NAME_MINIMAPQUESTMUTE_HOLD = "Hold to hide minimap quest info"

-- State for this session
local isMouseOverMinimap = false -- is the cursor over the minimap right now?
local bindingHeld = false        -- is the optional keybind currently held?
local wantHidden = false         -- do we currently want quest info hidden?

---------------------------------------------------------------------------
-- Quest POI tracking on/off
---------------------------------------------------------------------------

-- The tracking filters are stored in a numbered list, and the position of
-- Quest POIs in that list isn't fixed, so we look it up each time.
local function FindQuestPOIIndex()
	for index = 1, C_Minimap.GetNumTrackingTypes() do
		local filter = C_Minimap.GetTrackingFilter(index)
		if filter and filter.filterID == Enum.MinimapTrackingFilter.QuestPOIs then
			return index
		end
	end
end

local function IsQuestPOIActive(index)
	local info = C_Minimap.GetTrackingInfo(index)
	return info and info.active
end

-- Turn Quest POIs off, but only if they're currently on. We note in the
-- saved settings that it was us, so we know it's ours to undo later.
local function HideQuestPOIs()
	local index = FindQuestPOIIndex()
	if index and IsQuestPOIActive(index) then
		C_Minimap.SetTracking(index, false)
		MinimapQuestMuteDB.hiddenByUs = true
	end
end

-- Turn Quest POIs back on, but only if we were the ones who turned them off.
local function RestoreQuestPOIs()
	if not MinimapQuestMuteDB.hiddenByUs then
		return
	end
	local index = FindQuestPOIIndex()
	if not index then
		return -- tracking list not ready yet; we'll try again next time
	end
	if not IsQuestPOIActive(index) then
		C_Minimap.SetTracking(index, true)
	end
	MinimapQuestMuteDB.hiddenByUs = false
end

---------------------------------------------------------------------------
-- Deciding when to hide
---------------------------------------------------------------------------

local function IsChosenModifierHeld()
	local modifier = MinimapQuestMuteDB.modifier or DEFAULT_MODIFIER
	if modifier == "ALT" then
		return IsAltKeyDown()
	elseif modifier == "CTRL" then
		return IsControlKeyDown()
	elseif modifier == "SHIFT" then
		return IsShiftKeyDown()
	end
	return false -- "NONE": only the keybind is used
end

-- Keybinds call mouse buttons "BUTTON1", "BUTTON5" etc., while
-- IsMouseButtonDown wants "LeftButton", "Button5" etc.
local MOUSE_BUTTON_NAMES = {
	BUTTON1 = "LeftButton",
	BUTTON2 = "RightButton",
	BUTTON3 = "MiddleButton",
}

-- Mouse buttons bound to our keybind, e.g. { "Button5" }.
local boundMouseButtons = {}
-- Is at least one keyboard key (not a mouse button) bound too?
local hasKeyboardBind = false

-- Re-read the keybind (called each time the mouse enters the minimap, so a
-- newly changed bind is always picked up).
local function RefreshBoundMouseButtons()
	wipe(boundMouseButtons)
	hasKeyboardBind = false
	for _, key in ipairs({ GetBindingKey("MINIMAPQUESTMUTE_HOLD") }) do
		-- Drop any modifier prefix, e.g. "SHIFT-BUTTON5" becomes "BUTTON5".
		local baseKey = key:match("([^%-]+)$")
		local number = baseKey and baseKey:match("^BUTTON(%d+)$")
		if number then
			table.insert(boundMouseButtons, MOUSE_BUTTON_NAMES[baseKey] or ("Button" .. number))
		else
			hasKeyboardBind = true
		end
	end
end

local function IsBoundMouseButtonHeld()
	for _, button in ipairs(boundMouseButtons) do
		if IsMouseButtonDown(button) then
			return true
		end
	end
	return false
end

-- Called whenever something might have changed. Only acts when the wanted
-- state actually changes, so it's cheap to call every frame.
local function Update()
	if not MinimapQuestMuteDB then
		return -- settings not loaded yet
	end
	local shouldHide = isMouseOverMinimap
		and (IsChosenModifierHeld() or bindingHeld or IsBoundMouseButtonHeld())
	if shouldHide ~= wantHidden then
		wantHidden = shouldHide
		if shouldHide then
			HideQuestPOIs()
		else
			RestoreQuestPOIs()
		end
	end
end

-- Called from Bindings.xml. keystate is "down" or "up".
function MinimapQuestMute_OnBinding(keystate)
	bindingHeld = (keystate == "down")
	Update()
end

---------------------------------------------------------------------------
-- Watching the minimap
---------------------------------------------------------------------------

-- A small invisible frame that checks the keys every frame, but only while
-- the mouse is over the minimap, so it costs nothing the rest of the time.
local watcher = CreateFrame("Frame")
watcher:Hide()
watcher:SetScript("OnUpdate", Update)

Minimap:HookScript("OnEnter", function()
	isMouseOverMinimap = true
	RefreshBoundMouseButtons()
	-- If the keybind is only on mouse buttons, forget any "held" state from
	-- before. A mouse button pressed off the minimap and released on it never
	-- sends its "up", which would leave quest info stuck hidden. Mouse buttons
	-- are checked directly every frame anyway (IsBoundMouseButtonHeld).
	if not hasKeyboardBind then
		bindingHeld = false
	end
	watcher:Show()
	Update()
end)

Minimap:HookScript("OnLeave", function()
	isMouseOverMinimap = false
	-- Forget a held keybind too, in case its "up" was missed (e.g. Alt+Tab).
	bindingHeld = false
	watcher:Hide()
	Update() -- turns Quest POIs back on
end)

---------------------------------------------------------------------------
-- Options panel (Options > AddOns > Minimap Quest Mute)
---------------------------------------------------------------------------

local settingsCategory

local function OpenKeybindings()
	-- Opens Options > Keybindings and scrolls to our section.
	Settings.OpenToCategory(Settings.KEYBINDINGS_CATEGORY_ID, SECTION_NAME)
end

local function CreateOptionsPanel()
	local category, layout = Settings.RegisterVerticalLayoutCategory(SECTION_NAME)
	layout = layout or SettingsPanel:GetLayout(category)
	settingsCategory = category

	-- Dropdown: which modifier key to hold
	local setting = Settings.RegisterAddOnSetting(
		category,
		"MinimapQuestMute_Modifier", -- unique ID for this setting
		"modifier",                  -- key inside MinimapQuestMuteDB
		MinimapQuestMuteDB,          -- the saved table
		Settings.VarType.String,
		"Hold key",                  -- label shown in the panel
		DEFAULT_MODIFIER
	)

	local function GetOptions()
		local container = Settings.CreateControlTextContainer()
		container:Add("ALT", "ALT")
		container:Add("CTRL", "CTRL")
		container:Add("SHIFT", "SHIFT")
		container:Add("NONE", "None (use keybind only)")
		return container:GetData()
	end

	Settings.CreateDropdown(category, setting, GetOptions,
		"Hold this key while hovering the minimap to hide quest objectives.")

	-- Button: jump to the keybinding screen to bind any other key
	local addSearchTags = false
	local button = CreateSettingsButtonInitializer(
		"Other key",
		"Set keybind",
		OpenKeybindings,
		"Bind any key or mouse button (e.g. mouse 4) as an extra hold key. "
			.. "It works together with the hold key above.",
		addSearchTags
	)
	layout:AddInitializer(button)

	Settings.RegisterAddOnCategory(category)
end

-- /mqm or /minimapquestmute opens the options panel.
SLASH_MINIMAPQUESTMUTE1 = "/mqm"
SLASH_MINIMAPQUESTMUTE2 = "/minimapquestmute"
SlashCmdList.MINIMAPQUESTMUTE = function()
	if settingsCategory then
		Settings.OpenToCategory(settingsCategory:GetID())
	end
end

---------------------------------------------------------------------------
-- Startup and shutdown
---------------------------------------------------------------------------

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("PLAYER_LOGOUT")

events:SetScript("OnEvent", function(self, event, arg1)
	if event == "ADDON_LOADED" and arg1 == ADDON_NAME then
		-- Saved settings are available from this point on.
		MinimapQuestMuteDB = MinimapQuestMuteDB or {}
		if MinimapQuestMuteDB.modifier == nil then
			MinimapQuestMuteDB.modifier = DEFAULT_MODIFIER
		end
		CreateOptionsPanel()
		self:UnregisterEvent("ADDON_LOADED")

	elseif event == "PLAYER_ENTERING_WORLD" then
		-- Safety net: if a previous session ended while we had Quest POIs
		-- switched off (crash, disconnect), switch them back on.
		wantHidden = false
		RestoreQuestPOIs()

	elseif event == "PLAYER_LOGOUT" then
		-- Switch Quest POIs back on, but keep the "hiddenByUs" note saved,
		-- so the next login double-checks that it actually took effect.
		if MinimapQuestMuteDB and MinimapQuestMuteDB.hiddenByUs then
			local index = FindQuestPOIIndex()
			if index then
				C_Minimap.SetTracking(index, true)
			end
		end
	end
end)
