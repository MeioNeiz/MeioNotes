-- Player tooltip lines and the note under a group invite.
local _, ns = ...

local UP = "Interface\\RaidFrame\\ReadyCheck-Ready"
local DOWN = "Interface\\RaidFrame\\ReadyCheck-NotReady"
ns.UP, ns.DOWN = UP, DOWN

local GOLD, WHITE, GOOD, BAD = { 1, 0.82, 0 }, { 1, 1, 1 }, { 0.5, 1, 0.5 }, { 1, 0.5, 0.5 }

function ns.ThumbIcon(thumb, size)
    if not thumb then return "" end
    return "|T" .. (thumb == 1 and UP or DOWN) .. ":" .. (size or 14) .. "|t "
end

local function Pair(tt, label, value, c)
    c = c or WHITE
    tt:AddDoubleLine(label, value, GOLD[1], GOLD[2], GOLD[3], c[1], c[2], c[3])
end

function ns.AddTooltipLines(tt, p)
    if p.thumb or p.note then
        local text = p.note or (p.thumb == 1 and "Thumbs up" or "Thumbs down")
        local c = p.thumb == 1 and GOOD or p.thumb == -1 and BAD or WHITE
        tt:AddLine(ns.ThumbIcon(p.thumb) .. text, c[1], c[2], c[3], true)
    end
    local rolls = p.rolls and p.rolls.seen > 0
    if rolls then
        Pair(tt, "Rolls", ("needed %d of %d with you"):format(p.rolls.need, p.rolls.seen),
            ns.NeedsALot(p) and BAD or WHITE)
    end
    local kick = ns.KickLine(p)
    if kick then tt:AddLine(kick:gsub("^%l", string.upper), BAD[1], BAD[2], BAD[3], true) end

    local wins, met = ns.WinsLine(p), ns.MetLine(p)
    if IsShiftKeyDown() then
        if wins then Pair(tt, "Won", wins) end
        if met then Pair(tt, "Met", met) end
        if p.note and p.noteAt then Pair(tt, "Note written", ns.Ago(p.noteAt)) end
    elseif (wins or met) and not tt.meioShiftHint then
        tt.meioShiftHint = true
        tt:AddLine("|cff999999Shift: more|r")
    end
end

local function OnUnitTooltip(tt)
    if tt ~= GameTooltip or not ns.db or not ns.db.tooltip then return end
    local _, unit = tt:GetUnit()
    if not ns.Plain(unit) or ns.Ask(UnitIsUnit, unit, "player") ~= false then return end
    local p = ns.Get(ns.UnitKey(unit))
    if not p then return end
    -- a player we only grouped with gets nothing unless Shift is down
    if not (p.note or p.thumb or p.rolls or p.kicks) and not IsShiftKeyDown() then return end
    ns.AddTooltipLines(tt, p)
end

local function SetUp()
    if not (TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum
        and Enum.TooltipDataType) then return end
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, OnUnitTooltip)
    GameTooltip:HookScript("OnTooltipCleared", function(tt) tt.meioShiftHint = nil end)
end

------------------------------------------------------------------------------- invites

local box

local function Box()
    local ok, f = pcall(CreateFrame, "Frame", "MeioNotesInviteNote", UIParent,
        "TooltipBackdropTemplate")
    if not ok then f = CreateFrame("Frame", "MeioNotesInviteNote", UIParent) end
    f:SetFrameStrata("DIALOG")
    f:SetSize(320, 40)
    f.text = f:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    f.text:SetPoint("TOPLEFT", 10, -8)
    f.text:SetWidth(300)
    f.text:SetJustifyH("LEFT")
    f:SetScript("OnUpdate", function(self)
        if not (self.anchor and self.anchor:IsShown()) then self:Hide() end
    end)
    f:Hide()
    return f
end

local function InvitePopup()
    if StaticPopup_FindVisible then
        local popup = StaticPopup_FindVisible("PARTY_INVITE")
        if popup then return popup end
    end
    if LFGInvitePopup and LFGInvitePopup:IsShown() then return LFGInvitePopup end
end

-- under the invite popup: "Tankguy: thumbs down - "ninja'd Thrash Blade"" for one look
function ns.ShowInviteNote(key, p)
    C_Timer.After(0, function()
        local anchor = InvitePopup()
        if not anchor then return end
        box = box or Box()
        box.anchor = anchor
        box:ClearAllPoints()
        box:SetPoint("TOP", anchor, "BOTTOM", 0, -4)
        box:SetWidth(math.max(320, anchor:GetWidth()))
        box.text:SetWidth(box:GetWidth() - 20)
        box.text:SetText(ns.ThumbIcon(p.thumb) .. "|cffffd100" .. ns.Display(key) .. ":|r "
            .. ns.Summary(p))
        box:SetHeight(box.text:GetStringHeight() + 20)
        box:Show()
        -- wrapped text measures right only once laid out
        C_Timer.After(0, function() box:SetHeight(box.text:GetStringHeight() + 20) end)
    end)
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function()
    local ok, err = pcall(SetUp)
    if not ok then geterrorhandler()(err) end
end)

-- for other Meio addons (MeioRolls beside its roll names): thumb icon and "needed 5/6"
-- for a heavy needer, or nil for a player with neither
MeioNotes = MeioNotes or {}
function MeioNotes.Mark(name, size)
    local p = ns.db and ns.db.tooltip ~= false and ns.Get(ns.Key(name))
    if not p then return end
    local need = ns.NeedsALot(p) and ("needed %d/%d"):format(p.rolls.need, p.rolls.seen)
    if not (p.thumb or need) then return end
    return ns.ThumbIcon(p.thumb, size), need
end
