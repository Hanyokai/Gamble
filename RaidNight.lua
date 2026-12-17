-- Raid Night uses independent, equally funded boss/rank pools.
GambleRaidNight={bankPercent=10}
function GambleRaidNight:Score(a,invalid)
    local players={}
    for _,bet in pairs(a.bets or {}) do players[#players+1]=bet end
    table.sort(players,function(x,y) return x.bettor<y.bettor end)
    local scores,payouts,refunds,best,bank={},{},{},0,0
    local count=#(a.bosses or {})
    if count==0 then return scores,payouts,0,0,refunds end
    local places=a.raidPlaces or 3
    for _,bet in ipairs(players) do scores[bet.bettor]=0;payouts[bet.bettor]=0;refunds[bet.bettor]=0 end
    for index=1,count do
        local pool,contributions=0,{}
        for _,bet in ipairs(players) do
            local amount=math.floor(bet.stake/count)+(index<=bet.stake%count and 1 or 0)
            contributions[bet.bettor]=amount;pool=pool+amount
        end
        local ranking=(a.rankResults or {})[index]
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
                    local guid=GambleDamageBets:Decode(pick and pick.guid)[place]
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
