local addonName, ns = ...

local okRace, _, raceFile = pcall(UnitRace, "player")
if not okRace then
    return
end
if issecretvalue and issecretvalue(raceFile) then
    return
end
if raceFile ~= "Tauren" then
    return
end

local defaults = {
    showFirstAidTooltip = true,
    showCultivationTimer = false,
}

local HERBS = {
    ["Peacebloom"] = { potion = "Minor Healing Potion", level = 1, item = 118 },
    ["Briarthorn"] = { potion = "Lesser Healing Potion", level = 14, item = 858 },
    ["Bruiseweed"] = { potion = "Healing Potion", level = 20, item = 929 },
    ["Liferoot"] = { potion = "Greater Healing Potion", level = 30, item = 1710 },
    ["Sungrass"] = { potion = "Superior Healing Potion", level = 46, item = 3928 },
    ["Golden Sansam"] = { potion = "Major Healing Potion", level = 52, item = 13446 },
}

-- Herb skill ranks (same list as GatherNotify). Cultivation needs ceil(req / 5).
local HERB_LEVELS = {
    {1, "Peacebloom"},
    {1, nil, "Wilted Peacebloom"},
    {1, nil, "Doom Weed"},
    {1, nil, "Gloom Weed"},
    {1, "Silverleaf"},
    {1, nil, "Stunted Silverleaf"},
    {15, "Earthroot"},
    {50, "Mageroyal"},
    {70, "Briarthorn"},
    {85, "Stranglekelp"},
    {100, "Bruiseweed"},
    {115, "Wild Steelbloom"},
    {120, "Grave Moss"},
    {125, "Kingsblood"},
    {125, nil, "Nightmare Moss"},
    {150, "Liferoot"},
    {160, "Fadeleaf"},
    {170, "Goldthorn"},
    {185, "Khadgar's Whisker"},
    {195, "Wintersbite"},
    {205, "Firebloom"},
    {205, nil, "Dreamroot"},
    {210, "Purple Lotus"},
    {220, "Arthas' Tears"},
    {230, "Sungrass"},
    {235, "Blindweed"},
    {245, "Ghost Mushroom"},
    {250, "Gromsblood"},
    {250, nil, "Moonroot"},
    {250, nil, "Star Lotus"},
    {260, "Golden Sansam"},
    {270, "Dreamfoil"},
    {280, "Mountain Silversage"},
    {285, "Plaguebloom"},
    {290, "Icecap"},
    {300, "Black Lotus"},
    {300, nil, "Hive Thistle"},
    {300, "Demonsage"},
    {300, "Marefoil"},
    {300, "Felweed"},
    {315, "Dreaming Glory"},
    {325, "Ragveil"},
    {325, "Terocone"},
    {335, "Flame Cap"},
    {340, "Ancient Lichen"},
    {350, "Netherbloom"},
    {350, "Netherdust"},
    {365, "Nightmare Vine"},
    {375, "Mana Thistle"},
    {350, "Goldclover"},
    {360, "Talandra's Rose"},
    {365, "Tiger Lily"},
    {375, "Frozen Herb"},
    {385, "Adder's Tongue"},
    {400, "Lichbloom"},
    {400, "Icethorn"},
    {425, "Frost Lotus"},
    {425, "Cinderbloom"},
    {425, "Stormvine"},
    {425, "Azshara's Veil"},
    {475, "Heartblossom"},
    {500, "Whiptail"},
    {525, "Twilight Jasmine"},
    {500, "Green Tea Leaf"},
    {525, "Silkweed"},
    {525, "Rain Poppy"},
    {545, "Snow Lily"},
    {550, "Fool's Cap"},
    {550, "Golden Lotus"},
}

local NODE_REQ = {}
local NODE_MATCH = {}
local CULTIVATION_SPELL = 20552
local CULTIVATION_GCD = 1.5

local function Secret(value)
    return issecretvalue ~= nil and issecretvalue(value)
end

local function StripTooltipCodes(text)
    return (text:gsub("|A.-|a", ""):gsub("|T.-|t", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end

local function CleanName(text)
    if type(text) ~= "string" or Secret(text) or text == "" then
        return
    end
    return (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end

local function IndexHerbNodes()
    wipe(NODE_REQ)
    wipe(NODE_MATCH)
    for _, v in ipairs(HERB_LEVELS) do
        local object = v[3] or v[2]
        if type(object) == "string" and object ~= "" then
            local key = object:lower()
            NODE_REQ[key] = { req = v[1], label = object }
            NODE_MATCH[#NODE_MATCH + 1] = key
        end
    end
    table.sort(NODE_MATCH, function(a, b)
        return #a > #b
    end)
end

IndexHerbNodes()

local function WordMatch(haystack, needle, at)
    local before = at == 1 or not haystack:sub(at - 1, at - 1):find("%a")
    local afterAt = at + #needle
    local after = afterAt > #haystack or not haystack:sub(afterAt, afterAt):find("%a")
    return before and after
end

local function MatchHerb(title)
    title = strlower(strtrim(StripTooltipCodes(title)))
    if title == "" then
        return
    end
    for _, needle in ipairs(NODE_MATCH) do
        local i = title:find(needle, 1, true)
        if i and WordMatch(title, needle, i) then
            return NODE_REQ[needle]
        end
    end
end

local function TitleFromData(data)
    if type(data) ~= "table" or Secret(data) then
        return
    end
    local ok, lines = pcall(function()
        return data.lines
    end)
    if not ok or type(lines) ~= "table" or Secret(lines) then
        return
    end
    local okLine, line = pcall(function()
        return lines[1]
    end)
    if not okLine or type(line) ~= "table" or Secret(line) then
        return
    end
    local okText, left = pcall(function()
        return line.leftText
    end)
    if not okText then
        return
    end
    return CleanName(left)
end

local function LeftFontString(tooltip, i)
    local name = tooltip.GetName and tooltip:GetName()
    return name and _G[name .. "TextLeft" .. i]
end

local function SafeText(fontString)
    if not fontString or not fontString.GetText then
        return
    end
    local ok, text = pcall(fontString.GetText, fontString)
    if not ok or type(text) ~= "string" or Secret(text) or text == "" then
        return
    end
    return text
end

local function TitleFromTip(tooltip)
    return CleanName(SafeText(LeftFontString(tooltip, 1)))
end

local function DataTypeOf(data)
    if type(data) ~= "table" then
        return
    end
    local ok, value = pcall(function()
        return data.type
    end)
    if ok then
        return value
    end
end

local function SkipType(data)
    local types = Enum and Enum.TooltipDataType
    local dataType = DataTypeOf(data)
    if not types or not dataType then
        return false
    end
    return dataType == types.Item
        or dataType == types.Spell
        or dataType == types.UnitAura
        or dataType == types.Minimap
        or dataType == types.MinimapMouseover
end

local function LineHas(tooltip, needle, fromStart)
    local n = tooltip.NumLines and tooltip:NumLines() or 0
    for i = 1, n do
        local text = SafeText(LeftFontString(tooltip, i))
        if text then
            if fromStart then
                if strlower(strtrim(StripTooltipCodes(text))):find(needle, 1, false) then
                    return true
                end
            elseif text:find(needle, 1, true) then
                return true
            end
        end
    end
    return false
end

local function CultivationKnown()
    local book = C_SpellBook
    local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player
    if book and book.IsSpellKnown and bank then
        local ok, known = pcall(book.IsSpellKnown, CULTIVATION_SPELL, bank)
        if ok and not Secret(known) and known == true then
            return true
        end
    end
    if type(IsPlayerSpell) == "function" then
        local ok, known = pcall(IsPlayerSpell, CULTIVATION_SPELL)
        if ok and not Secret(known) and known then
            return true
        end
    end
    return false
end

-- Ready, or remaining seconds (nil if secret / unknown). Spell 20552 shares CD with the 3s cultivate cast.
local function CultivationReady()
    if not C_Spell or not C_Spell.GetSpellCooldown then
        return false
    end
    local ok, cooldown = pcall(C_Spell.GetSpellCooldown, CULTIVATION_SPELL)
    if not ok or type(cooldown) ~= "table" or Secret(cooldown) then
        return false
    end
    local duration, active = cooldown.duration, cooldown.isActive
    local recover, start = cooldown.timeUntilEndOfStartRecover, cooldown.startTime
    if Secret(duration) or Secret(active) or Secret(recover) or Secret(start) then
        return false
    end
    if type(duration) == "number" and duration <= CULTIVATION_GCD then
        return true
    end
    if active == false then
        return true
    end
    local left = recover
    if left == nil and type(start) == "number" and type(duration) == "number" then
        left = start + duration - GetTime()
    end
    if type(left) ~= "number" then
        return false
    end
    if left <= 0 then
        return true
    end
    return false, left
end

local function CultivateNeedLevel(req)
    req = tonumber(req) or 1
    if req < 1 then
        req = 1
    end
    return math.ceil(req / 5)
end

-- "ready" green, "cd" orange, "low" red, nil = skip.
local function CultivateStatus(req)
    if not CultivationKnown() then
        return
    end
    if C_Spell and C_Spell.IsSpellPassive then
        local ok, passive = pcall(C_Spell.IsSpellPassive, CULTIVATION_SPELL)
        if ok and not Secret(passive) and passive then
            return
        end
    end
    local okLevel, level = pcall(UnitLevel, "player")
    if not okLevel or type(level) ~= "number" or Secret(level) then
        return
    end
    req = tonumber(req) or 1
    local need = CultivateNeedLevel(req)
    if level < need or level * 5 < req then
        return "low", need
    end
    local ready, remain = CultivationReady()
    if ready then
        return "ready", need
    end
    return "cd", need, remain
end

local function HexColor(color)
    if type(color) == "table" then
        local r = color.r or color[1] or 1
        local g = color.g or color[2] or 1
        local b = color.b or color[3] or 1
        return format("%02x%02x%02x", r * 255, g * 255, b * 255), r, g, b
    end
    return "ffffd100", 1, 0.82, 0
end

local function FormatRemain(sec)
    sec = math.floor((tonumber(sec) or 0) + 0.5)
    if sec < 0 then
        sec = 0
    end
    if sec >= 60 then
        return format("%d:%02d", math.floor(sec / 60), sec % 60)
    end
    return tostring(sec)
end

local function CultivateText(status, needLevel, remain)
    local color, label
    if status == "low" then
        color = RED_FONT_COLOR or { 1, 0.1, 0.1 }
        label = "Cultivate (L" .. tostring(needLevel or "?") .. ")"
    elseif status == "cd" then
        color = ORANGE_FONT_COLOR or DIFFICULT_DIFFICULTY_COLOR or { 1, 0.5, 0.25 }
        if remain then
            label = "Cultivate - " .. FormatRemain(remain)
        else
            label = "Cultivate"
        end
    else
        color = EASY_DIFFICULTY_COLOR or { 0.25, 0.75, 0.25 }
        label = "Cultivate"
    end
    local hex, r, g, b = HexColor(color)
    return "|cff" .. hex .. label .. "|r", r, g, b
end

local function PotionIconMarkup(itemID)
    itemID = tonumber(itemID)
    if not itemID or itemID < 1 then
        return ""
    end
    local get = C_Item and C_Item.GetItemIconByID
    if type(get) ~= "function" then
        get = GetItemIcon
    end
    if type(get) ~= "function" then
        return ""
    end
    local ok, icon = pcall(get, itemID)
    if not ok or Secret(icon) then
        return ""
    end
    if type(icon) == "number" and icon > 0 then
        return string.format("|T%d:16:16:0:0|t ", icon)
    end
    if type(icon) == "string" and icon ~= "" then
        return string.format("|T%s:16:16:0:0|t ", icon)
    end
    return ""
end

local function WantFirstAid()
    local db = ns.db
    return not db or db.showFirstAidTooltip ~= false
end

local function WantTimer()
    local db = ns.db
    return type(db) == "table" and db.showCultivationTimer == true
end

local function AddFirstAidLine(tooltip, title)
    if not WantFirstAid() then
        return
    end
    local herb = title and HERBS[title]
    if not herb then
        return
    end
    if LineHas(tooltip, herb.potion) then
        return
    end
    local okLevel, playerLevel = pcall(UnitLevel, "player")
    if not okLevel or Secret(playerLevel) then
        return
    end
    playerLevel = tonumber(playerLevel) or 1
    local color = (playerLevel >= herb.level) and "|cff00ff00" or "|cffff3333"
    local text = string.format("%s%s %s(L%d)|r", PotionIconMarkup(herb.item), herb.potion, color, herb.level)
    pcall(tooltip.AddLine, tooltip, text, 1, 0.82, 0, true)
end

local function AddCultivateLine(tooltip, title)
    if not WantTimer() then
        return
    end
    if LineHas(tooltip, "^cultivate", true) then
        return
    end
    local info = title and MatchHerb(title)
    if not info then
        return
    end
    local status, needLevel, remain = CultivateStatus(info.req)
    if not status then
        return
    end
    local text, r, g, b = CultivateText(status, needLevel, remain)
    pcall(tooltip.AddLine, tooltip, text, r, g, b, true)
end

local function OnHerbTooltip(tooltip, data)
    if tooltip ~= GameTooltip then
        return
    end
    if tooltip.IsForbidden and tooltip:IsForbidden() then
        return
    end
    if SkipType(data) then
        return
    end
    local title = TitleFromData(data) or TitleFromTip(tooltip)
    if not title then
        return
    end
    AddFirstAidLine(tooltip, title)
    AddCultivateLine(tooltip, title)
end

local function InstallHooks()
    if ns.hooked then
        return
    end
    if not TooltipDataProcessor or not Enum or not Enum.TooltipDataType then
        return
    end
    ns.hooked = true
    local types = Enum.TooltipDataType
    for _, key in ipairs({ "Unit", "Object", "Corpse" }) do
        if types[key] then
            pcall(TooltipDataProcessor.AddTooltipPostCall, types[key], OnHerbTooltip)
        end
    end
end

function ns.BuildOptions(db)
    if not Settings or not Settings.RegisterVerticalLayoutCategory or not Settings.RegisterAddOnSetting or not Settings.CreateCheckbox then
        return
    end
    local category = Settings.RegisterVerticalLayoutCategory("First Aid Cultivation")
    local firstAid = Settings.RegisterAddOnSetting(
        category, "FirstAidCultivation_showFirstAidTooltip", "showFirstAidTooltip", db,
        "boolean", "First Aid tooltip", true
    )
    Settings.CreateCheckbox(category, firstAid, "On a world herb, show the First Aid potion that plant makes. Green (L14) means your level is high enough to Cultivate it. Red means it is not.")
    local timer = Settings.RegisterAddOnSetting(
        category, "FirstAidCultivation_showCultivationTimer", "showCultivationTimer", db,
        "boolean", "Cultivation timer", false
    )
    Settings.CreateCheckbox(category, timer, "Tauren only. Green Cultivate when the racial is ready. Orange Cultivate - 14:32 while it cools down. Red Cultivate (L60) if your level is too low for that herb.")
    Settings.RegisterAddOnCategory(category)
end

local events = {}

function events:ADDON_LOADED(loaded)
    if loaded ~= addonName then
        return
    end
    FirstAidCultivationDB = FirstAidCultivationDB or {}
    local db = FirstAidCultivationDB
    for key, value in pairs(defaults) do
        if db[key] == nil then
            db[key] = value
        end
    end
    ns.db = db
    ns.BuildOptions(db)
    InstallHooks()
end

local frame = CreateFrame("Frame")
frame:SetScript("OnEvent", function(_, event, ...)
    if events[event] then
        events[event](_, ...)
    end
end)
frame:RegisterEvent("ADDON_LOADED")
