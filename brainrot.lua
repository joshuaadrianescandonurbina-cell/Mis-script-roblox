repeat task.wait() until game:IsLoaded()

-- ============================================================
-- 1. SERVICIOS & VARIABLES CENTRALES
-- ============================================================
local Players         = game:GetService("Players")
local RunService      = game:GetService("RunService")
local UIS             = game:GetService("UserInputService")
local Replicated      = game:GetService("RobloxReplicatedStorage")
local CoreGui         = game:GetService("CoreGui")
local LP              = Players.LocalPlayer

-- Compatibilidad de funciones exclusivas de ejecutores móviles
local getconnections = getconnections or get_signal_cons or getconnects or function() return {} end
local fireproximity  = fireproximityprompt or function(p) p:InputHoldBegin(); task.wait(0.2); p:InputHoldEnd() end

-- ============================================================
-- 2. CONFIGURACIÓN DE ESTADOS & VALORES
-- ============================================================
local Config = {
    Speeds = { Normal = 63, Carry = 29.5, Lagger = 22.5, Aimbot = 55 },
    Ranges = { StealRadius = 25, HitDist = 5 },
    Timers = { DuelLagRate = 0.25, StealRate = 0.1 }
}

local State = {
    SpeedToggled = false, LaggerEnabled = false, AimbotEnabled = false,
    DuelLagActive = false, StealingActive = false, LastStealTick = 0,
    LastMoveDir = Vector3.new(0, 0, 0), LagThread = nil
}

-- ============================================================
-- 3. SISTEMA DE COMBATE (BAT AIMBOT & GOLPE)
-- ============================================================
local function getBat()
    local char = LP.Character or LP.CharacterAdded:Wait()
    for _, item in ipairs(char:GetChildren()) do
        if item:IsA("Tool") and item.Name:lower():find("bat") then return item end
    end
    local bp = LP:FindFirstChild("Backpack")
    if bp then
        for _, item in ipairs(bp:GetChildren()) do
            if item:IsA("Tool") and item.Name:lower():find("bat") then
                local hum = char:FindFirstChildOfClass("Humanoid")
                if hum then hum:EquipTool(item) end
                return item
            end
        end
    end
    return nil
end

local function getClosestPlayer()
    local char = LP.Character or nil
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if not hrp then return nil, math.huge end

    local target, minDistance = nil, math.huge
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LP and p.Character then
            local tHrp = p.Character:FindFirstChild("HumanoidRootPart")
            local tHum = p.Character:FindFirstChildOfClass("Humanoid")
            if tHrp and tHum and tHum.Health > 0 then
                local dist = (hrp.Position - tHrp.Position).Magnitude
                if dist < minDistance then
                    minDistance = dist
                    target = p
                end
            end
        end
    end
    return target, minDistance
end

RunService.Heartbeat:Connect(function()
    if not State.AimbotEnabled then return end
    local char = LP.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if not hrp then return end

    local target, dist = getClosestPlayer()
    if target and target.Character then
        local tHrp = target.Character:FindFirstChild("HumanoidRootPart")
        if tHrp then
            local aimPos = tHrp.Position + tHrp.CFrame.LookVector * 1.5
            local dir = (aimPos - hrp.Position).Unit
            hrp.Velocity = dir * Config.Speeds.Aimbot

            if dist <= Config.Ranges.HitDist then
                local bat = getBat()
                if bat then 
                    bat:Activate()
                    local ev = bat:FindFirstChildWhichIsA("RemoteEvent")
                    if ev then ev:FireServer() end
                end
            end
        end
    else
        hrp.Velocity = Vector3.zero
    end
end)

-- ============================================================
-- 4. AUTOMATIZACIÓN DE ROBO EN CASAS (BRAINROT STEALER)
-- ============================================================
local function processPrompt(prompt)
    if tick() - State.LastStealTick < Config.Timers.StealRate or State.StealingActive then return end
    State.StealingActive = true
    State.LastStealTick = tick()

    task.spawn(function()
        pcall(function() fireproximity(prompt) end)
        task.wait(0.1)
        State.StealingActive = false
    end)
end

RunService.Heartbeat:Connect(function()
    local char = LP.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if not hrp then return end

    local plots = workspace:FindFirstChild("Plots")
    if not plots then return end

    for _, plot in ipairs(plots:GetChildren()) do
        local pods = plot:FindFirstChild("AnimalPodiums")
        if pods then
            for _, pod in ipairs(pods:GetDescendants()) do
                if pod:IsA("ProximityPrompt") then
                    local base = pod.Parent and pod.Parent.Parent
                    if base and base:IsA("BasePart") then
                        if (base.Position - hrp.Position).Magnitude <= Config.Ranges.StealRadius then
                            processPrompt(pod)
                            break
                        end
                    end
                end
            end
        end
    end
end)

-- ============================================================
-- 5. TRÁFICO NETWORK & ANTI-COLLIDE (DUEL LAGGER)
-- ============================================================
local function duelBomb(amt)
    local main, spam = {}, {{}}
    local z = spam[1]
    for i = 1, amt do
        local t = {}
        table.insert(z, t)
        z = t
    end
    local max = math.min(499999 / (amt + 2), 1500)
    for i = 1, max do table.insert(main, spam) end
    pcall(function() Replicated.SetPlayerBlockList:FireServer(main) end)
end

local function toggleDuelLagger()
    State.DuelLagActive = not State.DuelLagActive
    if State.DuelLagActive then
        State.LagThread = task.spawn(function()
            while State.DuelLagActive do
                pcall(function() game:GetService("NetworkClient"):SetOutgoingKBPSLimit(math.huge) end)
                duelBomb(270)
                task.wait(Config.Timers.DuelLagRate)
            end
        end)
    else
        if State.LagThread then task.cancel(State.LagThread); State.LagThread = nil end
    end
end

RunService.Stepped:Connect(function()
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LP and p.Character then
            for _, part in ipairs(p.Character:GetChildren()) do
                if part:IsA("BasePart") then part.CanCollide = false end
            end
        end
    end
end)

-- ============================================================
-- 6. CONTROL DE MOVIMIENTO (BYPASS MATRIX)
-- ============================================================
local MOVE_KEYS = { [Enum.KeyCode.W]=true, [Enum.KeyCode.A]=true, [Enum.KeyCode.S]=true, [Enum.KeyCode.D]=true }

RunService.RenderStepped:Connect(function()
    local char = LP.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if not (hum and hrp) or State.AimbotEnabled then return end

    local md = hum.MoveDirection
    local currentSpeed = State.LaggerEnabled and Config.Speeds.Lagger or (State.SpeedToggled and Config.Speeds.Carry or Config.Speeds.Normal)

    if md.Magnitude > 0 then
        State.LastMoveDir = md
        hrp.Velocity = Vector3.new(md.X * currentSpeed, hrp.Velocity.Y, md.Z * currentSpeed)
    else
        local isMoving = false
        for k in pairs(MOVE_KEYS) do if UIS:IsKeyDown(k) then isMoving = true break end end
        if isMoving and State.LastMoveDir.Magnitude > 0 then
            hrp.Velocity = Vector3.new(State.LastMoveDir.X * currentSpeed, hrp.Velocity.Y, State.LastMoveDir.Z * currentSpeed)
        end
    end
end)

-- ============================================================
-- 7. INTERFAZ MÓVIL (BOTONES FLOTANTES DE CONTROL CORTO)
-- ============================================================
local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "BrainrotMobileFinal"
ScreenGui.ResetOnSpawn = false

local success, _ = pcall(function() ScreenGui.Parent = CoreGui end)
if not success then ScreenGui.Parent = LP:WaitForChild("PlayerGui") end

local MobileFrame = Instance.new("Frame")
MobileFrame.Size = UDim2.new(0, 90, 0, 320)
MobileFrame.Position = UDim2.new(1, -110, 0.3, 0)
MobileFrame.BackgroundTransparency = 1
MobileFrame.Parent = ScreenGui

local UIListLayout = Instance.new("UIListLayout")
UIListLayout.Padding = UDim.new(0, 12)
UIListLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
UIListLayout.VerticalAlignment = Enum.VerticalAlignment.Center
UIListLayout.Parent = MobileFrame

local function CrearBotonMovil(texto, colorBase, onClick)
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(0, 65, 0, 65)
    btn.BackgroundColor3 = colorBase
    btn.BackgroundTransparency = 0.2
    btn.TextColor3 = Color3.fromRGB(255, 255, 255)
    btn.Text = texto
    btn.Font = Enum.Font.SourceSansBold
    btn.TextSize = 13
    btn.TextWrapped = true
    btn.BorderSizePixel = 0
    btn.Parent = MobileFrame
    
    local btnCorner = Instance.new("UICorner")
    btnCorner.CornerRadius = UDim.new(1, 0)
    btnCorner.Parent = btn

    btn.Activated:Connect(onClick)
    return btn
end

-- Instanciación de botones tactiles
local btnSpeed  = CrearBotonMovil("RUN", Color3.fromRGB(30, 30, 30), function() State.SpeedToggled = not State.SpeedToggled end)
local btnAimbot = CrearBotonMovil("BAT\nHIT", Color3.fromRGB(30, 30, 30), function() State.AimbotEnabled = not State.AimbotEnabled end)
local btnLagger = CrearBotonMovil("ANTI\nHIT", Color3.fromRGB(30, 30, 30), function() 
    State.LaggerEnabled = not State.LaggerEnabled
    if State.LaggerEnabled then State.SpeedToggled = false end
end)
local btnLag    = CrearBotonMovil("LAG\nNET", Color3.fromRGB(30, 30, 30), function() toggleDuelLagger() end)

-- Controlador visual de estados activo/inactivo (Verde, Azul, Rojo, Morado)
RunService.Heartbeat:Connect(function()
    btnSpeed.BackgroundColor3  = State.SpeedToggled and Color3.fromRGB(46, 204, 113) or Color3.fromRGB(30, 30, 30)
    btnAimbot.BackgroundColor3 = State.AimbotEnabled and Color3.fromRGB(52, 152, 219) or Color3.fromRGB(30, 30, 30)
    btnLagger.BackgroundColor3 = State.LaggerEnabled and Color3.fromRGB(231, 76, 60) or Color3.fromRGB(30, 30, 30)
    btnLag.BackgroundColor3    = State.DuelLagActive and Color3.fromRGB(155, 89, 182) or Color3.fromRGB(30, 30, 30)
end)

print("[BRAINROT DUELS] Todo unificado. ¡A ganar las 3 rondas, mano!")
