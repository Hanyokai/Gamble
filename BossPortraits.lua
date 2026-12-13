-- Resolve NPC appearances from the client; no external addon data or artwork.
GambleBossPortraits={queue={},pending={},serial=0}
local P=GambleBossPortraits
local function number(value)
    if canaccessvalue and not canaccessvalue(value) then return nil end
    if issecretvalue and issecretvalue(value) then return nil end
    return type(value)=="number" and value>0 and value or nil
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
    local ok=pcall(model.SetCreature,model,job.npcID)
    local function finish(id)
        if id then
            GambleDB=GambleDB or {}; GambleDB.bossPortraitDisplays=GambleDB.bossPortraitDisplays or {}
            GambleDB.bossPortraitDisplays[job.npcID]=id
        end
        for _,entry in ipairs(job.targets) do
            if entry.texture.gamblePortraitRequest==entry.serial and id then P:Paint(entry.texture,id) end
        end
        P.pending[job.npcID]=nil; P.busy=false
        if model.SetScript then model:SetScript("OnModelLoaded",nil) end
        model:Hide()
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
    if boss.encounterID and EJ_GetCreatureInfo then
        local ok,_,_,displayID=pcall(EJ_GetCreatureInfo,1,boss.encounterID)
        if ok and self:Paint(texture,number(displayID)) then return end
    end
    local npcID=number(boss.npcID)
    if not npcID then return end
    local cached=GambleDB and GambleDB.bossPortraitDisplays and GambleDB.bossPortraitDisplays[npcID]
    if cached and self:Paint(texture,cached) then return end
    local job=self.pending[npcID]
    if not job then job={npcID=npcID,targets={}}; self.pending[npcID]=job; self.queue[#self.queue+1]=job end
    job.targets[#job.targets+1]={texture=texture,serial=self.serial}
    self:Next()
end
