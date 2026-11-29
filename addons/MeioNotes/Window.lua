-- The /notes window: players you grouped with or noted, your group first. Click one to
-- write a note and set thumbs up or down.
local _, ns = ...

local WIDTH, HEIGHT, ROWS, ROW_H = 500, 480, 8, 36
local window, rows, list = nil, {}, {}
local offset, selected, filter = 0, nil, "all"

local FILTERS = { { "all", "Everyone" }, { "recent", "Recent" }, { "noted", "Noted" },
    { "group", "In group" } }
local RECENT_DAYS = 14

local function ClassColour(class)
    local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    return c and c.colorStr and "|c" .. c.colorStr or "|cffffffff"
end

local function Build()
    wipe(list)
    local group = {}
    for _, key in ipairs(ns.GroupKeys()) do group[key] = true end
    local search = window.search:GetText():lower()
    local since = time() - RECENT_DAYS * 86400
    for key, p in pairs(ns.db.players) do
        local keep = filter == "all" or filter == "group" and group[key]
            or filter == "noted" and (p.note or p.thumb)
            or filter == "recent" and (p.metLast or 0) >= since
        if keep and search ~= "" then
            keep = key:lower():find(search, 1, true)
                or p.note and p.note:lower():find(search, 1, true)
        end
        if keep then list[#list + 1] = { key = key, p = p, group = group[key] } end
    end
    -- group in group order of names, then the ones with something to say, then recent;
    -- Recent is newest group first, whoever they are
    table.sort(list, function(a, b)
        if filter == "recent" and a.p.metLast ~= b.p.metLast then
            return a.p.metLast > b.p.metLast
        end
        if (a.group or false) ~= (b.group or false) then return a.group end
        local na, nb = ns.Notable(a.p), ns.Notable(b.p)
        if na ~= nb then return na end
        local ta = math.max(a.p.metLast or 0, a.p.noteAt or 0)
        local tb = math.max(b.p.metLast or 0, b.p.noteAt or 0)
        if ta ~= tb then return ta > tb end
        return a.key < b.key
    end)
    offset = math.max(0, math.min(offset, #list - ROWS))
end

local function RowTooltip(self)
    if not self.entry then return end
    local p = self.entry.p
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(ClassColour(p.class) .. ns.Display(self.entry.key) .. "|r")
    GameTooltip.meioShiftHint = true -- everything is shown here: no Shift hint
    ns.AddTooltipLines(GameTooltip, p)
    if not IsShiftKeyDown() then
        local met, wins = ns.MetLine(p), ns.WinsLine(p)
        if wins then GameTooltip:AddDoubleLine("Won", wins, 1, 0.82, 0, 1, 1, 1) end
        if met then GameTooltip:AddDoubleLine("Met", met, 1, 0.82, 0, 1, 1, 1) end
    end
    GameTooltip:AddLine("|cff999999Click to write a note|r")
    GameTooltip:Show()
end

local function Row(i)
    local r = CreateFrame("Button", nil, window.Inset)
    r:SetSize(WIDTH - 36, ROW_H)
    r:SetPoint("TOPLEFT", 6, -4 - (i - 1) * ROW_H)
    r:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    r.sel = r:CreateTexture(nil, "BACKGROUND")
    r.sel:SetAllPoints()
    r.sel:SetColorTexture(1, 0.82, 0, 0.15)
    r.thumb = r:CreateTexture(nil, "ARTWORK")
    r.thumb:SetSize(16, 16)
    r.thumb:SetPoint("TOPLEFT", 2, -3)
    r.name = r:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    r.name:SetPoint("TOPLEFT", 22, -4)
    r.name:SetJustifyH("LEFT")
    r.right = r:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    r.right:SetPoint("TOPRIGHT", -4, -5)
    r.right:SetJustifyH("RIGHT")
    r.name:SetPoint("RIGHT", r.right, "LEFT", -6, 0)
    r.name:SetWordWrap(false)
    r.note = r:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    r.note:SetPoint("TOPLEFT", 22, -20)
    r.note:SetPoint("RIGHT", -4, 0)
    r.note:SetJustifyH("LEFT")
    r.note:SetWordWrap(false)
    r:SetScript("OnClick", function(self)
        if self.entry then ns.Select(self.entry.key) end
    end)
    r:SetScript("OnEnter", RowTooltip)
    r:SetScript("OnLeave", GameTooltip_Hide)
    rows[i] = r
    return r
end

local function RefreshEditor()
    local e = window.editor
    local p = selected and ns.Get(selected)
    local on = p ~= nil
    e.label:SetText(on and ("Note for " .. ns.Display(selected) .. ":")
        or "Click a player to write a note")
    e.box:SetEnabled(on)
    if not e.box:HasFocus() then e.box:SetText(on and p.note or "") end
    for _, b in ipairs({ e.up, e.down, e.forget }) do b:SetEnabled(on) end
    e.up:SetText(ns.ThumbIcon(1) .. (p and p.thumb == 1 and "Clear" or "Thumbs up"))
    e.down:SetText(ns.ThumbIcon(-1) .. (p and p.thumb == -1 and "Clear" or "Thumbs down"))
end

function ns.RefreshWindow()
    if not window or not window:IsShown() then return end
    Build()
    window.empty:SetShown(#list == 0)
    window.empty:SetText(filter == "group" and "You are not in a group."
        or filter == "recent" and "Nobody grouped with you in the last 2 weeks."
        or filter == "noted" and "No notes yet. Right-click a player, or click one here."
        or "Nobody yet. Players you group with show up here.")
    for i = 1, ROWS do
        local e = list[offset + i]
        local r = rows[i] or Row(i)
        r.entry = e
        if e then
            local p = e.p
            r.thumb:SetTexture(p.thumb == 1 and ns.UP or p.thumb == -1 and ns.DOWN or nil)
            local name = ClassColour(p.class) .. ns.Display(e.key) .. "|r"
            if p.level then name = name .. " |cff999999" .. p.level .. "|r" end
            if e.group then name = name .. " |cff80ff80in group|r" end
            r.name:SetText(name)
            local right = {}
            if p.rolls and p.rolls.seen > 0 then
                local need = ("need %d/%d"):format(p.rolls.need, p.rolls.seen)
                right[#right + 1] = ns.NeedsALot(p) and "|cffff8080" .. need .. "|r" or need
            end
            if p.kicks then right[#right + 1] = "|cffff8080kicked you|r" end
            if p.metLast then right[#right + 1] = "|cff999999" .. ns.Ago(p.metLast) .. "|r" end
            r.right:SetText(table.concat(right, "  "))
            local sub = p.note or ns.MetLine(p) or ""
            if filter == "recent" and p.metZone then
                sub = sub .. (p.note and "  |cff999999" or ", ") .. "in " .. p.metZone
                    .. (p.note and "|r" or "")
            end
            r.note:SetText(p.note and sub or "|cff999999" .. sub .. "|r")
            r.sel:SetShown(e.key == selected)
            r:Show()
        else
            r:Hide()
        end
    end
    window.count:SetText(#list > ROWS and ("%d-%d of %d"):format(offset + 1,
        math.min(offset + ROWS, #list), #list) or "")
    for _, b in ipairs(window.filters) do
        if b.key == filter then b:LockHighlight() else b:UnlockHighlight() end
    end
    RefreshEditor()
end

local function SavePosition()
    local point, _, rel, x, y = window:GetPoint(1)
    ns.db.pos = { point, rel, x, y }
end

local function Button(parent, text, width)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(width, 22)
    b:SetText(text)
    return b
end

local function Create()
    window = CreateFrame("Frame", "MeioNotesWindow", UIParent, "ButtonFrameTemplate")
    ButtonFrameTemplate_HidePortrait(window)
    if window.SetTitle then window:SetTitle("Meio Notes: players you met") end
    window:SetSize(WIDTH, HEIGHT)
    window:SetFrameStrata("DIALOG")
    window:SetToplevel(true)
    window:SetClampedToScreen(true)
    window:EnableMouse(true)
    window:SetMovable(true)
    window:RegisterForDrag("LeftButton")
    window:SetScript("OnDragStart", function(self) self:StartMoving() end)
    window:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        SavePosition()
    end)
    tinsert(UISpecialFrames, window:GetName())
    ns.PlaceWindow()

    local ok, search = pcall(CreateFrame, "EditBox", nil, window, "SearchBoxTemplate")
    if not ok then search = CreateFrame("EditBox", nil, window, "InputBoxTemplate") end
    search:SetSize(140, 20)
    search:SetPoint("TOPLEFT", 16, -30)
    search:SetAutoFocus(false)
    search:HookScript("OnTextChanged", function()
        offset = 0
        ns.RefreshWindow()
    end)
    window.search = search

    window.filters = {}
    local prev
    for i = #FILTERS, 1, -1 do
        local b = Button(window, FILTERS[i][2], 76)
        b.key = FILTERS[i][1]
        if prev then b:SetPoint("RIGHT", prev, "LEFT", -4, 0)
        else b:SetPoint("TOPRIGHT", -12, -29) end
        b:SetScript("OnClick", function(self)
            filter, offset = self.key, 0
            ns.RefreshWindow()
        end)
        window.filters[#window.filters + 1] = b
        prev = b
    end

    window.Inset:ClearAllPoints()
    window.Inset:SetPoint("TOPLEFT", 8, -56)
    window.Inset:SetPoint("BOTTOMRIGHT", -8, 108)
    window.Inset:EnableMouseWheel(true)
    window.Inset:SetScript("OnMouseWheel", function(_, delta)
        offset = math.max(0, math.min(offset - delta * 2, #list - ROWS))
        ns.RefreshWindow()
    end)

    window.empty = window.Inset:CreateFontString(nil, "ARTWORK", "GameFontDisable")
    window.empty:SetPoint("CENTER")
    window.count = window:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    window.count:SetPoint("TOPRIGHT", window.Inset, "BOTTOMRIGHT", -4, -3)

    local e = CreateFrame("Frame", nil, window)
    e:SetPoint("TOPLEFT", window.Inset, "BOTTOMLEFT", 6, -10)
    e:SetPoint("BOTTOMRIGHT", -14, 30)
    e.label = e:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    e.label:SetPoint("TOPLEFT")
    e.box = CreateFrame("EditBox", nil, e, "InputBoxTemplate")
    e.box:SetHeight(20)
    e.box:SetPoint("TOPLEFT", e.label, "BOTTOMLEFT", 6, -4)
    e.box:SetPoint("RIGHT", -2, 0)
    e.box:SetAutoFocus(false)
    e.box:SetMaxLetters(120)
    e.box:SetScript("OnEnterPressed", function(self)
        if selected then ns.SetNote(selected, self:GetText()) end
        self:ClearFocus()
    end)
    e.box:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
        RefreshEditor()
    end)
    e.box:SetScript("OnEditFocusLost", function(self)
        local p = selected and ns.Get(selected)
        if p and (p.note or "") ~= strtrim(self:GetText()) then
            ns.SetNote(selected, self:GetText())
        end
    end)
    e.up = Button(e, "Thumbs up", 120)
    e.up:SetPoint("BOTTOMLEFT", 0, 0)
    e.up:SetScript("OnClick", function() ns.SetThumb(selected, 1) end)
    e.down = Button(e, "Thumbs down", 120)
    e.down:SetPoint("LEFT", e.up, "RIGHT", 6, 0)
    e.down:SetScript("OnClick", function() ns.SetThumb(selected, -1) end)
    e.forget = Button(e, "Forget", 90)
    e.forget:SetPoint("BOTTOMRIGHT", 0, 0)
    e.forget:SetScript("OnClick", function()
        ns.Forget(selected)
        selected = nil
        ns.RefreshWindow()
    end)
    window.editor = e

    local hint = window:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    hint:SetPoint("BOTTOMLEFT", 14, 10)
    hint:SetText("Only you see these. Right-click a player anywhere for thumbs up or down.")

    window:SetScript("OnShow", ns.RefreshWindow)
    window:Hide()
end

function ns.PlaceWindow()
    if not window then return end
    window:ClearAllPoints()
    local pos = ns.db.pos --[[@as any]]
    if pos then window:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
    else window:SetPoint("CENTER") end
end

function ns.ResetWindow()
    ns.db.pos = nil
    ns.PlaceWindow()
end

function ns.ToggleWindow()
    if not window then Create() end
    window:SetShown(not window:IsShown())
end

function ns.Select(key)
    selected = key
    ns.RefreshWindow()
end

-- open on one player, ready to type (from the right-click menu or /notes add)
function ns.OpenFor(key)
    if not window then Create() end
    ns.Record(key)
    filter, selected = "all", key
    window.search:SetText("")
    window:Show()
    Build()
    for i, e in ipairs(list) do
        if e.key == key then offset = math.max(0, math.min(i - 1, #list - ROWS)) break end
    end
    ns.RefreshWindow()
    window.editor.box:SetFocus()
end
