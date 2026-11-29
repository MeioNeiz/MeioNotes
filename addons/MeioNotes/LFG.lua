-- Group finder (Blizzard_GroupFinder_VanillaStyle, load on demand): a thumb before the name on
-- a listing with a noted player, and their notes in a card under the finder's own hover card
-- (its own frame, not GameTooltip, so the unit tooltip lines never reach it).
local _, ns = ...

local NOTE_ICON = "|TInterface\\Icons\\INV_Misc_Note_01:14|t "
local FINDER = "Blizzard_GroupFinder_VanillaStyle"

local function On() return ns.db and ns.db.tooltip end

-- noted players of a listing, leader first: { { key, p }, ... }
local function Noted(resultID)
    local out, seen = {}, {}
    local function Add(name)
        local key = ns.Key(name)
        if not key or seen[key] then return end
        seen[key] = true
        local p = ns.Get(key)
        if ns.Notable(p) then out[#out + 1] = { key, p } end
    end
    local info = C_LFGList.GetSearchResultInfo(resultID)
    if not info then return out end
    Add(info.leaderName)
    -- names and counts can be secret in chat lockdown: ns.Key skips secret names
    local count, n = info.numMembers, 1
    if canaccessvalue(count) and type(count) == "number" then n = math.min(count, 40) end
    for i = 1, n do
        local m = C_LFGList.GetSearchResultPlayerInfo(resultID, i)
        if m then Add(m.name) end
    end
    return out
end

-- thumbs down wins over up: the row is a warning first
local function RowMark(noted)
    local thumb
    for _, n in ipairs(noted) do
        local t = n[2].thumb
        if t == -1 or (t == 1 and not thumb) then thumb = t end
    end
    return thumb and ns.ThumbIcon(thumb) or NOTE_ICON
end

local function OnEntryUpdate(row)
    if not (On() and row.resultID and row.Name and row:IsShown()) then return end
    local noted = Noted(row.resultID)
    if #noted == 0 then return end
    local name = row.Name
    name:SetWidth(0)
    name:SetText(RowMark(noted) .. (name:GetText() or ""))
    -- Blizzard's own width cap, less the icons it puts after the name
    local max = row.NameMaxWidth
    if max then
        if row.DiscordIcon and row.DiscordIcon:IsShown() then max = max - row.DiscordIcon:GetWidth() - 4 end
        if row.NewPlayerFriendlyIcon and row.NewPlayerFriendlyIcon:IsShown() then
            max = max - row.NewPlayerFriendlyIcon:GetWidth() - 1
        end
        if name:GetWidth() > max then name:SetWidth(max) end
    end
end

local card

local function Card(tip)
    local ok, f = pcall(CreateFrame, "Frame", "MeioNotesFinderCard", tip, "TooltipBackdropTemplate")
    if not ok then f = CreateFrame("Frame", "MeioNotesFinderCard", tip) end
    f:SetFrameStrata("TOOLTIP")
    f.text = f:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    f.text:SetPoint("TOPLEFT", 10, -8)
    f.text:SetJustifyH("LEFT")
    f:Hide()
    return f
end

local function OnTooltip(tip, resultID)
    if card then card:Hide() end
    if not (On() and resultID) then return end
    local noted = Noted(resultID)
    if #noted == 0 then return end
    card = card or Card(tip)
    local lines = {}
    for _, n in ipairs(noted) do
        lines[#lines + 1] = ns.ThumbIcon(n[2].thumb) .. "|cffffd100" .. ns.Display(n[1]) .. ":|r "
            .. ns.Summary(n[2])
    end
    local width = math.max(220, tip:GetWidth())
    card:ClearAllPoints()
    card:SetPoint("TOPLEFT", tip, "BOTTOMLEFT", 0, -2)
    card:SetWidth(width)
    card.text:SetWidth(width - 20)
    card.text:SetText(table.concat(lines, "\n"))
    card:SetHeight(card.text:GetStringHeight() + 16)
    card:Show()
end

local hooked
local function Hook()
    if hooked or not LFGBrowseSearchEntry_Update then return end
    hooked = true
    hooksecurefunc("LFGBrowseSearchEntry_Update", OnEntryUpdate)
    if LFGBrowseSearchEntryTooltip_UpdateAndShow then
        hooksecurefunc("LFGBrowseSearchEntryTooltip_UpdateAndShow", OnTooltip)
    end
end

local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function(_, event, name)
    if event == "PLAYER_LOGIN" or name == FINDER then
        local ok, err = pcall(Hook)
        if not ok then geterrorhandler()(err) end
    end
end)
