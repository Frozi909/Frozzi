-- =========================================================
-- Universal v5.6 — Delta Mobile | Fling + Fly Coexist
-- =========================================================
local g = getgenv or (function() return _G end)
if g().UV5 then return end
g().UV5 = true

local plrs = game:GetService("Players")
local run = game:GetService("RunService")
local uis = game:GetService("UserInputService")
local lp = plrs.LocalPlayer

local C = {esp=false, fly=false, noclip=false, fling=false, antifling=false, strafe=false}
local FLY_SPEED = 50
local PURPLE = Color3.fromRGB(180,50,255)
local GREEN = Color3.fromRGB(0,220,100)
local GRAY = Color3.fromRGB(60,60,80)
local IMG = "rbxassetid://124072245683687"

local espT = {}
local flyConn, ncConn, flConn, afConn, stConn
local bv, bg
local savedPos, savedRot
local strafeCenter, strafeSide = nil, 1
local stActive = true
local guiOpen = false
local flyDir = {w=false, a=false, s=false, d=false}
local flyBtns = nil

local function espLoop()
    if not C.esp then return end
    local lc = lp.Character
    local lr = lc and lc:FindFirstChild("HumanoidRootPart")
    if not lr then return end
    for _,p in ipairs(plrs:GetPlayers()) do
        if p~=lp then
            local ch = p.Character
            local rt = ch and ch:FindFirstChild("HumanoidRootPart")
            local hm = ch and ch:FindFirstChild("Humanoid")
            if ch and rt and hm and hm.Health>0 then
                if (rt.Position-lr.Position).Magnitude<=1000 then
                    if not espT[p] or not espT[p].Parent then
                        local h = Instance.new("Highlight")
                        h.Name="UV5_ESP"
                        h.Adornee=ch
                        h.FillColor=PURPLE
                        h.FillTransparency=0.55
                        h.OutlineColor=PURPLE
                        h.OutlineTransparency=0
                        h.DepthMode=Enum.HighlightDepthMode.AlwaysOnTop
                        h.Parent=ch
                        espT[p]=h
                    end
                elseif espT[p] then espT[p]:Destroy(); espT[p]=nil end
            elseif espT[p] then espT[p]:Destroy(); espT[p]=nil end
        end
    end
end

local function flyStart()
    local ch = lp.Character
    if not ch then return end
    local root = ch:FindFirstChild("HumanoidRootPart")
    local hum = ch:FindFirstChildOfClass("Humanoid")
    if not root or not hum then return end
    hum.PlatformStand = true
    bv = Instance.new("BodyVelocity")
    bv.MaxForce = Vector3.new(1e5,1e5,1e5)
    bv.Velocity = Vector3.zero
    bv.Parent = root
    bg = Instance.new("BodyGyro")
    bg.MaxTorque = Vector3.new(1e5,1e5,1e5)
    bg.P = 1e4
    bg.CFrame = root.CFrame
    bg.Parent = root
    flyConn = run.RenderStepped:Connect(function()
        if not C.fly or not bv or not bg then return end
        local cam = workspace.CurrentCamera
        if not cam then return end
        bg.CFrame = cam.CFrame
        local dir = Vector3.zero
        if flyDir.w then dir = dir + cam.CFrame.LookVector end
        if flyDir.s then dir = dir - cam.CFrame.LookVector end
        if flyDir.a then dir = dir - cam.CFrame.RightVector end
        if flyDir.d then dir = dir + cam.CFrame.RightVector end
        bv.Velocity = dir.Magnitude>0.01 and dir.Unit*FLY_SPEED or Vector3.zero
    end)
end

local function flyStop()
    if flyConn then flyConn:Disconnect(); flyConn=nil end
    if bv then bv:Destroy(); bv=nil end
    if bg then bg:Destroy(); bg=nil end
    local ch = lp.Character
    if ch then
        local hum = ch:FindFirstChildOfClass("Humanoid")
        if hum then
            hum.PlatformStand = false
            pcall(function() hum:ChangeState(Enum.HumanoidStateType.GettingUp) end)
        end
    end
    flyDir = {w=false, a=false, s=false, d=false}
    if flyBtns then flyBtns.Visible = false end
end

local function ncStart()
    ncConn = run.Stepped:Connect(function()
        if not C.noclip then return end
        local ch = lp.Character
        if not ch then return end
        local hrp = ch:FindFirstChild("HumanoidRootPart")
        if not hrp then return end
        local ray = Ray.new(hrp.Position, Vector3.new(0,-3,0))
        local hit = workspace:FindPartOnRay(ray, ch)
        for _,p in ipairs(ch:GetDescendants()) do
            if p:IsA("BasePart") then p.CanCollide = (hit and p==hit) end
        end
    end)
end

local function ncStop()
    if ncConn then ncConn:Disconnect(); ncConn=nil end
    local ch = lp.Character
    if ch then
        for _,p in ipairs(ch:GetDescendants()) do
            if p:IsA("BasePart") then p.CanCollide=true end
        end
    end
end

local function flStart()
    local ch = lp.Character
    if not ch then return end
    local hrp = ch:FindFirstChild("HumanoidRootPart")
    if not hrp then return end
    savedPos = hrp.Position
    savedRot = hrp.CFrame.LookVector
    
    for _,p in ipairs(ch:GetDescendants()) do
        if p:IsA("BasePart") then p.CanCollide=false end
    end
    
    -- спин только по Y, не конфликтует с флаем
    local spin = Instance.new("BodyAngularVelocity")
    spin.AngularVelocity = Vector3.new(0, 50000, 0)
    spin.MaxTorque = Vector3.new(0, 1e9, 0)
    spin.Parent = hrp
    
    -- держим позицию только если флай ВЫКЛЮЧЕН
    local hold = nil
    if not C.fly then
        hold = Instance.new("BodyPosition")
        hold.Position = savedPos
        hold.MaxForce = Vector3.new(1e9, 1e9, 1e9)
        hold.P = 1e5
        hold.Parent = hrp
    end
    
    flConn = run.Heartbeat:Connect(function()
        if not C.fling then return end
        local c = lp.Character
        if not c then return end
        local r = c:FindFirstChild("HumanoidRootPart")
        if not r then return end
        
        -- обнуляем линейную скорость только если флай выключен
        if not C.fly then
            r.AssemblyLinearVelocity = Vector3.zero
        end
        
        for _,p in ipairs(plrs:GetPlayers()) do
            if p~=lp then
                local ec = p.Character
                if ec then
                    local er = ec:FindFirstChild("HumanoidRootPart")
                    if er and (er.Position-r.Position).Magnitude<=8 then
                        er.AssemblyLinearVelocity = Vector3.new(0,1500,0)
                        local es = Instance.new("BodyAngularVelocity")
                        es.AngularVelocity = Vector3.new(999999,999999,999999)
                        es.MaxTorque = Vector3.new(1e9,1e9,1e9)
                        es.Parent = er
                        task.delay(1.5, function() if es and es.Parent then es:Destroy() end end)
                    end
                end
            end
        end
    end)
end

local function flStop()
    if flConn then flConn:Disconnect(); flConn=nil end
    local ch = lp.Character
    if ch then
        local hrp = ch:FindFirstChild("HumanoidRootPart")
        local hm = ch:FindFirstChild("Humanoid")
        if hrp then
            hrp.AssemblyAngularVelocity = Vector3.zero
            -- не трогаем линейную скорость если флай включен
            if not C.fly then
                hrp.AssemblyLinearVelocity = Vector3.zero
            end
            -- удаляем только BodyAngularVelocity и BodyPosition от флинга
            for _,v in ipairs(hrp:GetChildren()) do
                if v:IsA("BodyAngularVelocity") or v:IsA("BodyPosition") then
                    -- не трогаем BodyVelocity и BodyGyro от флая
                    if not (v:IsA("BodyVelocity") or v:IsA("BodyGyro")) or not C.fly then
                        v:Destroy()
                    end
                end
            end
            -- возвращаем позицию только если флай выключен
            if not C.fly and savedPos then
                hrp.CFrame = CFrame.new(savedPos, savedPos+(savedRot or Vector3.new(0,0,-1)))
            end
        end
        for _,p in ipairs(ch:GetDescendants()) do
            if p:IsA("BasePart") then p.CanCollide=true end
        end
        if hm and not C.fly then
            pcall(function()
                hm:SetStateEnabled(Enum.HumanoidStateType.FallingDown,true)
                hm:SetStateEnabled(Enum.HumanoidStateType.Ragdoll,true)
                hm:ChangeState(Enum.HumanoidStateType.GettingUp)
            end)
        end
    end
end

local function afStart()
    afConn = run.Heartbeat:Connect(function()
        if not C.antifling then return end
        local ch = lp.Character
        if not ch then return end
        local hrp = ch:FindFirstChild("HumanoidRootPart")
        if not hrp then return end
        if hrp.AssemblyAngularVelocity.Magnitude>100 or hrp.AssemblyLinearVelocity.Magnitude>500 then
            hrp.AssemblyAngularVelocity = Vector3.zero
            hrp.AssemblyLinearVelocity = Vector3.zero
            for _,p in ipairs(ch:GetDescendants()) do
                if p:IsA("BasePart") then p.CanCollide=false end
            end
        end
    end)
end

local function afStop()
    if afConn then afConn:Disconnect(); afConn=nil end
end

local function stStart()
    local ch = lp.Character
    if not ch then return end
    local hrp = ch:FindFirstChild("HumanoidRootPart")
    local hm = ch:FindFirstChild("Humanoid")
    if not hrp or not hm then return end
    strafeCenter = hrp.Position
    hm.WalkSpeed = 50
    strafeSide = 1
    stActive = true
    stConn = run.RenderStepped:Connect(function()
        if not C.strafe or not stActive then return end
        local c = lp.Character
        if not c then return end
        local r = c:FindFirstChild("HumanoidRootPart")
        if not r then return end
        local cam = workspace.CurrentCamera
        local right = cam.CFrame.RightVector
        local offset = right * 3 * strafeSide
        local target = strafeCenter + offset
        r.CFrame = CFrame.lookAt(
            Vector3.new(target.X, r.Position.Y, target.Z),
            Vector3.new(target.X + right.X*strafeSide, r.Position.Y, target.Z + right.Z*strafeSide)
        )
        strafeSide = -strafeSide
        stActive = false
        task.delay(0.05, function() stActive = true end)
    end)
end

local function stStop()
    if stConn then stConn:Disconnect(); stConn=nil end
    local ch = lp.Character
    if ch then
        local hm = ch:FindFirstChild("Humanoid")
        if hm then hm.WalkSpeed=16 end
    end
    strafeCenter = nil
end

local starts = {esp=function() end, fly=flyStart, noclip=ncStart, fling=flStart, antifling=afStart, strafe=stStart}
local stops = {
    esp=function() for _,v in pairs(espT) do if v and v.Parent then v:Destroy() end end espT={} end,
    fly=flyStop, noclip=ncStop, fling=flStop, antifling=afStop, strafe=stStop
}
local labels = {esp="ESP", fly="FLY", noclip="NOCLIP", fling="FLING", antifling="ANTI-FLING", strafe="STRAFE"}
local btns = {}

local function refresh(k)
    local b = btns[k]
    if not b then return end
    local on = C[k]
    b.Text = labels[k]..": "..(on and "ON" or "OFF")
    b.BackgroundColor3 = on and GREEN or GRAY
end

local function toggle(k)
    C[k] = not C[k]
    if C[k] then starts[k]() else stops[k]() end
    refresh(k)
    if k=="fly" and flyBtns then flyBtns.Visible = C.fly end
end

-- ===== GUI =====
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "UV5_GUI"
screenGui.ResetOnSpawn = false
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.Parent = game:GetService("CoreGui")

local icon = Instance.new("ImageButton")
icon.Size = UDim2.new(0,56,0,56)
icon.Position = UDim2.new(0,20,0,200)
icon.BackgroundColor3 = Color3.fromRGB(25,25,40)
icon.Image = IMG
icon.ScaleType = Enum.ScaleType.Fit
icon.Active = true
icon.Parent = screenGui
Instance.new("UICorner",icon).CornerRadius = UDim.new(0,14)
local iconStroke = Instance.new("UIStroke",icon)
iconStroke.Color = PURPLE
iconStroke.Thickness = 3
iconStroke.Transparency = 0.1

local menu = Instance.new("Frame")
menu.Size = UDim2.new(0,180,0,295)
menu.Position = UDim2.new(0,90,0,200)
menu.BackgroundColor3 = Color3.fromRGB(20,20,35)
menu.BackgroundTransparency = 0.4
menu.Visible = false
menu.Active = true
menu.Parent = screenGui
Instance.new("UICorner",menu).CornerRadius = UDim.new(0,12)
local menuStroke = Instance.new("UIStroke",menu)
menuStroke.Color = PURPLE
menuStroke.Thickness = 3
menuStroke.Transparency = 0.1

local menuBg = Instance.new("ImageLabel",menu)
menuBg.Size = UDim2.new(1,0,1,0)
menuBg.BackgroundTransparency = 1
menuBg.Image = IMG
menuBg.ImageTransparency = 0.75
menuBg.ScaleType = Enum.ScaleType.Crop
menuBg.ZIndex = 0
Instance.new("UICorner",menuBg).CornerRadius = UDim.new(0,12)

local frTopLeft = Instance.new("TextLabel",menu)
frTopLeft.Size = UDim2.new(0,40,0,18)
frTopLeft.Position = UDim2.new(0,4,0,2)
frTopLeft.BackgroundTransparency = 1
frTopLeft.Text = "#Fr"
frTopLeft.TextColor3 = PURPLE
frTopLeft.Font = Enum.Font.GothamBold
frTopLeft.TextSize = 11
frTopLeft.ZIndex = 3

local frTopRight = Instance.new("TextLabel",menu)
frTopRight.Size = UDim2.new(0,40,0,18)
frTopRight.Position = UDim2.new(1,-44,0,2)
frTopRight.BackgroundTransparency = 1
frTopRight.Text = "#Fr"
frTopRight.TextColor3 = PURPLE
frTopRight.Font = Enum.Font.GothamBold
frTopRight.TextSize = 11
frTopRight.ZIndex = 3

local content = Instance.new("Frame",menu)
content.Size = UDim2.new(1,0,1,0)
content.BackgroundTransparency = 1
content.ZIndex = 2
local layout = Instance.new("UIListLayout",content)
layout.Padding = UDim.new(0,5)
layout.SortOrder = Enum.SortOrder.LayoutOrder

local title = Instance.new("TextLabel",content)
title.Size = UDim2.new(1,0,0,30)
title.BackgroundTransparency = 1
title.Text = "UV5 MOBILE"
title.TextColor3 = PURPLE
title.Font = Enum.Font.GothamBold
title.TextSize = 16
title.LayoutOrder = 1
title.Parent = content

local function mkBtn(txt,ord)
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(1,-10,0,28)
    b.BackgroundColor3 = GRAY
    b.Text = txt
    b.TextColor3 = Color3.new(1,1,1)
    b.Font = Enum.Font.GothamBold
    b.TextSize = 12
    b.LayoutOrder = ord
    b.Parent = content
    Instance.new("UICorner",b).CornerRadius = UDim.new(0,7)
    return b
end

local ord = 2
for _,k in ipairs({"esp","fly","noclip","fling","antifling","strafe"}) do
    local b = mkBtn(labels[k]..": OFF", ord)
    btns[k] = b
    b.MouseButton1Click:Connect(function() toggle(k) end)
    ord = ord + 1
end

-- ===== 4 FLY BUTTONS =====
flyBtns = Instance.new("Frame")
flyBtns.Size = UDim2.new(0,180,0,180)
flyBtns.Position = UDim2.new(0.04, 0, 0.55, 0)
flyBtns.BackgroundTransparency = 1
flyBtns.Visible = false
flyBtns.ZIndex = 100
flyBtns.Parent = screenGui

local function mkFlyBtn(txt, pos, key, color)
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(0,54,0,54)
    b.Position = pos
    b.BackgroundColor3 = color
    b.BackgroundTransparency = 0.45
    b.Text = txt
    b.TextColor3 = Color3.new(1,1,1)
    b.Font = Enum.Font.GothamBold
    b.TextSize = 20
    b.ZIndex = 100
    b.Parent = flyBtns
    Instance.new("UICorner",b).CornerRadius = UDim.new(0,10)
    local s = Instance.new("UIStroke",b)
    s.Color = color
    s.Thickness = 2
    s.Transparency = 0.2
    
    b.InputBegan:Connect(function(inp)
        if inp.UserInputType==Enum.UserInputType.Touch or inp.UserInputType==Enum.UserInputType.MouseButton1 then
            flyDir[key] = true
            b.BackgroundTransparency = 0.15
        end
    end)
    b.InputEnded:Connect(function(inp)
        if inp.UserInputType==Enum.UserInputType.Touch or inp.UserInputType==Enum.UserInputType.MouseButton1 then
            flyDir[key] = false
            b.BackgroundTransparency = 0.45
        end
    end)
end

mkFlyBtn("W", UDim2.new(0,63,0,0), "w", Color3.fromRGB(255,50,50))
mkFlyBtn("A", UDim2.new(0,0,0,63), "a", Color3.fromRGB(50,255,50))
mkFlyBtn("S", UDim2.new(0,63,0,126), "s", Color3.fromRGB(50,100,255))
mkFlyBtn("D", UDim2.new(0,126,0,63), "d", Color3.fromRGB(255,255,50))

-- ===== ICON DRAG & TAP =====
local isDragging, tapStartPos, dragStart, startPos = false, nil, nil, nil

icon.InputBegan:Connect(function(inp)
    if inp.UserInputType==Enum.UserInputType.Touch or inp.UserInputType==Enum.UserInputType.MouseButton1 then
        tapStartPos = inp.Position
        isDragging = false
        dragStart = inp.Position
        startPos = icon.Position
    end
end)

icon.InputChanged:Connect(function(inp)
    if (inp.UserInputType==Enum.UserInputType.Touch or inp.UserInputType==Enum.UserInputType.MouseMovement) and tapStartPos then
        if (inp.Position - tapStartPos).Magnitude > 10 then isDragging = true end
        if isDragging then
            local delta = inp.Position - dragStart
            icon.Position = UDim2.new(0, startPos.X.Offset+delta.X, 0, startPos.Y.Offset+delta.Y)
            menu.Position = UDim2.new(0, startPos.X.Offset+delta.X+70, 0, startPos.Y.Offset+delta.Y)
        end
    end
end)

icon.InputEnded:Connect(function(inp)
    if inp.UserInputType==Enum.UserInputType.Touch or inp.UserInputType==Enum.UserInputType.MouseButton1 then
        if not isDragging then
            guiOpen = not guiOpen
            menu.Visible = guiOpen
        end
        tapStartPos, isDragging = nil, false
    end
end)

run.Stepped:Connect(function() if C.esp then espLoop() end end)

lp.CharacterAdded:Connect(function()
    for _,k in ipairs({"esp","fly","noclip","fling","antifling","strafe"}) do
        if C[k] then C[k]=false; stops[k](); refresh(k) end
    end
    espT, strafeCenter = {}, nil
end)

print("uv5.6 loaded. fling + fly coexist.")
