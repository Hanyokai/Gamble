-- Raid Night uses independent, equally funded boss/rank pools.
GambleRaidNight={bankPercent=10}
function GambleRaidNight:Supported(mode) return mode=="BOSS_DAMAGE_SERIES" or mode=="NEXT_BOSS" or mode=="ITEM_DROP" end
function GambleRaidNight:PreparePicks(a,picks)
    picks=picks or {}
    for i=1,#a.bosses do if not picks[i] then picks[i]={guid="RAID_PENDING",name="No prediction"} end end
    return picks
end
function GambleRaidNight:ValidPick(a,index,pick)
    if not pick or pick.guid=="RAID_PENDING" then return false end
    if a.raidGame=="DEATH" then return a.snapshot[pick.guid]~=nil end
    if a.raidGame=="LOOT" then
        local id=tonumber(tostring(pick.guid):match("^ITEM:(%d+)$"))
        for _,item in ipairs((a.raidLootItems or {})[index] or {}) do if item.id==id then return true end end
        return false
    end
    return GambleDamageBets:Valid(a,pick.guid)
end
function GambleRaidNight:HasPredictions(a,name,same)
    for _,bet in pairs(a.bets or {}) do if same(bet.bettor,name) then
        for i=1,#a.bosses do if not (a.seriesResults or {})[i] and not (a.rankResults or {})[i] and not self:ValidPick(a,i,(bet.picks or {})[i]) then return false end end
        return true
    end end
    return false
end
function GambleRaidNight:Score(a,invalid)
    local players={}
    for _,bet in pairs(a.bets or {}) do players[#players+1]=bet end
    table.sort(players,function(x,y) return x.bettor<y.bettor end)
    local scores,payouts,refunds,best,bank={},{},{},0,0
    local count=#(a.bosses or {})
    if count==0 then return scores,payouts,0,0,refunds end
    local places=(a.raidGame=="DEATH" or a.raidGame=="LOOT") and 1 or a.rankPlaces or a.raidPlaces or a.rankTop or 3
    for _,bet in ipairs(players) do scores[bet.bettor]=0;payouts[bet.bettor]=0;refunds[bet.bettor]=0 end
    for index=1,count do
        local pool,contributions=0,{}
        for _,bet in ipairs(players) do
            local amount=math.floor(bet.stake/count)+(index<=bet.stake%count and 1 or 0)
            if a.raidExpanded then amount=math.min(a.raidPerBoss,math.max(0,bet.stake-(index-1)*a.raidPerBoss)) end
            contributions[bet.bettor]=amount;pool=pool+amount
        end
        local ranking=(a.rankResults or {})[index]
        if a.raidGame=="DEATH" or a.raidGame=="LOOT" then
            local result=(a.seriesResults or {})[index]
            ranking=result and result.name~="Not scored" and {result.items or (result.guid and {[result.guid]=true} or {})} or nil
        end
        if invalid or not ranking or (a.raidUnscoredBosses or {})[index] then
            for name,amount in pairs(contributions) do payouts[name]=payouts[name]+amount;refunds[name]=refunds[name]+amount end
        else
            local fee=math.floor(pool*self.bankPercent/100)
            bank=bank+fee
            local available=pool-fee
            for place=1,places do
                local slice=math.floor(available/places)+(place<=available%places and 1 or 0)
                local correct={}
                for _,bet in ipairs(players) do
                    local pick=bet.picks and bet.picks[index]
                    local guid=(a.raidGame=="DEATH" or a.raidGame=="LOOT") and pick and pick.guid or GambleDamageBets:Decode(pick and pick.guid)[place]
                    if guid and ranking[place] and ranking[place][guid] then
                        correct[#correct+1]=bet.bettor;scores[bet.bettor]=scores[bet.bettor]+1
                    end
                end
                if #correct==0 then bank=bank+slice
                else for i,name in ipairs(correct) do payouts[name]=payouts[name]+math.floor(slice/#correct)+(i<=slice%#correct and 1 or 0) end end
            end
        end
    end
    for _,points in pairs(scores) do best=math.max(best,points) end
    return scores,payouts,best,bank,refunds
end
