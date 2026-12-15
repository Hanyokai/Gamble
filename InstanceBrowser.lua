-- Creation-only dungeon/raid cards. All textures come from the WoW client.
GambleInstanceBrowser = {}
local CreateFrame=GambleUIStyle and GambleUIStyle.CreateFrame or CreateFrame
local B=GambleInstanceBrowser
local function Button(parent,width,label,click)
    local b=CreateFrame('Button',nil,parent,'BackdropTemplate')
    b:SetBackdrop({bgFile='Interface\\Buttons\\WHITE8X8',edgeFile='Interface\\Tooltips\\UI-Tooltip-Border',edgeSize=12,insets={left=3,right=3,top=3,bottom=3}})
    b:SetBackdropColor(.09,.055,.022,1);b:SetBackdropBorderColor(.3,.23,.13,1)
    b:SetNormalFontObject('GameFontHighlight');b:SetDisabledFontObject('GameFontDisable')
    b:SetHighlightTexture('Interface\\QuestFrame\\UI-QuestTitleHighlight','ADD')
    b:SetSize(width,26);b:SetText(label);b:SetScript('OnClick',click)
    return b
end
function B:Hide(main)
    if main.instanceBrowser then main.instanceBrowser:Hide() end
    if main.instanceSelection then main.instanceSelection:Hide() end
end
function B:Render(main,kind,selected,open,progress)
    kind=kind or 'DUNGEON'
    if not main.instanceBrowser then
        local f=CreateFrame('Frame',nil,main.frame)
        f:SetAllPoints(main.frame)
        f.dungeon=Button(f,215,'Dungeons',function() main:SelectCreationCategory('DUNGEON') end)
        f.dungeon:SetPoint('TOP',f,'TOP',-114.5,-136)
        f.raid=Button(f,215,'Raids',function() main:SelectCreationCategory('RAID') end)
        f.raid:SetPoint('TOP',f,'TOP',114.5,-136)
        f.hint=f:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall')
        f.hint:SetPoint('TOPLEFT',20,-174);f.hint:SetPoint('TOPRIGHT',-22,-174);f.hint:SetJustifyH('LEFT')
        local nativeScroll=ScrollUtil and ScrollUtil.InitScrollFrameWithScrollBar
        local scrollTemplate
        if not nativeScroll then scrollTemplate='UIPanelScrollFrameTemplate' end
        f.scroll=CreateFrame('ScrollFrame',nil,f,scrollTemplate)
        f.scroll:SetPoint('TOPLEFT',18,-198);f.scroll:SetPoint('BOTTOMRIGHT',-38,64)
        f.listBackground=f.scroll:CreateTexture(nil,'BACKGROUND')
        f.listBackground:SetAllPoints(f.scroll)
        f.listBackground:SetColorTexture(.04,.04,.04,1)
        f.content=CreateFrame('Frame',nil,f.scroll);f.content:SetSize(450,1);f.scroll:SetScrollChild(f.content)
        if nativeScroll then
            f.scrollBar=CreateFrame('EventFrame',nil,f,'MinimalScrollBar')
            f.scrollBar:SetPoint('TOPLEFT',f.scroll,'TOPRIGHT',8,-2)
            f.scrollBar:SetPoint('BOTTOMLEFT',f.scroll,'BOTTOMRIGHT',8,2)
            ScrollUtil.InitScrollFrameWithScrollBar(f.scroll,f.scrollBar)
            -- The native helper also installs cursor-edge auto-panning.
            -- These lists move only on an explicit wheel or scrollbar input.
            f.scroll:SetScript('OnUpdate',nil)
        end
        local function Wheel(_,delta)
            if not f.scroll:IsVisible() or not f.scroll:IsMouseOver() then return end
            local range=math.max(0,f.content:GetHeight()-f.scroll:GetHeight())
            f.scroll:SetVerticalScroll(math.max(0,math.min(range,f.scroll:GetVerticalScroll()-delta*40)))
        end
        f.wheel=Wheel
        f.scroll:EnableMouseWheel(true);f.scroll:SetScript('OnMouseWheel',Wheel)
        f.content:EnableMouseWheel(true);f.content:SetScript('OnMouseWheel',Wheel)
        f.cards={};main.instanceBrowser=f
        local selection=CreateFrame('Frame',nil,main.frame);selection:SetAllPoints(main.frame)
        selection.change=Button(selection,325,'Choose instance',function() main:ShowCreationInstances() end)
        selection.change:SetPoint('TOPLEFT',18,-132)
        selection.clear=Button(selection,142,'Clear boss progress',function() main:ClearCreationInstanceProgress() end)
        selection.clear:SetPoint('TOPRIGHT',-18,-132)
        main.instanceSelection=selection
    end
    if selected and not open then
        local f=main.instanceSelection
        f.change:ClearAllPoints()
        if progress then
            f.change:SetPoint('TOPLEFT',18,-132)
        else
            f.change:SetPoint('TOP',0,-132)
        end
        f.change:SetText((kind=='RAID' and 'Raid: ' or 'Dungeon: ')..selected..'  >')
        f.clear:SetShown(progress and true or false);f:Show()
        main.instanceBrowser:Hide()
        return false
    end
    main:SetFormAreaVisible(false);main.typeDropdown:Show()
    if main.rulesText then main.rulesText:Hide() end
    if main.betsText then main.betsText:Hide() end
    if main.itemBossStrip then main.itemBossStrip:Hide() end
    if main.itemLootFrame then main.itemLootFrame:Hide() end
    local f=main.instanceBrowser
    main.instanceSelection:Hide();f:Show()
    f.dungeon:SetEnabled(kind~='DUNGEON');f.raid:SetEnabled(kind~='RAID')
    local level=UnitLevel and UnitLevel('player') or 60
    if type(level)~='number' or level<1 then level=60 end
    f.hint:SetText(kind and (kind=='RAID' and 'Current raids first. Select a raid.' or ('Level '..level..': matching dungeons first. Select a dungeon.')) or 'Choose Dungeons or Raids, then select an instance.')
    local entries=kind and GambleInstanceCatalog:List(kind,level) or {}
    local frameWidth=main.frame.GetWidth and main.frame:GetWidth() or 520
    local listWidth=math.max(444,frameWidth-56)
    local sideInset=(listWidth-444)/2
    f.content:SetWidth(listWidth)
    if f.kind~=kind then f.scroll:SetVerticalScroll(0);f.kind=kind end
    for _,card in ipairs(f.cards) do card:Hide() end
    for i,entry in ipairs(entries) do
        local c=f.cards[i]
        if not c then
            c=CreateFrame('Button',nil,f.content,'BackdropTemplate');c:SetSize(215,102)
            c:EnableMouseWheel(true);c:SetScript('OnMouseWheel',f.wheel)
            c:SetBackdrop({bgFile='Interface\\FrameGeneral\\UI-Background-Rock',edgeFile='Interface\\Tooltips\\UI-Tooltip-Border',edgeSize=12,insets={left=3,right=3,top=3,bottom=3}})
            c.art=c:CreateTexture(nil,'BACKGROUND');c.art:SetPoint('TOPLEFT',4,-4);c.art:SetPoint('BOTTOMRIGHT',-4,4)
            c.art:SetTexCoord(.05,.95,.1,.9)
            c.shade=c:CreateTexture(nil,'BORDER');c.shade:SetAllPoints(c.art);c.shade:SetColorTexture(0,0,0,.4)
            c.face=c:CreateTexture(nil,'ARTWORK');c.face:SetSize(48,48);c.face:SetPoint('TOPRIGHT',-12,-12)
            if c.CreateMaskTexture then local mask=c:CreateMaskTexture();mask:SetTexture('Interface\\CHARACTERFRAME\\TempPortraitAlphaMask');mask:SetAllPoints(c.face);c.face:AddMaskTexture(mask) end
            c.title=c:CreateFontString(nil,'OVERLAY','GameFontNormal');c.title:SetPoint('TOPLEFT',12,-12);c.title:SetSize(137,44);c.title:SetJustifyH('LEFT');c.title:SetJustifyV('TOP');c.title:SetWordWrap(true)
            c.level=c:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall');c.level:SetPoint('BOTTOMLEFT',12,12)
            c:SetHighlightTexture('Interface\\QuestFrame\\UI-QuestTitleHighlight','ADD')
            c:SetScript('OnClick',function(self) main:SelectCreationInstance(self.entry.name) end)
            c:SetScript('OnEnter',function(self)
                GameTooltip:SetOwner(self,'ANCHOR_RIGHT');GameTooltip:SetText(self.entry.name)
                GameTooltip:AddLine('Level '..self.entry.minLevel..'–'..self.entry.maxLevel,1,1,1)
                GameTooltip:AddLine('Click to select this instance.',1,.82,0);GameTooltip:Show()
            end)
            c:SetScript('OnLeave',function() GameTooltip:Hide() end)
            f.cards[i]=c
        end
        c.entry=entry;c:ClearAllPoints();c:SetPoint('TOPLEFT',sideInset+((i-1)%2)*229,-10-math.floor((i-1)/2)*114)
        c.title:SetText(entry.name);c.level:SetText('LV '..entry.minLevel..'–'..entry.maxLevel)
        c.art:SetTexture('Interface\\FrameGeneral\\UI-Background-Rock');c.art:SetVertexColor(.65,.55,.4)
        if entry.customArt then
            local loaded=c.art:SetTexture(entry.customArt)
            if loaded~=false then c.art:SetVertexColor(1,1,1) else c.art:SetTexture('Interface\\FrameGeneral\\UI-Background-Rock') end
        else
            for _,candidate in ipairs(entry.artCandidates or {entry.art}) do
                local id=type(candidate)=='number' and candidate or nil
                if not id and GetFileIDFromPath then
                    local ok,value=pcall(GetFileIDFromPath,candidate)
                    if ok and type(value)=='number' and value>0 then id=value end
                end
                if id and c.art:SetTexture(id)~=false then
                    c.art:SetVertexColor(1,1,1);break
                end
            end
        end
        local first=(GambleData.instances[entry.name] or {})[1]
        if GambleBossPortraits and first then GambleBossPortraits:Set(c.face,{name=first.name,npcID=first.npcID,instanceName=entry.name}) else c.face:SetTexture(entry.icon) end
        c:SetBackdropBorderColor(entry.name==selected and 1 or .5,entry.name==selected and .82 or .4,.12,1)
        c:Show()
    end
    f.content:SetHeight(math.max(1,10+math.ceil(#entries/2)*114))
    return true
end
