-- Scoped styling: never modify Blizzard's global frame factory or templates.
GambleUIStyle = {}
local Style = GambleUIStyle
local NativeCreateFrame = CreateFrame
-- Shared colors keep rank labels and row outlines in agreement.
local rankColors={"33ff33","ffd919","ff3333","33bfff","bb77ff","ff9900","ff66b3","22dddd","ffffff","a6cc66","7777ff","d9aa77","cc44dd","66aabb","ffbbcc"}
function Style:RankColor(rank)
    local hex=rankColors[rank] or "aaaaaa"
    return "|cff"..hex,tonumber(hex:sub(1,2),16)/255,tonumber(hex:sub(3,4),16)/255,tonumber(hex:sub(5,6),16)/255
end
Style.FreeModeText="|TInterface\\Icons\\INV_ValentinesCandy:14:14:0:0|t Pussy Mode"
function Style:PlayerGrid(count,width)
    local columns=count>=20 and 5 or (count>5 and 2 or 1)
    local height=columns>1 and 42 or 30
    return {columns=columns,width=(width-(columns-1)*2)/columns,height=height,step=height+2,rows=math.ceil(count/columns)}
end
function Style:ScrollList(scroll,content)
    if ScrollUtil and ScrollUtil.InitScrollFrameWithScrollBar then
        local bar=NativeCreateFrame("EventFrame",nil,scroll,"MinimalScrollBar")
        bar:SetPoint("TOPLEFT",scroll,"TOPRIGHT",8,-2);bar:SetPoint("BOTTOMLEFT",scroll,"BOTTOMRIGHT",8,2)
        ScrollUtil.InitScrollFrameWithScrollBar(scroll,bar)
        scroll:SetScript("OnUpdate",nil)
    end
    local function wheel(_,delta)
        if not scroll:IsVisible() or not scroll:IsMouseOver() then return end
        local range=math.max(0,content:GetHeight()-scroll:GetHeight())
        scroll:SetVerticalScroll(math.max(0,math.min(range,scroll:GetVerticalScroll()-delta*40)))
    end
    scroll:EnableMouseWheel(true);scroll:SetScript("OnMouseWheel",wheel)
    content:EnableMouseWheel(true);content:SetScript("OnMouseWheel",wheel)
    scroll.gambleWheel=wheel
end
function Style:LeftSideTab(tab)
    local function restyle(frame)
        if frame.GetRegions then
            for _,region in ipairs({frame:GetRegions()}) do
                if region.IsObjectType and region:IsObjectType("Texture") then
                    region:SetDesaturated(true)
                    region:SetVertexColor(.75,.75,.75)
                    if region~=tab.Icon and region.GetTexCoord then
                        local a,b,c,d,e,f,g,h=region:GetTexCoord()
                        if h then region:SetTexCoord(e,f,g,h,a,b,c,d) end
                    end
                end
            end
        end
        if frame.GetChildren then for _,child in ipairs({frame:GetChildren()}) do restyle(child) end end
    end
    restyle(tab)
end
local function Outline(owner)
    local border=NativeCreateFrame("Frame",nil,owner,"BackdropTemplate")
    border:SetFrameLevel(owner:GetFrameLevel())
    border:SetAllPoints(owner)
    border:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",edgeSize=12,insets={left=3,right=3,top=3,bottom=3}})
    border:SetBackdropColor(.08,.08,.08,.98)
    border:SetBackdropBorderColor(.38,.38,.38,1)
    local elapsed,lastState=0,nil
    local function updateBorder()
        local hover=owner:IsMouseOver() and (not owner.gambleStyled or owner:IsEnabled())
        local selected=owner.selection and owner.selection:IsShown()
        local active=owner.gambleStyled and owner:IsEnabled()
        local rank=owner.gambleRankPlace
        local betActive=owner.gambleBetActive==true
        local state=(selected and "selected" or active and (hover and "activeHover" or "active") or hover and "hover" or "idle")..":"..tostring(rank or "")..":"..tostring(betActive)
        if state==lastState then return end
        lastState=state
        if betActive then border:SetBackdropBorderColor(.2,1,.2,1)
        elseif rank then
            local _,r,g,b=Style:RankColor(rank)
            border:SetBackdropBorderColor(r,g,b,1)
        elseif selected then border:SetBackdropBorderColor(.2,1,.2,1)
        elseif active or hover then border:SetBackdropBorderColor(1,.68,.05,1)
        else border:SetBackdropBorderColor(.38,.38,.38,1) end
        if betActive then border:SetBackdropColor(.035,.32,.06,.98)
        elseif active then border:SetBackdropColor(hover and .55 or .38,.025,.025,.98)
        else border:SetBackdropColor(.08,.08,.08,.98) end
    end
    -- Disabled buttons do not reliably fire OnEnter. Only visible borders poll.
    border:SetScript("OnUpdate",function(_,dt)
        elapsed=elapsed+dt; if elapsed<.1 then return end; elapsed=0
        updateBorder()
    end)
    border.UpdateStyle=updateBorder
    updateBorder()
    return border
end
function Style:Button(button)
    if button.gambleStyled then return end
    button.gambleStyled=true
    for _,key in ipairs({"Left","Middle","Right"}) do if button[key] then button[key]:Hide() end end
    for _,getter in ipairs({"GetNormalTexture","GetPushedTexture","GetDisabledTexture"}) do
        local texture=button[getter] and button[getter](button)
        if texture then texture:SetAlpha(0) end
    end
    local border=Outline(button)
    button.gambleStyleBorder=border
    local function update()
        border.UpdateStyle()
    end
    button:HookScript("OnEnable",update); button:HookScript("OnDisable",update); update()
end
function Style:SetBetActive(button,active)
    if not button then return end
    button.gambleBetActive=active==true
    if button.gambleStyleBorder then button.gambleStyleBorder.UpdateStyle() end
end
function Style:Row(row)
    if row.gambleRowStyled then return end
    row.gambleRowStyled=true
    if row.SetBackdrop then row:SetBackdrop(nil) end
    Outline(row)
end
-- Friends-list palette is confined to the main window and wager overview.
function Style:Window(frame)
    local function clearBackground(owner)
        if not owner then return end
        if owner.GetRegions then
            for _,region in ipairs({owner:GetRegions()}) do
                if region.GetObjectType and region:GetObjectType()=="Texture" and region.GetDrawLayer and region:GetDrawLayer()=="BACKGROUND" then region:Hide() end
            end
        end
        for _,key in ipairs({"Bg","bg","Background","background","InsetBg"}) do
            local region=owner[key]
            if (type(region)=="table" or type(region)=="userdata") and region.SetColorTexture then region:SetColorTexture(0,0,0,1) end
        end
    end
    clearBackground(frame);clearBackground(frame.Inset)
    if not frame.gambleBlackBackground then
        frame.gambleBlackBackground=frame:CreateTexture(nil,"BACKGROUND",nil,-7)
        frame.gambleBlackBackground:SetPoint("TOPLEFT",1,-1)
        frame.gambleBlackBackground:SetPoint("BOTTOMRIGHT",-1,1)
    end
    frame.gambleBlackBackground:SetColorTexture(0,0,0,1)
end
function Style:BetCard(card,active)
    local hover=card.gambleHovered==true
    card:SetBackdropColor(hover and .035 or (active and .018 or .04),hover and .105 or (active and .085 or .04),hover and .14 or (active and .135 or .04),1)
    card:SetBackdropBorderColor(hover and .55 or (active and .06 or .16),hover and .52 or (active and .18 or .16),hover and .22 or (active and .25 or .16),1)
    if card.title then card.title:SetTextColor(active and .51 or .5,active and .77 or .52,active and 1 or .54) end
    if card.context then card.context:SetTextColor(active and .75 or .48,active and .8 or .5,active and .85 or .52) end
    if card.pick then card.pick:SetTextColor(active and .75 or .48,active and .8 or .5,active and .85 or .52) end
end
function Style:BetNavigation(main,creating,hasLiveBet)
    main.runningBetsTab:SetBackdropColor(.09,.055,.022,1)
    main.runningBetsTab:SetBackdropBorderColor(.3,.23,.13,1)
    main.runningBetsTab:GetFontString():SetTextColor(.56,.56,.56)
    if main.RefreshSideSelection then main:RefreshSideSelection() end
end
function Style:WatchInteractions(frame)
    if frame.gambleInteractionHooked then return end
    frame.gambleInteractionHooked=true
    local function dismiss(owner)
        if GambleBankSecurity and GambleBankSecurity.DismissForInteraction then GambleBankSecurity:DismissForInteraction(owner) end
    end
    if frame.HookScript then
        for _,event in ipairs({"OnMouseDown","OnMouseWheel"}) do
            if not frame.HasScript or frame:HasScript(event) then frame:HookScript(event,dismiss) end
        end
        if frame.GetObjectType and frame:GetObjectType()=="EditBox" then
            frame:HookScript("OnTextChanged",function(owner,userInput) if userInput then dismiss(owner) end end)
        end
    end
    if frame.GetChildren then for _,child in ipairs({frame:GetChildren()}) do self:WatchInteractions(child) end end
end
function Style:ApplyWindowLayer(frame,level)
    self.layeredWindows=self.layeredWindows or {}
    self.layeredWindows[frame]=level or 100
    local trading=self.tradeLayerActive
    if trading==nil then trading=TradeFrame and TradeFrame:IsShown() end
    local strata="FULLSCREEN_DIALOG"
    if trading then
        local below={BACKGROUND="BACKGROUND",LOW="BACKGROUND",MEDIUM="LOW",HIGH="MEDIUM",DIALOG="HIGH",FULLSCREEN="DIALOG",FULLSCREEN_DIALOG="FULLSCREEN",TOOLTIP="FULLSCREEN_DIALOG"}
        local tradeStrata=TradeFrame and TradeFrame.GetFrameStrata and TradeFrame:GetFrameStrata() or "DIALOG"
        strata=below[tradeStrata] or "HIGH"
    end
    frame:SetFrameStrata(strata);frame:SetFrameLevel(level or 100)
end
function Style:RefreshTradeLayers(trading)
    self.tradeLayerActive=trading
    for frame,level in pairs(self.layeredWindows or {}) do self:ApplyWindowLayer(frame,level) end
end
local tradeLayers=NativeCreateFrame("Frame")
tradeLayers:RegisterEvent("TRADE_SHOW");tradeLayers:RegisterEvent("TRADE_CLOSED")
tradeLayers:SetScript("OnEvent",function(_,event) Style:RefreshTradeLayers(event=="TRADE_SHOW") end)
Style.tradeLayerFrame=tradeLayers
function Style.CreateFrame(kind,name,parent,template,...)
    local frame=NativeCreateFrame(kind,name,parent,template,...)
    if kind=="Frame" and name and name:match("^Gamble") and (parent==UIParent or (template and template:find("BasicFrameTemplate",1,true))) then
        local function foreground()
            Style:ApplyWindowLayer(frame,100)
        end
        foreground();frame:HookScript("OnShow",foreground)
        UISpecialFrames=UISpecialFrames or {}
        local registered=false;for _,existing in ipairs(UISpecialFrames) do if existing==name then registered=true;break end end
        if not registered then UISpecialFrames[#UISpecialFrames+1]=name end
    end
    if kind=="Button" and template and template:find("UIPanelButtonTemplate",1,true) then Style:Button(frame) end
    Style:WatchInteractions(frame)
    return frame
end
-- Keep this addon's confirmation dialogs above its foreground windows.
if hooksecurefunc and StaticPopup_Show then
    hooksecurefunc("StaticPopup_Show",function(which)
        if type(which)~="string" or not which:match("^GAMBLE") then return end
        for index=1,(STATICPOPUP_NUMDIALOGS or 4) do
            local popup=_G["StaticPopup"..index]
            if popup and popup.which==which then Style:ApplyWindowLayer(popup,1000) end
        end
    end)
end
