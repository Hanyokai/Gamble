local ADDON_NAME, Gamble = ...
local CreateFrame = GambleUIStyle and GambleUIStyle.CreateFrame or CreateFrame
Gamble = Gamble or {}

local PREFIX = "GambleFW1"
local VERSION = 32
local ADDON_VERSION = "0.23.46"
local floor, max = math.floor, math.max
local DEFAULT_MINIMAP_RADIUS = 104 -- Abstand vom Mittelpunkt; kann auch mit /gamble minimap ZAHL gesetzt werden.
local DEFAULT_MINIMAP_ANGLE = 225 -- Winkel in Grad; optional mit /gamble minimap RADIUS WINKEL setzen.
local state = { roster = {}, selectedGUID = nil, selectedName = nil, selectedType = nil, selectedBoss = nil, bosses = {}, lootItems = {}, seriesPicks = {}, seriesStep = 1, seriesIncoming = {}, wagers = {}, active = nil, payments = {}, pendingTrade = nil, pendingJoin = nil, escrowRequests = {}, tradeContext = nil, defeatedBosses = {}, knownVersions = {} }
local BET_TYPES = {
    NEXT_PULL = { label = "Who dies first on the next pull?", search = "pull trash combat death" },
    NEXT_BOSS = { label = "Who dies first on the next boss?", search = "boss dungeon raid instance death" },
    BOSS_SERIES = { label = "Boss Series: Who predicts best?", search = "series all bosses dungeon raid jackpot" },
    ITEM_DROP = { label = "Item Drop: What will the next boss drop?", search = "item loot drop boss jackpot" },
    LAST_MAN_STANDING = { label = "Last Man Standing", search = "last man standing wipe last death boss" },
    BOSS_HP_WIPE = { label = "Boss HP Wipe", search = "boss hp wipe percent remaining health" },
    PULL_TIMER_DEATH = { label = "Pull Timer Death", search = "boss timer first death seconds" },
    TOTAL_DEATHS = { label = "Total Deaths", search = "boss total dead count deaths" },
    DOUBLE_OR_NOTHING = { label = "Double or Nothing", search = "double nothing dice roll multiplayer" },
    ROCK_PAPER_SCISSORS = { label = "Rock Paper Scissors", search = "schere stein papier rock paper scissors best of multiplayer" },
    DAMAGE_RACE = { label = "Damage Race", search = "damage dmg dps timer race" },
    BOSS_DAMAGE_SERIES = { label = "Boss Damage Series", search = "damage dps boss series dungeon raid top ranks" },
    RAID_NIGHT={label="Raid Night: Boss Damage Top 3",search="raid night all bosses damage pot fee"},
}
local BOSS_FALLBACKS = GambleData and GambleData.instances or {}
local function IsBossSeries(mode) return mode == "BOSS_SERIES" or mode == "BOSS_DAMAGE_SERIES" or mode=="RAID_NIGHT" end
local function PrePullChoiceEditable(a)
    return a and (a.mode=="NEXT_BOSS" or a.mode=="LAST_MAN_STANDING" or (a.mode=="BOSS_DAMAGE_SERIES" and a.rankSingleBoss)) and not a.locked and not a.result
end
local function ValidPrediction(a, guid)
    if a.raidNight and guid=="RAID_PENDING" then return true end
    if a.raidGame=="LOOT" then
        for i=1,#a.bosses do if GambleRaidNight:ValidPick(a,i,{guid=guid}) then return true end end
        return false
    end
    if a.mode=="BOSS_DAMAGE_SERIES" and guid=="RANK_PENDING" then return true end
    if GambleDamageBets:IsMode(a.mode) then return GambleDamageBets:Valid(a, guid) end
    return a.snapshot[guid]
end

GambleRules = {
    BOSS_DAMAGE_SERIES = "The host sets Top players (1–40) before opening the lobby. Predict that many damage places, capped by group size, with a different player at each place. Each exact place earns one point. Highest total score wins; ties split the pot. Boss changes require synchronization and readiness again. Only the running boss and pending evaluation lock predictions. Remaining bosses can be added between encounters. Unreturned refunds may fund the next round. Requires WoW Damage Meter; do not reset it.",
    DAMAGE_RACE = "Predict damage places 1–3 (two places for two players), with a different player at each place. Each exact place earns one point. Highest score wins the pot; ties split it in proportion to stakes. Tied damage uses shared competition ranks (1, 1, 3). Zero points or unreadable damage refunds all stakes. Choose 1–30 minutes. Combat at 00:00 extends measurement until group combat ends. Do not reset the meter. Start outside combat. Death alone does not eliminate a player.",
    NEXT_PULL = "Predict the first group member to die during the next pull. Bets close when combat starts. Correct predictions share the pot in proportion to their stakes. If nobody dies or nobody picked the victim, stakes are refunded.",
    NEXT_BOSS = "Choose a boss and predict the first group member to die in that encounter. Bets close when the encounter starts. Correct predictions share the pot in proportion to their stakes. No death or no correct prediction means a refund.",
    LAST_MAN_STANDING = "Choose a boss and predict the last eligible survivor at a wipe, or the last player to die if everyone dies. Only each player's first death counts. Correct predictions split the paid pot equally. A boss kill or no correct prediction refunds stakes. An unclear result requires host review.",
    BOSS_HP_WIPE = "Choose a boss and predict its remaining-health range at the wipe. Correct predictions split the paid pot equally. A boss kill refunds all stakes. Unreliable health data requires review; no correct prediction means a refund.",
    PULL_TIMER_DEATH = "Choose a boss and predict the time range of the first player death, measured from encounter start. Correct predictions split the paid pot equally. A kill without deaths produces NO DEATH. An unclear result requires review; no correct prediction means a refund.",
    TOTAL_DEATHS = "Choose a boss and predict the total player deaths during the encounter. Deaths after a battle resurrection count again. Correct predictions split the paid pot equally. Unclear data requires review; no correct prediction means a refund.",
    BOSS_SERIES = "Predict the first player death for each listed boss. Each correct prediction earns one point. The highest score wins; tied winners split the prize in proportion to their stakes. Silver-marked rare bosses are optional to fight: unplayed rares are skipped, do not block completion and cause no bank deduction. Played rares count normally. For each counted boss with no correct prediction, the bank retains 20% of that boss's share of the pot. The series ends when completed or finalized by the host.",
    ITEM_DROP = "Choose a boss and predict one of its listed drops. An item can only be assigned to one participant. A correct prediction wins the item jackpot. If nobody wins, the bank retains 20% of the current pot and the remainder rolls over to the next jackpot for this boss.",
    DOUBLE_OR_NOTHING = "All players pay the same stake and must be ready before the host starts. Everyone plays all configured rounds. Roll 1–100: 1–50 = OUT (0 points), 51–100 = SAFE (1 point). OUT does not eliminate you. After the final round, the player with the most points wins the pot. Tied leaders roll a tiebreaker: the highest roll wins; tied highest rolls roll again. No additional stake is charged.",
}
function Gamble:GetRules(mode,wager)
    local context=wager or state.active
    if mode=="RAID_NIGHT" or (context and context.raidNight and mode==context.mode) or (not context and state.raidNightEnabled and self:IsRaidNightInstance() and GambleRaidNight and GambleRaidNight:Supported(mode)) then
        local game=context and context.raidGame or (mode=="NEXT_BOSS" and "DEATH" or mode=="ITEM_DROP" and "LOOT" or "DAMAGE")
        local rule=game=="DEATH" and "Predict the first group member to die on each boss. Each correct prediction earns one point." or game=="LOOT" and "Choose one possible drop per boss. Each prediction matching verified boss drops earns one point. Unverifiable loot is refunded." or ("Predict the configured Top "..(context and context.rankTop or state.rankTop or 3).." damage places, capped by group size. Each correctly predicted rank earns one point.")
        return "Raid Night: stake per boss x selected boss count is paid once. "..rule.." Bank fee: 10% of played stakes. The other 90% is shared in proportion to total correct predictions across the night. If nobody is correct, the bank keeps the played pot. Unplayed bosses and unreadable results are refunded. Boss list and price are fixed when the lobby opens. The night settles after all bosses, or the host can Finish Raid Night outside combat."
    end
    return "|cffffd100Rules|r\n" .. (GambleRules[mode] or "Select a bet type to view its rules.") .. "\n\nParticipants must be in the same party or raid. Payments and trade acceptance are manual. Only confirmed payments count."
end

local function Print(msg)
    DEFAULT_CHAT_FRAME:AddMessage("|cffd8b65cGamble:|r " .. tostring(msg))
end

local function DebugLMS(message)
    if GambleDB and GambleDB.debug then DEFAULT_CHAT_FRAME:AddMessage("|cff8888ffLMS:|r " .. tostring(message)) end
end

local function DebugEncounter(message)
    if GambleDB and GambleDB.debug then DEFAULT_CHAT_FRAME:AddMessage("|cff66ccffEncounter:|r " .. tostring(message)) end
end

local function IsEncounterBetMode(mode)
    return GambleEncounterTracker and GambleEncounterTracker:IsMode(mode)
end

local function EncounterOption(mode, key)
    return GambleEncounterTracker and GambleEncounterTracker:GetOption(mode, key)
end

local function FullName(unit)
    local name, realm = UnitFullName(unit)
    if not name then return nil end
    if realm and realm ~= "" then return name .. "-" .. realm end
    return name
end

local function PlayerName()
    return FullName("player") or UnitName("player") or "?"
end

local function DisplayName(name)
    if not name then return "?" end
    if Ambiguate then
        local ok, short = pcall(Ambiguate, name, "short")
        if ok and short and short ~= "" then return short:match("^([^%- ]+)") or short end
    end
    return name:match("^([^%- ]+)") or name
end

local function Money(copper)
    copper = max(0, tonumber(copper) or 0)
    local gold = floor(copper / 10000)
    local silver = floor((copper % 10000) / 100)
    local coins = copper % 100
    local goldIcon = "|TInterface\\MoneyFrame\\UI-GoldIcon:12:12:1:0|t"
    local silverIcon = "|TInterface\\MoneyFrame\\UI-SilverIcon:12:12:1:0|t"
    local copperIcon = "|TInterface\\MoneyFrame\\UI-CopperIcon:12:12:1:0|t"
    return string.format("%d%s %02d%s %02d%s", gold, goldIcon, silver, silverIcon, coins, copperIcon)
end

local function BetLabel(mode)
    return BET_TYPES[mode] and BET_TYPES[mode].label or BET_TYPES.NEXT_PULL.label
end
local function WagerLabel(wager)
    if wager and wager.raidNight then return "Raid Night - "..(wager.raidGame=="DEATH" and "Who Dies First" or wager.raidGame=="LOOT" and "Item Drop" or ("Damage Top "..(wager.rankTop or 3)))..": "..#wager.bosses.." bosses" end
    if wager and wager.mode=="DAMAGE_RACE" then
        local seconds=tonumber(wager.damageDuration) or ((tonumber(tostring(wager.context or ""):match("Duration: (%d+)")) or 1)*60)
        return "Damage Race: "..string.format("%g",seconds/60).."min"
    end
    if wager and wager.mode=="NEXT_BOSS" then
        local boss=wager.bossName and wager.bossName~="" and wager.bossName or wager.encounterName
        if boss and boss~="" then return "Who dies first on "..boss.."?" end
    end
    if wager and wager.mode=="BOSS_DAMAGE_SERIES" then return wager.rankSingleBoss and wager.bossName and wager.bossName~="" and ("Boss Damage Top "..(wager.rankTop or 3)..": "..wager.bossName) or ("Boss Damage Series: Top "..(wager.rankTop or 3)) end
    if wager and wager.mode=="ITEM_DROP" and wager.bossName and wager.bossName~="" then
        return "Item Drop: What will "..wager.bossName.." drop?"
    end
    return BetLabel(wager and wager.mode)
end

local function FindWager(id)
    for _, wager in ipairs(state.wagers) do if wager.id == id then return wager end end
end

local function RemoveWager(wager)
    for i, existing in ipairs(state.wagers) do if existing == wager then table.remove(state.wagers, i); return end end
end

local function CharacterStorageKey()
    return tostring(PlayerName()):lower()
end

local function SessionBelongsToCurrentCharacter(saved)
    local me = CharacterStorageKey()
    for _, wager in ipairs(saved and saved.wagers or {}) do
        if wager.host and tostring(wager.host):lower() == me then return true end
        for _, bet in pairs(wager.bets or {}) do if bet.bettor and tostring(bet.bettor):lower() == me then return true end end
        for _, member in pairs(wager.snapshot or {}) do if member.name and tostring(member.name):lower() == me then return true end end
    end
    return false
end

local function SaveSession()
    if Gamble.PruneTestPayments then Gamble:PruneTestPayments() end
    if Gamble.RecordRating then Gamble:RecordRating() end
    GambleDB = GambleDB or {}
    GambleDB.version = VERSION
    GambleDB.sessionsByCharacter = GambleDB.sessionsByCharacter or {}
    GambleDB.sessionsByCharacter[CharacterStorageKey()] = {
        wagers = state.wagers,
        activeID = state.active and state.active.id or nil,
        selectedGUID = state.selectedGUID,
        selectedName = state.selectedName,
        selectedType = state.selectedType,
        selectedBoss = state.selectedBoss,
        bosses = state.bosses,
        lootItems = state.lootItems,
        seriesPicks = state.seriesPicks,
        seriesStep = state.seriesStep,
        payments = state.payments,
        defeatedBosses = state.defeatedBosses,
        defeatedInstance = state.defeatedInstance,
        bossResetTimes = state.bossResetTimes,
        bossResetSavedIDs = state.bossResetSavedIDs,
        rankTop = state.rankTop,
    }
end

local function RestoreSession()
    local saved = GambleDB and GambleDB.sessionsByCharacter and GambleDB.sessionsByCharacter[CharacterStorageKey()]
    if not saved and GambleDB and GambleDB.session and SessionBelongsToCurrentCharacter(GambleDB.session) then
        saved = GambleDB.session
        GambleDB.sessionsByCharacter = GambleDB.sessionsByCharacter or {}
        GambleDB.sessionsByCharacter[CharacterStorageKey()] = saved
        GambleDB.session = nil
    end
    if not saved then return end
    state.wagers = saved.wagers or {}
    state.selectedGUID = saved.selectedGUID
    state.selectedName = saved.selectedName
    state.selectedType = saved.selectedType
    state.selectedBoss = saved.selectedBoss
    state.bosses = saved.bosses or {}
    state.lootItems = saved.lootItems or {}
    state.seriesPicks = saved.seriesPicks or {}
    state.seriesStep = tonumber(saved.seriesStep) or 1
    state.payments = saved.payments or {}
    local legacyReasons = { ["Gewinn"] = "Winnings", ["Seriengewinn"] = "Series winnings", ["LMS-Gewinn"] = "LMS winnings", ["Rückzahlung"] = "Refund", ["Zu spät – Rückzahlung"] = "Too late – Refund", ["Boss-Tipps unvollständig – Rückzahlung"] = "Incomplete boss predictions – Refund", ["Item bereits vergeben – Rückzahlung"] = "Item already assigned – Refund" }
    for _, payment in ipairs(state.payments) do payment.reason = legacyReasons[payment.reason] or payment.reason end
    state.defeatedBosses = saved.defeatedBosses or {}
    state.defeatedInstance = saved.defeatedInstance
    state.bossResetTimes = saved.bossResetTimes or {}
    state.bossResetSavedIDs = saved.bossResetSavedIDs or {}
    state.rankTop=tonumber(saved.rankTop) or 3
    state.active = saved.activeID and FindWager(saved.activeID) or nil
    state.restoringSession = true
    for _, wager in ipairs(state.wagers) do
        if wager.pendingBossChoice or wager.pendingRaidBosses or wager.pendingSeriesBosses then wager.pendingBossChoice=nil;wager.pendingRaidBosses=nil;wager.pendingSeriesBosses=nil;wager.rankManualSyncNeeded=nil end
        if wager.testMode and GambleLocalTest then GambleLocalTest:Register(wager.id);GambleLocalTest:GuardBank() end
        wager.paymentStatus = wager.paymentStatus or {}
        if wager.host then wager.paymentStatus[wager.host] = "PAID" end
        for _, bet in pairs(wager.bets or {}) do if bet.bettor then wager.paymentStatus[bet.bettor] = "PAID" end end
    end
end

local function BossNameMatches(wanted, actual)
    if not wanted or wanted == "" then return true end
    if not actual then return false end
    if wanted:lower() == actual:lower() then return true end
    for _, bosses in pairs(BOSS_FALLBACKS) do
        for _, boss in ipairs(bosses) do
            if boss.name == wanted then
                for _, alias in ipairs(boss.aliases or {}) do
                    if alias:lower() == actual:lower() then return true end
                end
            end
        end
    end
    return false
end

local function SeriesBossIndex(a, encounterID, encounterName)
    for i, boss in ipairs(a.bosses or {}) do
        if (boss.encounterID and boss.encounterID == encounterID) or (not boss.encounterID and BossNameMatches(boss.name, encounterName)) then return i end
    end
end

local function BossContext()
    if state.selectedBoss and state.selectedBoss.automatic then return "","Automatic: next detected boss",nil end
    if state.selectedBoss then return state.selectedBoss.name, "Selected boss: " .. state.selectedBoss.name, state.selectedBoss.encounterID end
    local targetName
    if not InCombatLockdown() and UnitExists("target") and UnitCanAttack("player", "target") then targetName = UnitName("target") end
    local classification = targetName and UnitClassification("target")
    local bossAPI = false
    if targetName and UnitIsBossMob then local ok, value = pcall(UnitIsBossMob, "target"); bossAPI = ok and value or false end
    local isBossTarget = targetName and (bossAPI or classification == "worldboss" or UnitLevel("target") == -1)
    local instanceName, instanceType = GetInstanceInfo()
    local inInstance = instanceType == "party" or instanceType == "raid"
    if isBossTarget then return targetName, "Targeted boss: " .. targetName, nil end
    if inInstance and instanceName and instanceName ~= "" then return "", "Next boss in " .. instanceName, nil end
    return "", "Next detected boss encounter", nil end

local function SafeField(value)
    value = tostring(value or "")
    return value:gsub("[\t\r\n]", " ")
end

local function Split(message)
    local out = {}
    for part in (message .. "\t"):gmatch("(.-)\t") do out[#out + 1] = part end
    return out
end

local function CanonicalPlayerName(name)
    if not name then return "" end
    if Ambiguate then
        local ok, short = pcall(Ambiguate, name, "short")
        if ok and short and short ~= "" then return (short:match("^([^%- ]+)") or short):lower() end
    end
    return (name:match("^([^%- ]+)") or name):lower()
end

local function IsInOurGroup(sender)
    local short = CanonicalPlayerName(sender)
    for _, member in ipairs(state.roster) do
        if short == CanonicalPlayerName(member.name) then return true end
    end
    return short == CanonicalPlayerName(PlayerName())
end

local function SamePlayer(a, b)
    if not a or not b then return false end
    return CanonicalPlayerName(a) == CanonicalPlayerName(b)
end

local function Channel()
    if LE_PARTY_CATEGORY_INSTANCE then
        local ok, inInstanceGroup = pcall(IsInGroup, LE_PARTY_CATEGORY_INSTANCE)
        if ok and inInstanceGroup then return "INSTANCE_CHAT" end
    end
    if IsInRaid() then return "RAID" end
    if IsInGroup() then return "PARTY" end
    return nil
end

local function Send(...)
    if GambleLocalTest then
        for i=2,select('#',...) do if GambleLocalTest:IsWager(select(i,...)) then return true end end
    end
    local channel = Channel()
    if not channel then return end
    local fields = { ... }
    local urgent=fields[1]=="OPEN" or fields[1]=="CONFIG" or fields[1]=="LOBBY_REQUEST" or fields[1]=="VERSION" or fields[1]=="VERSION_REPLY" or fields[1]=="PAYMENT_STATUS" or fields[1]=="JOIN" or fields[1]=="SERIES_JOIN_BEGIN"
    urgent=urgent or fields[1]=="RANK_PICK_REQUEST" or fields[1]=="RANK_PICK_CONFIRMED" or fields[1]=="RANK_PICK_REJECTED" or fields[1]=="RANK_LIST_BEGIN" or fields[1]=="RANK_LIST_ROW" or fields[1]=="RANK_LIST_END" or fields[1]=="BET_READY" or fields[1]=="BET_READY_STATE"
    urgent=urgent or fields[1]=="RANK_RECONFIGURE" or fields[1]=="RANK_LIST_ACK" or fields[1]=="FORCE_DELETE"
    urgent=urgent or fields[1]=="RANK_SYNC_STATUS" or fields[1]=="RANK_LIST_REQUEST" or fields[1]=="RANK_LIST_SNAPSHOT"
    urgent=urgent or fields[1]=="REMATCH_PLAYER" or fields[1]=="REMATCH_PICK"
    urgent=urgent or fields[1]=="BOSS_SYNC" or fields[1]=="BOSS_SYNC_ACK" or fields[1]=="BOSS_SYNC_STATUS"
    urgent=urgent or fields[1]=="RAID_EXTEND" or fields[1]=="RAID_PICK_REQUEST" or fields[1]=="RAID_PICK_CONFIRMED" or fields[1]=="RAID_LOOT_LOCK" or fields[1]=="RAID_LOOT_ITEM" or fields[1]=="RAID_LOOT_DONE"
    if not urgent and type(fields[1])=="string" and (fields[1]:sub(1,5)=="RANK_" or (GambleDamageBets.queue and #GambleDamageBets.queue>0)) and not GambleDamageBets.dispatching then
        GambleDamageBets:Queue(function()
            GambleDamageBets.dispatching=true
            Send(unpack(fields))
            GambleDamageBets.dispatching=nil
        end)
        return true
    end
    for i = 1, #fields do fields[i] = SafeField(fields[i]) end
    local payload = table.concat(fields, "\t")
    local sender = C_ChatInfo and C_ChatInfo.SendAddonMessage
    if #payload>240 then
        state.fragmentSequence=(state.fragmentSequence or 0)+1
        local id=tostring(floor(GetTime()*1000)).."-"..state.fragmentSequence
        local count=math.ceil(#payload/160)
        if count>48 then return false,"Addon message too large" end
        for index=1,count do
            local fragment="GMB_FRAGMENT\t"..id.."\t"..index.."\t"..count.."\t"..payload:sub((index-1)*160+1,index*160)
            local ok,result=sender and pcall(sender,PREFIX,fragment,channel)
            if not ok and SendAddonMessage then ok,result=pcall(SendAddonMessage,PREFIX,fragment,channel) end
            if not ok then state.lastCommError=tostring(result);return false,result end
        end
        state.lastCommChannel=channel;state.lastCommError=nil;return true
    end
    local ok, result = sender and pcall(sender, PREFIX, payload, channel)
    if not ok and SendAddonMessage then ok, result = pcall(SendAddonMessage, PREFIX, payload, channel) end
    state.lastCommChannel = channel
    if ok then state.lastCommError = nil else state.lastCommError = tostring(result or "SendAddonMessage unavailable") end
    return ok, result
end

local function VersionParts(version)
    local parts = {}
    for number in tostring(version or "0"):gmatch("%d+") do parts[#parts + 1] = tonumber(number) or 0 end
    return parts
end

local function IsNewerVersion(candidate, current)
    local left, right = VersionParts(candidate), VersionParts(current)
    for index = 1, max(#left, #right) do
        local a, b = left[index] or 0, right[index] or 0
        if a ~= b then return a > b end
    end
    return false
end

local function BroadcastVersion()
    if not Channel() then return end
    state.lastVersionBroadcast = time()
    Send("VERSION", ADDON_VERSION)
end

local function FindRosterByGUID(guid)
    for _, member in ipairs(state.roster) do
        if member.guid == guid then return member end
    end
end

local function FindRosterByName(name)
    local wanted = CanonicalPlayerName(name)
    for _, member in ipairs(state.roster) do
        if CanonicalPlayerName(member.name) == wanted then return member end
    end
end

local function UnitOnline(unit)
    local ok, connected = pcall(UnitIsConnected, unit)
    if not ok then return false end
    if canaccessvalue and not canaccessvalue(connected) then return false end
    return connected and true or false
end

local function UnitLevelSafe(unit)
    local ok, level = pcall(UnitLevel, unit)
    if not ok or (canaccessvalue and not canaccessvalue(level)) then return nil end
    return tonumber(level)
end

local function UnitRoleSafe(unit)
    if not UnitGroupRolesAssigned then return "NONE" end
    local ok, role = pcall(UnitGroupRolesAssigned, unit)
    if not ok or (canaccessvalue and not canaccessvalue(role)) then return "NONE" end
    return role or "NONE"
end

local function BuildRoster()
    wipe(state.roster)
    local count = GetNumGroupMembers()
    if IsInRaid() then
        for i = 1, count do
            local unit = "raid" .. i
            local guid, name = UnitGUID(unit), FullName(unit)
            if guid and name then
                local _, class = UnitClass(unit)
                state.roster[#state.roster + 1] = { unit = unit, guid = guid, name = name, class = class or "PRIEST", level = UnitLevelSafe(unit), role = UnitRoleSafe(unit), online = UnitOnline(unit) }
            end
        end
    else
        local units = { "player", "party1", "party2", "party3", "party4" }
        for _, unit in ipairs(units) do
            if UnitExists(unit) then
                local guid, name = UnitGUID(unit), FullName(unit)
                if guid and name then
                    local _, class = UnitClass(unit)
                    state.roster[#state.roster + 1] = { unit = unit, guid = guid, name = name, class = class or "PRIEST", level = UnitLevelSafe(unit), role = UnitRoleSafe(unit), online = UnitOnline(unit) }
                end
            end
        end
    end
    if state.active and state.active.testMode then
        for _,fake in ipairs(state.active.testPlayers or {}) do state.roster[#state.roster+1]=fake end
    end
    local roleOrder={DAMAGER=1,NONE=1,TANK=2,HEALER=3}
    table.sort(state.roster, function(a,b)
        local left,right=roleOrder[a.role] or 1,roleOrder[b.role] or 1
        if left~=right then return left<right end
        return a.name<b.name
    end)
end

local function CurrentStake()
    local gold = tonumber(Gamble.goldBox:GetText()) or 0
    local silver = tonumber(Gamble.silverBox:GetText()) or 0
    local copper = tonumber(Gamble.copperBox:GetText()) or 0
    gold = max(0, floor(gold)); silver = max(0, floor(silver)); copper = max(0, floor(copper))
    return gold * 10000 + silver * 100 + copper
end

local function SetMoneyBoxes(amount)
    amount = max(0, floor(tonumber(amount) or 0))
    if not Gamble.goldBox or not Gamble.silverBox or not Gamble.copperBox then return end
    Gamble.goldBox:SetText(tostring(floor(amount / 10000)))
    Gamble.silverBox:SetText(tostring(floor((amount % 10000) / 100)))
    Gamble.copperBox:SetText(tostring(amount % 100))
end

local Resolve

local function HasNativeMeterSession()
    if not C_DamageMeter or not C_DamageMeter.IsDamageMeterAvailable then return false end
    local ok, available = pcall(C_DamageMeter.IsDamageMeterAvailable)
    return ok and available and true or false
end

local function CanRead(value)
    if canaccessvalue then return canaccessvalue(value) end
    if issecretvalue then return not issecretvalue(value) end
    return true
end

local function PlayerMoney()
    if not GetMoney then return 0 end
    local ok, amount = pcall(GetMoney)
    if not ok or not CanRead(amount) or type(amount) ~= "number" then return 0 end
    return max(0, floor(amount))
end

local function IsUnitHere(unit)
    local okConnected, connected = pcall(UnitIsConnected, unit)
    local okVisible, visible = pcall(UnitIsVisible, unit)
    return okConnected and CanRead(connected) and connected and okVisible and CanRead(visible) and visible
end

local function SafeGetItemInfo(itemID)
    local getter = GetItemInfo or (C_Item and C_Item.GetItemInfo)
    if not getter then return nil end
    local ok, name, link, quality, level, requiredLevel, itemType, subType, stackCount, equipLocation, icon = pcall(getter, itemID)
    if not ok then return nil end
    return name, link, quality, level, requiredLevel, itemType, subType, stackCount, equipLocation, icon
end

local function NormalizeInstanceName(name)
    if type(name) ~= "string" then return "" end
    name = name:lower()
    name = name:gsub("^the%s+", "")
    name = name:gsub("^stormwind%s+", "")
    return name:gsub("[^%w]", "")
end

local function ResolveInstanceDataName(currentName)
    local aliases = GambleData and GambleData.instanceAliases or {}
    local resolved = aliases[currentName] or currentName
    if resolved=="Stratholme" and GambleData.ResolveBossInstance then
        resolved=GambleData.ResolveBossInstance(resolved,nil,state.preselectedInstance)
    end
    if BOSS_FALLBACKS[resolved] then return resolved end
    local wanted = NormalizeInstanceName(resolved)
    for dataName in pairs(BOSS_FALLBACKS) do
        if NormalizeInstanceName(dataName) == wanted then return dataName end
    end
    return resolved
end

local function IsBossListEntry(instanceName,name)
    if type(name)~="string" or name=="" then return false end
    local dataName=ResolveInstanceDataName(instanceName or "")
    local normalized=NormalizeInstanceName(name)
    if normalized=="trashdrops" or normalized=="trashloot" or normalized=="recipes" or normalized=="recipespatterns" or normalized=="recipesandpatterns" or normalized=="patterns" then return false end
    local family=GambleData.InstanceFamily and GambleData.InstanceFamily(dataName) or dataName
    if normalized==NormalizeInstanceName(dataName) or normalized==NormalizeInstanceName(family) then return false end
    local portraits=GambleBossPortraitData and GambleBossPortraitData[dataName]
    return not (portraits and portraits[name] and portraits[name].source=="object")
end

local function BettingInstanceName()
    local name, kind, difficulty, _, _, _, _, instanceID = GetInstanceInfo()
    GambleDB = GambleDB or {}
    GambleDB.instancesByCharacter = GambleDB.instancesByCharacter or {}
    local key = CharacterStorageKey()
    if (kind == "party" or kind == "raid") and name and name ~= "" then
        GambleDB.instancesByCharacter[key] = { name = name, kind = kind, difficulty = difficulty, instanceID = instanceID }
        return name, kind
    end
    local saved = GambleDB.instancesByCharacter[key]
    if saved then return saved.name, saved.kind end
    return nil, nil
end

local function BettingCreationInstanceName()
    if state.preselectedInstance then return state.preselectedInstance end
    local _,kind=GetInstanceInfo()
    if kind=="party" or kind=="raid" then return BettingInstanceName() end
    local dead=UnitIsDeadOrGhost and UnitIsDeadOrGhost("player")
    if not CanRead(dead) or dead then return BettingInstanceName() end
    for _,name in ipairs(GambleData.GetZoneInstances()) do
        if BOSS_FALLBACKS[name] then return name end
    end
    return BettingInstanceName()
end

local function IsConfiguredEndBoss(a, encounterID, encounterName)
    local instanceName = a and a.instanceName
    if not instanceName or instanceName == "" then instanceName = BettingInstanceName() end
    instanceName = ResolveInstanceDataName(instanceName or "")
    local configured = GambleEndBosses and GambleEndBosses[instanceName]
    if not configured then
        -- Custom instances use the last mandatory boss in their prepared list.
        local last
        for _,boss in ipairs(BOSS_FALLBACKS[instanceName] or {}) do
            if not GambleData.IsRareBoss(boss) then last=boss end
        end
        return last and BossNameMatches(last.name,encounterName) or false
    end
    for _, bossName in ipairs(configured) do
        if BossNameMatches(bossName, encounterName) then return true end
        for _, boss in ipairs(a and a.bosses or {}) do
            if boss.encounterID and encounterID and boss.encounterID == encounterID and BossNameMatches(bossName, boss.name) then return true end
        end
    end
    return false
end

local function BossDefeatKey(instanceName, bossName, encounterID)
    if GambleData.ResolveBossInstance then instanceName=GambleData.ResolveBossInstance(instanceName,bossName,state.preselectedInstance) end
    local dataName=ResolveInstanceDataName(instanceName or "")
    for _,boss in ipairs(BOSS_FALLBACKS[dataName] or {}) do
        if bossName and BossNameMatches(boss.name,bossName) then bossName=boss.name; break end
    end
    local instanceKey = NormalizeInstanceName(dataName)
    local bossKey = encounterID and ("id" .. tostring(encounterID)) or NormalizeInstanceName(bossName or "")
    return instanceKey .. ":" .. bossKey
end

local function MarkBossDefeated(instanceName, bossName, encounterID)
    if (not bossName or bossName == "") and not encounterID then return end
    state.defeatedBosses[BossDefeatKey(instanceName, bossName, encounterID)] = true
    if bossName and bossName ~= "" then state.defeatedBosses[BossDefeatKey(instanceName, bossName, nil)] = true end
end

local function IsBossDefeated(instanceName, bossName, encounterID)
    if state.defeatedBosses[BossDefeatKey(instanceName, bossName, encounterID)] or state.defeatedBosses[BossDefeatKey(instanceName, bossName, nil)] then return true end
    -- Preserve named progress recorded before Stratholme was split, until reset.
    local dataName=GambleData.ResolveBossInstance and GambleData.ResolveBossInstance(instanceName,bossName,state.preselectedInstance) or instanceName
    if GambleData.InstanceFamily and GambleData.InstanceFamily(dataName)=="Stratholme" and not (state.bossResetTimes or {})[dataName] then
        return state.defeatedBosses["stratholme:"..NormalizeInstanceName(bossName or "")] or false
    end
    return false
end

local function ReadSavedBossDefeats(dataName)
    if not GetNumSavedInstances or not GetSavedInstanceInfo or not GetSavedInstanceEncounterInfo then return end
    local okCount, count = pcall(GetNumSavedInstances)
    if not okCount or type(count) ~= "number" then return end
    for instanceIndex = 1, count do
        local okInfo, savedName, savedID, _, _, locked, _, _, _, _, _, numEncounters = pcall(GetSavedInstanceInfo, instanceIndex)
        local sameInstance=savedName and (ResolveInstanceDataName(savedName)==dataName or (GambleData.InstanceFamily and GambleData.InstanceFamily(savedName)==GambleData.InstanceFamily(dataName)))
        if okInfo and sameInstance and (locked or (tonumber(numEncounters) or 0) > 0)
            and (not (state.bossResetTimes or {})[dataName] or (locked and not ((state.bossResetSavedIDs or {})[dataName] or {})[tostring(savedID)])) then
            for encounterIndex = 1, tonumber(numEncounters) or 0 do
                local okEncounter, bossName, _, killed = pcall(GetSavedInstanceEncounterInfo, instanceIndex, encounterIndex)
                if okEncounter and bossName and CanRead(killed) and killed then
                    local scope=GambleData.ResolveBossInstance and GambleData.ResolveBossInstance(savedName,bossName,dataName) or dataName
                    if scope==dataName then MarkBossDefeated(dataName,bossName,nil) end
                end
            end
        end
    end
end

local function LoadCurrentInstanceBosses()
    wipe(state.bosses)
    wipe(state.lootItems)
    state.selectedBoss = nil
    state.selectedGUID, state.selectedName = nil, nil
    local currentName = BettingCreationInstanceName()
    if not currentName or currentName == "" then return end
    local dataName = ResolveInstanceDataName(currentName)
    if not state.lastBossSyncRequest or GetTime() - state.lastBossSyncRequest > 3 then
        state.lastBossSyncRequest = GetTime()
        Send("BOSS_PROGRESS_GET", dataName, (state.bossResetTimes or {})[dataName] or 0)
    end
    ReadSavedBossDefeats(dataName)
    state.allBossesDefeated = false
    local function RemoveDefeatedBosses()
        local hadBosses, alive = #state.bosses > 0, {}
        for _, boss in ipairs(state.bosses) do if not boss.defeated then alive[#alive + 1] = boss end end
        state.allBossesDefeated = hadBosses and #alive == 0
        -- Loot browsing always shows the complete wing, including old kills.
        -- Series and live predictions still use only encounters that remain.
        if state.active or state.selectedType~="ITEM_DROP" then state.bosses = alive end
    end
    local function AddBoss(name, encounterID, aliases, fallback, loot)
        if not name or name == "" then return end
        if not IsBossListEntry(dataName,name) then return end
        local metadata
        for _,entry in ipairs(BOSS_FALLBACKS[dataName] or {}) do if entry.name==name or BossNameMatches(entry.name,name) then metadata=entry; break end end
        if not metadata and GambleData.authoritativeInstances and GambleData.authoritativeInstances[dataName] then return end
        if metadata then name=metadata.name; aliases=metadata.aliases or aliases end
        for _, existing in ipairs(state.bosses) do
            if existing.name == name then
                existing.encounterID = existing.encounterID or encounterID
                existing.aliases = existing.aliases or aliases
                if metadata then existing.npcID=metadata.npcID; existing.rare=metadata.rare end
                existing.loot = (#(existing.loot or {}) > 0 and existing.loot) or loot
                existing.fallback = existing.fallback or fallback
                existing.defeated = existing.defeated or IsBossDefeated(dataName, name, encounterID)
                return
            end
        end
        state.bosses[#state.bosses + 1] = { name = name, encounterID = encounterID, aliases = aliases, fallback = fallback, loot = loot, npcID=metadata and metadata.npcID, rare=metadata and metadata.rare, defeated = IsBossDefeated(dataName, name, encounterID) }
    end
    if not EJ_GetInstanceByIndex or not EJ_GetEncounterInfoByIndex then
        for _, boss in ipairs(BOSS_FALLBACKS[dataName] or {}) do AddBoss(boss.name, nil, boss.aliases, true, boss.loot) end
        RemoveDefeatedBosses()
        return
    end
    local oldTier = EJ_GetCurrentTier and EJ_GetCurrentTier()
    local journalID
    local tiers = EJ_GetNumTiers and EJ_GetNumTiers() or 1
    for tier = 1, tiers do
        if EJ_SelectTier then pcall(EJ_SelectTier, tier) end
        for _, isRaid in ipairs({ false, true }) do
            for index = 1, 200 do
                local id, name = EJ_GetInstanceByIndex(index, isRaid)
                if not id then break end
                if name == currentName or (GambleData.InstanceFamily and GambleData.InstanceFamily(name)==GambleData.InstanceFamily(dataName)) then journalID = id; break end
            end
            if journalID then break end
        end
        if journalID then break end
    end
    if oldTier and EJ_SelectTier then pcall(EJ_SelectTier, oldTier) end
    if journalID then
        if EJ_SelectInstance then pcall(EJ_SelectInstance, journalID) end
        for index = 1, 100 do
            local name, _, _, _, _, _, encounterID = EJ_GetEncounterInfoByIndex(index, journalID)
            if not name then break end
            AddBoss(name, encounterID, nil, false)
        end
    end
    for _, boss in ipairs(BOSS_FALLBACKS[dataName] or {}) do AddBoss(boss.name, nil, boss.aliases, true, boss.loot) end
    RemoveDefeatedBosses()
end

local function MarkCurrentBossDefeated(encounterID, encounterName)
    local instanceName = BettingInstanceName()
    if GambleData.ResolveBossInstance then instanceName=GambleData.ResolveBossInstance(instanceName,encounterName,state.preselectedInstance) end
    local alreadyKnown = IsBossDefeated(instanceName, encounterName, encounterID)
    MarkBossDefeated(instanceName, encounterName, encounterID)
    if instanceName and not alreadyKnown then
        local dataName=ResolveInstanceDataName(instanceName)
        Send("BOSS_PROGRESS", dataName, encounterName or "", encounterID or "", (state.bossResetTimes or {})[dataName] or 0)
    end
    for index = #state.bosses, 1, -1 do
        local boss = state.bosses[index]
        if (encounterID and boss.encounterID == encounterID) or BossNameMatches(boss.name, encounterName) then
            if not state.active and state.selectedType=="ITEM_DROP" then boss.defeated=true
            else
            if state.selectedBoss == boss then
                state.selectedBoss = nil; state.selectedGUID, state.selectedName = nil, nil; wipe(state.lootItems)
                if Gamble.bossDropdown then UIDropDownMenu_SetText(Gamble.bossDropdown, "Boss: auto-detect") end
            end
            table.remove(state.bosses, index)
            end
        end
    end
    state.allBossesDefeated = #state.bosses == 0
    if not state.active and state.selectedType=="ITEM_DROP" then
        state.allBossesDefeated=true
        for _,boss in ipairs(state.bosses) do if not boss.defeated then state.allBossesDefeated=false;break end end
    end
end

local function RefreshInstanceDefeatScope()
    local instanceName, instanceType = BettingInstanceName()
    local inside = instanceType == "party" or instanceType == "raid"
    local family=GambleData.InstanceFamily and GambleData.InstanceFamily(instanceName) or instanceName
    local key = inside and NormalizeInstanceName(family or "") or nil
    if key ~= state.defeatedInstance then
        wipe(state.defeatedBosses)
        state.defeatedInstance = key
    end
end

local function LoadBossLoot(boss)
    wipe(state.lootItems)
    if not boss then return end
    local instance=state.active and state.active.instanceName or BettingCreationInstanceName()
    local journal=GambleJournalLoot and GambleJournalLoot:Get(ResolveInstanceDataName(instance or ""),boss)
    if not journal and boss.encounterID and EJ_GetLootInfoByIndex then
      if EJ_SelectEncounter then pcall(EJ_SelectEncounter, boss.encounterID) end
      for index = 1, 300 do
        local ok, v1, v2, v3, v4, v5, v6, v7, v8, v9, v10, v11, v12 = pcall(EJ_GetLootInfoByIndex, index, boss.encounterID)
        if not ok or not v1 then break end
        local values = { v1, v2, v3, v4, v5, v6, v7, v8, v9, v10, v11, v12 }
        local itemID = type(v1) == "number" and v1 or nil
        local itemName = type(v3) == "string" and v3 or nil
        local itemLink = type(v7) == "string" and v7:find("|Hitem:", 1, true) and v7 or nil
        local icon = type(v4) == "number" and v4 or nil
        for valueIndex = 1, 12 do
            local value = values[valueIndex]
            if type(value) == "number" then
                if not itemID and value > 100 then itemID = value end
            elseif type(value) == "string" then
                if value:find("|Hitem:", 1, true) then itemLink = value
                elseif not itemName and value ~= "" then itemName = value end
            end
        end
        if itemID then
            local cachedName, cachedLink = SafeGetItemInfo(itemID)
            itemName = itemName or cachedName or ("Item " .. itemID)
            itemLink = itemLink or cachedLink or itemName
            state.lootItems[#state.lootItems + 1] = { id = itemID, name = itemName, link = itemLink, icon = icon, evidence="wow-journal" }
        end
      end
    end
    if #state.lootItems == 0 then
        local items=journal and journal.items or boss.loot or {}
        for _, fallbackItem in ipairs(items) do
            if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, fallbackItem.id) end
            local cachedName, cachedLink, _, _, _, _, _, _, _, cachedIcon = SafeGetItemInfo(fallbackItem.id)
            state.lootItems[#state.lootItems + 1] = {
                id = fallbackItem.id,
                name = cachedName or fallbackItem.name,
                link = cachedLink or ("|cff0070dd|Hitem:" .. fallbackItem.id .. "|h[" .. fallbackItem.name .. "]|h|r"),
                icon = cachedIcon,
                evidence = fallbackItem.evidence or "legacy-unverified",
                sourceNPC = fallbackItem.sourceNPC,
                lootSamples = fallbackItem.lootSamples,
            }
        end
    end
    table.sort(state.lootItems, function(a, b) return a.name < b.name end)
    if GambleBossLootFilter then
        local instance=state.active and state.active.instanceName or BettingCreationInstanceName()
        state.lootItems=GambleBossLootFilter:Filter(state.lootItems,ResolveInstanceDataName(instance or ""),boss)
    end
end

local FindBetKey
function Gamble:PrepareRaidLoot(a)
    if not a or a.raidGame~="LOOT" then return end
    a.raidLootItems=a.raidLootItems or {}
    local previous,items=state.active,state.lootItems
    state.active=a
    for i,boss in ipairs(a.bosses) do if not a.raidLootItems[i] then
        local source=boss
        for _,stored in ipairs(BOSS_FALLBACKS[ResolveInstanceDataName(a.instanceName or "")] or {}) do if BossNameMatches(stored.name,boss.name) then source=stored;break end end
        state.lootItems={};LoadBossLoot(source);a.raidLootItems[i]=state.lootItems
    end end
    state.active=previous;state.lootItems=items
end
function Gamble:ApplyRaidPick(a,name,index,pick)
    if self:IsBossConfigurationLocked(a) then return false end
    if not a or not a.raidNight or a.result or not a.bosses[index] or a.seriesResults[index] or a.currentSeriesBoss==index or a.raidPendingLootIndex==index then return false end
    if a.raidGame=="LOOT" then self:PrepareRaidLoot(a) end
    local _,bet=FindBetKey(a,name)
    if not bet or not GambleRaidNight:ValidPick(a,index,pick) then return false end
    bet.picks=bet.picks or {};bet.picks[index]={guid=pick.guid,name=pick.name}
    Send("RAID_PICK_CONFIRMED",a.id,bet.bettor,index,pick.guid,pick.name)
    SaveSession();self:Refresh();return true
end
function Gamble:RecordRaidLoot(a,index,items,unscored,fromHost)
    if not a or a.result or a.seriesResults[index] then return end
    a.seriesResults[index]={items=items or {},name=unscored and "Not scored" or "Loot recorded"}
    if unscored then a.raidUnscoredBosses=a.raidUnscoredBosses or {};a.raidUnscoredBosses[index]=true end
    a.currentSeriesBoss=nil;a.raidPendingLootIndex=nil
    if not fromHost then
        for guid in pairs(items or {}) do Send("RAID_LOOT_ITEM",a.id,index,guid) end
        Send("RAID_LOOT_DONE",a.id,index,unscored and 1 or 0)
        local complete=true;for i=1,#a.bosses do if not a.seriesResults[i] then complete=false;break end end
        if complete then self:FinishRankDamage(a) end
    end
    SaveSession();self:Refresh()
end
function Gamble:HandleRaidLootEvent(a,event,...)
    if not a or a.raidGame~="LOOT" or a.result then return end
    if event~="ENCOUNTER_START" and event~="ENCOUNTER_END" and event~="UNIT_DIED" and event~="LOOT_OPENED" and event~="CHAT_MSG_LOOT" then return end
    if event=="UNIT_DIED" or event=="CHAT_MSG_LOOT" or (event=="LOOT_OPENED" and not a.raidPendingLootIndex) then return true end
    if not SamePlayer(a.host,PlayerName()) or a.setupPending or a.awaitingStart~=false then return true end
    local id,name=...
    if event=="ENCOUNTER_START" then
        local index=SeriesBossIndex(a,id,name)
        if index and not a.seriesResults[index] then
            a.currentSeriesBoss=index;a.locked=true;a.raidBossSources=a.raidBossSources or {};a.raidBossSources[index]={}
            for _,unit in ipairs({"boss1","boss2","boss3","boss4","boss5","target"}) do
                if UnitExists(unit) and CanRead(UnitName(unit)) and BossNameMatches(a.bosses[index].name,UnitName(unit)) then
                    local guid=UnitGUID(unit);if guid and CanRead(guid) then a.raidBossSources[index][guid]=true end
                end
            end
            Send("RAID_LOOT_LOCK",a.id,index)
        end
    elseif event=="ENCOUNTER_END" then
        local _,_,_,_,success=...
        local index=SeriesBossIndex(a,id,name)
        if index and a.currentSeriesBoss==index then
            a.currentSeriesBoss=nil
            if success==1 then
                a.raidPendingLootIndex=index
                C_Timer.After(60,function() if not a.result and not a.seriesResults[index] then Gamble:RecordRaidLoot(a,index,{},true,false) end end)
            end
        end
    elseif event=="LOOT_OPENED" and a.raidPendingLootIndex then
        local index=a.raidPendingLootIndex;local boss=a.bosses[index];local items,verified={},false
        self:PrepareRaidLoot(a)
        for slot=1,(GetNumLootItems and GetNumLootItems() or 0) do
            local sources=GetLootSourceInfo and {pcall(GetLootSourceInfo,slot)} or {}
            local matches=false
            if sources[1] then for i=2,#sources,2 do
                local guid=sources[i]
                if CanRead(guid) and type(guid)=="string" then
                    local npc=tonumber(guid:match("^[^-]+%-%d+%-%d+%-%d+%-%d+%-(%d+)"))
                    if ((a.raidBossSources or {})[index] or {})[guid] or (boss.npcID and npc==boss.npcID) then matches=true end
                end
            end end
            if matches then
                verified=true
                local ok,link=pcall(GetLootSlotLink,slot)
                local itemID=ok and CanRead(link) and type(link)=="string" and tonumber(link:match("item:(%d+)"))
                if itemID then items["ITEM:"..itemID]=true end
            end
        end
        if verified then self:RecordRaidLoot(a,index,items,false,false) end
    end
    SaveSession();self:Refresh();return true
end
local function FreezeBossEligibleUnits()
    local a = state.active
    if not a or (a.mode ~= "NEXT_BOSS" and not IsBossSeries(a.mode) and a.mode ~= "LAST_MAN_STANDING" and not IsEncounterBetMode(a.mode)) then return end
    BuildRoster()
    local eligible = {}
    for _, member in ipairs(state.roster) do
        if a.snapshot[member.guid] and IsUnitHere(member.unit) then
            eligible[#eligible + 1] = { unit = member.unit, guid = member.guid, name = member.name }
        end
    end
    a.units = eligible
end

local function SnapshotDeadState()
    local a = state.active
    if not a then return end
    a.seenDead = a.seenDead or {}
    for _, member in ipairs(a.units or {}) do
        local ok, dead = pcall(UnitIsDeadOrGhost, member.unit)
        if ok and CanRead(dead) and dead then a.seenDead[member.unit] = true end
    end
end

local function FindGroupDeath(eventGUID)
    local a = state.active
    if not a or not a.locked or a.result then return end

    -- Outside restricted encounters the GUID is readable and remains the most exact route.
    if eventGUID and CanRead(eventGUID) then
        local member = a.snapshot[eventGUID]
        if member then return eventGUID, member.name end
    end

    -- In Forever encounters UNIT_DIED commonly carries a secret GUID. Never compare,
    -- concatenate or use that value as a key; inspect only our fixed friendly unit tokens.
    a.seenDead = a.seenDead or {}
    for _, member in ipairs(a.units or {}) do
        local ok, dead = pcall(UnitIsDeadOrGhost, member.unit)
        if ok and CanRead(dead) and dead and not a.seenDead[member.unit] then
            a.seenDead[member.unit] = true
            return member.guid, member.name
        end
    end
end


local function ResolveGroupDeath(eventGUID)
    local guid, name = FindGroupDeath(eventGUID)
    if guid then Resolve(guid, name, false) end
end

local OrderedBets

FindBetKey=function(a, bettor)
    for key, bet in pairs(a and a.bets or {}) do
        if SamePlayer(bet.bettor or key, bettor) then return key, bet end
    end
end

local function PreferredPlayerName(player)
    local member = FindRosterByName(player)
    return member and member.name or player
end

local function RemoveDuplicateBets(a, bettor, keepKey)
    for key, bet in pairs(a and a.bets or {}) do
        if key ~= keepKey and SamePlayer(bet.bettor or key, bettor) then a.bets[key] = nil end
    end
end

local function AddBet(bettor, targetGUID, targetName, stake)
    local a = state.active
    if not a or a.locked or a.result or a.cancelVote then return false end
    stake = floor(tonumber(stake) or 0)
    if stake < a.minimum or stake<0 or (stake==0 and not (a.mode=="DAMAGE_RACE" and a.minimum==0)) then return false end
    if a.mode == "LAST_MAN_STANDING" and stake ~= a.minimum then return false end
    local oldKey, previous = FindBetKey(a, bettor)
    if previous and stake < previous.stake then return false end
    local betKey = oldKey or PreferredPlayerName(bettor)
    RemoveDuplicateBets(a, bettor, betKey)
    if a.mode == "ITEM_DROP" then
        local itemID = tonumber(tostring(targetGUID):match("ITEM:(%d+)") or targetGUID)
        if not itemID then return false end
        for _, bet in pairs(a.bets) do if bet.targetItemID == itemID and not SamePlayer(bet.bettor, bettor) then return false end end
        a.bets[betKey] = { bettor = PreferredPlayerName(bettor), targetGUID = "ITEM:" .. itemID, targetItemID = itemID, targetName = targetName, stake = stake }
        return true
    end
    if IsEncounterBetMode(a.mode) then
        local option = EncounterOption(a.mode, targetGUID)
        if not option then return false end
        a.bets[betKey] = { bettor = PreferredPlayerName(bettor), targetGUID = "OPT:" .. option.key, targetName = option.label, stake = stake }
        return true
    end
    if not ValidPrediction(a, targetGUID) then return false end
    a.bets[betKey] = { bettor = PreferredPlayerName(bettor), targetGUID = targetGUID, targetName = targetName, stake = stake }
    return true
end

local function AddSeriesBet(bettor, picks, stake)
    local a = state.active
    if not a or not IsBossSeries(a.mode) or a.result or a.cancelVote then return false end
    stake = floor(tonumber(stake) or 0)
    if stake < a.minimum or stake <= 0 or not picks then return false end
    local resolvedPicks = {}
    for i = 1, #a.bosses do
        local pick = picks[i]
        if a.raidNight and not pick then pick={guid="RAID_PENDING",name="No prediction"} end
        if a.mode=="BOSS_DAMAGE_SERIES" and not pick then pick={guid="RANK_PENDING",name="No prediction"} end
        if not pick then return false end
        local guid, member = pick.guid, a.snapshot[pick.guid]
        if a.raidNight and (guid=="RAID_PENDING" or (a.raidGame=="LOOT" and GambleRaidNight:ValidPick(a,i,pick))) then member={name=pick.name} end
        if a.mode == "BOSS_DAMAGE_SERIES" and (guid=="RANK_PENDING" or GambleDamageBets:Valid(a, guid)) then member = {name=guid=="RANK_PENDING" and "No prediction" or "Top "..GambleDamageBets:Places(a)} end
        if not member and pick.name then
            for snapshotGUID, snapshotMember in pairs(a.snapshot) do
                if SamePlayer(snapshotMember.name, pick.name) then guid, member = snapshotGUID, snapshotMember; break end
            end
        end
        if not member then return false end
        resolvedPicks[i] = { guid = guid, name = member.name or pick.name }
    end
    local oldKey, previous = FindBetKey(a, bettor)
    if previous and stake < previous.stake then return false end
    if previous and a.locked then
        for i = 1, #a.bosses do
            if (a.seriesResults[i] or a.currentSeriesBoss == i) and previous.picks[i].guid ~= resolvedPicks[i].guid then return false end
        end
    end
    local storedPicks = {}
    for i = 1, #a.bosses do storedPicks[i] = resolvedPicks[i] end
    local betKey = oldKey or PreferredPlayerName(bettor)
    RemoveDuplicateBets(a, bettor, betKey)
    a.bets[betKey] = { bettor = PreferredPlayerName(bettor), picks = storedPicks, stake = stake }
    return true
end

local function OwnBet(a)
    if not a then return nil end
    for _, bet in pairs(a.bets or {}) do if SamePlayer(bet.bettor, PlayerName()) then return bet end end
end

local function SeriesPicksComplete(picks, bosses)
    if not picks or not bosses or #bosses == 0 then return false end
    for i = 1, #bosses do if not picks[i] then return false end end
    return true
end

local function SetPaymentStatus(a, player, status)
    if not a or not player then return end
    a.paymentStatus = a.paymentStatus or {}
    local preferred = (FindRosterByName(player) and FindRosterByName(player).name) or player
    for existing in pairs(a.paymentStatus) do
        if SamePlayer(existing, player) and existing ~= preferred then a.paymentStatus[existing] = nil end
    end
    a.paymentStatus[preferred] = status
    if status ~= "PAID" then
        for existing in pairs(a.readyStatus or {}) do if SamePlayer(existing, player) then a.readyStatus[existing] = nil end end
    end
end

local function ClearPaymentStatus(a, player)
    if not a or not a.paymentStatus then return end
    for existing in pairs(a.readyStatus or {}) do if SamePlayer(existing, player) then a.readyStatus[existing] = nil end end
    for existing in pairs(a.paymentStatus) do if SamePlayer(existing, player) then a.paymentStatus[existing] = nil end end
end

local function PendingPaymentNames(a)
    local pending, seen = {}, {}
    for player, status in pairs(a and a.paymentStatus or {}) do
        local key = CanonicalPlayerName(player)
        if status == "PENDING" and not seen[key] then pending[#pending + 1] = player; seen[key] = true end
    end
    table.sort(pending)
    return pending
end

local function AllPaymentsReceived(a)
    return #PendingPaymentNames(a) == 0
end

local function SeriesComplete(a)
    for i = 1, #a.bosses do if not GambleData.IsRareBoss(a.bosses[i]) and not a.seriesResults[i] then return false end end
    return #a.bosses > 0
end

local function FinalizeSeries()
    local a = state.active
    if a and a.raidNight then Gamble:FinishRankDamage(a);return end
    if a and a.mode == "BOSS_DAMAGE_SERIES" then
        GambleDamageBets:PromptFinish(Gamble,a)
        return
    end
    if not a or a.mode ~= "BOSS_SERIES" or a.result then return end
    local bets, total, scores = OrderedBets(), 0, {}
    for _, bet in ipairs(bets) do total = total + bet.stake; scores[bet.bettor] = 0 end
    local missedBosses, countedBosses = 0, 0
    for i = 1, #a.bosses do
        local result, anyCorrect = a.seriesResults[i], false
        if GambleData.SeriesBossCounts(a.bosses[i], result) then
        countedBosses = countedBosses + 1
        if result and result.guid then
            for _, bet in ipairs(bets) do
                if bet.picks[i] and bet.picks[i].guid == result.guid then scores[bet.bettor] = scores[bet.bettor] + 1; anyCorrect = true end
            end
        end
        if not anyCorrect then missedBosses = missedBosses + 1 end
        end
    end
    local bankCut = countedBosses > 0 and floor((total / countedBosses) * 0.20 * missedBosses) or 0
    local payoutPool = max(0, total - bankCut)
    local best = 0
    for _, score in pairs(scores) do if score > best then best = score end end
    local winners, winningStake = {}, 0
    for _, bet in ipairs(bets) do if scores[bet.bettor] == best then winners[#winners + 1] = bet; winningStake = winningStake + bet.stake end end
    local payouts, assigned = {}, 0
    for i, bet in ipairs(winners) do
        local amount = i == #winners and (payoutPool - assigned) or floor(payoutPool * bet.stake / max(1, winningStake))
        payouts[bet.bettor] = amount; assigned = assigned + amount
    end
    a.seriesScores, a.seriesPayouts, a.bankCut = scores, payouts, bankCut
    a.result = { series = true, name = "Boss series complete" }; a.locked = true
    wipe(state.payments)
    if SamePlayer(a.host, PlayerName()) then
        for _, bet in ipairs(winners) do
            if not SamePlayer(bet.bettor, a.host) and payouts[bet.bettor] > 0 then state.payments[#state.payments + 1] = { name = bet.bettor, amount = payouts[bet.bettor], reason = "Series winnings", wagerID = a.id } end
        end
        Send("SERIES_RESULT", a.id, bankCut, best)
        for bettor, amount in pairs(payouts) do Send("SERIES_PAYOUT", a.id, bettor, amount, scores[bettor]) end
    end
    Print("Boss series complete. Bank share: " .. Money(bankCut) .. ".")
    Gamble:Refresh()
end

OrderedBets = function()
    local bets = {}
    if state.active then
        for _, bet in pairs(state.active.bets) do bets[#bets + 1] = bet end
    end
    table.sort(bets, function(a, b) return a.bettor < b.bettor end)
    return bets
end

local function ComputeResult(deadGUID, wager)
    local a = wager or state.active
    local winners, losers, total, winningStake = {}, {}, 0, 0
    local bets = {}
    for _,bet in pairs(a and a.bets or {}) do bets[#bets+1]=bet end
    table.sort(bets,function(left,right) return left.bettor<right.bettor end)
    if a and a.result and a.result.rankedDamage then
        for _,bet in ipairs(bets) do
            total=total+bet.stake
            if (a.rankPayouts or {})[bet.bettor] then winners[#winners+1]=bet; winningStake=winningStake+bet.stake
            else losers[#losers+1]=bet end
        end
        return winners,losers,a.rankPayouts or {},total,winningStake
    end
    for _, bet in ipairs(bets) do
        total = total + bet.stake
        if bet.targetGUID == deadGUID or (a.mode == "DAMAGE_RACE" and a.damageWinners and a.damageWinners[bet.targetGUID]) then
            winners[#winners + 1] = bet
            winningStake = winningStake + bet.stake
        else
            losers[#losers + 1] = bet
        end
    end
    local payouts = {}
    if winningStake > 0 then
        local assigned = 0
        for i, bet in ipairs(winners) do
            local amount
            if i == #winners then amount = total - assigned
            else amount = floor(total * bet.stake / winningStake); assigned = assigned + amount end
            payouts[bet.bettor] = amount
        end
    end
    return winners, losers, payouts, total, winningStake
end

local function BuildPayments(deadGUID, isVoid)
    wipe(state.payments)
    local a = state.active
    if a.testMode or (GambleLocalTest and GambleLocalTest:IsWager(a.id)) then return end
    local me = PlayerName()
    if a.mode=="DAMAGE_RACE" and a.minimum==0 then return end
    if not SamePlayer(me, a.host) then return end
    if isVoid then
        for _, bet in ipairs(OrderedBets()) do
            if not SamePlayer(bet.bettor, a.host) then state.payments[#state.payments + 1] = { name = bet.bettor, amount = bet.stake, reason = "Refund", wagerID = a.id } end
        end
        return
    end
    local winners, _, payouts, _, winningStake = ComputeResult(deadGUID)
    if winningStake == 0 then
        for _, bet in ipairs(OrderedBets()) do
            if not SamePlayer(bet.bettor, a.host) then state.payments[#state.payments + 1] = { name = bet.bettor, amount = bet.stake, reason = "Refund", wagerID = a.id } end
        end
        return
    end
    for _, winner in ipairs(winners) do
        if not SamePlayer(winner.bettor, a.host) and payouts[winner.bettor] and payouts[winner.bettor] > 0 then
            state.payments[#state.payments + 1] = { name = winner.bettor, amount = payouts[winner.bettor], reason = "Winnings", wagerID = a.id }
        end
    end
end

local function BuildEqualOptionPayments(winningKey, refundAll)
    local a = state.active
    if not a then return end
    for index = #state.payments, 1, -1 do
        if state.payments[index].wagerID == a.id then table.remove(state.payments, index) end
    end
    local isHost = SamePlayer(PlayerName(), a.host)
    local bets, winners, total = OrderedBets(), {}, 0
    for _, bet in ipairs(bets) do
        total = total + (tonumber(bet.stake) or 0)
        if winningKey and bet.targetGUID == "OPT:" .. winningKey then winners[#winners + 1] = bet end
    end
    a.encounterPayouts = {}
    if refundAll or #winners == 0 then
        a.result.noWinningBet = not refundAll and #winners == 0 or nil
        for _, bet in ipairs(bets) do
            a.encounterPayouts[bet.bettor] = bet.stake
            if isHost and not SamePlayer(bet.bettor, a.host) then state.payments[#state.payments + 1] = { name = bet.bettor, amount = bet.stake, reason = "Refund", wagerID = a.id } end
        end
        return
    end
    table.sort(winners, function(left, right) return CanonicalPlayerName(left.bettor) < CanonicalPlayerName(right.bettor) end)
    local base, remainder = floor(total / #winners), total % #winners
    for index, bet in ipairs(winners) do
        local amount = base + (index <= remainder and 1 or 0)
        a.encounterPayouts[bet.bettor] = amount
        if isHost and not SamePlayer(bet.bettor, a.host) and amount > 0 then state.payments[#state.payments + 1] = { name = bet.bettor, amount = amount, reason = "Winnings", wagerID = a.id } end
    end
end

local function FinalizeEncounterBet(a, winningKey, outcome, value, winnerName, elapsed, fromHost, ambiguous, refundAll)
    if not a or a.result then return end
    local selected = state.active; state.active = a
    a.locked = true
    a.result = {
        encounterBet = true,
        guid = winningKey and ("OPT:" .. winningKey) or nil,
        optionKey = winningKey,
        outcome = outcome,
        value = tonumber(value),
        winnerName = winnerName ~= "" and winnerName or nil,
        elapsed = tonumber(elapsed),
        ambiguous = ambiguous and true or false,
        void = (ambiguous or refundAll) and true or false,
        name = ambiguous and "AMBIGUOUS – host review required" or outcome,
    }
    if not ambiguous then BuildEqualOptionPayments(winningKey, refundAll) end
    if not fromHost and SamePlayer(a.host, PlayerName()) then
        Send("EBET_RESULT", a.id, winningKey or "", outcome or "", value or "", winnerName or "", elapsed or "", ambiguous and 1 or 0, refundAll and 1 or 0)
    end
    if ambiguous then Print("AMBIGUOUS – result could not be reliably determined. No automatic payout.")
    elseif refundAll then Print((outcome or "Bet void") .. " – all stakes will be refunded.")
    elseif a.result.noWinningBet then Print("NO WINNING BET – all stakes will be refunded.")
    else Print("Bet finished: " .. tostring(outcome or winningKey) .. ".") end
    if ambiguous and SamePlayer(a.host, PlayerName()) then state.selectedGUID, state.selectedName = nil, nil end
    state.active = selected == a and a or selected
    Gamble:Refresh()
end

local function LMSWinnerMap(a)
    local map = {}
    for _, guid in ipairs(a and a.lmsWinnerGUIDs or {}) do map[guid] = true end
    return map
end

local function FinalizeLMS(winnerGUIDs, ambiguous, fromHost)
    local a = state.active
    if not a or a.mode ~= "LAST_MAN_STANDING" or a.result then return end
    if ambiguous then
        a.lmsAmbiguous = true
        a.lmsState = "AMBIGUOUS"
        a.locked = true
        Print("Last Man Standing is ambiguous. The host must review the result.")
        DebugLMS("RESULT AMBIGUOUS")
        if not fromHost and SamePlayer(a.host, PlayerName()) then Send("LMS_AMBIGUOUS", a.id) end
        Gamble:Refresh()
        return
    end
    a.lmsAmbiguous = nil
    a.lmsWinnerGUIDs = winnerGUIDs or {}
    local winnerMap, winnerNames = LMSWinnerMap(a), {}
    for _, guid in ipairs(a.lmsWinnerGUIDs) do winnerNames[#winnerNames + 1] = a.snapshot[guid] and a.snapshot[guid].name or guid end
    local bets, total, winningBets = OrderedBets(), 0, {}
    for _, bet in ipairs(bets) do
        total = total + bet.stake
        if winnerMap[bet.targetGUID] then winningBets[#winningBets + 1] = bet end
    end
    a.lmsPayouts = {}
    wipe(state.payments)
    if #winningBets == 0 then
        a.result = { lms = true, noWinningBet = true, name = "NO WINNING BET", void = true }
        BuildPayments(nil, true)
    else
        local base, remainder = floor(total / #winningBets), total % #winningBets
        table.sort(winningBets, function(left, right) return tostring(left.bettor) < tostring(right.bettor) end)
        for index, bet in ipairs(winningBets) do
            local amount = base + (index <= remainder and 1 or 0)
            a.lmsPayouts[bet.bettor] = amount
            if SamePlayer(a.host, PlayerName()) and not SamePlayer(bet.bettor, a.host) and amount > 0 then
                state.payments[#state.payments + 1] = { name = bet.bettor, amount = amount, reason = "LMS winnings", wagerID = a.id }
            end
        end
        local firstGUID = a.lmsWinnerGUIDs[1]
        a.result = { lms = true, guid = firstGUID, name = #winnerNames > 1 and ("TIE: " .. table.concat(winnerNames, ", ")) or (winnerNames[1] or "Last Man Standing") }
    end
    a.lmsState = #state.payments > 0 and "PAYOUT_PENDING" or "RESULT"
    a.locked = true
    if not fromHost and SamePlayer(a.host, PlayerName()) then
        Send("LMS_RESULT", a.id, table.concat(a.lmsWinnerGUIDs, ","), a.result.noWinningBet and 1 or 0)
    end
    Print(a.result.noWinningBet and "NO WINNING BET – all stakes will be refunded." or ("LAST MAN STANDING: " .. a.result.name))
    DebugLMS("RESULT " .. tostring(a.result.name))
    Gamble:Refresh()
end

local function RecordLMSDeath(eventGUID, eventTimestamp)
    local a = state.active
    if not a or a.mode ~= "LAST_MAN_STANDING" or not a.locked or a.result then return end
    local guid, name = FindGroupDeath(eventGUID)
    if not guid then return end
    a.lmsFirstDeaths = a.lmsFirstDeaths or {}
    if a.lmsFirstDeaths[guid] then return end
    local stamp = tonumber(eventTimestamp) or (GetTime and GetTime() or time())
    a.lmsFirstDeaths[guid] = { guid = guid, name = name, stamp = stamp, order = #(a.lmsDeathOrder or {}) + 1 }
    a.lmsDeathOrder = a.lmsDeathOrder or {}
    a.lmsDeathOrder[#a.lmsDeathOrder + 1] = a.lmsFirstDeaths[guid]
    DebugLMS("FIRST_DEATH " .. DisplayName(name))
    if SamePlayer(a.host, PlayerName()) then Send("LMS_DEATH", a.id, guid, name, stamp, #a.lmsDeathOrder) end
    Gamble:Refresh()
end

local function ResolveLMSWipe(fromHost)
    local a = state.active
    if not a or a.mode ~= "LAST_MAN_STANDING" or a.result then return end
    local survivors = {}
    for guid in pairs(a.lmsEligible or a.snapshot or {}) do if not (a.lmsFirstDeaths and a.lmsFirstDeaths[guid]) then survivors[#survivors + 1] = guid end end
    if #survivors == 1 then
        BuildRoster()
        local member = FindRosterByGUID(survivors[1])
        if not member or member.online == false then FinalizeLMS(nil, true, fromHost) else FinalizeLMS({ survivors[1] }, false, fromHost) end
        return
    end
    if #survivors > 1 or #(a.lmsDeathOrder or {}) == 0 then FinalizeLMS(nil, true, fromHost); return end
    local lastStamp = a.lmsDeathOrder[#a.lmsDeathOrder].stamp
    local winners = {}
    for _, death in ipairs(a.lmsDeathOrder) do if math.abs((death.stamp or 0) - (lastStamp or 0)) < 0.001 then winners[#winners + 1] = death.guid end end
    FinalizeLMS(winners, false, fromHost)
end

local function ItemJackpotKey(a)
    return tostring(a.bossEncounterID or a.bossName or "unknown")
end

local function FinalizeItemDrop(winningItemID, fromHost)
    local a = state.active
    if not a or a.mode ~= "ITEM_DROP" or a.result then return end
    local total = 0
    for _, bet in ipairs(OrderedBets()) do total = total + bet.stake end
    GambleDB.itemJackpots = GambleDB.itemJackpots or {}
    local key = ItemJackpotKey(a)
    local carried = floor(tonumber(GambleDB.itemJackpots[key]) or 0)
    a.locked = true; a.bankCut = 0; a.carriedJackpot = carried
    if winningItemID then
        local winningGUID = "ITEM:" .. winningItemID
        local _, _, payouts, _, winningStake = ComputeResult(winningGUID)
        local payoutPool = total + carried
        if winningStake > 0 then
            local assigned = 0; local winners = {}
            for _, bet in ipairs(OrderedBets()) do if bet.targetItemID == winningItemID then winners[#winners + 1] = bet end end
            for i, bet in ipairs(winners) do
                local amount = i == #winners and (payoutPool - assigned) or floor(payoutPool * bet.stake / winningStake)
                payouts[bet.bettor] = amount; assigned = assigned + amount
            end
            GambleDB.itemJackpots[key] = 0
            a.itemPayouts = payouts
            a.result = { guid = winningGUID, item = true, itemID = winningItemID, name = a.droppedNames and a.droppedNames[winningItemID] or ("Item " .. winningItemID) }
            wipe(state.payments)
            if SamePlayer(a.host, PlayerName()) then
                for _, bet in ipairs(winners) do if not SamePlayer(bet.bettor, a.host) then state.payments[#state.payments + 1] = { name = bet.bettor, amount = payouts[bet.bettor], reason = "Item-Jackpot", wagerID = a.id } end end
            end
        end
    end
    if not a.result then
        a.bankCut = floor(total * .20)
        local rollover = total - a.bankCut + carried
        GambleDB.itemJackpots[key] = rollover
        a.itemRollover = rollover
        a.result = { item = true, itemMiss = true, name = "None of the predicted items dropped" }
        wipe(state.payments)
    end
    if not fromHost and SamePlayer(a.host, PlayerName()) then
        Send("ITEM_RESULT", a.id, winningItemID or 0, a.bankCut or 0, GambleDB.itemJackpots[key] or 0)
    end
    Print(a.result.itemMiss and ("No match. " .. Money(a.bankCut) .. " retained by the bank; jackpot: " .. Money(a.itemRollover) .. ".") or (a.result.name .. " detected – item bet completed."))
    Gamble:Refresh()
end

local function RecoverCompletedWagers()
    local selected = state.active
    for _, wager in ipairs(state.wagers or {}) do
        if not wager.result and SamePlayer(wager.host, PlayerName()) then
            state.active = wager
            if wager.mode == "ITEM_DROP" and wager.encounterEnded then
                local winner
                for _, bet in pairs(wager.bets or {}) do
                    if wager.droppedItems and wager.droppedItems[bet.targetItemID] then winner = bet.targetItemID; break end
                end
                FinalizeItemDrop(winner, false)
            elseif wager.mode=="BOSS_DAMAGE_SERIES" then
                -- Preserve the host's explicit Finish/Continue decision after reload.
                if wager.rankEndBossKilled then wager.rankFinishPromptPending=true end
            elseif IsBossSeries(wager.mode) then
                local endBossDefeated = false
                for index, boss in ipairs(wager.bosses or {}) do
                    if wager.seriesResults and wager.seriesResults[index] and IsConfiguredEndBoss(wager, boss.encounterID, boss.name) then
                        endBossDefeated = true
                        break
                    end
                end
                if endBossDefeated then
                    for index = 1, #wager.bosses do
                        if not wager.seriesResults[index] then
                            wager.seriesResults[index] = { nobody = true, name = "Not scored" }
                            wager.completedBosses = (wager.completedBosses or 0) + 1
                            Send("SERIES_BOSS", wager.id, index, "", "Not scored")
                        end
                    end
                    FinalizeSeries()
                end
            end
        end
    end
    state.active = selected
end

Resolve = function(deadGUID, deadName, fromHost)
    local a = state.active
    if not a or a.result then return end
    if not a.snapshot[deadGUID] then return end
    a.locked = true
    a.result = { guid = deadGUID, name = deadName or a.snapshot[deadGUID].name }
    BuildPayments(deadGUID, false)
    if not fromHost and a.host == PlayerName() then Send("RESULT", a.id, deadGUID, a.result.name) end
    Print(DisplayName(a.result.name) .. " died first. The bet is complete.")
    Gamble:Refresh()
end

local function VoidBoss(reason, fromHost)
    local a = state.active
    if not a or a.result then return end
    a.locked = true; a.result = { void = true, name = reason or "Boss defeated; nobody died" }
    BuildPayments(nil, true)
    if not fromHost and a.host == PlayerName() then Send("VOID", a.id, a.result.name) end
    Print(a.result.name .. ". Stakes will be refunded.")
    Gamble:Refresh()
end

local function FinalizeCancel(fromHost)
    local a = state.active
    if not a or a.result then return end
    local ownRefund = not SamePlayer(a.host, PlayerName()) and OwnBet(a) or nil
    local hasRefundRecipient = false
    for _, bet in pairs(a.bets or {}) do
        if not SamePlayer(bet.bettor, a.host) then hasRefundRecipient = true; break end
    end
    a.cancelVote = nil; a.locked = true
    a.result = { void = true, cancelled = true, name = "Bet cancelled" }
    if state.pendingJoin and state.pendingJoin.id == a.id then state.pendingJoin = nil end
    for sender, request in pairs(state.escrowRequests) do if request.id == a.id then state.escrowRequests[sender] = nil end end
    if state.tradeContext and state.tradeContext.request and state.tradeContext.request.id == a.id then state.tradeContext = nil end
    if Gamble.escrowFrame then Gamble.escrowFrame:Hide() end
    local otherPayments = {}
    for _, payment in ipairs(state.payments) do
        if payment.wagerID ~= a.id then otherPayments[#otherPayments + 1] = payment end
    end
    BuildPayments(nil, true)
    for _, payment in ipairs(otherPayments) do state.payments[#state.payments + 1] = payment end
    if not fromHost and SamePlayer(a.host, PlayerName()) then Send("CANCEL_FINAL", a.id) end
    Gamble.uiTab = "RUNNING"; Gamble.detailWagerID = nil
    state.active = nil
    state.selectedType = nil; state.selectedBoss = nil; state.selectedGUID = nil; state.selectedName = nil
    wipe(state.seriesPicks); state.seriesStep = 1; wipe(state.lootItems)
    if not hasRefundRecipient then
        if GambleBankSecurity then GambleBankSecurity:ResolveWager(a.id, {}, 0, "CANCELLED") end
        -- Keep a hidden cancellation record so reconnecting peers can remove stale lobbies.
        SaveSession()
        Print("The bet was cancelled without participants.")
        Gamble:Refresh()
        return
    end
    Print("The bet was cancelled. Paid stakes will be refunded.")
    SaveSession()
    Gamble:Refresh()
    if ownRefund then Gamble:ShowRefundAnnouncement(a.host, ownRefund.stake, a.id) end
end

local function NewActive(id, host, minimum, targetGUID, targetName, hostStake, mode, bossName, context, bossEncounterID)
    local raidNight=mode=="RAID_NIGHT" or mode=="RAID_NIGHT_DEATH" or mode=="RAID_NIGHT_LOOT"
    local raidGame=mode=="RAID_NIGHT_DEATH" and "DEATH" or mode=="RAID_NIGHT_LOOT" and "LOOT" or "DAMAGE"
    if raidNight then mode=raidGame=="DAMAGE" and "BOSS_DAMAGE_SERIES" or "BOSS_SERIES" end
    BuildRoster()
    local snapshot = {}
    local units = {}
    for _, member in ipairs(state.roster) do
        snapshot[member.guid] = { name = member.name, class = member.class, role = member.role, level = member.level, online = member.online }
        units[#units + 1] = { unit = member.unit, guid = member.guid, name = member.name }
    end
    local seriesBosses = {}
    if IsBossSeries(mode) then for _, boss in ipairs(state.bosses) do seriesBosses[#seriesBosses + 1] = { name = boss.name, encounterID = boss.encounterID, aliases = boss.aliases, npcID=boss.npcID, rare=boss.rare,loot=boss.loot } end end
    local wagerLoot = {}
    if mode == "ITEM_DROP" then for _, item in ipairs(state.lootItems) do wagerLoot[#wagerLoot + 1] = { id = item.id, name = item.name, link = item.link, icon = item.icon, evidence=item.evidence, sourceNPC=item.sourceNPC, lootSamples=item.lootSamples } end end
    local instanceName = BettingCreationInstanceName()
    if instanceName then instanceName=ResolveInstanceDataName(instanceName) end
    state.active = { id = id, host = host, minimum = minimum, bets = {}, snapshot = snapshot, units = units, seenDead = {}, locked = false, result = nil, meter = HasNativeMeterSession(), mode = mode or "NEXT_PULL", bossName = bossName or "", bossEncounterID = tonumber(bossEncounterID), context = context or "", instanceName = instanceName, bosses = seriesBosses, lootItems = wagerLoot, seriesResults = {}, paymentStatus = {}, createdAt = tonumber(tostring(id or ""):match("^(%d+)")) or time() }
    if mode=="BOSS_DAMAGE_SERIES" then
        state.active.rankTop=state.rankTop or 3
        state.active.rankSingleBoss=false;state.active.rankBossPool=seriesBosses;state.active.bosses=seriesBosses
        if raidNight then state.active.raidNight=true;state.active.raidPerBoss=minimum/math.max(1,#seriesBosses);state.active.raidBankPercent=10 end
        if state.active.rankSingleBoss and bossName and bossName~="" then
            local chosen={name=bossName,encounterID=tonumber(bossEncounterID)}
            for _,boss in ipairs(seriesBosses) do if boss.name==bossName then chosen=boss;break end end
            state.active.bosses={chosen}
        end
    end
    SetPaymentStatus(state.active, host, "PAID")
    if raidNight then state.active.raidNight=true;state.active.raidGame=raidGame;state.active.raidPerBoss=minimum/math.max(1,#seriesBosses);state.active.raidBankPercent=10;state.active.rankBossPool=seriesBosses end
    state.active.awaitingStart = true
    state.wagers[#state.wagers + 1] = state.active
    SnapshotDeadState()
    if not IsBossSeries(mode) and targetGUID and targetGUID ~= "" then AddBet(host, targetGUID, targetName, hostStake) end
end

local function SendLobbyInventory()
    local token=tostring(time()).."-"..tostring(math.random(1000,9999))
    Send("LOBBY_SYNC_BEGIN",token)
    for _,wager in ipairs(state.wagers) do
        if not wager.testMode and SamePlayer(wager.host,PlayerName()) and not wager.result then Send("LOBBY_SYNC_ITEM",token,wager.id) end
    end
    Send("LOBBY_SYNC_END",token)
end
function Gamble:SendFinishedPredictions(a)
    if not a or a.mode~="BOSS_DAMAGE_SERIES" or not a.result or not a.result.rankedDamage or not SamePlayer(a.host,PlayerName()) or a.testMode then return end
    for _,bet in pairs(a.bets or {}) do
        Send("RESULT_PICKS_BEGIN",a.id,bet.bettor,bet.stake or 0,#(a.bosses or {}))
        for index=1,#(a.bosses or {}) do
            local pick=(bet.picks or {})[index]
            Send("RESULT_PICKS_ROW",a.id,bet.bettor,index,pick and pick.guid or "RANK_PENDING",pick and pick.name or "")
        end
        Send("RESULT_PICKS_END",a.id,bet.bettor)
    end
end
local function AnnounceWager(a)
    if a and a.testMode then return end
    if a and a.result and a.result.cancelled and SamePlayer(a.host, PlayerName()) then Send("CANCEL_FINAL", a.id); return end
    if a and a.result and a.result.rankedDamage and SamePlayer(a.host,PlayerName()) then
        Gamble:SendFinishedPredictions(a)
        if (a.rankResultRevision or 0)>0 then
            Send("RANK_RESULT_REPAIR_BEGIN",a.id,a.rankResultRevision)
            for index,ranking in pairs(a.rankResults or {}) do Gamble:SendDamageRanking(a,index,ranking,(a.raidUnscoredBosses or {})[index] and "Not scored" or nil) end
        end
        for bettor,score in pairs(a.rankScores or {}) do Send("RANK_SCORE",a.id,bettor,score,(a.rankPayouts or {})[bettor] or 0,(a.raidRefunds or {})[bettor] or 0,a.rankResultRevision or 0) end
        Send("RANK_END",a.id,a.result.void and 1 or 0,a.rankBest or 0,a.result.name or "",a.bankCut or 0,a.rankResultRevision or 0)
        return
    end
    if not a or a.result or not SamePlayer(a.host, PlayerName()) then return end
    local hostBet
    for _, bet in pairs(a.bets or {}) do if SamePlayer(bet.bettor, a.host) then hostBet = bet; break end end
    Send("OPEN", VERSION, a.id, a.mode, a.bossName or "", a.bossEncounterID or "", a.context or "", hostBet and hostBet.targetGUID or "", hostBet and hostBet.targetName or "", hostBet and hostBet.stake or a.minimum,a.setupPending and 1 or 0,a.instanceName or "",a.rematchOf or "",a.rematchNoWinner and 1 or 0,a.rankSingleBoss and 1 or 0,a.raidNight and 1 or 0,a.raidPerBoss or "",a.raidGame or "",a.rankTop or 3)
    if a.mode=="DAMAGE_RACE" and a.damageDuration then Send("DMG_CONFIG",a.id,a.damageDuration) end
    if a.mode=="DAMAGE_RACE" and a.locked and a.damageEndsAt and a.damageDuration then Send("DMG_START",a.id,a.damageDuration,a.damageEndsAt) end
    if a.mode == "BOSS_DAMAGE_SERIES" or a.raidNight then Gamble:SendRankBossList(a) end
    if a.mode=="NEXT_BOSS" or a.mode=="LAST_MAN_STANDING" then Gamble:SendBossChoiceSync(a) end
    -- Restore membership alongside lobby discovery, even when individual bet
    -- packets were delayed or the participant reloaded in a different view.
    for player,status in pairs(a.paymentStatus or {}) do
        local _,bet=FindBetKey(a,player)
        local receipt=a.confirmedDeposits and a.confirmedDeposits[CanonicalPlayerName(player)]
        Send("PAYMENT_STATUS",a.id,player,status,bet and bet.stake or receipt and receipt.total or a.minimum)
    end
    if IsBossSeries(a.mode) and hostBet and hostBet.picks then
        Send("SERIES_BET_BEGIN", a.id, a.host, hostBet.stake, #hostBet.picks)
        for index, pick in ipairs(hostBet.picks) do Send("SERIES_BET_PICK", a.id, a.host, index, pick.guid, pick.name) end
    end
    for _,preset in pairs(a.rematchParticipants or {}) do
        local _,confirmed=FindBetKey(a,preset.bettor)
        local bet=confirmed or preset
        Send("REMATCH_PLAYER",a.id,bet.bettor,bet.targetGUID or "",bet.targetName or "",bet.stake,confirmed and "PAID" or "PENDING",a.rematchOf or "",a.rematchNoWinner and 1 or 0)
        for index,pick in ipairs(bet.picks or {}) do Send("REMATCH_PICK",a.id,bet.bettor,index,pick.guid,pick.name) end
    end
end

local function ClassColor(class)
    local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    if not color then return 1, 1, 1 end
    return color.r, color.g, color.b
end

local function ClassColoredName(guid, name)
    local member = FindRosterByGUID(guid)
    local class = member and member.class
    if not class and state.active and state.active.snapshot and state.active.snapshot[guid] then
        class = state.active.snapshot[guid].class
    end
    local r, g, b = ClassColor(class)
    return string.format("|cff%02x%02x%02x%s|r", floor(r * 255 + .5), floor(g * 255 + .5), floor(b * 255 + .5), DisplayName(name))
end

local function MakeButton(parent, width, height, text)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(width, height); b:SetText(text)
    return b
end

local function MakeMoneyBox(parent, iconPath, x)
    local box = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    box:SetSize(54, 24); box:SetPoint("TOPLEFT", x, -380); box:SetAutoFocus(false); box:SetNumeric(true); box:SetMaxLetters(6); box:SetText("0")
    local icon = box:CreateTexture(nil, "ARTWORK")
    icon:SetSize(16, 16); icon:SetPoint("LEFT", box, "RIGHT", 4, 0); icon:SetTexture(iconPath)
    return box
end

local function PositionMinimapButton(button)
    if not button or not Minimap then return end
    local angle = (GambleDB and GambleDB.minimapAngle) or DEFAULT_MINIMAP_ANGLE
    local radius = (GambleDB and GambleDB.minimapRadius) or DEFAULT_MINIMAP_RADIUS
    local radians = math.rad(angle)
    button:ClearAllPoints()
    button:SetPoint("CENTER", Minimap, "CENTER", math.cos(radians) * radius, math.sin(radians) * radius)
end

function Gamble:CreateMinimapButton()
    if self.minimapButton or not Minimap then return end
    local button = CreateFrame("Button", "GambleMinimapButton", Minimap)
    button:SetSize(32, 32); button:SetFrameStrata("MEDIUM"); button:SetFrameLevel(8)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:RegisterForDrag("LeftButton")
    local background = button:CreateTexture(nil, "BACKGROUND")
    background:SetSize(22, 22); background:SetPoint("CENTER"); background:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetSize(20, 20); icon:SetPoint("CENTER"); icon:SetTexture("Interface\\Icons\\achievement_guildperk_ladyluck"); icon:SetTexCoord(.08, .92, .08, .92)
    local border = button:CreateTexture(nil, "OVERLAY")
    border:SetSize(54, 54); border:SetPoint("TOPLEFT", 0, 0); border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    button:SetScript("OnClick", function()
        if Gamble.frame:IsShown() then Gamble.frame:Hide() else Gamble:OpenHome() end
    end)
    button:SetScript("OnEnter", function(selfButton)
        GameTooltip:SetOwner(selfButton, "ANCHOR_LEFT")
        GameTooltip:SetText("Gypsy Gamble", 1, .82, 0)
        GameTooltip:AddLine("Drag: Change position", .75, .75, .75)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    button:SetScript("OnDragStart", function(selfButton)
        selfButton:SetScript("OnUpdate", function(dragButton)
            local mapX, mapY = Minimap:GetCenter()
            local cursorX, cursorY = GetCursorPosition()
            local scale = Minimap:GetEffectiveScale()
            cursorX, cursorY = cursorX / scale, cursorY / scale
            local deltaX, deltaY = cursorX - mapX, cursorY - mapY
            local angle
            if deltaX == 0 then angle = deltaY >= 0 and 90 or -90
            else
                angle = math.deg(math.atan(deltaY / deltaX))
                if deltaX < 0 then angle = angle + 180 end
            end
            GambleDB.minimapAngle = angle
            PositionMinimapButton(dragButton)
        end)
    end)
    button:SetScript("OnDragStop", function(selfButton) selfButton:SetScript("OnUpdate", nil) end)
    self.minimapButton = button
    PositionMinimapButton(button)
end

function Gamble:CloseAuxiliaryWindows()
    local combat = InCombatLockdown and InCombatLockdown()
    self.pendingWindowClose = nil
    for _, key in ipairs({ "seriesPopup", "detailsPopup", "settingsFrame", "inviteFrame", "winnerFrame", "escrowFrame" }) do
        local window = self[key]
        if window then
            if combat and window:IsProtected() then self.pendingWindowClose = true
            else window:Hide() end
        end
    end
    if GambleBankSecurity and GambleBankSecurity.frame then GambleBankSecurity.frame:Hide() end
    if GambleRPS then GambleRPS:HideEmbedded() end
    if GambleDON and GambleDON.CloseWindows then
        if not GambleDON:CloseWindows() then self.pendingWindowClose = true end
    end
end

function Gamble:GetDamageRaceSelection()
    if self.uiTab=="DETAIL" and self.detailWagerID then return FindWager(self.detailWagerID) end
    return state.active
end
function Gamble:GetDamageRaceWagers() return state.wagers end
function Gamble:GetOwnRankBet(a) return OwnBet(a) end
function Gamble:GetRankMember(a,guid)
    for _,member in ipairs(state.roster) do if member.guid==guid then return member end end
    return a.snapshot[guid]
end
function Gamble:IsRankHost(a) return SamePlayer(a.host,PlayerName()) end
function Gamble:SendRankMessage(...) Send(...) end
function Gamble:SaveRankState() SaveSession() end
function Gamble:IsRankEndBoss(a,id,name) return IsConfiguredEndBoss(a,id,name) end
function Gamble:BroadcastBossRankTarget(a,index)
    if not SamePlayer(a.host,PlayerName()) or GambleDamageBets:BossPickLocked(a,index) or not a.bosses[index] then return end
    GambleDamageBets:OpenBossPick(self,a,index)
    GambleDamageBets.targetBroadcast=GambleDamageBets.targetBroadcast or {}
    local key=a.id..":"..index; local last=GambleDamageBets.targetBroadcast[key]
    if last and GetTime()-last<15 then return end
    GambleDamageBets.targetBroadcast[key]=GetTime()
    Send("RANK_TARGET",a.id,index)
end
function Gamble:IsBossConfigurationLocked(a)
    if state.bossEncounterActive then return true end
    -- Pending damage/loot evaluation locks that boss's prediction, not the
    -- entire configuration for future bosses during the next trash pull.
    if UnitExists and UnitAffectingCombat then for i=1,5 do
        local unit="boss"..i
        if UnitExists(unit) then
            local ok,fighting=pcall(UnitAffectingCombat,unit)
            local deadOK,dead=pcall(function() return UnitIsDeadOrGhost and UnitIsDeadOrGhost(unit) end)
            if ok and CanRead(fighting) and fighting and not (deadOK and CanRead(dead) and dead) then return true end
        end
    end end
    return false
end
function Gamble:ApplyBossRankPick(a,bettor,index,token)
    if self:IsBossConfigurationLocked(a) then return false end
    if not a or a.mode~="BOSS_DAMAGE_SERIES" or not a.bosses[index] or GambleDamageBets:BossPickLocked(a,index) or not GambleDamageBets:Valid(a,token) then return false end
    local _,bet=FindBetKey(a,bettor); if not bet or not bet.picks then return false end
    bet.picks[index]={guid=token,name="Top "..GambleDamageBets:Places(a)}
    Send("RANK_PICK_CONFIRMED",a.id,bet.bettor,index,token,a.bosses[index].name)
    if state.active==a and SamePlayer(bettor,PlayerName()) then state.seriesPicks[index]=bet.picks[index] end
    SaveSession();self:TryAutomaticBossStart(a); self:Refresh(); return true
end
function Gamble:SubmitBossRankPick(a,index,token)
    if SamePlayer(a.host,PlayerName()) then return self:ApplyBossRankPick(a,PlayerName(),index,token)
    else Send("RANK_PICK_REQUEST",a.id,index,token,a.bosses[index] and a.bosses[index].name or "") end
end
function Gamble:BossListSignature(bosses)
    local hash=0
    for _,boss in ipairs(bosses or {}) do
        local text=tostring(boss.name)..":"..tostring(boss.encounterID or "")..";"
        for i=1,#text do hash=(hash*131+text:byte(i))%2147483647 end
    end
    return tostring(#(bosses or {}))..":"..tostring(hash)
end
function Gamble:BossListSynced(a,name)
    if a.mode=="NEXT_BOSS" or a.mode=="LAST_MAN_STANDING" then
        if SamePlayer(a.host,name) or a.testMode then return true end
        return a.bossChoiceRevision and a.bossChoiceAcks and a.bossChoiceAcks[CanonicalPlayerName(name)]==tostring(a.bossChoiceRevision)..":"..self:BossListSignature({{name=a.bossName,encounterID=a.bossEncounterID}})
    end
    if (a.mode~="BOSS_DAMAGE_SERIES" and not a.raidNight) or SamePlayer(a.host,name) or a.testMode then return true end
    local signature=self:BossListSignature(a.bosses)
    return a.rankListSignature==signature and a.rankListAcks and a.rankListAcks[CanonicalPlayerName(name)]==tostring(a.rankListRevision)..":"..signature
end
function Gamble:SendRankBossList(a)
    if #a.bosses==0 then return end
    local signature=self:BossListSignature(a.bosses)
    if a.rankListSignature~=signature then
        a.rankListRevision=(a.rankListRevision or 0)+1
        a.rankListSignature=signature;a.rankListAcks={};a.readyStatus={}
    end
    local snapshot={"RANK_LIST_SNAPSHOT",a.id,a.rankListRevision,signature,a.rankTop or 3,#a.bosses}
    for _,boss in ipairs(a.bosses) do
        snapshot[#snapshot+1]=boss.name;snapshot[#snapshot+1]=boss.encounterID or ""
        snapshot[#snapshot+1]=GambleData.IsRareBoss(boss) and 1 or 0;snapshot[#snapshot+1]=boss.npcID or ""
    end
    Send(unpack(snapshot))
    Send("RANK_LIST_BEGIN",a.id,#a.bosses,a.rankListRevision,signature,a.rankTop or 3)
    for i,boss in ipairs(a.bosses) do Send("RANK_LIST_ROW",a.id,i,boss.name,boss.encounterID or "",GambleData.IsRareBoss(boss) and 1 or 0,a.rankListRevision) end
    Send("RANK_LIST_END",a.id,a.rankListRevision,signature)
    self:BroadcastBossSyncStatus(a)
end
function Gamble:ApplyReceivedBossList(a,list)
    if not list.revision or list.revision<(a.rankListRevision or 0) then a.rankSyncProblem="outdated revision";return false end
    for i=1,list.count do if not list.rows[i] then a.rankSyncProblem="missing row "..i;return false end end
    if self:BossListSignature(list.rows)~=list.signature then a.rankSyncProblem="list checksum mismatch";return false end
    local repairing=not a.rankListSignature or #(a.bosses or {})==0
    local changed=a.rankListSignature~=list.signature
    if not repairing and changed and ((a.awaitingStart==false and not a.rankSingleBoss) or a.locked) then a.rankSyncProblem="running list cannot be replaced without reconfiguration";return false end
    local hadSignature=a.rankListSignature~=nil
    if list.top and list.top>=1 and list.top<=40 and list.top==floor(list.top) then a.rankTop=list.top end
    if changed or repairing then
        local remapped=GambleDamageBets:ReplaceBossList(a,list.rows,state.active==a and state.seriesPicks or nil)
        if a.raidGame=="LOOT" and changed then a.raidLootItems=nil;self:PrepareRaidLoot(a) end
        if state.active==a then state.seriesPicks=remapped;state.seriesStep=1;state.selectedGUID=nil;state.selectedName=nil end
        if hadSignature and changed and a.rankSingleBoss then self:ResetDamageRoundChoices(a) end
    end
    a.rankIncomingBosses=nil;a.rankSyncProblem=nil
    a.rankListRevision=list.revision;a.rankListSignature=list.signature
    if a.rankSingleBoss and #list.rows==1 then
        a.bossName=list.rows[1].name;a.bossEncounterID=list.rows[1].encounterID;a.context="Selected boss: "..a.bossName
        if changed then a.awaitingStart=true end
    end
    Send("RANK_LIST_ACK",a.id,list.revision,list.signature)
    if a.raidNight then self:RequestRaidTopUp(a) end
    if hadSignature and changed then self:NotifyBossChoicesChanged(a,"RANK:"..list.revision..":"..list.signature) end
    if a.rankSingleBoss then self:ShowNextRoundInvite(a) end
    return true
end
function Gamble:RetryBossListSync()
    local now=GetTime()
    state.bossListRetries=state.bossListRetries or {}
    for _,a in ipairs(state.wagers) do
        if not a.result and not a.testMode and (a.mode=="BOSS_DAMAGE_SERIES" or a.raidNight) and not SamePlayer(a.host,PlayerName()) and not a.hostMissing and not self:IsClientWagerHidden(a) then
            local incomplete=a.rankIncomingBosses~=nil or not a.rankListSignature or #(a.bosses or {})==0 or a.rankListSignature~=self:BossListSignature(a.bosses)
            if incomplete then
                if now-(state.bossListRetries[a.id] or -10)>=3 then
                    state.bossListRetries[a.id]=now
                    Send("RANK_LIST_REQUEST",a.id)
                end
            else state.bossListRetries[a.id]=nil end
        end
    end
end
function Gamble:RetryPendingSeriesJoin()
    local request=state.pendingJoin
    local a=request and FindWager(request.id)
    if not a or a.result or a.setupPending or a.awaitingStart==false or not request.picks or not request.stake or request.stake<=0 or SamePlayer(a.host,PlayerName()) or not IsInOurGroup(a.host) then return end
    if a.mode~="BOSS_DAMAGE_SERIES" and not a.raidNight then return end
    if not a.rankListSignature or a.rankListSignature~=self:BossListSignature(a.bosses) then return end
    local now=GetTime();local retry=state.seriesJoinRetry
    if retry and retry.request==request and now-retry.stamp<3 then return end
    state.seriesJoinRetry={request=request,stamp=now}
    request.rankListRevision=a.rankListRevision;request.rankListSignature=a.rankListSignature
    Send("SERIES_JOIN_BEGIN",a.id,request.totalStake,request.stake,#a.bosses,a.rankListRevision,a.rankListSignature)
end
function Gamble:IsBossUnavailable(a,boss)
    if not a or not boss then return false end
    if IsBossDefeated(a.instanceName,boss.name,boss.encounterID) then return true end
    local reset=(state.bossResetTimes or {})[ResolveInstanceDataName(a.instanceName or "")] or 0
    local current,seen=a,{}
    while current and not seen[current.id] do
        seen[current.id]=true
        if reset==0 or (tonumber(current.createdAt) or 0)>reset then
            for i,old in ipairs(current.bosses or {}) do
                if old.name==boss.name and (current.seriesResults or {})[i] and current.seriesResults[i].name~="Not scored" then return true end
            end
        end
        current=current.rematchOf and FindWager(current.rematchOf)
    end
    return false
end
function Gamble:CompleteBossPool(a)
    local byName,pool,seen={},{},{}
    for _,boss in ipairs(a.rankBossPool or a.bosses or {}) do byName[boss.name]=boss end
    local function add(boss)
        if not boss or seen[boss.name] or not IsBossListEntry(a.instanceName,boss.name) then return end
        seen[boss.name]=true;pool[#pool+1]=byName[boss.name] or boss
    end
    for _,boss in ipairs(BOSS_FALLBACKS[ResolveInstanceDataName(a.instanceName or "")] or {}) do add(boss) end
    for _,boss in ipairs(a.rankBossPool or a.bosses or {}) do add(boss) end
    a.rankBossPool=pool
    return pool
end
function Gamble:StageBossPreview(a,boss)
    if self:IsBossConfigurationLocked(a) then return end
    a.pendingBossChoice=boss.name~=a.bossName and boss or nil
    a.rankManualSyncNeeded=a.pendingBossChoice~=nil
    self:Refresh()
end
function Gamble:DiscardBossPreview(a)
    if not a then return end
    if a.pendingBossChoice or a.pendingRaidBosses or a.pendingSeriesBosses then a.pendingBossChoice=nil;a.pendingRaidBosses=nil;a.pendingSeriesBosses=nil;a.rankManualSyncNeeded=nil end
end
function Gamble:CommitBossPreview(a)
    if self:IsBossConfigurationLocked(a) then return false end
    if not a or not SamePlayer(a.host,PlayerName()) or a.result or a.currentSeriesBoss or a.rankPendingEncounter or a.raidPendingLootIndex or (GambleDamageBets and GambleDamageBets.jobs and GambleDamageBets.jobs[a.id]) then return false end
    local scoredSeries=a.mode=="BOSS_DAMAGE_SERIES" and not a.rankSingleBoss and next(a.rankResults or {})~=nil
    if a.locked and not a.raidNight and not scoredSeries then return false end
    if a.pendingSeriesBosses then
        local pending=a.pendingSeriesBosses;a.pendingSeriesBosses=nil
        local bosses={};for _,boss in ipairs(a.bosses) do bosses[#bosses+1]=boss end
        for _,boss in ipairs(a.rankBossPool or {}) do if pending[boss.name] then bosses[#bosses+1]=boss end end
        state.seriesPicks=GambleDamageBets:ReplaceBossList(a,bosses,state.seriesPicks)
        for _,bet in pairs(a.bets) do bet.picks=GambleDamageBets:PreparePicks(a,bet.picks) end
        state.seriesPicks=GambleDamageBets:PreparePicks(a,state.seriesPicks)
        GambleDamageBets:DismissFinish(a)
        a.awaitingStart=true;a.locked=false;a.readyStatus={};a.rankManualSyncNeeded=nil;a.rankEndBossKilled=nil
        Send("RANK_RECONFIGURE",a.id,(a.rankListRevision or 0)+1)
        self:SendRankBossList(a);AnnounceWager(a);SaveSession();self:Refresh();return true
    end
    if a.pendingRaidBosses then
        local pending=a.pendingRaidBosses;a.pendingRaidBosses=nil
        for _,boss in ipairs(a.rankBossPool or {}) do if pending[boss.name] then self:ToggleSeriesBoss(boss.name,true,true) end end
        a.rankManualSyncNeeded=nil;SaveSession();self:Refresh();return true
    end
    local boss=a.pendingBossChoice
    if not boss then return false end
    a.pendingBossChoice=nil
    if a.mode=="BOSS_DAMAGE_SERIES" then self:ResetDamageRoundChoices(a);self:SelectDamageBoss(a,boss,true)
    else
        a.bossName=boss.name;a.bossEncounterID=boss.encounterID;a.context="Selected boss: "..boss.name
        self:SendBossChoiceSync(a);Send("BOSS_CHOICE",a.id,a.bossName,a.bossEncounterID or "",a.context)
        SaveSession();self:Refresh()
    end
    a.rankManualSyncNeeded=nil
    return true
end
function Gamble:SelectDamageBoss(a,boss,commit)
    if self:IsBossConfigurationLocked(a) then return end
    if not a or a.mode~="BOSS_DAMAGE_SERIES" or not SamePlayer(a.host,PlayerName()) or a.locked or a.result then return end
    if not a.rankSingleBoss then
        for i,entry in ipairs(a.bosses or {}) do if entry.name==boss.name then
            state.seriesStep=i
            local pick=state.seriesPicks[i];state.selectedGUID=pick and pick.guid;state.selectedName=pick and pick.name
            self:Refresh();return
        end end
        return
    end
    if a.awaitingStart==false and not commit then self:StageBossPreview(a,boss);return end
    if #a.bosses==1 and a.bosses[1].name==boss.name then return end
    a.rankSingleBoss=true
    if not a.rankBossPool then a.rankBossPool=a.bosses end
    state.seriesPicks=GambleDamageBets:ReplaceBossList(a,{boss},state.active==a and state.seriesPicks or nil)
    a.bossName=boss.name;a.bossEncounterID=boss.encounterID;a.context="Selected boss: "..boss.name
    a.awaitingStart=true;a.readyStatus={};a.rankManualSyncNeeded=true;state.seriesStep=1
    self:SendRankBossList(a);AnnounceWager(a);SaveSession();self:Refresh()
end
function Gamble:BossSyncCounts(a)
    local names={[CanonicalPlayerName(a.host)]=a.host}
    for _,bet in pairs(a.bets or {}) do names[CanonicalPlayerName(bet.bettor)]=bet.bettor end
    for name,status in pairs(a.paymentStatus or {}) do if status~="CANCELLED" then names[CanonicalPlayerName(name)]=name end end
    local synced,total=0,0
    for _,name in pairs(names) do total=total+1;if self:BossListSynced(a,name) then synced=synced+1 end end
    return synced,total
end
function Gamble:BroadcastBossSyncStatus(a)
    if not SamePlayer(a.host,PlayerName()) then return end
    local synced,total=self:BossSyncCounts(a)
    if a.mode=="BOSS_DAMAGE_SERIES" or a.raidNight then Send("RANK_SYNC_STATUS",a.id,a.rankListRevision,a.rankListSignature,synced,total)
    elseif a.mode=="NEXT_BOSS" or a.mode=="LAST_MAN_STANDING" then Send("BOSS_SYNC_STATUS",a.id,a.bossChoiceRevision,a.bossChoiceSignature,synced,total) end
end
function Gamble:SendBossChoiceSync(a)
    if not SamePlayer(a.host,PlayerName()) or not a.bossName or a.bossName=="" then return end
    local signature=self:BossListSignature({{name=a.bossName,encounterID=a.bossEncounterID}})
    if signature~=a.bossChoiceSignature then
        a.bossChoiceRevision=(a.bossChoiceRevision or 0)+1;a.bossChoiceSignature=signature
        a.bossChoiceAcks={};a.readyStatus={}
        a.awaitingStart=true
    end
    Send("BOSS_SYNC",a.id,a.bossChoiceRevision,signature,a.bossName,a.bossEncounterID or "",a.context or "")
    self:BroadcastBossSyncStatus(a)
end
function Gamble:RecordBossDamage(a,index,ranking,failureReason)
    a.rankPendingEncounter=nil
    a.currentSeriesBoss=nil
    a.rankResults=a.rankResults or {}; if a.rankResults[index] then return end
    a.rankResults[index]=ranking; a.seriesResults[index]={name=failureReason and "Not scored" or "Scored",nobody=true}
    local scoredBoss=a.bosses[index]
    if not failureReason and scoredBoss then MarkBossDefeated(a.instanceName,scoredBoss.name,scoredBoss.encounterID) end
    if failureReason then
        a.rankMeasurementFailed=failureReason
        Print("Boss damage detail: "..failureReason)
        Print("Boss damage could not be evaluated: "..a.bosses[index].name..". Series continues; final settlement will refund stakes to avoid an incorrect winner.")
    end
    if GambleDamageBets.bossPick and GambleDamageBets.bossPick.wager==a and GambleDamageBets.bossPick.index==index and GambleDamageBets.bossPickFrame then GambleDamageBets.bossPickFrame:Hide() end
    a.completedBosses=(a.completedBosses or 0)+1
    self:SendDamageRanking(a,index,ranking,failureReason)
    if a.raidNight then
        if failureReason then a.raidUnscoredBosses=a.raidUnscoredBosses or {};a.raidUnscoredBosses[index]=true end
        local complete=true;for i=1,#a.bosses do if not a.rankResults[i] then complete=false;break end end
        if complete then self:FinishRankDamage(a) else SaveSession();self:Refresh() end
        return
    end
    if a.rankSingleBoss then
        self:FinishRankDamage(a,failureReason~=nil,failureReason)
        return
    end
    local boss=a.bosses[index]
    if boss and IsConfiguredEndBoss(a,boss.encounterID,boss.name) then a.rankEndBossKilled=true end
    if a.rankEndBossKilled then GambleDamageBets:PromptFinish(self,a) end
    SaveSession(); self:Refresh()
end
function Gamble:SendDamageRanking(a,index,ranking,failureReason)
    Send("RANK_BEGIN",a.id,index)
    for place=1,40 do for guid in pairs(ranking[place] or {}) do Send("RANK_POS",a.id,index,place,guid) end end
    Send("RANK_BOSS",a.id,index,failureReason or "")
end
function Gamble:CorrectFinishedRankResult(a,index,ranking)
    if not a or not a.result or not a.result.rankedDamage or a.result.cancelled or not SamePlayer(a.host,PlayerName()) then return false,"Select your completed Boss Damage wager first." end
    if (GambleDamageRace and GambleDamageRace:InCombat()) or state.tradeContext or state.pendingTrade then return false,"Close the trade window and wait until combat ends before correcting a result." end
    if next(a.refundsRolledTo or {}) then return false,"Refunds have already been carried to another wager; automatic correction is blocked." end
    if GambleBankSecurity and not a.testMode and GambleBankSecurity.CanAmendUnpaidResult then
        local ok,why=GambleBankSecurity:CanAmendUnpaidResult(a.id);if not ok then return false,"Result correction blocked: "..tostring(why) end
    end
    local trial={};for key,value in pairs(a) do trial[key]=value end
    trial.rankResults={};for key,value in pairs(a.rankResults or {}) do trial.rankResults[key]=value end
    trial.seriesResults={};for key,value in pairs(a.seriesResults or {}) do trial.seriesResults[key]=value end
    trial.raidUnscoredBosses={};for key,value in pairs(a.raidUnscoredBosses or {}) do trial.raidUnscoredBosses[key]=value end
    if index then
        if not a.bosses[index] or trial.rankResults[index] then return false,"Boss is missing or already scored." end
        trial.rankResults[index]=ranking;trial.seriesResults[index]={name="Scored",nobody=true};trial.raidUnscoredBosses[index]=nil
    end
    local scores,payouts,best,bank,refunds
    if a.raidNight then scores,payouts,best,bank,refunds=GambleRaidNight:Score(trial)
    else scores,payouts,best=GambleDamageBets:Score(trial);bank=0;refunds={} end
    local void=not a.raidNight and best==0
    local obligations={}
    for _,bet in pairs(a.bets or {}) do
        local amount=void and bet.stake or payouts[bet.bettor] or 0
        if not SamePlayer(bet.bettor,a.host) and amount>0 then obligations[#obligations+1]={name=bet.bettor,amount=amount,wagerID=a.id,reason=void and "Refund" or "Winnings"} end
    end
    local revision=(a.rankResultRevision or 0)+1
    if GambleBankSecurity and not a.testMode then
        if not GambleBankSecurity.AmendUnpaidResult then return false,"Bank result correction is unavailable; update the complete addon." end
        local ok,why=GambleBankSecurity:AmendUnpaidResult(a.id,obligations,a.bankCut or 0,bank,"Corrected boss result",revision)
        if not ok then return false,"Bank correction blocked: "..tostring(why) end
    end
    a.rankResults=trial.rankResults;a.seriesResults=trial.seriesResults;a.raidUnscoredBosses=trial.raidUnscoredBosses
    a.rankScores,a.rankPayouts,a.rankBest,a.bankCut,a.raidRefunds=scores,payouts,best,bank,refunds
    a.seriesScores,a.seriesPayouts=scores,payouts;a.rankResultRevision=revision
    a.currentSeriesBoss=nil;a.rankPendingEncounter=nil
    a.result.void=void;a.result.name=a.raidNight and ("Raid Night settled - bank: "..Money(bank).." (10%; remaining 90% by correct predictions)") or ("Top-"..(a.rankTop or 3).." result — best score: "..best)
    for i=#state.payments,1,-1 do if state.payments[i].wagerID==a.id then table.remove(state.payments,i) end end
    for _,payment in ipairs(obligations) do state.payments[#state.payments+1]=payment end
    Send("RANK_RESULT_REPAIR_BEGIN",a.id,revision)
    if index then local boss=a.bosses[index];MarkBossDefeated(a.instanceName,boss.name,boss.encounterID);self:SendDamageRanking(a,index,ranking) end
    for player,score in pairs(scores) do Send("RANK_SCORE",a.id,player,score,payouts[player] or 0,refunds[player] or 0,revision) end
    Send("RANK_END",a.id,void and 1 or 0,best,a.result.name,bank,revision)
    SaveSession();self:Refresh();return true
end
function Gamble:FinishRaidNight(a)
    if not a or not a.raidNight or a.result or a.setupPending or a.awaitingStart~=false or not SamePlayer(a.host,PlayerName()) then return false end
    if a.currentSeriesBoss or a.raidPendingLootIndex or a.rankPendingEncounter or GambleDamageBets.jobs[a.id] or (GambleDamageRace and GambleDamageRace:InCombat()) then
        Print("Wait until the current boss and loot evaluation have ended before finishing Raid Night.");return false
    end
    self:FinishRankDamage(a)
    return a.result~=nil
end
function Gamble:FinishRankDamage(a,invalid,reason,fromHost)
    if not a or a.result then return end
    if a.raidNight and not fromHost and not invalid and (a.rankPendingEncounter or GambleDamageBets.jobs[a.id] or (GambleDamageRace and GambleDamageRace:InCombat())) then Print("Wait until boss evaluation and combat have ended before settling Raid Night.");return end
    if not fromHost and a.mode=="BOSS_DAMAGE_SERIES" and not a.raidNight and a.rankMeasurementFailed then
        invalid=true; reason=a.rankMeasurementFailed
    end
    GambleDamageBets:DismissFinish(a)
    if GambleDamageBets.bossPick and GambleDamageBets.bossPick.wager==a and GambleDamageBets.bossPickFrame then GambleDamageBets.bossPickFrame:Hide() end
    if not fromHost then
        if a.raidNight then a.rankScores,a.rankPayouts,a.rankBest,a.bankCut,a.raidRefunds=GambleRaidNight:Score(a,invalid)
        else a.rankScores,a.rankPayouts,a.rankBest=GambleDamageBets:Score(a);if invalid then a.rankPayouts={};a.rankBest=0 end end
    end
    local refund=invalid or (not a.raidNight and (a.rankBest or 0)==0)
    a.locked=true
    a.result={rankedDamage=true,damage=true,void=refund,
        name=refund and (reason or "Nobody predicted a correct place — all stakes will be refunded.") or ("Top-"..(a.rankTop or 3).." result — best score: "..a.rankBest)}
    if a.raidNight then a.result.name="Raid Night settled - bank: "..Money(a.bankCut or 0).." (10%; remaining 90% by correct predictions)" end
    a.seriesScores,a.seriesPayouts=a.rankScores,a.rankPayouts
    local selected=state.active; state.active=a
    local other={}; for _,payment in ipairs(state.payments) do if payment.wagerID~=a.id then other[#other+1]=payment end end
    BuildPayments(nil,refund); for _,payment in ipairs(other) do state.payments[#state.payments+1]=payment end
    if not fromHost and SamePlayer(a.host,PlayerName()) then
        for bettor,score in pairs(a.rankScores or {}) do Send("RANK_SCORE",a.id,bettor,score,(a.rankPayouts or {})[bettor] or 0,(a.raidRefunds or {})[bettor] or 0) end
        Send("RANK_END",a.id,invalid and 1 or 0,a.rankBest or 0,reason or "",a.bankCut or 0)
    end
    if a.raidNight and (SamePlayer(a.host,PlayerName()) or OwnBet(a)) then
        self.damageResultNotice={id=a.id,raidNight=true,winner=true,headline="Raid Night results",detail="Bank: "..Money(a.bankCut or 0).." (10%; remaining 90% by correct predictions)",topDamage="Your total: "..Money((a.rankPayouts or {})[PlayerName()] or 0).."\nFull player breakdown: Stakes / Results"}
    elseif refund and (SamePlayer(a.host,PlayerName()) or OwnBet(a)) then
        self.damageResultNotice={id=a.id,headline=invalid and "Damage Race cancelled" or "Nobody predicted correctly",detail=a.result.name,topDamage=""}
    elseif not refund and not SamePlayer(a.host,PlayerName()) and OwnBet(a) then
        local names,amounts={},{}
        for name,amount in pairs(a.rankPayouts or {}) do
            if amount>0 or (a.mode=="DAMAGE_RACE" and a.minimum==0 and (a.rankScores or {})[name]==a.rankBest and (a.rankBest or 0)>0) then
                names[#names+1]=DisplayName(name)
                amounts[#amounts+1]=DisplayName(name)..": "..Money(amount)
            end
        end
        table.sort(names); table.sort(amounts)
        self.damageResultNotice={id=a.id,winner=true,headline="Winner — "..(a.rankBest or 0).." points",
            detail=table.concat(names,", "),topDamage=table.concat(amounts,"\n")}
    end
    Print(a.result.name); state.active=selected; SaveSession(); self:Refresh()
end
function Gamble:FinishDamageRace(a, winners, amount, invalid, fromHost, reason)
    if not a or a.mode ~= "DAMAGE_RACE" or a.result then return end
    local selected = state.active; state.active = a
    a.damageWinners = {}
    local names = {}
    if not invalid then
        for _, guid in ipairs(winners or {}) do
            if a.snapshot[guid] then a.damageWinners[guid] = true; names[#names + 1] = DisplayName(a.snapshot[guid].name) end
        end
    end
    local winningStake = 0
    for _, bet in pairs(a.bets) do if a.damageWinners[bet.targetGUID] then winningStake = winningStake + bet.stake end end
    local refund = invalid or (tonumber(amount) or 0) <= 0 or winningStake == 0
    local refundReason = invalid and (reason or "Damage data was protected, unavailable or lost.") or ((tonumber(amount) or 0) <= 0 and "No damage was recorded." or "Nobody predicted the top damage player.")
    a.locked = true
    a.result = { damage = true, guid = winners and winners[1], void = refund,
        name = refund and ("Damage Race void — stakes refunded. " .. refundReason) or (table.concat(names, ", ") .. " — " .. tostring(amount) .. " damage") }
    if refund and (SamePlayer(a.host, PlayerName()) or OwnBet(a)) then
        self.damageResultNotice = {
            id = a.id,
            headline = not invalid and (tonumber(amount) or 0) > 0 and winningStake == 0 and "Nobody predicted correctly" or "Damage Race cancelled",
            detail = refundReason,
            topDamage = not invalid and #names > 0 and ("Top damage: " .. table.concat(names, ", ") .. " — " .. tostring(amount)) or "",
        }
    end
    -- Keep unrelated simultaneous wager payments intact.
    local otherPayments = {}
    for _, payment in ipairs(state.payments) do if payment.wagerID ~= a.id then otherPayments[#otherPayments + 1] = payment end end
    BuildPayments(a.result.guid, refund)
    for _, payment in ipairs(otherPayments) do state.payments[#state.payments + 1] = payment end
    if not fromHost and SamePlayer(a.host, PlayerName()) then
        for _, guid in ipairs(winners or {}) do Send("DMG_WIN", a.id, guid) end
        Send("DMG_RESULT", a.id, amount or 0, invalid and 1 or 0, reason or "", table.concat(winners or {}, ","))
    end
    Print(a.result.name)
    state.active = selected
    SaveSession(); self:Refresh()
end
function Gamble:CanStartDamageRace(a)
    if not a or a.locked or a.result or a.setupPending or #PendingPaymentNames(a)>0 then return false end
    for _,bet in pairs(a.bets or {}) do if not GambleDamageBets:Valid(a,bet.targetGUID) then return false end end
    return GambleReadyCheck and GambleReadyCheck:CountReady(a, SamePlayer) >= 2
end
function Gamble:BossNeedsSeriesPrediction(a,index)
    local boss=a.bosses and a.bosses[index]
    return boss and not boss.defeated and not (a.seriesResults or {})[index] and not (a.rankResults or {})[index] and not IsBossDefeated(a.instanceName,boss.name,boss.encounterID)
end
function Gamble:CanStartBet(a)
    if not a or a.setupPending or a.result or a.cancelVote or #PendingPaymentNames(a)>0 or not GambleReadyCheck then return false end
    local count=0
    for _,bet in pairs(a.bets or {}) do
        if a.raidNight and (tonumber(bet.stake) or 0)<a.minimum then return false end
        if not self:BossListSynced(a,bet.bettor) then return false end
        if not GambleReadyCheck:IsReady(a,bet.bettor,SamePlayer) then return false end
        if a.mode=="BOSS_SERIES" and not SeriesPicksComplete(bet.picks or {},a.bosses) then return false end
        if a.mode=="DAMAGE_RACE" and not GambleDamageBets:Valid(a,bet.targetGUID) then return false end
        if a.mode=="BOSS_DAMAGE_SERIES" then
            if not GambleDamageBets:SeriesPicksComplete(a,bet.picks) then return false end
        end
        count=count+1
    end
    return count>=2
end
function Gamble:QueueAutomaticBossStart(a)
    self.pendingAutomaticStarts=self.pendingAutomaticStarts or {};self.pendingAutomaticStarts[a.id]=a;a.rankStartQueued=true
    if not self.automaticStartFrame then self.automaticStartFrame=CreateFrame("Frame") end
    self.automaticStartFrame:SetScript("OnUpdate",function(frame,elapsed)
        frame.elapsed=(frame.elapsed or 0)+elapsed
        if frame.elapsed<.5 then return end
        frame.elapsed=0;Gamble:ProcessAutomaticBossStarts()
    end)
end
function Gamble:TryAutomaticBossStart(a)
    if not a or (a.mode~="BOSS_DAMAGE_SERIES" and not a.raidNight) or not SamePlayer(a.host,PlayerName()) then return end
    if not a.testMode and (not GambleDamageRace or not GambleDamageBets) then return end
    if not a.awaitingStart or a.setupPending or a.result or a.cancelVote or a.currentSeriesBoss or a.rankPendingEncounter or not self:CanStartBet(a) then
        if self.pendingAutomaticStarts then self.pendingAutomaticStarts[a.id]=nil end
        a.rankStartQueued=nil;return
    end
    self:StartReadyBet(a,true)
end
function Gamble:ProcessAutomaticBossStarts()
    for id,a in pairs(self.pendingAutomaticStarts or {}) do
        if FindWager(id)==a then self:TryAutomaticBossStart(a) else self.pendingAutomaticStarts[id]=nil end
    end
    if self.automaticStartFrame and not next(self.pendingAutomaticStarts or {}) then self.automaticStartFrame:SetScript("OnUpdate",nil) end
end
function Gamble:StartReadyBet(a, automatic, encounterStart)
    if not a or not a.awaitingStart or a.setupPending or a.result or a.cancelVote or not SamePlayer(a.host,PlayerName()) then return end
    if automatic and not self:CanStartBet(a) then return end
    if (a.mode=="BOSS_DAMAGE_SERIES" or a.mode=="NEXT_BOSS" or a.mode=="LAST_MAN_STANDING" or a.raidNight) and not self:CanStartBet(a) then return end
    if not GambleReadyCheck or GambleReadyCheck:CountReady(a,SamePlayer)<2 then return end
    if (a.mode=="BOSS_DAMAGE_SERIES" or a.raidNight) and not a.testMode then
        if not encounterStart and not self:IsBossConfigurationLocked(a) and GambleDamageBets.RememberBossSessions then GambleDamageBets:RememberBossSessions(a) end
        if not encounterStart and (self:IsBossConfigurationLocked(a) or (InCombatLockdown and InCombatLockdown()) or GambleDamageRace:InCombat()) then
            self:QueueAutomaticBossStart(a)
            if not automatic and not a.rankStartCombatWarning then Print("Start queued. The bet will activate automatically after combat if all players remain ready and synced."); a.rankStartCombatWarning=true end
            return
        end
        a.rankStartCombatWarning=nil
        if a.mode=="BOSS_DAMAGE_SERIES" and not encounterStart then GambleDamageBets.knownSessions=GambleDamageBets:SessionIDs() end
    end
    a.rankStartQueued=nil
    if self.pendingAutomaticStarts then self.pendingAutomaticStarts[a.id]=nil end
    for key,bet in pairs(a.bets or {}) do
        if not GambleReadyCheck:IsReady(a,bet.bettor,SamePlayer) then
            if GambleBankSecurity then
                local ok=GambleBankSecurity:ExcludeParticipant(a.id,bet.bettor,bet.stake)
                if not ok then Print("Start blocked: refund reservation failed."); return end
            end
            state.payments[#state.payments+1]={name=bet.bettor,amount=bet.stake,reason="Excluded before start – Refund",wagerID=a.id}
            Send("BET_EXCLUDE",a.id,bet.bettor,bet.stake)
            a.bets[key]=nil; SetPaymentStatus(a,bet.bettor,"CANCELLED")
        end
    end
    for name,status in pairs(a.paymentStatus or {}) do if status~="PAID" then a.paymentStatus[name]=nil end end
    if a.mode=="DAMAGE_RACE" then self:StartDamageRace(); return end
    if a.mode=="BOSS_DAMAGE_SERIES" then a.rankPlaces=GambleDamageBets:Places(a) end
    if a.raidNight then a.raidPlaces=a.raidGame~="DAMAGE" and 1 or a.rankPlaces end
    a.awaitingStart=false; Send("BET_START",a.id,(a.rankSingleBoss or a.raidNight) and a.rankListRevision or a.bossChoiceRevision or "",a.rankPlaces or a.raidPlaces or ""); SaveSession()
    if a.mode=="BOSS_DAMAGE_SERIES" and not a.testMode then GambleDamageBets:ScanBossTargets(self) end
end
function Gamble:StartDamageRace()
    local a = state.active
    if not a or a.mode ~= "DAMAGE_RACE" or a.result or a.locked or a.setupPending or not SamePlayer(a.host, PlayerName()) then return end
    local attemptTime = GetTime()
    if a.damageStartRetryAt and attemptTime < a.damageStartRetryAt then return end
    if #PendingPaymentNames(a) > 0 then Print("Confirm all pending payments first."); return end
    if not self:CanStartDamageRace(a) then Print("At least two paid participants must be ready before starting Damage Race."); return end
    local seconds = a.damageDuration
    if not seconds then
        local minutes = tonumber(tostring(a.context):match("Duration: (%d+) minutes"))
        seconds = minutes and minutes * 60 or tonumber(tostring(a.context):match("Duration: (%d+) seconds"))
    end
    local ok, reason = GambleDamageRace:Start(a, seconds, function(wager, winners, amount, invalid, failureReason, totals)
        wager.rankResults={GambleDamageBets:Ranking(totals)}
        Gamble:SendDamageRanking(wager,1,wager.rankResults[1])
        Gamble:FinishRankDamage(wager,invalid,failureReason)
    end)
    if not ok then
        a.damageStartRetryAt = attemptTime + 5
        if a.damageStartFailure ~= reason then Print(reason); a.damageStartFailure = reason end
        return
    end
    a.damageStartRetryAt, a.damageStartFailure = nil, nil
    a.locked = true
    a.damageEndsAt = (GetServerTime and GetServerTime() or time()) + seconds
    a.awaitingStart = false
    Send("DMG_START", a.id, seconds, a.damageEndsAt)
    SaveSession(); self:Refresh()
end

function Gamble:CreateUI()
    local f = CreateFrame("Frame", "GambleMainFrame", UIParent, "BasicFrameTemplateWithInset")
    f:SetSize(520, 600); f:SetPoint("CENTER"); f:SetMovable(true); f:EnableMouse(true); f:RegisterForDrag("LeftButton")
    f:SetClampedToScreen(true);f:SetClampRectInsets(-44,0,0,0)
    f:Hide()
    f.TitleText:SetText("Gypsy Gamble - Betting Office")
    self.frame = f
    -- Keep the title draggable above every creation/detail overlay.
    local dragHandle=CreateFrame("Frame",nil,f)
    dragHandle:SetPoint("TOPLEFT",8,-2);dragHandle:SetPoint("TOPRIGHT",-30,-2);dragHandle:SetHeight(22)
    dragHandle:SetFrameLevel(f:GetFrameLevel()+100)
    dragHandle:EnableMouse(true);dragHandle:RegisterForDrag("LeftButton")
    dragHandle:SetScript("OnDragStart",function() f:StartMoving() end)
    dragHandle:SetScript("OnDragStop",function() f:StopMovingOrSizing() end)
    self.dragHandle=dragHandle
    if GambleUIStyle then GambleUIStyle:Window(f) end
    f:HookScript("OnHide", function() Gamble:DiscardBossPreview(state.active);Gamble:CloseAuxiliaryWindows() end)

    local settingsButton = CreateFrame("Button", nil, f, "LargeSideTabButtonTemplate")
    settingsButton:SetSize(44,52)
    local settingsIcon = settingsButton.Icon or settingsButton:CreateTexture(nil, "ARTWORK")
    settingsIcon:SetSize(27,27);settingsIcon:SetPoint("CENTER")
    settingsIcon:SetAtlas("mechagon-projects", false)
    if settingsButton.SetFillToInterior then settingsButton:SetFillToInterior(true) end
    settingsButton:SetScript("OnEnter", function(button)
        GameTooltip:SetOwner(button, "ANCHOR_RIGHT"); GameTooltip:SetText("Gamble Settings"); GameTooltip:Show()
    end)
    settingsButton:SetScript("OnLeave", function() GameTooltip:Hide() end)
    self.settingsButton = settingsButton

    settingsButton:SetPoint("TOPRIGHT",f,"TOPLEFT",-8,-188)

    local function MakeBettingTab(text)
        local tab = CreateFrame("Button", nil, f, "BackdropTemplate")
        tab:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
        tab:SetNormalFontObject("GameFontHighlight"); tab:SetHighlightFontObject("GameFontNormal")
        tab:SetText(text); tab:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
        return tab
    end
    local newTab = CreateFrame("Button",nil,f,"LargeSideTabButtonTemplate")
    if newTab.SetFillToInterior then newTab:SetFillToInterior(true) end
    newTab:SetSize(44,52);newTab:SetPoint("TOPRIGHT",f,"TOPLEFT",-8,-80)
    local newIcon=newTab.Icon or newTab:CreateTexture(nil,"ARTWORK");newIcon:SetSize(27,27);newIcon:SetPoint("CENTER",-2,3)
    newIcon:SetTexture("Interface\\Buttons\\UI-GroupLoot-Dice-Up");newIcon:SetVertexColor(1,.82,.15)
    local function BindSideClick(button,handler)
        if button.SetCustomOnMouseUpHandler then
            button:SetScript("OnClick",nil)
            button:SetCustomOnMouseUpHandler(function(_,mouseButton,upInside)
                if mouseButton=="LeftButton" and upInside then handler() end
            end)
        else
            button:SetScript("OnClick",handler)
        end
    end
    BindSideClick(newTab,function() Gamble:SelectBettingTab("NEW") end)
    newTab:SetScript("OnEnter",function(button) GameTooltip:SetOwner(button,"ANCHOR_LEFT");GameTooltip:SetText("New Bet",1,.82,0);GameTooltip:AddLine("Open the bet creation page.",1,1,1);GameTooltip:Show() end)
    newTab:SetScript("OnLeave",function() GameTooltip:Hide() end)
    if GambleUIStyle then GambleUIStyle:LeftSideTab(newTab);GambleUIStyle:LeftSideTab(settingsButton) end
    local function SideIcon(button,texture,atlas)
        if button.Icon then button.Icon:Hide() end
        local layer=CreateFrame("Frame",nil,button)
        layer:SetAllPoints(button);layer:SetFrameLevel(button:GetFrameLevel()+5)
        layer:EnableMouse(false);layer:EnableMouseWheel(false)
        local icon=layer:CreateTexture(nil,"OVERLAY")
        icon:SetSize(27,27);icon:SetPoint("CENTER",0,0)
        if atlas then icon:SetAtlas(texture,false) else icon:SetTexture(texture) end
    end
    SideIcon(newTab,"Interface\\Buttons\\UI-GroupLoot-Dice-Up")
    SideIcon(settingsButton,"mechagon-projects",true)
    local ratingButton=CreateFrame("Button",nil,f,"LargeSideTabButtonTemplate")
    ratingButton:SetSize(44,52);ratingButton:SetPoint("TOPRIGHT",f,"TOPLEFT",-8,-134)
    if ratingButton.SetFillToInterior then ratingButton:SetFillToInterior(true) end
    if GambleUIStyle then GambleUIStyle:LeftSideTab(ratingButton) end
    SideIcon(ratingButton,"Interface\\Icons\\Achievement_General")
    BindSideClick(ratingButton,function()
        Gamble:CloseBankPanel()
        if Gamble.settingsFrame then Gamble.settingsFrame:Hide() end
        if GambleRating then Gamble:RecordRating();GambleRating:Toggle(Gamble) end
    end)
    ratingButton:SetScript("OnEnter",function(button) GameTooltip:SetOwner(button,"ANCHOR_LEFT");GameTooltip:SetText("Rating");GameTooltip:Show() end)
    ratingButton:SetScript("OnLeave",function() GameTooltip:Hide() end)
    self.ratingButton=ratingButton
    local runningTab = MakeBettingTab("Active Bets")
    runningTab:SetHeight(20);runningTab:SetPoint("TOPLEFT",18,-66);runningTab:SetPoint("TOPRIGHT",-18,-66)
    local heading=runningTab:GetFontString();heading:ClearAllPoints();heading:SetPoint("LEFT",8,0);heading:SetPoint("RIGHT",-30,0);heading:SetJustifyH("LEFT")
    runningTab:SetScript("OnClick", function()
        Gamble:SelectBettingTab("RUNNING")
    end)
    self.newBetTab, self.runningBetsTab = newTab, runningTab
    local function SideHover(button)
        button:HookScript("OnEnter",function()
            button.gambleSideHovered=true;Gamble:RefreshSideSelection()
        end)
        button:HookScript("OnLeave",function()
            button.gambleSideHovered=false;Gamble:RefreshSideSelection()
        end)
    end
    SideHover(newTab);SideHover(settingsButton)
    SideHover(ratingButton)

    local activeBanner = CreateFrame("Button", nil, f, "BackdropTemplate")
    activeBanner:SetPoint("TOPLEFT", 18, -100); activeBanner:SetPoint("TOPRIGHT", -18, -100); activeBanner:SetHeight(62)
    activeBanner:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
    activeBanner:SetBackdropColor(.12, .09, .01, .96); activeBanner:SetBackdropBorderColor(1, .72, .05, 1)
    activeBanner:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    local bannerTitle = activeBanner:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    bannerTitle:SetPoint("TOPLEFT", 14, -10); bannerTitle:SetTextColor(1, .82, .12)
    local bannerLine1 = activeBanner:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    bannerLine1:SetPoint("TOPLEFT", 14, -32); bannerLine1:SetPoint("TOPRIGHT", -18, -32); bannerLine1:SetJustifyH("LEFT")
    local bannerLine2 = activeBanner:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    bannerLine2:SetPoint("TOPLEFT", 14, -47); bannerLine2:SetPoint("TOPRIGHT", -18, -47); bannerLine2:SetJustifyH("LEFT")
    activeBanner:SetScript("OnClick", function() Gamble:SelectBettingTab("RUNNING") end)
    activeBanner:Hide()
    self.activeBanner, self.activeBannerTitle, self.activeBannerLine1, self.activeBannerLine2 = activeBanner, bannerTitle, bannerLine1, bannerLine2
    local raidCheck=CreateFrame("CheckButton",nil,f,"UICheckButtonTemplate")
    raidCheck:SetSize(26,26)
    local raidLabel=raidCheck.Text or raidCheck:CreateFontString(nil,"OVERLAY","GameFontNormalSmall")
    raidLabel:SetText("Raid Night");raidLabel:SetPoint("LEFT",raidCheck,"RIGHT",3,0)
    raidCheck:SetScript("OnClick",function(button) Gamble:SetRaidNightEnabled(button:GetChecked() and true or false) end)
    raidCheck:SetScript("OnEnter",function(button)
        GameTooltip:SetOwner(button,"ANCHOR_RIGHT");GameTooltip:SetText("Raid Night",1,.82,.12)
        GameTooltip:AddLine(state.active and not state.active.setupPending and "The opened lobby's mode is fixed." or "Enable during setup. Available for Boss Damage Top 3, Who Dies First and Item Drop. Stake is charged per selected boss.",1,1,1,true)
        GameTooltip:Show()
    end)
    raidCheck:SetScript("OnLeave",function() GameTooltip:Hide() end)
    raidCheck:Hide();self.raidNightCheck=raidCheck

    local dropdown = CreateFrame("Frame", "GambleBetTypeDropdown", f, "UIDropDownMenuTemplate")
    dropdown:SetPoint("TOPLEFT", 5, -100); UIDropDownMenu_SetWidth(dropdown, 330)
    UIDropDownMenu_SetText(dropdown, "Select a bet type …")
    UIDropDownMenu_Initialize(dropdown, function(_, level) Gamble:BuildTypeDropdown(level) end)
    self.typeDropdown = dropdown
    local rankConfig=CreateFrame("Frame",nil,f);rankConfig:SetSize(132,26);rankConfig:SetPoint("TOPRIGHT",-18,-102)
    local rankLabel=rankConfig:CreateFontString(nil,"OVERLAY","GameFontNormalSmall");rankLabel:SetPoint("LEFT",0,0);rankLabel:SetText("Top players:")
    local rankBox=CreateFrame("EditBox",nil,rankConfig,"InputBoxTemplate");rankBox:SetSize(34,24);rankBox:SetPoint("RIGHT",-2,0);rankBox:SetAutoFocus(false);rankBox:SetNumeric(true);rankBox:SetMaxLetters(2);rankBox:SetText(tostring(state.rankTop or 3))
    rankBox:SetScript("OnTextChanged",function(box)
        if Gamble.updatingRankTop then return end
        local value=tonumber(box:GetText())
        Gamble.rankTopInvalid=not value or value~=floor(value) or value<1 or value>40
        if not Gamble.rankTopInvalid then Gamble:SetBossRankTop(value) else Gamble:Refresh() end
    end)
    rankBox:SetScript("OnEnterPressed",function(box) box:ClearFocus() end)
    rankConfig:Hide();self.rankTopFrame,self.rankTopBox=rankConfig,rankBox

    local instanceDropdown = CreateFrame("Frame", "GambleInstanceDropdown", f, "UIDropDownMenuTemplate")
    instanceDropdown:SetPoint("TOPLEFT", 5, -130); UIDropDownMenu_SetWidth(instanceDropdown, 330)
    UIDropDownMenu_SetText(instanceDropdown, "Instanz: automatisch / auswählen")
    UIDropDownMenu_Initialize(instanceDropdown, function(_, level, menuList) Gamble:BuildInstanceDropdown(level, menuList) end)
    instanceDropdown:Hide(); self.instanceDropdown = instanceDropdown
    f:HookScript("OnShow", function() Gamble:Refresh() end)

    local bossDropdown = CreateFrame("Frame", "GambleBossDropdown", f, "UIDropDownMenuTemplate")
    bossDropdown:SetPoint("TOPLEFT", 5, -130); UIDropDownMenu_SetWidth(bossDropdown, 330)
    UIDropDownMenu_SetText(bossDropdown, "Boss: auto-detect")
    UIDropDownMenu_Initialize(bossDropdown, function(_, level) Gamble:BuildBossDropdown(level) end)
    bossDropdown:Hide(); self.bossDropdown = bossDropdown

    local itemHint = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    itemHint:SetPoint("TOPLEFT", 18, -160); itemHint:SetText("Select a boss to see its loot list."); itemHint:Hide(); self.itemHint = itemHint

    local status = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    status:SetPoint("TOPLEFT", 18, -171); status:SetPoint("TOPRIGHT", -18, -171); status:SetJustifyH("LEFT"); status:SetText("No open bet")
    self.status = status
    local rules = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    rules:SetPoint("TOPLEFT", 22, -212); rules:SetPoint("TOPRIGHT", -22, -212); rules:SetJustifyH("LEFT"); rules:SetWordWrap(true); rules:Hide()
    self.rulesText = rules

    local hint = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    hint:SetPoint("TOPLEFT", 18, -198); hint:SetText("Choose a prediction (nearby players only):"); self.rosterHint = hint

    local previousBoss = MakeButton(f, 82, 22, "Back")
    previousBoss:SetPoint("TOPRIGHT", -112, -190)
    previousBoss:SetScript("OnClick", function()
        state.seriesStep = max(1, state.seriesStep - 1)
        local pick = state.seriesPicks[state.seriesStep]; state.selectedGUID = pick and pick.guid or nil; state.selectedName = pick and pick.name or nil
        Gamble:Refresh()
    end)
    previousBoss:Hide(); self.previousBossButton = previousBoss

    local nextBoss = MakeButton(f, 82, 22, "Next")
    nextBoss:SetPoint("TOPRIGHT", -22, -190)
    nextBoss:SetScript("OnClick", function()
        local bosses = state.active and IsBossSeries(state.active.mode) and state.active.bosses or state.bosses
        state.seriesStep = math.min(#bosses, state.seriesStep + 1)
        local pick = state.seriesPicks[state.seriesStep]; state.selectedGUID = pick and pick.guid or nil; state.selectedName = pick and pick.name or nil
        Gamble:Refresh()
    end)
    nextBoss:Hide(); self.nextBossButton = nextBoss
    local navigationBackground=CreateFrame("Frame",nil,f,"BackdropTemplate")
    navigationBackground:SetFrameLevel(f:GetFrameLevel())
    navigationBackground:SetPoint("TOPLEFT",18,-187);navigationBackground:SetPoint("TOPRIGHT",-18,-187);navigationBackground:SetHeight(28)
    navigationBackground:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",edgeSize=12,insets={left=3,right=3,top=3,bottom=3}})
    navigationBackground:SetBackdropColor(.09,.055,.022,1);navigationBackground:SetBackdropBorderColor(.3,.23,.13,1)
    navigationBackground:Hide();self.seriesNavigationBackground=navigationBackground
    local syncBosses=CreateFrame("Button",nil,f,"UIPanelButtonTemplate")
    syncBosses:SetSize(135,22);syncBosses:SetPoint("LEFT",navigationBackground,"LEFT",6,0)
    syncBosses:SetText("Sync Bosses")
    syncBosses:SetScript("OnClick",function()
        local wager=state.active
        if wager and Gamble:CommitBossPreview(wager) then return end
        if wager and wager.rankManualSyncNeeded and (wager.mode=="BOSS_DAMAGE_SERIES" or wager.raidNight or PrePullChoiceEditable(wager)) and SamePlayer(wager.host,PlayerName()) and (wager.awaitingStart~=false or PrePullChoiceEditable(wager)) and not wager.locked and not wager.result then
            wager.rankManualSyncNeeded=nil
            wager.rankListAcks={}
            if wager.mode=="BOSS_DAMAGE_SERIES" or wager.raidNight then Gamble:SendRankBossList(wager)
            else wager.bossChoiceAcks={};Gamble:SendBossChoiceSync(wager) end
            Gamble:Refresh()
        end
    end)
    syncBosses:Hide();self.rankSyncButton=syncBosses

    local scroll = CreateFrame("ScrollFrame", nil, f)
    scroll:SetPoint("TOPLEFT", 16, -219); scroll:SetSize(475, 146); self.rosterScroll = scroll
    local content = CreateFrame("Frame", nil, scroll); content:SetSize(450, 1); scroll:SetScrollChild(content)
    self.rosterContent, self.rosterButtons = content, {}
    if GambleUIStyle then GambleUIStyle:ScrollList(scroll,content) end

    local stakeBackground=CreateFrame("Frame",nil,f,"BackdropTemplate")
    stakeBackground:SetFrameLevel(f:GetFrameLevel())
    stakeBackground:SetPoint("TOPLEFT",18,-370);stakeBackground:SetPoint("TOPRIGHT",-18,-370);stakeBackground:SetHeight(44)
    stakeBackground:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",edgeSize=12,insets={left=3,right=3,top=3,bottom=3}})
    stakeBackground:SetBackdropColor(.09,.055,.022,1);stakeBackground:SetBackdropBorderColor(.3,.23,.13,1)
    stakeBackground:Hide();self.stakeBackground=stakeBackground
    self.goldBox = MakeMoneyBox(f, "Interface\\MoneyFrame\\UI-GoldIcon", 32)
    self.silverBox = MakeMoneyBox(f, "Interface\\MoneyFrame\\UI-SilverIcon", 122)
    self.copperBox = MakeMoneyBox(f, "Interface\\MoneyFrame\\UI-CopperIcon", 212)
    local function MoneyChanged()
        if Gamble.frame and Gamble.frame:IsShown() then Gamble:Refresh() end
    end
    self.goldBox:SetScript("OnTextChanged", MoneyChanged)
    self.silverBox:SetScript("OnTextChanged", MoneyChanged)
    self.copperBox:SetScript("OnTextChanged", MoneyChanged)

    local action = MakeButton(f, 170, 28, "Open Bet")
    action:SetPoint("TOPRIGHT", -28, -378); self.actionButton = action
    action:SetScript("OnClick", function() Gamble:PrimaryAction() end)
    action:HookScript("OnShow",function() Gamble:RefreshRaidNightOption() end)
    action:HookScript("OnHide",function() Gamble:RefreshRaidNightOption() end)

    local line = f:CreateTexture(nil, "ARTWORK"); line:SetColorTexture(.3, .3, .3, .7); line:SetHeight(1); line:SetPoint("TOPLEFT", 18, -422); line:SetPoint("TOPRIGHT", -18, -422); self.resultsLine = line
    local betsTitle = f:CreateFontString(nil, "OVERLAY", "GameFontNormal"); betsTitle:SetPoint("TOPLEFT", 18, -436); betsTitle:SetText("Stakes / Results"); self.betsTitle = betsTitle
    local betsText = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    betsText:SetPoint("TOPLEFT", 18, -458); betsText:SetPoint("TOPRIGHT", -18, -458); betsText:SetJustifyH("LEFT"); betsText:SetJustifyV("TOP"); betsText:SetWordWrap(true); betsText:Hide(); self.betsText = betsText
    self.seriesSummaryButtons = {}

    local detailsButton = MakeButton(f, 175, 24, "Show Payments")
    detailsButton:SetPoint("TOPRIGHT", -20, -134); detailsButton:Hide(); self.detailsButton = detailsButton

    local seriesReview = MakeButton(f, 220, 24, "Show Boss Picks")
    seriesReview:SetPoint("TOPRIGHT", -18, -452); seriesReview:Hide(); self.seriesReviewButton = seriesReview

    local seriesPopup = CreateFrame("Frame", "GambleSeriesTipsFrame", UIParent, "BasicFrameTemplateWithInset")
    seriesPopup:SetSize(360, 480); seriesPopup:SetPoint("TOPLEFT", f, "TOPRIGHT", 8, 0)
    seriesPopup:SetFrameStrata("DIALOG"); seriesPopup:SetClampedToScreen(true); seriesPopup:SetMovable(true); seriesPopup:EnableMouse(true)
    seriesPopup:RegisterForDrag("LeftButton"); seriesPopup:SetScript("OnDragStart", seriesPopup.StartMoving); seriesPopup:SetScript("OnDragStop", seriesPopup.StopMovingOrSizing)
    seriesPopup.TitleText:SetText("Gamble - Boss Picks")
    if GambleUIStyle then GambleUIStyle:Window(seriesPopup) end
    if seriesPopup.CloseButton then seriesPopup.CloseButton:Hide(); seriesPopup.CloseButton:Disable() end
    local seriesPopupHint = seriesPopup:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    seriesPopupHint:SetPoint("TOPLEFT", 18, -38); seriesPopupHint:SetPoint("TOPRIGHT", -18, -38); seriesPopupHint:SetJustifyH("LEFT")
    seriesPopupHint:SetText("Click a boss to view or change your prediction.")
    self.seriesPopupHint=seriesPopupHint
    if seriesPopup.CloseButton then seriesPopup.CloseButton:SetScript("OnClick",function() Gamble:CloseResultComparison() end) end
    local seriesPopupScroll = CreateFrame("ScrollFrame", nil, seriesPopup)
    seriesPopupScroll:SetPoint("TOPLEFT", 14, -62); seriesPopupScroll:SetPoint("BOTTOMRIGHT", -34, 16)
    self.seriesPopupScroll=seriesPopupScroll
    syncBosses:SetParent(seriesPopup);syncBosses:ClearAllPoints()
    syncBosses:SetPoint("BOTTOMRIGHT",-18,36)
    local activeBossCount=seriesPopup:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    activeBossCount:SetPoint("BOTTOMLEFT",18,42);activeBossCount:SetJustifyH("LEFT")
    activeBossCount:Hide();self.activeBossCount=activeBossCount
    local syncStatus=seriesPopup:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    syncStatus:SetPoint("BOTTOMLEFT",18,16);syncStatus:SetPoint("BOTTOMRIGHT",-18,16);syncStatus:SetJustifyH("LEFT")
    syncStatus:Hide();self.bossSyncStatus=syncStatus
    local seriesPopupContent = CreateFrame("Frame", nil, seriesPopupScroll); seriesPopupContent:SetSize(310, 1); seriesPopupScroll:SetScrollChild(seriesPopupContent)
    if GambleUIStyle then GambleUIStyle:ScrollList(seriesPopupScroll,seriesPopupContent) end
    seriesPopup:HookScript("OnHide",function() Gamble.resultComparison=nil;Gamble:DiscardBossPreview(state.active) end)
    seriesPopup:Hide()
    seriesReview:SetScript("OnClick", function()
        if seriesPopup:IsShown() then seriesPopup:Hide() else seriesPopup:Show(); seriesPopup:Raise(); Gamble:RefreshSeriesPopup() end
    end)
    f:HookScript("OnHide", function() seriesPopup:Hide() end)
    self.seriesPopup, self.seriesPopupContent, self.seriesPopupRows = seriesPopup, seriesPopupContent, {}

    local detailsPopup = CreateFrame("Frame", "GambleBetDetailsFrame", UIParent, "BasicFrameTemplateWithInset")
    detailsPopup:SetSize(390, 480); detailsPopup:SetPoint("TOPRIGHT", f, "TOPLEFT", -8, 0)
    detailsPopup:SetFrameStrata("DIALOG"); detailsPopup:SetClampedToScreen(true); detailsPopup:SetMovable(true); detailsPopup:EnableMouse(true)
    detailsPopup:RegisterForDrag("LeftButton"); detailsPopup:SetScript("OnDragStart", detailsPopup.StartMoving); detailsPopup:SetScript("OnDragStop", detailsPopup.StopMovingOrSizing)
    detailsPopup.TitleText:SetText("Gamble - Stakes / Results")
    local detailsScroll = CreateFrame("ScrollFrame", nil, detailsPopup, "UIPanelScrollFrameTemplate")
    detailsScroll:SetPoint("TOPLEFT", 16, -38); detailsScroll:SetPoint("BOTTOMRIGHT", -34, 16)
    local detailsContent = CreateFrame("Frame", nil, detailsScroll); detailsContent:SetSize(334, 1); detailsScroll:SetScrollChild(detailsContent)
    local detailsText = detailsContent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    detailsText:SetPoint("TOPLEFT", 4, -4); detailsText:SetPoint("TOPRIGHT", -4, -4); detailsText:SetJustifyH("LEFT"); detailsText:SetJustifyV("TOP"); detailsText:SetWordWrap(true)
    detailsPopup.autoOpened = {}; detailsPopup:Hide()
    detailsButton:SetScript("OnClick", function()
        if detailsPopup:IsShown() then
            detailsPopup:Hide(); detailsButton:SetText("Show Payments")
        else
            detailsPopup:Show(); detailsPopup:Raise(); detailsButton:SetText("Hide Payments"); Gamble:Refresh()
        end
    end)
    if detailsPopup.CloseButton then detailsPopup.CloseButton:SetScript("OnClick", function() detailsPopup:Hide(); detailsButton:SetText("Show Payments") end) end
    f:HookScript("OnHide", function() detailsPopup:Hide() end)
    self.detailsPopup, self.detailsContent, self.detailsText = detailsPopup, detailsContent, detailsText

    if GambleBankSecurity then GambleBankSecurity:AttachToMainUI(f) end

    local runningTitle = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    runningTitle:SetPoint("TOP", 0, -112); runningTitle:SetJustifyH("CENTER"); runningTitle:SetText("Active Bets")
    local nativeScroll=ScrollUtil and ScrollUtil.InitScrollFrameWithScrollBar
    local runningTemplate
    if not nativeScroll then runningTemplate="UIPanelScrollFrameTemplate" end
    local runningScroll = CreateFrame("ScrollFrame", nil, f, runningTemplate)
    runningScroll:SetPoint("TOPLEFT", 18, -112); runningScroll:SetPoint("BOTTOMRIGHT", -38, 54)
    local runningContent = CreateFrame("Frame", nil, runningScroll); runningContent:SetSize(450, 1); runningScroll:SetScrollChild(runningContent)
    if nativeScroll then
        local bar=CreateFrame("EventFrame",nil,f,"MinimalScrollBar")
        bar:SetPoint("TOPLEFT",runningScroll,"TOPRIGHT",8,-2)
        bar:SetPoint("BOTTOMLEFT",runningScroll,"BOTTOMRIGHT",8,2)
        ScrollUtil.InitScrollFrameWithScrollBar(runningScroll,bar)
        runningScroll:SetScript("OnUpdate",nil)
        runningScroll:HookScript("OnShow",function() bar:Show() end)
        runningScroll:HookScript("OnHide",function() bar:Hide() end)
        self.runningScrollBar=bar
    end
    self.runningWheel=function(_,delta)
        if not runningScroll:IsVisible() or not runningScroll:IsMouseOver() then return end
        local range=max(0,runningContent:GetHeight()-runningScroll:GetHeight())
        runningScroll:SetVerticalScroll(max(0,math.min(range,runningScroll:GetVerticalScroll()-delta*40)))
    end
    runningScroll:EnableMouseWheel(true);runningScroll:SetScript("OnMouseWheel",self.runningWheel)
    runningContent:EnableMouseWheel(true);runningContent:SetScript("OnMouseWheel",self.runningWheel)
    runningTitle:Hide(); runningScroll:Hide()
    self.runningTitle, self.runningScroll, self.runningContent, self.runningCards = runningTitle, runningScroll, runningContent, {}

    local pay = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    pay:SetSize(230, 24); pay:SetText("Next Payment")
    pay:SetPoint("BOTTOMLEFT", 18, 12); pay:SetScript("OnClick", function() Gamble:PayNext() end); self.payButton = pay
    local versionText = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    versionText:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -8, 2); versionText:SetText("Version " .. ADDON_VERSION); self.versionText = versionText
    local cancel = CreateFrame("Button", nil, f)
    cancel:SetSize(28, 28)
    local cancelIcon = cancel:CreateTexture(nil, "ARTWORK")
    cancelIcon:SetAllPoints(); cancelIcon:SetAtlas("128-RedButton-Delete", false)
    cancel:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    local cancelLabel = cancel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    cancel:SetFontString(cancelLabel); cancel:SetText("Cancel Bet"); cancelLabel:Hide()
    cancel:SetScript("OnEnter", function(button)
        GameTooltip:SetOwner(button, "ANCHOR_TOP")
        GameTooltip:SetText(button:GetText() or "Cancel Bet", 1, .82, .12)
        GameTooltip:AddLine("Shift-click: permanently remove this bet. Pending refunds remain payable.",1,1,1,true)
        GameTooltip:Show()
    end)
    cancel:SetScript("OnLeave", function() GameTooltip:Hide() end)
    cancel:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -18, 16); cancel:SetScript("OnClick", function()
        if IsShiftKeyDown and IsShiftKeyDown() then Gamble:RequestForceDelete() else Gamble:RequestCancel() end
    end); cancel:Hide(); self.cancelButton = cancel
    local leave=CreateFrame("Button",nil,f)
    leave:SetFrameLevel(f:GetFrameLevel()+120)
    leave:SetSize(28,28);leave:SetPoint("BOTTOMRIGHT",f,"BOTTOMRIGHT",-18,16)
    local leaveIcon=leave:CreateTexture(nil,"ARTWORK");leaveIcon:SetAllPoints();leaveIcon:SetAtlas("128-RedButton-Delete",false)
    leave:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square","ADD")
    leave:SetScript("OnClick",function(button) Gamble:HideClientWager(button.wager) end)
    leave:SetScript("OnEnter",function(button)
        GameTooltip:SetOwner(button,"ANCHOR_TOP");GameTooltip:SetText("Leave / hide bet")
        GameTooltip:AddLine("Remove this bet from your view. Existing stakes and payments are unchanged.",1,1,1,true);GameTooltip:Show()
    end)
    leave:SetScript("OnLeave",function() GameTooltip:Hide() end)
    leave:Hide();self.clientLeaveButton=leave
    local finishSeries = MakeButton(f, 110, 24, "Finish Series")
    finishSeries:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -56, 16)
    finishSeries:SetScript("OnClick", function() if state.active and state.active.raidNight then Gamble:FinishRaidNight(state.active) else FinalizeSeries() end end)
    finishSeries:Hide(); self.finishSeriesButton = finishSeries

    local winner = CreateFrame("Frame", "GambleWinnerFrame", UIParent, "BasicFrameTemplateWithInset")
    winner:SetSize(390, 205); winner:SetPoint("TOP", UIParent, "TOP", 0, -60)
    winner:SetFrameStrata("FULLSCREEN_DIALOG"); winner:SetClampedToScreen(true); winner:SetMovable(true); winner:EnableMouse(true)
    winner:RegisterForDrag("LeftButton"); winner:SetScript("OnDragStart", winner.StartMoving); winner:SetScript("OnDragStop", winner.StopMovingOrSizing)
    winner.TitleText:SetText("Gamble - Winner")
    local headline = winner:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    headline:SetPoint("TOP", 0, -45); headline:SetText("Winner")
    local winnerName = winner:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    winnerName:SetPoint("TOPLEFT", 18, -78); winnerName:SetPoint("TOPRIGHT", -18, -78); winnerName:SetJustifyH("CENTER")
    local winnerAmount = winner:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    winnerAmount:SetPoint("TOP", winnerName, "BOTTOM", 0, -12)
    local winnerTrade = CreateFrame("Button", nil, winner, "UIPanelButtonTemplate,InsecureActionButtonTemplate")
    winnerTrade:SetSize(250, 26); winnerTrade:SetPoint("BOTTOM", 0, 16); winnerTrade:SetText("Trade with Bank"); winnerTrade:Hide()
    winner:Hide()
    if winner.CloseButton then winner.CloseButton:SetScript("OnClick", function()
        winner.dismissedNoticeKey = winner.noticeKey
        GambleDB.dismissedWinnerNotices = GambleDB.dismissedWinnerNotices or {}
        if winner.noticeKey then GambleDB.dismissedWinnerNotices[winner.noticeKey] = true end
        winner:Hide()
    end) end
    self.winnerFrame, self.winnerHeadline, self.winnerName, self.winnerAmount, self.winnerTradeButton = winner, headline, winnerName, winnerAmount, winnerTrade
    GambleTradeAction:Attach(winnerTrade, function()
        local payment = winner.payment
        local grouped=payment and Gamble:GetGroupedPayment(payment.name)
        if grouped then return {name=grouped.name,prepare=function() state.pendingTrade=grouped; Print("Gesamtauszahlung: "..Money(grouped.amount).." an "..grouped.name..". Gold manuell eintragen und Handel bestätigen.") end} end
    end, Print)

    local escrow = CreateFrame("Frame", "GambleEscrowFrame", UIParent, "BasicFrameTemplateWithInset")
    escrow:SetSize(410, 230); escrow:SetPoint("TOP", UIParent, "TOP", 0, -60)
    escrow:SetFrameStrata("DIALOG"); escrow:SetClampedToScreen(true); escrow:SetMovable(true); escrow:EnableMouse(true)
    escrow:RegisterForDrag("LeftButton"); escrow:SetScript("OnDragStart", escrow.StartMoving); escrow:SetScript("OnDragStop", escrow.StopMovingOrSizing)
    escrow.TitleText:SetText("Gamble - Pay Stake")
    local escrowHint = escrow:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    escrowHint:SetPoint("TOPLEFT", 18, -44); escrowHint:SetPoint("TOPRIGHT", -18, -44); escrowHint:SetJustifyH("CENTER")
    escrowHint:SetText("Payment to the bank – enter gold manually:")
    local escrowBank = escrow:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    escrowBank:SetPoint("TOPLEFT", 18, -76); escrowBank:SetPoint("TOPRIGHT", -18, -76); escrowBank:SetJustifyH("CENTER")
    local escrowAmount = escrow:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    escrowAmount:SetPoint("TOP", escrowBank, "BOTTOM", 0, -12)
    local escrowRange = escrow:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    escrowRange:SetPoint("TOP", escrowAmount, "BOTTOM", 0, -12)
    local escrowTrade = CreateFrame("Button", nil, escrow, "UIPanelButtonTemplate,InsecureActionButtonTemplate")
    escrowTrade:SetSize(250, 28); escrowTrade:SetText("Target Bank")
    escrowTrade:SetPoint("BOTTOM", 0, 20)
    escrow:SetScript("OnUpdate", function(frame, elapsed)
        frame.rangeElapsed = (frame.rangeElapsed or 0) + elapsed
        if frame.rangeElapsed >= .25 then frame.rangeElapsed = 0; Gamble:RefreshEscrowPopup() end
    end)
    escrow:Hide()
    if escrow.CloseButton then escrow.CloseButton:SetScript("OnClick", function()
        escrow.dismissedRequestKey = escrow.requestKey
        escrow:Hide()
    end) end
    self.escrowFrame, self.escrowBank, self.escrowAmount, self.escrowRange, self.escrowTradeButton = escrow, escrowBank, escrowAmount, escrowRange, escrowTrade
    GambleTradeAction:Attach(escrowTrade, function()
        local request = state.pendingJoin
        if request then return { name = request.host } end
    end, Print)

    local settings = CreateFrame("Frame", "GambleSettingsFrame", UIParent, "BasicFrameTemplateWithInset")
    settings:SetSize(430,250); settings:SetPoint("CENTER"); settings:SetFrameStrata("DIALOG")
    settings:SetClampedToScreen(true); settings:SetMovable(true); settings:EnableMouse(true); settings:RegisterForDrag("LeftButton")
    settings:SetScript("OnDragStart", settings.StartMoving); settings:SetScript("OnDragStop", settings.StopMovingOrSizing)
    settings.TitleText:SetText("Gamble - Settings")
    local settingsTitle = settings:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    settingsTitle:SetPoint("TOP", 0, -48); settingsTitle:SetText("Notifications")
    local autoPopup = CreateFrame("CheckButton", "GambleAutoWagerPopupCheck", settings, "UICheckButtonTemplate")
    autoPopup:SetPoint("TOPLEFT", 25, -78); autoPopup:SetSize(26, 26)
    local autoPopupText = autoPopup.Text or _G[autoPopup:GetName() .. "Text"]
    if autoPopupText then
        autoPopupText:SetText("Automatically show invitations for new group bets")
        autoPopupText:SetWidth(350); autoPopupText:SetJustifyH("CENTER")
    end
    local settingsHint = settings:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    settingsHint:SetPoint("TOPLEFT", 22, -112); settingsHint:SetPoint("TOPRIGHT", -22, -112); settingsHint:SetJustifyH("CENTER")
    settingsHint:SetText("When disabled, new bets remain visible without opening  to invitation.")
    local testButton=MakeButton(settings,200,26,"Open Local Participant Test")
    testButton:SetPoint("BOTTOM",0,18)
    testButton:SetScript("OnClick",function() if GambleLocalTest then GambleLocalTest:Open(Gamble) end end)
    local resetProgress=MakeButton(settings,240,26,"Reset Instance Progress")
    resetProgress:SetPoint("BOTTOM",0,53)
    resetProgress:SetScript("OnClick",function() Gamble:ClearCreationInstanceProgress() end)
    resetProgress:SetScript("OnEnter",function(button)
        GameTooltip:SetOwner(button,"ANCHOR_RIGHT");GameTooltip:SetText("Reset Instance Progress",1,.82,.12)
        GameTooltip:AddLine("Reset saved boss kills for the selected/current instance in Gamble. New bets show all bosses again. Existing bets, payments and WoW raid lockouts stay unchanged.",1,1,1,true);GameTooltip:Show()
    end)
    resetProgress:SetScript("OnLeave",function() GameTooltip:Hide() end)
    self.resetInstanceProgressButton=resetProgress
    autoPopup:SetScript("OnClick", function(button)
        GambleDB.settings = GambleDB.settings or {}
        GambleDB.settings.autoWagerPopup = button:GetChecked() and true or false
    end)
    settings:SetScript("OnShow", function()
        Gamble:RefreshInstanceResetButton()
        settings:ClearAllPoints();settings:SetPoint("BOTTOMLEFT",f,"TOPLEFT",0,6)
        GambleDB.settings = GambleDB.settings or {}
        autoPopup:SetChecked(GambleDB.settings.autoWagerPopup ~= false)
        Gamble:RefreshSideSelection()
    end)
    settings:HookScript("OnHide",function() Gamble:RefreshSideSelection() end)
    settings:Hide(); self.settingsFrame = settings
    BindSideClick(settingsButton,function() if GambleRating and GambleRating.frame then GambleRating.frame:Hide() end;if settings:IsShown() then settings:Hide() else settings:Show(); settings:Raise() end end)

    local invite = CreateFrame("Frame", "GambleWagerInviteFrame", UIParent, "BasicFrameTemplateWithInset")
    invite:SetSize(430, 225); invite:SetPoint("CENTER", UIParent, "CENTER", 0, 120); invite:SetFrameStrata("DIALOG")
    invite:SetClampedToScreen(true); invite:SetMovable(true); invite:EnableMouse(true); invite:RegisterForDrag("LeftButton")
    invite:SetScript("OnDragStart", invite.StartMoving); invite:SetScript("OnDragStop", invite.StopMovingOrSizing)
    invite.TitleText:SetText("Gamble - New Bet")
    local inviteHost = invite:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    inviteHost:SetPoint("TOPLEFT", 18, -50); inviteHost:SetPoint("TOPRIGHT", -18, -50); inviteHost:SetJustifyH("CENTER")
    local inviteText = invite:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    inviteText:SetPoint("TOPLEFT", 24, -88); inviteText:SetPoint("TOPRIGHT", -24, -88); inviteText:SetJustifyH("CENTER"); inviteText:SetWordWrap(true)
    local joinButton = MakeButton(invite, 190, 28, "View Bet & Join")
    joinButton:SetPoint("BOTTOMLEFT", 20, 22)
    joinButton:SetScript("OnClick", function()
        if invite.wager and invite.wager.don then invite:Hide(); if GambleDON then GambleDON:ShowDetails() end; return end
        local wager = invite.wager
        invite:Hide(); Gamble.frame:Show(); Gamble.frame:Raise()
        if wager then Gamble:ShowWagerDetails(wager) end
    end)
    local declineButton = MakeButton(invite, 150, 28, "Maybe Later")
    declineButton:SetPoint("BOTTOMRIGHT", -20, 22); declineButton:SetScript("OnClick", function() invite:Hide() end)
    local inviteRules = invite:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    inviteRules:SetPoint("TOPLEFT", 24, -183); inviteRules:SetPoint("TOPRIGHT", -24, -183); inviteRules:SetJustifyH("LEFT"); inviteRules:SetWordWrap(true); inviteRules:Hide()
    local rulesToggle = CreateFrame("Button", nil, invite); rulesToggle:SetSize(28, 28); rulesToggle:SetPoint("TOPRIGHT", -24, -144)
    local rulesIcon = rulesToggle:CreateTexture(nil, "ARTWORK"); rulesIcon:SetAllPoints(); rulesIcon:SetAtlas("lorewalking-map-icon", false)
    rulesToggle:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    rulesToggle:SetScript("OnClick", function()
        local expanded = not inviteRules:IsShown()
        inviteRules:SetText(Gamble:GetRules(invite.wager and invite.wager.mode,invite.wager))
        inviteRules:SetShown(expanded)
        invite:SetHeight(expanded and (250 + inviteRules:GetStringHeight()) or 225)
    end)
    rulesToggle:SetScript("OnEnter", function(button) GameTooltip:SetOwner(button, "ANCHOR_RIGHT"); GameTooltip:SetText("Show / hide rules"); GameTooltip:Show() end)
    rulesToggle:SetScript("OnLeave", function() GameTooltip:Hide() end)
    invite:HookScript("OnHide", function() inviteRules:Hide(); invite:SetHeight(225) end)
    invite:Hide(); self.inviteFrame, self.inviteHost, self.inviteText = invite, inviteHost, inviteText
    self.inviteJoinButton=joinButton
end

function Gamble:ShowWagerInvite(sender, wager)
    if self:IsClientWagerHidden(wager) then return end
    if wager and wager.rematchOf and wager.rematchNoWinner then return end
    if not self.inviteFrame or not GambleDB.settings or GambleDB.settings.autoWagerPopup == false then return end
    local member = FindRosterByName(sender)
    local r, g, b = ClassColor(member and member.class)
    local color = string.format("|cff%02x%02x%02x", floor(r * 255), floor(g * 255), floor(b * 255))
    self.inviteFrame.TitleText:SetText("Gamble - New Bet")
    if self.inviteJoinButton then self.inviteJoinButton:SetText("View Bet & Join") end
    self.inviteHost:SetText(color .. DisplayName(sender) .. "|r opened a bet!")
    self.inviteText:SetText(WagerLabel(wager) .. "\nMinimum stake: " .. Money(wager.minimum) .. (wager.maxRounds and ("\nRounds: " .. wager.maxRounds) or "") .. "\n\nView the lobby and join?")
    if wager.raidNight then self.inviteText:SetText(WagerLabel(wager).."\n"..Money(wager.raidPerBoss or 0).." x "..#wager.bosses.." bosses = "..Money(wager.minimum).."\nBank: 10%; remaining 90% by correct predictions.\nView the lobby and join?") end
    self.inviteFrame.wager = wager
    self.inviteFrame:Show(); self.inviteFrame:Raise()
end
function Gamble:ShowNextRoundInvite(wager)
    if self:IsClientWagerHidden(wager) then return end
    if not self.inviteFrame or not wager or not wager.rematchNoWinner or wager.setupPending or wager.locked or wager.result or wager.testMode or SamePlayer(wager.host,PlayerName()) then return end
    local own=OwnBet(wager)
    local preset
    for _,bet in pairs(wager.rematchParticipants or {}) do if SamePlayer(bet.bettor,PlayerName()) then preset=bet;break end end
    if not own and not preset then return end
    local key=tostring(wager.rankSingleBoss and wager.rankListRevision or wager.bossChoiceRevision or 0)..":"..tostring(wager.bossName or "")
    wager.nextRoundNotices=wager.nextRoundNotices or {}
    if wager.nextRoundNotices[key] then return end
    wager.nextRoundNotices[key]=true
    self.inviteFrame.TitleText:SetText("Gamble - Next Bet Ready")
    self.inviteHost:SetText(DisplayName(wager.host).." opened the next round!")
    self.inviteText:SetText("No winner in the previous round.\nBoss: "..tostring(wager.bossName or "Next boss").."\n"..(own and "Your paid stake has been carried over." or "Your previous selection is prepared. Confirm your stake in the lobby.").."\nChoose your player and get ready.")
    if self.inviteJoinButton then self.inviteJoinButton:SetText("Choose Prediction") end
    self.inviteFrame.wager=wager;self.inviteFrame:Show();self.inviteFrame:Raise()
end

local function IsWinnerPayment(payment)
    return payment and (payment.reason == "Winnings" or payment.reason == "Series winnings" or payment.reason == "Item-Jackpot" or payment.reason == "LMS winnings")
end

local function WinnerEntries(a)
    local entries, payouts = {}, nil
    if not a or not a.result or a.result.void or a.result.itemMiss then return entries end
    if a.mode=="DAMAGE_RACE" and a.minimum==0 and a.result.rankedDamage then
        for name,score in pairs(a.rankScores or {}) do if score>0 and score==a.rankBest then entries[#entries+1]={name=name,amount=0} end end
        table.sort(entries,function(x,y) return x.name<y.name end);return entries
    end
    if a.result.rankedDamage then payouts = a.rankPayouts
    elseif a.result.lms then payouts = a.lmsPayouts
    elseif a.result.series then payouts = a.seriesPayouts
    elseif a.result.item then payouts = a.itemPayouts
    else local _, _, computed = ComputeResult(a.result.guid, a); payouts = computed end
    for name, amount in pairs(payouts or {}) do
        amount = tonumber(amount) or 0
        if amount > 0 then entries[#entries + 1] = { name = name, amount = amount } end
    end
    table.sort(entries, function(left, right) return left.name < right.name end)
    return entries
end

function Gamble:WagerWinnerText(a)
    local result=a and a.result
    if not result then return nil end
    if result.ambiguous then return "Result requires review" end
    if result.void or result.cancelled or result.noWinningBet or result.itemMiss then return "No winner" end
    local names,seen={},{}
    local function add(name)
        if name and name~="" and not seen[CanonicalPlayerName(name)] then seen[CanonicalPlayerName(name)]=true;names[#names+1]=DisplayName(name) end
    end
    if a.rps or a.don then add(result.name)
    elseif a.raidNight then
        for name,amount in pairs(a.rankPayouts or {}) do if amount>((a.raidRefunds or {})[name] or 0) and ((a.rankScores or {})[name] or 0)>0 then add(name) end end
    elseif result.encounterBet then
        for name,amount in pairs(a.encounterPayouts or {}) do if amount>0 then add(name) end end
    else for _,entry in ipairs(WinnerEntries(a)) do add(entry.name) end end
    table.sort(names)
    return #names>0 and ((#names==1 and "Winner: " or "Winners: ")..table.concat(names,", ")) or "No winner"
end
function Gamble:CanRematch(a)
    return a and SamePlayer(a.host,PlayerName()) and a.result and not a.result.cancelled and not a.result.ambiguous and (a.result.noWinningBet or #WinnerEntries(a)==0)
end
function Gamble:CarryRematchStakes(source,target)
    if target.rematchPayAgain then return false end
    if not SamePlayer(source.host,PlayerName()) or (state.tradeContext and state.tradeContext.direction=="payout" and not state.tradeContext.settled) then return end
    if GambleBankSecurity and not source.testMode then GambleBankSecurity:SyncFromRuntime(state.wagers,state.payments,PlayerName()) end
    local changed=false
    for _,bet in pairs(source.bets or {}) do
        local _,existing=FindBetKey(target,bet.bettor)
        if not existing and not SamePlayer(bet.bettor,source.host) and not (source.refundsRolledTo and source.refundsRolledTo[CanonicalPlayerName(bet.bettor)]) then
            local refundIndex
            for i,payment in ipairs(state.payments) do
                local reason=tostring(payment.reason or ""):lower()
                if payment.wagerID==source.id and SamePlayer(payment.name,bet.bettor) and payment.amount==bet.stake and (reason:find("refund",1,true) or reason:find("rück",1,true)) then refundIndex=i;break end
            end
            if refundIndex then
                local ok=true
                if GambleBankSecurity and not source.testMode then ok=GambleBankSecurity:RollRefundToWager(source.id,target.id,bet.bettor,bet.stake) end
                if ok then
                    local transferred={};for key,value in pairs(bet) do transferred[key]=value end
                    if bet.picks then transferred.picks={};for i,pick in ipairs(bet.picks) do transferred.picks[i]={guid=pick.guid,name=pick.name} end end
                    if target.rankRoundFresh then transferred.picks={{guid="RANK_PENDING",name="No prediction"}} end
                    target.bets[bet.bettor]=transferred;SetPaymentStatus(target,bet.bettor,"PAID")
                    target.readyStatus=target.readyStatus or {};target.readyStatus[bet.bettor]=false
                    source.refundsRolledTo=source.refundsRolledTo or {};source.refundsRolledTo[CanonicalPlayerName(bet.bettor)]=target.id
                    table.remove(state.payments,refundIndex)
                    changed=true
                end
            end
        end
    end
    return changed
end
function Gamble:ResetDamageRoundChoices(a)
    a.rankRoundFresh=true;a.readyStatus={};a.rankBossLocks={};a.rankResults={};a.seriesResults={};a.currentSeriesBoss=nil
    for _,list in ipairs({a.bets or {},a.rematchParticipants or {}}) do
        for _,bet in pairs(list) do bet.picks={{guid="RANK_PENDING",name="No prediction"}} end
    end
    GambleDamageBets.drafts[a.id..":1"]=nil
    GambleDamageBets.slots=GambleDamageBets.slots or {};GambleDamageBets.slots[a.id..":1"]=1
    if state.active==a then state.seriesPicks={{guid="RANK_PENDING",name="No prediction"}};state.selectedGUID=nil;state.selectedName=nil;state.seriesStep=1 end
end
function Gamble:ChooseDamageContinuation(a,boss)
    if not a or a.mode~="BOSS_DAMAGE_SERIES" or a.raidNight or not a.result or not SamePlayer(a.host,PlayerName()) or not boss then return end
    if self:IsBossUnavailable(a,boss) then Print("This boss is already defeated. Select a remaining boss.");return end
    StaticPopupDialogs.GAMBLE_DAMAGE_CONTINUE={
        text="Next boss: %s\nStake per player: %s\nCarry unpaid refunds, or ask everyone to pay again?\nPrevious winnings remain payable. Only available refund credit can be carried.",
        button1="Carry refunds",button2="Pay again",button3="Cancel",
        OnAccept=function(_,data) if data and data.wager.result then Gamble:RematchWager(data.wager,data.boss,false) end end,
        OnCancel=function(_,data,reason) if reason=="clicked" and data and data.wager.result then Gamble:RematchWager(data.wager,data.boss,true) end end,
        timeout=0,whileDead=true,hideOnEscape=true,preferredIndex=3,
    }
    StaticPopup_Show("GAMBLE_DAMAGE_CONTINUE",boss.name,Money(a.minimum),{wager=a,boss=boss})
end
function Gamble:RematchWager(a,nextBoss,payAgain)
    local nextRound=nextBoss and a and SamePlayer(a.host,PlayerName()) and (a.mode=="NEXT_BOSS" or a.mode=="LAST_MAN_STANDING" or a.mode=="BOSS_DAMAGE_SERIES") and a.result and not a.result.cancelled and not a.result.ambiguous
    if not nextRound and not self:CanRematch(a) then return end
    local existing=a.rematchID and FindWager(a.rematchID)
    if existing then
        if not existing.rematchPayAgain then self:CarryRematchStakes(a,existing) end
        if nextRound and not existing.locked and not existing.result then
            if existing.mode=="BOSS_DAMAGE_SERIES" then self:SelectDamageBoss(existing,nextBoss);self:ShowWagerDetails(existing);return existing end
            existing.bossName=nextBoss.name;existing.bossEncounterID=nextBoss.encounterID;existing.context="Selected boss: "..nextBoss.name
            existing.rankManualSyncNeeded=true;self:SendBossChoiceSync(existing)
        end
        AnnounceWager(existing);SaveSession();self:ShowWagerDetails(existing);return existing
    end
    local own=OwnBet(a)
    if not own then return end
    local function copy(value)
        if type(value)~="table" then return value end
        local out={};for key,item in pairs(value) do out[key]=copy(item) end;return out
    end
    local id=tostring(time()).."-rematch-"..math.random(1000,9999)
    if a.testMode and GambleLocalTest then GambleLocalTest:Register(id) end
    if not a.testMode and GambleBankSecurity then
        local ok,reason=GambleBankSecurity:RegisterWager(id,own.stake,own.stake)
        if not ok then Print("Rematch blocked: "..tostring(reason));return end
    end
    NewActive(id,a.host,a.minimum,nil,nil,own.stake,a.mode,a.bossName,a.context,a.bossEncounterID)
    local nextWager=state.active
    for _,key in ipairs({"snapshot","bosses","lootItems","instanceName","damageDuration","rankBossPool","rankBossExcluded","rankSingleBoss","rankTop","raidNight","raidGame","raidLootItems","raidPerBoss","raidPlaces","raidBankPercent","testPlayers","testMode","hadTestBots"}) do nextWager[key]=copy(a[key]) end
    nextWager.rematchParticipants=copy(a.bets);nextWager.rematchOf=a.id
    nextWager.rematchPayAgain=payAgain and true or nil
    nextWager.rematchNoWinner=self:CanRematch(a) and true or false
    if nextRound then nextWager.bossName=nextBoss.name;nextWager.bossEncounterID=nextBoss.encounterID;nextWager.context="Selected boss: "..nextBoss.name;nextWager.rankManualSyncNeeded=true end
    if nextRound and nextWager.mode=="BOSS_DAMAGE_SERIES" then nextWager.rankSingleBoss=true;nextWager.bosses={copy(nextBoss)} end
    nextWager.testDrafts={};nextWager.testChoices={}
    nextWager.bets[PlayerName()]=copy(own)
    for _,bet in pairs(a.bets) do
        SetPaymentStatus(nextWager,bet.bettor,SamePlayer(bet.bettor,a.host) and "PAID" or "PENDING")
        if a.testMode then nextWager.bets[bet.bettor]=copy(bet);SetPaymentStatus(nextWager,bet.bettor,"PAID") end
    end
    if not payAgain then self:CarryRematchStakes(a,nextWager) end
    if nextRound and nextWager.mode=="BOSS_DAMAGE_SERIES" then
        self:ResetDamageRoundChoices(nextWager)
    end
    a.rematchID=id
    AnnounceWager(nextWager);SaveSession();self:ShowWagerDetails(nextWager)
    Print(payAgain and "Next round opened. All participants must pay the same stake again. Previous payouts and refunds remain payable." or "Next round opened. Unpaid refunds were carried over as paid stakes; players without refund credit must pay again.")
    return nextWager
end

function Gamble:AddLocalTestPlayer()
    local t=GambleLocalTest
    if not t then return nil,"Local test module unavailable." end
    if self.uiTab=="DON_DETAIL" and GambleDON then
        local name,reason=GambleDON:AddManualTestPlayer()
        if name then t.kind="DON" end
        return name,reason
    elseif self.uiTab=="RPS_DETAIL" and GambleRPS then
        local name,reason=GambleRPS:AddManualTestPlayer()
        if name then t.kind="RPS" end
        return name,reason
    end
    local a=state.active
    if not a or not SamePlayer(a.host,PlayerName()) or a.locked or a.result or a.awaitingStart==false then return nil,"Open your own unstarted wager first." end
    if not a.testMode then
        for _,bet in pairs(a.bets or {}) do if not SamePlayer(bet.bettor,PlayerName()) then return nil,"Use a host-only lobby for local testing; real participants are already present." end end
        local function copy(value)
            if type(value)~="table" then return value end
            local out={};for k,v in pairs(value) do out[k]=copy(v) end;return out
        end
        t:Unrated(a)
        a=copy(a);a.id="GAMBLE-LOCAL-TEST-"..time().."-"..math.random(1000,9999)
        a.testMode=true;a.testPlayers={};a.testDrafts={};a.testChoices={}
        a.readyStatus={};a.createdAt=time()
        t:Register(a.id);t:GuardBank()
        state.wagers[#state.wagers+1]=a;state.active=a;self.detailWagerID=a.id;self.uiTab="DETAIL"
    end
    a.testPlayers=a.testPlayers or {};a.testDrafts=a.testDrafts or {};a.testChoices=a.testChoices or {}
    local count=0;for _ in pairs(a.snapshot) do count=count+1 end
    if count>=40 then return nil,"The local test already has 40 selectable players." end
    local name,class=t:NewIdentity(a.snapshot)
    if not name then return nil,"No unused local bot names remain." end
    a.testSequence=(a.testSequence or #a.testPlayers)+1
    local i=a.testSequence
    local fake={name=name,guid="Player-LOCALTEST-"..i,unit="localtest"..i,class=class,online=true,level=60,localTest=true}
    a.testPlayers[#a.testPlayers+1]=fake;a.snapshot[fake.guid]={name=fake.name,class=fake.class,online=true,level=60,localTest=true}
    local picks={}
    if IsBossSeries(a.mode) then for index=1,#a.bosses do picks[index]={guid="RANK_PENDING",name="No prediction"} end end
    a.bets[fake.name]={bettor=fake.name,stake=a.minimum,picks=IsBossSeries(a.mode) and picks or nil}
    SetPaymentStatus(a,fake.name,"PAID")
    a.readyStatus=a.readyStatus or {};a.readyStatus[fake.name]=false
    t:Unrated(a)
    t.kind="MAIN";t.wagerID=a.id
    SaveSession();self:Refresh();return fake.name
end
function Gamble:RemoveLocalTestPlayer(name)
    local t=GambleLocalTest
    if t.kind=="DON" and GambleDON then return GambleDON:RemoveManualTestPlayer(name)
    elseif t.kind=="RPS" and GambleRPS then return GambleRPS:RemoveManualTestPlayer(name) end
    local a=FindWager(t.wagerID)
    if not a or not a.testMode then return false end
    local fake
    for i,p in ipairs(a.testPlayers or {}) do if p.name==name then fake=p;table.remove(a.testPlayers,i);break end end
    if not fake then return false end
    t:Unrated(a)
    local function uses(token)
        if token==fake.guid then return true end
        for _,guid in ipairs(GambleDamageBets:Decode(token)) do if guid==fake.guid then return true end end
        return false
    end
    a.snapshot[fake.guid]=nil
    if a.rankRoster then a.rankRoster[fake.guid]=nil end
    for key,bet in pairs(a.bets) do
        if bet.bettor==name then a.bets[key]=nil
        elseif uses(bet.targetGUID) then bet.targetGUID=nil;bet.targetName="Choose again"
        else for index,pick in pairs(bet.picks or {}) do if uses(pick.guid) then bet.picks[index]=nil end end end
    end
    for key in pairs(a.paymentStatus or {}) do if SamePlayer(key,name) then a.paymentStatus[key]=nil end end
    a.readyStatus={};a.testDrafts={};a.testChoices={}
    if uses(state.selectedGUID) then state.selectedGUID=nil;state.selectedName=nil end
    for index,pick in pairs(state.seriesPicks) do if uses(pick.guid) then state.seriesPicks[index]=nil end end
    for i=#state.payments,1,-1 do if state.payments[i].wagerID==a.id and SamePlayer(state.payments[i].name,name) then table.remove(state.payments,i) end end
    SaveSession();self:Refresh();return true
end

function Gamble:CycleLocalTestPlayer(current,delta)
    local t=GambleLocalTest
    local list={}
    if t.kind=="DON" and GambleDON then list=GambleDON:GetManualTestPlayers()
    elseif t.kind=="RPS" and GambleRPS then list=GambleRPS:GetManualTestPlayers()
    else local a=FindWager(t.wagerID);for _,p in ipairs(a and a.testPlayers or {}) do list[#list+1]=p.name end end
    if #list==0 then return end
    local index=1;for i,name in ipairs(list) do if name==current then index=i end end
    return list[((index-1+delta)%#list)+1]
end
function Gamble:GetLocalTestView(name)
    local t=GambleLocalTest
    if t.kind=="DON" and GambleDON then return GambleDON:GetManualTestView(name)
    elseif t.kind=="RPS" and GambleRPS then return GambleRPS:GetManualTestView(name) end
    local a=FindWager(t.wagerID)
    if not a or not a.testMode or not name then return end
    local bet;for _,entry in pairs(a.bets) do if entry.bettor==name then bet=entry end end
    local options={}
    if a.raidGame=="LOOT" then self:PrepareRaidLoot(a);for _,item in ipairs(a.raidLootItems[state.seriesStep] or {}) do options[#options+1]={guid="ITEM:"..item.id,name=item.link or item.name} end
    elseif a.mode=="ITEM_DROP" then for _,item in ipairs(a.lootItems or state.lootItems) do options[#options+1]={guid="ITEM:"..item.id,name=item.link or item.name} end
    elseif IsEncounterBetMode(a.mode) then for _,option in ipairs(GambleEncounterTracker:GetOptions(a.mode)) do options[#options+1]={guid="OPT:"..option.key,name=option.label} end
    else
        local fakeGUIDs={};for _,p in ipairs(a.testPlayers or {}) do fakeGUIDs[p.guid]=true end
        for guid,p in pairs(a.snapshot) do options[#options+1]={guid=guid,name=p.name,class=p.class,localTest=p.localTest or fakeGUIDs[guid]} end
        table.sort(options,function(x,y) return x.name<y.name end)
    end
    local class
    for _,p in ipairs(a.testPlayers or {}) do if p.name==name then class=p.class end end
    local choiceKey=IsBossSeries(a.mode) and (name..":"..state.seriesStep) or name
    local pick=(a.testChoices or {})[choiceKey]
    local stored=bet and bet.picks and bet.picks[state.seriesStep]
    local prediction=pick and pick.name or bet and bet.targetName or "not selected"
    if a.mode=="BOSS_DAMAGE_SERIES" then
        local names={}
        for place,guid in ipairs(GambleDamageBets:Decode(pick and pick.guid or stored and stored.guid)) do names[#names+1]=place..". "..((a.snapshot[guid] or {}).name or guid) end
        prediction=#names>0 and table.concat(names," / ") or "not selected"
    end
    local ready=GambleReadyCheck:IsReady(a,name,SamePlayer)
    local locked=a.locked or a.awaitingStart==false or a.result~=nil
    if a.raidNight then locked=a.result~=nil or a.currentSeriesBoss==state.seriesStep or a.seriesResults[state.seriesStep]~=nil or (a.rankResults or {})[state.seriesStep]~=nil end
    return {player=name,class=class,title=WagerLabel(a),mode=a.mode,series=IsBossSeries(a.mode),status=a.result and ("Result: "..a.result.name) or (a.awaitingStart~=false and "LOBBY" or "RUNNING"),locked=locked,ready=ready,cancel=a.cancelVote~=nil,
        detail=(a.bosses and a.bosses[state.seriesStep] and (a.bosses[state.seriesStep].name.."\n") or "").."Your prediction: "..prediction.."\nStake: "..Money(a.minimum).." · "..(bet and "PAID (simulated)" or "not joined"),options=options}
end
function Gamble:LocalTestAction(name,action,option)
    local t=GambleLocalTest
    if t.kind=="DON" and GambleDON then return GambleDON:ManualTestAction(name,action,option)
    elseif t.kind=="RPS" and GambleRPS then return GambleRPS:ManualTestAction(name,action,option) end
    local a=FindWager(t.wagerID)
    if not a or not a.testMode or not name then return end
    local fake;for _,p in ipairs(a.testPlayers or {}) do if p.name==name then fake=p end end
    if not fake then return end
    state.active=a;self.uiTab="DETAIL";self.detailWagerID=a.id
    local choiceKey=IsBossSeries(a.mode) and (name..":"..state.seriesStep) or name
    local editable=not a.locked and not a.result and a.awaitingStart~=false
    if a.raidNight then editable=not a.result and a.currentSeriesBoss~=state.seriesStep and not a.seriesResults[state.seriesStep] and not (a.rankResults or {})[state.seriesStep] end
    if action=="boss" and IsBossSeries(a.mode) then
        state.seriesStep=math.max(1,math.min(#a.bosses,state.seriesStep+(tonumber(option) or 0)))
    elseif action=="settle" then
        for i=#state.payments,1,-1 do if state.payments[i].wagerID==a.id then table.remove(state.payments,i) end end
    elseif action=="choose" and editable then
        local pick=option
        if GambleDamageBets:IsMode(a.mode) then
            local key=name..":"..state.seriesStep
            local draft=a.testDrafts[key] or {};a.testDrafts[key]=draft
            for i=#draft,1,-1 do if draft[i]==option.guid then table.remove(draft,i) end end
            if #draft>=GambleDamageBets:Places(a) then wipe(draft) end
            draft[#draft+1]=option.guid
            pick={guid="RANK:"..table.concat(draft,","),name="Top "..#draft}
        end
        a.testChoices[choiceKey]=pick
        if a.mode=="BOSS_DAMAGE_SERIES" and GambleDamageBets:Valid(a,pick.guid) then
            self:ApplyBossRankPick(a,name,state.seriesStep,pick.guid)
            a.readyStatus[name]=false
        end
    elseif action=="submit" and editable then
        local pick=a.testChoices[choiceKey]
        if not pick then return end
        local accepted
        if IsBossSeries(a.mode) then
            local existing
            for _,b in pairs(a.bets) do if b.bettor==name then existing=b end end
            a.testSeriesDrafts=a.testSeriesDrafts or {}
            local picks=existing and existing.picks or a.testSeriesDrafts[name] or {}
            a.testSeriesDrafts[name]=picks
            picks[state.seriesStep]={guid=pick.guid,name=pick.name}
            accepted=AddSeriesBet(name,picks,a.minimum)
        else accepted=AddBet(name,pick.guid,pick.name,a.minimum) end
        if accepted then SetPaymentStatus(a,name,"PAID");a.readyStatus[name]=false end
    elseif action=="ready" then
        if a.cancelVote and a.cancelVote.voters[name]==false then
            a.cancelVote.voters[name]=true;a.cancelVote.accepted=a.cancelVote.accepted+1
            if a.cancelVote.accepted>=a.cancelVote.required then FinalizeCancel(false) end
        else GambleReadyCheck:Set(a,name,not GambleReadyCheck:IsReady(a,name,SamePlayer),SamePlayer) end
    elseif action=="result" and not a.result then
        local pick=a.testChoices[choiceKey];if not pick then return end
        a.awaitingStart=false;a.locked=true
        if a.mode=="ITEM_DROP" then FinalizeItemDrop(tonumber(pick.guid:match("ITEM:(%d+)")),true)
        elseif a.mode=="LAST_MAN_STANDING" then FinalizeLMS({pick.guid},false,true)
        elseif IsEncounterBetMode(a.mode) then FinalizeEncounterBet(a,pick.guid,"Simulated result",0,pick.name,0,true)
        elseif GambleDamageBets:IsMode(a.mode) then
            local ranking={};for i,guid in ipairs(GambleDamageBets:Decode(pick.guid)) do ranking[i]={[guid]=true} end
            if a.mode=="DAMAGE_RACE" then a.rankResults={[1]=ranking};self:FinishRankDamage(a,false,nil,false)
            else self:RecordBossDamage(a,state.seriesStep,ranking) end
        elseif a.mode=="BOSS_SERIES" then a.seriesResults[state.seriesStep]={guid=pick.guid,name=pick.name};if SeriesComplete(a) then FinalizeSeries() end
        else Resolve(pick.guid,pick.name,true) end
    end
    SaveSession();self:Refresh()
end

function Gamble:RecordRating()
    if not GambleRating then return end
    for _,wager in ipairs(state.wagers or {}) do
        if #(wager.testPlayers or {})>0 then wager.hadTestBots=true end
        local payouts={}
        if wager.result then
            if wager.result.encounterBet then payouts=wager.encounterPayouts or {}
            else for _,entry in ipairs(WinnerEntries(wager)) do payouts[entry.name]=entry.amount end end
        end
        local result=wager.result
        local won
        if wager.mode=="DAMAGE_RACE" and wager.minimum==0 and result and result.rankedDamage then
            local own=OwnBet(wager);local score=own and (wager.rankScores or {})[own.bettor] or 0
            won=score>0 and score==wager.rankBest
        end
        GambleRating:Observe(wager.id,wager.mode,wager.host,wager.bets,result~=nil,result and (result.void or result.cancelled or result.noWinningBet or result.ambiguous),payouts,wager.hadTestBots or wager.testBot or wager.testMode,won)
    end
    if GambleRating.frame and GambleRating.frame:IsShown() then GambleRating:Refresh() end
end

local function WinnerWager()
    if state.active and not state.active.result then return nil end
    if state.active and state.active.result and not state.active.result.void and not state.active.result.itemMiss then return state.active end
    for index = #state.wagers, 1, -1 do
        local wager = state.wagers[index]
        if wager.result and not wager.result.void and not wager.result.itemMiss then return wager end
    end
end

function Gamble:NotifyBossChoicesChanged(a,key)
    if self:IsClientWagerHidden(a) then return end
    if not a or a.testMode or a.result or SamePlayer(a.host,PlayerName()) or not OwnBet(a) then return end
    a.bossChoiceNotices=a.bossChoiceNotices or {}
    if a.bossChoiceNotices[key] then return end
    a.bossChoiceNotices[key]=true;self.bossChoiceNotice=a
    self:RefreshBossChoiceNotice()
end
function Gamble:RefreshBossChoiceNotice()
    local a=self.bossChoiceNotice
    if self:IsClientWagerHidden(a) then self.bossChoiceNotice=nil;return end
    if not a or (InCombatLockdown and InCombatLockdown()) then return end
    self.bossChoiceNotice=nil
    if a.result then return end
    local instruction=(a.mode=="BOSS_DAMAGE_SERIES" or a.raidGame=="DAMAGE") and "Choose the player rankings for the updated boss selection, then get ready again." or (a.mode=="ITEM_DROP" or a.raidGame=="LOOT") and "Choose your item prediction for the updated boss selection, then get ready again." or "Choose your player prediction for the updated boss selection, then get ready again."
    StaticPopupDialogs.GAMBLE_BOSS_CHOICES_CHANGED={text="%s updated the bosses.\n%s",button1="Choose Prediction",button2="Later",timeout=0,whileDead=true,hideOnEscape=true,preferredIndex=3,
        OnAccept=function(_,data) if data and not data.result then Gamble:ShowWagerDetails(data) end end}
    StaticPopup_Show("GAMBLE_BOSS_CHOICES_CHANGED",DisplayName(a.host),instruction,a)
end
function Gamble:RefreshWinnerPopup()
    if not self.winnerFrame then return end
    if state.tradeContext and state.tradeContext.direction ~= "payout" then self.winnerFrame:Hide(); return end
    if InCombatLockdown and InCombatLockdown() then return end
    local damageNotice = self.damageResultNotice
    if damageNotice then
        self.damageResultNotice = nil
        self.winnerFrame.payment = nil
        self.winnerFrame.finalWagerID = damageNotice.id
        self.winnerFrame.noticeKey = (damageNotice.winner and "DAMAGE_WINNER:" or "DAMAGE_REFUND:") .. damageNotice.id
        self.winnerFrame.TitleText:SetText(damageNotice.raidNight and "Gamble - Raid Night Results" or "Gamble - Damage Race Result")
        self.winnerHeadline:SetText(damageNotice.headline)
        self.winnerName:SetText(damageNotice.detail)
        self.winnerAmount:SetText(damageNotice.topDamage .. (damageNotice.winner and "" or "\nAll stakes will be refunded."))
        self.winnerTradeButton:Hide()
        self.winnerFrame:Show(); self.winnerFrame:Raise()
        return
    end
    if state.active and state.active.result and (state.active.result.void or state.active.result.itemMiss) then
        if self.winnerFrame.finalWagerID == state.active.id then return end
        self.winnerFrame:Hide()
        return
    end
    local payment
    for _, queued in ipairs(state.payments) do
        if IsWinnerPayment(queued) then payment = queued; break end
    end
    local wager = WinnerWager()
    if self.winnerFrame.finalWagerID and wager and self.winnerFrame.finalWagerID == wager.id then return end
    if wager and not SamePlayer(wager.host, PlayerName()) and not OwnBet(wager) then
        self.winnerFrame:Hide()
        return
    end
    local entries = WinnerEntries(wager)
    local entry = payment or entries[1]
    if not entry then
        self.winnerFrame.payment = nil
        self.winnerFrame:Hide()
        return
    end
    local noticeKey
    if payment then
        noticeKey = "PAYMENT:" .. tostring(payment.wagerID or "") .. ":" .. tostring(payment.name) .. ":" .. tostring(payment.amount) .. ":" .. tostring(payment.reason or "")
    elseif wager then noticeKey = "RESULT:" .. wager.id .. ":" .. tostring(entry.name) .. ":" .. tostring(entry.amount) end
    local isNew = self.winnerFrame.noticeKey ~= noticeKey
    self.winnerFrame.noticeKey = noticeKey
    self.winnerFrame.payment = payment
    self.winnerFrame.TitleText:SetText("Gamble - Winner")
    self.winnerHeadline:SetText("Winner")
    if wager and wager.result and (wager.result.series or wager.result.rankedDamage) and #entries > 1 then
        local names, amounts = {}, {}
        for _, winner in ipairs(entries) do
            names[#names + 1] = DisplayName(winner.name)
            amounts[#amounts + 1] = DisplayName(winner.name) .. ": " .. Money(winner.amount)
        end
        self.winnerName:SetText(table.concat(names, ", "))
        self.winnerAmount:SetText(table.concat(amounts, "\n"))
    else
        self.winnerName:SetText(entry.name or "?")
        self.winnerAmount:SetText("Winnings: " .. Money(entry.amount))
    end
    if wager and wager.result.rankedDamage then self.winnerHeadline:SetText("Winner — "..(wager.rankBest or 0).." points") end
    GambleTradeAction:Prepare(self.winnerTradeButton)
    GambleDB.dismissedWinnerNotices = GambleDB.dismissedWinnerNotices or {}
    if state.restoringSession then
        GambleDB.dismissedWinnerNotices[noticeKey] = true
        self.winnerFrame.dismissedNoticeKey = noticeKey
    elseif isNew and self.winnerFrame.dismissedNoticeKey ~= noticeKey and not GambleDB.dismissedWinnerNotices[noticeKey] then
        GambleDB.dismissedWinnerNotices[noticeKey] = true
        self.winnerFrame.finalWagerID = nil; self.winnerFrame:Show(); self.winnerFrame:Raise()
    end
end

function Gamble:ShowWinnerAnnouncement(name, amount, wagerID)
    if not self.winnerFrame then return end
    local completed=FindWager(wagerID)
    if not completed or not completed.result or completed.result.void then return end
    self.winnerFrame.payment = nil
    self.winnerFrame.noticeKey = "PAID:" .. tostring(wagerID or "") .. ":" .. tostring(name) .. ":" .. tostring(amount)
    self.winnerFrame.finalWagerID = wagerID
    self.winnerFrame.TitleText:SetText("Gamble - Winner")
    self.winnerHeadline:SetText("Winner")
    self.winnerName:SetText(name or "?")
    self.winnerAmount:SetText("Winnings paid: " .. Money(amount))
    self.winnerTradeButton:Hide()
    GambleDB.dismissedWinnerNotices = GambleDB.dismissedWinnerNotices or {}
    if self.winnerFrame.dismissedNoticeKey ~= self.winnerFrame.noticeKey and not GambleDB.dismissedWinnerNotices[self.winnerFrame.noticeKey] then
        GambleDB.dismissedWinnerNotices[self.winnerFrame.noticeKey] = true
        self.winnerFrame:Show(); self.winnerFrame:Raise()
    end
end

function Gamble:ShowRefundAnnouncement(bank, amount, wagerID)
    if not self.winnerFrame then return end
    self.winnerFrame.payment = nil
    self.winnerFrame.noticeKey = "REFUND:" .. tostring(wagerID or "") .. ":" .. tostring(bank) .. ":" .. tostring(amount)
    self.winnerFrame.finalWagerID = wagerID
    self.winnerFrame.TitleText:SetText("Gamble - Refund")
    self.winnerHeadline:SetText("Bet cancelled")
    self.winnerName:SetText("Trade with the bank: " .. tostring(bank or "?"))
    self.winnerAmount:SetText("Your refund: " .. Money(amount) .. "\nOpen a trade with the bank.")
    GambleTradeAction:Prepare(self.winnerTradeButton)
    GambleDB.dismissedWinnerNotices = GambleDB.dismissedWinnerNotices or {}
    if self.winnerFrame.dismissedNoticeKey ~= self.winnerFrame.noticeKey and not GambleDB.dismissedWinnerNotices[self.winnerFrame.noticeKey] then
        GambleDB.dismissedWinnerNotices[self.winnerFrame.noticeKey] = true
        self.winnerFrame:Show(); self.winnerFrame:Raise()
    end
end

function Gamble:RefreshVersionLabel()
    if not self.versionText then return end
    local newest, peers = nil, 0
    for player, version in pairs(state.knownVersions) do
        if not SamePlayer(player, PlayerName()) then
            peers = peers + 1
            if not newest or IsNewerVersion(version, newest) then newest = version end
        end
    end
    if newest and IsNewerVersion(newest, ADDON_VERSION) then
        self.versionText:SetText("|cffff5555Version " .. ADDON_VERSION .. " – Update to " .. newest .. " available|r")
    elseif IsInGroup() and peers == 0 then
        self.versionText:SetText("|cffffd45aVersion " .. ADDON_VERSION .. " – no other Gamble client detected|r")
    else
        self.versionText:SetText("|cff55ff55Version " .. ADDON_VERSION .. " – up to date|r")
    end
end

local function TradeRange(name)
    local member = FindRosterByName(name)
    if not member then return false, nil end
    local inRange = false
    if CheckInteractDistance then
        local ok, result = pcall(CheckInteractDistance, member.unit, 2)
        inRange = ok and CanRead(result) and result and true or false
    end
    local distance
    if UnitDistanceSquared then
        local ok, squared = pcall(UnitDistanceSquared, member.unit)
        if ok and CanRead(squared) and type(squared) == "number" and squared >= 0 then distance = math.sqrt(squared) end
    end
    return inRange, distance
end

function Gamble:RefreshEscrowPopup()
    if not self.escrowFrame then return end
    if InCombatLockdown and InCombatLockdown() then
        if self.escrowFrame:IsShown() then self.escrowRange:SetText("|cffff5555Trading is unavailable in combat.|r") end
        return
    end
    local request = state.pendingJoin
    if not request or (state.active and SamePlayer(state.active.host, PlayerName())) then self.escrowFrame:Hide(); return end
    local requestKey = tostring(request.id) .. ":" .. tostring(request.host) .. ":" .. tostring(request.stake) .. ":" .. tostring(request.totalStake)
    self.escrowFrame.requestKey = requestKey
    if self.escrowFrame.dismissedRequestKey == requestKey then return end
    self.escrowBank:SetText(request.host or "?")
    self.escrowAmount:SetText("Stake: " .. Money(request.stake))
    local inRange, distance = TradeRange(request.host)
    local member = FindRosterByName(request.host)
    if InCombatLockdown and InCombatLockdown() then
        self.escrowRange:SetText("|cffff5555Trading is unavailable in combat.|r"); self.escrowTradeButton:Disable()
    elseif inRange then
        self.escrowRange:SetText((distance and string.format("|cff55ff55Within trade range (approx. %.1f m). Click below to trade.|r", distance)) or "|cff55ff55Within trade range. Click below to trade.|r")
        self.escrowTradeButton:Enable()
    elseif member and not distance then
        self.escrowRange:SetText("|cffffd45aRange unknown. Move closer to the bank.|r")
        self.escrowTradeButton:Enable()
    else
        self.escrowRange:SetText((distance and string.format("|cffff7777Too far away (approx. %.1f m) – move closer to the bank.|r", distance)) or "|cffff7777Too far away – move closer to the bank.|r")
        self.escrowTradeButton:Disable()
    end
    GambleTradeAction:Prepare(self.escrowTradeButton)
    if not self.escrowFrame:IsShown() then self.escrowFrame:Show(); self.escrowFrame:Raise() end
end

function Gamble:BuildTypeDropdown(level)
    if level ~= 1 then return end
    local query = self.searchBox and self.searchBox:GetText():lower() or ""
    local order = { "NEXT_PULL", "NEXT_BOSS", "LAST_MAN_STANDING", "BOSS_HP_WIPE", "PULL_TIMER_DEATH", "TOTAL_DEATHS", "BOSS_SERIES", "ITEM_DROP", "DOUBLE_OR_NOTHING", "ROCK_PAPER_SCISSORS", "DAMAGE_RACE", "BOSS_DAMAGE_SERIES" }
    local found = false
    for _, key in ipairs(order) do
        local entry = BET_TYPES[key]
        if query == "" or entry.label:lower():find(query, 1, true) or entry.search:find(query, 1, true) then
            found = true
            local info = UIDropDownMenu_CreateInfo()
            info.text = entry.label; info.checked = state.selectedType == key
            info.func = function()
                if state.active then
                    Print("An existing bet's type cannot be changed. Use New Bet or Active Bets.")
                    CloseDropDownMenus(); Gamble:Refresh(); return
                end
                state.selectedType = key
                state.selectedBoss = nil
                state.selectedGUID, state.selectedName = nil, nil
                wipe(state.lootItems)
                wipe(state.seriesPicks); state.seriesStep = 1
                if key == "NEXT_BOSS" or key == "LAST_MAN_STANDING" or IsBossSeries(key) or key == "ITEM_DROP" or IsEncounterBetMode(key) then LoadCurrentInstanceBosses() end
                UIDropDownMenu_SetText(Gamble.typeDropdown, entry.label)
                UIDropDownMenu_SetText(Gamble.bossDropdown, "Boss: auto-detect")
                CloseDropDownMenus(); Gamble:Refresh()
            end
            UIDropDownMenu_AddButton(info, level)
        end
    end
    if not found then
        local info = UIDropDownMenu_CreateInfo(); info.text = "No matching bet type"; info.disabled = true
        UIDropDownMenu_AddButton(info, level)
    end
end

function Gamble:BuildBossDropdown(level)
    if level ~= 1 then return end
    local automatic = UIDropDownMenu_CreateInfo()
    automatic.text = "Automatic: next detected boss"; automatic.checked = state.selectedBoss == nil
    automatic.disabled = state.selectedType == "ITEM_DROP"
    automatic.func = function()
        state.selectedBoss = nil; state.selectedGUID, state.selectedName = nil, nil
        wipe(state.lootItems)
        UIDropDownMenu_SetText(Gamble.bossDropdown, "Boss: auto-detect")
        CloseDropDownMenus(); Gamble:Refresh()
    end
    UIDropDownMenu_AddButton(automatic, level)
    for _, boss in ipairs(state.bosses) do
        local info = UIDropDownMenu_CreateInfo()
        info.text = (GambleData.IsRareBoss(boss) and "|A:ui-hud-unitframe-target-portraiton-boss-rare-silver:24:24|a " or "") .. boss.name .. (GambleData.IsRareBoss(boss) and " |cffaaaaaa[OPTIONAL RARE]|r" or "") .. (boss.defeated and " |cff777777[DEFEATED]|r" or ""); info.checked = state.selectedBoss == boss
        info.disabled = boss.defeated and true or false
        info.func = function()
            if boss.defeated then return end
            state.selectedBoss = boss; state.selectedGUID, state.selectedName = nil, nil
            if state.selectedType == "ITEM_DROP" then LoadBossLoot(boss) end
            UIDropDownMenu_SetText(Gamble.bossDropdown, "Boss: " .. boss.name)
            CloseDropDownMenus(); Gamble:Refresh()
        end
        UIDropDownMenu_AddButton(info, level)
    end
    if #state.bosses == 0 then
        local unavailable = UIDropDownMenu_CreateInfo(); unavailable.text = state.allBossesDefeated and "All bosses in this instance have been defeated" or "No boss list available for this instance"; unavailable.disabled = true
        UIDropDownMenu_AddButton(unavailable, level)
    end
end

function Gamble:RefreshItemBossPicker()
    local a=state.active
    local visible=(a and a.mode=="ITEM_DROP" or not a and state.selectedType=="ITEM_DROP") and (self.uiTab=="NEW" or self.uiTab=="DETAIL")
    if not visible then
        if self.status then self.status:SetJustifyH("LEFT") end
        if self.itemBossStrip then self.itemBossStrip:Hide() end
        if self.itemLootFrame then self.itemLootFrame:Hide() end
        self.rosterScroll:SetParent(self.frame); self.rosterScroll:ClearAllPoints(); self.rosterScroll:SetPoint("TOPLEFT",16,-219); self.rosterScroll:SetSize(475,146)
        return
    end
    self.rulesText:Hide(); self.bossDropdown:Hide(); self.rosterHint:Hide()
    local instance=a and a.instanceName or BettingCreationInstanceName()
    local displayedBosses={}
    for _,boss in ipairs(state.bosses) do if IsBossListEntry(instance,boss.name) then displayedBosses[#displayedBosses+1]=boss end end
    if state.selectedBoss and not IsBossListEntry(instance,state.selectedBoss.name) then state.selectedBoss=nil;wipe(state.lootItems) end
    local fixedName=a and a.bossName and a.bossName~="" and a.bossName or nil
    if not fixedName and a and a.setupPending and state.selectedBoss then fixedName=state.selectedBoss.name end
    local singleBoss=fixedName~=nil
    if singleBoss then
        local selected
        for _,boss in ipairs(displayedBosses) do if BossNameMatches(boss.name,fixedName) then selected=boss;break end end
        if not selected then
            for _,boss in ipairs(BOSS_FALLBACKS[ResolveInstanceDataName(instance or "")] or {}) do if BossNameMatches(boss.name,fixedName) then selected=boss;break end end
        end
        selected=selected or {name=fixedName,encounterID=a.bossEncounterID}
        state.selectedBoss=selected;displayedBosses={selected}
    end
    if self.status then self.status:SetJustifyH("CENTER") end
    local frameWidth=(self.frame.GetWidth and self.frame:GetWidth()) or 520
    local stripWidth=max(1,frameWidth-36)
    if not self.itemLootFrame then
        local loot=CreateFrame("Frame","GambleItemLootFrame",self.frame,"BasicFrameTemplateWithInset")
        loot:SetSize(520,420); loot:SetPoint("TOPLEFT",self.frame,"TOPRIGHT",8,0); loot:SetClampedToScreen(true)
        loot.TitleText:SetText("Boss Drops")
        loot.boss=loot:CreateFontString(nil,"OVERLAY","GameFontNormal"); loot.boss:SetPoint("TOPLEFT",18,-38); loot.boss:SetPoint("TOPRIGHT",-18,-38)
        loot.evidence=loot:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall"); loot.evidence:SetPoint("TOPLEFT",18,-54); loot.evidence:SetPoint("TOPRIGHT",-18,-54)
        self.itemLootFrame=loot
    end
    self.rosterScroll:SetParent(self.itemLootFrame); self.rosterScroll:ClearAllPoints(); self.rosterScroll:SetPoint("TOPLEFT",16,-78); self.rosterScroll:SetSize(475,316)
    self.itemLootFrame.boss:SetText(state.selectedBoss and state.selectedBoss.name or "Select a boss")
    local verified,unverified=0,0
    local items=a and a.lootItems and #a.lootItems>0 and a.lootItems or state.lootItems
    for _,item in ipairs(items or {}) do
        if item.evidence=="forever-observed" or item.evidence=="wow-journal" or item.evidence=="journal-reference" then verified=verified+1 else unverified=unverified+1 end
    end
    self.itemLootFrame.evidence:SetText((verified+unverified)==0 and "No boss-specific drops verified; world/shared loot is hidden." or ("Boss-specific loot · "..verified.." recorded / journal · "..unverified.." unverified"))
    self.itemLootFrame:SetShown(state.selectedBoss~=nil)
    self.rosterScroll:SetShown(state.selectedBoss~=nil)
    if not self.itemBossStrip then
        local strip=CreateFrame("ScrollFrame",nil,self.frame)
        strip:SetPoint("TOPLEFT",18,-200);strip:SetPoint("TOPRIGHT",-18,-200);strip:SetHeight(166);strip:EnableMouseWheel(true)
        local content=CreateFrame("Frame",nil,strip); content:SetSize(stripWidth,168); strip:SetScrollChild(content)
        strip.bossBackground=strip:CreateTexture(nil,"BACKGROUND");strip.bossBackground:SetAllPoints(strip);strip.bossBackground:SetColorTexture(.018,.085,.135,1)
        strip:SetScript("OnMouseWheel",function(self,delta) self:SetVerticalScroll(max(0,math.min(self.maxScroll or 0,self:GetVerticalScroll()-delta*84))) end)
        self.itemBossStrip,self.itemBossContent,self.itemBossButtons=strip,content,{}
    end
    local editable=not a or (a.setupPending and SamePlayer(a.host,PlayerName()))
    for _,b in ipairs(self.itemBossButtons) do b:Hide() end
    for index,boss in ipairs(displayedBosses) do
        local b=self.itemBossButtons[index]
        if not b then
            b=CreateFrame("Button",nil,self.itemBossContent); b:SetSize(54,78)
            b.face=b:CreateTexture(nil,"ARTWORK"); b.face:SetSize(44,44); b.face:SetPoint("TOP",0,-10)
            if b.CreateMaskTexture then local mask=b:CreateMaskTexture(); mask:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"); mask:SetAllPoints(b.face); b.face:AddMaskTexture(mask) end
            b.name=b:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall"); b.name:SetPoint("TOPLEFT",0,-66); b.name:SetPoint("TOPRIGHT",0,-66); b.name:SetWordWrap(false)
            b.down=b:CreateFontString(nil,"OVERLAY","GameFontNormalSmall");b.down:SetPoint("CENTER",b.face,"BOTTOM",0,4);b.down:SetText("DOWN");b.down:SetTextColor(1,.2,.2)
            b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square","ADD")
            b:SetScript("OnEnter",function(self)
                if self.singleBoss then return end
                GameTooltip:SetOwner(self,"ANCHOR_RIGHT"); GameTooltip:SetText(self.boss.name); GameTooltip:AddLine("Click to view drops",1,1,1); GameTooltip:Show()
            end)
            b:SetScript("OnLeave",function() GameTooltip:Hide() end)
            b:SetScript("OnClick",function(self)
                GameTooltip:Hide()
                state.selectedBoss=self.boss; state.selectedGUID,state.selectedName=nil,nil
                LoadBossLoot(self.boss)
                local wager=state.active
                if wager and wager.mode=="ITEM_DROP" and wager.setupPending and SamePlayer(wager.host,PlayerName()) and not wager.locked and not wager.result then
                    wager.bossName,wager.context,wager.bossEncounterID=BossContext()
                    Send("CONFIG",wager.id,wager.bossName or "",wager.bossEncounterID or "",wager.context or "")
                    SaveSession()
                end
                Gamble:Refresh()
            end)
            self.itemBossButtons[index]=b
        end
        local columnWidth=stripWidth/6
        b.singleBoss=singleBoss
        b.boss=boss;b:SetSize(singleBoss and 300 or 54,78);b:ClearAllPoints();b:SetPoint("TOPLEFT",singleBoss and (stripWidth-300)/2 or ((index-1)%6)*columnWidth+(columnWidth-54)/2,-floor((index-1)/6)*84);b.name:SetText(boss.name);b.name:SetJustifyH("CENTER")
        if GambleBossPortraits and GambleBossPortraits.DecorateRare then GambleBossPortraits:DecorateRare(b,b.face,GambleData.IsRareBoss(boss)) end
        b.down:SetShown(boss.defeated and true or false)
        b.face:SetDesaturated(boss.defeated and true or false)
        if b.portraitBoss~=boss or b.portraitInstance~=instance then
            b.face:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
            if GambleBossPortraits then
                GambleBossPortraits:Set(b.face,{name=boss.name,encounterID=boss.encounterID,
                    instanceName=ResolveInstanceDataName(instance or ""),
                    npcID=boss.npcID or (GambleData.bossNPCIDs or {})[boss.name]})
            end
            b.portraitBoss=boss;b.portraitInstance=instance
        end
        local selected=state.selectedBoss and state.selectedBoss.name==boss.name
        b.name:SetTextColor(selected and 1 or .8,selected and .82 or .8,selected and 0 or .8)
        b:SetEnabled(editable); b:SetAlpha(boss.defeated and .6 or 1)
        b:UnlockHighlight()
        b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square","ADD")
        local bossHighlight=b:GetHighlightTexture()
        if bossHighlight then bossHighlight:SetAlpha(singleBoss and 0 or 1) end
        if singleBoss and GameTooltip.IsOwned and GameTooltip:IsOwned(b) then GameTooltip:Hide() end
        b:Show()
    end
    local viewportHeight=singleBoss and 96 or 166
    self.itemBossStrip:SetHeight(viewportHeight)
    local height=max(viewportHeight,math.ceil(#displayedBosses/6)*84)
    self.itemBossContent:SetSize(stripWidth,height)
    self.itemBossStrip.maxScroll=max(0,height-viewportHeight)
    self.itemBossStrip:SetVerticalScroll(math.min(self.itemBossStrip:GetVerticalScroll(),self.itemBossStrip.maxScroll))
    self.itemBossStrip:Show()
end
function Gamble:RefreshTypeDropdown()
    if self.typeDropdown and DropDownList1 and DropDownList1:IsShown() then
        CloseDropDownMenus(); ToggleDropDownMenu(1, nil, self.typeDropdown)
    end
end

function Gamble:LayoutLootRow(row,item,locked)
    if not row.itemIcon then
        row.itemIcon=row:CreateTexture(nil,"ARTWORK")
        row.itemIcon:SetSize(28,28); row.itemIcon:SetPoint("LEFT",7,0)
        row.itemIcon:SetTexCoord(.07,.93,.07,.93)
    end
    local icon=item.icon
    local getter=C_Item and C_Item.GetItemIconByID or GetItemIcon
    if not icon and getter then
        local ok,value=pcall(getter,item.id)
        if ok and (type(value)=="number" or type(value)=="string") then icon=value end
    end
    row.itemIcon:SetTexture(icon or "Interface\\Icons\\INV_Misc_QuestionMark"); row.itemIcon:Show()
    row.text:ClearAllPoints(); row.text:SetPoint("LEFT",43,0); row.text:SetPoint("RIGHT",-105,0)
    local uncertain=item.evidence~="forever-observed" and item.evidence~="wow-journal" and item.evidence~="journal-reference"
    row.text:SetText((item.link or item.name)..(uncertain and " |cffaaaaaa[Unverified]|r" or "")..(locked and " |cffff5555[ASSIGNED]|r" or "")); row.text:SetTextColor(1,1,1)
end
function Gamble:RefreshRoster()
    local bossLocked=state.active and self:IsBossConfigurationLocked(state.active)
    BuildRoster()
    for _,wager in pairs(state.wagers) do GambleDamageBets:UpdateRoster(wager,state.roster) end
    if state.active then GambleDamageBets:UpdateRoster(state.active,state.roster) end
    for _, b in ipairs(self.rosterButtons) do b:Hide() end
    local shown = 0
    local raidLoot=state.active and state.active.raidGame=="LOOT"
    if raidLoot then self:PrepareRaidLoot(state.active) end
    local itemMode = raidLoot or (state.active and state.active.mode == "ITEM_DROP") or (not state.active and state.selectedType == "ITEM_DROP")
    local optionMode = (state.active and IsEncounterBetMode(state.active.mode) and state.active.mode) or (not state.active and IsEncounterBetMode(state.selectedType) and state.selectedType)
    local entries
    if optionMode then
        entries = {}
        for _, option in ipairs(GambleEncounterTracker:GetOptions(optionMode)) do entries[#entries + 1] = option end
    else
        entries = raidLoot and (state.active.raidLootItems[state.seriesStep] or {}) or itemMode and ((state.active and state.active.lootItems and #state.active.lootItems > 0) and state.active.lootItems or state.lootItems) or state.roster
    end
    if itemMode and #entries == 0 and state.active then
        entries = {}
        local seenItems = {}
        for _, bet in pairs(state.active.bets or {}) do
            if bet.targetItemID and not seenItems[bet.targetItemID] then
                seenItems[bet.targetItemID] = true
                local cachedName, cachedLink, _, _, _, _, _, _, _, cachedIcon = SafeGetItemInfo(bet.targetItemID)
                entries[#entries + 1] = { id = bet.targetItemID, name = cachedName or bet.targetName or ("Item " .. bet.targetItemID), link = cachedLink or bet.targetName, icon = cachedIcon }
            end
        end
        table.sort(entries, function(left, right) return tostring(left.name) < tostring(right.name) end)
    end
    local playerCount=0
    if not itemMode and not optionMode then for _,member in ipairs(entries) do if member.unit then playerCount=playerCount+1 end end end
    local playerGrid=GambleUIStyle:PlayerGrid(playerCount,435)
    for _, member in ipairs(entries) do
        if itemMode or optionMode or member.unit then
        shown = shown + 1
        local b = self.rosterButtons[shown]
        if not b then
            b = CreateFrame("Button", nil, self.rosterContent, "BackdropTemplate")
            b:EnableMouseWheel(true);b:SetScript("OnMouseWheel",self.rosterScroll.gambleWheel)
            b:SetSize(435, 30)
            b:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 9, insets = { left = 2, right = 2, top = 2, bottom = 2 } })
            if GambleUIStyle then GambleUIStyle:Row(b) end
            b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            b.text:SetPoint("LEFT", 15, 6); b.text:SetPoint("RIGHT", -105, 6); b.text:SetJustifyH("LEFT")
            b.meta = b:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall"); b.meta:SetPoint("LEFT", 15, -8); b.meta:SetPoint("RIGHT", -105, -8); b.meta:SetJustifyH("LEFT")
            b.classBar = b:CreateTexture(nil, "ARTWORK"); b.classBar:SetPoint("TOPLEFT", 5, -5); b.classBar:SetPoint("BOTTOMLEFT", 5, 5); b.classBar:SetWidth(4)
            b.selection = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall"); b.selection:SetPoint("RIGHT", -10, 0); b.selection:SetText("|cff33ff33SELECTED|r")
            b:SetHighlightTexture("Interface/QuestFrame/UI-QuestTitleHighlight")
            self.rosterButtons[shown] = b
        end
        local rowStep=itemMode and 42 or 34
        local rosterWidth=(self.frame.GetWidth and self.frame:GetWidth() or 520)-32
        local rowInset=itemMode and 0 or (rosterWidth-435)/2
        b:ClearAllPoints()
        if not itemMode and not optionMode then
            b:SetPoint("TOPLEFT",rowInset+((shown-1)%playerGrid.columns)*(playerGrid.width+2),-floor((shown-1)/playerGrid.columns)*playerGrid.step)
            b:SetSize(playerGrid.width,playerGrid.height)
        else b:SetPoint("TOPLEFT",rowInset,-(shown-1)*rowStep);b:SetSize(435,itemMode and 38 or 30) end
        b:Show(); b.member = member; b.gambleRankPlace=nil
        if b.itemIcon then b.itemIcon:Hide() end
        b.text:ClearAllPoints(); b.meta:ClearAllPoints()
        b.meta:Show()
        b.text:SetPoint("LEFT", 15, 6); b.text:SetPoint("RIGHT", -105, 6)
        b.meta:SetPoint("LEFT", 15, -8); b.meta:SetPoint("RIGHT", -105, -8); b.meta:SetJustifyH("LEFT")
        if optionMode then
            local key = "OPT:" .. member.key
            local selected = state.selectedGUID == key
            b.text:SetText(member.label); b.text:SetTextColor(1, .82, .12)
            if optionMode == "BOSS_HP_WIPE" then b.meta:SetText("Boss-Restleben beim Wipe")
            elseif optionMode == "PULL_TIMER_DEATH" then b.meta:SetText(member.noDeath and "Boss kill without player deaths" or "First player death after the pull")
            else b.meta:SetText("Total player deaths in the encounter") end
            b.classBar:SetColorTexture(1, .72, .05, 1); b.classBar:Show(); b.selection:SetShown(selected)
            b:SetBackdropColor(selected and .24 or .035, selected and .18 or .035, selected and .035 or .035, selected and .96 or .82)
            b:SetBackdropBorderColor(selected and 1 or .28, selected and .72 or .28, selected and .08 or .28, selected and 1 or .75)
            b.itemLocked = nil; b:Enable(); b:SetScript("OnEnter", nil); b:SetScript("OnLeave", nil)
        elseif itemMode then
            local key = "ITEM:" .. member.id; local locked = false
            local selectedID=tonumber(tostring(state.selectedGUID or ""):match("^ITEM:(%d+)$"))
            if not selectedID and state.active then
                local own=OwnBet(state.active)
                selectedID=own and (tonumber(own.targetItemID) or tonumber(tostring(own.targetGUID or ""):match("^ITEM:(%d+)$")))
            end
            local selected = selectedID==tonumber(member.id)
            if state.active then for _, bet in pairs(state.active.bets) do if bet.targetItemID == member.id and not SamePlayer(bet.bettor, PlayerName()) then locked = true end end end
            self:LayoutLootRow(b,member,locked)
            b.meta:SetText("")
            b.classBar:Hide();b.selection:SetText("|cff33ff33SELECTED|r"); b.selection:SetShown(selected)
            if b.gambleStyleBorder then b.gambleStyleBorder.UpdateStyle() end
            b:SetBackdropColor(selected and .24 or .035, selected and .18 or .035, selected and .035 or .035, selected and .96 or .82)
            b:SetBackdropBorderColor(selected and 1 or .28, selected and .72 or .28, selected and .08 or .28, selected and 1 or .75)
            b.itemLocked = locked
            b:Enable()
            b:SetScript("OnEnter", function(button)
                local item = button.member
                if not item or not item.id then return end
                GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
                local hyperlink = item.link
                if not hyperlink then
                    local _, cachedLink = SafeGetItemInfo(item.id)
                    hyperlink = cachedLink
                end
                local ok = hyperlink and pcall(GameTooltip.SetHyperlink, GameTooltip, hyperlink)
                if not ok then pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. item.id) end
                if item.evidence=="forever-observed" then
                    GameTooltip:AddLine("Recorded drop in WoW Forever (NPC "..tostring(item.sourceNPC or "?")..").",.3,1,.3,true)
                elseif item.evidence=="journal-reference" then
                    GameTooltip:AddLine("Dedicated loot imported from Dungeon Journal 3.0.8 (offline).",.3,1,.3,true)
                elseif item.evidence~="wow-journal" then
                    GameTooltip:AddLine("Legacy drop: not verified for the current Forever loot table.",1,.65,.15,true)
                end
                GameTooltip:Show()
                if GameTooltip_ShowCompareItem and IsModifiedClick and IsModifiedClick("COMPAREITEMS") then
                    pcall(GameTooltip_ShowCompareItem, GameTooltip)
                end
            end)
            b:SetScript("OnLeave", function()
                GameTooltip:Hide()
                if ShoppingTooltip1 then ShoppingTooltip1:Hide() end
                if ShoppingTooltip2 then ShoppingTooltip2:Hide() end
            end)
        else
            local selected = state.selectedGUID == member.guid
            local rankPlace=GambleDamageBets:SelectedPlace(self,state,member.guid)
            b.gambleRankPlace=rankPlace
            if state.active and GambleDamageBets:IsMode(state.active.mode) then selected=rankPlace~=nil end
            local rankColor=rankPlace and GambleUIStyle:RankColor(rankPlace) or "|cff33ff33"
            b.selection:SetText(rankPlace and (rankColor..(playerGrid.columns>=5 and "#" or "Rank ")..rankPlace.."|r") or (playerGrid.columns>1 and "|cff33ff33✓|r" or "|cff33ff33SELECTED|r"))
            local r, g, bl = ClassColor(member.class); b.text:SetText(DisplayName(member.name)); b.text:SetTextColor(r, g, bl)
            if member.online==false then b.text:SetTextColor(.5,.5,.5) end
            b.text:ClearAllPoints();b.text:SetPoint("LEFT",14,0);b.text:SetPoint("RIGHT",selected and -(playerGrid.columns>=5 and 26 or 80) or -8,0)
            b.text:SetWordWrap(false)
            b.meta:SetText("");b.meta:Hide()
            b.classBar:SetColorTexture(r, g, bl, 1); b.classBar:Show(); b.selection:SetShown(selected)
            b:SetBackdropColor(selected and .24 or .035, selected and .18 or .035, selected and .035 or .035, selected and .96 or .82)
            b:SetBackdropBorderColor(selected and 1 or .28, selected and .72 or .28, selected and .08 or .28, selected and 1 or .75)
            local unavailable = state.active and state.active.mode == "LAST_MAN_STANDING" and member.online == false
            if unavailable then b:Disable() else b:Enable() end
            b:SetScript("OnEnter", nil); b:SetScript("OnLeave", nil)
            b.selection:ClearAllPoints();b.selection:SetPoint("RIGHT",-6,0)
            if playerGrid.columns>1 then
                b.text:SetJustifyH("CENTER")
                b:SetScript("OnEnter",function(button)
                    GameTooltip:SetOwner(button,"ANCHOR_RIGHT");GameTooltip:SetText(button.member.name)
                    GameTooltip:AddLine(button.member.online==false and "Offline" or "Online",1,1,1);GameTooltip:Show()
                end)
                b:SetScript("OnLeave",function() GameTooltip:Hide() end)
            else b.text:SetJustifyH("LEFT") end
        end
        b:SetScript("OnClick", function(button)
            local wager=state.active
            if wager and Gamble:IsBossConfigurationLocked(wager) then return end
            if wager and not GambleDamageBets:IsMode(wager.mode) and (wager.result or ((wager.locked or wager.awaitingStart==false) and not wager.raidNight and not PrePullChoiceEditable(wager))) and not (wager.result and wager.result.encounterBet and wager.result.ambiguous) then return end
            if wager and wager.mode=="BOSS_DAMAGE_SERIES" and not SamePlayer(wager.host,PlayerName()) and not OwnBet(wager) then
                Print("Join the game and pay your stake before choosing rankings."); return
            end
            if state.active and GambleDamageBets:IsMode(state.active.mode) then
                GambleDamageBets:Choose(Gamble,state,button.member)
                Gamble:ApplySelectedPrediction(); Gamble:Refresh(); return
            end
            if optionMode then
                state.selectedGUID, state.selectedName = "OPT:" .. button.member.key, button.member.label
            elseif itemMode then
                if state.active and (state.active.result or ((state.active.locked or state.active.awaitingStart==false) and not state.active.raidNight) or (state.active.raidGame=="LOOT" and (state.active.currentSeriesBoss==state.seriesStep or state.active.seriesResults[state.seriesStep]))) then return end
                local item = button.member
                GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
                local hyperlink = item and item.link
                if item and not hyperlink then local _, cachedLink = SafeGetItemInfo(item.id); hyperlink = cachedLink end
                local ok = hyperlink and pcall(GameTooltip.SetHyperlink, GameTooltip, hyperlink)
                if item and not ok then pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. item.id) end
                GameTooltip:Show()
                if button.itemLocked then return end
                state.selectedGUID, state.selectedName = "ITEM:" .. item.id, item.link or item.name
            else state.selectedGUID, state.selectedName = button.member.guid, button.member.name end
            local seriesBosses = state.active and IsBossSeries(state.active.mode) and state.active.bosses or state.bosses
            if ((not state.active and IsBossSeries(state.selectedType)) or (state.active and IsBossSeries(state.active.mode) and not state.active.result)) and #seriesBosses > 0 then
                if state.active and (state.active.seriesResults[state.seriesStep] or state.active.currentSeriesBoss == state.seriesStep) then
                    Print("This boss prediction is locked and cannot be changed."); return
                end
                state.raidEditedIndex=state.seriesStep
                state.seriesPicks[state.seriesStep] = { guid = itemMode and ("ITEM:"..button.member.id) or button.member.guid, name = button.member.name }
                if state.seriesStep < #seriesBosses then
                    repeat state.seriesStep = state.seriesStep + 1 until state.seriesStep >= #seriesBosses or not state.active or (not state.active.seriesResults[state.seriesStep] and state.active.currentSeriesBoss ~= state.seriesStep)
                end
                local nextPick = state.seriesPicks[state.seriesStep]
                state.selectedGUID = nextPick and nextPick.guid or nil; state.selectedName = nextPick and nextPick.name or nil
            end
            Gamble:ApplySelectedPrediction()
            Gamble:Refresh()
        end)
        if bossLocked then b:Disable() end
        end
    end
    self.rosterContent:SetHeight(max(1,(not itemMode and not optionMode) and playerGrid.rows*playerGrid.step or shown*(itemMode and 42 or 34)))
end

function Gamble:HasInstanceProgress(name)
    local dataName=ResolveInstanceDataName(name)
    local prefix=NormalizeInstanceName(dataName)..":"
    for key,defeated in pairs(state.defeatedBosses or {}) do
        if defeated and key:sub(1,#prefix)==prefix then return true end
    end
    for _,boss in ipairs(BOSS_FALLBACKS[dataName] or {}) do if IsBossDefeated(dataName,boss.name,boss.encounterID) then return true end end
    return false
end
function Gamble:ResetInstanceProgress(name,stamp,fromPeer)
    local dataName=ResolveInstanceDataName(name)
    if not BOSS_FALLBACKS[dataName] then return false end
    state.bossResetTimes=state.bossResetTimes or {}
    stamp=tonumber(stamp) or (GetServerTime and GetServerTime() or time())
    if stamp<=(state.bossResetTimes[dataName] or 0) then return false end
    state.bossResetTimes[dataName]=stamp
    state.bossResetSavedIDs=state.bossResetSavedIDs or {}
    local ignored=state.bossResetSavedIDs[dataName] or {};state.bossResetSavedIDs[dataName]=ignored
    if GetNumSavedInstances and GetSavedInstanceInfo then
        local ok,count=pcall(GetNumSavedInstances)
        if ok and type(count)=="number" then for i=1,count do
            local readable,savedName,savedID=pcall(GetSavedInstanceInfo,i)
            if readable and savedName and (ResolveInstanceDataName(savedName)==dataName or (GambleData.InstanceFamily and GambleData.InstanceFamily(savedName)==GambleData.InstanceFamily(dataName))) then ignored[tostring(savedID)]=true end
        end end
    end
    local prefix=NormalizeInstanceName(dataName)..":"
    for key in pairs(state.defeatedBosses) do
        if key:sub(1,#prefix)==prefix then state.defeatedBosses[key]=nil end
    end
    state.lastBossSyncRequest=nil; state.bossSyncReplies=nil
    if not fromPeer then Send("BOSS_RESET",dataName,stamp) end
    -- Created wagers keep their agreed boss list and financial records.
    if not state.active then
        local selected=BettingCreationInstanceName()
        if selected and ResolveInstanceDataName(selected)==dataName then
            wipe(state.seriesPicks); state.seriesStep=1; LoadCurrentInstanceBosses()
        end
    end
    SaveSession()
    Print("Boss progress cleared: "..dataName..". New bets use the full boss list; existing bets remain unchanged.")
    self:Refresh()
    return true
end

function Gamble:HandleInstanceResetMessage(message)
    if not CanRead(message) or type(message)~="string" then return false end
    local function clean(text)
        return text:gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r",""):gsub("|H.-|h(.-)|h","%1"):match("^%s*(.-)%s*$")
    end
    message=clean(message)
    for _,template in pairs({INSTANCE_RESET_SUCCESS,INSTANCE_RESET_SUCCESS_S,"%s has been reset.","%s wurde zurückgesetzt."}) do
        if type(template)=="string" then
            template=clean(template)
            local marker=template:find("%s",1,true)
            if marker then
                local before,after=template:sub(1,marker-1),template:sub(marker+2)
                if message:sub(1,#before)==before and (#after==0 or message:sub(-#after)==after) then
                    local name=message:sub(#before+1,#message-#after):match("^%s*(.-)%s*$")
                    if name=="Stratholme" and BOSS_FALLBACKS["Stratholme: Living"] then
                        local living=self:ResetInstanceProgress("Stratholme: Living")
                        local undead=self:ResetInstanceProgress("Stratholme: Undead")
                        return living or undead
                    end
                    local resolved=ResolveInstanceDataName(name)
                    if BOSS_FALLBACKS[resolved] then return self:ResetInstanceProgress(resolved) end
                    for dataName in pairs(BOSS_FALLBACKS) do
                        if NormalizeInstanceName(dataName)==NormalizeInstanceName(resolved) then return self:ResetInstanceProgress(dataName) end
                    end
                end
            end
        end
    end
    return false
end

function Gamble:CloseBankPanel()
    if GambleBankSecurity and GambleBankSecurity.DismissForInteraction then GambleBankSecurity:DismissForInteraction() end
end

function Gamble:SelectCreationCategory(kind)
    self:CloseBankPanel()
    if state.active or (kind~="DUNGEON" and kind~="RAID") then return end
    state.creationCategory=kind;state.instanceBrowserOpen=true;state.preselectedInstance=nil
    state.selectedBoss=nil;state.selectedGUID=nil;state.selectedName=nil
    wipe(state.bosses);wipe(state.lootItems);wipe(state.seriesPicks);state.seriesStep=1
    self:Refresh()
end
function Gamble:ShowCreationInstances()
    self:CloseBankPanel()
    if state.active then return end
    state.instanceBrowserOpen=true;self:Refresh()
end
function Gamble:SelectCreationInstance(name)
    self:CloseBankPanel()
    if state.active then return end
    local entry=GambleInstanceCatalog and GambleInstanceCatalog.entries[name]
    if not entry or not BOSS_FALLBACKS[name] or (GambleData.hiddenInstances or {})[name] then return end
    state.creationCategory=entry.kind;state.preselectedInstance=name;state.instanceBrowserOpen=false
    wipe(state.seriesPicks);state.seriesStep=1;state.lastBossSyncRequest=nil
    LoadCurrentInstanceBosses();self:Refresh()
end
function Gamble:ClearCreationInstanceProgress()
    local name=state.active and state.active.instanceName or state.preselectedInstance or BettingCreationInstanceName()
    if not name or not BOSS_FALLBACKS[ResolveInstanceDataName(name)] then Print("Select a dungeon or raid before resetting its progress.");return false end
    return self:ResetInstanceProgress(name)
end
function Gamble:RefreshInstanceResetButton()
    if not self.resetInstanceProgressButton then return end
    local name=state.active and state.active.instanceName or state.preselectedInstance or BettingCreationInstanceName()
    self.resetInstanceProgressButton:SetShown(name and self:HasInstanceProgress(name) or false)
end

function Gamble:BuildInstanceDropdown(level, menuList)
    level = level or 1
    local entries = {}
    for name, bosses in pairs(BOSS_FALLBACKS) do if #bosses > 0 and not (GambleData.hiddenInstances or {})[name] then entries[#entries+1] = name end end
    table.sort(entries)
    local function Add(name)
        local info = UIDropDownMenu_CreateInfo(); info.text = name or "Automatic (current / last instance)"
        info.checked = state.preselectedInstance == name
        info.func = function()
            state.preselectedInstance = name; wipe(state.seriesPicks); state.seriesStep = 1
            LoadCurrentInstanceBosses()
            UIDropDownMenu_SetText(Gamble.instanceDropdown, name or "Instance: automatic")
            Gamble:Refresh()
        end
        UIDropDownMenu_AddButton(info, level)
    end
    if level == 2 then
        for i = menuList, math.min(menuList+11,#entries) do Add(entries[i]) end
        return
    end
    Add(nil)
    local last=BettingInstanceName()
    last=last and ResolveInstanceDataName(last)
    if last and self:HasInstanceProgress(last) then
        local resetInfo=UIDropDownMenu_CreateInfo(); resetInfo.text="Clear boss progress: "..last; resetInfo.notCheckable=true
        resetInfo.func=function() CloseDropDownMenus(); Gamble:ResetInstanceProgress(last) end
        UIDropDownMenu_AddButton(resetInfo,level)
    end
    local nearby = GambleData.GetZoneInstances()
    local current = BettingInstanceName()
    local shown = {}
    for _, name in ipairs(nearby) do if BOSS_FALLBACKS[name] and not (GambleData.hiddenInstances or {})[name] and not shown[name] then Add(name); shown[name]=true end end
    current = current and ResolveInstanceDataName(current)
    if current and BOSS_FALLBACKS[current] and not (GambleData.hiddenInstances or {})[current] and not shown[current] then Add(current) end
    for i=1,#entries,12 do
        local info=UIDropDownMenu_CreateInfo(); info.text=entries[i].." – "..entries[math.min(i+11,#entries)]
        info.hasArrow=true; info.notCheckable=true; info.menuList=i; UIDropDownMenu_AddButton(info,level)
    end
end

function Gamble:CloseResultComparison()
    self.resultComparison=nil
    if GambleResultComparison then GambleResultComparison:Hide(self) end
    if self.seriesPopup then self.seriesPopup:Hide() end
end
function Gamble:ToggleResultComparison(a,name)
    if not a or not a.result or not GambleResultComparison or SamePlayer(name,PlayerName()) then return end
    if self.resultComparison and self.resultComparison.id==a.id and SamePlayer(self.resultComparison.player,name) then self:CloseResultComparison();return end
    self.resultComparison={id=a.id,player=name}
    if a.result.rankedDamage and not SamePlayer(a.host,PlayerName()) then Send("RESULT_PICKS_REQUEST",a.id) end
    self:RenderResultComparison(a)
end
function Gamble:RenderResultComparison(a)
    if self.resultComparison and self.resultComparison.id==a.id and a.result and GambleResultComparison then
        GambleResultComparison:Render(self,a,self.resultComparison.player,PlayerName(),SamePlayer);return true
    end
    return false
end
function Gamble:LayoutFinishedResults(a)
    if not a or not a.result then return end
    self.rosterScroll:Hide();self.rosterHint:Hide()
    for _,widget in pairs({self.seriesSelectedPortrait,self.goldBox,self.silverBox,self.copperBox,self.stakeBackground,self.resultsLine,self.betsTitle}) do if widget then widget:Hide() end end
    self.actionButton:ClearAllPoints();self.actionButton:SetPoint("BOTTOMRIGHT",self.frame,"BOTTOMRIGHT",-18,50)
    if not self:RenderResultComparison(a) and not SamePlayer(a.host,PlayerName()) and self.seriesPopup then self.seriesPopup:Hide() end
end
function Gamble:RefreshSeriesSummary(show, bosses)
    show = show and self.frame:IsShown()
    for _, button in ipairs(self.seriesSummaryButtons) do button:Hide() end
    self.seriesReviewButton:Hide()
    if not show then
        self.seriesAutoOpenKey = nil
        if self.seriesPopup then self.seriesPopup:Hide() end
        self.betsText:ClearAllPoints()
        self.betsText:SetPoint("TOPLEFT", 18, -458); self.betsText:SetPoint("TOPRIGHT", -18, -458)
        return
    end
    self.seriesReviewButton:SetText("Show Boss Picks (" .. #bosses .. ")")
    if self.seriesPopup then self.seriesPopup:Show() end
    if self.seriesPopup and self.seriesPopup:IsShown() then self:RefreshSeriesPopup() end
    self.betsText:ClearAllPoints()
    self.betsText:SetPoint("TOPLEFT", 18, -486); self.betsText:SetPoint("TOPRIGHT", -18, -486)
    self.betsText:SetText("")
end

function Gamble:ApplyRaidExtension(a,boss,total)
    if not a or not a.raidNight or a.result or not boss or total~=a.minimum+a.raidPerBoss then return false end
    for _,entry in ipairs(a.bosses) do if entry.name==boss.name then return false end end
    a.bosses[#a.bosses+1]=boss;a.minimum=total;a.raidExpanded=true
    if GambleDamageBets.RememberBossSessions then GambleDamageBets:RememberBossSessions(a,boss) end
    a.awaitingStart=true;a.locked=false;a.readyStatus={};a.rankManualSyncNeeded=true
    for _,bet in pairs(a.bets or {}) do
        bet.picks=bet.picks or {};bet.picks[#a.bosses]={guid=a.raidGame=="DAMAGE" and "RANK_PENDING" or "RAID_PENDING",name="No prediction"}
        if SamePlayer(bet.bettor,a.host) then bet.stake=total end
        if a.testMode then bet.stake=total end
        SetPaymentStatus(a,bet.bettor,bet.stake>=total and "PAID" or "PENDING")
    end
    if state.active==a then
        state.seriesPicks=a.raidGame=="DAMAGE" and GambleDamageBets:PreparePicks(a,state.seriesPicks) or GambleRaidNight:PreparePicks(a,state.seriesPicks)
        SetMoneyBoxes(total)
    end
    return true
end
function Gamble:RequestRaidTopUp(a)
    if not a or not a.raidNight or a.result or a.testMode or SamePlayer(a.host,PlayerName()) or not a.rankListSignature or a.rankListSignature~=self:BossListSignature(a.bosses) then return end
    local own=OwnBet(a);local due=own and max(0,a.minimum-own.stake) or 0
    if due==0 then return end
    local key=a.id..":"..a.minimum..":"..a.rankListRevision
    if a.raidTopUpRequested==key then return end
    a.raidTopUpRequested=key
    state.pendingJoin={id=a.id,host=a.host,stake=due,totalStake=a.minimum,picks=own.picks,rankListRevision=a.rankListRevision,rankListSignature=a.rankListSignature}
    Send("SERIES_JOIN_BEGIN",a.id,a.minimum,due,#a.bosses,a.rankListRevision,a.rankListSignature)
    Print("Raid Night: another boss is available. Trade "..Money(due).." to "..a.host..". Already paid: "..Money(own.stake).."; required total: "..Money(a.minimum)..".")
    if self.escrowFrame then self.escrowFrame.dismissedRequestKey=nil end
    self:RefreshEscrowPopup()
end
function Gamble:ToggleSeriesBoss(name,included,commit)
    local a=state.active
    if self:IsBossConfigurationLocked(a) then return end
    if a and included then for _,boss in ipairs(a.rankBossPool or {}) do if boss.name==name and self:IsBossUnavailable(a,boss) then self:Refresh();return end end end
    if a and a.mode=="BOSS_DAMAGE_SERIES" and not a.rankSingleBoss and not a.raidNight and a.awaitingStart==false and SamePlayer(a.host,PlayerName()) and not a.result then
        for _,boss in ipairs(a.bosses) do if boss.name==name then self:Refresh();return end end
        a.pendingSeriesBosses=a.pendingSeriesBosses or {};a.pendingSeriesBosses[name]=included or nil
        if not next(a.pendingSeriesBosses) then a.pendingSeriesBosses=nil end
        a.rankManualSyncNeeded=a.pendingSeriesBosses~=nil;self:Refresh();return
    end
    if a and a.raidNight and not a.setupPending and SamePlayer(a.host,PlayerName()) and not a.result then
        if not commit then
            for _,boss in ipairs(a.bosses) do if boss.name==name then self:Refresh();return end end
            a.pendingRaidBosses=a.pendingRaidBosses or {};a.pendingRaidBosses[name]=included or nil
            if not next(a.pendingRaidBosses) then a.pendingRaidBosses=nil end
            a.rankManualSyncNeeded=a.pendingRaidBosses~=nil
            self:Refresh();return
        end
        if not included then Print("Opened Raid Night bosses stay funded. Only additional bosses can be enabled.");self:Refresh();return end
        if self:IsBossConfigurationLocked(a) then Print("Finish the current boss encounter and evaluation before adding a boss.");return end
        local boss;for _,entry in ipairs(a.rankBossPool or {}) do if entry.name==name then boss=entry end end
        if not boss then return end
        for _,entry in ipairs(a.bosses) do if entry.name==name then return end end
        local total=a.minimum+a.raidPerBoss
        if GambleBankSecurity and not a.testMode then
            local ok,reason=GambleBankSecurity:CanCreateFinancialObligation(a.raidPerBoss,a.raidPerBoss)
            if not ok then Print("Raid Night blocked: "..tostring(reason));return end
            if GambleBankSecurity:RegisterDeposit(a.id,PlayerName(),total)==false then return end
        end
        if not self:ApplyRaidExtension(a,boss,total) then return end
        Send("RAID_EXTEND",a.id,boss.name,boss.encounterID or "",total,a.raidPerBoss)
        self:SendRankBossList(a);AnnounceWager(a);SaveSession();self:Refresh();return
    end
    if not a or (a.mode~="BOSS_DAMAGE_SERIES" and not a.raidNight) or not SamePlayer(a.host,PlayerName()) or a.awaitingStart==false or a.locked or a.result then return end
    if a.raidNight and not a.setupPending then Print("Raid Night boss count and price are fixed once the lobby opens.");return end
    a.rankBossExcluded=a.rankBossExcluded or {}
    a.rankBossExcluded[name]=not included or nil
    local bosses={}
    for _,boss in ipairs(a.rankBossPool or a.bosses) do if not a.rankBossExcluded[boss.name] then bosses[#bosses+1]=boss end end
    if #bosses==0 then a.rankBossExcluded[name]=nil;Print("Select at least one boss.");self:Refresh();return end
    local oldStep=state.seriesStep
    local oldBoss=a.bosses[oldStep]
    local selectedName=oldBoss and oldBoss.name
    if selectedName==name and not included then
        selectedName=nil
        for i=oldStep+1,#a.bosses do if not a.rankBossExcluded[a.bosses[i].name] then selectedName=a.bosses[i].name;break end end
        if not selectedName then for i=oldStep-1,1,-1 do if not a.rankBossExcluded[a.bosses[i].name] then selectedName=a.bosses[i].name;break end end end
    end
    state.seriesPicks=GambleDamageBets:ReplaceBossList(a,bosses,state.seriesPicks)
    if a.raidNight then
        a.minimum=a.raidPerBoss*#bosses
        if a.testMode then for _,bet in pairs(a.bets) do bet.stake=a.minimum end end
    end
    a.rankManualSyncNeeded=true
    state.seriesStep=1
    for i,boss in ipairs(bosses) do if boss.name==selectedName then state.seriesStep=i;break end end
    local pick=state.seriesPicks[state.seriesStep]
    state.selectedGUID=pick and pick.guid or nil;state.selectedName=pick and pick.name or nil
    self:SendRankBossList(a);SaveSession();self:Refresh()
end

function Gamble:RefreshLMSBossPicker()
    if self.frame and not self.frame:IsShown() then if self.seriesPopup then self.seriesPopup:Hide() end;return end
    if state.active and self:RenderResultComparison(state.active) then return end
    if state.active and state.active.result and not SamePlayer(state.active.host,PlayerName()) then self.seriesPopup:Hide();return end
    if GambleResultComparison then GambleResultComparison:Hide(self) end
    if self.activeBossCount then self.activeBossCount:Hide() end
    if self.bossSyncStatus then self.bossSyncStatus:Hide() end
    if self.seriesPopupScroll then self.seriesPopupScroll:SetPoint("BOTTOMRIGHT",-34,16) end
    local a=state.active
    local mode=a and a.mode or state.selectedType
    local nextBoss=mode=="NEXT_BOSS"
    local damageBoss=mode=="BOSS_DAMAGE_SERIES"
    self.seriesPopup.TitleText:SetText(damageBoss and ("Gamble - Boss Damage Top "..(a and a.rankTop or 3)) or nextBoss and "Gamble - Next Boss" or "Gamble - Last Man Standing Boss")
    local instance=a and a.instanceName or BettingCreationInstanceName()
    local bosses=BOSS_FALLBACKS[ResolveInstanceDataName(instance or "")] or (damageBoss and a and a.rankBossPool) or state.bosses
    local list={}
    for _,boss in ipairs(bosses) do
        local down=damageBoss and a and self:IsBossUnavailable(a,boss)
        if IsBossListEntry(instance,boss.name) and not down then list[#list+1]=boss end
    end
    bosses=list
    local canEdit=not a or (SamePlayer(a.host,PlayerName()) and (PrePullChoiceEditable(a) or (damageBoss and not a.locked and not a.result)))
    local canNext=a and SamePlayer(a.host,PlayerName()) and a.result and not a.result.cancelled and not a.result.ambiguous
    if self:IsBossConfigurationLocked(a) then canEdit=false;canNext=false end
    if a then
        local rematch=self:CanRematch(a)
        if not damageBoss and canEdit and a.bossName and a.bossName~="" and a.bossChoiceSignature~=self:BossListSignature({{name=a.bossName,encounterID=a.bossEncounterID}}) then self:SendBossChoiceSync(a) end
        self.seriesPopupScroll:SetPoint("BOTTOMRIGHT",-34,rematch and 110 or 74)
        self.activeBossCount:ClearAllPoints();self.activeBossCount:SetPoint("BOTTOMLEFT",18,rematch and 78 or 42)
        self.bossSyncStatus:ClearAllPoints();self.bossSyncStatus:SetPoint("BOTTOMLEFT",18,rematch and 52 or 16);self.bossSyncStatus:SetPoint("BOTTOMRIGHT",-18,rematch and 52 or 16)
        self.activeBossCount:SetText("Active bosses: "..((a.bossName and a.bossName~="") and 1 or 0));self.activeBossCount:Show()
        self.rankSyncButton:SetText("Sync Boss")
        self.rankSyncButton:SetShown(canEdit and not a.setupPending and a.rankManualSyncNeeded and true or false);self.rankSyncButton:SetEnabled(a.rankManualSyncNeeded and true or false)
        local synced,total
        if SamePlayer(a.host,PlayerName()) then synced,total=self:BossSyncCounts(a)
        elseif a.rankSyncCounts then synced,total=a.rankSyncCounts.synced,a.rankSyncCounts.total end
        self.bossSyncStatus:SetText(a.pendingBossChoice and ("Preview: "..a.pendingBossChoice.name.." - click Sync Boss to apply.") or (canNext and "Select the next boss to open the next round." or (synced and ("Clients synced: "..synced.."/"..total..(synced==total and " - All synced" or " - Waiting")) or "Clients synced: waiting for host")));self.bossSyncStatus:Show()
    end
    if nextBoss and canEdit then
        local chosen=a and a.bossName or (state.selectedBoss and state.selectedBoss.name)
        local valid=false
        for _,boss in ipairs(bosses) do if boss.name==chosen then valid=true;break end end
        if not valid then
            state.selectedBoss=nil
            for _,unit in ipairs({"target","boss1","boss2","boss3","boss4","boss5"}) do
                if UnitExists and UnitExists(unit) then
                    local name=UnitName(unit)
                    local guid=UnitGUID and UnitGUID(unit)
                    local npc=CanRead(guid) and type(guid)=="string" and tonumber(guid:match("^[^-]+%-%d+%-%d+%-%d+%-%d+%-(%d+)")) or nil
                    for _,boss in ipairs(bosses) do
                        if (npc and boss.npcID==npc) or (CanRead(name) and name and BossNameMatches(boss.name,name)) then state.selectedBoss=boss;break end
                    end
                end
                if state.selectedBoss then break end
            end
            if a then
                local boss=state.selectedBoss
                local name=boss and boss.name or ""
                local context=boss and ("Selected boss: "..name) or "Choose a boss"
                if a.bossName~=name or a.context~=context then
                    a.bossName,a.bossEncounterID,a.context=name,boss and boss.encounterID or nil,context
                    a.readyStatus={};Send("BOSS_CHOICE",a.id,name,a.bossEncounterID or "",context);self:SendBossChoiceSync(a);SaveSession()
                end
            end
        end
    end
    local selected=a and (a.pendingBossChoice and a.pendingBossChoice.name or a.bossName) or (state.selectedBoss and state.selectedBoss.name)
    for _,row in ipairs(self.seriesPopupRows or {}) do row:Hide() end
    self.lmsBossRows=self.lmsBossRows or {}
    for _,row in ipairs(self.lmsBossRows) do row:Hide() end
    for i,boss in ipairs(bosses) do
        local row=self.lmsBossRows[i]
        if not row then
            row=CreateFrame("Button",nil,self.seriesPopupContent,"BackdropTemplate")
            row:SetSize(306,40)
            row:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",edgeSize=8,insets={left=2,right=2,top=2,bottom=2}})
            row.face=row:CreateTexture(nil,"ARTWORK");row.face:SetSize(28,28);row.face:SetPoint("LEFT",4,0)
            row.name=row:CreateFontString(nil,"OVERLAY","GameFontNormal");row.name:SetPoint("LEFT",40,0);row.name:SetPoint("RIGHT",-28,0);row.name:SetJustifyH("LEFT")
            row.check=CreateFrame("CheckButton",nil,row,"UICheckButtonTemplate");row.check:SetSize(22,22);row.check:SetPoint("RIGHT",-2,0)
            local function choose()
                local wager=state.active
                if Gamble:IsBossConfigurationLocked(wager) then return end
                if wager and wager.result and SamePlayer(wager.host,PlayerName()) then
                    if wager.mode=="BOSS_DAMAGE_SERIES" then Gamble:ChooseDamageContinuation(wager,row.boss) else Gamble:RematchWager(wager,row.boss) end
                    return
                end
                if wager and wager.mode=="BOSS_DAMAGE_SERIES" then Gamble:SelectDamageBoss(wager,row.boss);return end
                if wager and (not SamePlayer(wager.host,PlayerName()) or not PrePullChoiceEditable(wager)) then return end
                if wager and wager.awaitingStart==false then Gamble:StageBossPreview(wager,row.boss);return end
                state.selectedBoss=row.boss
                if wager then
                    wager.bossName,wager.context,wager.bossEncounterID=BossContext()
                    wager.readyStatus={}
                    wager.rankManualSyncNeeded=true;Gamble:SendBossChoiceSync(wager)
                    Send("BOSS_CHOICE",wager.id,wager.bossName or "",wager.bossEncounterID or "",wager.context or "")
                end
                SaveSession();Gamble:Refresh()
            end
            row:SetScript("OnClick",choose);row.check:SetScript("OnClick",choose)
            row:EnableMouseWheel(true);row:SetScript("OnMouseWheel",self.seriesPopupContent:GetParent().gambleWheel)
            row.check:EnableMouseWheel(true);row.check:SetScript("OnMouseWheel",self.seriesPopupContent:GetParent().gambleWheel)
            self.lmsBossRows[i]=row
        end
        row.boss=boss;row:ClearAllPoints();row:SetPoint("TOPLEFT",0,-(i-1)*44)
        local chosen=selected and selected~="" and selected==boss.name
        row.check:SetChecked(chosen and true or false);row.check:SetEnabled(canEdit or canNext)
        row:SetBackdropColor(chosen and .018 or .04,chosen and .085 or .04,chosen and .135 or .04,1)
        row:SetBackdropBorderColor(chosen and .04 or .065,chosen and .12 or .065,chosen and .17 or .065,1)
        row.name:SetText(boss.name)
        if GambleBossPortraits then
            if boss.automatic then row.face:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
            else GambleBossPortraits:Set(row.face,{name=boss.name,npcID=boss.npcID,instanceName=instance}) end
            GambleBossPortraits:DecorateRare(row,row.face,GambleData.IsRareBoss(boss));row.rareDragon:SetSize(40,40)
        end
        row.face:SetDesaturated(not chosen)
        row.name:SetTextColor(chosen and 1 or .55,chosen and .82 or .55,chosen and 0 or .55)
        row:Show()
    end
    self.seriesPopupContent:SetHeight(max(1,#bosses*44));self.seriesPopup:Show()
end

function Gamble:RefreshSeriesPopup()
    if self.frame and not self.frame:IsShown() then if self.seriesPopup then self.seriesPopup:Hide() end;return end
    if state.active and self:RenderResultComparison(state.active) then return end
    if state.active and state.active.result and not SamePlayer(state.active.host,PlayerName()) then self.seriesPopup:Hide();return end
    if GambleResultComparison then GambleResultComparison:Hide(self);self.seriesPopup.TitleText:SetText("Gamble - Boss Picks") end
    local mode=state.active and state.active.mode or state.selectedType
    if mode=="LAST_MAN_STANDING" or mode=="NEXT_BOSS" or (mode=="BOSS_DAMAGE_SERIES" and state.active and (state.active.rankSingleBoss or (state.active.result and not state.active.raidNight))) then self:RefreshLMSBossPicker();return end
    for _,row in ipairs(self.lmsBossRows or {}) do row:Hide() end
    self.seriesPopup.TitleText:SetText("Gamble - Boss Picks")
    if not self.seriesPopup or not self.seriesPopup:IsShown() then return end
    local bosses = state.active and IsBossSeries(state.active.mode) and state.active.bosses or state.bosses
    local a=state.active
    local damageSeries=a and (a.mode=="BOSS_DAMAGE_SERIES" or a.raidNight)
    self.activeBossCount:ClearAllPoints();self.activeBossCount:SetPoint("BOTTOMLEFT",18,42)
    self.bossSyncStatus:ClearAllPoints();self.bossSyncStatus:SetPoint("BOTTOMLEFT",18,16);self.bossSyncStatus:SetPoint("BOTTOMRIGHT",-18,16)
    if self.rankSyncButton then self.rankSyncButton:SetText("Sync Bosses") end
    if self.activeBossCount then
        self.activeBossCount:SetShown(damageSeries and true or false)
        if damageSeries then self.activeBossCount:SetText("Active bosses: "..#(a.bosses or {})) end
    end
    if self.seriesPopupScroll then self.seriesPopupScroll:SetPoint("BOTTOMRIGHT",-34,damageSeries and 74 or 16) end
    if self.rankSyncButton then self.rankSyncButton:SetEnabled(damageSeries and a.rankManualSyncNeeded and true or false) end
    if self.bossSyncStatus then
        self.bossSyncStatus:SetShown(damageSeries and true or false)
        if damageSeries then
            local synced,total
            if SamePlayer(a.host,PlayerName()) then synced,total=self:BossSyncCounts(a)
            elseif a.rankSyncCounts then synced,total=a.rankSyncCounts.synced,a.rankSyncCounts.total end
            self.bossSyncStatus:SetText(synced and ((synced==total and "|cff55ff55" or "|cffffcc55").."Clients synced: "..synced.."/"..total..(synced==total and " - All synced|r" or " - Waiting|r")) or "Clients synced: waiting for host")
        end
    end
    local scoredSeries=a and a.mode=="BOSS_DAMAGE_SERIES" and not a.rankSingleBoss and next(a.rankResults or {})~=nil
    local hostSelect=a and (a.mode=="BOSS_DAMAGE_SERIES" or a.raidNight) and SamePlayer(a.host,PlayerName()) and not a.result and ((a.awaitingStart~=false and not a.locked) or ((a.raidNight or a.mode=="BOSS_DAMAGE_SERIES") and not a.currentSeriesBoss and not a.rankPendingEncounter and not a.raidPendingLootIndex and (not a.locked or a.raidNight or scoredSeries)))
    local hostView=a and (a.mode=="BOSS_DAMAGE_SERIES" or a.raidNight) and SamePlayer(a.host,PlayerName()) and not a.result
    if self:IsBossConfigurationLocked(a) then hostSelect=false end
    local activeIndices={}
    for i,boss in ipairs(bosses or {}) do activeIndices[boss.name]=i end
    if hostView then bosses=self:CompleteBossPool(a) end
    local offset=0
    for _, row in ipairs(self.seriesPopupRows) do row:Hide() end
    for index, boss in ipairs(bosses or {}) do
        local row = self.seriesPopupRows[index]
        if not row then
            row = CreateFrame("Button", nil, self.seriesPopupContent,"BackdropTemplate")
            row:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",edgeSize=8,insets={left=2,right=2,top=2,bottom=2}})
            row:EnableMouseWheel(true);row:SetScript("OnMouseWheel",self.seriesPopupContent:GetParent().gambleWheel)
            row:SetSize(306, 36); row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
            row.boss = row:CreateFontString(nil, "OVERLAY", "GameFontNormal"); row.boss:SetPoint("TOPLEFT", 8, -5); row.boss:SetPoint("TOPRIGHT", -8, -5); row.boss:SetJustifyH("LEFT")
            row.pick = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); row.pick:SetPoint("TOPLEFT", 8, -21); row.pick:SetPoint("TOPRIGHT", -8, -21); row.pick:SetJustifyH("LEFT")
            row.actual = row:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
            row.actual:SetPoint("TOPLEFT",8,-37); row.actual:SetPoint("TOPRIGHT",-8,-37); row.actual:SetJustifyH("LEFT")
            row.rareIcon = row:CreateTexture(nil, "OVERLAY")
            row.rareIcon:SetSize(28, 28); row.rareIcon:SetPoint("LEFT", 2, 0)
            row.rareIcon:SetAtlas("ui-hud-unitframe-target-portraiton-boss-rare-silver")
            row.face=row:CreateTexture(nil,"ARTWORK");row.face:SetSize(28,28);row.face:SetPoint("LEFT",2,0)
            row.include=CreateFrame("CheckButton",nil,row,"UICheckButtonTemplate")
            row.include:SetSize(22,22);row.include:SetPoint("RIGHT",-2,0)
            row.include:EnableMouseWheel(true);row.include:SetScript("OnMouseWheel",self.seriesPopupContent:GetParent().gambleWheel)
            row.include:SetScript("OnClick",function(button) Gamble:ToggleSeriesBoss(row.bossName,button:GetChecked()) end)
            row:SetScript("OnClick", function(button)
                if not button.bossIndex then return end
                state.seriesStep = button.bossIndex
                local selected = state.seriesPicks[state.seriesStep]
                state.selectedGUID = selected and selected.guid or nil; state.selectedName = selected and selected.name or nil
                if button.locked then Print("This boss has started or been scored. Its prediction is locked.") end
                Gamble:Refresh()
            end)
            self.seriesPopupRows[index] = row
        end
        local bossIndex=activeIndices[boss.name]
        local unavailable=not bossIndex and a and self:IsBossUnavailable(a,boss)
        local staged=a and ((a.pendingRaidBosses or {})[boss.name] or (a.pendingSeriesBosses or {})[boss.name])
        row.bossName=boss.name;row.include:SetShown(hostView and true or false);row.include:SetChecked(bossIndex~=nil or staged or false)
        row.include:SetEnabled(hostSelect and not unavailable and not (a and a.raidNight and not a.setupPending and bossIndex) and true or false)
        local pick = bossIndex and state.seriesPicks[bossIndex]
        local down = bossIndex and state.active and state.active.seriesResults[bossIndex]
        if down then row.include:Disable() end
        local running = bossIndex and state.active and state.active.currentSeriesBoss == bossIndex
        local locked = down or running or unavailable
        row.bossIndex, row.locked = bossIndex, locked and true or false
        row:ClearAllPoints();row:SetPoint("TOPLEFT",0,-offset)
        row.actual:Hide();row.actual:SetText("")
        local rare = GambleData.IsRareBoss(boss)
        row.rareIcon:SetShown(rare)
        if GambleBossPortraits then GambleBossPortraits:Set(row.face,{name=boss.name,npcID=boss.npcID,instanceName=state.active and state.active.instanceName or state.preselectedInstance}) end
        local included=bossIndex~=nil or staged or false
        local inactive=down or unavailable
        local colored=included and not inactive
        row.face:SetDesaturated(not colored)
        row.boss:SetTextColor(colored and 1 or .55,colored and .82 or .55,colored and 0 or .55)
        local rightInset=hostView and 26 or 8
        row.boss:ClearAllPoints();row.boss:SetPoint("TOPLEFT",36,-5);row.boss:SetPoint("TOPRIGHT",-rightInset,-5);row.boss:SetWordWrap(true)
        row.pick:SetWordWrap(true);if row.pick.SetNonSpaceWrap then row.pick:SetNonSpaceWrap(true) end
        local unavailableLabel=state.active and state.active.mode=="BOSS_DAMAGE_SERIES" and " |cffff5555[DAMAGE UNAVAILABLE]|r" or " |cffaaaaaa[SKIPPED]|r"
        row.boss:SetText(index .. ". " .. boss.name .. (rare and " |cffaaaaaa[OPTIONAL RARE]|r" or "") .. (down and (down.name == "Not scored" and unavailableLabel or " |cffff3333[DOWN]|r") or (unavailable and " |cffff3333[DOWN]|r" or (running and " |cffffd100[RUNNING]|r" or ""))))
        row.pick:SetText("Your prediction: " .. (pick and ClassColoredName(pick.guid, pick.name) or "|cffff5555not selected|r"))
        if state.active and state.active.mode=="BOSS_DAMAGE_SERIES" and pick then
            local names={}
            for place,guid in ipairs(GambleDamageBets:Decode(pick.guid)) do
                local member = (state.active.snapshot or {})[guid] or FindRosterByGUID(guid)
                local name=DisplayName(member and member.name or "Unknown player")
                names[#names+1]=place..". "..GambleDamageBets:PredictionName(state.active,bossIndex,place,guid,name)
            end
            row.pick:SetText(#names>0 and table.concat(names," / ") or "|cffff5555No prediction – choose before the pull|r")
        end
        local current=bossIndex and bossIndex==state.seriesStep
        if bossIndex and not inactive then
            row:SetBackdropColor(current and .035 or .018,current and .105 or .085,current and .14 or .135,1)
            row:SetBackdropBorderColor(.04,.12,.17,1)
        else
            row:SetBackdropColor(.04,.04,.04,1)
            row:SetBackdropBorderColor(.065,.065,.065,1)
        end
        local highlight=row:GetHighlightTexture();if highlight then highlight:SetAlpha(bossIndex and .15 or 0) end
        row:SetAlpha(1)
        if hostSelect and not bossIndex then row.pick:SetText("|cff888888Excluded from this bet|r") end
        if unavailable then row.pick:SetText("|cff888888Already defeated - unavailable for new predictions|r") end
        if staged then row.pick:SetText("|cffffcc55Pending - click Sync Bosses to add|r") end
        row.pick:SetTextColor(inactive and .55 or 1,inactive and .55 or 1,inactive and .55 or 1)
        if inactive then
            row.pick:SetText((row.pick:GetText() or ""):gsub("|c(%x%x%x%x%x%x%x%x)",function(color)
                return color:lower()=="ff55ff55" and "|cff55ff55" or "|cff8c8c8c"
            end))
        end
        local titleHeight=max(14,row.boss.GetStringHeight and row.boss:GetStringHeight() or 14)
        local pickTop=5+titleHeight+3
        row.pick:ClearAllPoints();row.pick:SetPoint("TOPLEFT",36,-pickTop);row.pick:SetPoint("TOPRIGHT",-rightInset,-pickTop)
        local pickHeight=max(12,row.pick.GetStringHeight and row.pick:GetStringHeight() or 12)
        local rowHeight=pickTop+pickHeight+6
        row:SetHeight(max(40,rowHeight));offset=offset+max(40,rowHeight)+4
        row:Show()
    end
    self.seriesPopupContent:SetHeight(max(1,offset))
end

function Gamble:UpdateUnstartedSeries()
    local a = state.active
    if not a or not IsBossSeries(a.mode) or not a.setupPending or a.locked or a.result then return end
    if a.mode=="BOSS_DAMAGE_SERIES" then return end -- authoritative list is fixed when created
    ReadSavedBossDefeats(ResolveInstanceDataName(a.instanceName or ""))
    local bosses,picks={},{}
    for i,boss in ipairs(a.bosses or {}) do
        if not IsBossDefeated(a.instanceName,boss.name,boss.encounterID) then
            bosses[#bosses+1]=boss; picks[#bosses]=state.seriesPicks[i]
        end
    end
    if #bosses == #(a.bosses or {}) then return end
    a.bosses=bosses; state.seriesPicks=picks; state.seriesStep=math.min(state.seriesStep,math.max(1,#bosses))
    local pick=picks[state.seriesStep]
    state.selectedGUID=pick and pick.guid or nil; state.selectedName=pick and pick.name or nil
    SaveSession()
end

function Gamble:RefreshDetailsPopup(wager, text)
    -- Payment status is shown in the main participant list; no duplicate side panel.
    if self.detailsButton then self.detailsButton:Hide() end
    if self.detailsPopup then self.detailsPopup:Hide() end
end

function Gamble:IsClientWagerHidden(wager)
    if not wager then return false end
    local id=wager.don and not tostring(wager.id):match("^DON:") and ("DON:"..wager.id) or wager.id
    local hidden=GambleDB and GambleDB.clientHiddenWagers and GambleDB.clientHiddenWagers[CharacterStorageKey()]
    return hidden and hidden[id]==true or false
end
function Gamble:HideClientWager(wager)
    if not wager or not wager.host or SamePlayer(wager.host,PlayerName()) then return false end
    GambleDB=GambleDB or {};GambleDB.clientHiddenWagers=GambleDB.clientHiddenWagers or {}
    local key=CharacterStorageKey();GambleDB.clientHiddenWagers[key]=GambleDB.clientHiddenWagers[key] or {}
    GambleDB.clientHiddenWagers[key][wager.id]=true
    if self.inviteFrame then self.inviteFrame:Hide() end
    self:CloseAuxiliaryWindows();state.active=nil;self.detailWagerID=nil;self.uiTab="RUNNING"
    SaveSession();self:Refresh();return true
end
function Gamble:RefreshClientLeaveButton(wager)
    if not self.clientLeaveButton then return end
    self.clientLeaveButton.wager=wager
    self.clientLeaveButton:SetShown(wager and wager.host and not SamePlayer(wager.host,PlayerName()) and not self:IsClientWagerHidden(wager) or false)
end
local function ActiveWagers()
    local wagers = {}
    if GambleRPS then local rps=GambleRPS:GetRunningCard(); if rps and not Gamble:IsClientWagerHidden(rps) then wagers[#wagers+1]=rps end end
    for _, wager in ipairs(state.wagers or {}) do
        if not wager.hostMissing and not Gamble:IsClientWagerHidden(wager) and not (wager.result and wager.result.cancelled) then wagers[#wagers + 1] = wager end
    end
    if GambleDON and GambleDON.GetRunningCard then
        local don = GambleDON:GetRunningCard()
        if don and not Gamble:IsClientWagerHidden(don) then wagers[#wagers + 1] = don end
    end
    table.sort(wagers, function(left, right) return (tonumber(left.createdAt) or 0) > (tonumber(right.createdAt) or 0) end)
    return wagers
end

local function WagerStartedAt(wager)
    return tonumber(wager.createdAt) or tonumber(tostring(wager.id or ""):match("^(%d+)")) or time()
end

local function FormatDuration(seconds)
    seconds = max(0, floor(tonumber(seconds) or 0))
    local minutes = floor(seconds / 60)
    return minutes > 0 and (minutes .. " min " .. (seconds % 60) .. " sek") or (seconds .. " sek")
end

function Gamble:RequestLobbySync()
    local now=GetTime()
    if state.lastLobbyRequest and now-state.lastLobbyRequest<3 then return end
    state.lastLobbyRequest=now
    Send("LOBBY_REQUEST")
end

function Gamble:OpenHome()
    self:RequestLobbySync()
    self:CloseBankPanel()
    if not self.frame then self:CreateUI() end
    self.uiTab="RUNNING";self.detailWagerID=nil;state.active=nil
    self.frame:Show();self:Refresh()
end

function Gamble:SelectBettingTab(tab)
    self:DiscardBossPreview(state.active)
    if tab=="RUNNING" then self:RequestLobbySync() end
    if GambleRating and GambleRating.frame then GambleRating.frame:Hide() end
    self:CloseBankPanel()
    self.uiTab = tab == "RUNNING" and "RUNNING" or "NEW"
    self.detailWagerID = nil
    state.active = nil
    if self.uiTab == "NEW" then
        state.selectedType = nil; state.selectedBoss = nil; state.selectedGUID = nil; state.selectedName = nil
        wipe(state.seriesPicks); state.seriesStep = 1; wipe(state.lootItems)
        UIDropDownMenu_SetText(self.typeDropdown, "Select a bet type …")
        UIDropDownMenu_SetText(self.bossDropdown, "Boss: auto-detect")
    end
    self:Refresh()
end

function Gamble:ShowWagerDetails(wager)
    self:CloseBankPanel()
    if not wager or self:IsClientWagerHidden(wager) then return end
    if self.resultComparison and self.resultComparison.id~=wager.id then self:CloseResultComparison() end
    if wager.rps and GambleRPS then GambleRPS:ShowDetails(); return end
    if wager.don and GambleDON and GambleDON.ShowDetails then GambleDON:ShowDetails(); return end
    local source=wager.rematchOf and FindWager(wager.rematchOf)
    if source and not wager.locked and not wager.result and self:CarryRematchStakes(source,wager) then AnnounceWager(wager);SaveSession() end
    if wager.mode=="BOSS_DAMAGE_SERIES" and wager.rankSingleBoss and wager.rematchOf and not wager.rankRoundFresh and not wager.result and not wager.locked and wager.awaitingStart~=false and SamePlayer(wager.host,PlayerName()) then
        self:ResetDamageRoundChoices(wager);AnnounceWager(wager);SaveSession()
    end
    self.uiTab = "DETAIL"; self.detailWagerID = wager.id; state.active = wager
    local own = OwnBet(wager)
    local preset
    for _,bet in pairs(wager.rematchParticipants or {}) do if SamePlayer(bet.bettor,PlayerName()) then preset=bet;break end end
    own=own or preset
    state.selectedType=wager.mode
    if wager.mode=="LAST_MAN_STANDING" or wager.mode=="NEXT_BOSS" then
        state.selectedBoss=nil
        for _,boss in ipairs(BOSS_FALLBACKS[ResolveInstanceDataName(wager.instanceName or "")] or state.bosses) do
            if wager.bossName and wager.bossName~="" and boss.name==wager.bossName then state.selectedBoss=boss;break end
        end
        if wager.mode=="NEXT_BOSS" and wager.context=="Automatic: next detected boss" then state.selectedBoss={name="Automatic: next detected boss",automatic=true} end
    end
    state.selectedGUID=own and own.targetGUID or nil
    if wager.mode=="ITEM_DROP" and own and own.targetItemID then state.selectedGUID="ITEM:"..own.targetItemID end
    state.selectedName=own and own.targetName or nil
    SetMoneyBoxes(own and own.stake or wager.minimum)
    if not SamePlayer(wager.host, PlayerName()) then Send("BET_READY_GET", wager.id) end
    state.seriesPicks={}
    for i,pick in ipairs(own and own.picks or {}) do state.seriesPicks[i]={guid=pick.guid,name=pick.name} end
    state.seriesStep = 1
    if IsBossSeries(wager.mode) then local pick=state.seriesPicks[1];state.selectedGUID=pick and pick.guid;state.selectedName=pick and pick.name end
    if wager.raidGame=="LOOT" then self:PrepareRaidLoot(wager) end
    self:Refresh()
end

function Gamble:SetFormAreaVisible(visible)
    if self.stakeBackground then self.stakeBackground:SetShown(visible and true or false) end
    for _, widget in ipairs({ self.typeDropdown, self.status, self.rosterHint, self.rosterScroll, self.goldBox, self.silverBox, self.copperBox, self.actionButton, self.resultsLine, self.betsTitle, self.detailsButton, self.payButton }) do
        if widget and (widget ~= self.payButton or not (InCombatLockdown and InCombatLockdown())) then widget:SetShown(visible and true or false) end
    end
    if not visible then
        self.bossDropdown:Hide(); self.itemHint:Hide(); self.previousBossButton:Hide(); self.nextBossButton:Hide(); self.seriesReviewButton:Hide(); self.cancelButton:Hide()
        if self.seriesPopup then self.seriesPopup:Hide() end
        if self.detailsPopup then self.detailsPopup:Hide() end
    end
    self:RefreshRaidNightOption()
end

function Gamble:RefreshSideSelection()
    local settingsOpen=self.settingsFrame and self.settingsFrame:IsShown()
    local ratingOpen=GambleRating and GambleRating.frame and GambleRating.frame:IsShown()
    if self.newBetTab and self.newBetTab.SetChecked then
        self.newBetTab:SetChecked(self.newBetTab.gambleSideHovered or (self.uiTab=="NEW" and not settingsOpen and not ratingOpen) or false)
    end
    if self.settingsButton and self.settingsButton.SetChecked then
        self.settingsButton:SetChecked(self.settingsButton.gambleSideHovered or settingsOpen or false)
    end
    if self.ratingButton and self.ratingButton.SetChecked then self.ratingButton:SetChecked(self.ratingButton.gambleSideHovered or ratingOpen or false) end
end

function Gamble:UpdateDamageRaceDuration(minutes)
    minutes=tonumber(minutes)
    if not minutes or minutes~=floor(minutes) or minutes<1 or minutes>30 then return false end
    local a=state.active
    if a and a.mode=="DAMAGE_RACE" and SamePlayer(a.host,PlayerName()) and a.awaitingStart~=false and not a.locked and not a.result then
        a.damageDuration=minutes*60;a.context="Duration: "..minutes.." minutes"
        Send("DMG_CONFIG",a.id,a.damageDuration);SaveSession()
    end
    return true
end

function Gamble:DamageRaceTimeText(wager,now)
    local duration=tonumber(wager.damageDuration) or ((tonumber(tostring(wager.context or ""):match("Duration: (%d+)")) or 1)*60)
    if wager.result then return "Damage Race finished" end
    if wager.locked and wager.damageEndsAt then
        now=now or (GetServerTime and GetServerTime() or time())
        local remaining=max(0,math.ceil(wager.damageEndsAt-now))
        local endTime=date and date("%H:%M:%S",wager.damageEndsAt) or tostring(wager.damageEndsAt)
        return "Ends at "..endTime.." · "..string.format("%02d:%02d",floor(remaining/60),remaining%60).." remaining"
    end
    return "Duration: "..string.format("%02d:%02d",floor(duration/60),duration%60).." · starts with the host"
end

function Gamble:WagerMoneyText(a)
    local own=OwnBet(a);local paid=own and tonumber(own.stake) or 0
    local pool=0
    for _,bet in pairs(a.bets or {}) do pool=pool+(tonumber(bet.stake) or 0) end
    return "Required stake: "..Money(a.minimum or 0).." · Paid: "..Money(paid).."\nPool: "..Money(pool)..(a.raidNight and (" · Per boss: "..Money(a.raidPerBoss or 0)) or "")
end
function Gamble:WagerPlayerCounts(a)
    local joined=tonumber(a.participantCount)
    if not joined then
        local names,cancelled={},{}
        for name,status in pairs(a.paymentStatus or {}) do if status=="CANCELLED" then cancelled[CanonicalPlayerName(name)]=true end end
        if not a.setupPending then
            for name,status in pairs(a.paymentStatus or {}) do if status~="CANCELLED" then names[CanonicalPlayerName(name)]=true end end
            for key,bet in pairs(a.bets or {}) do
                local name=CanonicalPlayerName(bet.bettor or key)
                if not cancelled[name] then names[name]=true end
            end
        end
        joined=0;for _ in pairs(names) do joined=joined+1 end
    end
    local total=max(1,GetNumGroupMembers and GetNumGroupMembers() or 0)
    if a.testMode then total=total+#(a.testPlayers or {}) end
    return joined,max(joined,total)
end
function Gamble:RefreshRunningCards(wagers)
    local frameWidth=self.frame.GetWidth and self.frame:GetWidth() or 520
    local listWidth=max(440,frameWidth-56)
    local sideInset=(listWidth-440)/2
    self.runningContent:SetWidth(listWidth)
    for _, card in ipairs(self.runningCards) do card:Hide() end
    if self.emptyRunningCard then self.emptyRunningCard:Hide() end
    self.runningTitle:SetText("Active Bets (" .. #wagers .. ")")
    if #wagers == 0 then
        local card = self.emptyRunningCard
        if not card then
            card = CreateFrame("Frame", nil, self.runningContent, "BackdropTemplate")
            card:EnableMouseWheel(true);card:SetScript("OnMouseWheel",self.runningWheel)
            card:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 12 })
            card.text = card:CreateFontString(nil, "OVERLAY", "GameFontDisable")
            card.text:SetPoint("CENTER")
            self.emptyRunningCard = card
        end
        card:ClearAllPoints();card:SetPoint("TOPLEFT", sideInset, -2); card:SetSize(440, 90); card.text:SetText("No active bets.")
        if GambleUIStyle then GambleUIStyle:BetCard(card,false) end
        card:Show()
        self.runningContent:SetHeight(96); return
    end
    local cardOffset=0
    for index, wager in ipairs(wagers) do
        local card = self.runningCards[index]
        if not card then
            card = CreateFrame("Button", nil, self.runningContent, "BackdropTemplate")
            card:EnableMouseWheel(true);card:SetScript("OnMouseWheel",self.runningWheel)
            card:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
            card:SetBackdropColor(.04,.04,.04,1);card:SetBackdropBorderColor(.16,.16,.16,1)
            card.title = card:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge"); card.title:SetPoint("TOPLEFT", 14, -12); card.title:SetPoint("TOPRIGHT", -14, -12); card.title:SetJustifyH("CENTER");card.title:SetWordWrap(false)
            card.context = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); card.context:SetPoint("TOPLEFT", 14, -38); card.context:SetPoint("TOPRIGHT", -14, -38); card.context:SetJustifyH("CENTER")
            card.pick = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); card.pick:SetPoint("TOPLEFT", 14, -58); card.pick:SetPoint("TOPRIGHT", -14, -58); card.pick:SetJustifyH("CENTER")
            card.age = card:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall"); card.age:SetPoint("BOTTOMLEFT", 14, 12)
            card.players=card:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall");card.players:SetPoint("BOTTOM",0,12);card.players:SetWidth(140);card.players:SetJustifyH("CENTER")
            card.running = card:CreateFontString(nil, "OVERLAY", "GameFontNormal"); card.running:SetPoint("BOTTOMRIGHT", -14, 12); card.running:SetText("|cff55ff55RUNNING|r")
            card.statusDot = card:CreateTexture(nil, "OVERLAY"); card.statusDot:SetSize(16, 16); card.statusDot:SetPoint("RIGHT", card.running, "LEFT", -5, 0); card.statusDot:SetAtlas("AlliedRace-UnlockingFrame-Checkmark", false)
            card:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight","ADD")
            local highlight=card:GetHighlightTexture();if highlight then highlight:SetAlpha(.12) end
            card:SetScript("OnEnter",function(self) self.gambleHovered=true;if GambleUIStyle and self.wager then GambleUIStyle:BetCard(self,not self.wager.result) end end)
            card:SetScript("OnLeave",function(self) self.gambleHovered=false;if GambleUIStyle and self.wager then GambleUIStyle:BetCard(self,not self.wager.result) end end)
            card:SetScript("OnHide",function(self) self.gambleHovered=false end)
            card:SetScript("OnUpdate",function(self,elapsed)
                if not self.wager or self.wager.result or self.wager.mode~="DAMAGE_RACE" then return end
                self.clockElapsed=(self.clockElapsed or 0)+elapsed
                if self.clockElapsed>=1 then self.clockElapsed=0;self.context:SetText(Gamble:DamageRaceTimeText(self.wager)) end
            end)
            card:SetScript("OnClick", function(self)
                Gamble:ShowWagerDetails(self.wager)
            end)
            self.runningCards[index] = card
        end
        card.wager = wager; card:ClearAllPoints(); card:SetPoint("TOPLEFT", sideInset, -2-cardOffset); card:SetSize(440, 190)
        card.pick:SetWordWrap(true);card.pick:SetHeight(78);card.pick:SetJustifyV("TOP")
        if GambleUIStyle then GambleUIStyle:BetCard(card,not wager.result) end
        local own = not wager.don and OwnBet(wager) or nil
        local cardTitle = WagerLabel(wager)
        if wager.mode~="ITEM_DROP" and wager.mode~="NEXT_BOSS" and not wager.don and not IsBossSeries(wager.mode) and wager.bossName and wager.bossName ~= "" then
            cardTitle = cardTitle .. " – " .. wager.bossName
        end
        card.title:SetText((wager.testMode and "[LOCAL TEST] " or "")..cardTitle)
        local instance=wager.instanceName
        if not card.instance then
            card.instance=card:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
            card.instance:SetPoint("TOPLEFT",14,-35);card.instance:SetPoint("TOPRIGHT",-14,-35);card.instance:SetJustifyH("CENTER")
        end
        card.instance:SetText(instance or "");card.instance:SetShown(instance and instance~="" or false)
        local contextY=instance and instance~="" and -54 or -38
        card.context:ClearAllPoints();card.context:SetPoint("TOPLEFT",14,contextY);card.context:SetPoint("TOPRIGHT",-14,contextY)
        card.pick:ClearAllPoints();card.pick:SetPoint("TOPLEFT",14,contextY-20);card.pick:SetPoint("TOPRIGHT",-14,contextY-20)
        if wager.rps then
            card.context:SetText(wager.context or "Mehrspieler")
            card.pick:SetText(wager.minimum==0 and GambleUIStyle.FreeModeText or ("Stake per player: "..Money(wager.minimum).."\nPool: "..Money(wager.pool or 0)))
        elseif wager.don then
            card.context:SetText(wager.context or "Multiplayer dice game")
            card.pick:SetText(wager.minimum==0 and GambleUIStyle.FreeModeText or wager.summary or "")
        else
            card.context:SetText((wager.bossName and wager.bossName ~= "" and ("Boss: " .. wager.bossName)) or (wager.context and wager.context ~= "" and wager.context) or "Boss: auto-detect")
            local prediction=own and (own.targetName and (wager.mode=="ITEM_DROP" and own.targetName or DisplayName(own.targetName)) or "Boss series selected") or "not joined"
            card.pick:SetText("Your prediction: " .. prediction .. "\n\n" .. (wager.mode=="DAMAGE_RACE" and wager.minimum==0 and GambleUIStyle.FreeModeText or self:WagerMoneyText(wager)))
        end
        if wager.mode=="DAMAGE_RACE" then card.context:SetText(self:DamageRaceTimeText(wager)) end
        card.context:SetWordWrap(true)
        if wager.result then card.context:SetText(self:WagerWinnerText(wager)) end
        local contextHeight=card.context.GetStringHeight and max(14,card.context:GetStringHeight()) or 14
        local extra=max(0,contextHeight-14)
        card.pick:ClearAllPoints();card.pick:SetPoint("TOPLEFT",14,contextY-contextHeight-6);card.pick:SetPoint("TOPRIGHT",-14,contextY-contextHeight-6)
        card:SetHeight(190+extra);cardOffset=cardOffset+200+extra
        card.age:SetText("Age: " .. FormatDuration(time() - WagerStartedAt(wager)))
        local joined,total=self:WagerPlayerCounts(wager)
        card.players:SetText("Players: "..joined.." / "..total)
        if wager.result then
            card.running:SetText("|cff85898dFINISHED|r")
            card.statusDot:Hide()
        else
            card.running:SetText("|cff82c5ffRUNNING|r")
            card.statusDot:Show()
        end
        card:Show()
    end
    self.runningContent:SetHeight(max(1,cardOffset))
end

function Gamble:RefreshBettingNavigation()
    local wagers = ActiveWagers()
    if not self.uiTab then
        self.uiTab="RUNNING";self.detailWagerID=nil;state.active=nil
    end
    local runningView = self.uiTab == "RUNNING"
    local liveCount=0
    for _,wager in ipairs(wagers) do if not wager.result then liveCount=liveCount+1 end end
    local hasLiveBet=liveCount>0
    if GambleUIStyle then GambleUIStyle:BetNavigation(self,self.uiTab=="NEW",hasLiveBet) end
    self.runningBetsTab:SetText("Active Bets "..liveCount.."/"..#wagers)
    self.activeBanner:Hide()
    self.runningTitle:Hide(); self.runningScroll:SetShown(runningView)
    if runningView then self:RefreshRunningCards(wagers) end
    return runningView
end

function Gamble:RefreshLMSBossHeader(a)
    if not a or (a.mode~="LAST_MAN_STANDING" and a.mode~="NEXT_BOSS") or a.result then return end
    local name=a.bossName and a.bossName~="" and a.bossName or a.encounterName
    if (not name or name=="") and a.mode=="NEXT_BOSS" and a.context=="Automatic: next detected boss" then name="Automatic: next detected boss" end
    if (not name or name=="") and state.selectedBoss then name=state.selectedBoss.name end
    if not name or name=="" then return end
    local boss
    for _,entry in ipairs(BOSS_FALLBACKS[ResolveInstanceDataName(a.instanceName or "")] or state.bosses) do if entry.name==name then boss=entry;break end end
    boss=boss or {name=name,encounterID=a.bossEncounterID}
    if not self.seriesSelectedFace then
        local portrait=CreateFrame("Frame",nil,self.frame)
        portrait:SetSize(66,66);portrait:SetPoint("TOPLEFT",18,-115)
        self.seriesSelectedPortrait=portrait
        local face=portrait:CreateTexture(nil,"ARTWORK");face:SetSize(66,66);face:SetPoint("CENTER")
        if portrait.CreateMaskTexture then
            local mask=portrait:CreateMaskTexture();mask:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask");mask:SetAllPoints(face);face:AddMaskTexture(mask)
        end
        self.seriesSelectedFace=face
    end
    self.seriesSelectedPortrait:Show();self.seriesSelectedFace:Show()
    if GambleBossPortraits then
        GambleBossPortraits:Set(self.seriesSelectedFace,{name=boss.name,npcID=boss.npcID,instanceName=a.instanceName})
        GambleBossPortraits:DecorateRare(self.seriesSelectedPortrait,self.seriesSelectedFace,GambleData.IsRareBoss(boss))
        self.seriesSelectedPortrait.rareDragon:SetSize(92.4,92.4)
    end
    self.status:ClearAllPoints();self.status:SetPoint("TOPLEFT",92,-143);self.status:SetPoint("TOPRIGHT",-18,-143);self.status:SetJustifyH("LEFT")
    self.status:SetText(boss.name.."\nStake: "..Money(a.minimum))
end

function Gamble:IsRaidNightInstance(a)
    local name=a and a.instanceName or BettingCreationInstanceName()
    local entry=name and GambleInstanceCatalog and GambleInstanceCatalog.entries[ResolveInstanceDataName(name)]
    return entry and entry.kind=="RAID" or false
end
function Gamble:SetBossRankTop(value)
    if not value or value~=floor(value) or value<1 or value>40 or self:IsBossConfigurationLocked(state.active) then return false end
    local a=state.active
    if a and (a.mode~="BOSS_DAMAGE_SERIES" or not a.setupPending or not SamePlayer(a.host,PlayerName())) then return false end
    state.rankTop=value
    if a and a.rankTop~=value then
        a.rankTop=value;a.rankPlaces=nil;a.raidPlaces=nil;self:ResetDamageRoundChoices(a);AnnounceWager(a)
    end
    SaveSession();self:Refresh();return true
end
function Gamble:RefreshRankTopField()
    if not self.rankTopFrame then return end
    local a=state.active
    local damage=(a and a.mode or state.selectedType)=="BOSS_DAMAGE_SERIES"
    local editable=not a or (a.setupPending and SamePlayer(a.host,PlayerName()))
    local shown=damage and editable and self.actionButton:IsShown() and (self.uiTab=="NEW" or self.uiTab=="DETAIL") and not (not a and state.instanceBrowserOpen)
    self.rankTopFrame:SetShown(shown and true or false)
    if shown and not self.rankTopInvalid then
        local text=tostring(a and a.rankTop or state.rankTop or 3)
        if self.rankTopBox:GetText()~=text then self.updatingRankTop=true;self.rankTopBox:SetText(text);self.updatingRankTop=nil end
    end
end
function Gamble:RefreshDamageSetupPortrait(a)
    if not a or a.mode~="BOSS_DAMAGE_SERIES" or not a.setupPending then return end
    local boss=a.bosses[state.seriesStep]
    if not boss then return end
    if not self.seriesSelectedFace then
        self.seriesSelectedPortrait=CreateFrame("Frame",nil,self.frame);self.seriesSelectedPortrait:SetSize(66,66);self.seriesSelectedPortrait:SetPoint("TOPLEFT",18,-115)
        self.seriesSelectedFace=self.seriesSelectedPortrait:CreateTexture(nil,"ARTWORK");self.seriesSelectedFace:SetSize(66,66);self.seriesSelectedFace:SetPoint("CENTER")
        if self.frame.CreateMaskTexture then local mask=self.frame:CreateMaskTexture();mask:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask");mask:SetAllPoints(self.seriesSelectedFace);self.seriesSelectedFace:AddMaskTexture(mask) end
    end
    self.seriesSelectedPortrait:Show();self.seriesSelectedFace:Show()
    if GambleBossPortraits then
        GambleBossPortraits:Set(self.seriesSelectedFace,{name=boss.name,npcID=boss.npcID,instanceName=a.instanceName})
        GambleBossPortraits:DecorateRare(self.seriesSelectedPortrait,self.seriesSelectedFace,GambleData.IsRareBoss(boss));self.seriesSelectedPortrait.rareDragon:SetSize(92.4,92.4)
    end
    self.status:ClearAllPoints();self.status:SetPoint("TOPLEFT",92,-143);self.status:SetPoint("TOPRIGHT",-18,-143);self.status:SetJustifyH("LEFT")
    self.status:SetText(boss.name.."\n"..self:WagerMoneyText(a))
end
function Gamble:SetRaidNightEnabled(enabled)
    local a=state.active
    if self:IsBossConfigurationLocked(a) then return false end
    if enabled and not self:IsRaidNightInstance(a) then state.raidNightEnabled=false;self:Refresh();return false end
    if not a then state.raidNightEnabled=enabled;self:Refresh();return true end
    local mode=a.creationMode or (a.raidGame=="DEATH" and "NEXT_BOSS" or a.raidGame=="LOOT" and "ITEM_DROP" or a.mode)
    if not a.setupPending or not SamePlayer(a.host,PlayerName()) or not GambleRaidNight:Supported(mode) then self:Refresh();return false end
    a.creationMode=mode;a.reserveOnOpen=true;a.raidNight=enabled or nil
    a.raidGame=enabled and (mode=="NEXT_BOSS" and "DEATH" or mode=="ITEM_DROP" and "LOOT" or "DAMAGE") or nil
    a.mode=enabled and (mode=="BOSS_DAMAGE_SERIES" and mode or "BOSS_SERIES") or mode
    if enabled then
        a.rankBossPool=a.rankBossPool or a.bosses
        if #a.rankBossPool==0 then a.rankBossPool={};for i,boss in ipairs(state.bosses) do a.rankBossPool[i]=boss end end
        a.bosses={};for _,boss in ipairs(a.rankBossPool) do if not (a.rankBossExcluded or {})[boss.name] then a.bosses[#a.bosses+1]=boss end end
        a.raidPerBoss=CurrentStake();a.minimum=a.raidPerBoss*#a.bosses;a.raidBankPercent=10
    else a.minimum=CurrentStake();a.raidPerBoss=nil end
    a.rankSingleBoss=false;a.rankListSignature=nil;a.readyStatus={};state.raidNightEnabled=enabled
    state.seriesPicks={};state.seriesStep=1
    if enabled then state.seriesPicks=a.raidGame=="DAMAGE" and GambleDamageBets:PreparePicks(a,{}) or GambleRaidNight:PreparePicks(a,{}) end
    AnnounceWager(a);SaveSession();self:Refresh();return true
end
function Gamble:RefreshRaidNightOption()
    if not self.raidNightCheck then return end
    local current=state.active
    local supported=GambleRaidNight and (current and current.raidNight or GambleRaidNight:Supported(current and (current.creationMode or current.mode) or state.selectedType))
    local creating=not current and self.uiTab=="NEW"
    local raidInstance=self:IsRaidNightInstance(current)
    if creating and not raidInstance then state.raidNightEnabled=false end
    local formReady=self.actionButton and self.actionButton:IsShown() and supported and raidInstance and not (creating and state.instanceBrowserOpen)
    self.raidNightCheck:SetShown(self.frame and self.frame:IsShown() and formReady and (creating or (self.uiTab=="DETAIL" and current and not current.result)) or false)
    self.raidNightCheck:SetChecked(current and current.raidNight or (creating and state.raidNightEnabled) or false)
    self.raidNightCheck:SetEnabled(supported and (creating or (current and current.setupPending and SamePlayer(current.host,PlayerName()))) and true or false)
    self.raidNightCheck:ClearAllPoints();self.raidNightCheck:SetPoint("RIGHT",self.actionButton,"LEFT",-88,0)
    self.raidNightCheck:SetFrameLevel(self.frame:GetFrameLevel()+20)
    local compact=self.raidNightCheck:IsShown()
    for i,box in ipairs({self.goldBox,self.silverBox,self.copperBox}) do
        box:ClearAllPoints();box:SetPoint("TOPLEFT",compact and (26+(i-1)*60) or (32+(i-1)*90),-380);box:SetWidth(compact and 34 or 54)
    end
    self:RefreshRankTopField()
end
function Gamble:Refresh()
    -- Multi-wager events update data first; rebuild the shared UI once afterwards.
    if state.dispatchingWagers then return end
    if self.actionButton then self.actionButton:ClearAllPoints();self.actionButton:SetPoint("TOPRIGHT",-28,-378) end
    self:PruneTestPayments()
    self:RefreshBossChoiceNotice()
    self:RefreshInstanceResetButton()
    if self.rematchButton then self.rematchButton:Hide() end
    if self.rankSyncButton then self.rankSyncButton:Hide() end
    if self.activeBossCount then self.activeBossCount:Hide() end
    if self.bossSyncStatus then self.bossSyncStatus:Hide() end
    self:RecordRating()
    if GambleInstanceBrowser then GambleInstanceBrowser:Hide(self) end
    if self.itemBossStrip then self.itemBossStrip:Hide() end
    if self.itemLootFrame then self.itemLootFrame:Hide() end
    GambleDamageBets.main=self
    if not self.frame then return end
    self:RefreshClientLeaveButton(nil)
    if self.seriesSelectedFace then self.seriesSelectedFace:Hide() end
    if self.seriesSelectedPortrait then self.seriesSelectedPortrait:Hide() end
    if self.seriesNavigationBackground then self.seriesNavigationBackground:Hide() end
    if self.status then
        self.status:ClearAllPoints();self.status:SetPoint("TOPLEFT",18,-171);self.status:SetPoint("TOPRIGHT",-18,-171)
    end
    if GambleUIStyle then GambleUIStyle:SetBetActive(self.actionButton,false) end
    if self.finishSeriesButton then self.finishSeriesButton:Hide() end
    if GambleRPS then GambleRPS:SyncSettlement() end
    if GambleBankSecurity and GambleBankSecurity.GetOpenPayments then
        local don=GambleDON and GambleDON.GetRunningCard and GambleDON:GetRunningCard()
        for _,payment in ipairs(GambleBankSecurity:GetOpenPayments()) do
            local queued=false
            for _,existing in ipairs(state.payments) do
                if existing.wagerID==payment.wagerID and SamePlayer(existing.name,payment.name) and existing.amount==payment.amount then queued=true; break end
            end
            if not queued and not (don and don.id=="DON:"..payment.wagerID) then state.payments[#state.payments+1]=payment end
        end
    end
    self.rulesText:SetShown(self.uiTab == "NEW" and state.selectedType ~= nil and state.selectedType ~= "DOUBLE_OR_NOTHING" and state.selectedType ~= "ROCK_PAPER_SCISSORS")
    if state.selectedType then self.rulesText:SetText(self:GetRules(state.selectedType)) end
    if GambleBankSecurity then GambleBankSecurity:SyncFromRuntime(state.wagers, state.payments, PlayerName()) end
    if GambleDON and GambleDON.SetMainController then GambleDON:SetMainController(self) end
    if GambleRPS then GambleRPS:SetMainController(self); GambleRPS:HideEmbedded() end
    self:RefreshVersionLabel()
    self:RefreshWinnerPopup()
    self:RefreshEscrowPopup()
    if self.uiTab == "NEW" then state.active = nil
    elseif self.uiTab == "RPS_DETAIL" then state.active=nil
    elseif self.uiTab == "DETAIL" and self.detailWagerID then state.active = FindWager(self.detailWagerID) end
    self:RefreshRaidNightOption()
    local runningListVisible = self:RefreshBettingNavigation()
    if GambleDamageRace then GambleDamageRace:Render(self, state.active, state.active and state.active.mode or state.selectedType, state.active and SamePlayer(state.active.host, PlayerName())) end
    local showInstance=self.uiTab=="NEW" and not state.active and (IsBossSeries(state.selectedType) or state.selectedType=="NEXT_BOSS" or state.selectedType=="LAST_MAN_STANDING" or state.selectedType=="ITEM_DROP" or IsEncounterBetMode(state.selectedType)) or false
    self.instanceDropdown:SetShown(showInstance and not GambleInstanceBrowser)
    if state.active and state.active.awaitingStart and SamePlayer(state.active.host,PlayerName()) and self:CanStartBet(state.active) then
        self:StartReadyBet(state.active, true)
    end
    self:UpdateUnstartedSeries()
    if GambleReadyCheck then GambleReadyCheck:Render(self, state.active, self.uiTab == "DETAIL" and not runningListVisible, SamePlayer, PlayerName(), Send) end
    if runningListVisible then
        self:SetFormAreaVisible(false)
        if GambleDON and GambleDON.HideEmbedded then GambleDON:HideEmbedded() end
        self:RefreshDetailsPopup(nil)
        return
    end
    local rpsView=(self.uiTab=="NEW" and state.selectedType=="ROCK_PAPER_SCISSORS") or self.uiTab=="RPS_DETAIL"
    if rpsView and GambleRPS then
        self:SetFormAreaVisible(false); self.typeDropdown:SetShown(self.uiTab=="NEW")
        if GambleDON then GambleDON:HideEmbedded() end
        GambleRPS:RenderEmbedded(self,self.uiTab=="NEW");if self.uiTab=="RPS_DETAIL" then self:RefreshClientLeaveButton(GambleRPS:GetRunningCard()) end; self:RefreshDetailsPopup(nil); return
    end
    local donView = (self.uiTab == "NEW" and state.selectedType == "DOUBLE_OR_NOTHING") or self.uiTab == "DON_DETAIL"
    if donView and GambleDON and GambleDON.RenderEmbedded then
        self:SetFormAreaVisible(false)
        self.typeDropdown:SetShown(self.uiTab == "NEW")
        GambleDON:RenderEmbedded(self, self.uiTab == "NEW")
        if self.uiTab=="DON_DETAIL" then self:RefreshClientLeaveButton(GambleDON:GetRunningCard()) end
        self:RefreshDetailsPopup(nil)
        return
    elseif GambleDON and GambleDON.HideEmbedded then GambleDON:HideEmbedded() end
    self:SetFormAreaVisible(true)
    if showInstance and GambleInstanceBrowser then
        local selected=state.preselectedInstance
        if GambleInstanceBrowser:Render(self,state.creationCategory,selected,state.instanceBrowserOpen,selected and self:HasInstanceProgress(selected)) then
            self:RefreshDetailsPopup(nil);return
        end
    end
    local activeBeforeRoster = state.active
    if activeBeforeRoster and activeBeforeRoster.mode == "ITEM_DROP" and #state.lootItems == 0 then
        LoadCurrentInstanceBosses()
        for _, boss in ipairs(state.bosses) do
            if (activeBeforeRoster.bossEncounterID and boss.encounterID == activeBeforeRoster.bossEncounterID) or BossNameMatches(boss.name, activeBeforeRoster.bossName) then
                state.selectedBoss = boss; LoadBossLoot(boss); break
            end
        end
    end
    if activeBeforeRoster and IsBossSeries(activeBeforeRoster.mode) and not activeBeforeRoster.result and #state.seriesPicks == 0 then
        for _, bet in pairs(activeBeforeRoster.bets or {}) do
            if SamePlayer(bet.bettor, PlayerName()) and bet.picks then
                for i, pick in ipairs(bet.picks) do state.seriesPicks[i] = { guid = pick.guid, name = pick.name } end
                break
            end
        end
    end
    state.seriesPicks=GambleDamageBets:PreparePicks(state.active,state.seriesPicks)
    if state.active and state.active.raidNight and state.active.raidGame~="DAMAGE" then state.seriesPicks=GambleRaidNight:PreparePicks(state.active,state.seriesPicks) end
    self:RefreshRoster()
    local a = state.active
    self.typeDropdown:SetShown(self.uiTab ~= "DETAIL")
    if a then UIDropDownMenu_DisableDropDown(self.typeDropdown) else UIDropDownMenu_EnableDropDown(self.typeDropdown) end
    local configured = a or state.selectedType
    if not a and not state.preselectedInstance then
        local automatic=BettingCreationInstanceName()
        UIDropDownMenu_SetText(self.instanceDropdown,automatic and ("Automatic: "..automatic) or "Instance: automatic")
    end
    local bossMode = a and (a.mode == "NEXT_BOSS" or a.mode == "LAST_MAN_STANDING" or a.mode == "ITEM_DROP" or IsEncounterBetMode(a.mode))
    local itemMode = a and a.mode == "ITEM_DROP"
    local seriesEditing = (a and IsBossSeries(a.mode) and not a.rankSingleBoss and not a.result) and true or false
    local seriesBosses = a and IsBossSeries(a.mode) and a.bosses or state.bosses
    self:RefreshSeriesSummary(seriesEditing or (a and a.mode=="BOSS_DAMAGE_SERIES" and a.result and not a.result.cancelled and SamePlayer(a.host,PlayerName())) or (a and self.resultComparison and self.resultComparison.id==a.id), seriesBosses)
    local pickerMode=a and a.mode or state.selectedType
    local lmsPicker=pickerMode=="LAST_MAN_STANDING" or pickerMode=="NEXT_BOSS" or (pickerMode=="BOSS_DAMAGE_SERIES" and a and (a.rankSingleBoss or (a.result and not a.raidNight)))
    if lmsPicker and not (a and a.result and not SamePlayer(a.host,PlayerName())) then self:RefreshLMSBossPicker() end
    self.previousBossButton:SetShown(seriesEditing); self.nextBossButton:SetShown(seriesEditing)
    if self.seriesNavigationBackground then self.seriesNavigationBackground:SetShown(seriesEditing) end
    if self.rankSyncButton and not lmsPicker then self.rankSyncButton:SetShown(a and (a.mode=="BOSS_DAMAGE_SERIES" or a.raidNight) and SamePlayer(a.host,PlayerName()) and a.rankManualSyncNeeded and not a.setupPending and not a.result and ((a.awaitingStart~=false and not a.locked) or a.pendingRaidBosses or a.pendingSeriesBosses) or false) end
    if seriesEditing then
        if state.seriesStep > 1 then self.previousBossButton:Enable() else self.previousBossButton:Disable() end
        if state.seriesStep < #seriesBosses then self.nextBossButton:Enable() else self.nextBossButton:Disable() end
    end
    local hostSetup = a and a.setupPending and SamePlayer(a.host, PlayerName())
    self.bossDropdown:SetShown(bossMode and (self.uiTab ~= "DETAIL" or hostSetup) and true or false)
    if lmsPicker then self.bossDropdown:Hide() end
    self.itemHint:SetShown(itemMode and not a and not state.selectedBoss)
    if a and not hostSetup then UIDropDownMenu_DisableDropDown(self.bossDropdown) else UIDropDownMenu_EnableDropDown(self.bossDropdown) end
    self.rosterHint:SetShown(a and not GambleDamageBets:IsMode(a.mode) or false)
    self.rosterScroll:SetShown(a and true or false)
    self:RefreshItemBossPicker()
    self.goldBox:SetShown(configured and true or false)
    self.silverBox:SetShown(configured and true or false)
    self.copperBox:SetShown(configured and true or false)
    self.actionButton:SetShown(configured and true or false)
    self:RefreshRaidNightOption()
    if self.stakeBackground then self.stakeBackground:SetShown(configured and true or false) end
    local canFinishSeries = a and IsBossSeries(a.mode) and not a.rankSingleBoss and (a.locked or (a.raidNight and not a.setupPending and a.awaitingStart==false)) and not a.result and SamePlayer(a.host, PlayerName())
    self.cancelButton:SetShown(a and SamePlayer(a.host, PlayerName()) and (a.result or not a.locked or canFinishSeries))
    self.cancelButton:Enable(); self.cancelButton:SetText(a and a.result and "Delete Bet" or (a and a.cancelVote and "Withdraw cancellation request" or "Cancel Bet"))
    self:RefreshClientLeaveButton(a)
    if self.finishSeriesButton then self.finishSeriesButton:SetShown(canFinishSeries and not a.cancelVote or false);self.finishSeriesButton:SetText(a and a.raidNight and "Finish Raid Night" or "Finish Series") end
    if not a then
        if not state.selectedType then
            self.status:SetText("Search above and select a bet type.")
        else
            self.status:SetText("Set the minimum stake first. Configure the bet in the lobby.")
        end
        if state.selectedType=="ITEM_DROP" then
            for _,boss in ipairs(state.bosses) do if boss.defeated then self.status:SetText("DOWN marks saved kills. Clear boss progress for a fresh run.");break end end
        end
        self.actionButton:SetText("Create Game"); self.actionButton:Enable()
        self.betsText:SetText("Creating the bet opens a lobby for your group.")
        self:RefreshDetailsPopup(nil)
        if CurrentStake() <= 0 and state.selectedType~="DAMAGE_RACE" then self.actionButton:Disable() end
        if CurrentStake() > PlayerMoney() then self.actionButton:Disable(); self.actionButton:SetText("Not Enough Gold") end
        if self.rankTopInvalid and state.selectedType=="BOSS_DAMAGE_SERIES" then self.actionButton:Disable();self.actionButton:SetText("Choose Top 1-40") end
        if state.selectedType=="ITEM_DROP" and state.allBossesDefeated then self.actionButton:Disable();self.actionButton:SetText("All bosses DOWN") end
        if state.selectedType=="ITEM_DROP" and state.selectedBoss and state.selectedBoss.defeated then
            self.actionButton:Disable();self.actionButton:SetText("Boss is DOWN")
            self.status:SetText("Loot preview: this boss is DOWN. Clear boss progress for a fresh run.")
        end
        if not (InCombatLockdown and InCombatLockdown()) then
            if #state.payments > 0 then local payment=self:GetGroupedPayment(); self.payButton:Enable(); self.payButton:SetText("Pay: " .. DisplayName(payment.name) .. " " .. Money(payment.amount)) else self.payButton:Disable(); self.payButton:SetText("No pending payment") end
        end
        return
    end
    state.selectedType = a.mode
    UIDropDownMenu_SetText(self.typeDropdown, WagerLabel(a))
    if a.mode == "NEXT_BOSS" or a.mode == "LAST_MAN_STANDING" or a.mode == "ITEM_DROP" or IsEncounterBetMode(a.mode) then UIDropDownMenu_SetText(self.bossDropdown, a.bossName ~= "" and ("Boss: " .. a.bossName) or "Boss: auto-detect") end
    if a.setupPending then
        if SamePlayer(a.host, PlayerName()) then
            if IsBossSeries(a.mode) then
                local boss = a.bosses[state.seriesStep]
                self.status:SetText(a.mode=="BOSS_DAMAGE_SERIES" and "Select one boss on the right, then click Open Lobby." or (SeriesPicksComplete(state.seriesPicks, a.bosses) and "Setup complete – open the lobby for participation." or (boss and ("Boss " .. state.seriesStep .. "/" .. #a.bosses .. ": " .. boss.name .. " – choose your prediction.") or "No boss list available.")))
                if a.raidNight then
                    a.raidPerBoss=CurrentStake();a.minimum=a.raidPerBoss*#a.bosses
                    if a.testMode then for _,bet in pairs(a.bets) do bet.stake=a.minimum end end
                    self.status:SetText("Per boss: "..Money(a.raidPerBoss).." x "..#a.bosses.." bosses = "..Money(a.minimum).." per player\nBank: 10%; remaining 90% by correct predictions. Unplayed bosses are refunded.")
                end
            elseif a.mode == "ITEM_DROP" then
                self.status:SetText(not state.selectedBoss and "Select the boss, then your item." or WagerLabel({mode="ITEM_DROP",bossName=state.selectedBoss.name}).." Choose your item.")
            else
                self.status:SetText((a.mode == "NEXT_BOSS" or a.mode == "LAST_MAN_STANDING" or IsEncounterBetMode(a.mode)) and "Select the boss and your prediction, then open the lobby." or "Choose your prediction, then open the lobby.")
            end
            self.actionButton:SetText("Open Lobby"); self.actionButton:Enable()
            if self.rankTopInvalid and a.mode=="BOSS_DAMAGE_SERIES" then self.actionButton:Disable();self.actionButton:SetText("Choose Top 1-40") end
            if a.rankSingleBoss and #a.bosses~=1 then self.actionButton:Disable();self.actionButton:SetText("Choose Boss First") end
            if IsBossSeries(a.mode) and a.mode~="BOSS_DAMAGE_SERIES" and not SeriesPicksComplete(state.seriesPicks, a.bosses) then self.actionButton:Disable() end
            if not IsBossSeries(a.mode) and not state.selectedGUID then self.actionButton:Disable(); self.actionButton:SetText("Choose Prediction First") end
            if (a.mode == "NEXT_BOSS" or a.mode == "LAST_MAN_STANDING" or a.mode == "ITEM_DROP" or IsEncounterBetMode(a.mode)) and not state.selectedBoss then self.actionButton:Disable(); self.actionButton:SetText("Choose Boss First") end
        else
            self.status:SetText("The lobby is open. The host is configuring the bet.")
            self.actionButton:SetText("Join & Pay Stake"); self.actionButton:Enable()
            if IsBossSeries(a.mode) then
                if not SeriesPicksComplete(state.seriesPicks, a.bosses) then self.actionButton:Disable(); self.actionButton:SetText("Choose Boss Predictions First") end
            elseif not state.selectedGUID then self.actionButton:Disable(); self.actionButton:SetText("Choose Prediction First") end
            if CurrentStake() < a.minimum then self.actionButton:Disable(); self.actionButton:SetText("Minimum " .. Money(a.minimum)) end
            if OwnBet(a) and not state.pendingJoin and CurrentStake() <= OwnBet(a).stake then self.actionButton:Hide() end
        end
    elseif a.result then
        self.status:SetText(a.result.encounterBet and (a.result.ambiguous and a.result.name or ("Result: " .. tostring(a.result.outcome or "finished"))) or (a.result.lms and (a.result.void and a.result.name or ("LAST MAN STANDING: " .. a.result.name)) or (a.result.series and "Boss series complete – see the final scores below." or (a.result.item and (a.result.itemMiss and "No correct item prediction – jackpot rolls over." or ("Match: " .. a.result.name)) or (a.result.void and ("Bet finished: " .. a.result.name) or ("Result: " .. DisplayName(a.result.name) .. " died first."))))))
        if a.raidNight then self.status:SetText(a.result.name) end
        if a.result.encounterBet and a.result.ambiguous and SamePlayer(a.host, PlayerName()) then
            self.actionButton:SetText(state.selectedGUID and "Confirm Host Result" or "Choose Winning Option")
            self.actionButton:SetEnabled(EncounterOption(a.mode, state.selectedGUID) and true or false)
        else self.actionButton:SetText("Back to Active Bets"); self.actionButton:Enable() end
        if self:CanRematch(a) then
            if not self.rematchButton then
                local button=CreateFrame("Button",nil,self.frame,"UIPanelButtonTemplate")
                button:SetSize(150,24)
                button:SetScript("OnClick",function() Gamble:RematchWager(state.active) end)
                self.rematchButton=button
            end
            self.rematchButton:ClearAllPoints()
            if a.mode=="NEXT_BOSS" or a.mode=="LAST_MAN_STANDING" or a.rankSingleBoss then
                self.rematchButton:SetParent(self.seriesPopup);self.rematchButton:SetPoint("BOTTOM",0,12)
            else self.rematchButton:SetParent(self.frame);self.rematchButton:SetPoint("BOTTOMRIGHT",-56,16) end
            self.rematchButton:SetText(a.rematchID and "Open Rematch" or "Rematch (No Winner)");self.rematchButton:Show()
        end
    elseif a.mode == "LAST_MAN_STANDING" and a.lmsAmbiguous then
        self.status:SetText("AMBIGUOUS – first death could not be determined. The host must review the result.")
        if SamePlayer(a.host, PlayerName()) then
            self.actionButton:SetText(state.selectedGUID and "Confirm LMS Result" or "Choose Candidates")
            self.actionButton:SetEnabled(state.selectedGUID and true or false)
        else
            self.actionButton:SetText("Host Reviewing Result"); self.actionButton:Disable()
        end
    elseif a.cancelVote then
        self.status:SetText("Cancellation requested – awaiting participant approval.")
        self.actionButton:SetText("Vote in Progress"); self.actionButton:Disable()
    elseif a.locked and not IsBossSeries(a.mode) then
        if IsEncounterBetMode(a.mode) then
            local tracker = a.encounterTracker or {}
            local live
            if a.mode == "BOSS_HP_WIPE" then live = tracker.lastBossHP and string.format("Boss HP: %.1f %%", tracker.lastBossHP) or "Boss HP: --"
            elseif a.mode == "PULL_TIMER_DEATH" then
                local elapsed = max(0, (GetTime and GetTime() or time()) - (tracker.startedAt or (GetTime and GetTime() or time())))
                live = tracker.firstDeath and string.format("First Death: %s – %.2fs", DisplayName(tracker.firstDeath.name), tracker.firstDeath.elapsed or 0) or string.format("Timer: %02d:%04.1f · First Death: --", floor(elapsed / 60), elapsed % 60)
            else live = "Deaths: " .. tostring(tracker.totalDeaths or 0) end
            self.status:SetText(BetLabel(a.mode) .. " – " .. live .. " · Betting closed.")
        elseif a.mode=="ITEM_DROP" then
            self.status:SetText(WagerLabel(a).." · Betting closed.")
        else
            self.status:SetText(IsBossSeries(a.mode) and ("Boss series in progress – " .. (a.completedBosses or 0) .. "/" .. #a.bosses .. " scored.") or (((a.mode == "NEXT_BOSS" or a.mode == "LAST_MAN_STANDING") and ("Boss encounter " .. (a.encounterName or a.bossName or "") .. " in progress") or "Pull in progress") .. " – Betting closed."))
        end
        self.actionButton:SetText("Bet in Progress"); self.actionButton:Disable()
        if GambleUIStyle then GambleUIStyle:SetBetActive(self.actionButton,true) end
    else
        if IsBossSeries(a.mode) then
            local boss = a.bosses[state.seriesStep]
            self.status:SetText(a.mode=="BOSS_DAMAGE_SERIES" and "Select a boss on the right and choose all ranks before the pull." or (SeriesPicksComplete(state.seriesPicks, a.bosses) and ("All " .. #a.bosses .. " predictions complete – pay your stake or review your picks.") or (boss and ("Boss " .. state.seriesStep .. "/" .. #a.bosses .. ": " .. boss.name .. " – choose your prediction. Minimum " .. Money(a.minimum)) or "All predictions selected – pay your stake.")))
        else self.status:SetText(WagerLabel(a) .. (a.mode=="ITEM_DROP" and "\nMinimum " or " · " .. (a.context ~= "" and (a.context .. " · ") or "") .. "Minimum ") .. Money(a.minimum)) end
        local pendingNames = PendingPaymentNames(a)
        if #pendingNames > 0 then self.status:SetText("Awaiting payment from: " .. table.concat((function() local names = {}; for _, name in ipairs(pendingNames) do names[#names + 1] = DisplayName(name) end; return names end)(), ", ")) end
        if a.mode=="BOSS_DAMAGE_SERIES" then
            local boss=a.bosses[state.seriesStep]
            if boss then
                if not self.seriesSelectedFace then
                    local portrait=CreateFrame("Frame",nil,self.frame)
                    portrait:SetSize(66,66);portrait:SetPoint("TOPLEFT",18,-115)
                    self.seriesSelectedPortrait=portrait
                    local face=portrait:CreateTexture(nil,"ARTWORK")
                    face:SetSize(66,66);face:SetPoint("CENTER")
                    if self.frame.CreateMaskTexture then
                        local mask=self.frame:CreateMaskTexture();mask:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask");mask:SetAllPoints(face);face:AddMaskTexture(mask)
                    end
                    self.seriesSelectedFace=face
                end
                if GambleBossPortraits then GambleBossPortraits:Set(self.seriesSelectedFace,{name=boss.name,npcID=boss.npcID,instanceName=a.instanceName}) end
                if self.seriesSelectedPortrait then
                    self.seriesSelectedPortrait:Show()
                    if GambleBossPortraits and GambleBossPortraits.DecorateRare then
                        GambleBossPortraits:DecorateRare(self.seriesSelectedPortrait,self.seriesSelectedFace,GambleData.IsRareBoss(boss))
                        self.seriesSelectedPortrait.rareDragon:SetSize(92.4,92.4)
                    end
                end
                self.seriesSelectedFace:Show()
                self.status:ClearAllPoints();self.status:SetPoint("TOPLEFT",92,-143);self.status:SetPoint("TOPRIGHT",-18,-143);self.status:SetJustifyH("LEFT")
                self.status:SetText(boss.name.."\nChoose the player rankings for this boss.")
                if a.raidNight then self.status:SetText(boss.name.." - Raid Night\n"..Money(a.raidPerBoss).." x "..#a.bosses.." = "..Money(a.minimum).." per player\nBank: 10%; remaining 90% by correct predictions.") end
            end
        end
        local enteredStake = CurrentStake()
        local ownBet = OwnBet(a)
        if SamePlayer(a.host, PlayerName()) then
            self.actionButton:SetText("Change Prediction")
        elseif ownBet and state.pendingJoin then
            self.actionButton:SetText("Reopen Trade")
        elseif ownBet and enteredStake > ownBet.stake then
            self.actionButton:SetText("Change Pick & Pay Increase")
        elseif ownBet then
            self.actionButton:SetText("Change Prediction")
        else
            self.actionButton:SetText(state.pendingJoin and "Reopen Trade" or "Join & Pay Stake")
        end
        self.actionButton:Enable()
        if IsBossSeries(a.mode) and a.mode~="BOSS_DAMAGE_SERIES" and not a.raidNight and not SeriesPicksComplete(state.seriesPicks, a.bosses) then self.actionButton:Disable() end
        if not IsBossSeries(a.mode) and not state.selectedGUID then self.actionButton:Disable(); self.actionButton:SetText("Choose Prediction First") end
        if ownBet and enteredStake < ownBet.stake then
            self.actionButton:Disable(); self.actionButton:SetText("At least " .. Money(ownBet.stake))
        elseif enteredStake < a.minimum then
            self.actionButton:Disable(); self.actionButton:SetText("Minimum " .. Money(a.minimum))
        elseif a.mode == "LAST_MAN_STANDING" and enteredStake ~= a.minimum then
            self.actionButton:Disable(); self.actionButton:SetText("Exact stake: " .. Money(a.minimum))
        elseif (ownBet and (enteredStake - ownBet.stake) or enteredStake) > PlayerMoney() then
            self.actionButton:Disable(); self.actionButton:SetText("Not Enough Gold")
        end
    end
    if not a.result and not a.locked and not a.setupPending and OwnBet(a) and not state.pendingJoin and CurrentStake() <= OwnBet(a).stake then
        self.actionButton:Hide()
    end
    if a.mode == "DAMAGE_RACE" then
        if a.result then self.status:SetText("Result: " .. a.result.name)
        elseif a.locked then self.status:SetText("Damage Race in progress — betting closed.") end
    end
    if a.awaitingStart and not a.setupPending and SamePlayer(a.host,PlayerName()) and a.mode~="DAMAGE_RACE" and not a.result then
        local canStart=not a.setupPending and GambleReadyCheck:CountReady(a,SamePlayer)>=2
        if a.mode=="BOSS_DAMAGE_SERIES" or a.mode=="NEXT_BOSS" or a.mode=="LAST_MAN_STANDING" or a.raidNight then canStart=self:CanStartBet(a) end
        self.actionButton:Show(); self.actionButton:SetText(canStart and (a.mode=="BOSS_DAMAGE_SERIES" and "Boss-Serie freigeben" or "Start with Ready Players") or "Waiting for Ready & Payment"); self.actionButton:SetEnabled(canStart)
        if a.rankStartQueued then self.actionButton:SetText("Start queued - after combat") end
        if a.mode=="BOSS_DAMAGE_SERIES" or a.mode=="NEXT_BOSS" or a.mode=="LAST_MAN_STANDING" then
            for _,bet in pairs(a.bets or {}) do if not self:BossListSynced(a,bet.bettor) then self.actionButton:SetText("Waiting for Boss Sync");break end end
        end
    end
    if (a.mode=="BOSS_DAMAGE_SERIES" or a.raidNight) and not SamePlayer(a.host,PlayerName()) and (a.setupPending or not a.rankListRevision or a.rankListSignature~=self:BossListSignature(a.bosses)) then
        self.actionButton:Show();self.actionButton:Disable();self.actionButton:SetText("Waiting for Host / Sync")
    end
    if a.awaitingStart == false and not a.result and a.mode~="DAMAGE_RACE" then
        self.actionButton:Show(); self.actionButton:SetText(a.mode=="BOSS_DAMAGE_SERIES" and a.rankAwaitingFinish and "Waiting for Host Decision" or "Bet Active"); self.actionButton:Disable()
        if GambleUIStyle then GambleUIStyle:SetBetActive(self.actionButton,true) end
    end
    self.status:SetText((self.status:GetText():match("^[^\n]+") or "").."\n"..self:WagerMoneyText(a))
    local lines = {self:WagerMoneyText(a)}
    local paymentPlayers, paymentByKey = {}, {}
    for player, status in pairs(a.paymentStatus or {}) do
        local key = CanonicalPlayerName(player)
        local existing = paymentByKey[key]
        if not existing or status == "PAID" then paymentByKey[key] = { player = player, status = status } end
    end
    for _, paymentEntry in pairs(paymentByKey) do paymentPlayers[#paymentPlayers + 1] = paymentEntry end
    table.sort(paymentPlayers, function(left, right) return left.player < right.player end)
    if #paymentPlayers > 0 then
        lines[#lines + 1] = "|cffffd45aPayment status:|r"
        for _, paymentEntry in ipairs(paymentPlayers) do
            local player, paid = paymentEntry.player, paymentEntry.status == "PAID"
            local bank = SamePlayer(player, a.host)
            lines[#lines + 1] = (paid and "|cff55ff55[PAID] " or "|cffff5555[PENDING] ") .. DisplayName(player) .. (paid and (bank and " – Bank / stake reserved|r" or " – paid|r") or " – payment pending|r")
        end
        if not AllPaymentsReceived(a) then lines[#lines + 1] = "|cffff5555Waiting for all outstanding payments.|r" end
        lines[#lines + 1] = ""
    end
    local payouts
    if a.mode == "LAST_MAN_STANDING" then
        lines[#lines + 1] = "|cffaaaaaaRule: Only each player's first death counts; battle resurrection and later deaths do not change the order.|r"
        lines[#lines + 1] = ""
    end
    if IsBossSeries(a.mode) and not a.locked then
        -- Die anklickbare Bossübersicht erklärt sich durch ihre hervorgehobenen Zeilen;
        -- kein zusätzlicher Text, der mit den unteren Schaltflächen kollidieren kann.
    end
    if a.result and not a.result.void and not a.result.series and not a.result.itemMiss then
        if a.result.encounterBet then payouts = a.encounterPayouts
        elseif a.result.lms then payouts = a.lmsPayouts else local _, _, p = ComputeResult(a.result.guid); payouts = a.itemPayouts or p end
    end
    for _, bet in ipairs(OrderedBets()) do
        if IsBossSeries(a.mode) then
            local score = a.seriesScores and a.seriesScores[bet.bettor] or 0
            local maximum = #a.bosses * (a.mode=="BOSS_DAMAGE_SERIES" and GambleDamageBets:Places(a) or 1)
            local lineText = DisplayName(bet.bettor) .. " – " .. score .. "/" .. maximum .. " points – " .. Money(bet.stake)
            if a.seriesPayouts and a.seriesPayouts[bet.bettor] then lineText = lineText .. "  |cffffd45aWinnings: " .. Money(a.seriesPayouts[bet.bettor]) .. "|r" end
            lines[#lines + 1] = lineText
        else
        local lmsWinners = a.result and a.result.lms and LMSWinnerMap(a) or nil
        local marker = a.result and (a.result.void and "- " or (((lmsWinners and lmsWinners[bet.targetGUID]) or (not lmsWinners and bet.targetGUID == a.result.guid)) and "|cff48d35b[Richtig]|r " or "|cffff5555[Falsch]|r ")) or "- "
            local targetText = (a.mode == "ITEM_DROP" or IsEncounterBetMode(a.mode) or a.mode=="DAMAGE_RACE") and bet.targetName or DisplayName(bet.targetName)
            if a.mode=="DAMAGE_RACE" then
                local names={}
                for place,guid in ipairs(GambleDamageBets:Decode(bet.targetGUID)) do
                    local member = (a.snapshot or {})[guid] or FindRosterByGUID(guid)
                    names[#names+1]=place..". "..DisplayName(member and member.name or "Unbekannter Spieler")
                end
                targetText=table.concat(names," / ")
            end
            local lineText = marker .. DisplayName(bet.bettor) .. " predicts " .. targetText .. " - " .. Money(bet.stake)
            if a.rankScores then lineText=lineText.." — "..(a.rankScores[bet.bettor] or 0).." points" end
        if payouts and payouts[bet.bettor] then lineText = lineText .. (a.result and a.result.noWinningBet and "  |cffffd45aRefund: " or "  |cffffd45aWinnings: ") .. Money(payouts[bet.bettor]) .. "|r" end
        if a.encounterPaidOut and a.encounterPaidOut[bet.bettor] then lineText = lineText .. "  |cff55ff55✓ AUSGEZAHLT|r" end
        lines[#lines + 1] = lineText
        end
    end
    if a.result and #lines == 0 then lines[1] = "No valid stakes." end
    if a.result and a.raidNight then
        local returned=0;for _,amount in pairs(a.raidRefunds or {}) do returned=returned+amount end
        lines[#lines+1]="Bank share: "..Money(a.bankCut or 0).." (10%; remaining 90% by correct predictions)"
        lines[#lines+1]="Refunds for unplayed / unscored bosses: "..Money(returned)
        for name,amount in pairs(a.rankPayouts or {}) do
            local refund=(a.raidRefunds or {})[name] or 0
            lines[#lines+1]=DisplayName(name).." — correct: "..((a.rankScores or {})[name] or 0).."; winnings: "..Money(amount-refund).."; refund: "..Money(refund).."; total: "..Money(amount)
        end
    elseif a.result and a.result.encounterBet then
        local total = 0; for _, bet in ipairs(OrderedBets()) do total = total + bet.stake end
        if a.mode == "BOSS_HP_WIPE" then
            lines[#lines + 1] = "RESULT: " .. tostring(a.result.outcome or "AMBIGUOUS")
            lines[#lines + 1] = a.result.value and string.format("Boss HP: %.1f %%", a.result.value) or "Boss HP: reliable data unavailable"
        elseif a.mode == "PULL_TIMER_DEATH" then
            lines[#lines + 1] = tostring(a.result.outcome or "FIRST DEATH")
            if a.result.winnerName then lines[#lines + 1] = ClassColoredName(nil, a.result.winnerName) end
            if a.result.elapsed then lines[#lines + 1] = string.format("%.2f seconds", a.result.elapsed) end
        else
            lines[#lines + 1] = "RESULT: " .. tostring(a.result.outcome or "ENCOUNTER END")
            lines[#lines + 1] = "TOTAL DEATHS: " .. tostring(a.result.value or 0)
            for _, death in ipairs(a.encounterTracker and a.encounterTracker.deaths or {}) do
                lines[#lines + 1] = string.format("#%d %s %02d:%02d", death.order or 0, DisplayName(death.name), floor((death.elapsed or 0) / 60), floor((death.elapsed or 0) % 60))
            end
        end
        local option = a.result.optionKey and EncounterOption(a.mode, a.result.optionKey)
        if option then lines[#lines + 1] = "Winning option: " .. option.label end
        lines[#lines + 1] = "Pot: " .. Money(total)
        if a.result.noWinningBet then lines[#lines + 1] = "NO WINNING BET – full refund." end
        if a.result.ambiguous then lines[#lines + 1] = "AMBIGUOUS – no automatic payout; host review required." end
    elseif a.result and a.result.itemMiss then
        lines[#lines + 1] = "Bank share: " .. Money(a.bankCut or 0) .. " · Rolled-over jackpot: " .. Money(a.itemRollover or 0)
    elseif a.result and a.result.item then
        lines[#lines + 1] = "Ausgezahlter Pot inklusive altem Jackpot: " .. Money((function() local sum = 0; for _, amount in pairs(a.itemPayouts or {}) do sum = sum + amount end; return sum end)())
    elseif a.result and a.result.series then
        lines[#lines + 1] = "Bank share from missed bosses: " .. Money(a.bankCut or 0)
    elseif a.result and a.result.lms and not a.result.void then
        lines[#lines + 1] = "|cffffd45aDeath Order (first death only):|r"
        local started = tonumber(a.lmsStartedAt) or ((a.lmsDeathOrder and a.lmsDeathOrder[1] and a.lmsDeathOrder[1].stamp) or 0)
        for index, death in ipairs(a.lmsDeathOrder or {}) do
            local elapsed = max(0, (tonumber(death.stamp) or started) - started)
            lines[#lines + 1] = string.format("%d. %s  %02d:%02d", index, DisplayName(death.name), floor(elapsed / 60), floor(elapsed % 60))
        end
        lines[#lines + 1] = "LAST MAN STANDING: " .. a.result.name
        local total = 0; for _, bet in ipairs(OrderedBets()) do total = total + bet.stake end
        lines[#lines + 1] = "Total pot: " .. Money(total)
    elseif a.result and not a.result.void then
        local _, _, _, total, winningStake = ComputeResult(a.result.guid)
        lines[#lines + 1] = winningStake == 0 and ("No correct prediction – refund. Pot: " .. Money(total)) or ("Total pot: " .. Money(total))
    elseif a.result and a.result.void then
        lines[#lines + 1] = a.result.cancelled and "Bet cancelled – all stakes will be refunded." or ((a.result.name or "Bet void") .. " – all stakes will be refunded.")
    end
    if a.result and a.result.rankedDamage then self.status:SetText(a.result.name) end
    if GambleDamageBets:IsMode(a.mode) then
        for index,ranking in pairs(a.rankResults or {}) do
            local places={}
            for place=1,(a.rankPlaces or a.rankTop or 3) do
                local names={}; for guid in pairs(ranking[place] or {}) do if a.snapshot[guid] then names[#names+1]=DisplayName(a.snapshot[guid].name) end end
                table.sort(names); if #names>0 then places[#places+1]=place..". "..table.concat(names,", ") end
            end
            lines[#lines+1]=(a.bosses[index] and a.bosses[index].name or "Damage Race")..": "..table.concat(places," / ")
        end
    end
    self:RefreshLMSBossHeader(a)
    self:RefreshDamageSetupPortrait(a)
    local detailsOutput = table.concat(lines, "\n")
    self.betsText:SetText(detailsOutput)
    self:RefreshDetailsPopup(a, detailsOutput)
    if #state.payments > 0 and not (InCombatLockdown and InCombatLockdown()) then
        local payment=self:GetGroupedPayment(); self.payButton:Enable(); self.payButton:SetText("Pay: " .. DisplayName(payment.name) .. " " .. Money(payment.amount))
    elseif #state.payments == 0 and not (InCombatLockdown and InCombatLockdown()) then
        self.payButton:Disable(); self.payButton:SetText("No pending payment")
    end
    self:LayoutFinishedResults(a)
end

function Gamble:ApplySelectedPrediction()
    if self:IsBossConfigurationLocked(state.active) then return end
    local a = state.active
    -- Boss damage ranks use acknowledged per-boss updates. A second full-series
    -- edit can overwrite these with older pending slots arriving later.
    if a and a.mode=="BOSS_DAMAGE_SERIES" then return end
    state.seriesPicks=GambleDamageBets:PreparePicks(a,state.seriesPicks)
    if a and a.raidNight and a.raidGame~="DAMAGE" then state.seriesPicks=GambleRaidNight:PreparePicks(a,state.seriesPicks) end
    if a and a.awaitingStart == false and not PrePullChoiceEditable(a) and not a.raidNight then return end
    if a and a.setupPending and SamePlayer(a.host, PlayerName()) then
        if a.raidNight then return end
        local complete = IsBossSeries(a.mode) and SeriesPicksComplete(state.seriesPicks, a.bosses) or (not IsBossSeries(a.mode) and state.selectedGUID)
        local needsBoss = a.mode == "NEXT_BOSS" or a.mode == "LAST_MAN_STANDING" or a.mode == "ITEM_DROP" or IsEncounterBetMode(a.mode)
        if complete and (not needsBoss or state.selectedBoss) then self:PrimaryAction() end
        return
    end
    if not a or a.result or (a.setupPending and SamePlayer(a.host, PlayerName())) or (a.locked and not IsBossSeries(a.mode)) or state.pendingJoin then return end
    local own = OwnBet(a)
    if not own then return end
    if a.raidNight and a.raidGame~="DAMAGE" then
        local index=state.raidEditedIndex or state.seriesStep
        local pick=state.seriesPicks[index]
        state.raidEditedIndex=nil
        if pick and GambleRaidNight:ValidPick(a,index,pick) then
            if SamePlayer(a.host,PlayerName()) then self:ApplyRaidPick(a,PlayerName(),index,pick)
            else Send("RAID_PICK_REQUEST",a.id,index,pick.guid,pick.name,a.bosses[index].name) end
        end
        return
    end
    -- Selection changes never increase stakes or initiate a new payment.
    local stake = own.stake
    if IsBossSeries(a.mode) then
        if not SeriesPicksComplete(state.seriesPicks, a.bosses) then return end
        if SamePlayer(a.host, PlayerName()) then
            if not AddSeriesBet(PlayerName(), state.seriesPicks, stake) then return end
            Send("SERIES_BET_BEGIN", a.id, PlayerName(), stake, #state.seriesPicks)
            for i, pick in ipairs(state.seriesPicks) do Send("SERIES_BET_PICK", a.id, PlayerName(), i, pick.guid, pick.name) end
        else
            Send("SERIES_EDIT_BEGIN", a.id, stake, 0, #state.seriesPicks)
            for i, pick in ipairs(state.seriesPicks) do Send("SERIES_EDIT_PICK", a.id, i, pick.guid, pick.name) end
        end
    else
        if not state.selectedGUID or own.targetGUID == state.selectedGUID then return end
        if SamePlayer(a.host, PlayerName()) then
            if not AddBet(PlayerName(), state.selectedGUID, state.selectedName, stake) then return end
            Send("CONFIRM", a.id, PlayerName(), state.selectedGUID, state.selectedName, stake)
        else Send("EDIT", a.id, state.selectedGUID, state.selectedName, stake) end
    end
    SaveSession()
end
function Gamble:PrimaryAction()
    self:CloseBankPanel()
    if self.rankTopInvalid and ((state.active and state.active.mode or state.selectedType)=="BOSS_DAMAGE_SERIES") then Print("Choose a whole number from 1 to 40 for Top players.");return end
    state.seriesPicks=GambleDamageBets:PreparePicks(state.active,state.seriesPicks)
    if state.active and state.active.raidNight and state.active.raidGame~="DAMAGE" then state.seriesPicks=GambleRaidNight:PreparePicks(state.active,state.seriesPicks) end
    local pending = state.active
    if pending and pending.awaitingStart and not pending.setupPending and SamePlayer(pending.host, PlayerName()) and not pending.result then
        self:StartReadyBet(pending, false); self:Refresh(); return
    end
    if state.active and state.active.result and state.active.result.encounterBet and state.active.result.ambiguous and SamePlayer(state.active.host, PlayerName()) then
        local a, option = state.active, EncounterOption(state.active.mode, state.selectedGUID)
        if not option then Print("Select the manually verified winning option first."); return end
        local oldResult = a.result
        a.result = nil
        FinalizeEncounterBet(a, option.key, "HOST REVIEW", oldResult.value, oldResult.winnerName, oldResult.elapsed, false, false, false)
        return
    end
    if state.active and state.active.result then
        RemoveWager(state.active); state.active = nil; state.selectedType = nil; state.selectedBoss = nil; wipe(state.seriesPicks); state.seriesStep = 1
        self.uiTab = "RUNNING"; self.detailWagerID = nil
        UIDropDownMenu_SetText(self.typeDropdown, "Select a bet type …"); self:Refresh(); return
    end
    local stake = CurrentStake()
    local a = state.active
    local mode=a and a.mode or state.selectedType
    if not a and mode=="RAID_NIGHT" and not self:IsRaidNightInstance() then Print("Raid Night is available only for raids.");return end
    local raidRequested=not a and self:IsRaidNightInstance() and (mode=="RAID_NIGHT" or (state.raidNightEnabled and GambleRaidNight:Supported(mode)))
    local createMode=raidRequested and (mode=="NEXT_BOSS" and "RAID_NIGHT_DEATH" or mode=="ITEM_DROP" and "RAID_NIGHT_LOOT" or "RAID_NIGHT") or state.selectedType
    if raidRequested or (a and a.raidNight and a.setupPending) then
        if stake<=0 then Print("Choose a positive stake per boss.");return end
        if a then a.raidPerBoss=stake;a.minimum=stake*#a.bosses;stake=a.minimum
        else stake=stake*#state.bosses end
    end
    if not a and mode=="ITEM_DROP" and state.allBossesDefeated then Print("All bosses are DOWN. Clear boss progress before creating a bet for a fresh run.");return end
    if mode=="ITEM_DROP" and state.selectedBoss and state.selectedBoss.defeated and (not a or a.setupPending) then
        Print("This boss is DOWN. Clear boss progress before creating a bet for a fresh run.");return
    end
    if not a and GambleInstanceBrowser and (IsBossSeries(mode) or mode=="NEXT_BOSS" or mode=="LAST_MAN_STANDING" or mode=="ITEM_DROP" or IsEncounterBetMode(mode)) and (not state.preselectedInstance or state.instanceBrowserOpen) then
        Print("Choose Dungeons or Raids, then select an instance first.");return
    end
    local moneyNeeded = raidRequested and 0 or stake
    if a then local prior = OwnBet(a); if prior then moneyNeeded = max(0, stake - prior.stake) end end
    if moneyNeeded > PlayerMoney() then Print("Not enough gold for this increase. Available: " .. Money(PlayerMoney()) .. "."); return end
    if not a then
        if not state.selectedType then Print("Select a bet type above first."); return end
        if GambleDamageBets:IsMode(state.selectedType) and (not GambleDamageRace or not GambleDamageRace:Available()) then Print("Damage Race unavailable: neither WoW Damage Meter nor readable combat logs are exposed."); return end
        if (state.selectedType=="BOSS_DAMAGE_SERIES" or state.selectedType=="RAID_NIGHT") and (not GambleDamageRace:NativeAvailable() or #state.bosses==0) then Print("Boss Damage requires WoW Damage Meter and a remaining boss list."); return end
        if stake <= 0 and state.selectedType~="DAMAGE_RACE" then Print("The stake must be greater than 0."); return end
        local raceMinutes=state.selectedType=="DAMAGE_RACE" and tonumber(GambleDamageRace.duration:GetText()) or nil
        if state.selectedType=="DAMAGE_RACE" and (not raceMinutes or raceMinutes~=floor(raceMinutes) or raceMinutes<1 or raceMinutes>30) then Print("Duration must be 1–30 whole minutes.");return end
        if GambleBankSecurity and stake>0 and not raidRequested then
            local allowed, reason = GambleBankSecurity:CanCreateFinancialObligation(stake, stake)
            if not allowed then Print("BET BLOCKED – " .. tostring(reason) .. ". Open Bank to check coverage and obligations."); return end
        end
        local id = tostring(time()) .. "-" .. tostring(math.random(1000, 9999))
        NewActive(id, PlayerName(), stake, nil, nil, stake, createMode, "", "Lobby setup in progress", nil)
        if GambleBankSecurity and stake>0 then
            local registerStake=state.active.raidNight and 0 or stake
            local registered, reason = GambleBankSecurity:RegisterWager(id, registerStake, registerStake)
            if not registered then RemoveWager(state.active); state.active = nil; Print("BET BLOCKED – " .. tostring(reason)); self:Refresh(); return end
        end
        state.active.setupPending = true
        if raceMinutes then state.active.damageDuration=raceMinutes*60;state.active.context="Duration: "..raceMinutes.." minutes" end
        if (state.active.mode=="ITEM_DROP" or state.active.mode=="LAST_MAN_STANDING" or state.active.mode=="NEXT_BOSS") and state.selectedBoss then
            state.active.bossName,state.active.context,state.active.bossEncounterID=BossContext()
        end
        if state.selectedType == "LAST_MAN_STANDING" then state.active.lmsState = "CREATED"; DebugLMS("BET_OPEN") end
        AnnounceWager(state.active)
        self.uiTab = "DETAIL"; self.detailWagerID = state.active.id
        Print("Lobby opened: " .. BetLabel(state.selectedType) .. ". Configure your bet now.")
        -- The host explicitly confirms the boss selection with Open Lobby.
    else
        if (a.mode=="BOSS_DAMAGE_SERIES" or a.raidNight) and not SamePlayer(a.host,PlayerName()) and (a.setupPending or not a.rankListRevision or a.rankListSignature~=self:BossListSignature(a.bosses)) then
            Print("Waiting for the host to open and synchronize the boss list.");return
        end
        if a.setupPending and SamePlayer(a.host, PlayerName()) then
            if (a.raidNight or a.reserveOnOpen) and GambleBankSecurity then
                local ok,reason=GambleBankSecurity:CanCreateFinancialObligation(stake,stake)
                if not ok then Print("Raid Night blocked: "..tostring(reason));return end
                local registered=GambleBankSecurity:RegisterDeposit(a.id,PlayerName(),stake)
                if not registered then Print("Raid Night deposit could not be reserved.");return end
            end
            if not IsBossSeries(a.mode) and not state.selectedGUID then Print("Select a prediction first."); return end
            if (a.mode == "NEXT_BOSS" or a.mode == "LAST_MAN_STANDING" or a.mode == "ITEM_DROP" or IsEncounterBetMode(a.mode)) and not state.selectedBoss then Print("Select a boss first."); return end
            if a.rankSingleBoss and #a.bosses~=1 then Print("Select one boss first.");return end
            if IsBossSeries(a.mode) and not SeriesPicksComplete(state.seriesPicks, a.bosses) then Print("Select a prediction for each boss."); return end
            if a.mode == "NEXT_BOSS" or a.mode == "LAST_MAN_STANDING" or a.mode == "ITEM_DROP" or IsEncounterBetMode(a.mode) then
                a.bossName, a.context, a.bossEncounterID = BossContext()
            end
            if a.mode == "ITEM_DROP" then
                a.lootItems = {}
                for _, item in ipairs(state.lootItems) do a.lootItems[#a.lootItems + 1] = { id = item.id, name = item.name, link = item.link, icon = item.icon, evidence=item.evidence, sourceNPC=item.sourceNPC, lootSamples=item.lootSamples } end
            end
            a.setupPending = nil;a.reserveOnOpen=nil
            if a.raidNight then a.context="Raid Night: "..#a.bosses.." bosses; bank: 10%; remaining 90% by correct predictions.";SetMoneyBoxes(a.minimum) end
            if a.mode == "DAMAGE_RACE" then
                local minutes = tonumber(GambleDamageRace.duration:GetText())
                if not minutes or minutes ~= floor(minutes) or minutes < 1 or minutes > 30 then a.setupPending = true; Print("Duration must be 1–30 whole minutes."); return end
                a.context = "Duration: " .. minutes .. " minutes"; a.damageDuration = minutes * 60
            end
            if a.mode == "LAST_MAN_STANDING" then a.lmsState = "BETTING_OPEN" end
            Send("CONFIG", a.id, a.bossName or "", a.bossEncounterID or "", a.context or "")
            if IsBossSeries(a.mode) then
                AddSeriesBet(PlayerName(), state.seriesPicks, stake)
                Send("SERIES_BET_BEGIN", a.id, PlayerName(), stake, #state.seriesPicks)
                for i, pick in ipairs(state.seriesPicks) do Send("SERIES_BET_PICK", a.id, PlayerName(), i, pick.guid, pick.name) end
            else
                AddBet(PlayerName(), state.selectedGUID, state.selectedName, stake)
                Send("CONFIRM", a.id, PlayerName(), state.selectedGUID, state.selectedName, stake)
            end
            Print("Lobby ready. Group members can now join.")
            AnnounceWager(a)
            self:Refresh(); return
        end
        if a.mode == "LAST_MAN_STANDING" and a.lmsAmbiguous then
            if SamePlayer(a.host, PlayerName()) and state.selectedGUID and a.snapshot[state.selectedGUID] then FinalizeLMS({ state.selectedGUID }, false, false) end
            return
        end
        if not state.selectedGUID and not IsBossSeries(a.mode) then Print(" an "); return end
        if (a.locked and not IsBossSeries(a.mode)) or a.result then return end
        if stake < a.minimum then Print("Minimum stake: " .. Money(a.minimum)); return end
        if a.raidNight and stake~=a.minimum then Print("Raid Night requires the same total stake from every player: "..Money(a.minimum));return end
        if a.mode == "LAST_MAN_STANDING" and stake ~= a.minimum then Print("Last Man Standing requires the same exact stake from everyone: " .. Money(a.minimum)); return end
        local previousBet = OwnBet(a)
        if previousBet and stake < previousBet.stake then Print("Stakes can only be increased. Previously confirmed: " .. Money(previousBet.stake) .. "."); return end
        if SamePlayer(a.host, PlayerName()) then
            if IsBossSeries(a.mode) then
                if not SeriesPicksComplete(state.seriesPicks, a.bosses) then Print("Complete all boss predictions."); return end
                if AddSeriesBet(PlayerName(), state.seriesPicks, stake) then
                    Send("SERIES_BET_BEGIN", a.id, PlayerName(), stake, #state.seriesPicks)
                    for i, pick in ipairs(state.seriesPicks) do Send("SERIES_BET_PICK", a.id, PlayerName(), i, pick.guid, pick.name) end
                end
            elseif AddBet(PlayerName(), state.selectedGUID, state.selectedName, stake) then
                Send("CONFIRM", a.id, PlayerName(), state.selectedGUID, state.selectedName, stake)
                Print("Your prediction was changed.")
            end
        else
            if a.raidNight and not previousBet and a.raidGame~="DAMAGE" then state.seriesPicks=GambleRaidNight:PreparePicks(a,state.seriesPicks)
            elseif a.mode=="BOSS_DAMAGE_SERIES" and not previousBet then
                state.seriesPicks={}
                for i=1,#a.bosses do state.seriesPicks[i]={guid="RANK_PENDING",name="No prediction"} end
            end
            if IsBossSeries(a.mode) and not SeriesPicksComplete(state.seriesPicks, a.bosses) then Print("Complete all boss predictions."); return end
            local additionalStake = previousBet and (stake - previousBet.stake) or stake
            state.pendingJoin = { id = a.id, host = a.host, targetGUID = state.selectedGUID, targetName = state.selectedName, stake = additionalStake, totalStake = stake, picks = IsBossSeries(a.mode) and state.seriesPicks or nil, rankListRevision=a.rankListRevision, rankListSignature=a.rankListSignature }
            if additionalStake > 0 then SetPaymentStatus(a, PlayerName(), "PENDING") end
            if IsBossSeries(a.mode) then
                Send(additionalStake == 0 and "SERIES_EDIT_BEGIN" or "SERIES_JOIN_BEGIN", a.id, stake, additionalStake, #state.seriesPicks,a.rankListRevision or "",a.rankListSignature or "")
                if a.mode~="BOSS_DAMAGE_SERIES" or additionalStake==0 then
                    for i, pick in ipairs(state.seriesPicks) do Send(additionalStake == 0 and "SERIES_EDIT_PICK" or "SERIES_JOIN_PICK", a.id, i, pick.guid, pick.name) end
                end
            elseif additionalStake == 0 then
                Send("EDIT", a.id, state.selectedGUID, state.selectedName, stake)
            else Send("JOIN", a.id, state.selectedGUID, state.selectedName, stake, additionalStake) end
            if additionalStake == 0 then Print("Prediction change sent to the bank."); state.pendingJoin = nil; self:Refresh(); return end
            Print("Join request sent. Pay only the increase of " .. Money(additionalStake) .. "  to " .. a.host .. ".")
        end
    end
    self:Refresh()
end

function Gamble:BeginCancel(wager)
    local a = wager or state.active
    if a then state.active = a end
    if not a or a.result or (a.locked and not IsBossSeries(a.mode)) then Print("This bet can no longer be cancelled."); return end
    if not SamePlayer(a.host, PlayerName()) then Print("Only the bank can request cancellation."); return end
    if a.cancelVote then Print("Participant approval is already being requested."); return end
    local voters = {}
    for _, bet in ipairs(OrderedBets()) do
        if not SamePlayer(bet.bettor, a.host) then voters[bet.bettor] = false end
    end
    local count = 0; for _ in pairs(voters) do count = count + 1 end
    if count == 0 then FinalizeCancel(false); return end
    a.cancelVote = { voters = voters, required = count, accepted = 0 }
    Send("CANCEL_REQUEST", a.id)
    Print("Cancellation requested. All " .. count .. " participants must agree.")
    self:Refresh()
end

function Gamble:ForceDeleteWager(wagerID,fromHost)
    local a=FindWager(wagerID)
    if not a or (not fromHost and not SamePlayer(a.host,PlayerName())) then return end
    -- Settled client history belongs to that client, even after host deletion.
    if fromHost and a.result then return end
    local finished=a.result~=nil
    state.active=a
    if not a.result then FinalizeCancel(fromHost) end
    if not fromHost and not finished then Send("FORCE_DELETE",a.id) end
    if state.pendingJoin and state.pendingJoin.id==a.id then state.pendingJoin=nil end
    for sender,request in pairs(state.escrowRequests) do if request.id==a.id then state.escrowRequests[sender]=nil end end
    if state.tradeContext and state.tradeContext.request and state.tradeContext.request.id==a.id then state.tradeContext=nil end
    RemoveWager(a)
    state.active=nil;self.detailWagerID=nil;self.uiTab="RUNNING"
    self:CloseAuxiliaryWindows();SaveSession();self:Refresh()
    Print(finished and "Finished bet removed from your view only. Client results and outstanding payments are unchanged." or "Bet permanently removed. Outstanding refunds and payouts remain payable.")
end
function Gamble:RequestForceDelete()
    local a=state.active
    if not a or not SamePlayer(a.host,PlayerName()) then Print("Select your own bet first.");return end
    if a.result then self:ForceDeleteWager(a.id,false);return end
    StaticPopup_Show("GAMBLE_FORCE_DELETE",nil,nil,a.id)
end
StaticPopupDialogs.GAMBLE_FORCE_DELETE={
    text="Permanently remove this bet without participant approval? This cannot be undone. Paid stakes are refunded; outstanding refunds and payouts remain payable.",
    button1="Delete permanently",button2="Cancel",
    OnAccept=function(_,id) if id then Gamble:ForceDeleteWager(id,false) end end,
    timeout=0,whileDead=true,hideOnEscape=true,preferredIndex=3,
}
function Gamble:RequestCancel()
    local a = state.active
    if a and a.result and SamePlayer(a.host,PlayerName()) then self:RequestForceDelete();return end
    if not a or a.result or (a.locked and not IsBossSeries(a.mode)) then Print("This bet can no longer be cancelled."); return end
    if not SamePlayer(a.host, PlayerName()) then Print("Only the bank can request cancellation."); return end
    if a.cancelVote then
        a.cancelVote = nil; Send("CANCEL_ABORT", a.id)
        Print("Cancellation request withdrawn. The bet remains open; you can request cancellation again.")
        self:Refresh(); return
    end
    StaticPopup_Show("GAMBLE_CANCEL_CONFIRM", nil, nil, a.id)
end

StaticPopupDialogs.GAMBLE_CANCEL_CONFIRM = {
    text = "Cancel this bet? Paid stakes will be refunded.",
    button1 = "Yes",
    button2 = "No",
    OnAccept = function(_, wagerID)
        local wager = wagerID and FindWager(wagerID)
        if wager then Gamble:BeginCancel(wager) end
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
}

StaticPopupDialogs.GAMBLE_CANCEL_REQUEST = {
    text = "%s wants to cancel the bet. Your full stake will be refunded. Agree?",
    button1 = "Yes",
    button2 = "No",
    OnAccept = function(_, data) if data then Send("CANCEL_VOTE", data, "YES") end end,
    OnCancel = function(_, data) if data then Send("CANCEL_VOTE", data, "NO") end end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = false,
    preferredIndex = 3,
}

function Gamble:IsTestPayment(payment)
    if not payment then return false end
    if payment.testMode or (GambleLocalTest and GambleLocalTest:IsWager(payment.wagerID)) or tostring(payment.wagerID or ""):find("GAMBLE-LOCAL-TEST-",1,true)==1 then return true end
    local wager=FindWager(payment.wagerID)
    if wager then
        if wager.testMode then return true end
        for _,bot in ipairs(wager.testPlayers or {}) do if SamePlayer(bot.name,payment.name) then return true end end
        for guid,member in pairs(wager.snapshot or {}) do
            if (member.localTest or tostring(guid):find("Player-LOCALTEST-",1,true)==1) and SamePlayer(member.name,payment.name) then return true end
        end
    end
    return false
end
function Gamble:PruneTestPayments()
    for i=#state.payments,1,-1 do if self:IsTestPayment(state.payments[i]) then table.remove(state.payments,i) end end
    local function blocked(payment)
        if self:IsTestPayment(payment) then return true end
        for _,entry in ipairs(payment and payment.entries or {}) do if self:IsTestPayment(entry) then return true end end
        return false
    end
    if blocked(state.pendingTrade) then state.pendingTrade=nil end
    if state.tradeContext and state.tradeContext.direction=="payout" and blocked(state.tradeContext.payment) then state.tradeContext=nil end
    if self.winnerFrame and blocked(self.winnerFrame.payment) then self.winnerFrame.payment=nil;self.winnerFrame:Hide() end
end
function Gamble:PayNext()
    self:PruneTestPayments()
    if state.active and state.active.testMode then
        for i=#state.payments,1,-1 do if state.payments[i].wagerID==state.active.id then table.remove(state.payments,i) end end
        SaveSession();self:Refresh();Print("LOCAL TEST: virtual payouts settled. No gold was traded.");return
    end
    local payment = self:GetGroupedPayment()
    if not payment then Print("No pending payment."); return end
    Print("Pending payout: Trade with " .. payment.name .. " and pay exactly " .. Money(payment.amount) .. ". Both players must accept the trade.")
    state.pendingTrade = payment
    if InCombatLockdown and InCombatLockdown() then Print("Payout remains pending. Prepare the trade after combat."); return end
    self.winnerFrame.payment = payment
    self.winnerFrame.TitleText:SetText("Gamble - Payout")
    self.winnerHeadline:SetText(payment.reason or "Payout")
    self.winnerName:SetText(payment.name)
    self.winnerAmount:SetText("Payout: " .. Money(payment.amount) .. "  to " .. DisplayName(payment.name))
    GambleTradeAction:Prepare(self.winnerTradeButton)
    self.winnerFrame:Show(); self.winnerFrame:Raise()
end

function Gamble:GetGroupedPayment(name)
    self:PruneTestPayments()
    local first=state.payments[1]
    name=name or (first and first.name)
    if not name then return end
    local payment={name=name,amount=0,reason="Gesamtauszahlung",entries={}}
    for _,entry in ipairs(state.payments) do
        if SamePlayer(entry.name,name) then
            payment.amount=payment.amount+entry.amount
            payment.entries[#payment.entries+1]=entry
        end
    end
    if #payment.entries>0 then return payment end
end

local function TradePartnerName()
    return TradeFrameRecipientNameText and TradeFrameRecipientNameText:GetText() or nil
end

local function FindEscrowRequest(name)
    for sender, request in pairs(state.escrowRequests) do
        if SamePlayer(sender, name) then return sender, request end
    end
end

local function SetOfferedMoney(amount)
    local setter = C_TradeInfo and C_TradeInfo.SetTradeMoney or SetTradeMoney
    return setter and pcall(setter, amount)
end

local function ReadTargetTradeMoney()
    local getter = C_TradeInfo and C_TradeInfo.GetTargetTradeMoney or GetTargetTradeMoney
    if not getter then return nil end
    local ok, amount = pcall(getter)
    if not ok or not CanRead(amount) then return nil end
    amount = tonumber(amount)
    if not amount then return nil end
    amount = floor(amount)
    return amount >= 0 and amount or nil
end

function Gamble:CompleteEscrowTrade()
    local context = state.tradeContext
    if not context or context.direction ~= "incoming" or context.settled then return end
    if not context.confirmed and not context.bothAccepted then return end
    local request = context.request
    if request and request.paymentProcessed then return end
    local a = request and FindWager(request.id)
    if not a or not SamePlayer(a.host, PlayerName()) then return end
    state.active = a
    local freshlyRead = ReadTargetTradeMoney()
    -- The trade APIs commonly reset to zero after a successful close. Keep the
    -- last live amount; live MONEY_CHANGED events still record a genuine zero.
    if freshlyRead and freshlyRead > 0 then context.offered = freshlyRead; context.moneyReadable = true end
    local actualStake = request.receivedStake or ((context.confirmed or context.bothAccepted) and context.acceptedMoneyReadable and floor(context.acceptedOffered or 0)) or (context.moneyReadable and floor(context.offered or 0) or floor(request.stake))
    if context.moneyReadable and actualStake < request.stake then
        Print("The trade from " .. request.bettor .. " contained insufficient gold; the prediction was not activated.")
        return
    end
    if not context.moneyReadable then
        Print("Forever could not read the trade amount. The confirmed stake of " .. Money(request.stake) .. " will be used; the bank must verify the trade amount.")
    end
    if not request.receivedStake then
        local _,previous=FindBetKey(a,request.bettor)
        request.receivedStake=actualStake
        request.confirmedTotal=(previous and floor(previous.stake or 0) or 0)+actualStake
        a.confirmedDeposits=a.confirmedDeposits or {}
        a.confirmedDeposits[CanonicalPlayerName(request.bettor)]={bettor=request.bettor,total=request.confirmedTotal,request=request}
        if GambleBankSecurity then
            local ok,reason=GambleBankSecurity:RegisterDeposit(a.id,request.bettor,request.confirmedTotal)
            if ok==false then Print("Gold received; bank ledger needs attention: "..tostring(reason)) end
        end
    end
    SetPaymentStatus(a,request.bettor,"PAID")
    Send("PAYMENT_STATUS",a.id,request.bettor,"PAID",request.confirmedTotal or request.totalStake)
    SaveSession()
    if request.picks then
        if a.mode=="BOSS_DAMAGE_SERIES" or a.raidNight then
            for i=1,#a.bosses do
                if not request.picks[i] then request.picks[i]={guid=a.raidNight and a.raidGame~="DAMAGE" and "RAID_PENDING" or "RANK_PENDING",name="No prediction"} end
            end
        end
        local picksComplete = true
        for i = 1, request.expected or #a.bosses do
            if not request.picks[i] then picksComplete = false; break end
        end
        if not picksComplete then
            request.receivedStake = actualStake
            Print("Stake received. Waiting for complete boss predictions; no refund is needed.")
            self:Refresh()
            return
        end
    end
    if (a.locked and not IsBossSeries(a.mode)) or a.result or a.cancelVote then
        context.settled, request.paymentProcessed = true, true
        state.payments[#state.payments + 1] = { name = request.bettor, amount = actualStake, reason = "Too late – Refund" }
        ClearPaymentStatus(a, request.bettor); Send("PAYMENT_STATUS", a.id, request.bettor, "CANCELLED")
        state.escrowRequests[context.sender] = nil
        Print("The stake arrived after betting closed and was queued for a refund.")
        self:Refresh(); return
    end
    local _, previousBet = FindBetKey(a, request.bettor)
    local finalStake = request.confirmedTotal or ((previousBet and floor(previousBet.stake or 0) or 0) + actualStake)
    local added = request.picks and AddSeriesBet(request.bettor, request.picks, finalStake) or AddBet(request.bettor, request.targetGUID, request.targetName, finalStake)
    if added then
        context.settled, request.paymentProcessed = true, true
        SetPaymentStatus(a, request.bettor, "PAID")
        Send("PAYMENT_STATUS", a.id, request.bettor, "PAID")
        if request.picks then
            Send("SERIES_BET_BEGIN", a.id, request.bettor, finalStake, #request.picks)
            for i, pick in ipairs(request.picks) do Send("SERIES_BET_PICK", a.id, request.bettor, i, pick.guid, pick.name) end
        else Send("CONFIRM", a.id, request.bettor, request.targetGUID, request.targetName, finalStake) end
        state.escrowRequests[context.sender] = nil
        Print("Stake received: " .. request.bettor .. " now participates with a total stake of " .. Money(finalStake) .. ".")
        self:Refresh()
    else
        context.settled, request.paymentProcessed = true, true
        state.payments[#state.payments + 1] = { name = request.bettor, amount = actualStake, reason = IsBossSeries(a.mode) and "Incomplete boss predictions – Refund" or "Item already assigned – Refund" }
        ClearPaymentStatus(a, request.bettor); Send("PAYMENT_STATUS", a.id, request.bettor, "CANCELLED")
        state.escrowRequests[context.sender] = nil
        if IsBossSeries(a.mode) then
            Print("Boss predictions could not be fully matched. The full stake was queued for a refund.")
        else
            Print("The prediction could not be activated (e.g. item already assigned). The full stake was queued for a refund.")
        end
        self:Refresh()
    end
end

function Gamble:BindEscrowTrade(sender, request)
    local context = state.tradeContext
    local wager = request and FindWager(request.id)
    if not context or context.direction ~= "unassigned" or not wager or not SamePlayer(wager.host, PlayerName()) then return end
    if not SamePlayer(context.partner, sender) then return end
    context.direction, context.sender, context.request = "incoming", sender, request
    if context.confirmed or context.bothAccepted then self:CompleteEscrowTrade() end
end

function Gamble:CompletePayoutTrade()
    self:PruneTestPayments()
    local context = state.tradeContext
    if not context or context.direction ~= "payout" or not context.payment then return end
    if context.settled then return end
    local payment=context.payment
    local entries=payment.entries or {payment}
    if payment.entries and (not context.moneyReadable or context.offered~=payment.amount) then
        Print("Gesamtauszahlung nicht verbucht: Handelsbetrag ist nicht bestätigt oder stimmt nicht mit "..Money(payment.amount).." überein.")
        return
    end
    context.settled=true
    for _,first in ipairs(entries) do
    local queuedIndex
    for i,queued in ipairs(state.payments) do if queued==first then queuedIndex=i; break end end
    if queuedIndex then
        table.remove(state.payments, queuedIndex)
        if GambleBankSecurity and first.wagerID then
            local reason = tostring(first.reason or ""):lower()
            local refund = reason:find("rück", 1, true) ~= nil or reason:find("refund", 1, true) ~= nil
            GambleBankSecurity:CompleteObligation(first.wagerID, first.name, first.amount, refund)
        end
        Print("Payout completed: " .. Money(first.amount) .. "  to " .. DisplayName(first.name) .. ".")
        local wager = FindWager(first.wagerID)
        if wager and wager.mode == "LAST_MAN_STANDING" then
            wager.lmsPaidOut = wager.lmsPaidOut or {}; wager.lmsPaidOut[first.name] = first.amount
            DebugLMS("PAYOUT " .. DisplayName(first.name) .. " " .. Money(first.amount))
            local pending = false; for _, payment in ipairs(state.payments) do if payment.wagerID == wager.id then pending = true; break end end
            if not pending then wager.lmsState = "FINISHED" end
        elseif wager and IsEncounterBetMode(wager.mode) then
            wager.encounterPaidOut = wager.encounterPaidOut or {}; wager.encounterPaidOut[first.name] = first.amount
            DebugEncounter("PAYOUT: " .. DisplayName(first.name) .. " " .. Money(first.amount))
        end
        Send("PAYOUT_DONE", first.wagerID or "", first.name, first.amount)
    end
    end
    state.pendingTrade=nil; SaveSession(); self:Refresh()
    Print("Gesamtauszahlung abgeschlossen: "..Money(payment.amount).." an "..DisplayName(payment.name)..".")
end

function Gamble:OnAddonMessage(prefix, message, channel, sender)
    if prefix==PREFIX and type(message)=="string" and message:find("GMB_FRAGMENT\t",1,true)==1 then
        if channel~="PARTY" and channel~="RAID" and channel~="INSTANCE_CHAT" then return end
        if not SamePlayer(sender,PlayerName()) and not IsInOurGroup(sender) then return end
        local id,index,count,part=message:match("^GMB_FRAGMENT\t([^\t]+)\t(%d+)\t(%d+)\t(.*)$")
        index,count=tonumber(index),tonumber(count)
        if not id or #id>40 or not index or not count or count<1 or count>48 or index<1 or index>count or #part>160 then return end
        state.messageFragments=state.messageFragments or {};local now=GetTime();local active=0
        for key,buffer in pairs(state.messageFragments) do if now-buffer.stamp>30 then state.messageFragments[key]=nil else active=active+1 end end
        local key=CanonicalPlayerName(sender)..":"..id;local buffer=state.messageFragments[key]
        if not buffer then if active>=64 then return end;buffer={count=count,parts={},stamp=now};state.messageFragments[key]=buffer end
        if buffer.count~=count then state.messageFragments[key]=nil;return end
        buffer.parts[index]=part
        for i=1,count do if not buffer.parts[i] then return end end
        state.messageFragments[key]=nil
        local complete=table.concat(buffer.parts)
        if complete:find("GMB_FRAGMENT\t",1,true)==1 then return end
        return self:OnAddonMessage(prefix,complete,channel,sender)
    end
    if GambleLocalTest and type(message)=="string" then
        local id=message:match("^[^\t]+\t([^\t]+)")
        if GambleLocalTest:IsWager(id) then return end
    end
    if prefix ~= PREFIX then return end
    if channel ~= "PARTY" and channel ~= "RAID" and channel ~= "INSTANCE_CHAT" then return end
    local p = Split(message); local command = p[1]
    if command=="RANK_LIST_SNAPSHOT" or command=="RANK_LIST_BEGIN" or command=="RANK_LIST_ROW" or command=="RANK_LIST_END" or command=="RANK_LIST_REQUEST" then
        state.bossListReceived=state.bossListReceived or {}
        state.bossListReceived[command]=(state.bossListReceived[command] or 0)+1
    end
    if command=="RAID_EXTEND" then
        local a=FindWager(p[2]);local total,fee=tonumber(p[5]),tonumber(p[6])
        if not a or not a.raidNight or a.result or not SamePlayer(sender,a.host) or SamePlayer(sender,PlayerName()) or fee~=a.raidPerBoss then return end
        if self:ApplyRaidExtension(a,{name=p[3],encounterID=tonumber(p[4])},total) then SaveSession();self:Refresh() end
        return
    end
    if command=="RAID_PICK_REQUEST" or command=="RAID_PICK_CONFIRMED" or command=="RAID_LOOT_LOCK" or command=="RAID_LOOT_ITEM" or command=="RAID_LOOT_DONE" then
        local a=FindWager(p[2])
        if not a or not a.raidNight or a.result then return end
        if command=="RAID_PICK_REQUEST" and SamePlayer(a.host,PlayerName()) and IsInOurGroup(sender) then
            local index=tonumber(p[3])
            if p[6] then index=nil;for i,boss in ipairs(a.bosses) do if boss.name==p[6] then index=i;break end end end
            if index then self:ApplyRaidPick(a,sender,index,{guid=p[4],name=p[5]}) end
        elseif SamePlayer(sender,a.host) and not SamePlayer(sender,PlayerName()) then
            if command=="RAID_PICK_CONFIRMED" then
                local index=tonumber(p[4]);local _,bet=FindBetKey(a,p[3])
                if index and a.bosses[index] and bet then
                    bet.picks=bet.picks or {};bet.picks[index]={guid=p[5],name=p[6]}
                    if state.active==a and SamePlayer(p[3],PlayerName()) then
                        state.seriesPicks[index]=bet.picks[index]
                        if state.seriesStep==index then state.selectedGUID=p[5];state.selectedName=p[6] end
                    end
                end
            else
                local index=tonumber(p[3]);if not index or not a.bosses[index] or a.raidGame~="LOOT" then return end
                if command=="RAID_LOOT_LOCK" then a.locked=true;a.currentSeriesBoss=index
                elseif command=="RAID_LOOT_ITEM" then
                    a.raidLootIncoming=a.raidLootIncoming or {};a.raidLootIncoming[index]=a.raidLootIncoming[index] or {}
                    if tostring(p[4]):match("^ITEM:%d+$") then a.raidLootIncoming[index][p[4]]=true end
                else self:RecordRaidLoot(a,index,(a.raidLootIncoming or {})[index],p[4]=="1",true) end
            end
            SaveSession();self:Refresh()
        end
        return
    end
    if command=="BOSS_SYNC" or command=="BOSS_SYNC_ACK" or command=="BOSS_SYNC_STATUS" then
        local a=FindWager(p[2])
        if not a or (a.mode~="NEXT_BOSS" and a.mode~="LAST_MAN_STANDING") or a.result or a.locked then return end
        if command=="BOSS_SYNC_ACK" then
            if SamePlayer(a.host,PlayerName()) and tonumber(p[3])==a.bossChoiceRevision and p[4]==a.bossChoiceSignature then
                a.bossChoiceAcks=a.bossChoiceAcks or {};a.bossChoiceAcks[CanonicalPlayerName(sender)]=p[3]..":"..p[4]
                self:BroadcastBossSyncStatus(a)
            end
        elseif SamePlayer(sender,a.host) and not SamePlayer(sender,PlayerName()) then
            if command=="BOSS_SYNC" then
                local revision=tonumber(p[3]);local signature=self:BossListSignature({{name=p[5],encounterID=tonumber(p[6])}})
                if not revision or revision<(a.bossChoiceRevision or 0) or signature~=p[4] then return end
                local changed=a.bossChoiceSignature and a.bossChoiceSignature~=signature
                if a.bossChoiceSignature~=signature then a.readyStatus={};a.awaitingStart=true end
                a.bossName=p[5];a.bossEncounterID=tonumber(p[6]);a.context=p[7] or ""
                a.bossChoiceRevision=revision;a.bossChoiceSignature=signature
                Send("BOSS_SYNC_ACK",a.id,revision,signature)
                if changed then self:NotifyBossChoicesChanged(a,"BOSS:"..revision..":"..signature) end
                self:ShowNextRoundInvite(a)
            elseif tonumber(p[3])==a.bossChoiceRevision and p[4]==a.bossChoiceSignature then
                local synced,total=tonumber(p[5]),tonumber(p[6])
                if synced and total and synced>=0 and total>=synced then a.rankSyncCounts={synced=synced,total=total} end
            end
        end
        SaveSession();self:Refresh();return
    end
    if (command=="CONFIRM" or command=="SERIES_BET_BEGIN" or command=="SERIES_BET_PICK") and SamePlayer(sender,PlayerName()) then return end
    if command=="REMATCH_PLAYER" or command=="REMATCH_PICK" then
        local a=FindWager(p[2])
        if a and not a.result and SamePlayer(sender,a.host) and not SamePlayer(sender,PlayerName()) then
            a.rematchParticipants=a.rematchParticipants or {}
            if command=="REMATCH_PLAYER" then
                local stake=tonumber(p[6]);if not stake or stake<a.minimum then return end
                a.rematchParticipants[p[3]]={bettor=p[3],targetGUID=p[4]~="" and p[4] or nil,targetName=p[5],stake=stake,picks={}}
                a.rematchOf=p[8]~="" and p[8] or a.rematchOf
                if p[9] then a.rematchNoWinner=p[9]=="1" end
                local _,bet=FindBetKey(a,p[3])
                if p[7]=="PAID" and not bet then
                    bet={bettor=p[3],targetGUID=p[4]~="" and p[4] or nil,targetName=p[5],stake=stake,picks={}}
                    a.bets[p[3]]=bet;SetPaymentStatus(a,p[3],"PAID")
                    local source=FindWager(p[8])
                    if source then source.refundsRolledTo=source.refundsRolledTo or {};source.refundsRolledTo[CanonicalPlayerName(p[3])]=a.id end
                    if SamePlayer(p[3],PlayerName()) then
                        if state.pendingJoin and state.pendingJoin.id==a.id then state.pendingJoin=nil end
                        if self.winnerFrame and self.winnerFrame.finalWagerID==p[8] then self.winnerFrame:Hide() end
                    end
                elseif not bet then SetPaymentStatus(a,p[3],"PENDING") end
                if not bet and SamePlayer(p[3],PlayerName()) and self.uiTab=="DETAIL" and self.detailWagerID==a.id then
                    state.selectedGUID=p[4]~="" and p[4] or nil;state.selectedName=p[5];SetMoneyBoxes(stake)
                end
                if SamePlayer(p[3],PlayerName()) then self:ShowNextRoundInvite(a) end
            else
                local bet=a.rematchParticipants[p[3]];local index=tonumber(p[4])
                if bet and index and index>=1 and index<=#a.bosses then
                    bet.picks[index]={guid=p[5],name=p[6]}
                    local _,paid=FindBetKey(a,p[3]);if paid then paid.picks[index]={guid=p[5],name=p[6]} end
                    if SamePlayer(p[3],PlayerName()) and self.uiTab=="DETAIL" and self.detailWagerID==a.id and not OwnBet(a) then state.seriesPicks[index]={guid=p[5],name=p[6]} end
                end
            end
            SaveSession();self:Refresh()
        end
        return
    end
    if command=="FORCE_DELETE" then
        local wager=FindWager(p[2])
        if wager and SamePlayer(sender,wager.host) and not SamePlayer(sender,PlayerName()) then self:ForceDeleteWager(wager.id,true) end
        return
    end
    if command == "SERIES_JOIN_BEGIN" or command == "SERIES_JOIN_PICK" or command == "SERIES_EDIT_BEGIN" or command == "SERIES_EDIT_PICK" then
        local addressed=FindWager(p[2])
        if addressed and addressed.awaitingStart == false then return end
    end
    state.lastCommReceived = time()
    if command == "LOBBY_SYNC_BEGIN" or command == "LOBBY_SYNC_ITEM" or command == "LOBBY_SYNC_END" then
        if not CanRead(sender) or SamePlayer(sender,PlayerName()) then return end
        state.lobbyInventories=state.lobbyInventories or {}
        local key=CanonicalPlayerName(sender)
        if command=="LOBBY_SYNC_BEGIN" then state.lobbyInventories[key]={token=p[2],ids={}}
        else
            local inventory=state.lobbyInventories[key]
            if not inventory or inventory.token~=p[2] then return end
            if command=="LOBBY_SYNC_ITEM" then inventory.ids[p[3]]=true
            else
                for _,wager in ipairs(state.wagers) do
                    if SamePlayer(wager.host,sender) then
                        wager.hostMissing=not wager.result and not inventory.ids[wager.id] or nil
                        if wager.hostMissing and state.active==wager then
                            state.active=nil; self.detailWagerID=nil; self.uiTab="RUNNING"
                        end
                        if wager.hostMissing and self.inviteFrame and self.inviteFrame.wager==wager then self.inviteFrame:Hide() end
                    end
                end
                state.lobbyInventories[key]=nil
                SaveSession(); self:Refresh()
            end
        end
        return
    end
    if command == "BET_START" then
        local a=FindWager(p[2])
        if a and (a.rankSingleBoss or a.raidNight) and p[3] and p[3]~="" and tonumber(p[3])~=a.rankListRevision then return end
        if a and a.raidNight then a.raidPlaces=tonumber(p[4]) or a.raidPlaces end
        if a and a.mode=="BOSS_DAMAGE_SERIES" then a.rankPlaces=tonumber(p[4]) or a.rankPlaces end
        if a and (a.mode=="NEXT_BOSS" or a.mode=="LAST_MAN_STANDING") and p[3] and p[3]~="" and tonumber(p[3])~=a.bossChoiceRevision then return end
        if a and SamePlayer(sender,a.host) and not a.result then a.awaitingStart=false; a.setupPending=nil; SaveSession(); self:Refresh() end
        return
    end
    if command == "BET_EXCLUDE" then
        local a=FindWager(p[2])
        if a and SamePlayer(sender,a.host) and not a.result then
            local key=FindBetKey(a,p[3]); if key then a.bets[key]=nil end
            SetPaymentStatus(a,p[3],"CANCELLED")
            if SamePlayer(p[3],PlayerName()) then self:ShowRefundAnnouncement(a.host,tonumber(p[4]) or 0,a.id) end
            SaveSession(); self:Refresh()
        end
        return
    end
    if command=="BOSS_RESET" then
        if not CanRead(sender) or SamePlayer(sender,PlayerName()) or not IsInOurGroup(sender) then return end
        local stamp=tonumber(p[3])
        if stamp and stamp>0 and stamp<=(GetServerTime and GetServerTime() or time())+5 then self:ResetInstanceProgress(p[2],stamp,true) end
        return
    end
    if command == "BOSS_PROGRESS_GET" or command == "BOSS_PROGRESS" then
        if not CanRead(sender) or SamePlayer(sender, PlayerName()) then return end
        local current = BettingInstanceName()
        local sameInstance=current and (ResolveInstanceDataName(current)==p[2] or (GambleData.InstanceFamily and GambleData.InstanceFamily(current)==GambleData.InstanceFamily(p[2])))
        if not sameInstance or not BOSS_FALLBACKS[p[2]] then return end
        local reset=(state.bossResetTimes or {})[p[2]] or 0
        local remoteReset=tonumber(command=="BOSS_PROGRESS_GET" and p[3] or p[5]) or 0
        if remoteReset~=reset then
            if reset>remoteReset then Send("BOSS_RESET",p[2],reset) end
            return
        end
        if command == "BOSS_PROGRESS_GET" then
            state.bossSyncReplies = state.bossSyncReplies or {}
            local now = GetTime()
            if now - (state.bossSyncReplies[sender] or -10) < 3 then return end
            state.bossSyncReplies[sender] = now
            local prefix = NormalizeInstanceName(p[2]) .. ":"
            for key in pairs(state.defeatedBosses) do
                if key:sub(1, #prefix) == prefix then
                    local bossKey = key:sub(#prefix + 1)
                    if bossKey:match("^id%d+$") then Send("BOSS_PROGRESS", p[2], "", bossKey:sub(3),reset)
                    else Send("BOSS_PROGRESS", p[2], bossKey, "",reset) end
                end
            end
        else
            local bossName, encounterID = p[3] or "", tonumber(p[4])
            if bossName == "" and not encounterID then return end
            MarkBossDefeated(p[2], bossName, encounterID)
            -- Update available options only; never rewrite an already-created series.
            for i = #state.bosses, 1, -1 do
                local boss = state.bosses[i]
                if IsBossDefeated(current, boss.name, boss.encounterID) then
                    if not state.active and state.selectedType=="ITEM_DROP" then boss.defeated=true
                    else
                    if state.selectedBoss == boss then state.selectedBoss = nil; wipe(state.lootItems) end
                    table.remove(state.bosses, i)
                    end
                end
            end
            state.allBossesDefeated = #state.bosses == 0
            if not state.active and state.selectedType=="ITEM_DROP" then
                state.allBossesDefeated=true
                for _,boss in ipairs(state.bosses) do if not boss.defeated then state.allBossesDefeated=false;break end end
            end
            self:Refresh()
        end
        return
    end
    if command == "BET_READY" or command == "BET_READY_STATE" or command == "BET_READY_GET" then
        local a = FindWager(p[2])
        if not a or a.don or not GambleReadyCheck then return end
        if command == "BET_READY_GET" then
            if SamePlayer(a.host, PlayerName()) and not SamePlayer(sender, PlayerName()) then
                a.readyRequests = a.readyRequests or {}
                local now = GetTime()
                if now - (a.readyRequests[sender] or -10) < 2 then return end
                a.readyRequests[sender] = now
                for name, value in pairs(a.readyStatus or {}) do Send("BET_READY_STATE", a.id, name, value and 1 or 0) end
            end
        elseif command == "BET_READY" then
            if SamePlayer(a.host, PlayerName()) and GambleReadyCheck:Set(a, sender, p[3] == "1", SamePlayer) then
                Send("BET_READY_STATE", a.id, sender, GambleReadyCheck:IsReady(a, sender, SamePlayer) and 1 or 0)
                self:TryAutomaticBossStart(a)
                SaveSession(); self:Refresh()
            end
        elseif SamePlayer(sender, a.host) and p[3] and GambleReadyCheck:Set(a, p[3], p[4] == "1", SamePlayer) then
            SaveSession(); self:Refresh()
        end
        return
    end
    if command == "PING" then Send("PONG", ADDON_VERSION); return end
    if command=="LOBBY_REQUEST" then
        if SamePlayer(sender,PlayerName()) then return end
        state.lobbyReplies=state.lobbyReplies or {}
        local key=CanonicalPlayerName(sender);local now=GetTime()
        if now-(state.lobbyReplies[key] or -10)<3 then return end
        state.lobbyReplies[key]=now
        SendLobbyInventory()
        for _,wager in ipairs(state.wagers) do AnnounceWager(wager) end
        return
    end
    if command == "PONG" then
        if sender and CanRead(sender) then state.knownVersions[CanonicalPlayerName(sender)] = p[2] or ADDON_VERSION end
        self:RefreshVersionLabel(); return
    end
    if command == "VERSION" or command == "VERSION_REPLY" then
        if not SamePlayer(sender,PlayerName()) then
            SendLobbyInventory()
        end
        if p[2] and p[2] ~= "" and sender and CanRead(sender) then state.knownVersions[CanonicalPlayerName(sender)] = p[2] end
        if command == "VERSION" and not SamePlayer(sender, PlayerName()) then
            Send("VERSION_REPLY", ADDON_VERSION)
            for _, wager in ipairs(state.wagers) do AnnounceWager(wager) end
        end
        self:RefreshVersionLabel()
        return
    end
    if command ~= "OPEN" and command ~= "PAYOUT_DONE" and p[2] then
        local addressed = FindWager(p[2])
        if addressed then state.active = addressed end
    end
    if command=="RESULT_PICKS_REQUEST" then
        local a=FindWager(p[2])
        if not a or not a.result or not a.result.rankedDamage or not SamePlayer(a.host,PlayerName()) or not IsInOurGroup(sender) then return end
        a.resultHistoryRequests=a.resultHistoryRequests or {}
        local key=CanonicalPlayerName(sender);local now=GetTime()
        if a.resultHistoryRequests[key] and now-a.resultHistoryRequests[key]<2 then return end
        a.resultHistoryRequests[key]=now
        AnnounceWager(a);return
    elseif command=="RESULT_PICKS_BEGIN" or command=="RESULT_PICKS_ROW" or command=="RESULT_PICKS_END" then
        local a=FindWager(p[2])
        if not a or a.mode~="BOSS_DAMAGE_SERIES" or not a.result or not a.result.rankedDamage or not SamePlayer(sender,a.host) or SamePlayer(a.host,PlayerName()) or not p[3] or p[3]=="" then return end
        local key=CanonicalPlayerName(p[3])
        a.resultHistoryIncoming=a.resultHistoryIncoming or {}
        if command=="RESULT_PICKS_BEGIN" then
            local stake,count=tonumber(p[4]),tonumber(p[5])
            if not stake or stake<0 or not count or count<1 or count>100 or count~=#(a.bosses or {}) then return end
            a.resultHistoryIncoming[key]={bettor=p[3],stake=stake,count=count,picks={}}
        else
            local incoming=a.resultHistoryIncoming[key];if not incoming then return end
            if command=="RESULT_PICKS_ROW" then
                local index=tonumber(p[4])
                if index and index==floor(index) and index>=1 and index<=incoming.count and p[5] then incoming.picks[index]={guid=p[5],name=p[6]} end
            else
                for index=1,incoming.count do if not incoming.picks[index] then return end end
                a.resultPredictions=a.resultPredictions or {};a.resultPredictions[key]=incoming;a.resultHistoryIncoming[key]=nil
                SaveSession();self:Refresh()
                if self.resultComparison and self.resultComparison.id==a.id then self:RenderResultComparison(a) end
            end
        end
        return
    elseif command=="RANK_LIST_REQUEST" then
        local a=FindWager(p[2])
        if not a or a.result or a.testMode or not SamePlayer(a.host,PlayerName()) or not IsInOurGroup(sender) or (a.mode~="BOSS_DAMAGE_SERIES" and not a.raidNight) then return end
        state.bossListReplies=state.bossListReplies or {}
        local key=a.id..":"..CanonicalPlayerName(sender);local now=GetTime()
        if now-(state.bossListReplies[key] or -10)<2 then return end
        state.bossListReplies[key]=now
        AnnounceWager(a)
        return
    elseif command=="RANK_LIST_ACK" then
        local a=FindWager(p[2])
        if a and SamePlayer(a.host,PlayerName()) and tonumber(p[3])==a.rankListRevision and p[4]==self:BossListSignature(a.bosses) then
            a.rankListAcks=a.rankListAcks or {}
            a.rankListAcks[CanonicalPlayerName(sender)]=tostring(a.rankListRevision)..":"..p[4]
            self:BroadcastBossSyncStatus(a)
            self:TryAutomaticBossStart(a)
            SaveSession();self:Refresh()
        end
        return
    elseif command=="RANK_TARGET_REQUEST" or command=="RANK_PICK_REQUEST" then
        local a=FindWager(p[2]); local index=tonumber(p[3])
        if a and command=="RANK_PICK_REQUEST" and p[5] and p[5]~="" then
            index=nil
            for i,boss in ipairs(a.bosses or {}) do if boss.name==p[5] then index=i;break end end
        end
        if not a or a.mode~="BOSS_DAMAGE_SERIES" or a.result or not index or not a.bosses[index] or not SamePlayer(a.host,PlayerName()) or not IsInOurGroup(sender) then return end
        if command=="RANK_TARGET_REQUEST" then self:BroadcastBossRankTarget(a,index)
        elseif not self:ApplyBossRankPick(a,sender,index,p[4]) then Send("RANK_PICK_REJECTED",a.id,sender,index) end
        return
    elseif command:sub(1,5) == "RANK_" then
        local a=FindWager(p[2])
        if not a then state.lastRankReject="wager not known: "..tostring(p[2]);return end
        if (not GambleDamageBets:IsMode(a.mode) and not a.raidNight) or not SamePlayer(sender,a.host) then
            state.lastRankReject="sender/mode rejected: "..tostring(sender).." / "..tostring(a.host).." / "..tostring(a.mode);return
        end
        local repairData=a.rankRepairIncoming and (command=="RANK_BEGIN" or command=="RANK_POS" or command=="RANK_BOSS")
        if a.result and command~="RANK_SCORE" and command~="RANK_END" and command~="RANK_RESULT_REPAIR_BEGIN" and not repairData then return end
        if SamePlayer(PlayerName(),a.host) then return end
        if command=="RANK_RESULT_REPAIR_BEGIN" then
            local revision=tonumber(p[3])
            if not revision or revision<=(a.rankResultRevision or 0) or revision%1~=0 then return end
            a.rankRepairIncoming=revision
        elseif command=="RANK_RECONFIGURE" then
            if tonumber(p[3]) and tonumber(p[3])>(a.rankListRevision or 0) and not a.currentSeriesBoss and not a.rankPendingEncounter then a.awaitingStart=true;a.locked=false;a.rankAwaitingFinish=nil;a.rankEndBossKilled=nil end
        elseif command=="RANK_SYNC_STATUS" then
            if tonumber(p[3])==a.rankListRevision and p[4]==a.rankListSignature then
                local synced,total=tonumber(p[5]),tonumber(p[6])
                if synced and total and synced>=0 and total>=synced then a.rankSyncCounts={synced=synced,total=total} end
            end
        elseif command=="RANK_TARGET" and a.mode=="BOSS_DAMAGE_SERIES" then
            local index=tonumber(p[3]); if index and a.bosses[index] then GambleDamageBets:OpenBossPick(self,a,index) end
        elseif command=="RANK_PICK_CONFIRMED" and a.mode=="BOSS_DAMAGE_SERIES" then
            local index=tonumber(p[4]); local _,bet=FindBetKey(a,p[3])
            if p[6] and p[6]~="" then
                index=nil
                for i,boss in ipairs(a.bosses or {}) do if boss.name==p[6] then index=i;break end end
            end
            if index and a.bosses[index] and bet and GambleDamageBets:Valid(a,p[5]) then
                bet.picks[index]={guid=p[5],name="Top "..GambleDamageBets:Places(a)}
                if state.active==a and SamePlayer(p[3],PlayerName()) then state.seriesPicks[index]=bet.picks[index] end
                local popup=GambleDamageBets.bossPick
                if popup and popup.wager==a and popup.index==index and SamePlayer(p[3],PlayerName()) then
                    popup.draft=GambleDamageBets:Decode(p[5]); popup.status="Tipp von der Bank bestätigt."
                    if GambleDamageBets.bossPickFrame and GambleDamageBets.bossPickFrame:IsShown() then GambleDamageBets:RenderBossPick() end
                end
            end
        elseif command=="RANK_PICK_REJECTED" and SamePlayer(p[3],PlayerName()) then
            local popup=GambleDamageBets.bossPick
            if popup and popup.wager==a and popup.index==tonumber(p[4]) then
                popup.status="Tipp nicht übernommen: Boss bereits gepullt oder Tipp ungültig."
                GambleDamageBets:RenderBossPick()
            end
        elseif command=="RANK_LIST_SNAPSHOT" and (a.mode=="BOSS_DAMAGE_SERIES" or a.raidNight) then
            local count=tonumber(p[6]);if not count or count<1 or count>100 or count~=floor(count) or #p~=6+count*4 then return end
            local list={count=count,revision=tonumber(p[3]),signature=p[4],top=tonumber(p[5]),rows={}}
            for index=1,count do
                local offset=7+(index-1)*4
                if not p[offset] or p[offset]=="" then return end
                list.rows[index]={name=p[offset],encounterID=tonumber(p[offset+1]),rare=p[offset+2]=="1",npcID=tonumber(p[offset+3])}
            end
            self:ApplyReceivedBossList(a,list)
        elseif command=="RANK_LIST_BEGIN" and (a.mode=="BOSS_DAMAGE_SERIES" or a.raidNight) and (a.awaitingStart~=false or (a.rankSingleBoss and not a.locked) or not a.rankListSignature or #(a.bosses or {})==0) then
            local count=tonumber(p[3]); if not count or count<1 or count>100 then return end
            local revision=tonumber(p[4])
            if not revision or revision<(a.rankListRevision or 0) then return end
            local top=tonumber(p[6]);if top and top>=1 and top<=40 and top==floor(top) then a.rankTop=top end
            a.rankIncomingBosses={count=count,rows={},revision=revision,signature=p[5]}
        elseif command=="RANK_LIST_ROW" and a.rankIncomingBosses then
            local index=tonumber(p[3]); local list=a.rankIncomingBosses
            if tonumber(p[7])==list.revision and index and index>=1 and index<=list.count then list.rows[index]={name=p[4],encounterID=tonumber(p[5]),rare=p[6]=="1"} end
        elseif command=="RANK_LIST_END" and a.rankIncomingBosses then
            local list=a.rankIncomingBosses
            if tonumber(p[3])~=list.revision or p[4]~=list.signature then return end
            self:ApplyReceivedBossList(a,list)
        elseif command=="RANK_LOCK" and a.mode=="BOSS_DAMAGE_SERIES" then
            local index=tonumber(p[3]); if not index or not a.bosses[index] then return end
            a.locked=true; a.currentSeriesBoss=index; GambleDamageBets:LockBossPick(a,index)
        elseif command=="RANK_WIPE" and a.mode=="BOSS_DAMAGE_SERIES" then
            a.currentSeriesBoss=nil
        elseif command=="RANK_REVIEW" and a.mode=="BOSS_DAMAGE_SERIES" then
            a.rankAwaitingFinish=true; if p[3]=="1" then a.rankEndBossKilled=true end
        elseif command=="RANK_CONTINUE" and a.mode=="BOSS_DAMAGE_SERIES" then
            a.rankAwaitingFinish=nil
        elseif command=="RANK_BEGIN" then
            local index=tonumber(p[3]); if not index or index<1 or (a.mode=="BOSS_DAMAGE_SERIES" and not a.bosses[index]) or (a.mode=="DAMAGE_RACE" and index~=1) then return end
            a.rankIncoming=a.rankIncoming or {}; a.rankIncoming[index]={}
        elseif command=="RANK_POS" then
            local index,place=tonumber(p[3]),tonumber(p[4]); local ranking=a.rankIncoming and a.rankIncoming[index]
            if ranking and place and place>=1 and place<=40 and a.snapshot[p[5]] then ranking[place]=ranking[place] or {}; ranking[place][p[5]]=true end
        elseif command=="RANK_BOSS" then
            local index=tonumber(p[3]); if not index or index<1 or (a.mode=="BOSS_DAMAGE_SERIES" and not a.bosses[index]) or (a.mode=="DAMAGE_RACE" and index~=1) then return end
            local ranking=a.rankIncoming and a.rankIncoming[index]; if not ranking then return end
            a.rankResults=a.rankResults or {}; a.rankResults[index]=ranking; a.rankIncoming[index]=nil
            if a.mode=="BOSS_DAMAGE_SERIES" then
                local failed=p[4] and p[4]~=""
                a.seriesResults[index]={name=failed and "Not scored" or "Scored",nobody=true}; a.currentSeriesBoss=nil
                if not failed then local boss=a.bosses[index];MarkBossDefeated(a.instanceName,boss.name,boss.encounterID) end
                if failed then a.rankMeasurementFailed=p[4] end
            end
            if GambleDamageBets.bossPick and GambleDamageBets.bossPick.wager==a and GambleDamageBets.bossPick.index==index and GambleDamageBets.bossPickFrame then GambleDamageBets.bossPickFrame:Hide() end
        elseif command=="RANK_SCORE" then
            if (tonumber(p[7]) or 0)<math.max(a.rankResultRevision or 0,a.rankRepairIncoming or 0) then return end
            local score,payout=tonumber(p[4]),tonumber(p[5])
            if not score or not payout or score<0 or payout<0 then return end
            a.rankScores=a.rankScores or {}; a.rankPayouts=a.rankPayouts or {}
            local _,bet=FindBetKey(a,p[3]);local player=bet and bet.bettor or (SamePlayer(p[3],a.host) and a.host or p[3])
            for name in pairs(a.rankScores) do if name~=player and SamePlayer(name,player) then a.rankScores[name]=nil end end
            a.rankScores[player]=score;a.rankPayouts[player]=payout
            if a.raidNight then a.raidRefunds=a.raidRefunds or {};a.raidRefunds[player]=tonumber(p[6]) or 0 end
        elseif command=="RANK_END" then
            local revision=tonumber(p[7]) or 0
            if revision<math.max(a.rankResultRevision or 0,a.rankRepairIncoming or 0) then return end
            a.hostMissing=nil
            a.rankBest=tonumber(p[4]) or 0
            if a.raidNight then a.bankCut=tonumber(p[6]) or 0 end
            if a.result then
                if a.rankRepairIncoming then
                    a.rankResultRevision=revision;a.rankRepairIncoming=nil;a.currentSeriesBoss=nil;a.rankPendingEncounter=nil
                    a.result.void=p[3]=="1";if p[5] and p[5]~="" then a.result.name=p[5] end
                end
                a.seriesScores=a.rankScores;a.seriesPayouts=a.rankPayouts;SaveSession();self:Refresh();return
            end
            self:FinishRankDamage(a,p[3]=="1",p[5]~="" and p[5] or nil,true)
            return
        end
        self:TryAutomaticBossStart(a)
        SaveSession(); self:Refresh(); return
    elseif command == "OPEN" then
        local version, id, mode, bossName, bossEncounterID, context, targetGUID, targetName, stake = tonumber(p[2]), p[3], p[4], p[5], tonumber(p[6]), p[7], p[8], p[9], tonumber(p[10])
        if version ~= VERSION then
            Print("Bet from " .. DisplayName(sender) .. " could not be loaded: incompatible Gamble versions. Both players must update.")
            return
        end
        if not id or not stake or stake<0 or (stake==0 and mode~="DAMAGE_RACE") then return end
        local known=FindWager(id)
        if known and SamePlayer(known.host,sender) and not known.result then
            known.hostMissing=nil
            if known.setupPending and p[11]=="1" then known.mode=mode end
            known.bossName,known.bossEncounterID,known.context=bossName or "",bossEncounterID,context or ""
            if p[11] then known.setupPending=p[11]=="1" or nil end
            if p[12] and p[12]~="" then known.instanceName=ResolveInstanceDataName(p[12]) end
            if p[15] then known.rankSingleBoss=p[15]=="1" end
            if p[16] then known.raidNight=p[16]=="1";known.raidPerBoss=tonumber(p[17]);if known.raidNight then known.minimum=floor(stake) end end
            if known.setupPending then known.minimum=floor(stake);if not known.raidNight then known.raidGame=nil end end
            if p[18] and p[18]~="" then known.raidGame=p[18] end
            local top=tonumber(p[19]);if top and top>=1 and top<=40 and top==floor(top) then known.rankTop=top end
            if known.raidNight and self.inviteFrame and self.inviteFrame:IsShown() and self.inviteFrame.wager==known then self:ShowWagerInvite(sender,known) end
            SaveSession();self:Refresh()
        elseif not known then
            state.selectedType = mode
            state.selectedGUID, state.selectedName = nil, nil
            if IsBossSeries(mode) then LoadCurrentInstanceBosses(); wipe(state.seriesPicks); state.seriesStep = 1 end
            if mode == "ITEM_DROP" then
                LoadCurrentInstanceBosses()
                for _, boss in ipairs(state.bosses) do if (bossEncounterID and boss.encounterID == bossEncounterID) or boss.name == bossName then state.selectedBoss = boss; LoadBossLoot(boss); break end end
            end
            NewActive(id, sender, floor(stake), targetGUID, targetName, floor(stake), mode, bossName, context, bossEncounterID)
            if p[11] then state.active.setupPending=p[11]=="1" or nil
            elseif not targetGUID or targetGUID == "" then state.active.setupPending = true end
            if p[12] and p[12]~="" then state.active.instanceName=ResolveInstanceDataName(p[12]) end
            if p[13] and p[13]~="" then state.active.rematchOf=p[13];state.active.rematchNoWinner=p[14]=="1" end
            if p[15] then state.active.rankSingleBoss=p[15]=="1" end
            if p[16] then state.active.raidNight=p[16]=="1";state.active.raidPerBoss=tonumber(p[17]) end
            if p[18] and p[18]~="" then state.active.raidGame=p[18] end
            local top=tonumber(p[19]);if top and top>=1 and top<=40 and top==floor(top) then state.active.rankTop=top end
            if mode=="BOSS_DAMAGE_SERIES" and not state.active.rankSingleBoss then state.active.bosses=state.active.rankBossPool or state.bosses end
            Print(sender .. " opened a bet (minimum " .. Money(stake) .. ").")
            local openedWager = state.active
            self:Refresh()
            self:ShowWagerInvite(sender, openedWager)
        end
    elseif command == "LMS_BOSS" or command=="BOSS_CHOICE" then
        local a=state.active
        if a and (a.mode=="LAST_MAN_STANDING" or a.mode=="NEXT_BOSS") and p[2]==a.id and SamePlayer(sender,a.host) and PrePullChoiceEditable(a) then
            a.bossName,a.bossEncounterID,a.context=p[3] or "",tonumber(p[4]),p[5] or ""
            state.selectedBoss=nil
            if a.mode=="NEXT_BOSS" and a.context=="Automatic: next detected boss" then state.selectedBoss={name="Automatic: next detected boss",automatic=true}
            else for _,boss in ipairs(BOSS_FALLBACKS[ResolveInstanceDataName(a.instanceName or "")] or state.bosses) do if boss.name==a.bossName then state.selectedBoss=boss;break end end end
            a.readyStatus={};SaveSession();self:Refresh()
        end
    elseif command == "CONFIG" then
        local a = state.active
        if a and p[2] == a.id and SamePlayer(sender, a.host) then
            a.bossName, a.bossEncounterID, a.context = p[3] or "", tonumber(p[4]), p[5] or ""
            a.setupPending = nil
            if a.mode == "LAST_MAN_STANDING" then a.lmsState = "BETTING_OPEN" end
            if a.mode == "ITEM_DROP" then
                LoadCurrentInstanceBosses()
                for _, boss in ipairs(state.bosses) do
                    if (a.bossEncounterID and boss.encounterID == a.bossEncounterID) or BossNameMatches(boss.name, a.bossName) then
                        state.selectedBoss = boss; LoadBossLoot(boss); a.lootItems = {}
                        for _, item in ipairs(state.lootItems) do a.lootItems[#a.lootItems + 1] = { id = item.id, name = item.name, link = item.link, icon = item.icon, evidence=item.evidence, sourceNPC=item.sourceNPC, lootSamples=item.lootSamples } end
                        break
                    end
                end
            end
            self:Refresh()
        end
    elseif command == "EDIT" then
        local a = state.active
        local stake = tonumber(p[5])
        local _, previous = FindBetKey(a, sender)
        local validTarget = a and ((a.mode == "ITEM_DROP" and tostring(p[3]):match("^ITEM:%d+$")) or (IsEncounterBetMode(a.mode) and EncounterOption(a.mode, p[3])) or ValidPrediction(a,p[3]))
        local freeJoin=a and a.mode=="DAMAGE_RACE" and a.minimum==0 and stake==0
        if a and (a.awaitingStart ~= false or PrePullChoiceEditable(a)) and p[2] == a.id and SamePlayer(PlayerName(), a.host) and (previous or freeJoin) and not a.locked and not a.result and not a.cancelVote and (freeJoin or stake == previous.stake) and validTarget then
            if AddBet(sender, p[3], p[4], stake) then
                if freeJoin then SetPaymentStatus(a,sender,"PAID") end
                Send("CONFIRM", a.id, sender, p[3], p[4], stake)
                Print(DisplayName(sender) .. " changed their prediction.")
                self:Refresh()
            end
        end
    elseif command == "JOIN" then
        local a = state.active
        local stake, additionalStake = tonumber(p[5]), tonumber(p[6])
        if not additionalStake then additionalStake = stake end
        local _, oldBet = FindBetKey(a, sender)
        if a and p[2] == a.id and oldBet and stake and oldBet.stake >= stake then
            if SamePlayer(PlayerName(), a.host) then Send("PAYMENT_STATUS", a.id, sender, "PAID",oldBet.stake) end
            return
        end
        local validTarget = a and ((a.mode == "ITEM_DROP" and tostring(p[3]):match("^ITEM:%d+$")) or (IsEncounterBetMode(a.mode) and EncounterOption(a.mode, p[3])) or ValidPrediction(a,p[3]))
        if a and a.awaitingStart ~= false and p[2] == a.id and SamePlayer(sender, a.host) == false and not a.locked and not a.cancelVote and stake and additionalStake and additionalStake > 0 and stake >= a.minimum and (not oldBet or stake >= oldBet.stake) and validTarget then
            if SamePlayer(PlayerName(), a.host) and GambleBankSecurity then
                local allowed, reason = GambleBankSecurity:CanAcceptDeposits()
                if not allowed then Print("Deposit rejected: " .. tostring(reason) .. ". Existing obligations can still be paid."); Send("PAYMENT_STATUS", a.id, sender, "CANCELLED"); return end
            end
            SetPaymentStatus(a, sender, "PENDING")
            if SamePlayer(PlayerName(), a.host) then
                Send("PAYMENT_STATUS",a.id,sender,"PENDING")
                state.escrowRequests[sender] = { bettor = sender, targetGUID = p[3], targetName = p[4], stake = floor(additionalStake), totalStake = floor(stake), id = a.id }
                Print(sender .. " wants to participate with a total stake of " .. Money(stake) .. " and is now paying " .. Money(additionalStake) .. ".")
            end
            self:Refresh()
        end
    elseif command == "SERIES_JOIN_BEGIN" then
        local a, totalStake, additionalStake, count = FindWager(p[2]), tonumber(p[3]), tonumber(p[4]), tonumber(p[5])
        if a and a.raidNight and SamePlayer(a.host,PlayerName()) and totalStake~=a.minimum then AnnounceWager(a);return end
        if a and (a.mode=="BOSS_DAMAGE_SERIES" or a.raidNight) and SamePlayer(a.host,PlayerName()) then
            if a.setupPending then self:SendRankBossList(a);return end
            if a.rankListRevision and (tonumber(p[6])~=a.rankListRevision or p[7]~=a.rankListSignature) then
                -- Membership/payment use the host's current list. A stale list
                -- must not drop a join or leave a completed trade unassigned.
                self:SendRankBossList(a)
            end
        end
        local _, oldBet = FindBetKey(a, sender)
        -- The participant retries its predictions after trade completion. An
        -- already booked deposit must not become pending or be booked twice.
        if a and IsBossSeries(a.mode) and p[2] == a.id and oldBet and totalStake and oldBet.stake >= totalStake then
            if SamePlayer(PlayerName(), a.host) then Send("PAYMENT_STATUS", a.id, sender, "PAID",oldBet.stake) end
            return
        end
        if a and IsBossSeries(a.mode) and p[2] == a.id and not a.result and totalStake and additionalStake and additionalStake > 0 and totalStake >= a.minimum and (not oldBet or totalStake >= oldBet.stake) and (a.mode=="BOSS_DAMAGE_SERIES" or count == #a.bosses) then
            if a.raidNight and additionalStake~=totalStake-(oldBet and oldBet.stake or 0) then return end
            if SamePlayer(PlayerName(), a.host) and GambleBankSecurity then
                local allowed, reason = GambleBankSecurity:CanAcceptDeposits()
                if not allowed then Print("Deposit rejected: " .. tostring(reason)); Send("PAYMENT_STATUS", a.id, sender, "CANCELLED"); return end
            end
            local received=a.confirmedDeposits and a.confirmedDeposits[CanonicalPlayerName(sender)]
            SetPaymentStatus(a, sender, received and received.total>=totalStake and "PAID" or "PENDING")
            if SamePlayer(PlayerName(), a.host) then
                Send("PAYMENT_STATUS",a.id,sender,received and received.total>=totalStake and "PAID" or "PENDING",received and received.total or totalStake)
                local existing = state.escrowRequests[sender]
                if not existing and received and received.total>=totalStake then existing=received.request;state.escrowRequests[sender]=existing end
                if not existing or existing.id ~= a.id or existing.totalStake ~= floor(totalStake) then
                    state.escrowRequests[sender] = { bettor = sender, stake = floor(additionalStake), totalStake = floor(totalStake), id = a.id, picks = {}, expected = #a.bosses }
                    if a.mode=="BOSS_DAMAGE_SERIES" or a.raidNight then
                        local _,prior=FindBetKey(a,sender)
                        for i=1,#a.bosses do state.escrowRequests[sender].picks[i]=prior and prior.picks and prior.picks[i] or {guid=a.raidNight and a.raidGame~="DAMAGE" and "RAID_PENDING" or "RANK_PENDING",name="No prediction"} end
                    end
                end
                if a.mode=="BOSS_DAMAGE_SERIES" and count~=#a.bosses then self:SendRankBossList(a) end
                self:BindEscrowTrade(sender, state.escrowRequests[sender])
            end
            SaveSession()
            self:Refresh()
        end
    elseif command == "SERIES_JOIN_PICK" then
        local request = state.escrowRequests[sender]; local index = tonumber(p[3])
        if request and p[2] == request.id and index and index >= 1 and index <= request.expected and p[4] and p[4] ~= "" and p[5] and p[5] ~= "" then
            request.picks[index] = { guid = p[4], name = p[5] }
            if request.receivedStake then
                local complete = true
                for i = 1, request.expected do if not request.picks[i] then complete = false; break end end
                if complete then
                    local previousContext = state.tradeContext
                    state.tradeContext = { direction = "incoming", sender = sender, request = request, offered = request.receivedStake, moneyReadable = true, confirmed = true }
                    self:CompleteEscrowTrade()
                    state.tradeContext = previousContext
                end
            end
        end
    elseif command == "SERIES_EDIT_BEGIN" then
        local a, totalStake, additionalStake, count = FindWager(p[2]), tonumber(p[3]), tonumber(p[4]), tonumber(p[5]); local _,oldBet = FindBetKey(a,sender)
        if a and oldBet and IsBossSeries(a.mode) and p[2] == a.id and SamePlayer(PlayerName(), a.host) and not a.result and additionalStake == 0 and totalStake == oldBet.stake and count == #a.bosses then
            state.seriesIncoming["EDIT:" .. sender] = { bettor = sender, stake = totalStake, picks = {}, expected = count, id = a.id, edit = true }
        end
    elseif command == "SERIES_EDIT_PICK" then
        local index = tonumber(p[3]); local incoming = state.seriesIncoming["EDIT:" .. sender]
        local wager=incoming and FindWager(incoming.id)
        if incoming and wager and p[2] == incoming.id and index and ValidPrediction(wager,p[4]) then
            incoming.picks[index] = { guid = p[4], name = p[5] }
            local complete = true; for i = 1, incoming.expected do if not incoming.picks[i] then complete = false; break end end
            if complete then
                local previousActive=state.active;state.active=wager
                if AddSeriesBet(sender, incoming.picks, incoming.stake) then
                    Send("SERIES_BET_BEGIN", incoming.id, sender, incoming.stake, incoming.expected)
                    for i, pick in ipairs(incoming.picks) do Send("SERIES_BET_PICK", incoming.id, sender, i, pick.guid, pick.name) end
                end
                state.active=previousActive
                state.seriesIncoming["EDIT:" .. sender] = nil; self:Refresh()
            end
        end
    elseif command == "SERIES_BET_BEGIN" then
        local a, bettor, stake, count = state.active, p[3], tonumber(p[4]), tonumber(p[5])
        if a and IsBossSeries(a.mode) and p[2] == a.id and SamePlayer(sender, a.host) and count == #a.bosses then
            state.seriesIncoming[bettor] = { bettor = bettor, stake = stake, picks = {}, expected = count, id = a.id }
        end
    elseif command == "SERIES_BET_PICK" then
        local bettor, index = p[3], tonumber(p[4]); local incoming = state.seriesIncoming[bettor]
        if incoming and p[2] == incoming.id and SamePlayer(sender, state.active.host) and index and ValidPrediction(state.active,p[5]) then
            incoming.picks[index] = { guid = p[5], name = p[6] }
            local complete = true; for i = 1, incoming.expected do if not incoming.picks[i] then complete = false; break end end
            if complete then
                AddSeriesBet(incoming.bettor, incoming.picks, incoming.stake)
                SetPaymentStatus(state.active, incoming.bettor, "PAID")
                if SamePlayer(incoming.bettor, PlayerName()) then
                    SetMoneyBoxes(incoming.stake)
                    if state.pendingJoin then state.pendingJoin = nil end
                end
                state.seriesIncoming[bettor] = nil; self:Refresh()
            end
        end
    elseif command == "SERIES_BOSS" then
        local a, index = state.active, tonumber(p[3])
        if a and IsBossSeries(a.mode) and p[2] == a.id and SamePlayer(sender, a.host) and index and a.bosses[index] and not a.seriesResults[index] then
            a.seriesResults[index] = p[4] ~= "" and { guid = p[4], name = p[5] } or { nobody = true, name = "Nobody" }
            a.completedBosses = (a.completedBosses or 0) + 1; self:Refresh()
        end
    elseif command == "SERIES_RESULT" then
        local a = state.active
        if a and IsBossSeries(a.mode) and p[2] == a.id and SamePlayer(sender, a.host) and not a.result then FinalizeSeries() end
    elseif command == "SERIES_PAYOUT" then
        local a = state.active
        if a and a.result and a.result.series and p[2] == a.id and SamePlayer(sender, a.host) then
            a.seriesPayouts[p[3]] = tonumber(p[4]) or 0; a.seriesScores[p[3]] = tonumber(p[5]) or 0; self:Refresh()
        end
    elseif command == "PAYOUT_DONE" then
        local wager = FindWager(p[2]) or state.active
        local amount = tonumber(p[4]) or 0
        if wager and SamePlayer(sender, wager.host) and amount > 0 then
            if IsEncounterBetMode(wager.mode) then wager.encounterPaidOut = wager.encounterPaidOut or {}; wager.encounterPaidOut[p[3]] = amount end
            if SamePlayer(wager.host, PlayerName()) or OwnBet(wager) then self:ShowWinnerAnnouncement(p[3], amount, wager.id) end
            self:Refresh()
        end
    elseif command == "CONFIRM" then
        local a = state.active
        if a and p[2] == a.id and SamePlayer(sender, a.host) then
            local bettor, targetGUID, targetName, stake = p[3], p[4], p[5], p[6]
            if AddBet(bettor, targetGUID, targetName, stake) then
                SetPaymentStatus(a, bettor, "PAID")
                if SamePlayer(bettor, PlayerName()) then
                    SetMoneyBoxes(stake)
                    if state.pendingJoin then state.pendingJoin = nil end
                end
                Print(bettor .. " joined with " .. Money(stake) .. "."); self:Refresh()
            end
        end
    elseif command == "PAYMENT_STATUS" then
        local a = FindWager(p[2])
        if a and p[2] == a.id and SamePlayer(sender, a.host) and p[3] then
            if p[4] == "CANCELLED" then ClearPaymentStatus(a, p[3]) else SetPaymentStatus(a, p[3], p[4]) end
            if (a.mode=="BOSS_DAMAGE_SERIES" or a.raidNight) and p[4]=="PAID" then
                local stake=tonumber(p[5])
                local key,existing=FindBetKey(a,p[3])
                local pending=state.pendingJoin
                if not stake and SamePlayer(p[3],PlayerName()) and pending and pending.id==a.id then stake=pending.totalStake end
                if stake and stake>=a.minimum and not existing then
                    local picks={}
                    for i=1,#a.bosses do picks[i]={guid=a.raidNight and a.raidGame~="DAMAGE" and "RAID_PENDING" or "RANK_PENDING",name="No prediction"} end
                    a.bets[key or PreferredPlayerName(p[3])]={bettor=PreferredPlayerName(p[3]),stake=stake,picks=picks}
                end
                if SamePlayer(p[3],PlayerName()) and OwnBet(a) then
                    if pending and pending.id==a.id then state.pendingJoin=nil end
                    if state.active==a then SetMoneyBoxes(OwnBet(a).stake) end
                end
            end
            SaveSession()
            self:Refresh()
        end
    elseif command == "LOCK" then
        local a = state.active
        if a and p[2] == a.id and SamePlayer(sender, a.host) then
            a.locked = true; a.encounterName = p[3] ~= "" and p[3] or a.encounterName; a.encounterID = tonumber(p[4]) or a.encounterID
            FreezeBossEligibleUnits(); SnapshotDeadState()
            if a.mode == "LAST_MAN_STANDING" then
                a.lmsState, a.lmsFirstDeaths, a.lmsDeathOrder, a.lmsEligible, a.lmsStartedAt = "ENCOUNTER_ACTIVE", {}, {}, {}, GetTime and GetTime() or time()
                for _, member in ipairs(a.units or {}) do a.lmsEligible[member.guid] = true end
            elseif IsEncounterBetMode(a.mode) and GambleEncounterTracker then
                GambleEncounterTracker:Start(a, a.encounterID, a.encounterName)
            end
            self:Refresh()
        end
    elseif command == "LMS_DEATH" then
        local a, guid = state.active, p[3]
        if a and a.mode == "LAST_MAN_STANDING" and p[2] == a.id and SamePlayer(sender, a.host) and guid and not (a.lmsFirstDeaths and a.lmsFirstDeaths[guid]) then
            a.lmsFirstDeaths = a.lmsFirstDeaths or {}; a.lmsDeathOrder = a.lmsDeathOrder or {}
            local death = { guid = guid, name = p[4], stamp = tonumber(p[5]) or 0, order = tonumber(p[6]) or (#a.lmsDeathOrder + 1) }
            a.lmsFirstDeaths[guid] = death; a.lmsDeathOrder[#a.lmsDeathOrder + 1] = death; self:Refresh()
        end
    elseif command == "LMS_RESULT" then
        local a = state.active
        if a and a.mode == "LAST_MAN_STANDING" and p[2] == a.id and SamePlayer(sender, a.host) and not a.result then
            local winners = {}; for guid in tostring(p[3] or ""):gmatch("[^,]+") do winners[#winners + 1] = guid end
            FinalizeLMS(winners, false, true)
        end
    elseif command == "LMS_AMBIGUOUS" then
        local a = state.active
        if a and a.mode == "LAST_MAN_STANDING" and p[2] == a.id and SamePlayer(sender, a.host) and not a.result then FinalizeLMS(nil, true, true) end
    elseif command == "DMG_CONFIG" then
        local a=state.active;local seconds=tonumber(p[3])
        if a and a.mode=="DAMAGE_RACE" and a.id==p[2] and SamePlayer(sender,a.host) and not a.locked and not a.result and seconds and seconds>=60 and seconds<=1800 and seconds%60==0 then
            a.damageDuration=seconds;a.context="Duration: "..(seconds/60).." minutes";SaveSession();self:Refresh()
        end
    elseif command == "DMG_START" then
        local a = state.active
        if a and a.mode == "DAMAGE_RACE" and p[2] == a.id and SamePlayer(sender, a.host) and not a.result then
            local seconds = tonumber(p[3])
            if not seconds or seconds < 10 or seconds > 1800 then return end
            a.locked = true; a.awaitingStart = false; a.damageDuration = seconds
            a.damageEndsAt = tonumber(p[4]) or ((GetServerTime and GetServerTime() or time()) + seconds)
            self:Refresh()
        end
    elseif command == "DMG_WIN" then
        local a = state.active
        if a and a.mode == "DAMAGE_RACE" and p[2] == a.id and SamePlayer(sender, a.host) and a.snapshot[p[3]] and not a.result then a.damageCandidates = a.damageCandidates or {}; a.damageCandidates[p[3]] = true end
    elseif command == "DMG_RESULT" then
        local a = state.active
        if a and a.mode == "DAMAGE_RACE" and p[2] == a.id and SamePlayer(sender, a.host) and not a.result then
            local winners = {}; for guid in pairs(a.damageCandidates or {}) do winners[#winners + 1] = guid end; table.sort(winners)
            if p[6] then
                winners={}
                for guid in p[6]:gmatch("[^,]+") do if a.snapshot[guid] then winners[#winners+1]=guid end end
            end
            self:FinishDamageRace(a, winners, tonumber(p[3]) or 0, p[4] == "1", true, p[5] ~= "" and p[5] or nil)
        end
    elseif command == "EBET_RESULT" then
        local a = state.active
        if a and IsEncounterBetMode(a.mode) and p[2] == a.id and SamePlayer(sender, a.host) and (not a.result or a.result.ambiguous) then
            if a.result and a.result.ambiguous then a.result = nil end
            FinalizeEncounterBet(a, p[3] ~= "" and p[3] or nil, p[4], p[5], p[6], p[7], true, tonumber(p[8]) == 1, tonumber(p[9]) == 1)
        end
    elseif command == "EBET_DEATH" then
        local a, order = state.active, tonumber(p[6])
        if a and IsEncounterBetMode(a.mode) and p[2] == a.id and SamePlayer(sender, a.host) and a.encounterTracker and order and order > (a.encounterTracker.totalDeaths or 0) then
            local death = { guid = p[3], name = p[4], elapsed = tonumber(p[5]) or 0, order = order, stamp = (a.encounterTracker.startedAt or 0) + (tonumber(p[5]) or 0) }
            a.encounterTracker.deaths[#a.encounterTracker.deaths + 1] = death
            a.encounterTracker.totalDeaths = order
            a.encounterTracker.firstDeath = a.encounterTracker.firstDeath or death
            self:Refresh()
        end
    elseif command == "RESULT" then
        local a = state.active
        if a and p[2] == a.id and sender == a.host then Resolve(p[3], p[4], true) end
    elseif command == "VOID" then
        local a = state.active
        if a and p[2] == a.id and SamePlayer(sender, a.host) then VoidBoss(p[3], true) end
    elseif command == "ITEM_RESULT" then
        local a, itemID = state.active, tonumber(p[3])
        if a and a.mode == "ITEM_DROP" and p[2] == a.id and SamePlayer(sender, a.host) and not a.result then
            FinalizeItemDrop(itemID and itemID > 0 and itemID or nil, true)
            a.bankCut = tonumber(p[4]) or a.bankCut; a.itemRollover = tonumber(p[5]) or a.itemRollover
            GambleDB.itemJackpots[ItemJackpotKey(a)] = tonumber(p[5]) or GambleDB.itemJackpots[ItemJackpotKey(a)] or 0
        end
    elseif command == "CANCEL_REQUEST" then
        local a = FindWager(p[2])
        if a and SamePlayer(sender, a.host) and (not a.locked or IsBossSeries(a.mode)) and not a.result then
            local participates = false
            for _, bet in pairs(a.bets or {}) do if SamePlayer(bet.bettor, PlayerName()) and not SamePlayer(bet.bettor, a.host) then participates = true; break end end
            if participates then StaticPopup_Show("GAMBLE_CANCEL_REQUEST", DisplayName(sender), nil, a.id) end
        end
    elseif command == "CANCEL_VOTE" then
        local a = FindWager(p[2])
        if a and p[2] == a.id and a.cancelVote and SamePlayer(PlayerName(), a.host) then
            local voterKey
            for name in pairs(a.cancelVote.voters) do if SamePlayer(name, sender) then voterKey = name; break end end
            if voterKey and a.cancelVote.voters[voterKey] == false then
                if p[3] ~= "YES" then
                    a.cancelVote = nil; Send("CANCEL_ABORT", a.id)
                    Print(DisplayName(sender) .. " declined cancellation. The bet remains open."); self:Refresh()
                else
                    a.cancelVote.voters[voterKey] = true; a.cancelVote.accepted = a.cancelVote.accepted + 1
                    if a.cancelVote.accepted >= a.cancelVote.required then state.active = a; FinalizeCancel(false) else self:Refresh() end
                end
            end
        end
    elseif command == "CANCEL_ABORT" then
        local a = FindWager(p[2])
        if a and p[2] == a.id and SamePlayer(sender, a.host) then StaticPopup_Hide("GAMBLE_CANCEL_REQUEST"); Print("Cancellation was not unanimous. The bet remains open.") end
    elseif command == "CANCEL_FINAL" then
        local a = FindWager(p[2])
        if a and not a.result and p[2] == a.id and SamePlayer(sender, a.host) then StaticPopup_Hide("GAMBLE_CANCEL_REQUEST"); state.active = a; FinalizeCancel(true) end
    end
end

function Gamble:OnEvent(event, ...)
    if not state.dispatchingWagers then
        if event=="ENCOUNTER_START" then
            state.bossEncounterActive=true;state.bossEncounterID=select(1,...)
            for _,wager in ipairs(state.wagers) do self:DiscardBossPreview(wager) end
        elseif event=="ENCOUNTER_END" or event=="PLAYER_ENTERING_WORLD" or event=="PLAYER_REGEN_ENABLED" then state.bossEncounterActive=nil;state.bossEncounterID=nil
        elseif event=="BOSS_KILL" then
            local id=select(1,...)
            if CanRead(id) and CanRead(state.bossEncounterID) and id==state.bossEncounterID then state.bossEncounterActive=nil;state.bossEncounterID=nil end
        end
    end
    if event=="PLAYER_REGEN_ENABLED" and not state.dispatchingWagers then
        if self.pendingWindowClose then self:CloseAuxiliaryWindows() end
        local selected=state.active
        state.dispatchingWagers=true
        for _,wager in ipairs(state.wagers) do
            if wager.mode=="NEXT_PULL" and not wager.setupPending and wager.locked and not wager.result and SamePlayer(wager.host,PlayerName()) then
                state.active=wager
                VoidBoss("Pull ended; nobody died",false)
            end
        end
        state.active=selected;state.dispatchingWagers=nil
        for _,wager in ipairs(state.wagers) do if wager.awaitingStart and not wager.result then self:TryAutomaticBossStart(wager) end end
        self:ProcessAutomaticBossStarts()
        if self.frame and self.frame:IsShown() then self:Refresh() end
        return
    end
    if event=="PLAYER_TARGET_CHANGED" or event=="INSTANCE_ENCOUNTER_ENGAGE_UNIT" then
        local mode=state.active and state.active.mode or state.selectedType
        if mode=="NEXT_BOSS" and self.frame and self.frame:IsShown() then self:Refresh() end
        return
    end
    if event=="UNIT_HEALTH" or event=="UNIT_MAXHEALTH" then
        local needsHealth=false
        for _,wager in ipairs(state.wagers) do
            if not wager.result and wager.locked and IsEncounterBetMode(wager.mode) then needsHealth=true; break end
        end
        if not needsHealth then return end
    end
    local multiEvent = event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_REGEN_ENABLED" or event == "ENCOUNTER_START" or event == "ENCOUNTER_END" or event == "UNIT_DIED" or event == "UNIT_HEALTH" or event == "UNIT_MAXHEALTH" or event == "CHAT_MSG_LOOT" or event == "LOOT_OPENED"
    if multiEvent and not state.dispatchingWagers and #state.wagers > 0 then
        local selected = state.active
        state.dispatchingWagers = true
        for _, wager in ipairs(state.wagers) do
            state.active = wager
            self:OnEvent(event, ...)
        end
        state.dispatchingWagers = nil
        state.active = selected
        self:Refresh()
        return
    end
    if state.active and state.active.raidGame=="LOOT" and self:HandleRaidLootEvent(state.active,event,...) then return end
    if event == "PLAYER_LOGIN" then
        GambleDB = GambleDB or { version = VERSION }
        GambleDB.settings = GambleDB.settings or {}
        if GambleDB.settings.autoWagerPopup == nil then GambleDB.settings.autoWagerPopup = true end
        RestoreSession()
        if not state.active and (state.selectedType == "NEXT_BOSS" or IsBossSeries(state.selectedType) or state.selectedType == "ITEM_DROP" or IsEncounterBetMode(state.selectedType)) then
            LoadCurrentInstanceBosses()
        end
        local register = C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix or RegisterAddonMessagePrefix
        local ok, result = register and pcall(register, PREFIX)
        state.prefixRegistered = ok and result ~= false
        if ok then state.prefixRegisterError = nil else state.prefixRegisterError = tostring(result or "Registration API unavailable") end
        BuildRoster(); self:CreateUI(); self:CreateMinimapButton(); RecoverCompletedWagers(); self:Refresh(); state.restoringSession = nil
        Print("Gypsy Gamble "..ADDON_VERSION.." loaded.")
        C_Timer.After(2, BroadcastVersion)
    elseif event == "PLAYER_LOGOUT" then
        SaveSession()
    elseif event == "PLAYER_ENTERING_WORLD" then
        RefreshInstanceDefeatScope()
        RecoverCompletedWagers()
        if not (InCombatLockdown and InCombatLockdown()) then
            local selected = state.active
            for _, wager in ipairs(state.wagers) do
                if wager.mode == "NEXT_PULL" and wager.locked and not wager.result and SamePlayer(wager.host, PlayerName()) then
                    state.active = wager
                    VoidBoss("Pull ended after a zone change; nobody died", false)
                end
            end
            state.active = selected
        end
        if not state.active and (state.selectedType == "NEXT_BOSS" or IsBossSeries(state.selectedType) or state.selectedType == "ITEM_DROP" or IsEncounterBetMode(state.selectedType)) then LoadCurrentInstanceBosses() end
        self:Refresh()
    elseif event=="ZONE_CHANGED_NEW_AREA" then
        if not state.active and not state.preselectedInstance then
            LoadCurrentInstanceBosses(); wipe(state.seriesPicks); state.seriesStep=1
        end
        self:Refresh()
    elseif event == "GROUP_ROSTER_UPDATE" then
        BuildRoster(); self:Refresh()
        if not state.lastVersionBroadcast or time() - state.lastVersionBroadcast >= 3 then BroadcastVersion() end
    elseif event == "PLAYER_REGEN_ENABLED" then
        if self.pendingWindowClose then self:CloseAuxiliaryWindows() end
        local a = state.active
        if a and not a.setupPending and a.mode == "NEXT_PULL" and a.locked and not a.result and SamePlayer(a.host, PlayerName()) then
            VoidBoss("Pull ended; nobody died", false)
        else
            self:Refresh()
        end
    elseif event == "PLAYER_REGEN_DISABLED" then
        local a = state.active
        if a and not a.awaitingStart and not a.setupPending and a.mode == "NEXT_PULL" and not a.locked and not a.result then
            local pending = PendingPaymentNames(a)
            if #pending > 0 then Print("Bet not started: Missing " .. #pending .. " payment(s)."); self:Refresh(); return end
            if a.cancelVote and SamePlayer(a.host, PlayerName()) then a.cancelVote = nil; Send("CANCEL_ABORT", a.id) end
            a.locked = true
            SnapshotDeadState()
            if a.host == PlayerName() then Send("LOCK", a.id) end
            Print("Pull detected. Betting is closed."); self:Refresh()
        end
    elseif event == "ENCOUNTER_START" then
        local encounterID, encounterName = ...; local a = state.active
        if a and (a.setupPending or a.awaitingStart) then return end
        if a and not a.locked and not a.result and not AllPaymentsReceived(a) then
            Print("Bet not started: At least one payment is pending."); self:Refresh(); return
        end
        if a and a.mode == "BOSS_SERIES" and not a.result then
            local index = SeriesBossIndex(a, encounterID, encounterName)
            if index and not a.seriesResults[index] then
                if not a.locked then
                    a.locked = true
                    if SamePlayer(a.host, PlayerName()) then Send("LOCK", a.id, encounterName, encounterID) end
                end
                FreezeBossEligibleUnits()
                a.currentSeriesBoss = index; a.encounterID = encounterID; a.encounterName = encounterName; a.seenDead = {}
                SnapshotDeadState(); Print("Series boss detected: " .. encounterName .. "."); self:Refresh()
            end
        elseif a and (a.mode == "NEXT_BOSS" or a.mode == "LAST_MAN_STANDING" or a.mode == "ITEM_DROP" or IsEncounterBetMode(a.mode)) and not a.locked and not a.result then
            local wanted = (a.bossEncounterID and encounterID == a.bossEncounterID) or (not a.bossEncounterID and BossNameMatches(a.bossName, encounterName))
            if wanted then
                if a.cancelVote and SamePlayer(a.host, PlayerName()) then a.cancelVote = nil; Send("CANCEL_ABORT", a.id) end
                a.locked = true; a.encounterID = encounterID; a.encounterName = encounterName
                if a.mode == "ITEM_DROP" then a.droppedItems = {}; a.droppedNames = {} end
                FreezeBossEligibleUnits()
                SnapshotDeadState()
                if a.mode == "LAST_MAN_STANDING" then
                    a.lmsState, a.lmsFirstDeaths, a.lmsDeathOrder, a.lmsEligible, a.lmsStartedAt = "ENCOUNTER_ACTIVE", {}, {}, {}, GetTime and GetTime() or time()
                    for _, member in ipairs(a.units or {}) do a.lmsEligible[member.guid] = true end
                    DebugLMS("ENCOUNTER_START / BET_LOCKED")
                elseif IsEncounterBetMode(a.mode) and GambleEncounterTracker then
                    GambleEncounterTracker:Start(a, encounterID, encounterName)
                    GambleEncounterTracker:SampleBossHealth(a)
                    DebugEncounter("BET: LOCKED type=" .. a.mode)
                    DebugEncounter("ENCOUNTER: START id=" .. tostring(encounterID))
                end
                if SamePlayer(a.host, PlayerName()) then Send("LOCK", a.id, encounterName, encounterID) end
                Print("Boss encounter against " .. encounterName .. " detected. Betting closed."); self:Refresh()
            end
        end
    elseif event == "BOSS_KILL" then
        local encounterID, encounterName = ...
        if CanRead(encounterID) and CanRead(encounterName) then MarkCurrentBossDefeated(encounterID, encounterName); SaveSession(); self:Refresh() end
    elseif event == "ENCOUNTER_END" then
        local encounterID, encounterName, difficultyID, groupSize, success = ...; local a = state.active
        if CanRead(success) and success == 1 and CanRead(encounterID) and CanRead(encounterName) then MarkCurrentBossDefeated(encounterID, encounterName); SaveSession() end
        if a and not a.setupPending and IsEncounterBetMode(a.mode) and SamePlayer(a.host, PlayerName()) and a.locked and not a.result and a.encounterID == encounterID then
            local tracker = a.encounterTracker
            if GambleEncounterTracker then GambleEncounterTracker:SampleBossHealth(a); GambleEncounterTracker:Stop(a, success) end
            DebugEncounter("ENCOUNTER: END result=" .. (success == 1 and "BOSS_KILL" or "WIPE"))
            if a.mode == "BOSS_HP_WIPE" then
                if success == 1 then
                    FinalizeEncounterBet(a, nil, "BOSS KILLED", nil, nil, nil, false, false, true)
                else
                    local hp = GambleEncounterTracker and GambleEncounterTracker:FreshBossHealth(a)
                    local option = hp and GambleEncounterTracker:OptionForValue(a.mode, hp)
                    if option then
                        DebugEncounter(string.format("BOSS_HP: %.2f", hp))
                        FinalizeEncounterBet(a, option.key, "WIPE", hp, nil, nil, false, false, false)
                    else FinalizeEncounterBet(a, nil, "AMBIGUOUS", hp, nil, nil, false, true, false) end
                end
            elseif a.mode == "PULL_TIMER_DEATH" then
                local death = tracker and tracker.firstDeath
                if death then
                    local option = GambleEncounterTracker:OptionForValue(a.mode, death.elapsed)
                    FinalizeEncounterBet(a, option and option.key, "FIRST DEATH", death.elapsed, death.name, death.elapsed, false, not option, false)
                elseif success == 1 then
                    FinalizeEncounterBet(a, "NO_DEATH", "NO DEATH", 0, nil, nil, false, false, false)
                else FinalizeEncounterBet(a, nil, "AMBIGUOUS", nil, nil, nil, false, true, false) end
            elseif a.mode == "TOTAL_DEATHS" then
                local total = tracker and tracker.totalDeaths or 0
                local option = GambleEncounterTracker and GambleEncounterTracker:OptionForValue(a.mode, total)
                DebugEncounter("TOTAL_DEATHS: " .. tostring(total))
                FinalizeEncounterBet(a, option and option.key, success == 1 and "BOSS KILL" or "WIPE", total, nil, nil, false, not option, false)
            end
        elseif a and not a.setupPending and a.mode == "LAST_MAN_STANDING" and SamePlayer(a.host, PlayerName()) and a.locked and not a.result and a.encounterID == encounterID then
            a.lmsState = "WAITING_FOR_RESULT"
            if success == 1 then
                a.result = { void = true, lms = true, name = "BET VOID – BOSS KILLED" }
                BuildPayments(nil, true); Send("VOID", a.id, a.result.name); Print(a.result.name .. ". All stakes will be refunded."); self:Refresh()
            else ResolveLMSWipe(false) end
        elseif a and not a.awaitingStart and not a.setupPending and a.mode == "BOSS_SERIES" and SamePlayer(a.host, PlayerName()) then
            local index = SeriesBossIndex(a, encounterID, encounterName)
            if success == 1 and index then
                if not a.seriesResults[index] then
                    a.seriesResults[index] = { nobody = true, name = "Nobody" }; a.completedBosses = (a.completedBosses or 0) + 1
                    Send("SERIES_BOSS", a.id, index, "", "Nobody")
                end
                a.currentSeriesBoss = nil
                local lastRequired = #a.bosses
                while lastRequired > 0 and GambleData.IsRareBoss(a.bosses[lastRequired]) do lastRequired = lastRequired - 1 end
                if index == lastRequired or IsConfiguredEndBoss(a, encounterID, encounterName) then
                    for missingIndex = 1, #a.bosses do
                        if not a.seriesResults[missingIndex] then
                            a.seriesResults[missingIndex] = { nobody = true, name = "Not scored" }
                            a.completedBosses = (a.completedBosses or 0) + 1
                            Send("SERIES_BOSS", a.id, missingIndex, "", "Not scored")
                        end
                    end
                end
                if SeriesComplete(a) then FinalizeSeries() else self:Refresh() end
            elseif a.currentSeriesBoss and a.encounterID == encounterID then
                a.currentSeriesBoss = nil; self:Refresh()
            end
        elseif a and a.mode == "ITEM_DROP" and not a.result and SamePlayer(a.host, PlayerName()) and success == 1
            and ((a.encounterID and a.encounterID == encounterID)
                or (a.bossEncounterID and a.bossEncounterID == encounterID)
                or BossNameMatches(a.bossName, encounterName)) then
            a.locked = true
            a.encounterID = encounterID
            a.encounterName = encounterName
            a.encounterEnded = true
            C_Timer.After(10, function()
                if FindWager(a.id) == a and not a.result then
                    local winner
                    for _, bet in pairs(a.bets or {}) do if a.droppedItems and a.droppedItems[bet.targetItemID] then winner = bet.targetItemID; break end end
                    local selected = state.active
                    state.active = a
                    FinalizeItemDrop(winner, false)
                    state.active = selected
                    Gamble:Refresh()
                end
            end)
        elseif a and a.mode == "NEXT_BOSS" and a.locked and not a.result and a.encounterID == encounterID and SamePlayer(a.host, PlayerName()) then
            VoidBoss(encounterName .. " ended; nobody died", false)
        end
    elseif event == "CHAT_MSG_LOOT" then
        local message = ...; local a = state.active
        if a and a.mode == "ITEM_DROP" and a.locked and not a.result and type(message) == "string" then
            for itemID in message:gmatch("|Hitem:(%d+)") do
                itemID = tonumber(itemID)
                local cachedName, cachedLink = SafeGetItemInfo(itemID)
                a.droppedItems[itemID] = true; a.droppedNames[itemID] = cachedLink or cachedName or ("Item " .. itemID)
            end
        end
    elseif event == "LOOT_OPENED" then
        local a = state.active
        if a and a.mode == "ITEM_DROP" and a.locked and not a.result and GetNumLootItems and GetLootSlotLink then
            for slot = 1, GetNumLootItems() do
                local link = GetLootSlotLink(slot); local itemID = link and tonumber(link:match("item:(%d+)"))
                if itemID then a.droppedItems[itemID] = true; a.droppedNames[itemID] = link end
            end
        end
    elseif event == "UNIT_DIED" then
        local a = state.active
        if a and not a.setupPending and SamePlayer(a.host, PlayerName()) then
            if IsEncounterBetMode(a.mode) and a.locked and not a.result and GambleEncounterTracker then
                local deaths = GambleEncounterTracker:FindNewDeaths(a, ...)
                for _, member in ipairs(deaths) do
                    local death = GambleEncounterTracker:RecordDeath(a, member.guid, member.name, member.unit)
                    if death then
                        Send("EBET_DEATH", a.id, death.guid, death.name, death.elapsed, death.order)
                        DebugEncounter(string.format("DEATH: %s t=%.2f", DisplayName(death.name), death.elapsed))
                        DebugEncounter("TOTAL_DEATHS: " .. tostring(a.encounterTracker.totalDeaths or 0))
                        if a.mode == "PULL_TIMER_DEATH" then
                            local option = GambleEncounterTracker:OptionForValue(a.mode, death.elapsed)
                            FinalizeEncounterBet(a, option and option.key, "FIRST DEATH", death.elapsed, death.name, death.elapsed, false, not option, false)
                            break
                        end
                    end
                end
                self:Refresh()
            elseif a.mode == "LAST_MAN_STANDING" then
                RecordLMSDeath(...)
            elseif a.mode == "BOSS_SERIES" and a.currentSeriesBoss and not a.seriesResults[a.currentSeriesBoss] then
                local guid, name = FindGroupDeath(...)
                if guid then
                    local index = a.currentSeriesBoss; a.seriesResults[index] = { guid = guid, name = name }; a.completedBosses = (a.completedBosses or 0) + 1
                    Send("SERIES_BOSS", a.id, index, guid, name); Print(DisplayName(name) .. " was, on " .. a.bosses[index].name .. " the first player to die."); self:Refresh()
                end
            elseif a.mode == "NEXT_PULL" or a.mode == "NEXT_BOSS" then ResolveGroupDeath(...) end
        end
    elseif event == "UNIT_HEALTH" or event == "UNIT_MAXHEALTH" then
        local unit = ...; local a = state.active
        if a and IsEncounterBetMode(a.mode) and a.locked and not a.result and GambleEncounterTracker then
            GambleEncounterTracker:RefreshAliveUnits(a)
            if a.mode == "BOSS_HP_WIPE" then GambleEncounterTracker:SampleBossHealth(a, unit) end
            local now = GetTime and GetTime() or time()
            if not state.lastEncounterUIRefresh or now - state.lastEncounterUIRefresh >= .25 then
                state.lastEncounterUIRefresh = now; self:Refresh()
            end
        end
    elseif event == "CHAT_MSG_ADDON" then
        self:OnAddonMessage(...)
    elseif event == "TRADE_SHOW" then
        state.tradeContext = nil
        local recipient = TradePartnerName()
        local escrowSender, escrowRequest = FindEscrowRequest(recipient)
        local escrowWager = escrowRequest and FindWager(escrowRequest.id)
        if escrowWager and SamePlayer(PlayerName(), escrowWager.host) then
            state.tradeContext = { direction = "incoming", sender = escrowSender, request = escrowRequest, offered = 0 }
            Print("Escrow stake from " .. escrowRequest.bettor .. " expected: " .. Money(escrowRequest.stake))
        elseif state.pendingJoin and SamePlayer(recipient, state.pendingJoin.host) then
            state.tradeContext = { direction = "outgoingJoin", request = state.pendingJoin }
            if self.escrowFrame then self.escrowFrame:Hide() end
            Print("Please enter " .. Money(state.pendingJoin.stake) .. " as your stake. Forever blocks automatic gold entry by addons.")
        else
            local payment = self:GetGroupedPayment(recipient)
            if payment then
            if recipient and not SamePlayer(recipient, payment.name) then
                Print("Safety stop: This trade is not with " .. payment.name .. ". No gold was entered.")
                state.pendingTrade = nil
                return
            end
            state.tradeContext = { direction = "payout", payment = payment }
            Print("Please enter " .. Money(payment.amount) .. " for " .. payment.name .. ". Forever blocks automatic gold entry by addons.")
            end
        end
        if not state.tradeContext then
            if recipient and CanRead(recipient) then
                state.tradeContext = { direction = "unassigned", partner = recipient, offered = 0 }
            end
            local openPaymentContext=false
            for _,wager in ipairs(state.wagers or {}) do
                if not wager.result and not wager.locked and wager.awaitingStart~=false
                    and (SamePlayer(wager.host,PlayerName()) or SamePlayer(wager.host,recipient)) then
                    openPaymentContext=true; break
                end
            end
            if openPaymentContext then
                Print("Trade partner: " .. tostring(recipient or "unavailable") .. ". No matching pending bet payment was found. Join the bet before trading.")
            end
        end
    elseif event == "TRADE_MONEY_CHANGED" or event == "TRADE_ACCEPT_UPDATE" then
        if state.tradeContext and state.tradeContext.direction=="payout" then
            local getter=C_TradeInfo and C_TradeInfo.GetPlayerTradeMoney or GetPlayerTradeMoney
            if getter then
                local ok,amount=pcall(getter)
                if ok and CanRead(amount) and type(amount)=="number" then
                    state.tradeContext.offered=floor(amount); state.tradeContext.moneyReadable=true
                else state.tradeContext.moneyReadable=nil end
            end
        end
        if state.tradeContext and (state.tradeContext.direction == "incoming" or state.tradeContext.direction == "unassigned") then
            local amount = ReadTargetTradeMoney()
            if amount then state.tradeContext.offered = amount; state.tradeContext.moneyReadable = true end
        end
        if state.tradeContext and event == "TRADE_ACCEPT_UPDATE" then
            local playerAccepted, targetAccepted = ...
            if CanRead(playerAccepted) and CanRead(targetAccepted) then
                state.tradeContext.bothAccepted = (playerAccepted == 1 or playerAccepted == true) and (targetAccepted == 1 or targetAccepted == true)
                if state.tradeContext.bothAccepted then
                    state.tradeContext.acceptedOffered=state.tradeContext.offered
                    state.tradeContext.acceptedMoneyReadable=state.tradeContext.moneyReadable
                else state.tradeContext.acceptedOffered=nil;state.tradeContext.acceptedMoneyReadable=nil end
            end
        end
    elseif event == "UI_INFO_MESSAGE" or event == "CHAT_MSG_SYSTEM" then
        local arg1, arg2 = ...
        local message
        if event == "UI_INFO_MESSAGE" then message = arg2 else message = arg1 end
        if not CanRead(message) then return end
        if self:HandleInstanceResetMessage(message) then return end
        if message and ERR_TRADE_COMPLETE and message == ERR_TRADE_COMPLETE then
            local completedContext = state.tradeContext
            if completedContext then completedContext.confirmed = true end
            if state.tradeContext and state.tradeContext.direction == "payout" then self:CompletePayoutTrade() else self:CompleteEscrowTrade() end
            if completedContext and completedContext.direction == "outgoingJoin" and completedContext.request and completedContext.request.picks then
                local request = completedContext.request
                Send("SERIES_JOIN_BEGIN", request.id, request.totalStake, request.stake, #request.picks,request.rankListRevision or "",request.rankListSignature or "")
                for i, pick in ipairs(request.picks) do Send("SERIES_JOIN_PICK", request.id, i, pick.guid, pick.name) end
            end
            if completedContext and completedContext.direction == "unassigned" then
                C_Timer.After(30, function() if state.tradeContext == completedContext then state.tradeContext = nil end end)
            else state.tradeContext = nil end
        end
    elseif event == "TRADE_CLOSED" then
        state.pendingTrade = nil
        if state.tradeContext and state.tradeContext.bothAccepted then
            local completedContext = state.tradeContext
            if state.tradeContext.direction == "payout" then self:CompletePayoutTrade() else self:CompleteEscrowTrade() end
            if completedContext.direction == "outgoingJoin" and completedContext.request and completedContext.request.picks then
                local request = completedContext.request
                Send("SERIES_JOIN_BEGIN", request.id, request.totalStake, request.stake, #request.picks,request.rankListRevision or "",request.rankListSignature or "")
                for i, pick in ipairs(request.picks) do Send("SERIES_JOIN_PICK", request.id, i, pick.guid, pick.name) end
            end
            if completedContext.direction == "unassigned" then
                C_Timer.After(30, function() if state.tradeContext == completedContext then state.tradeContext = nil end end)
            else state.tradeContext = nil end
        elseif state.tradeContext then
            local closingContext = state.tradeContext
            C_Timer.After(closingContext.direction == "unassigned" and 30 or 3, function()
                if state.tradeContext == closingContext then
                    if closingContext.direction == "incoming" then Print("Trade closed without a readable completion confirmation. Payment remains unconfirmed; do not pay again.") end
                    state.tradeContext = nil
                end
            end)
        end
    end
end

local eventFrame = CreateFrame("Frame")
for _, event in ipairs({ "PLAYER_LOGIN", "PLAYER_LOGOUT", "PLAYER_ENTERING_WORLD", "GROUP_ROSTER_UPDATE", "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED", "ENCOUNTER_START", "ENCOUNTER_END", "BOSS_KILL", "UNIT_DIED", "UNIT_HEALTH", "UNIT_MAXHEALTH", "CHAT_MSG_LOOT", "LOOT_OPENED", "CHAT_MSG_ADDON", "TRADE_SHOW", "TRADE_MONEY_CHANGED", "TRADE_ACCEPT_UPDATE", "TRADE_CLOSED", "UI_INFO_MESSAGE", "CHAT_MSG_SYSTEM" }) do eventFrame:RegisterEvent(event) end
eventFrame:RegisterEvent("ZONE_CHANGED_NEW_AREA")
eventFrame:RegisterEvent("PLAYER_TARGET_CHANGED")
eventFrame:RegisterEvent("INSTANCE_ENCOUNTER_ENGAGE_UNIT")
eventFrame:SetScript("OnEvent", function(_, event, ...) Gamble:OnEvent(event, ...) end)

SLASH_GAMBLE1 = "/gamble"
SlashCmdList.GAMBLE = function(input)
    local command = strtrim(input or ""):lower()
    if command=="portraits" and GambleBossPortraits then GambleBossPortraits:Report(); return end
    if command == "hide" then Gamble.frame:Hide()
    elseif command == "status" then
        local a = state.active
        if not a then Print("No open bet.")
        elseif a.result then Print("Result: " .. a.result.name .. "; " .. #OrderedBets() .. " stake(s).")
        else Print((a.locked and "Running" or "Open") .. ": " .. #OrderedBets() .. " stake(s), Minimum " .. Money(a.minimum) .. ".") end
    elseif command == "pay" then Gamble:PayNext()
    elseif command == "debugmeter" or command:match("^debugmeter%s+.+") then
        GambleDamageBets:DebugMeter(Gamble,command:match("^debugmeter%s+(.+)$"))
    elseif command:match("^recoverboss%s+.+") then
        local boss,segment=command:match("^recoverboss%s+(.+)%s+(%d+)$")
        GambleDamageBets:RecoverBossResult(Gamble,Gamble:GetDamageRaceSelection(),boss or command:match("^recoverboss%s+(.+)$"),tonumber(segment))
    elseif command=="recalculate" then
        local ok,why=Gamble:CorrectFinishedRankResult(Gamble:GetDamageRaceSelection())
        Print(ok and "Completed result recalculated from verified boss results. Unplayed bosses remain refunded." or why)
    elseif command == "debugboss" then
        GambleDamageBets.debugBoss=not GambleDamageBets.debugBoss
        Print("Boss-Debug "..(GambleDamageBets.debugBoss and "aktiv" or "aus")..". Boss ins Ziel nehmen; /gamble debugboss status zeigt den aktuellen Zustand.")
        if GambleDamageBets.debugBoss then GambleDamageBets:DebugBossTarget(Gamble,"manuell") end
    elseif command == "debugboss status" then
        GambleDamageBets:DebugBossTarget(Gamble,"Status")
    elseif command == "debug" then
        GambleDB.debug = not GambleDB.debug
        Print("Debug mode " .. (GambleDB.debug and "enabled" or "disabled") .. ".")
    elseif command == "paid" then
        if #state.payments > 0 then local done = table.remove(state.payments, 1); Print("Marked as paid: " .. Money(done.amount) .. "  to " .. done.name); Gamble:Refresh() else Print("No pending payment.") end
    elseif command == "cancel" then
        Gamble:RequestCancel()
    elseif command == "delete" then
        Gamble:RequestForceDelete()
    elseif command == "finish" then
        local a = state.active
        if a and a.mode == "BOSS_SERIES" and a.locked and not a.result and SamePlayer(a.host, PlayerName()) then FinalizeSeries() else Print("No boss series available to finalize.") end
    elseif command == "comm" then
        local channel = Channel()
        local peerCount = 0
        for player in pairs(state.knownVersions) do if not SamePlayer(player, PlayerName()) then peerCount = peerCount + 1 end end
        Print("Communication: Version="..ADDON_VERSION..", Channel=" .. tostring(channel or "none") .. ", Prefix=" .. (state.prefixRegistered and "registered" or "NOT registered") .. ", detected clients=" .. peerCount .. ".")
        if state.prefixRegisterError then Print("Prefix error: " .. state.prefixRegisterError) end
        if state.lastCommError then Print("Last send error: " .. state.lastCommError) end
        local a=state.active
        if not a or a.mode~="BOSS_DAMAGE_SERIES" then
            a=nil
            for _,wager in ipairs(state.wagers) do
                if wager.mode=="BOSS_DAMAGE_SERIES" and not wager.result and (not a or WagerStartedAt(wager)>WagerStartedAt(a)) then a=wager end
            end
        end
        if a and a.mode=="BOSS_DAMAGE_SERIES" then
            local incoming=a.rankIncomingBosses;local rows=0
            for _ in pairs(incoming and incoming.rows or {}) do rows=rows+1 end
            Print("Boss sync: host="..tostring(a.host)..", bosses="..#(a.bosses or {})..", revision="..tostring(a.rankListRevision)..", received rows="..rows.."/"..tostring(incoming and incoming.count or 0)..", state="..tostring(a.rankSyncProblem or "waiting/verified")..".")
        end
        local counts=state.bossListReceived or {}
        Print("Boss messages: snapshot="..(counts.RANK_LIST_SNAPSHOT or 0)..", begin="..(counts.RANK_LIST_BEGIN or 0)..", rows="..(counts.RANK_LIST_ROW or 0)..", end="..(counts.RANK_LIST_END or 0)..", requests="..(counts.RANK_LIST_REQUEST or 0)..".")
        if state.lastRankReject then Print("Last rank rejection: "..state.lastRankReject) end
        if channel then Send("PING", ADDON_VERSION); Print("Test message sent. The other client should turn green within a few seconds.")
        else Print("No group detected; unable to send a test message.") end
    elseif command:match("^minimap") then
        local radius, angle = command:match("^minimap%s+(%d+)%s*([%-]?%d*)$")
        radius, angle = tonumber(radius), tonumber(angle)
        if not radius then
            Print("Usage: /gamble minimap 94 or /gamble minimap 94 225")
        else
            GambleDB.minimapRadius = math.max(55, math.min(140, radius))
            if angle then GambleDB.minimapAngle = angle % 360 end
            PositionMinimapButton(Gamble.minimapButton)
            Print("Minimap icon: Radius " .. GambleDB.minimapRadius .. ", Angle " .. floor(GambleDB.minimapAngle or DEFAULT_MINIMAP_ANGLE) .. "°.")
        end
    elseif command == "reset" then
        if state.active and not state.active.result then Print("An active bet cannot be reset.") else if state.active then RemoveWager(state.active) end; state.active = nil; state.selectedType = nil; state.selectedBoss = nil; wipe(state.seriesPicks); state.seriesStep = 1; UIDropDownMenu_SetText(Gamble.typeDropdown, "Select a bet type …"); UIDropDownMenu_SetText(Gamble.bossDropdown, "Boss: auto-detect"); wipe(state.payments); Gamble:Refresh() end
    else Gamble:OpenHome() end
end
