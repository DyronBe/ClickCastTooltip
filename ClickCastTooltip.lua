-- Ajoute au tooltip d'un cadre d'unité la liste des « sorts à la souris » (C_ClickBindings).

local _, ns = ...
local L = ns.L

local BUTTONS = {
    LeftButton = L.buttonLeft,
    RightButton = L.buttonRight,
    MiddleButton = L.buttonMiddle,
    Button4 = L.button4,
    Button5 = L.button5,
}
local BUTTON_ORDER = { LeftButton = 1, RightButton = 2, MiddleButton = 3, Button4 = 4, Button5 = 5 }

local COLOR_UNKNOWN = "|cff808080"
local COLOR_OUT_OF_RANGE = "|cffff4040"
local COLOR_UNUSABLE = "|cffff9933"

-- En combat, le moteur peut renvoyer des valeurs secrètes illisibles : on les ignore.
local function isSecret(v)
    return issecretvalue and issecretvalue(v)
end

local isKnown = IsSpellKnownOrOverridesKnown or IsPlayerSpell

local function remainingText(seconds)
    return (seconds < 10 and "%.1f s" or "%d s"):format(seconds)
end

-- Premier coût qui s'applique : le jeu liste aussi des coûts liés à une aura absente.
local function activeCost(spellID)
    local costs = C_Spell.GetSpellPowerCost(spellID)
    if not costs or isSecret(costs) then return nil end
    for _, c in ipairs(costs) do
        local applies = not c.requiredAuraID or c.requiredAuraID == 0 or c.hasRequiredAura
        if applies and not isSecret(c.cost) and not isSecret(c.costPercent)
            and ((c.cost or 0) > 0 or (c.costPercent or 0) > 0) then
            return c
        end
    end
end

-- Coût selon l'option costMode : « percent » (4 %), « short » (5.5k), « none ».
local function costText(spellID)
    local mode = ClickCastTooltipDB.costMode
    if mode == "none" then return nil end
    local c = activeCost(spellID)
    if not c then return nil end
    local text
    if (c.cost or 0) == 0 then
        text = c.costPercent .. " %"
    elseif c.type == Enum.PowerType.Mana then
        local max = UnitPowerMax("player", c.type)
        if mode == "percent" and max and not isSecret(max) and max > 0 then
            text = math.max(1, math.floor(c.cost / max * 100 + 0.5)) .. " %"
        elseif c.cost >= 1000 then
            text = ("%.1fk"):format(c.cost / 1000)
        else
            text = tostring(c.cost)
        end
    else
        -- Rage, énergie, puissance sacrée… : petites valeurs, le type compte.
        text = c.cost .. " " .. (_G[c.name] or c.name or "")
    end
    return "|cff4da6ff" .. text .. "|r"
end

-- Recharge en cours seulement : « 8 s », ou « 1/2 6.9 s » pour un sort à charges.
local function cooldownText(spellID)
    if not ClickCastTooltipDB.showCooldown then return nil end
    local text
    local ch = C_Spell.GetSpellCharges(spellID)
    if ch and not isSecret(ch.maxCharges) and not isSecret(ch.currentCharges) and (ch.maxCharges or 0) > 1 then
        text = ("%d/%d"):format(ch.currentCharges, ch.maxCharges)
        if ch.currentCharges < ch.maxCharges
            and not isSecret(ch.cooldownStartTime) and not isSecret(ch.cooldownDuration) then
            local remaining = ch.cooldownStartTime + ch.cooldownDuration - GetTime()
            if remaining > 0 then text = text .. " " .. remainingText(remaining) end
        end
    else
        local cd = C_Spell.GetSpellCooldown(spellID)
        -- duration > 1.5 : ignore le temps de recharge global
        if cd and not isSecret(cd.startTime) and not isSecret(cd.duration) and cd.duration > 1.5 then
            local remaining = cd.startTime + cd.duration - GetTime()
            if remaining > 0 then text = remainingText(remaining) end
        end
    end
    if text then return "|cffaaaaaa" .. text .. "|r" end
end

local function clickLabel(binding)
    local mods = C_ClickBindings.GetStringFromModifiers(binding.modifiers)
    local button = BUTTONS[binding.button] or binding.button
    if mods and mods ~= "" then return mods .. " + " .. button end
    return button
end

-- Unité du cadre survolé et cadre qui la porte. Le survol peut venir d'un sous-cadre
-- (barre de vie ou de ressource) : on remonte alors quelques parents.
local function frameUnit(owner)
    for _ = 1, 4 do
        if not owner or owner == UIParent or owner == WorldFrame then return nil end
        local unit = owner.unit or (owner.GetAttribute and owner:GetAttribute("unit"))
        if unit then return unit, owner end
        owner = owner.GetParent and owner:GetParent()
    end
end

-- Raccourcis liés à un sort ou à une macro, triés par bouton puis modificateurs.
local function collectLines()
    local lines = {}
    for _, b in ipairs(C_ClickBindings.GetProfileInfo() or {}) do
        local l = {
            key = b.button .. ":" .. (b.modifiers or 0),
            order = (BUTTON_ORDER[b.button] or 9) * 100 + (b.modifiers or 0),
            left = clickLabel(b),
        }
        if b.type == Enum.ClickBindingType.Spell then
            l.spellID = b.actionID
            l.name = C_Spell.GetSpellName(b.actionID)
        elseif b.type == Enum.ClickBindingType.Macro then
            l.macro = b.actionID
            l.name = GetMacroInfo(b.actionID)
        end
        if l.name then lines[#lines + 1] = l end
    end
    table.sort(lines, function(a, b) return a.order < b.order end)
    return lines
end

-- Options sauvegardées (SavedVariables) et page dans Options > AddOns.
local DEFAULTS = { mode = "cursor", position = "below", growth = "down", align = "left", fontSize = 12, shown = {},
    costMode = "percent", showCooldown = true }

local MODES = {
    { "tooltip", L.modeTooltip },
    { "cursor", L.modeCursor },
    { "fixed", L.modeFixed },
}

-- Position de l'infobulle autour du pointeur : point d'ancrage de l'infobulle, décalage x, y, libellé.
-- Le pointeur s'étend vers le bas et la droite de sa pointe, d'où les décalages plus grands de ces côtés.
local POSITIONS = {
    below = { "TOP", 0, -28, L.posBelow },
    above = { "BOTTOM", 0, 8, L.posAbove },
    right = { "LEFT", 24, 0, L.posRight },
    left = { "RIGHT", -8, 0, L.posLeft },
}
local POSITION_CHOICES = {}
for _, key in ipairs({ "below", "above", "right", "left" }) do
    POSITION_CHOICES[#POSITION_CHOICES + 1] = { key, POSITIONS[key][4] }
end

local GROWTHS = {
    { "down", L.growthDown },
    { "up", L.growthUp },
}

local COST_MODES = {
    { "percent", L.costPercent },
    { "short", L.costShort },
    { "none", L.costNone },
}

local ALIGNS = {
    { "left", L.alignLeft },
    { "right", L.alignRight },
}

-- Cadre à glisser qui matérialise la position fixe ; l'infobulle s'y accroche.
local mover = CreateFrame("Frame", "ClickCastTooltipMover", UIParent, "BackdropTemplate")
mover:SetSize(220, 60)
mover:SetPoint("CENTER")
mover:SetFrameStrata("DIALOG")
mover:SetClampedToScreen(true)
mover:SetMovable(true)
mover:EnableMouse(true)
mover:RegisterForDrag("LeftButton")
mover:SetBackdrop({
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    edgeSize = 16,
    insets = { left = 4, right = 4, top = 4, bottom = 4 },
})
mover:SetBackdropColor(0, 0.4, 0.8, 0.7)
local moverLabel = mover:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
moverLabel:SetPoint("CENTER")
moverLabel:SetWidth(200)
moverLabel:SetText(L.moverText)
mover:Hide()

mover:SetScript("OnDragStart", mover.StartMoving)
mover:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    self:SetUserPlaced(false) -- position gardée dans nos options, pas dans le cache du jeu
    local point, _, relPoint, x, y = self:GetPoint()
    ClickCastTooltipDB.fixedPoint = { point, relPoint, x, y }
end)
mover:SetScript("OnMouseUp", function(self, button)
    if button == "RightButton" then self:Hide() end
end)

local function toggleMover()
    mover:SetShown(not mover:IsShown())
end

SLASH_CLICKCASTTOOLTIP1 = "/cct"
SlashCmdList.CLICKCASTTOOLTIP = toggleMover

local loader = CreateFrame("Frame")
-- PLAYER_LOGIN plutôt qu'ADDON_LOADED : les raccourcis et noms de sorts sont alors disponibles.
loader:RegisterEvent("PLAYER_LOGIN")
loader:SetScript("OnEvent", function()
    local db = ClickCastTooltipDB or {}
    ClickCastTooltipDB = db
    -- Reprise de la case à cocher de la 0.3.0, remplacée par le choix du mode.
    if db.cursorTip == false then db.mode = "tooltip" end
    db.cursorTip, db.anchorCursor = nil, nil
    for k, v in pairs(DEFAULTS) do
        if db[k] == nil then db[k] = v end
    end
    if db.fixedPoint then
        local p = db.fixedPoint
        mover:ClearAllPoints()
        mover:SetPoint(p[1], UIParent, p[2], p[3], p[4])
    end

    if not (Settings and Settings.RegisterVerticalLayoutCategory) then return end
    local category, layout = Settings.RegisterVerticalLayoutCategory("Click Cast Tooltip")
    local createDropdown = Settings.CreateDropdown or Settings.CreateDropDown -- renommé en 11.0
    local function addDropdown(key, label, tooltip, choices)
        local setting = Settings.RegisterAddOnSetting(category, "ClickCastTooltip_" .. key, key,
            db, type(""), label, DEFAULTS[key])
        createDropdown(category, setting, function()
            local container = Settings.CreateControlTextContainer()
            for _, c in ipairs(choices) do container:Add(c[1], c[2]) end
            return container:GetData()
        end, tooltip)
    end

    addDropdown("mode", L.mode, L.modeDesc, MODES)
    addDropdown("position", L.position, L.positionDesc, POSITION_CHOICES)
    addDropdown("growth", L.growth, L.growthDesc, GROWTHS)
    addDropdown("align", L.align, L.alignDesc, ALIGNS)
    addDropdown("costMode", L.costMode, L.costModeDesc, COST_MODES)
    local cdSetting = Settings.RegisterAddOnSetting(category, "ClickCastTooltip_showCooldown", "showCooldown",
        db, type(true), L.showCooldown, DEFAULTS.showCooldown)
    Settings.CreateCheckbox(category, cdSetting,
        L.showCooldownDesc)

    if Settings.CreateSlider and Settings.CreateSliderOptions then
        local sizeSetting = Settings.RegisterAddOnSetting(category, "ClickCastTooltip_fontSize", "fontSize",
            db, type(0), L.fontSize, DEFAULTS.fontSize)
        local sizeOptions = Settings.CreateSliderOptions(8, 20, 1)
        sizeOptions:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right)
        Settings.CreateSlider(category, sizeSetting, sizeOptions,
            L.fontSizeDesc)
    end
    if CreateSettingsButtonInitializer and layout then
        layout:AddInitializer(CreateSettingsButtonInitializer(L.fixedPosition, L.moveTooltip, toggleMover,
            L.moveTooltipDesc, true))
    end

    -- Une case par raccourci actuel ; la liste n'est reconstruite qu'au prochain /reload.
    if CreateSettingsListSectionHeaderInitializer and layout then
        layout:AddInitializer(CreateSettingsListSectionHeaderInitializer(L.shownHeader))
    end
    for _, l in ipairs(collectLines()) do
        if db.shown[l.key] == nil then db.shown[l.key] = true end
        local setting = Settings.RegisterAddOnSetting(category, "ClickCastTooltip_shown_" .. l.key, l.key,
            db.shown, type(true), L.shortcutLabel:format(l.left, l.name), true)
        Settings.CreateCheckbox(category, setting, L.shownDesc)
    end

    Settings.RegisterAddOnCategory(category)
end)

-- Infobulle séparée qui ne contient que les sorts.
local cursorTip = CreateFrame("GameTooltip", "ClickCastTooltipFrame", UIParent, "GameTooltipTemplate")
-- Police commune à toutes les lignes : sinon la ligne 1 prend la police de titre, plus grande.
local spellFont = CreateFont("ClickCastTooltipFont")
spellFont:CopyFontObject(GameTooltipText)

local function applyFont()
    local path, _, flags = GameTooltipText:GetFont()
    spellFont:SetFont(path, ClickCastTooltipDB.fontSize, flags)
    for i = 1, cursorTip:NumLines() do
        _G["ClickCastTooltipFrameTextLeft" .. i]:SetFontObject(spellFont)
        _G["ClickCastTooltipFrameTextRight" .. i]:SetFontObject(spellFont)
    end
end
cursorTip:SetClampedToScreen(true)

local function placeCursorTip()
    cursorTip:ClearAllPoints()
    if ClickCastTooltipDB.mode == "fixed" then
        local corner = (ClickCastTooltipDB.growth == "up" and "BOTTOM" or "TOP")
            .. (ClickCastTooltipDB.align == "right" and "RIGHT" or "LEFT")
        cursorTip:SetPoint(corner, mover, corner)
        return
    end
    local p = POSITIONS[ClickCastTooltipDB.position] or POSITIONS.below
    local x, y = GetCursorPosition()
    local scale = UIParent:GetEffectiveScale()
    cursorTip:SetPoint(p[1], UIParent, "BOTTOMLEFT", x / scale + p[2], y / scale + p[3])
end

-- Lignes affichées (dans trackedTip, au survol de trackedOwner), pour pouvoir les mettre à jour.
local tracked = {}
local trackedUnit, trackedTip, trackedOwner
local refresh -- défini plus bas

-- L'infobulle séparée suit la souris sur le cadre d'unité, sous-cadres compris, sans dépendre
-- du tooltip du jeu : celui-ci se ferme ou change de propriétaire sur les barres de vie et de ressource.
cursorTip:HookScript("OnUpdate", function(self, elapsed)
    if not (trackedOwner and trackedOwner:IsVisible() and trackedOwner:IsMouseOver()) then
        tracked = {}
        self:Hide()
        return
    end
    placeCursorTip()
    refresh(elapsed)
end)

-- Sort réellement lancé : sort courant de la macro, puis remplacement éventuel par un talent.
local function currentSpell(l)
    local id = l.spellID
    if l.macro then id = GetMacroSpell(l.macro) end
    if not id or isSecret(id) then return nil end
    local override = C_Spell.GetOverrideSpell(id)
    if override and not isSecret(override) and override ~= 0 then return override end
    return id
end

-- Couleur du nom selon l'état du sort sur l'unité survolée ; nil = état normal ou inconnu.
local function stateColor(spellID, unit)
    local inRange = C_Spell.IsSpellInRange(spellID, unit)
    if not isSecret(inRange) and inRange == false then return COLOR_OUT_OF_RANGE end
    local usable = C_Spell.IsSpellUsable(spellID)
    if not isSecret(usable) and usable == false then return COLOR_UNUSABLE end
end

-- Texte de droite d'une ligne : nom, coût, recharge (recalculé à chaque rafraîchissement).
local function lineText(l, unit)
    local id = currentSpell(l)
    local name = l.name
    if id then
        local spellName = C_Spell.GetSpellName(id)
        if l.macro and spellName then
            name = name .. " (" .. spellName .. ")"
        elseif spellName then
            name = spellName
        end
    end
    if not id then return name end

    if not l.macro and not isKnown(l.spellID) and not isKnown(id) then
        return COLOR_UNKNOWN .. name .. " (" .. L.notLearned .. ")|r"
    end

    local color = stateColor(id, unit)
    local parts = { color and (color .. name .. "|r") or name }
    parts[#parts + 1] = costText(id)
    parts[#parts + 1] = cooldownText(id)
    return table.concat(parts, " ")
end


local function addLines(tooltip)
    if tooltip ~= GameTooltip or not ClickCastTooltipDB then return end -- options chargées à PLAYER_LOGIN
    tracked = {}
    cursorTip:Hide()
    trackedUnit, trackedOwner = frameUnit(tooltip:GetOwner())
    if not trackedUnit then return end
    local lines = {}
    for _, l in ipairs(collectLines()) do
        if ClickCastTooltipDB.shown[l.key] ~= false then lines[#lines + 1] = l end
    end
    if #lines == 0 then return end

    if ClickCastTooltipDB and ClickCastTooltipDB.mode ~= "tooltip" then
        trackedTip = cursorTip
        cursorTip:SetOwner(UIParent, "ANCHOR_NONE")
    else
        trackedTip = tooltip
        tooltip:AddLine(" ")
    end
    for _, l in ipairs(lines) do
        l.text = lineText(l, trackedUnit)
        trackedTip:AddDoubleLine(l.left, l.text, 1, 0.82, 0, 1, 1, 1)
        l.index = trackedTip:NumLines()
        tracked[#tracked + 1] = l
    end
    if trackedTip == cursorTip then
        applyFont()
        placeCursorTip()
        cursorTip:Show()
    end
end

TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, addLines)

-- Rafraîchit portée, coût et recharge tant que l'infobulle qui porte les lignes reste affichée.
local elapsedSinceUpdate = 0
refresh = function(elapsed)
    elapsedSinceUpdate = elapsedSinceUpdate + elapsed
    if elapsedSinceUpdate < 0.1 or #tracked == 0 then return end
    elapsedSinceUpdate = 0
    local changed = false
    local prefix = trackedTip:GetName()
    for _, l in ipairs(tracked) do
        local left = _G[prefix .. "TextLeft" .. l.index]
        local right = _G[prefix .. "TextRight" .. l.index]
        -- Le tooltip a été réutilisé pour autre chose : on arrête.
        if not left or left:GetText() ~= l.left or not right then
            tracked = {}
            cursorTip:Hide()
            return
        end
        local text = lineText(l, trackedUnit)
        if text ~= l.text then
            l.text = text
            right:SetText(text)
            changed = true
        end
    end
    if changed then trackedTip:Show() end -- recalcule la largeur
end

GameTooltip:HookScript("OnUpdate", function(_, elapsed)
    if trackedTip == GameTooltip then refresh(elapsed) end
end)

-- En mode « tooltip du jeu », les lignes disparaissent avec lui ; l'infobulle séparée gère sa propre fermeture.
GameTooltip:HookScript("OnHide", function()
    if trackedTip == GameTooltip then tracked = {} end
end)
