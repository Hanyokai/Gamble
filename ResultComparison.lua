-- Read-only comparison of settled predictions; never changes wagers or payments.
GambleResultComparison={}
local C=GambleResultComparison
local CreateFrame=GambleUIStyle and GambleUIStyle.CreateFrame or CreateFrame
local function short(name) return tostring(name or 'Unknown'):match('^([^%-]+)') end
local function betFor(a,name,same)
    for _,bet in pairs(a.resultPredictions or {}) do if same(bet.bettor,name) then return bet end end
    for _,bet in pairs(a.bets or {}) do if same(bet.bettor,name) then return bet end end
end
function C:Prediction(a,bet,index)
    if not bet then return 'No recorded prediction' end
    local series=a.mode=='BOSS_DAMAGE_SERIES' or a.mode=='BOSS_SERIES'
    local pick=series and (bet.picks or {})[index] or {guid=bet.targetGUID,name=bet.targetName}
    if not pick or not pick.guid or pick.guid=='RANK_PENDING' or pick.guid=='RAID_PENDING' then return 'No prediction' end
    if a.mode=='BOSS_DAMAGE_SERIES' or a.mode=='DAMAGE_RACE' then
        local lines={}
        for place,guid in ipairs(GambleDamageBets:Decode(pick.guid)) do
            local member=(a.snapshot or {})[guid]
            local name=short(member and member.name)
            lines[#lines+1]=place..'. '..GambleDamageBets:PredictionName(a,index,place,guid,name)
        end
        return #lines>0 and table.concat(lines,'\n') or 'No prediction'
    end
    local member=(a.snapshot or {})[pick.guid]
    local text=member and short(member.name) or pick.name or tostring(pick.guid)
    local result=(a.seriesResults or {})[index] or a.result
    if result and not a.result.void and result.name~='Not scored' then
        local correct=(result.items and result.items[pick.guid]) or result.guid==pick.guid
        if result.items or result.guid then text=(correct and '|cff55ff55' or '|cffff5555')..text..'|r' end
    end
    return text
end
function C:Actual(a,index)
    local ranking=(a.rankResults or {})[index]
    local result=(a.seriesResults or {})[index]
    if result and result.name=='Not scored' then return 'Not scored' end
    if ranking then
        local places={}
        for place=1,(a.rankPlaces or a.rankTop or 3) do
            local names={}
            for guid in pairs(ranking[place] or {}) do names[#names+1]=short(((a.snapshot or {})[guid] or {}).name) end
            table.sort(names)
            if #names>0 then places[#places+1]=place..'. '..table.concat(names,', ') end
        end
        return #places>0 and table.concat(places,' / ') or 'Not scored'
    end
    if result and result.items then
        local names={}
        for _,item in ipairs((a.raidLootItems or {})[index] or {}) do if result.items['ITEM:'..item.id] then names[#names+1]=item.link or item.name end end
        return #names>0 and table.concat(names,', ') or 'No matching drop'
    end
    return result and result.name or (a.result and a.result.name) or 'Not scored'
end
function C:Hide(main)
    for _,row in ipairs(main.comparisonRows or {}) do row:Hide() end
    if main.seriesPopupHint then main.seriesPopupHint:SetText('Click a boss to view or change your prediction.') end
    if main.seriesPopup and main.seriesPopup.CloseButton then main.seriesPopup.CloseButton:Hide();main.seriesPopup.CloseButton:Disable() end
end
function C:Render(main,a,player,me,same)
    if not a or not a.result then return end
    for _,rows in ipairs({main.seriesPopupRows or {},main.lmsBossRows or {}}) do for _,row in ipairs(rows) do row:Hide() end end
    for _,widget in ipairs({main.rankSyncButton,main.activeBossCount,main.bossSyncStatus}) do if widget then widget:Hide() end end
    main.seriesPopup.TitleText:SetText('Gamble - Prediction Comparison')
    if main.seriesPopupHint then main.seriesPopupHint:SetText(short(player)..' compared with your predictions') end
    main.seriesPopup.CloseButton:Show();main.seriesPopup.CloseButton:Enable()
    main.seriesPopupScroll:SetPoint('BOTTOMRIGHT',-34,16)
    main.comparisonRows=main.comparisonRows or {}
    for _,row in ipairs(main.comparisonRows) do row:Hide() end
    local selected,own=betFor(a,player,same),betFor(a,me,same)
    local count=math.max(1,#(a.bosses or {}));local offset=0
    for index=1,count do
        local row=main.comparisonRows[index]
        if not row then
            row=CreateFrame('Frame',nil,main.seriesPopupContent,'BackdropTemplate')
            row:SetBackdrop({bgFile='Interface\\Buttons\\WHITE8X8',edgeFile='Interface\\Tooltips\\UI-Tooltip-Border',edgeSize=8,insets={left=2,right=2,top=2,bottom=2}})
            row:SetBackdropColor(.018,.055,.075,1);row:SetBackdropBorderColor(.12,.18,.22,1)
            row.title=row:CreateFontString(nil,'OVERLAY','GameFontNormalSmall');row.title:SetPoint('TOPLEFT',8,-8);row.title:SetPoint('TOPRIGHT',-8,-8);row.title:SetJustifyH('LEFT')
            row.face=row:CreateTexture(nil,'ARTWORK');row.face:SetSize(28,28)
            row.left=row:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall');row.left:SetPoint('TOPLEFT',8,-30);row.left:SetWidth(140);row.left:SetJustifyH('LEFT');row.left:SetWordWrap(true)
            row.right=row:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall');row.right:SetPoint('TOPRIGHT',-8,-30);row.right:SetWidth(140);row.right:SetJustifyH('LEFT');row.right:SetWordWrap(true)
            row.actual=row:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall');row.actual:SetJustifyH('LEFT');row.actual:SetWordWrap(true)
            row:EnableMouseWheel(true);row:SetScript('OnMouseWheel',main.seriesPopupScroll.gambleWheel)
            main.comparisonRows[index]=row
        end
        row.title:SetText((a.bosses and a.bosses[index] and a.bosses[index].name) or a.bossName or 'Result')
        local boss=(a.bosses or {})[index] or {name=a.bossName}
        if GambleBossPortraits then GambleBossPortraits:Set(row.face,{name=boss.name,npcID=boss.npcID,instanceName=a.instanceName}) end
        local titleWidth=row.title.GetStringWidth and row.title:GetStringWidth() or 180
        titleWidth=math.max(1,math.min(250,titleWidth))
        row.title:ClearAllPoints();row.title:SetPoint('TOP',row,'TOP',16,-14);row.title:SetWidth(titleWidth);row.title:SetJustifyH('CENTER');row.title:SetWordWrap(false)
        row.face:ClearAllPoints();row.face:SetPoint('RIGHT',row.title,'LEFT',-4,0)
        row.left:ClearAllPoints();row.left:SetPoint('TOPLEFT',8,-42)
        row.right:ClearAllPoints();row.right:SetPoint('TOPRIGHT',-8,-42)
        row.left:SetText(short(player)..'\n'..self:Prediction(a,selected,index))
        row.right:SetText('You\n'..self:Prediction(a,own,index))
        local height=math.max(row.left.GetStringHeight and row.left:GetStringHeight() or 56,row.right.GetStringHeight and row.right:GetStringHeight() or 56)
        row.actual:ClearAllPoints();row.actual:SetPoint('TOPLEFT',8,-50-height);row.actual:SetPoint('TOPRIGHT',-8,-50-height)
        row.actual:SetText('Actual: '..self:Actual(a,index))
        local actualHeight=row.actual.GetStringHeight and row.actual:GetStringHeight() or 36
        row:SetSize(310,60+height+actualHeight);row:ClearAllPoints();row:SetPoint('TOPLEFT',0,-offset);row:Show()
        offset=offset+64+height+actualHeight
    end
    main.seriesPopupContent:SetHeight(math.max(1,offset));main.seriesPopup:Show();main.seriesPopup:Raise()
end
