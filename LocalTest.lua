-- Local-only participant simulator. Never publishes test messages or books gold.
GambleLocalTest={ids={}}
local T=GambleLocalTest
T.names={'Brindle','Ashwick','Mossbeard','Copperleaf','Frostbean','Nimbletoe','Thornbrew','Emberwhisk','Moonpickle','Grumblepot','Silversprig','Bramblefax','Duskmuffin','Ironpuddle','Whistlefang','Pebblekin','Ravenmint','Cinderboot','Oakbiscuit','Stormsnout','Wobblehelm','Glimmerjaw','Cloudturnip','Mudwhisper','Velvetaxe','Suncrumble','Wickerfoot','Snowgoblet','Tanglebolt','Goldburrow','Nightwaffle','Bouldernose','Swiftcabbage','Brightmoth','Rustpetal','Dawnfidget','Fablethorn','Puddleforge','Wildthimble','Sparkbadger'}
T.classes={'WARRIOR','PALADIN','HUNTER','ROGUE','PRIEST','SHAMAN','MAGE','WARLOCK','DRUID'}
function T:NewIdentity(players)
    local used,counts={},{}
    for _,p in pairs(players or {}) do
        used[tostring(p.name or p.bettor or ''):lower()]=true
        if p.class then counts[p.class]=(counts[p.class] or 0)+1 end
    end
    local names={};for _,name in ipairs(self.names) do if not used[name:lower()] then names[#names+1]=name end end
    if #names==0 then return end
    local minimum=math.huge
    for _,class in ipairs(self.classes) do minimum=math.min(minimum,counts[class] or 0) end
    local classes={};for _,class in ipairs(self.classes) do if (counts[class] or 0)==minimum then classes[#classes+1]=class end end
    return names[math.random(#names)],classes[math.random(#classes)]
end
function T:ColorName(name,class)
    local c=RAID_CLASS_COLORS and RAID_CLASS_COLORS[class or '']
    if not c then return name end
    return string.format('|cff%02x%02x%02x%s|r',math.floor(c.r*255+.5),math.floor(c.g*255+.5),math.floor(c.b*255+.5),name)
end
function T:Unrated(game,mode)
    game.hadTestBots=true
    if GambleRating then GambleRating:Exclude(game.id,mode or game.mode,game.host) end
end
function T:IsWager(id) return self.ids[id]==true or (GambleDB and GambleDB.localTestWagerIDs and GambleDB.localTestWagerIDs[id]==true) or tostring(id or ''):find('GAMBLE-LOCAL-TEST-',1,true)==1 end
function T:Register(id)
    self.ids[id]=true
    GambleDB=GambleDB or {};GambleDB.localTestWagerIDs=GambleDB.localTestWagerIDs or {};GambleDB.localTestWagerIDs[id]=true
end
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
    self.heading:SetText(v and (self:ColorName(v.player,v.class)..' — participant view\n'..v.title..'\n'..v.status..'\n'..(v.detail or '')) or 'Open your own bet, then add a fake player.\nA local copy is used; real bets and gold stay untouched.')
    for _,b in ipairs(self.options) do b:Hide() end
    if not v then self.ready:Disable();self.submit:Disable();self.roll:Hide();self.result:Hide();return end
    self.ready:SetEnabled(v.cancel or not v.locked);self.submit:SetEnabled(not v.locked)
    self.ready:SetText(v.cancel and 'Approve cancellation' or v.ready and 'Not ready' or 'Ready')
    self.roll:SetShown(v.mode=='DOUBLE_OR_NOTHING');self.result:SetShown(v.mode~='DOUBLE_OR_NOTHING' and v.mode~='ROCK_PAPER_SCISSORS')
    self.previousBoss:SetShown(v.series or v.mode=='BOSS_DAMAGE_SERIES');self.nextBoss:SetShown(v.series or v.mode=='BOSS_DAMAGE_SERIES')
    local options=v.options or {}
    local grid=GambleUIStyle:PlayerGrid(#options,416)
    for i,option in ipairs(options) do
        local b=self.options[i]
        if not b then
            b=CreateFrame('Button',nil,self.content,'UIPanelButtonTemplate')
            b:RegisterForClicks('LeftButtonUp','RightButtonUp')
            b:SetScript('OnClick',function(button,mouse)
                if button.option.localTest and mouse~='RightButton' then
                    local removed=button.option.name
                    if self.main:RemoveLocalTestPlayer(removed) and self.player==removed then self.player=self.main:CycleLocalTestPlayer(nil,0) end
                else self.main:LocalTestAction(self.player,'choose',button.option) end
                self:Refresh()
            end)
            b:SetScript('OnEnter',function(button)
                GameTooltip:SetOwner(button,'ANCHOR_RIGHT');GameTooltip:SetText(button.option.name)
                if button.option.localTest then GameTooltip:AddLine('Left-click: remove bot immediately.\nRight-click: select as prediction.',1,1,1) end
                GameTooltip:Show()
            end)
            b:SetScript('OnLeave',function() GameTooltip:Hide() end)
            self.options[i]=b
        end
        b.option=option;b:ClearAllPoints();b:SetPoint('TOPLEFT',((i-1)%grid.columns)*(grid.width+2),-math.floor((i-1)/grid.columns)*32)
        b:SetSize(grid.width,30);b:SetText(self:ColorName(option.name,option.class));b:SetEnabled(option.localTest or not v.locked or v.mode=='ROCK_PAPER_SCISSORS');b:Show()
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
    self.previousBoss=button('Prev boss',296,-378,70,function() main:LocalTestAction(self.player,'boss',-1);self:Refresh() end)
    self.nextBoss=button('Next boss',371,-378,70,function() main:LocalTestAction(self.player,'boss',1);self:Refresh() end)
    self.result=button('Simulate chosen result',18,-410,220,function() main:LocalTestAction(self.player,'result');self:Refresh() end)
    button('Simulate settlement',242,-410,199,function() main:LocalTestAction(self.player,'settle');self:Refresh() end)
    local note=f:CreateFontString(nil,'OVERLAY','GameFontDisableSmall');note:SetPoint('BOTTOM',0,14);note:SetText('LOCAL ONLY · no gold · no group messages · no rating records')
    f:SetScript('OnUpdate',function(_,elapsed) self.elapsed=(self.elapsed or 0)+elapsed;if self.elapsed>.3 then self.elapsed=0;self:Refresh() end end)
    self:Refresh()
end
