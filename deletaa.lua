-- =========================================================
-- Universal: ESP + Fly + NoClip + Fling + Anti-Fling + Desync + Strafe
-- Fixed & Optimized for Delta Executor
-- =========================================================
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local LocalPlayer = Players.LocalPlayer

local Config = {
    ESP = false, Fly = false, NoClip = false, FlingMode = false,
    AntiFling = false, DesyncMode = false, StrafeMode = false,
    FlySpeed = 80, FlySmoothness = 10, ESPDistance = 1000,
    DesyncSpeed = 1.5, DesyncWidth = 1.0, StrafeSpeed = 45,
}

local ESPColor = Color3.fromRGB(255, 50, 50)
local espObjects = {}
local antiGrav = nil
local currentVelocity = Vector3.zero
local zoneMoveZ, zoneMoveX, zoneMoveY = 0, 0, 0
local flyTrack, idleTrack = nil, nil
local flyConn = nil
local animState = "none"
local FlyAnimId = "rbxassetid://111398868"
local IdleAnimId = "rbxassetid://507766642"
local savedPosition = nil
local savedRotation = nil
local flingSpin = nil
local flingConn = nil
local flingReturnTask = nil
local antiFlingConn = nil
local desyncBasePos = nil
local desyncTime = 0
local desyncConn = nil
local strafeConn = nil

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

local function clearESP()
    for _, obj in pairs(espObjects) do 
        if obj and obj.Parent then obj:Destroy() end 
    end
    espObjects = {}
end

local function updateESP()
    if not Config.ESP then return end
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
                        hl.FillColor = ESPColor
                        hl.FillTransparency = 0.6
                        hl.OutlineColor = ESPColor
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
    zoneMoveZ, zoneMoveX, zoneMoveY = 0, 0, 0
    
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
        if not root then return end
        
        root.AssemblyLinearVelocity = Vector3.zero
        antiGrav.Force = Vector3.new(0, workspace.Gravity * root.AssemblyMass, 0)
        
        local cam = workspace.CurrentCamera
        local targetVel = Vector3.zero
        if zoneMoveZ ~= 0 or zoneMoveX ~= 0 or zoneMoveY ~= 0 then
            local look = cam.CFrame.LookVector
            local right = cam.CFrame.RightVector
            local dir = (look * zoneMoveZ) + (right * zoneMoveX) + (Vector3.new(0, 1, 0) * zoneMoveY)
            if dir.Magnitude > 0.01 then targetVel = dir.Unit * Config.FlySpeed end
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
    zoneMoveZ, zoneMoveX, zoneMoveY = 0, 0, 0
    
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
    if flingReturnTask then task.cancel(flingReturnTask) flingReturnTask = nil end
    
    local char = LocalPlayer.Character
    if char then
        local hrp = char:FindFirstChild("HumanoidRootPart")
        local hum = char:FindFirstChild("Humanoid")
        if hrp then
            hrp.AssemblyAngularVelocity = Vector3.zero
            hrp.AssemblyLinearVelocity = Vector3.zero
            hrp.CFrame = CFrame.new(hrp.Position, hrp.Position + Vector3.new(0, 0, -1))
        end
        task.wait(0.25)
        if savedPosition and hrp then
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

local function startDesync()
    local char = LocalPlayer.Character
    if not char then return end
    local hrp = char:FindFirstChild("HumanoidRootPart")
    if not hrp then return end
    
    desyncBasePos = hrp.Position
    desyncTime = 0
    
    if desyncConn then desyncConn:Disconnect() end
    desyncConn = RunService.Heartbeat:Connect(function(dt)
        if not Config.DesyncMode then return end
        local c = LocalPlayer.Character
        if not c then return end
        local root = c:FindFirstChild("HumanoidRootPart")
        if not root then return end
        
        desyncTime = desyncTime + dt
        local myVel = root.AssemblyLinearVelocity
        if myVel.Magnitude > 1 then
            desyncBasePos = desyncBasePos + myVel * dt
        end
        
        local sway = math.sin(desyncTime * Config.DesyncSpeed * math.pi) * Config.DesyncWidth
        local cam = workspace.CurrentCamera
        local right = cam.CFrame.RightVector
        local targetVel = right * sway * 10
        root.AssemblyLinearVelocity = Vector3.new(targetVel.X, root.AssemblyLinearVelocity.Y, targetVel.Z)
    end)
end

local function stopDesync()
    if desyncConn then desyncConn:Disconnect() desyncConn = nil end
    desyncBasePos = nil
    desyncTime = 0
end

local function startStrafe()
    local char = LocalPlayer.Character
    if not char then return end
    local hum = char:FindFirstChild("Humanoid")
    if not hum then return end
    
    hum.WalkSpeed = Config.StrafeSpeed
    
    if strafeConn then strafeConn:Disconnect() end
    strafeConn = RunService.RenderStepped:Connect(function(dt)
        if not Config.StrafeMode then return end
        local c = LocalPlayer.Character
        if not c then return end
        local h = c:FindFirstChild("Humanoid")
        if not h then return end
        local root = c:FindFirstChild("HumanoidRootPart")
        if not root then return end
        
        local moveDir = h.MoveDirection
        if moveDir.Magnitude > 0.1 then
            local cam = workspace.CurrentCamera
            local right = cam.CFrame.RightVector
            local sideDir = right * (moveDir.X > 0 and 1 or -1)
            if math.abs(moveDir.X) < 0.1 then sideDir = right end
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

-- ===== TOGGLES =====
local function toggleESP() Config.ESP = not Config.ESP if not Config.ESP then clearESP() end print("ESP: " .. tostring(Config.ESP)) end
local function toggleFly() Config.Fly = not Config.Fly if Config.Fly then startFly() else stopFly() end print("Fly: " .. tostring(Config.Fly)) end
local function toggleNoClip() Config.NoClip = not Config.NoClip print("NoClip: " .. tostring(Config.NoClip)) end
local function toggleFling() Config.FlingMode = not Config.FlingMode if Config.FlingMode then startFling() else stopFling() end print("Fling: " .. tostring(Config.FlingMode)) end
local function toggleAntiFling() Config.AntiFling = not Config.AntiFling if Config.AntiFling then startAntiFling() else stopAntiFling() end print("AntiFling: " .. tostring(Config.AntiFling)) end
local function toggleDesync() Config.DesyncMode = not Config.DesyncMode if Config.DesyncMode then startDesync() else stopDesync() end print("Desync: " .. tostring(Config.DesyncMode)) end
local function toggleStrafe() Config.StrafeMode = not Config.StrafeMode if Config.StrafeMode then startStrafe() else stopStrafe() end print("Strafe: " .. tostring(Config.StrafeMode)) end

-- ===== KEYBINDS =====
UserInputService.InputBegan:Connect(function(input, gameProcessed)
    if gameProcessed then return end
    if input.KeyCode == Enum.KeyCode.F1 then toggleESP() end
    if input.KeyCode == Enum.KeyCode.F2 then toggleFly() end
    if input.KeyCode == Enum.KeyCode.F3 then toggleNoClip() end
    if input.KeyCode == Enum.KeyCode.F4 then toggleFling() end
    if input.KeyCode == Enum.KeyCode.F5 then toggleAntiFling() end
    if input.KeyCode == Enum.KeyCode.F6 then toggleDesync() end
    if input.KeyCode == Enum.KeyCode.F7 then toggleStrafe() end
    
    if Config.Fly then
        if input.KeyCode == Enum.KeyCode.W then zoneMoveZ = -1 end
        if input.KeyCode == Enum.KeyCode.S then zoneMoveZ = 1 end
        if input.KeyCode == Enum.KeyCode.A then zoneMoveX = -1 end
        if input.KeyCode == Enum.KeyCode.D then zoneMoveX = 1 end
        if input.KeyCode == Enum.KeyCode.Space then zoneMoveY = 1 end
        if input.KeyCode == Enum.KeyCode.LeftShift then zoneMoveY = -1 end
    end
end)

UserInputService.InputEnded:Connect(function(input, gameProcessed)
    if gameProcessed or not Config.Fly then return end
    if input.KeyCode == Enum.KeyCode.W and zoneMoveZ == -1 then zoneMoveZ = 0 end
    if input.KeyCode == Enum.KeyCode.S and zoneMoveZ == 1 then zoneMoveZ = 0 end
    if input.KeyCode == Enum.KeyCode.A and zoneMoveX == -1 then zoneMoveX = 0 end
    if input.KeyCode == Enum.KeyCode.D and zoneMoveX == 1 then zoneMoveX = 0 end
    if input.KeyCode == Enum.KeyCode.Space and zoneMoveY == 1 then zoneMoveY = 0 end
    if input.KeyCode == Enum.KeyCode.LeftShift and zoneMoveY == -1 then zoneMoveY = 0 end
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

LocalPlayer.CharacterAdded:Connect(function()
    clearESP()
    Config.NoClip = false
    if Config.Fly then stopFly() task.wait(0.5) if Config.Fly then startFly() end end
    if Config.FlingMode then stopFling() end
    if Config.DesyncMode then stopDesync() end
end)

print("universal loaded. f1–f7 to toggle. fly with wasd + space/shift.")