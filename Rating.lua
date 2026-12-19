-- Character-local, result-based betting statistics. Amounts are copper.
GambleRating={}
local R=GambleRating
local function NewFrame(...) return (GambleUIStyle and GambleUIStyle.CreateFrame or CreateFrame)(...) end
local function key(name) return tostring(name or ''):lower():match('^[^%-]+') end
local function identity()
    local name,realm=UnitFullName('player')
    return (name or UnitName('player'))..'-'..(realm or (GetRealmName and GetRealmName()) or '')
end
function R:Records()
    GambleDB=GambleDB or {};GambleDB.rating=GambleDB.rating or {}
    local id=identity();GambleDB.rating[id]=GambleDB.rating[id] or {}
    return GambleDB.rating[id]
end
function R:Exclude(id,mode,host)
    if not id then return end
    local recordKey=tostring(mode)..':'..tostring(host)..':'..id
    GambleDB=GambleDB or {};GambleDB.ratingExcluded=GambleDB.ratingExcluded or {}
    local owner=identity();GambleDB.ratingExcluded[owner]=GambleDB.ratingExcluded[owner] or {}
    GambleDB.ratingExcluded[owner][recordKey]=true;self:Records()[recordKey]=nil
end
function R:Observe(id,mode,host,bets,finished,cancelled,payouts,test,won)
    if not id then return end
    local recordKey=tostring(mode)..':'..tostring(host)..':'..id
    if test then self:Exclude(id,mode,host);return end
    if GambleDB and GambleDB.ratingExcluded and (GambleDB.ratingExcluded[identity()] or {})[recordKey] then self:Records()[recordKey]=nil;return end
    local me=key(identity())
    local own
    for _,bet in pairs(bets or {}) do if key(bet.bettor or bet.name)==me then own=bet;break end end
    if not own then return end
    local amount=math.max(0,tonumber(own.stake) or 0)
    local payout=0
    for name,value in pairs(payouts or {}) do if key(name)==me then payout=tonumber(value) or 0 end end
    local records=self:Records()
    records[recordKey]={stake=amount,finished=not not finished,cancelled=not not cancelled,payout=payout,won=won or payout>0}
end
function R:ObserveGame(game,mode)
    if not game then return end
    for _,p in pairs(game.players or {}) do if p.localTest then game.hadTestBots=true end end
    local me=key(identity())
    local bets,payouts,total={},{},0
    for _,player in pairs(game.players or {}) do
        if player.paid then bets[#bets+1]={bettor=player.name,stake=game.stake};total=total+(game.stake or 0) end
    end
    if game.winner then payouts[game.winner]=total end
    local done=game.status=='PAYOUT' or game.status=='DONE' or game.status=='CLOSED'
    local cancelled=game.status=='CANCELLED' or game.status=='ABORTED' or game.status=='CLOSED' and not game.winner
    self:Observe(game.id,mode,game.host,bets,done or cancelled,cancelled,payouts,game.hadTestBots or game.testBot or game.testMode,key(game.winner)==me)
end
function R:Totals()
    local t={played=0,wins=0,losses=0,refunds=0,open=0,staked=0,won=0,lost=0}
    for _,record in pairs(self:Records()) do
        t.played=t.played+1;t.staked=t.staked+record.stake
        if record.cancelled then t.refunds=t.refunds+1
        elseif not record.finished then t.open=t.open+1
        else
            local net=record.payout-record.stake
            if record.won then t.wins=t.wins+1 else t.losses=t.losses+1 end
            t.won=t.won+math.max(0,net);t.lost=t.lost+math.max(0,-net)
        end
    end
    t.net=t.won-t.lost;return t
end
local function money(copper)
    local sign=copper<0 and '-' or '';copper=math.abs(copper)
    return sign..math.floor(copper/10000)..' |TInterface\\MoneyFrame\\UI-GoldIcon:12:12:0:0|t '..math.floor(copper/100)%100 ..' |TInterface\\MoneyFrame\\UI-SilverIcon:12:12:0:0|t '..copper%100 ..' |TInterface\\MoneyFrame\\UI-CopperIcon:12:12:0:0|t'
end
function R:Refresh()
    if not self.frame then return end
    local t=self:Totals()
    local roast='No record yet. Your wallet still has a fighting chance.'
    if t.wins+t.losses>0 then
        if t.losses>t.wins and t.net<0 then roast='Walking donation box. The house should send you a thank-you card.'
        elseif t.net<0 then roast='Big confidence. Tiny returns. Your wallet wants a new owner.'
        elseif t.wins==0 then roast='Zero wins. Even a broken dice deserves better.'
        else roast='Enjoy the winning streak. Your ego is already spending it.' end
    end
    self.text:SetText('Bets joined: '..t.played..'\nWon: '..t.wins..'    Lost: '..t.losses..'\nOpen: '..t.open..'    Refunded / void: '..t.refunds..'\n\nTotal staked: '..money(t.staked)..'\nNet winnings: |cff55ff55'..money(t.won)..'|r\nNet losses: |cffff5555'..money(t.lost)..'|r\nOverall balance: '..money(t.net)..'\n\n'..roast)
end
function R:Toggle(main)
    if not self.frame then
        local f=NewFrame('Frame','GambleRatingFrame',main.frame,'BasicFrameTemplateWithInset')
        f:SetSize(430,330);f:SetPoint('TOPLEFT',main.frame,'TOPRIGHT',8,0);f:SetFrameStrata('FULLSCREEN_DIALOG');f:SetClampedToScreen(true)
        f:HookScript('OnMouseDown',function() f:Raise() end)
        f.TitleText:SetText('Gypsy Gamble - Rating')
        if GambleUIStyle then GambleUIStyle:Window(f) end
        local text=f:CreateFontString(nil,'OVERLAY','GameFontHighlight')
        text:SetPoint('TOPLEFT',22,-42);text:SetPoint('TOPRIGHT',-22,-42);text:SetJustifyH('CENTER');text:SetWordWrap(true)
        local note=f:CreateFontString(nil,'OVERLAY','GameFontDisableSmall')
        note:SetPoint('BOTTOMLEFT',20,16);note:SetPoint('BOTTOMRIGHT',-20,16);note:SetJustifyH('CENTER')
        note:SetText('Result-based gold balance; payouts may still be pending.\nRecords begin with available saved bets. Deleted history cannot be recovered.')
        f:HookScript('OnShow',function() f:Raise();R:Refresh();main:RefreshSideSelection() end)
        f:HookScript('OnHide',function() main:RefreshSideSelection() end)
        f:Hide();self.frame=f;self.text=text
        f:Show()
    elseif self.frame:IsShown() then self.frame:Hide() else self:Refresh();self.frame:Show();self.frame:Raise() end
end
