-- =========================================================
-- Universal Mobile GUI v3 — Delta Optimized
-- Icon + Draggable Menu + Full Feature Set
-- =========================================================
if getgenv().UniversalLoaded then
    if getgenv().UniversalGUI then getgenv().UniversalGUI:Destroy() end
end
getgenv().UniversalLoaded = true

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local LocalPlayer = Players.LocalPlayer

local Config = {
    ESP = false, Fly = false, NoClip = false, FlingMode = false,
    AntiFling = false, DesyncMode = false, StrafeMode = false,
    FlySpeed = 80, FlySmoothness = 10, ESPDistance = 1000,
    DesyncSpeed = 1.5, DesyncWidth = 1.0, StrafeSpeed = 45,
}

local IMAGE_ID = "rbxassetid://124072245683687"
local PURPLE = Color3.fromRGB(180, 50, 255)
local GREEN_ON = Color3.fromRGB(0, 200, 100)
local GRAY_OFF = Color3.fromRGB(70, 70, 90)

local espObjects = {}
local antiGrav, currentVelocity
local flyUp, flyDown = false, false
local flyTrack, idleTrack, flyConn, animState
local FlyAnimId = "rbxassetid://111398868"
local IdleAnimId = "rbxassetid://507766642"
local savedPosition, savedRotation, flingSpin, flingConn
local antiFlingConn
local desyncTime, desyncConn
local strafeConn
local btnRefs = {}
local menuOpen = false

-- ===== ANIMATION =====
local function loadAnim(animator, animId, priority)
    local success, anim = pcall(function()
        local a = Instance.new("Animation")
        a.AnimationId = animId
        return animator:LoadAnimation(a)
    end)
    if success and anim then
        anim.Priority = priority
        return anim
    end
    return nil
end

local function setAnimState(state)
    if state == animState then return end
    animState = state
    if flyTrack and flyTrack.IsPlaying then flyTrack:Stop(0.2) end
    if idleTrack and idleTrack.IsPlaying then idleTrack:Stop(0.2) end
    if state == "fly" and flyTrack then flyTrack:Play(0.2)
    elseif state == "idle" and idleTrack then idleTrack:Play(0.2) end
end

-- ===== ESP =====
local function clearESP()
    for _, obj in pairs(espObjects) do
        if obj and obj.Parent then obj:Destroy() end
    end
    espObjects = {}
end

local frameCount = 0
local function updateESP()
    if not Config.ESP then return end
    frameCount = frameCount + 1
    if frameCount % 3 ~= 0 then return end

    local lpChar = LocalPlayer.Character
    local lpRoot = lpChar and lpChar:FindFirstChild("HumanoidRootPart")
    if not lpRoot then return end

    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer then
            local char = plr.Character
            local root = char and char:FindFirstChild("HumanoidRootPart")
            local hum = char and char:FindFirstChild("Humanoid")
            if char and root and hum and hum.Health > 0 then
                local inRange = (root.Position - lpRoot.Position).Magnitude <= Config.ESPDistance
                if inRange then
                    if not espObjects[plr] or not espObjects[plr].Parent then
                        local hl = Instance.new("Highlight")
                        hl.Name = "Universal_ESP"
                        hl.Adornee = char
                        hl.FillColor = PURPLE
                        hl.FillTransparency = 0.6
                        hl.OutlineColor = PURPLE
                        hl.OutlineTransparency = 0
                        hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
                        hl.Parent = char
                        espObjects[plr] = hl
                    end
                elseif espObjects[plr] then
                    espObjects[plr]:Destroy()
                    espObjects[plr] = nil
                end
            elseif espObjects[plr] then
                espObjects[plr]:Destroy()
                espObjects[plr] = nil
            end
        end
    end
end

-- ===== FLY =====
local function startFly()
    local char = LocalPlayer.Character
    if not char then return end
    local hrp = char:FindFirstChild("HumanoidRootPart")
    local hum = char:FindFirstChild("Humanoid")
    if not hrp or not hum then return end

    hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
    hum:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)
    hum:ChangeState(Enum.HumanoidStateType.Running)
    hrp.AssemblyLinearVelocity = Vector3.zero

    antiGrav = Instance.new("BodyForce")
    antiGrav.Force = Vector3.new(0, workspace.Gravity * hrp.AssemblyMass, 0)
    antiGrav.Parent = hrp
    currentVelocity = Vector3.zero
    flyUp, flyDown = false, false

    local animator = hum:FindFirstChildOfClass("Animator")
    if animator then
        flyTrack = loadAnim(animator, FlyAnimId, Enum.AnimationPriority.Action4)
        idleTrack = loadAnim(animator, IdleAnimId, Enum.AnimationPriority.Action4)
    end
    animState = "idle"
    if idleTrack then idleTrack:Play(0.2) end

    flyConn = RunService.RenderStepped:Connect(function(dt)
        if not Config.Fly or not antiGrav then return end
        local c = LocalPlayer.Character
        if not c then return end
        local root = c:FindFirstChild("HumanoidRootPart")
        local h = c:FindFirstChild("Humanoid")
        if not root or not h then return end

        root.AssemblyLinearVelocity = Vector3.zero
        antiGrav.Force = Vector3.new(0, workspace.Gravity * root.AssemblyMass, 0)

        local targetVel = Vector3.zero
        local md = h.MoveDirection
        if md.Magnitude > 0.01 then
            targetVel = targetVel + md * Config.FlySpeed
        end
        local vert = (flyUp and 1 or 0) + (flyDown and -1 or 0)
        if vert ~= 0 then
            targetVel = targetVel + Vector3.new(0, vert * Config.FlySpeed, 0)
        end

        if targetVel.Magnitude > 0.1 then setAnimState("fly") else setAnimState("idle") end
        currentVelocity = currentVelocity:Lerp(targetVel, math.clamp(Config.FlySmoothness * dt, 0, 1))
        root.CFrame = root.CFrame + (currentVelocity * dt)
    end)
end

local function stopFly()
    if flyConn then flyConn:Disconnect() flyConn = nil end
    if antiGrav then antiGrav:Destroy() antiGrav = nil end
    if flyTrack and flyTrack.IsPlaying then flyTrack:Stop(0.3) end
    if idleTrack and idleTrack.IsPlaying then idleTrack:Stop(0.3) end
    flyTrack, idleTrack = nil, nil
    currentVelocity = Vector3.zero
    animState = "none"
    flyUp, flyDown = false, false

    local char = LocalPlayer.Character
    if char then
        local hum = char:FindFirstChild("Humanoid")
        if hum then
            hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, true)
            hum:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, true)
            hum:ChangeState(Enum.HumanoidStateType.GettingUp)
            hum.WalkSpeed = 16
        end
    end
end

-- ===== FLING =====
local function startFling()
    local char = LocalPlayer.Character
    if not char then return end
    local hrp = char:FindFirstChild("HumanoidRootPart")
    if not hrp then return end

    savedPosition = hrp.Position
    savedRotation = hrp.CFrame.LookVector

    if flingSpin then flingSpin:Destroy() end
    flingSpin = Instance.new("BodyAngularVelocity")
    flingSpin.AngularVelocity = Vector3.new(999999, 999999, 999999)
    flingSpin.MaxTorque = Vector3.new(1e9, 1e9, 1e9)
    flingSpin.Parent = hrp

    for _, part in ipairs(char:GetDescendants()) do
        if part:IsA("BasePart") then part.CanCollide = false end
    end

    if flingConn then flingConn:Disconnect() end
    flingConn = RunService.Heartbeat:Connect(function()
        if not Config.FlingMode then return end
        local c = LocalPlayer.Character
        if not c then return end
        local root = c:FindFirstChild("HumanoidRootPart")
        if not root then return end

        for _, plr in ipairs(Players:GetPlayers()) do
            if plr ~= LocalPlayer then
                local eChar = plr.Character
                if eChar then
                    local eRoot = eChar:FindFirstChild("HumanoidRootPart")
                    if eRoot and (eRoot.Position - root.Position).Magnitude <= 5 then
                        eRoot.AssemblyLinearVelocity = Vector3.new(0, 1000, 0)
                        local eSpin = Instance.new("BodyAngularVelocity")
                        eSpin.AngularVelocity = Vector3.new(999999, 999999, 999999)
                        eSpin.MaxTorque = Vector3.new(1e9, 1e9, 1e9)
                        eSpin.Parent = eRoot
                        task.delay(2, function() if eSpin and eSpin.Parent then eSpin:Destroy() end end)
                    end
                end
            end
        end
    end)
end

local function stopFling()
    if flingConn then flingConn:Disconnect() flingConn = nil end
    if flingSpin then flingSpin:Destroy() flingSpin = nil end

    local char = LocalPlayer.Character
    if char then
        local hrp = char:FindFirstChild("HumanoidRootPart")
        local hum = char:FindFirstChild("Humanoid")
        if hrp then
            hrp.AssemblyAngularVelocity = Vector3.zero
            hrp.AssemblyLinearVelocity = Vector3.zero
        end
        task.wait(0.25)
        if savedPosition and hrp and hrp.Parent then
            hrp.AssemblyAngularVelocity = Vector3.zero
            hrp.AssemblyLinearVelocity = Vector3.zero
            hrp.CFrame = CFrame.new(savedPosition, savedPosition + (savedRotation or Vector3.new(0,0,-1)))
        end
        for _, part in ipairs(char:GetDescendants()) do
            if part:IsA("BasePart") then part.CanCollide = true end
        end
        if hum then
            hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, true)
            hum:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, true)
            hum:ChangeState(Enum.HumanoidStateType.GettingUp)
        end
    end
end

-- ===== ANTI-FLING =====
local function startAntiFling()
    if antiFlingConn then antiFlingConn:Disconnect() end
    antiFlingConn = RunService.Heartbeat:Connect(function()
        if not Config.AntiFling then return end
        for _, plr in ipairs(Players:GetPlayers()) do
            if plr ~= LocalPlayer then
                local char = plr.Character
                if char then
                    local hrp = char:FindFirstChild("HumanoidRootPart")
                    if hrp then
                        if hrp.AssemblyAngularVelocity.Magnitude > 100 or hrp.AssemblyLinearVelocity.Magnitude > 500 then
                            for _, part in ipairs(char:GetDescendants()) do
                                if part:IsA("BasePart") then part.CanCollide = false end
                            end
                            hrp.AssemblyAngularVelocity = Vector3.zero
                            hrp.AssemblyLinearVelocity = Vector3.zero
                        end
                    end
                end
            end
        end
    end)
end

local function stopAntiFling()
    if antiFlingConn then antiFlingConn:Disconnect() antiFlingConn = nil end
end

-- ===== DESYNC =====
local function startDesync()
    desyncTime = 0
    if desyncConn then desyncConn:Disconnect() end
    desyncConn = RunService.Heartbeat:Connect(function(dt)
        if not Config.DesyncMode then return end
        local c = LocalPlayer.Character
        if not c then return end
        local root = c:FindFirstChild("HumanoidRootPart")
        if not root then return end
        desyncTime = desyncTime + dt
        local sway = math.sin(desyncTime * Config.DesyncSpeed * math.pi) * Config.DesyncWidth
        local cam = workspace.CurrentCamera
        local right = cam.CFrame.RightVector
        local targetVel = right * sway * 10
        root.AssemblyLinearVelocity = Vector3.new(targetVel.X, root.AssemblyLinearVelocity.Y, targetVel.Z)
    end)
end

local function stopDesync()
    if desyncConn then desyncConn:Disconnect() desyncConn = nil end
    desyncTime = 0
end

-- ===== STRAFE =====
local function startStrafe()
    local char = LocalPlayer.Character
    if not char then return end
    local hum = char:FindFirstChild("Humanoid")
    if not hum then return end
    hum.WalkSpeed = Config.StrafeSpeed
    if strafeConn then strafeConn:Disconnect() end
    strafeConn = RunService.RenderStepped:Connect(function()
        if not Config.StrafeMode then return end
        local c = LocalPlayer.Character
        if not c then return end
        local h = c:FindFirstChild("Humanoid")
        local root = c:FindFirstChild("HumanoidRootPart")
        if not h or not root then return end
        local moveDir = h.MoveDirection
        if moveDir.Magnitude > 0.1 then
            local cam = workspace.CurrentCamera
            local right = cam.CFrame.RightVector
            local sideDir = right * (moveDir.X > 0 and 1 or -1)
            if math.abs(moveDir.X) > 0.5 then
                root.CFrame = CFrame.lookAt(root.Position, root.Position + sideDir)
            end
        end
    end)
end

local function stopStrafe()
    if strafeConn then strafeConn:Disconnect() strafeConn = nil end
    local char = LocalPlayer.Character
    if char then
        local hum = char:FindFirstChild("Humanoid")
        if hum then hum.WalkSpeed = 16 end
    end
end

-- ===== TOGGLE LOGIC =====
local Labels = {
    ESP = "ESP", Fly = "Fly", NoClip = "NoClip", FlingMode = "Fling",
    AntiFling = "AntiFling", DesyncMode = "Desync", StrafeMode = "Strafe",
}
local StartFns = {
    ESP = function() end, Fly = startFly, NoClip = function() end,
    FlingMode = startFling, AntiFling = startAntiFling,
    DesyncMode = startDesync, StrafeMode = startStrafe,
}
local StopFns = {
    ESP = clearESP, Fly = stopFly, NoClip = function() end,
    FlingMode = stopFling, AntiFling = stopAntiFling,
    DesyncMode = stopDesync, StrafeMode = stopStrafe,
}

local function refreshBtn(key)
    local btn = btnRefs[key]
    if not btn then return end
    local on = Config[key]
    btn.Text = Labels[key] .. ": " .. (on and "ON" or "OFF")
    btn.BackgroundColor3 = on and GREEN_ON or GRAY_OFF
end

local function doToggle(key)
    Config[key] = not Config[key]
    if Config[key] then StartFns[key]() else StopFns[key]() end
    refreshBtn(key)
end

-- ===== GUI =====
local screenGui
local iconBtn
local menuFrame

local function createGUI()
    screenGui = Instance.new("ScreenGui")
    screenGui.Name = "UniversalGUI"
    screenGui.ResetOnSpawn = false
    screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    screenGui.Parent = game:GetService("CoreGui")
    getgenv().UniversalGUI = screenGui

    -- ICON BUTTON
    iconBtn = Instance.new("Frame")
    iconBtn.Size = UDim2.new(0, 56, 0, 56)
    iconBtn.Position = UDim2.new(0, 20, 0, 100)
    iconBtn.BackgroundColor3 = Color3.fromRGB(30, 30, 50)
    iconBtn.Active = true
    iconBtn.Parent = screenGui
    Instance.new("UICorner", iconBtn).CornerRadius = UDim.new(0, 12)

    local iconStroke = Instance.new("UIStroke", iconBtn)
    iconStroke.Color = PURPLE
    iconStroke.Thickness = 3
    iconStroke.Transparency = 0.2

    local iconImg = Instance.new("ImageLabel", iconBtn)
    iconImg.Size = UDim2.new(1, -8, 1, -8)
    iconImg.Position = UDim2.new(0, 4, 0, 4)
    iconImg.BackgroundTransparency = 1
    iconImg.Image = IMAGE_ID
    iconImg.ScaleType = Enum.ScaleType.Fit

    -- MENU
    menuFrame = Instance.new("Frame")
    menuFrame.Size = UDim2.new(0, 170, 0, 290)
    menuFrame.Position = UDim2.new(0, 90, 0, 100)
    menuFrame.BackgroundColor3 = Color3.fromRGB(20, 20, 35)
    menuFrame.BackgroundTransparency = 0.5
    menuFrame.Visible = false
    menuFrame.Active = true
    menuFrame.Parent = screenGui
    Instance.new("UICorner", menuFrame).CornerRadius = UDim.new(0, 12)

    local menuStroke = Instance.new("UIStroke", menuFrame)
    menuStroke.Color = PURPLE
    menuStroke.Thickness = 3
    menuStroke.Transparency = 0.2

    local menuBg = Instance.new("ImageLabel", menuFrame)
    menuBg.Size = UDim2.new(1, 0, 1, 0)
    menuBg.BackgroundTransparency = 1
    menuBg.Image = IMAGE_ID
    menuBg.ImageTransparency = 0.75
    menuBg.ScaleType = Enum.ScaleType.Crop
    menuBg.ZIndex = 0
    Instance.new("UICorner", menuBg).CornerRadius = UDim.new(0, 12)

    local layout = Instance.new("UIListLayout", menuFrame)
    layout.Padding = UDim.new(0, 5)
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Parent = menuFrame

    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, 0, 0, 28)
    title.BackgroundTransparency = 1
    title.Text = "UNIVERSAL"
    title.TextColor3 = Color3.fromRGB(255, 255, 255)
    title.Font = Enum.Font.GothamBold
    title.TextSize = 15
    title.LayoutOrder = 1
    title.ZIndex = 2
    title.Parent = menuFrame

    local function makeBtn(text, order)
        local btn = Instance.new("TextButton")
        btn.Size = UDim2.new(1, -10, 0, 26)
        btn.BackgroundColor3 = GRAY_OFF
        btn.Text = text
        btn.TextColor3 = Color3.new(1, 1, 1)
        btn.Font = Enum.Font.Gotham
        btn.TextSize = 12
        btn.LayoutOrder = order
        btn.ZIndex = 2
        btn.Parent = menuFrame
        Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)
        return btn
    end

    local order = 2
    for _, key in ipairs({"ESP", "Fly", "NoClip", "FlingMode", "AntiFling", "DesyncMode", "StrafeMode"}) do
        local btn = makeBtn(Labels[key] .. ": OFF", order)
        btnRefs[key] = btn
        btn.MouseButton1Click:Connect(function() doToggle(key) end)
        order = order + 1
    end

    -- FLY SPEED SLIDER
    local sliderFrame = Instance.new("Frame")
    sliderFrame.Size = UDim2.new(1, -10, 0, 40)
    sliderFrame.BackgroundColor3 = Color3.fromRGB(40, 40, 60)
    sliderFrame.LayoutOrder = order
    sliderFrame.ZIndex = 2
    sliderFrame.Parent = menuFrame
    Instance.new("UICorner", sliderFrame).CornerRadius = UDim.new(0, 6)

    local sliderLabel = Instance.new("TextLabel", sliderFrame)
    sliderLabel.Size = UDim2.new(1, 0, 0, 16)
    sliderLabel.Position = UDim2.new(0, 0, 0, 2)
    sliderLabel.BackgroundTransparency = 1
    sliderLabel.Text = "Fly Speed: 80"
    sliderLabel.TextColor3 = Color3.new(1, 1, 1)
    sliderLabel.Font = Enum.Font.Gotham
    sliderLabel.TextSize = 11

    local sliderBar = Instance.new("Frame", sliderFrame)
    sliderBar.Size = UDim2.new(1, -10, 0, 8)
    sliderBar.Position = UDim2.new(0, 5, 0, 22)
    sliderBar.BackgroundColor3 = Color3.fromRGB(60, 60, 80)
    Instance.new("UICorner", sliderBar).CornerRadius = UDim.new(0, 4)

    local sliderFill = Instance.new("Frame", sliderBar)
    sliderFill.Size = UDim2.new((80 - 10) / (500 - 10), 0, 1, 0)
    sliderFill.BackgroundColor3 = PURPLE
    Instance.new("UICorner", sliderFill).CornerRadius = UDim.new(0, 4)

    local draggingSlider = false
    sliderBar.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            draggingSlider = true
        end
    end)
    sliderBar.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            draggingSlider = false
        end
    end)
    UserInputService.InputChanged:Connect(function(input)
        if draggingSlider and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            local relPos = sliderBar:AbsoluteToLocalPoint(input.Position)
            local pct = math.clamp(relPos.X / sliderBar.AbsoluteSize.X, 0, 1)
            local speed = math.floor(10 + pct * (500 - 10))
            Config.FlySpeed = speed
            sliderFill.Size = UDim2.new(pct, 0, 1, 0)
            sliderLabel.Text = "Fly Speed: " .. speed
        end
    end)

    -- DRAGGING LOGIC
    local dragging = false
    local dragStart = nil
    local startPos = nil

    local function updateDrag(input)
        local delta = input.Position - dragStart
        local newX = startPos.X.Offset + delta.X
        local newY = startPos.Y.Offset + delta.Y
        iconBtn.Position = UDim2.new(0, newX, 0, newY)
        if menuOpen then
            menuFrame.Position = UDim2.new(0, newX + 70, 0, newY)
        end
    end

    iconBtn.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = iconBtn.Position
        end
    end)

    iconBtn.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end)

    UserInputService.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            updateDrag(input)
        end
    end)

    -- TOGGLE MENU
    iconBtn.MouseButton1Click:Connect(function()
        menuOpen = not menuOpen
        menuFrame.Visible = menuOpen
    end)
end

createGUI()

-- ===== KEYBINDS (PC fallback) =====
UserInputService.InputBegan:Connect(function(input, gameProcessed)
    if gameProcessed then return end
    if input.KeyCode == Enum.KeyCode.F1 then doToggle("ESP") end
    if input.KeyCode == Enum.KeyCode.F2 then doToggle("Fly") end
    if input.KeyCode == Enum.KeyCode.F3 then doToggle("NoClip") end
    if input.KeyCode == Enum.KeyCode.F4 then doToggle("FlingMode") end
    if input.KeyCode == Enum.KeyCode.F5 then doToggle("AntiFling") end
    if input.KeyCode == Enum.KeyCode.F6 then doToggle("DesyncMode") end
    if input.KeyCode == Enum.KeyCode.F7 then doToggle("StrafeMode") end
    if Config.Fly then
        if input.KeyCode == Enum.KeyCode.Space then flyUp = true end
        if input.KeyCode == Enum.KeyCode.LeftShift then flyDown = true end
    end
end)

UserInputService.InputEnded:Connect(function(input)
    if input.KeyCode == Enum.KeyCode.Space then flyUp = false end
    if input.KeyCode == Enum.KeyCode.LeftShift then flyDown = false end
end)

-- ===== MAIN LOOPS =====
RunService.Stepped:Connect(function()
    if Config.ESP then updateESP() end
    if Config.NoClip then
        local char = LocalPlayer.Character
        if char then
            for _, part in ipairs(char:GetDescendants()) do
                if part:IsA("BasePart") and part.CanCollide then part.CanCollide = false end
            end
        end
    end
end)

-- ===== RESET ON RESPAWN =====
LocalPlayer.CharacterAdded:Connect(function()
    clearESP()
    for _, key in ipairs({"ESP", "Fly", "NoClip", "FlingMode", "AntiFling", "DesyncMode", "StrafeMode"}) do
        if Config[key] then
            Config[key] = false
            StopFns[key]()
            refreshBtn(key)
        end
    end
end)

print("universal mobile gui loaded. tap the icon to open menu.")
