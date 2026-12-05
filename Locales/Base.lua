local _, SW = ...

local L = {
    -- Core / Chat
    ADDON_LOADED = "Loaded. Type /seal unlock to move/resize icons, or /seal for options.",
    PALADIN_ONLY_NOTICE = "SealWatch is designed for Paladin characters.",
    CANNOT_OPEN_IN_COMBAT = "Cannot open SealWatch settings during combat.",
    OPTIONS_UNAVAILABLE = "Blizzard Settings API is unavailable. Use /seal unlock, /seal align, /seal size <28-128>, /seal test, /seal minimap, /seal reset, or /seal debug.",
    USAGE_SIZE = "Usage: /seal size <%d-%d> (current: %d)",
    SIZE_SET = "Icon size set to %d px.",
    ICONS_UNLOCKED = "Icons UNLOCKED. Drag to move, drag bottom-right corner or scroll wheel to resize, right-click or click 'Lock Icons' when done.",
    ICONS_LOCKED = "Icons LOCKED.",
    ICONS_AUTO_LOCKED = "Icons automatically locked on entering combat.",
    TEST_ENABLED = "Test preview enabled (%s). Type '/seal test' again to exit.",
    TEST_DISABLED = "Test preview disabled.",
    LAYOUT_RESET = "Positions and size reset to defaults.",
    ICONS_ALIGNED = "Aligned Echo Stacks horizontally with Active Seal (distance: %d px, Y: %d).",
    MINIMAP_SHOWN = "Minimap button shown.",
    MINIMAP_HIDDEN = "Minimap button hidden.",
    SLASH_HELP = "Commands: /seal, /seal unlock, /seal lock, /seal align, /seal size <%d-%d>, /seal test [noseal], /seal minimap, /seal reset, /seal debug",
    ERROR_PREFIX = "|cffff4040Error:|r %s",
    OPTIONS_INIT_ERROR = "Options panel init error: %s",
    MINIMAP_INIT_ERROR = "Minimap button init error: %s",

    -- Icon frames & Unlock bar
    LABEL_ACTIVE_SEAL = "Active Seal",
    LABEL_ECHO_STACKS = "Echo Stacks",
    ALERT_NO_SEAL = "NO\nSEAL",
    UNLOCK_BAR_TITLE = "|cffF48CBASealWatch Unlocked|r - Drag icons to move, corner/scroll to resize",
    BTN_LOCK_ICONS = "Lock Icons",
    BTN_UNLOCK_ICONS = "Unlock & Move Icons",
    BTN_ALIGN_ICONS = "Align Icons",
    BTN_RESET = "Reset",
    BTN_RESET_LAYOUT = "Reset Layout",
    BTN_SETTINGS = "Settings",
    TOOLTIP_ICON_TITLE = "SealWatch - %s",
    TOOLTIP_ICON_DRAG = "Left-drag: Move icon",
    TOOLTIP_ICON_RESIZE = "Drag corner / Scroll wheel: Resize (%dpx)",
    TOOLTIP_ICON_LOCK = "Right-click: Lock",
    TOOLTIP_ALIGN_TITLE = "Align Icons",
    TOOLTIP_ALIGN_LINE1 = "Matches Echo Stacks height and mirrors its",
    TOOLTIP_ALIGN_LINE2 = "distance from center using Active Seal.",

    -- Minimap button & Addon Compartment
    MINIMAP_TIP_LEFT = "Left-click: Open Settings",
    MINIMAP_TIP_RIGHT = "Right-click: Unlock / Lock Icons",
    MINIMAP_TIP_SHIFT = "Shift + Left-click: Toggle Preview",
    MINIMAP_TIP_DRAG = "Drag: Move around Minimap",

    -- Settings panel (Vertical Layout)
    SECTION_DISPLAY = "Display & Alerts",
    SECTION_LAYOUT = "Icon Size & Position",
    SECTION_ACTIONS = "Quick Actions",
    OPT_ONLY_IN_COMBAT = "Only show in combat",
    OPT_ONLY_IN_COMBAT_TIP = "Hide the Seal and Echo icons while out of combat.",
    OPT_NO_SEAL_WARNING = "Show in-combat No Seal warning",
    OPT_NO_SEAL_WARNING_TIP = "Display a pulsing red NO SEAL warning on the left icon if you enter combat without an active Seal.",
    OPT_GLOW_MAX_STACKS = "Glow Echo icon at 3 stacks",
    OPT_GLOW_MAX_STACKS_TIP = "Pulse a golden border glow on the Echo Stacks icon once you reach 3 stacks and are ready to switch Seals.",
    OPT_SOUND_MAX_STACKS = "Play subtle sound at 3 Echo stacks",
    OPT_SOUND_MAX_STACKS_TIP = "Play a subtle audio cue when your Echo stacks reach 3 during combat.",
    OPT_SHOW_MINIMAP = "Show Minimap button",
    OPT_SHOW_MINIMAP_TIP = "Toggle the draggable SealWatch button on your minimap rim. SealWatch is also available in the Addon Compartment.",
    OPT_ICON_SIZE = "Icon Size",
    OPT_ICON_SIZE_TIP = "Size of both the Active Seal and Echo Stacks icons in pixels (28-128).",
    OPT_SEAL_X = "Active Seal Horizontal Offset (X)",
    OPT_SEAL_X_TIP = "Horizontal offset from screen center for the Active Seal icon (negative = left, positive = right).",
    OPT_SEAL_Y = "Active Seal Vertical Offset (Y)",
    OPT_SEAL_Y_TIP = "Vertical offset from screen center for the Active Seal icon.",
    OPT_ECHO_X = "Echo Stacks Horizontal Offset (X)",
    OPT_ECHO_X_TIP = "Horizontal offset from screen center for the Echo Stacks icon.",
    OPT_ECHO_Y = "Echo Stacks Vertical Offset (Y)",
    OPT_ECHO_Y_TIP = "Vertical offset from screen center for the Echo Stacks icon.",
    OPT_ACTION_UNLOCK = "Move & Resize Icons",
    OPT_ACTION_UNLOCK_TIP = "Closes Settings and unlocks both icons so you can drag and resize them on screen.",
    OPT_ACTION_ALIGN = "Mirror Echo to Active Seal",
    OPT_ACTION_ALIGN_TIP = "Aligns Echo Stacks to the same height as Active Seal and mirrors its horizontal distance from screen center.",
    OPT_ACTION_RESET = "Reset Layout",
    OPT_ACTION_RESET_TIP = "Restores default icon size and centered positions.",
    OPT_ACTION_TEST = "Preview Combat Icons",
    OPT_ACTION_TEST_TIP = "Toggle an out-of-combat preview of Active Seal + 3-stack glowing Echo.",
    FMT_PIXELS = "%d px",

    -- Debug popup
    DEBUG_TITLE = "SealWatch Debug (Click box & press Ctrl+C to copy)",
    DEBUG_CLOSE = "Close",
    DEBUG_CLEAR = "Clear",
}

SW.L = setmetatable(L, {
    __index = function(_, key)
        return tostring(key)
    end,
})
