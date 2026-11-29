-- Right-click a player (target, party frame, chat name, raid, guild): thumbs up or down and
-- a note, at the bottom of Blizzard's menu.
local _, ns = ...

local TAGS = { "PLAYER", "PARTY", "RAID_PLAYER", "RAID", "FRIEND", "TARGET", "FOCUS",
    "CHAT_ROSTER", "GUILD", "COMMUNITIES_GUILD_MEMBER", "COMMUNITIES_WOW_MEMBER",
    "RECENT_ALLY", "ENEMY_PLAYER" }

local function KeyFor(data)
    if not data then return end
    local unit = data.unit
    if ns.Plain(unit) and UnitExists(unit) then
        if not UnitIsPlayer(unit) or ns.Ask(UnitIsUnit, unit, "player") ~= false then return end
        return ns.UnitKey(unit)
    end
    if not ns.Plain(data.name) or data.name == ns.Me() and not data.server then return end
    return ns.Key(data.name, data.server)
end

local function Add(_, root, data)
    if not ns.db then return end
    local key = KeyFor(data)
    if not key then return end
    local p = ns.Get(key)
    root:CreateDivider()
    root:CreateTitle("MeioNotes")
    local up = p and p.thumb == 1
    local down = p and p.thumb == -1
    root:CreateButton(ns.ThumbIcon(1) .. (up and "Clear thumbs up" or "Thumbs up"),
        function() ns.SetThumb(key, 1) end)
    root:CreateButton(ns.ThumbIcon(-1) .. (down and "Clear thumbs down" or "Thumbs down"),
        function() ns.SetThumb(key, -1) end)
    root:CreateButton(p and p.note and "Edit note" or "Add a note",
        function() ns.OpenFor(key) end)
end

function ns.SetUpMenus()
    if not (Menu and Menu.ModifyMenu) then return end
    for _, tag in ipairs(TAGS) do Menu.ModifyMenu("MENU_UNIT_" .. tag, Add) end
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function()
    local ok, err = pcall(ns.SetUpMenus)
    if not ok then geterrorhandler()(err) end
end)
