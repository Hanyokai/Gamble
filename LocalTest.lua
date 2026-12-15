-- Local-only participant simulator. Never publishes test messages or books gold.
GambleLocalTest={ids={}}
local T=GambleLocalTest
function T:IsWager(id) return self.ids[id]==true end
function T:Register(id) self.ids[id]=true end
function T:GuardBank()
    local bank=GambleBankSecurity
    if not bank or self.bankGuarded then return end
    self.bankGuarded=true
    for _,name in ipairs({'RegisterWager','RegisterDeposit','ActivateWager','ExcludeParticipant','RegisterBankRevenue','ReserveRisk','ReleaseRisk','ResolveWager','CompleteObligation','RegisterLiability','ReleaseLiability','RegisterPayout','RegisterRefund'}) do
        local original=bank[name]
        if original then bank[name]=function(owner,id,...) if T:IsWager(id) then return true end;return original(owner,id,...) end end
    end
end
function T:Refresh()
    if not self.frame or not self.frame:IsShown() then return end
    local v=self.main:GetLocalTestView(self.player)
    self.view=v
    self.heading:SetText(v and (v.player..' — participant view\n'..v.title..'\n'..v.status..'\n'..(v.detail or '')) or 'Open your own bet, then add a fake player.\nA local copy is used; real bets and gold stay untouched.')
    for _,b in ipairs(self.options) do b:Hide() end
    if not v then self.ready:Disable();self.submit:Disable();self.roll:Hide();self.result:Hide();return end
    self.ready:SetEnabled(v.cancel or not v.locked);self.submit:SetEnabled(not v.locked)
    self.ready:SetText(v.cancel and 'Approve cancellation' or v.ready and 'Not ready' or 'Ready')
    self.roll:SetShown(v.mode=='DOUBLE_OR_NOTHING');self.result:SetShown(v.mode~='DOUBLE_OR_NOTHING' and v.mode~='ROCK_PAPER_SCISSORS')
    local options=v.options or {}
    local grid=GambleUIStyle:PlayerGrid(#options,416)
    for i,option in ipairs(options) do
        local b=self.options[i]
        if not b then
            b=CreateFrame('Button',nil,self.content,'UIPanelButtonTemplate')
            b:SetScript('OnClick',function(button) self.main:LocalTestAction(self.player,'choose',button.option);self:Refresh() end)
            self.options[i]=b
        end
        b.option=option;b:ClearAllPoints();b:SetPoint('TOPLEFT',((i-1)%grid.columns)*(grid.width+2),-math.floor((i-1)/grid.columns)*32)
        b:SetSize(grid.width,30);b:SetText(option.name);b:SetEnabled(not v.locked or v.mode=='ROCK_PAPER_SCISSORS');b:Show()
        b:EnableMouseWheel(true);b:SetScript('OnMouseWheel',self.scroll.gambleWheel)
    end
    self.content:SetHeight(math.max(1,grid.rows*32))
end
function T:Open(main)
    self.main=main;self:GuardBank()
    if self.frame then self.frame:Show();self:Refresh();return end
    local f=CreateFrame('Frame','GambleLocalTestFrame',UIParent,'BasicFrameTemplateWithInset')
    f:SetSize(460,480);f:SetPoint('TOPLEFT',main.frame,'TOPRIGHT',8,0);f:SetFrameStrata('FULLSCREEN_DIALOG');f:SetClampedToScreen(true)
    f:SetMovable(true);f:EnableMouse(true);f:RegisterForDrag('LeftButton');f:SetScript('OnDragStart',f.StartMoving);f:SetScript('OnDragStop',f.StopMovingOrSizing)
    f.TitleText:SetText('Gypsy Gamble — LOCAL TEST participant')
    if GambleUIStyle then GambleUIStyle:Window(f) end
    self.frame=f;self.options={}
    self.heading=f:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall');self.heading:SetPoint('TOPLEFT',18,-40);self.heading:SetPoint('TOPRIGHT',-18,-40);self.heading:SetJustifyH('CENTER')
    local function button(label,x,y,w,action)
        local b=CreateFrame('Button',nil,f,'UIPanelButtonTemplate');b:SetSize(w,26);b:SetPoint('TOPLEFT',x,y);b:SetText(label);b:SetScript('OnClick',action);return b
    end
    button('Add fake player',18,-116,145,function()
        local name,reason=main:AddLocalTestPlayer()
        if name then self.player=name;self:Refresh() else self.heading:SetText(reason or 'Open your own lobby first.') end
    end)
    button('Previous bot',167,-116,130,function() self.player=main:CycleLocalTestPlayer(self.player,-1);self:Refresh() end)
    button('Next bot',301,-116,140,function() self.player=main:CycleLocalTestPlayer(self.player,1);self:Refresh() end)
    self.scroll=CreateFrame('ScrollFrame',nil,f);self.scroll:SetPoint('TOPLEFT',18,-154);self.scroll:SetPoint('BOTTOMRIGHT',-24,112)
    self.content=CreateFrame('Frame',nil,self.scroll);self.content:SetSize(416,1);self.scroll:SetScrollChild(self.content)
    GambleUIStyle:ScrollList(self.scroll,self.content)
    self.submit=button('Join / update pick',18,-378,160,function() main:LocalTestAction(self.player,'submit');self:Refresh() end)
    self.ready=button('Ready',182,-378,110,function() main:LocalTestAction(self.player,'ready');self:Refresh() end)
    self.roll=button('Roll',296,-378,145,function() main:LocalTestAction(self.player,'roll');self:Refresh() end)
    self.result=button('Simulate chosen result',18,-410,220,function() main:LocalTestAction(self.player,'result');self:Refresh() end)
    button('Simulate settlement',242,-410,199,function() main:LocalTestAction(self.player,'settle');self:Refresh() end)
    local note=f:CreateFontString(nil,'OVERLAY','GameFontDisableSmall');note:SetPoint('BOTTOM',0,14);note:SetText('LOCAL ONLY · no gold · no group messages · no rating records')
    f:SetScript('OnUpdate',function(_,elapsed) self.elapsed=(self.elapsed or 0)+elapsed;if self.elapsed>.3 then self.elapsed=0;self:Refresh() end end)
    self:Refresh()
end
