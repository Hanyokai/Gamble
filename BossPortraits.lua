-- Resolve NPC appearances from the client; no external addon data or artwork.
GambleBossPortraits={queue={},pending={},serial=0,watching={}}
local P=GambleBossPortraits
-- Blizzard's silver rare dragon; no artwork from another addon is needed.
function P:DecorateRare(button,portrait,rare)
    if not button.rareDragon then
        local dragon=button:CreateTexture(nil,"OVERLAY",nil,4)
        dragon:SetSize(64,64);dragon:SetPoint("CENTER",portrait,"CENTER",0,0)
        local atlas="UI-HUD-UnitFrame-Target-PortraitOn-Boss-Rare-Silver"
        local ok,info=false,nil
        if C_Texture and C_Texture.GetAtlasInfo then ok,info=pcall(C_Texture.GetAtlasInfo,atlas) end
        if ok and info and dragon.SetAtlas then dragon:SetAtlas(atlas)
        else
            dragon:SetTexture("Interface\\TargetingFrame\\UI-TargetingFrame-Rare-Elite")
            dragon:SetTexCoord(.5625,1,0,.75)
        end
        button.rareDragon=dragon
    end
    button.rareDragon:SetShown(rare and true or false)
end
local function number(value)
    if canaccessvalue and not canaccessvalue(value) then return nil end
    if issecretvalue and issecretvalue(value) then return nil end
    return type(value)=="number" and value>0 and value or nil
end
local function readable(value)
    return not (canaccessvalue and not canaccessvalue(value)) and not (issecretvalue and issecretvalue(value))
end
function P:Failure(key,reason)
    GambleDB=GambleDB or {}; GambleDB.bossPortraitFailures=GambleDB.bossPortraitFailures or {}
    GambleDB.bossPortraitFailures[tostring(key)]=reason
end
function P:Apply(texture,id,serial,key,attempt)
    if texture.gamblePortraitRequest~=serial then return end
    attempt=attempt or 1
    if self:Paint(texture,id) then
        if GambleDB and GambleDB.bossPortraitFailures then GambleDB.bossPortraitFailures[tostring(key)]=nil end
    elseif attempt<4 and C_Timer and C_Timer.After then
        C_Timer.After(.25*attempt,function() P:Apply(texture,id,serial,key,attempt+1) end)
    else self:Failure(key,"WoW could not render display "..tostring(id)) end
end
function P:Paint(texture,id)
    if not number(id) or not SetPortraitTextureFromCreatureDisplayID then return false end
    texture:SetTexture(nil)
    local ok=pcall(SetPortraitTextureFromCreatureDisplayID,texture,id)
    local image=texture.GetTexture and texture:GetTexture()
    if ok and image and image~=0 and image~="" then return true end
    texture:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
    return false
end
function P:Next()
    if self.busy or #self.queue==0 then return end
    local job=table.remove(self.queue,1)
    self.busy=true
    job.attempt=(job.attempt or 0)+1
    if not self.model then
        self.model=CreateFrame("PlayerModel",nil,UIParent)
        -- Off-screen models may never be loaded by the client renderer.
        self.model:SetSize(1,1); self.model:SetPoint("CENTER",UIParent,"CENTER",0,0); self.model:SetAlpha(0)
    end
    local model=self.model
    model:Show()
    if model.ClearModel then pcall(model.ClearModel,model) end
    local readPrevious,previous=pcall(model.GetDisplayInfo,model)
    previous=readPrevious and number(previous)
    local loaded=false
    if model.SetScript then model:SetScript("OnModelLoaded",function() loaded=true end) end
    local ok
    if job.unit and UnitGUID then
        local guid=UnitGUID(job.unit)
        if readable(guid) and type(guid)=="string" and tonumber(guid:match("^[^-]+%-%d+%-%d+%-%d+%-%d+%-(%d+)"))==job.npcID then
            ok=pcall(model.SetUnit,model,job.unit)
        end
    end
    if not ok then ok=pcall(model.SetCreature,model,job.npcID) end
    local function finish(id)
        if id then
            GambleDB=GambleDB or {}; GambleDB.bossPortraitDisplays=GambleDB.bossPortraitDisplays or {}
            GambleDB.bossPortraitDisplays[job.npcID]=id
        end
        for texture,serial in pairs(P.watching[job.npcID] or {}) do
            if id then P:Apply(texture,id,serial,job.npcID) end
        end
        P.pending[job.npcID]=nil; P.busy=false
        if model.SetScript then model:SetScript("OnModelLoaded",nil) end
        model:Hide()
        if not id then
            P:Failure(job.npcID,"NPC appearance unavailable after attempt "..job.attempt)
            if job.attempt<3 and C_Timer and C_Timer.After then
                C_Timer.After(2*job.attempt,function()
                    local known=GambleDB and GambleDB.bossPortraitDisplays and GambleDB.bossPortraitDisplays[job.npcID]
                    if not known and not P.pending[job.npcID] then
                        P.pending[job.npcID]=job; P.queue[#P.queue+1]=job; P:Next()
                    end
                end)
            end
        end
        if C_Timer and C_Timer.After then C_Timer.After(0,function() P:Next() end) end
    end
    local tries=0
    local function poll()
        tries=tries+1
        local read,id=pcall(model.GetDisplayInfo,model)
        id=read and number(id)
        if id and (loaded or id~=previous) then finish(id)
        elseif not ok or tries>=30 or not C_Timer or not C_Timer.After then finish(nil)
        else C_Timer.After(.1,poll) end
    end
    if C_Timer and C_Timer.After then C_Timer.After(.1,poll) else poll() end
end
function P:Set(texture,boss)
    self.serial=self.serial+1
    texture.gamblePortraitRequest=self.serial
    texture:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
    if not boss then return end
    local data=GambleBossPortraitData and GambleBossPortraitData[boss.instanceName or ""]
    data=data and data[boss.name]
    if data and data.source=="object" then
        texture:SetTexture("Interface\\Icons\\INV_Misc_TreasureChest01")
        return
    end
    local npcID=number(boss.npcID) or (data and number(data.npcID))
    local key=npcID or ((boss.instanceName or "Unknown")..":"..tostring(boss.name))
    if npcID then
        self.watching[npcID]=self.watching[npcID] or setmetatable({},{__mode="k"})
        self.watching[npcID][texture]=self.serial
    end
    if data and number(data.displayID) then
        self:Apply(texture,data.displayID,self.serial,key)
        return
    end
    if boss.encounterID and EJ_GetCreatureInfo then
        local ok,_,_,displayID=pcall(EJ_GetCreatureInfo,1,boss.encounterID)
        if ok and number(displayID) then self:Apply(texture,displayID,self.serial,key); return end
    end
    if not npcID then self:Failure(key,"Missing or ambiguous creature ID"); return end
    local cached=GambleDB and GambleDB.bossPortraitDisplays and GambleDB.bossPortraitDisplays[npcID]
    if number(cached) then self:Apply(texture,cached,self.serial,key); return end
    local job=self.pending[npcID]
    if not job then job={npcID=npcID,targets={}}; self.pending[npcID]=job; self.queue[#self.queue+1]=job end
    job.targets[#job.targets+1]={texture=texture,serial=self.serial}
    self:Next()
end
function P:InspectUnit(unit)
    if not UnitGUID then return end
    local guid=UnitGUID(unit)
    if not readable(guid) or type(guid)~="string" then return end
    local npcID=tonumber(guid:match("^[^-]+%-%d+%-%d+%-%d+%-%d+%-(%d+)"))
    if not npcID or not self.watching[npcID] then return end
    if self.pending[npcID] then self.pending[npcID].unit=unit; return end
    local job={npcID=npcID,targets={},unit=unit}
    self.pending[npcID]=job; self.queue[#self.queue+1]=job; self:Next()
end
function P:Report()
    if not DEFAULT_CHAT_FRAME then return end
    local failures=GambleDB and GambleDB.bossPortraitFailures or {}
    local keys={}; for key in pairs(failures) do keys[#keys+1]=key end; table.sort(keys)
    DEFAULT_CHAT_FRAME:AddMessage("Gypsy Gamble portraits: "..#keys.." unresolved entries.")
    for _,key in ipairs(keys) do DEFAULT_CHAT_FRAME:AddMessage(key..": "..failures[key]) end
end
local events=CreateFrame("Frame")
events:RegisterEvent("PLAYER_TARGET_CHANGED"); events:RegisterEvent("UPDATE_MOUSEOVER_UNIT")
events:SetScript("OnEvent",function(_,event) P:InspectUnit(event=="PLAYER_TARGET_CHANGED" and "target" or "mouseover") end)
