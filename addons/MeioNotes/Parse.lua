-- Copy of MeioRolls/Parse.lua (keep in step): each addon works without the other.
-- Loot roll chat lines -> { kind, id, name, item, roll, choice }. Patterns come from the
-- client's own GlobalStrings, so other locales parse too (reordered %2$s arguments and
-- koKR's |1x;y; grammar codes included).
-- id is the |HlootHistory:N| number, the same for every line about one drop.
local _, ns = ...

-- tried in order: "You ..." and the specific ones before the generic ones that would also
-- match them ("%s won" matches "You won"); STARTED matches anything, so last
local LINES = {
    { "LOOT_ROLL_YOU_WON_NO_SPAM_NEED", "won", "need", "id roll item", true },
    { "LOOT_ROLL_YOU_WON_NO_SPAM_NEED_OFF_SPEC", "won", "need", "id roll item", true },
    { "LOOT_ROLL_YOU_WON_NO_SPAM_GREED", "won", "greed", "id roll item", true },
    { "LOOT_ROLL_YOU_WON_NO_SPAM_DE", "won", "de", "id roll item", true },
    { "LOOT_ROLL_YOU_WON_NO_SPAM_TRANSMOG", "won", "transmog", "id roll item", true },
    { "LOOT_ROLL_WON_NO_SPAM_NEED", "won", "need", "id name roll item" },
    { "LOOT_ROLL_WON_NO_SPAM_NEED_OFF_SPEC", "won", "need", "id name roll item" },
    { "LOOT_ROLL_WON_NO_SPAM_GREED", "won", "greed", "id name roll item" },
    { "LOOT_ROLL_WON_NO_SPAM_DE", "won", "de", "id name roll item" },
    { "LOOT_ROLL_WON_NO_SPAM_TRANSMOGRIFICATION", "won", "transmog", "id name roll item" },
    { "LOOT_ROLL_YOU_WON", "won", nil, "id item", true },
    { "LOOT_ROLL_WON", "won", nil, "id name item" },
    { "LOOT_ROLL_ALL_PASSED", "allpassed", nil, "id item" },
    { "LOOT_ROLL_LOST_ROLL", "roll", nil, "id word roll item", true },
    { "LOOT_ROLL_ROLLED_NEED_ROLE_BONUS", "roll", "need", "roll item name" },
    { "LOOT_ROLL_ROLLED_NEED", "roll", "need", "id roll item name" },
    { "LOOT_ROLL_ROLLED_GREED", "roll", "greed", "id roll item name" },
    { "LOOT_ROLL_ROLLED_DE", "roll", "de", "roll item name" },
    { "LOOT_ROLL_ROLLED_TRANSMOG", "roll", "transmog", "id roll item name" },
    { "LOOT_ROLL_NEED_SELF", "choice", "need", "id item", true },
    { "LOOT_ROLL_NEED_SELF_OFF_SPEC", "choice", "need", "id item", true },
    { "LOOT_ROLL_GREED_SELF", "choice", "greed", "id item", true },
    { "LOOT_ROLL_DISENCHANT_SELF", "choice", "de", "id item", true },
    { "LOOT_ROLL_PASSED_SELF_AUTO", "choice", "pass", "id item", true },
    { "LOOT_ROLL_PASSED_SELF", "choice", "pass", "id item", true },
    { "LOOT_ROLL_NEED", "choice", "need", "id name item" },
    { "LOOT_ROLL_GREED", "choice", "greed", "id name item" },
    { "LOOT_ROLL_DISENCHANT", "choice", "de", "name item" },
    { "LOOT_ROLL_PASSED_AUTO", "choice", "pass", "name item" },
    { "LOOT_ROLL_PASSED_AUTO_FEMALE", "choice", "pass", "name item" },
    { "LOOT_ROLL_PASSED", "choice", "pass", "id name item" },
    { "LOOT_ROLL_STARTED", "started", nil, "id item" },
}

-- the format's literal text as a pattern; "%%" in a format prints one "%"
local function Escape(s)
    return (s:gsub("%%%%", "%%"):gsub("[%(%)%.%+%-%*%?%[%]%^%$%%]", "%%%0"))
end

-- koKR's "|1이;가;" (after a consonant or a vowel) and "|4form:form;" (plurals): the client
-- prints one form, so one format per form
local function Variants(fmt, out)
    out = out or {}
    if #out >= 16 then return out end
    local a, b, x, y = fmt:find("|1([^;]*);([^;]*);")
    if a then
        Variants(fmt:sub(1, a - 1) .. x .. fmt:sub(b + 1), out)
        Variants(fmt:sub(1, a - 1) .. y .. fmt:sub(b + 1), out)
        return out
    end
    local c, d, forms = fmt:find("|4([^;]*);")
    if c then
        for form in (forms .. ":"):gmatch("([^:]*):") do
            Variants(fmt:sub(1, c - 1) .. form .. fmt:sub(d + 1), out)
        end
        return out
    end
    out[#out + 1] = fmt
    return out
end

-- "%s won %d" -> pattern, and the argument number each capture holds: positional "%2$s"
-- (locales that reorder the words) keeps its number
local function ToPattern(fmt)
    local parts, order, n, i = { "^" }, {}, 0, 1
    while true do
        local a, b, pos, conv = fmt:find("%%(%d+)%$([sd])", i)
        local a2, b2, conv2 = fmt:find("%%([sd])", i)
        if a2 and (not a or a2 < a) then a, b, pos, conv = a2, b2, nil, conv2 end
        if not a then break end
        parts[#parts + 1] = Escape(fmt:sub(i, a - 1))
        n = n + 1
        order[#order + 1] = tonumber(pos) or n
        parts[#parts + 1] = conv == "d" and "(%d+)" or "(.-)"
        i = b + 1
    end
    parts[#parts + 1] = Escape(fmt:sub(i)) .. "$"
    return table.concat(parts), order
end

local compiled
local function Compile()
    compiled = {}
    for _, l in ipairs(LINES) do
        local fmt = _G[l[1]]
        if type(fmt) == "string" then
            local fields = {}
            for f in l[4]:gmatch("%S+") do fields[#fields + 1] = f end
            for _, v in ipairs(Variants(fmt)) do
                local pattern, order = ToPattern(v)
                compiled[#compiled + 1] = { pattern = pattern, order = order, kind = l[2],
                    choice = l[3], fields = fields, self = l[5] }
            end
        end
    end
end

local WORDS
local function ChoiceFromWord(word)
    WORDS = WORDS or { [NEED or "Need"] = "need", [GREED or "Greed"] = "greed",
        [ROLL_DISENCHANT or "Disenchant"] = "de", [TRANSMOGRIFICATION or "Transmog"] = "transmog" }
    return WORDS[word]
end

function ns.ParseLoot(msg)
    if type(msg) ~= "string" or (issecretvalue and issecretvalue(msg)) then return end
    if not compiled then Compile() end
    for _, c in ipairs(compiled) do
        local caps = { msg:match(c.pattern) }
        if caps[1] then
            local out = { kind = c.kind, choice = c.choice }
            for i, arg in ipairs(c.order) do
                local f = c.fields[arg]
                if f then out[f] = caps[i] end
            end
            out.id = tonumber(out.id)
            out.roll = tonumber(out.roll)
            if out.word then out.choice = ChoiceFromWord(out.word) out.word = nil end
            if c.self then out.name = ns.Me() end
            return out
        end
    end
end
