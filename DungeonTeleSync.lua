-- Dungeon Tele Sync (DTS) Addon
-- Coordinates dungeon teleport spells across party members

local addonName = "DungeonTeleSync"
local addon = {}

-- Addon communication prefix
local ADDON_PREFIX = "DTSTeleport"

-- Tracker frame and data
local trackerFrame = nil
local teleportUsageList = {} -- Table to track who used teleports
local addonUsers = {} -- Table to track who has the addon (sends/receives messages)
local playerCooldowns = {} -- Table to track cooldown status of each player
local playerCastingStatus = {} -- Table to track who is currently casting
local playerKnownSpells = {} -- Table to track which spells each player knows

-- Known dungeon teleport spell IDs (comprehensive list from all expansions)
local DUNGEON_TELEPORT_SPELLS = {
    -- Test spell for development
    [49361] = "Stonard", -- For testing
    
    -- Cataclysm
    [410080] = "Teleport: The Vortex Pinnacle",
    [424142] = "Teleport: Throne of the Tides",
    [445424] = "Teleport: Grim Batol",
    
    -- Pandaria
    [131204] = "Teleport: Temple of the Jade Serpent",
    [131205] = "Teleport: Stormstout Brewery",
    [131225] = "Teleport: Gate of the Setting Sun",
    [131206] = "Teleport: Shado-Pan Monastery",
    [131228] = "Teleport: Siege of Niuzao Temple",
    [131222] = "Teleport: Mogu'shan Palace",
    [131232] = "Teleport: Scholomance",
    [131231] = "Teleport: Scarlet Halls",
    [131229] = "Teleport: Scarlet Monastery",
    
    -- Warlords of Draenor
    [159898] = "Teleport: Skyreach",
    [159895] = "Teleport: Bloodmaul Slag Mines",
    [159897] = "Teleport: Auchindoun",
    [159899] = "Teleport: Shadowmoon Burial Grounds",
    [159900] = "Teleport: Grimrail Depot",
    [159902] = "Teleport: Upper Blackrock Spire",
    [159901] = "Teleport: The Everbloom",
    [159896] = "Teleport: Iron Docks",
    
    -- Legion
    [424163] = "Teleport: Darkheart Thicket",
    [424153] = "Teleport: Black Rook Hold",
    [393764] = "Teleport: Halls of Valor",
    [410078] = "Teleport: Neltharion's Lair",
    [393766] = "Teleport: Court of Stars",
    [373262] = "Teleport: Karazhan",
    
    -- Battle for Azeroth
    [424187] = "Teleport: Atal'Dazar",
    [410071] = "Teleport: Freehold",
    [467553] = "Teleport: The MOTHERLODE!!",
    [467555] = "Teleport: The MOTHERLODE!! (Alt)",
    [424167] = "Teleport: Waycrest Manor",
    [410074] = "Teleport: The Underrot",
    [445418] = "Teleport: Siege of Boralus",
    [464256] = "Teleport: Siege of Boralus (Alt)",
    [373274] = "Teleport: Operation: Mechagon",
    
    -- Shadowlands
    [354464] = "Teleport: Mists of Tirna Scithe",
    [354462] = "Teleport: The Necrotic Wake",
    [354468] = "Teleport: De Other Side",
    [354465] = "Teleport: Halls of Atonement",
    [354463] = "Teleport: Plaguefall",
    [354469] = "Teleport: Sanguine Depths",
    [354466] = "Teleport: Spires of Ascension",
    [354467] = "Teleport: Theater of Pain",
    [367416] = "Teleport: Tazavesh",
    
    -- Dragonflight
    [393256] = "Teleport: Ruby Life Pools",
    [393262] = "Teleport: The Nokhud Offensive",
    [393279] = "Teleport: The Azure Vault",
    [393273] = "Teleport: Algeth'ar Academy",
    [393222] = "Teleport: Uldaman: Legacy of Tyr",
    [393276] = "Teleport: Neltharus",
    [393267] = "Teleport: Brackenhide Hollow",
    [393283] = "Teleport: Halls of Infusion",
    [424197] = "Teleport: Dawn of the Infinite",
    
    -- The War Within
    [445444] = "Teleport: Priory of the Sacred Flame",
    [445443] = "Teleport: The Rookery",
    [445269] = "Teleport: The Stonevault",
    [445416] = "Teleport: City of Threads",
    [445417] = "Teleport: Ara-Kara, City of Echoes",
    [445441] = "Teleport: Darkflame Cleft",
    [445414] = "Teleport: The Dawnbreaker",
    [445440] = "Teleport: Cinderbrew Meadery",
    [1216786] = "Teleport: Operation: Floodgate",
    [1237124] = "Teleport: Eco-Dome Al'dani"
}

-- Function to normalize player names (remove realm suffix for consistency)
local function NormalizePlayerName(playerName)
    if not playerName then return nil end
    -- Remove realm suffix (everything after the dash)
    local normalizedName = string.match(playerName, "([^-]+)")
    return normalizedName or playerName
end

-- Frame for handling events
local frame = CreateFrame("Frame")

-- Forward declaration
local UpdateTrackerDisplay

-- Function to create/update tracker frame
local function CreateTrackerFrame()
    if not trackerFrame then
        -- Create the main tracker frame with soft black backdrop
        trackerFrame = CreateFrame("Frame", "DTSTrackerFrame", UIParent, "BackdropTemplate")
        trackerFrame:SetSize(280, 220) -- More compact width, increased height for title
        trackerFrame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 50, -50)
        trackerFrame:EnableMouse(true)
        trackerFrame:SetMovable(true)
        trackerFrame:RegisterForDrag("LeftButton")
        trackerFrame:SetScript("OnDragStart", trackerFrame.StartMoving)
        trackerFrame:SetScript("OnDragStop", trackerFrame.StopMovingOrSizing)
        
        -- Create soft black backdrop without border
        local backdrop = {
            bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
            tile = true,
            tileSize = 16,
            insets = { left = 0, right = 0, top = 0, bottom = 0 }
        }
        trackerFrame:SetBackdrop(backdrop)
        trackerFrame:SetBackdropColor(0, 0, 0, 0.8) -- Soft black with transparency
        
        -- Create title section
        local titleFrame = CreateFrame("Frame", nil, trackerFrame)
        titleFrame:SetSize(280, 25)
        titleFrame:SetPoint("TOP", trackerFrame, "TOP", 0, 0)
        
        -- Title background (slightly lighter)
        local titleBg = titleFrame:CreateTexture(nil, "BACKGROUND")
        titleBg:SetAllPoints(titleFrame)
        titleBg:SetTexture("Interface\\ChatFrame\\ChatFrameBackground")
        titleBg:SetColorTexture(0.1, 0.1, 0.1, 0.9)
        
        -- Title text
        local titleText = titleFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        titleText:SetPoint("CENTER", titleFrame, "CENTER", 0, 0)
        titleText:SetText("Dungeon Tele Sync")
        titleText:SetTextColor(0.8, 0.8, 1) -- Light blue title
        
        -- Create clear button with text (moved to title bar, top-left)
        local clearTextButton = CreateFrame("Button", nil, titleFrame)
        clearTextButton:SetSize(40, 20)
        clearTextButton:SetPoint("LEFT", titleFrame, "LEFT", 5, 0)
        
        -- Create FontString for the text
        local clearText = clearTextButton:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        clearText:SetPoint("CENTER", clearTextButton, "CENTER", 0, 0)
        clearText:SetText("Clear")
        clearText:SetTextColor(1, 0.5, 0.5) -- Light red
        
        clearTextButton:SetScript("OnClick", function()
            teleportUsageList = {}
            addonUsers = {}
            playerCooldowns = {}
            playerCastingStatus = {}
            playerKnownSpells = {}
            -- Re-add ourselves as having the addon
            local playerName = UnitName("player")
            if playerName then
                addonUsers[NormalizePlayerName(playerName)] = true
            end
            -- Hide the tracker when cleared instead of updating display
            if trackerFrame then
                trackerFrame:Hide()
            end
            print("|cff00ff00[DTS]|r Tracker cleared!")
        end)
        clearTextButton:SetScript("OnEnter", function(self)
            clearText:SetTextColor(1, 0.2, 0.2) -- Darker red on hover
        end)
        clearTextButton:SetScript("OnLeave", function(self)
            clearText:SetTextColor(1, 0.5, 0.5) -- Light red
        end)
        
        -- Create small close button (moved to title bar, top-right)
        local closeButton = CreateFrame("Button", nil, titleFrame)
        closeButton:SetSize(16, 16)
        closeButton:SetPoint("RIGHT", titleFrame, "RIGHT", -5, 0)
        closeButton:SetNormalTexture("Interface\\Buttons\\UI-Panel-MinimizeButton-Up")
        closeButton:SetScript("OnClick", function()
            trackerFrame:Hide()
        end)
        
        -- Create content frame (positioned below title)
        local contentFrame = CreateFrame("Frame", "DTSContentFrame", trackerFrame)
        contentFrame:SetSize(260, 190) -- Adjusted for more compact layout and title space
        contentFrame:SetPoint("TOPLEFT", trackerFrame, "TOPLEFT", 10, -30) -- Moved down to account for title
        
        -- Store references
        trackerFrame.contentFrame = contentFrame
    end
    
    return trackerFrame
end

-- Function to check if all group members are in dungeon instances
local function CheckAndAutoHide()
    if not trackerFrame or not trackerFrame:IsVisible() then
        return
    end
    
    -- Only check if we're in a group
    local numGroupMembers = GetNumGroupMembers()
    if numGroupMembers == 0 then
        return
    end
    
    local allInInstance = true
    local playersChecked = 0
    
    -- Check all group members including player
    for i = 1, numGroupMembers do
        local unit = IsInRaid() and "raid"..i or "party"..i
        if i == numGroupMembers and not IsInRaid() then
            unit = "player" -- Include player in party check
        end
        
        if UnitExists(unit) then
            playersChecked = playersChecked + 1
            local inInstance, instanceType = IsInInstance()
            
            -- Check if this unit is in a dungeon instance
            if unit == "player" then
                if not inInstance or instanceType ~= "party" then
                    allInInstance = false
                    break
                end
            else
                -- For other players, we can only check if they're online and in group
                -- This is a limitation of WoW API - we can't check other players' instance status
                if not UnitIsConnected(unit) then
                    allInInstance = false
                    break
                end
            end
        end
    end
    
    -- If player is in dungeon instance and we have tracker data, assume others made it too
    local inInstance, instanceType = IsInInstance()
    if inInstance and instanceType == "party" and playersChecked > 0 and next(teleportUsageList) then
        -- Clear data and hide tracker after a short delay
        C_Timer.After(3, function()
            if trackerFrame and trackerFrame:IsVisible() then
                teleportUsageList = {}
                trackerFrame:Hide()
                print("|cff00ff00[DTS]|r All players in dungeon - tracker cleared and hidden!")
            end
        end)
    end
end

-- Function to update tracker display
UpdateTrackerDisplay = function()
    -- Ensure tracker frame exists
    if not trackerFrame then
        CreateTrackerFrame()
    end
    
    if not trackerFrame or not trackerFrame.contentFrame then
        return
    end
    
    local contentFrame = trackerFrame.contentFrame
    
    -- Clear existing entries
    local children = {contentFrame:GetChildren()}
    for _, child in pairs(children) do
        -- Clean up any cast bar tickers to prevent memory leaks
        if child.castBarTicker then
            child.castBarTicker:Cancel()
            child.castBarTicker = nil
        end
        child:Hide()
        child:SetParent(nil)
    end
    
    -- Get all party/raid members
    local allMembers = {}
    local numGroupMembers = GetNumGroupMembers()
    
    if numGroupMembers > 0 then
        for i = 1, numGroupMembers do
            local unit = IsInRaid() and "raid"..i or "party"..i
            if i == numGroupMembers and not IsInRaid() then
                unit = "player" -- Include player in party check
            end
            
            if UnitExists(unit) then
                local playerName = UnitName(unit)
                if playerName then
                    allMembers[playerName] = {
                        unit = unit,
                        hasCast = teleportUsageList[playerName] ~= nil
                    }
                end
            end
        end
    else
        -- Solo play - just add the player
        local playerName = UnitName("player")
        allMembers[playerName] = {
            unit = "player",
            hasCast = teleportUsageList[playerName] ~= nil
        }
    end
    
    -- Sort entries: those who cast first (by time), then those who haven't cast (alphabetically)
    local sortedEntries = {}
    
    -- Add members who have cast (sorted by time)
    local castMembers = {}
    for playerName, data in pairs(teleportUsageList) do
        if allMembers[playerName] then
            table.insert(castMembers, {name = playerName, data = data, memberInfo = allMembers[playerName]})
        end
    end
    table.sort(castMembers, function(a, b) return a.data.timestamp > b.data.timestamp end)
    
    -- Add members who haven't cast (sorted alphabetically)
    local uncastMembers = {}
    for playerName, memberInfo in pairs(allMembers) do
        if not memberInfo.hasCast then
            table.insert(uncastMembers, {name = playerName, memberInfo = memberInfo})
        end
    end
    table.sort(uncastMembers, function(a, b) return a.name < b.name end)
    
    -- Combine the lists
    for _, entry in ipairs(castMembers) do
        table.insert(sortedEntries, entry)
    end
    for _, entry in ipairs(uncastMembers) do
        table.insert(sortedEntries, entry)
    end
    
    -- Create entries with new layout matching the image
    local rowHeight = 50 -- Increased for two-line layout
    
    for i, entry in ipairs(sortedEntries) do
        local yOffset = -(i - 1) * rowHeight
        
        -- Create a row frame for proper alignment
        local rowFrame = CreateFrame("Frame", nil, contentFrame)
        rowFrame:SetSize(260, rowHeight) -- Adjusted for more compact layout
        rowFrame:SetPoint("TOPLEFT", contentFrame, "TOPLEFT", 0, yOffset)
        
        -- Get player info for class color and role
        local playerClass, playerClassFile = nil, nil
        local classColor = {r = 1, g = 1, b = 1} -- Default white
        local playerRole = "NONE"
        
        local unit = entry.memberInfo.unit
        if UnitExists(unit) then
            playerClass, playerClassFile = UnitClass(unit)
            playerRole = UnitGroupRolesAssigned(unit) or "NONE"
        end
        
        -- Set class color if we found the class
        if playerClassFile and RAID_CLASS_COLORS[playerClassFile] then
            classColor = RAID_CLASS_COLORS[playerClassFile]
        end
        
        -- LEFT SIDE: Icon (spell icon or placeholder)
        local leftIcon
        if entry.data then
            -- Spell icon button (clickable for teleporting)
            leftIcon = CreateFrame("Button", nil, rowFrame, "InsecureActionButtonTemplate")
            leftIcon:SetSize(36, 36)
            leftIcon:SetPoint("LEFT", rowFrame, "LEFT", 5, 0)
            
            -- Set up spell casting attributes
            leftIcon:RegisterForClicks("AnyDown", "AnyUp")
            leftIcon:SetAttribute("type", "spell")
            leftIcon:SetAttribute("spell", entry.data.spellId)
            
            -- Set spell icon texture
            local spellTexture = C_Spell.GetSpellTexture(entry.data.spellId) or "Interface\\Icons\\Spell_Arcane_Teleportundercity"
            leftIcon:SetNormalTexture(spellTexture)
            leftIcon:SetPushedTexture(spellTexture)
            leftIcon:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
            
            -- Tooltip on hover
            leftIcon:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:SetText(entry.data.spellName, 1, 1, 1)
                GameTooltip:AddLine("Click to teleport", 0.7, 0.7, 1)
                GameTooltip:AddLine("Player: " .. entry.name, 0.5, 0.5, 0.5)
                GameTooltip:Show()
            end)
            
            leftIcon:SetScript("OnLeave", function(self)
                GameTooltip:Hide()
            end)
        else
            -- Placeholder icon for players who haven't cast
            leftIcon = rowFrame:CreateTexture(nil, "ARTWORK")
            leftIcon:SetSize(36, 36)
            leftIcon:SetPoint("LEFT", rowFrame, "LEFT", 5, 0)
            leftIcon:SetTexture("Interface\\Icons\\Spell_Arcane_Teleportundercity")
            leftIcon:SetDesaturated(true) -- Gray out the icon
            leftIcon:SetAlpha(0.5)
        end
        
        -- CENTER: Player name (top) and Status/Dungeon name (bottom)
        local playerText = rowFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        playerText:SetPoint("TOPLEFT", leftIcon, "TOPRIGHT", 10, -2)
        playerText:SetText(entry.name)
        playerText:SetTextColor(classColor.r, classColor.g, classColor.b)
        playerText:SetJustifyH("LEFT")
        
        -- Role icon next to player name
        local roleIcon = nil
        if playerRole ~= "NONE" then
            local roleIcons = {
                TANK = "Interface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES",
                HEALER = "Interface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES", 
                DAMAGER = "Interface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES"
            }
            
            local roleCoords = {
                TANK = {0, 19/64, 22/64, 41/64},
                HEALER = {20/64, 39/64, 1/64, 20/64},
                DAMAGER = {20/64, 39/64, 22/64, 41/64}
            }
            
            if roleIcons[playerRole] then
                roleIcon = rowFrame:CreateTexture(nil, "ARTWORK")
                roleIcon:SetSize(16, 16)
                roleIcon:SetPoint("LEFT", playerText, "RIGHT", 5, 0)
                roleIcon:SetTexture(roleIcons[playerRole])
                if roleCoords[playerRole] then
                    roleIcon:SetTexCoord(unpack(roleCoords[playerRole]))
                end
            end
        end
        
        local statusText = rowFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        statusText:SetPoint("TOPLEFT", playerText, "BOTTOMLEFT", 0, -2)
        
        -- Create cast bar (initially hidden)
        local castBar = CreateFrame("StatusBar", nil, rowFrame)
        castBar:SetSize(180, 12) -- Adjusted for compact width
        castBar:SetPoint("TOPLEFT", playerText, "BOTTOMLEFT", 0, -2)
        castBar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
        castBar:SetStatusBarColor(1, 0.7, 0, 0.8) -- Orange color for casting
        castBar:SetMinMaxValues(0, 1)
        castBar:SetValue(0)
        castBar:Hide()
        
        -- Cast bar background
        local castBarBg = castBar:CreateTexture(nil, "BACKGROUND")
        castBarBg:SetAllPoints(castBar)
        castBarBg:SetTexture("Interface\\TargetingFrame\\UI-StatusBar")
        castBarBg:SetColorTexture(0, 0, 0, 0.5)
        
        -- Cast bar text
        local castBarText = castBar:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        castBarText:SetPoint("CENTER", castBar, "CENTER")
        castBarText:SetTextColor(1, 1, 1)
        
        -- Store references for later use
        rowFrame.statusText = statusText
        rowFrame.castBar = castBar
        rowFrame.castBarText = castBarText
        rowFrame.playerName = entry.name
        
        -- Determine status message and color
        local statusMessage = "Ready to teleport"
        local statusColor = {r = 1, g = 1, b = 0.2} -- Yellow for ready
        local showCastBar = false
        local castProgress = 0
        local castSpellName = ""
        
        -- Check if player is currently casting
        local castingData = playerCastingStatus[entry.name]
        if castingData then
            local currentTime = GetTime()
            if currentTime < castingData.endTime then
                -- Player is actively casting
                showCastBar = true
                local totalCastTime = castingData.endTime - castingData.startTime
                local elapsed = currentTime - castingData.startTime
                castProgress = elapsed / totalCastTime
                castSpellName = castingData.spellName
            else
                -- Cast finished, remove from tracking
                playerCastingStatus[entry.name] = nil
            end
        end
        
        if entry.data then
            -- Player has cast a teleport - check if it's on cooldown
            if unit == "player" then
                -- For the current player, first check if they actually know the spell
                if not IsSpellKnown(entry.data.spellId) then
                    statusMessage = entry.data.spellName .. " - Not learned"
                    statusColor = {r = 0.6, g = 0.6, b = 0.6} -- Gray for not learned
                else
                    -- Check the actual spell cooldown
                    local cooldownInfo = C_Spell.GetSpellCooldown(entry.data.spellId)
                    if cooldownInfo and cooldownInfo.duration > 0 then
                        local remainingTime = cooldownInfo.startTime + cooldownInfo.duration - GetTime()
                        if remainingTime > 0 then
                            local minutes = math.floor(remainingTime / 60)
                            local seconds = math.floor(remainingTime % 60)
                            if minutes > 0 then
                                statusMessage = string.format("%s (%dm %ds)", entry.data.spellName, minutes, seconds)
                            else
                                statusMessage = string.format("%s (%ds)", entry.data.spellName, seconds)
                            end
                            statusColor = {r = 1, g = 0.5, b = 0} -- Orange for cooldown
                        else
                            -- Check if player can actually cast the spell
                            local usable, noMana = C_Spell.IsSpellUsable(entry.data.spellId)
                            if not usable then
                                if noMana then
                                    statusMessage = entry.data.spellName .. " - Not enough mana"
                                    statusColor = {r = 0.5, g = 0.5, b = 1} -- Blue for mana
                                else
                                    statusMessage = entry.data.spellName .. " - Cannot use here"
                                    statusColor = {r = 1, g = 0.7, b = 0} -- Orange for unusable
                                end
                            else
                                statusMessage = entry.data.spellName .. " - Ready"
                                statusColor = {r = 0.2, g = 1, b = 0.2} -- Green for ready
                            end
                        end
                    else
                        -- No cooldown, check if usable
                        local usable, noMana = C_Spell.IsSpellUsable(entry.data.spellId)
                        if not usable then
                            if noMana then
                                statusMessage = entry.data.spellName .. " - Not enough mana"
                                statusColor = {r = 0.5, g = 0.5, b = 1} -- Blue for mana
                            else
                                statusMessage = entry.data.spellName .. " - Cannot use here"
                                statusColor = {r = 1, g = 0.7, b = 0} -- Orange for unusable
                            end
                        else
                            statusMessage = entry.data.spellName .. " - Ready"
                            statusColor = {r = 0.2, g = 1, b = 0.2} -- Green for ready
                        end
                    end
                end
            else
                -- For other players, check cooldown information from addon messages
                local cooldownData = playerCooldowns[entry.name]
                if cooldownData then
                    local remainingTime = cooldownData.endTime - GetTime()
                    if remainingTime > 0 then
                        local minutes = math.floor(remainingTime / 60)
                        local seconds = math.floor(remainingTime % 60)
                        if minutes > 0 then
                            statusMessage = string.format("%s (%dm %ds)", entry.data.spellName, minutes, seconds)
                        else
                            statusMessage = string.format("%s (%ds)", entry.data.spellName, seconds)
                        end
                        statusColor = {r = 1, g = 0.5, b = 0} -- Orange for cooldown
                    else
                        statusMessage = entry.data.spellName .. " - Ready"
                        statusColor = {r = 0.2, g = 1, b = 0.2} -- Green for ready
                    end
                else
                    statusMessage = entry.data.spellName .. " - Ready"
                    statusColor = {r = 0.2, g = 1, b = 0.2} -- Green for ready
                end
            end
        else
            -- Player hasn't cast yet - check spell availability
            if unit == "player" then
                -- For the current player, check spell availability for the tracked spell
                local trackedSpellId = nil
                local trackedSpellName = nil
                
                if entry.data then
                    -- This player has cast, use their spell
                    trackedSpellId = entry.data.spellId
                    trackedSpellName = entry.data.spellName
                else
                    -- This player hasn't cast, use the spell from whoever cast first
                    for _, data in pairs(teleportUsageList) do
                        trackedSpellId = data.spellId
                        trackedSpellName = data.spellName
                        break -- Get the first one
                    end
                end
                
                if trackedSpellId then
                    -- Check if they know the specific spell being tracked
                    if not IsSpellKnown(trackedSpellId) then
                        statusMessage = trackedSpellName .. " - Not learned"
                        statusColor = {r = 0.6, g = 0.6, b = 0.6} -- Gray for not learned
                    else
                        -- Check the actual spell cooldown
                        local cooldownInfo = C_Spell.GetSpellCooldown(trackedSpellId)
                        if cooldownInfo and cooldownInfo.duration > 0 then
                            local remainingTime = cooldownInfo.startTime + cooldownInfo.duration - GetTime()
                            if remainingTime > 0 then
                                local minutes = math.floor(remainingTime / 60)
                                local seconds = math.floor(remainingTime % 60)
                                if minutes > 0 then
                                    statusMessage = string.format("%s (%dm %ds)", trackedSpellName, minutes, seconds)
                                else
                                    statusMessage = string.format("%s (%ds)", trackedSpellName, seconds)
                                end
                                statusColor = {r = 1, g = 0.5, b = 0} -- Orange for cooldown
                            else
                                -- Check if player can actually cast the spell
                                local usable, noMana = C_Spell.IsSpellUsable(trackedSpellId)
                                if not usable then
                                    if noMana then
                                        statusMessage = trackedSpellName .. " - Not enough mana"
                                        statusColor = {r = 0.5, g = 0.5, b = 1} -- Blue for mana
                                    else
                                        statusMessage = trackedSpellName .. " - Cannot use here"
                                        statusColor = {r = 1, g = 0.7, b = 0} -- Orange for unusable
                                    end
                                else
                                    statusMessage = trackedSpellName .. " - Ready"
                                    statusColor = {r = 0.2, g = 1, b = 0.2} -- Green for ready
                                end
                            end
                        else
                            -- No cooldown, check if usable
                            local usable, noMana = C_Spell.IsSpellUsable(trackedSpellId)
                            if not usable then
                                if noMana then
                                    statusMessage = trackedSpellName .. " - Not enough mana"
                                    statusColor = {r = 0.5, g = 0.5, b = 1} -- Blue for mana
                                else
                                    statusMessage = trackedSpellName .. " - Cannot use here"
                                    statusColor = {r = 1, g = 0.7, b = 0} -- Orange for unusable
                                end
                            else
                                statusMessage = trackedSpellName .. " - Ready"
                                statusColor = {r = 0.2, g = 1, b = 0.2} -- Green for ready
                            end
                        end
                    end
                else
                    -- No spell being tracked yet, check for general teleport availability
                    local hasAnyTeleport = false
                    local isOnCooldown = false
                    local statusFound = false
                    
                    for spellId, spellName in pairs(DUNGEON_TELEPORT_SPELLS) do
                        if IsSpellKnown(spellId) then
                            hasAnyTeleport = true
                            
                            -- Check if spell is on cooldown
                            local cooldownInfo = C_Spell.GetSpellCooldown(spellId)
                            if cooldownInfo and cooldownInfo.duration > 0 then
                                local remainingTime = cooldownInfo.startTime + cooldownInfo.duration - GetTime()
                                if remainingTime > 0 then
                                    local minutes = math.floor(remainingTime / 60)
                                    local seconds = math.floor(remainingTime % 60)
                                    if minutes > 0 then
                                        statusMessage = string.format("On cooldown (%dm %ds)", minutes, seconds)
                                    else
                                        statusMessage = string.format("On cooldown (%ds)", seconds)
                                    end
                                    statusColor = {r = 1, g = 0.5, b = 0} -- Orange for cooldown
                                    isOnCooldown = true
                                    statusFound = true
                                    break
                                end
                            end
                            
                            -- Check if player can cast (only if not on cooldown)
                            if not isOnCooldown then
                                local usable, noMana = C_Spell.IsSpellUsable(spellId)
                                if not usable then
                                    if noMana then
                                        statusMessage = "Not enough mana"
                                        statusColor = {r = 0.5, g = 0.5, b = 1} -- Blue for mana
                                    else
                                        statusMessage = "Cannot use here"
                                        statusColor = {r = 1, g = 0.7, b = 0} -- Orange for unusable
                                    end
                                    statusFound = true
                                    break
                                end
                            end
                        end
                    end
                    
                    if not hasAnyTeleport then
                        statusMessage = "No teleports learned"
                        statusColor = {r = 0.6, g = 0.6, b = 0.6} -- Gray for unavailable
                    end
                end
            else
                -- For other players, check spell availability and cooldown information
                if addonUsers[entry.name] then
                    local normalizedPlayerName = NormalizePlayerName(entry.name)
                    local playerSpells = playerKnownSpells[normalizedPlayerName] or {}
                    
                    -- Get the spell we're tracking (from the first person who cast)
                    local trackedSpellId = nil
                    local trackedSpellName = nil
                    
                    if entry.data then
                        -- This player has cast, use their spell
                        trackedSpellId = entry.data.spellId
                        trackedSpellName = entry.data.spellName
                    else
                        -- This player hasn't cast, use the spell from whoever cast first
                        for _, data in pairs(teleportUsageList) do
                            trackedSpellId = data.spellId
                            trackedSpellName = data.spellName
                            break -- Get the first one
                        end
                    end
                    
                    if trackedSpellId then
                        local hasSpecificSpell = playerSpells[trackedSpellId] == true
                        if not hasSpecificSpell then
                            statusMessage = trackedSpellName .. " - Not learned"
                            statusColor = {r = 0.6, g = 0.6, b = 0.6} -- Gray for not learned
                        else
                            -- They know the spell, check cooldown
                            local cooldownData = playerCooldowns[normalizedPlayerName]
                            if cooldownData then
                                local remainingTime = cooldownData.endTime - GetTime()
                                if remainingTime > 0 then
                                    local minutes = math.floor(remainingTime / 60)
                                    local seconds = math.floor(remainingTime % 60)
                                    if minutes > 0 then
                                        statusMessage = string.format("%s (%dm %ds)", trackedSpellName, minutes, seconds)
                                    else
                                        statusMessage = string.format("%s (%ds)", trackedSpellName, seconds)
                                    end
                                    statusColor = {r = 1, g = 0.5, b = 0} -- Orange for cooldown
                                else
                                    statusMessage = trackedSpellName .. " - Ready"
                                    statusColor = {r = 0.2, g = 1, b = 0.2} -- Green for ready
                                end
                            else
                                statusMessage = trackedSpellName .. " - Ready"
                                statusColor = {r = 0.2, g = 1, b = 0.2} -- Green for ready
                            end
                        end
                    else
                        statusMessage = "Unknown status"
                        statusColor = {r = 0.6, g = 0.6, b = 0.6} -- Gray for unknown
                    end
                else
                    statusMessage = "Unknown status"
                    statusColor = {r = 0.6, g = 0.6, b = 0.6} -- Gray for unknown
                end
            end
        end
        
        -- Update display based on casting status
        if showCastBar then
            -- Show cast bar, hide status text
            rowFrame.statusText:Hide()
            rowFrame.castBar:Show()
            rowFrame.castBar:SetValue(castProgress)
            rowFrame.castBarText:SetText("Casting " .. castSpellName)
            
            -- Set up smooth cast bar updates if this player is casting
            if not rowFrame.castBarTicker then
                rowFrame.castBarTicker = C_Timer.NewTicker(0.05, function() -- Update every 50ms for smooth animation
                    local castingData = playerCastingStatus[rowFrame.playerName]
                    if castingData then
                        local currentTime = GetTime()
                        if currentTime < castingData.endTime then
                            -- Player is still casting, update progress
                            local totalCastTime = castingData.endTime - castingData.startTime
                            local elapsed = currentTime - castingData.startTime
                            local progress = math.min(elapsed / totalCastTime, 1)
                            rowFrame.castBar:SetValue(progress)
                        else
                            -- Cast finished, stop ticker
                            if rowFrame.castBarTicker then
                                rowFrame.castBarTicker:Cancel()
                                rowFrame.castBarTicker = nil
                            end
                        end
                    else
                        -- No casting data, stop ticker
                        if rowFrame.castBarTicker then
                            rowFrame.castBarTicker:Cancel()
                            rowFrame.castBarTicker = nil
                        end
                    end
                end)
            end
        else
            -- Show status text, hide cast bar and stop any ticker
            if rowFrame.castBarTicker then
                rowFrame.castBarTicker:Cancel()
                rowFrame.castBarTicker = nil
            end
            rowFrame.castBar:Hide()
            rowFrame.statusText:Show()
            rowFrame.statusText:SetText(statusMessage)
            rowFrame.statusText:SetTextColor(statusColor.r, statusColor.g, statusColor.b)
        end
    end
    
    -- Only show tracker if there's actual teleport usage data
    if next(teleportUsageList) == nil then
        -- No teleport data, hide the tracker
        if trackerFrame then
            trackerFrame:Hide()
        end
        return
    end
    
    -- Adjust frame size based on content
    local totalHeight = math.max(70, #sortedEntries * rowHeight + 45) -- Account for title section
    trackerFrame:SetHeight(totalHeight)
    
    trackerFrame:Show()
    
    -- Check if we should auto-hide
    CheckAndAutoHide()
end

-- Function to add teleport usage to tracker
local function AddTeleportUsage(playerName, spellId, spellName)
    local normalizedName = NormalizePlayerName(playerName)
    
    teleportUsageList[normalizedName] = {
        spellId = spellId,
        spellName = spellName,
        timestamp = GetTime()
    }
    
    -- Mark the player as having the addon if they cast a teleport
    addonUsers[normalizedName] = true
    
    -- Update display (CreateTrackerFrame is called inside UpdateTrackerDisplay if needed)
    UpdateTrackerDisplay()
end

-- Function to send cooldown update to party
local function SendCooldownUpdate(specificSpellId)
    local playerName = UnitName("player")
    if not playerName then return end
    
    local remainingTime = 0
    local foundSpell = false
    
    if specificSpellId then
        -- Check cooldown for the specific spell that was cast
        if IsSpellKnown(specificSpellId) then
            local cooldownInfo = C_Spell.GetSpellCooldown(specificSpellId)
            if cooldownInfo and cooldownInfo.duration > 0 then
                remainingTime = cooldownInfo.startTime + cooldownInfo.duration - GetTime()
                if remainingTime < 0 then
                    remainingTime = 0
                end
                foundSpell = true
            end
        end
    else
        -- Only check cooldowns for spells that are currently being tracked
        if next(teleportUsageList) then
            for _, data in pairs(teleportUsageList) do
                local trackedSpellId = data.spellId
                if IsSpellKnown(trackedSpellId) then
                    local cooldownInfo = C_Spell.GetSpellCooldown(trackedSpellId)
                    if cooldownInfo and cooldownInfo.duration > 0 then
                        local currentRemaining = cooldownInfo.startTime + cooldownInfo.duration - GetTime()
                        if currentRemaining > remainingTime then
                            remainingTime = currentRemaining
                            foundSpell = true
                        end
                    end
                end
                break -- Only check the first tracked spell for periodic updates
            end
        end
        
        if remainingTime < 0 then
            remainingTime = 0
        end
    end
    
    -- Only send if we found a relevant spell or have a specific spell ID
    if foundSpell or specificSpellId then
        -- Send cooldown status to group (send remaining time)
        local cooldownMessage = string.format("COOLDOWN:%s:%.1f", playerName, remainingTime)
        
        -- Debug output
        -- print(string.format("|cffff8000[DTS DEBUG]|r Sending cooldown: %s has %.1f seconds remaining", playerName, remainingTime))
        
        if IsInRaid() then
            C_ChatInfo.SendAddonMessage(ADDON_PREFIX, cooldownMessage, "RAID")
        elseif IsInGroup() then
            C_ChatInfo.SendAddonMessage(ADDON_PREFIX, cooldownMessage, "PARTY")
        end
    end
end

-- Function to handle addon messages
local function OnAddonMessage(self, event, prefix, message, distribution, sender)
    if prefix == ADDON_PREFIX then
        -- Normalize sender name to handle realm suffixes
        local normalizedSender = NormalizePlayerName(sender)
        
        -- Mark this player as having the addon
        addonUsers[normalizedSender] = true
        
        -- Check if this is a heartbeat message
        if string.match(message, "^HEARTBEAT") then
            -- Parse heartbeat with spell information
            local playerName, spellListStr = string.match(message, "HEARTBEAT:(.+):(.+)")
            if playerName and spellListStr then
                local normalizedPlayerName = NormalizePlayerName(playerName)
                
                -- Mark them as having the addon
                addonUsers[normalizedPlayerName] = true
                
                -- Parse known spells
                local knownSpells = {}
                if spellListStr and spellListStr ~= "" then
                    for spellIdStr in string.gmatch(spellListStr, "([^,]+)") do
                        local spellId = tonumber(spellIdStr)
                        if spellId then
                            knownSpells[spellId] = true
                        end
                    end
                end
                playerKnownSpells[normalizedPlayerName] = knownSpells
            else
                -- Old format heartbeat, just mark as having addon
                addonUsers[normalizedSender] = true
            end
            
            -- Update tracker display if it's visible to reflect addon status change
            if trackerFrame and trackerFrame:IsVisible() then
                UpdateTrackerDisplay()
            end
            return
        end
        
        -- Check if this is a cooldown update message
        if string.match(message, "^COOLDOWN:") then
            local playerName, remainingTimeStr = string.match(message, "COOLDOWN:(.+):(.+)")
            if playerName and remainingTimeStr then
                local remainingTime = tonumber(remainingTimeStr)
                local normalizedPlayerName = NormalizePlayerName(playerName)
                
                -- Debug output
                -- print(string.format("|cffff8000[DTS DEBUG]|r Received cooldown: %s has %.1f seconds remaining", playerName, remainingTime or 0))
                
                if remainingTime and remainingTime > 0 then
                    -- Calculate end time based on current time plus remaining time
                    local endTime = GetTime() + remainingTime
                    playerCooldowns[normalizedPlayerName] = {
                        endTime = endTime,
                        lastUpdate = GetTime()
                    }
                else
                    -- No cooldown or expired
                    playerCooldowns[normalizedPlayerName] = nil
                end
                
                -- Update tracker display if visible
                if trackerFrame and trackerFrame:IsVisible() then
                    UpdateTrackerDisplay()
                end
            end
            return
        end
        
        -- Check if this is a casting status message
        if string.match(message, "^CASTING:") then
            local playerName, spellIdStr, spellName, startTimeStr, endTimeStr = string.match(message, "CASTING:(.+):(%d+):(.+):(.+):(.+)")
            if playerName and spellIdStr and spellName and startTimeStr and endTimeStr then
                local normalizedPlayerName = NormalizePlayerName(playerName)
                local spellId = tonumber(spellIdStr)
                local startTime = tonumber(startTimeStr)
                local endTime = tonumber(endTimeStr)
                
                if endTime > GetTime() then
                    playerCastingStatus[normalizedPlayerName] = {
                        spellId = spellId,
                        spellName = spellName,
                        startTime = startTime,
                        endTime = endTime
                    }
                    
                    -- Update tracker display if visible
                    if trackerFrame and trackerFrame:IsVisible() then
                        UpdateTrackerDisplay()
                    end
                end
            end
            return
        end
        
        -- Check if this is a cast completion message
        if string.match(message, "^CAST_COMPLETE:") then
            local playerName = string.match(message, "CAST_COMPLETE:(.+)")
            if playerName then
                local normalizedPlayerName = NormalizePlayerName(playerName)
                playerCastingStatus[normalizedPlayerName] = nil
                
                -- Update tracker display if visible
                if trackerFrame and trackerFrame:IsVisible() then
                    UpdateTrackerDisplay()
                end
            end
            return
        end
        
        -- Parse the message: "spellId:spellName:casterName"
        local spellId, spellName, casterName = string.match(message, "(%d+):(.+):(.+)")
        if spellId and spellName and casterName then
            spellId = tonumber(spellId)
            
            -- Normalize caster name
            local normalizedCaster = NormalizePlayerName(casterName)
            
            -- Only add to tracker if the message is NOT from us (to avoid duplicates)
            if normalizedSender ~= NormalizePlayerName(UnitName("player")) then
                AddTeleportUsage(normalizedCaster, spellId, spellName)
                -- Don't print message here, just add to tracker silently
            end
        end
    end
end

-- Function to handle combat log events
local function OnCombatLogEvent(self, event, ...)
    local timestamp, subevent, _, sourceGUID, sourceName, sourceFlags, sourceRaidFlags, 
          destGUID, destName, destFlags, destRaidFlags, spellId, spellName, spellSchool = CombatLogGetCurrentEventInfo()
    
    -- Check for spell cast start (when someone begins casting)
    if subevent == "SPELL_CAST_START" then
        if sourceGUID and sourceName and DUNGEON_TELEPORT_SPELLS[spellId] then
            -- Someone started casting a teleport spell
            local normalizedName = NormalizePlayerName(sourceName)
            local spellInfo = C_Spell.GetSpellInfo(spellId)
            local castTime = spellInfo and spellInfo.castTime or 3000 -- Default 3 seconds if not found
            castTime = castTime / 1000 -- Convert to seconds
            
            playerCastingStatus[normalizedName] = {
                spellId = spellId,
                spellName = DUNGEON_TELEPORT_SPELLS[spellId] or spellName,
                startTime = GetTime(),
                endTime = GetTime() + castTime
            }
            
            -- Send casting status to group
            local castMessage = string.format("CASTING:%s:%d:%s:%.1f:%.1f", normalizedName, spellId, DUNGEON_TELEPORT_SPELLS[spellId] or spellName, GetTime(), GetTime() + castTime)
            if IsInRaid() then
                C_ChatInfo.SendAddonMessage(ADDON_PREFIX, castMessage, "RAID")
            elseif IsInGroup() then
                C_ChatInfo.SendAddonMessage(ADDON_PREFIX, castMessage, "PARTY")
            end
            
            -- Update display if tracker is visible
            if trackerFrame and trackerFrame:IsVisible() then
                UpdateTrackerDisplay()
            end
        end
    end
    
    -- Check if this is a spell cast success event (completed cast)
    if subevent == "SPELL_CAST_SUCCESS" then
        -- Check if someone successfully cast a dungeon teleport spell
        if sourceGUID and sourceName and DUNGEON_TELEPORT_SPELLS[spellId] then
            -- Remove from casting status since cast completed
            local normalizedName = NormalizePlayerName(sourceName)
            playerCastingStatus[normalizedName] = nil
            
            -- Send cast completion message to group
            local castCompleteMessage = string.format("CAST_COMPLETE:%s", normalizedName)
            if IsInRaid() then
                C_ChatInfo.SendAddonMessage(ADDON_PREFIX, castCompleteMessage, "RAID")
            elseif IsInGroup() then
                C_ChatInfo.SendAddonMessage(ADDON_PREFIX, castCompleteMessage, "PARTY")
            end
            
            -- Only process if it's the player casting (ignore other players' combat log entries)
            if sourceGUID == UnitGUID("player") then
                -- Print the message to chat (use dictionary name for consistency)
                local dungeonName = DUNGEON_TELEPORT_SPELLS[spellId] or spellName
                local message = string.format("|cff00ff00[DTS]|r %s used: |cff00ffff%s|r", 
                                            sourceName or "Unknown", 
                                            dungeonName)
                print(message)
                
                -- Add to tracker (use dictionary name for consistency)
                local dungeonName = DUNGEON_TELEPORT_SPELLS[spellId] or spellName
                AddTeleportUsage(sourceName, spellId, dungeonName)
                
                -- Send message to party/raid (use dictionary name for consistency)
                local addonMessage = string.format("%d:%s:%s", spellId, dungeonName, sourceName)
                
                if IsInRaid() then
                    C_ChatInfo.SendAddonMessage(ADDON_PREFIX, addonMessage, "RAID")
                elseif IsInGroup() then
                    C_ChatInfo.SendAddonMessage(ADDON_PREFIX, addonMessage, "PARTY")
                end
            
                
                -- Send cooldown update after casting (pass the specific spell ID)
                C_Timer.After(1, function() 
                    SendCooldownUpdate(spellId) 
                end)
            end
        end
    end
    
    -- Check for interrupted or failed casts
    if subevent == "SPELL_CAST_FAILED" or subevent == "SPELL_INTERRUPT" then
        if sourceGUID and sourceName and DUNGEON_TELEPORT_SPELLS[spellId] then
            -- Remove from casting status since cast was interrupted
            local normalizedName = NormalizePlayerName(sourceName)
            playerCastingStatus[normalizedName] = nil
            
            -- Update display if tracker is visible
            if trackerFrame and trackerFrame:IsVisible() then
                UpdateTrackerDisplay()
            end
        end
    end
end

-- Function to send heartbeat to announce addon presence
local function SendAddonHeartbeat()
    -- Send available spells information along with heartbeat
    local knownSpells = {}
    for spellId, spellName in pairs(DUNGEON_TELEPORT_SPELLS) do
        if IsSpellKnown(spellId) then
            table.insert(knownSpells, spellId)
        end
    end
    
    local playerName = UnitName("player")
    if not playerName then return end
    
    -- Send heartbeat with known spells
    local spellList = table.concat(knownSpells, ",")
    local heartbeatMessage = string.format("HEARTBEAT:%s:%s", playerName, spellList)
    
    if IsInRaid() then
        C_ChatInfo.SendAddonMessage(ADDON_PREFIX, heartbeatMessage, "RAID")
    elseif IsInGroup() then
        C_ChatInfo.SendAddonMessage(ADDON_PREFIX, heartbeatMessage, "PARTY")
    end
end

-- Function to handle addon loaded event
local function OnAddonLoaded(self, event, loadedAddonName)
    if loadedAddonName == addonName then
        print("|cff00ff00Dungeon Tele Sync|r addon loaded! Will monitor group teleport casts.")
        
        -- Register addon communication
        C_ChatInfo.RegisterAddonMessagePrefix(ADDON_PREFIX)
        
        -- Mark ourselves as having the addon
        local playerName = UnitName("player")
        if playerName then
            local normalizedPlayerName = NormalizePlayerName(playerName)
            addonUsers[normalizedPlayerName] = true
            
            -- Initialize our own known spells
            local knownSpells = {}
            for spellId, spellName in pairs(DUNGEON_TELEPORT_SPELLS) do
                if IsSpellKnown(spellId) then
                    knownSpells[spellId] = true
                end
            end
            playerKnownSpells[normalizedPlayerName] = knownSpells
        end
        
        -- Unregister the addon loaded event since we only need it once
        frame:UnregisterEvent("ADDON_LOADED")
        frame:SetScript("OnEvent", nil)
        
        -- Register for combat log events and addon messages
        frame:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED")
        frame:RegisterEvent("CHAT_MSG_ADDON")
        frame:RegisterEvent("ZONE_CHANGED_NEW_AREA") -- For auto-hide functionality
        frame:RegisterEvent("GROUP_ROSTER_UPDATE") -- For detecting group changes
        frame:SetScript("OnEvent", function(self, event, ...)
            if event == "COMBAT_LOG_EVENT_UNFILTERED" then
                OnCombatLogEvent(self, event, ...)
            elseif event == "CHAT_MSG_ADDON" then
                OnAddonMessage(self, event, ...)
            elseif event == "ZONE_CHANGED_NEW_AREA" then
                CheckAndAutoHide()
            elseif event == "GROUP_ROSTER_UPDATE" then
                -- Send heartbeat when group changes
                C_Timer.After(1, SendAddonHeartbeat)
            end
        end)
        
        -- Send initial heartbeat after a short delay
        C_Timer.After(2, SendAddonHeartbeat)
        
        -- Send initial cooldown status
        C_Timer.After(3, SendCooldownUpdate)
        
        -- Set up periodic heartbeat every 30 seconds
        C_Timer.NewTicker(30, function()
            if IsInGroup() or IsInRaid() then
                SendAddonHeartbeat()
            end
        end)
        
        -- Set up periodic cooldown updates every 5 seconds (only when tracking)
        C_Timer.NewTicker(5, function()
            if (IsInGroup() or IsInRaid()) and next(teleportUsageList) then
                SendCooldownUpdate()
            end
        end)
        
        -- Set up periodic tracker display updates every second for real-time cooldown countdown
        C_Timer.NewTicker(1, function()
            if trackerFrame and trackerFrame:IsVisible() then
                UpdateTrackerDisplay()
            end
        end)
    end
end

-- Register events
frame:RegisterEvent("ADDON_LOADED")
frame:SetScript("OnEvent", OnAddonLoaded)

-- Slash command to test or reload
SLASH_DTELEPORT1 = "/dts"
SLASH_DTELEPORT2 = "/dungeontele"
SLASH_DTELEPORTCAST1 = "/dtscast"

SlashCmdList["DTELEPORT"] = function(msg)
    local cmd = string.lower(msg or "")
    
    if cmd == "test" then
        print("|cff00ff00[DTS]|r Test message: Player used: Teleport to Dungeon")
    elseif string.match(cmd, "^testspell") then
        -- Parse command: /dts testspell spellId spellName
        local spellIdStr, spellName = string.match(msg, "testspell%s+(%d+)%s+(.+)")
        if spellIdStr and spellName then
            local spellId = tonumber(spellIdStr)
            local playerName = UnitName("player")
            
            if spellId and playerName then
                print("|cff00ff00[DTS]|r Testing spell: " .. spellId .. " - " .. spellName)
                
                -- Add to teleport usage list
                AddTeleportUsage(playerName, spellId, spellName)
                
                -- Simulate casting status for testing cast bar
                local normalizedName = NormalizePlayerName(playerName)
                playerCastingStatus[normalizedName] = {
                    spellId = spellId,
                    spellName = spellName,
                    startTime = GetTime(),
                    endTime = GetTime() + 3 -- 3 second cast time for testing
                }
                
                -- Update display to show the cast bar
                if trackerFrame and trackerFrame:IsVisible() then
                    UpdateTrackerDisplay()
                end
                
                -- Clear casting status after the cast time
                C_Timer.After(3, function()
                    playerCastingStatus[normalizedName] = nil
                    if trackerFrame and trackerFrame:IsVisible() then
                        UpdateTrackerDisplay()
                    end
                end)
                
                print("|cff00ff00[DTS]|r Test spell added with simulated 3-second cast!")
            else
                print("|cff00ff00[DTS]|r Invalid spell ID!")
            end
        else
            print("|cff00ff00[DTS]|r Usage: /dts testspell <spellId> <spellName>")
            print("|cff00ff00[DTS]|r Example: /dts testspell 159899 Teleport: Shadowmoon Burial Grounds")
        end
    elseif cmd == "testtracker" then
        AddTeleportUsage("TestPlayer1", 159899, "Teleport: Shadowmoon Burial Grounds")
        AddTeleportUsage("TestPlayer2", 159896, "Teleport: Iron Docks")
        AddTeleportUsage("TestPlayer3", 159897, "Teleport: Auchindoun")
        print("|cff00ff00[DTS]|r Test tracker entries added!")
    elseif cmd == "tracker" or cmd == "show" then
        CreateTrackerFrame()
        UpdateTrackerDisplay()
        print("|cff00ff00[DTS]|r Tracker shown!")
    elseif cmd == "hide" then
        if trackerFrame then
            trackerFrame:Hide()
        end
    elseif cmd == "clear" then
        teleportUsageList = {}
        addonUsers = {}
        playerCooldowns = {}
        playerCastingStatus = {}
        playerKnownSpells = {}
        -- Re-add ourselves as having the addon
        local playerName = UnitName("player")
        if playerName then
            addonUsers[NormalizePlayerName(playerName)] = true
        end
        if trackerFrame then
            UpdateTrackerDisplay()
        end
        print("|cff00ff00[DTS]|r Tracker cleared!")
    elseif cmd == "reload" then
        ReloadUI()
    else
        print("|cff00ff00Dungeon Tele Sync Commands:|r")
        print("/dts test - Show a test message")
        print("/dts testspell <spellId> <spellName> - Test specific spell with cast bar")
        print("/dts testtracker - Add test entries to tracker")
        print("/dts tracker - Show teleport usage tracker")
        print("/dts hide - Hide the tracker")
        print("/dts clear - Clear tracker data")
        print("/dts reload - Reload the UI")
    end
end

-- Slash command specifically for casting spells (this should work!)
SlashCmdList["DTELEPORTCAST"] = function(msg)
    local spellName = msg
    if spellName and spellName ~= "" then
        print("|cff00ff00[DTS]|r Casting: " .. spellName)
        CastSpellByName(spellName)
    else
        print("|cff00ff00[DTS]|r No spell name provided to cast!")
    end
end
