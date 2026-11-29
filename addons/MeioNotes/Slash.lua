-- /notes and the Settings panel (Esc > Options > AddOns > MeioNotes).
local _, ns = ...

local TOGGLES = {
    { "tooltip", "Player tooltips",
        "Your note, thumbs up or down, need rate and kicks on a player's tooltip and their group "
        .. "finder listing." },
    { "join", "Noted player joins",
        "When someone you noted, gave a thumb or who kicked you joins your group: one chat line." },
    { "invite", "Notes on invites",
        "When a noted player invites you: their note under the invite and one chat line." },
    { "rolls", "Count need rolls",
        "Count Need, Greed and Pass on group rolls with you, and what each player won." },
    { "kicks", "Who removed you",
        "When the leader removes you, note it on them, with how soon after your summon." },
    { "met", "Remember groups",
        "Keep who you grouped with, how often, when and on which character." },
}
local TEXT = {}
for _, t in ipairs(TOGGLES) do TEXT[t[1]] = t[2] end

local function OnOff(v) return v and "|cff80ff80on|r" or "|cffff8080off|r" end
local function Cmd(text) return "|cffffd100" .. text .. "|r" end

local function Help()
    ns.Say("private notes on players, on their tooltip and when they join or invite you")
    local function Line(cmd, text) print("  " .. Cmd(cmd) .. " - " .. text) end
    Line("/notes", "players you met and your notes")
    Line("/notes add <name>", "write a note (no name: your target)")
    Line("/notes up <name>", "thumbs up (no name: your target)")
    Line("/notes down <name>", "thumbs down (no name: your target)")
    for _, t in ipairs(TOGGLES) do
        Line("/notes " .. t[1] .. " on||off", t[2] .. " (now " .. OnOff(ns.db[t[1]]) .. ")")
    end
    Line("/notes reset", "put the window back in the middle")
    print("  Settings: Esc > Options > AddOns > MeioNotes (" .. Cmd("/notes settings") .. ")")
end

-- "Tankguy", "tankguy-Realm" or nothing (your target)
local function Who(arg)
    if arg == "" or arg == "target" then
        local key = ns.UnitKey("target")
        if key and key ~= ns.Key(ns.Me()) then return key end
        ns.Say("target a player or give a name: " .. Cmd("/notes up Tankguy"))
        return
    end
    local name, realm = arg:match("^(.-)%-(.+)$")
    name = name or arg
    name = name:sub(1, 1):upper() .. name:sub(2):lower()
    return ns.Key(name, realm)
end

SLASH_MEIONOTES1 = "/notes"
SLASH_MEIONOTES2 = "/meionotes"
SlashCmdList.MEIONOTES = function(msg)
    local cmd, arg = strtrim(msg or ""):match("^(%S*)%s*(.-)$")
    cmd = cmd:lower()
    if cmd == "" then
        ns.ToggleWindow()
    elseif cmd == "add" or cmd == "note" then
        local key = Who(arg)
        if key then ns.OpenFor(key) end
    elseif cmd == "up" or cmd == "down" then
        local key = Who(arg)
        if not key then return end
        local thumb = ns.SetThumb(key, cmd == "up" and 1 or -1)
        ns.Say(ns.Display(key) .. ": " .. (thumb == 1 and "|cff80ff80thumbs up|r"
            or thumb == -1 and "|cffff8080thumbs down|r" or "thumb cleared"))
    elseif TEXT[cmd] and (arg == "on" or arg == "off") then
        ns.db[cmd] = arg == "on"
        ns.Say(TEXT[cmd] .. ": " .. OnOff(ns.db[cmd]))
    elseif cmd == "reset" then
        ns.ResetWindow()
        ns.Say("window is back in the middle")
    elseif cmd == "settings" or cmd == "options" then
        if not ns.OpenSettings() then Help() end
    elseif cmd == "help" or cmd == "?" then
        Help()
    elseif TEXT[cmd] then
        ns.Say(('"%s" needs on or off'):format(cmd))
        Help()
    else
        ns.Say(('unknown command "%s"'):format(cmd))
        Help()
    end
end

function MeioNotes_OnAddonCompartmentClick() ns.ToggleWindow() end

------------------------------------------------------------------------------- settings

local category, layout

local function Register()
    if category or not (Settings and Settings.RegisterVerticalLayoutCategory) then return end
    category, layout = Settings.RegisterVerticalLayoutCategory("MeioNotes")
    if CreateSettingsListSectionHeaderInitializer then
        layout:AddInitializer(CreateSettingsListSectionHeaderInitializer("Private notes",
            "Only you see your notes: nothing is sent to anyone. Shared by all your characters."))
    end
    for _, t in ipairs(TOGGLES) do
        local var = "MEIONOTES_" .. t[1]:upper()
        local setting = Settings.RegisterAddOnSetting(category, var, t[1], ns.db,
            Settings.VarType.Boolean, t[2], true)
        Settings.CreateCheckbox(category, setting, t[3] .. " /notes " .. t[1] .. " on||off")
    end
    if CreateSettingsButtonInitializer then
        layout:AddInitializer(CreateSettingsButtonInitializer("Window position", "Reset",
            function() ns.ResetWindow() end, "Put the window back in the middle "
            .. "(/notes reset).", true))
        layout:AddInitializer(CreateSettingsButtonInitializer("Players and notes", "Open",
            function() ns.ToggleWindow() end, "Players you met and your notes (/notes).", true))
    end
    Settings.RegisterAddOnCategory(category)
end

function ns.OpenSettings()
    if not category then return false end
    Settings.OpenToCategory(category:GetID())
    return true
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function()
    local ok, err = pcall(Register)
    if not ok then geterrorhandler()(err) end
end)
