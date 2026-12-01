-- Join Discord For More Open Sources https://discord.gg/axonic

repeat task.wait() until game:IsLoaded() and game:GetService("Players").LocalPlayer

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local UIS = game:GetService("UserInputService")
local LocalPlayer = Players.LocalPlayer
local Camera = Workspace.CurrentCamera
local env = getgenv and getgenv() or _G

if type(env.AxonicWallbangStop) == "function" then
    pcall(env.AxonicWallbangStop)
end

local Gui
local ClosePopup
local HubGui

local function safeRequire(instance)
    if not instance then
        return nil
    end
    local ok, result = pcall(require, instance)
    if ok then
        return result
    end
    warn("[Axonic RIVALS] require failed:", instance:GetFullName(), result)
    return nil
end

local PlayerScripts = LocalPlayer:WaitForChild("PlayerScripts")
local ModulesFolder = PlayerScripts:WaitForChild("Modules")
local ControllersFolder = PlayerScripts:WaitForChild("Controllers")
local RSModules = ReplicatedStorage:WaitForChild("Modules")
local ItemTypes = ModulesFolder:WaitForChild("ItemTypes")
local Gun = safeRequire(ItemTypes:WaitForChild("Gun"))
local FighterController = safeRequire(ControllersFolder:FindFirstChild("FighterController"))
local DuelController = safeRequire(ControllersFolder:FindFirstChild("DuelController"))
local Utility = safeRequire(RSModules:WaitForChild("Utility"))
if not (Gun and DuelController and Utility and type(Gun.StartShooting) == "function") then
    warn("[Axonic RIVALS] Required modules were not found.")
    return
end

local State = {
    AimPart = "Smart",
    TargetSort = "Smart",
    FOV = 180,
    MaxDistance = 350,
    HitChance = 100,
    StickyTarget = true,
    LockGrace = 0.18,
    PlayerESP = true,
    ESPMode = "Highlight",
    ESPNames = true,
    ESPDistance = true,
    ESPHealth = true,
    ESPWeapon = true,
}

local Connections = {}
local function connect(signal, fn)
    local c = signal:Connect(fn)
    table.insert(Connections, c)
    return c
end
local function getHumanoid(character)
    return character and character:FindFirstChildOfClass("Humanoid") or nil
end
local function isAlive(player)
    local humanoid = getHumanoid(player and player.Character)
    return humanoid ~= nil and humanoid.Health > 0
end
local function getLocalDuel()
    if not DuelController or not DuelController.GetDuel then
        return nil
    end
    local ok, duel = pcall(DuelController.GetDuel, DuelController, LocalPlayer)
    return ok and duel or nil
end
local function isEnemy(player)
    if not player or player == LocalPlayer then
        return false
    end
    local duel = getLocalDuel()
    if not duel or not duel.GetDueler then
        return false
    end
    local okMine, myDueler = pcall(duel.GetDueler, duel, LocalPlayer)
    local okTheirs, theirDueler = pcall(duel.GetDueler, duel, player)
    if not okMine or not okTheirs or not myDueler or not theirDueler then
        return false
    end
    local myTeam
    local theirTeam
    if myDueler.Get then
        pcall(function()
            myTeam = myDueler:Get("TeamID")
        end)
    end
    if theirDueler.Get then
        pcall(function()
            theirTeam = theirDueler:Get("TeamID")
        end)
    end
    if myTeam ~= nil and theirTeam ~= nil then
        return myTeam ~= theirTeam
    end
    return true
end

-- Ray visibility --------------------------------------------------------------
local RayParams = RaycastParams.new()
RayParams.FilterType = Enum.RaycastFilterType.Exclude
RayParams.IgnoreWater = true
local function updateRayFilter()
    local list = {}
    if LocalPlayer.Character then
        table.insert(list, LocalPlayer.Character)
    end
    RayParams.FilterDescendantsInstances = list
end
updateRayFilter()
connect(LocalPlayer.CharacterAdded, function()
    task.defer(updateRayFilter)
end)
local function rawVisibleFrom(origin, character, part)
    if not (origin and character and part) then
        return false
    end
    local result = Workspace:Raycast(origin, part.Position - origin, RayParams)
    return not result or result.Instance:IsDescendantOf(character)
end

-- Better target selection -----------------------------------------------------
local SmartParts = {
    "Head",
    "UpperTorso",
    "LowerTorso",
    "HumanoidRootPart",
    "LeftUpperArm",
    "RightUpperArm",
    "LeftUpperLeg",
    "RightUpperLeg",
}
local CurrentTargetPlayer
local CurrentTargetPart
local CurrentTargetLostAt = 0
local function targetParts(character)
    if State.AimPart ~= "Smart" then
        local part = character and character:FindFirstChild(State.AimPart)
        if part and part:IsA("BasePart") then
            return {part}
        end
        return {}
    end
    local parts = {}
    for _, name in ipairs(SmartParts) do
        local part = character and character:FindFirstChild(name)
        if part and part:IsA("BasePart") then
            table.insert(parts, part)
        end
    end
    return parts
end
local function getPartMetrics(part)
    Camera = Workspace.CurrentCamera
    if not Camera or not part then
        return nil
    end
    local screen, onScreen = Camera:WorldToViewportPoint(part.Position)
    if not onScreen or screen.Z <= 0 then
        return nil
    end
    local viewport = Camera.ViewportSize
    local center = Vector2.new(viewport.X * 0.5, viewport.Y * 0.5)
    local screenDistance = (Vector2.new(screen.X, screen.Y) - center).Magnitude
    local worldDistance = (part.Position - Camera.CFrame.Position).Magnitude
    return screenDistance, worldDistance
end
local function scoreTarget(player, part, screenDistance, worldDistance)
    if State.TargetSort == "Distance" then
        return worldDistance
    end
    if State.TargetSort == "Lowest Health" then
        local humanoid = getHumanoid(player.Character)
        local health = humanoid and humanoid.Health or 1000
        return health * 10000 + screenDistance
    end
    if State.TargetSort == "Crosshair" then
        return screenDistance
    end
    -- Smart: crosshair placement matters most; distance only breaks close ties.
    return screenDistance + worldDistance * 0.035
end
local function bestPartForPlayer(player)
    local character = player.Character
    if not character then
        return nil
    end
    Camera = Workspace.CurrentCamera
    if not Camera then
        return nil
    end
    local bestPart
    local bestPartScore = math.huge
    local bestScreenDistance
    local bestWorldDistance
    for _, part in ipairs(targetParts(character)) do
        local screenDistance, worldDistance = getPartMetrics(part)
        if screenDistance
            and worldDistance <= State.MaxDistance
            and screenDistance <= State.FOV then
            local priorityPenalty = 0
            if State.AimPart == "Smart" then
                if part.Name == "Head" then
                    priorityPenalty = 0
                elseif part.Name == "UpperTorso" then
                    priorityPenalty = 1.5
                elseif part.Name == "LowerTorso" or part.Name == "HumanoidRootPart" then
                    priorityPenalty = 3
                else
                    priorityPenalty = 6
                end
            end
            local partScore = screenDistance + priorityPenalty
            if partScore < bestPartScore then
                bestPartScore = partScore
                bestPart = part
                bestScreenDistance = screenDistance
                bestWorldDistance = worldDistance
            end
        end
    end
    return bestPart, bestScreenDistance, bestWorldDistance
end
local function findBestTarget()
    local bestPlayer
    local bestPart
    local bestScore = math.huge
    for _, player in ipairs(Players:GetPlayers()) do
        if isEnemy(player) and isAlive(player) then
            local part, screenDistance, worldDistance = bestPartForPlayer(player)
            if part then
                local score = scoreTarget(player, part, screenDistance, worldDistance)
                if score < bestScore then
                    bestScore = score
                    bestPlayer = player
                    bestPart = part
                end
            end
        end
    end
    return bestPlayer, bestPart
end
local function lockedTargetStillValid()
    local player = CurrentTargetPlayer
    local part = CurrentTargetPart
    if not State.StickyTarget or not player or not part then
        return false
    end
    if not player.Parent or not part.Parent or not isEnemy(player) or not isAlive(player) then
        return false
    end
    local screenDistance, worldDistance = getPartMetrics(part)
    if not screenDistance then
        return false
    end
    if worldDistance > State.MaxDistance or screenDistance > State.FOV * 1.20 then
        return false
    end
    Camera = Workspace.CurrentCamera
    return true
end
local function acquireTarget(forceFresh)
    local now = os.clock()
    if lockedTargetStillValid() then
        CurrentTargetLostAt = 0
        return CurrentTargetPlayer, CurrentTargetPart
    end
    if (not forceFresh) and CurrentTargetPlayer and State.StickyTarget and State.LockGrace > 0 then
        if CurrentTargetLostAt == 0 then
            CurrentTargetLostAt = now
            return nil, nil
        end
        if now - CurrentTargetLostAt < State.LockGrace then
            return nil, nil
        end
    end
    local player, part = findBestTarget()
    CurrentTargetPlayer = player
    CurrentTargetPart = part
    CurrentTargetLostAt = 0
    return player, part
end

local OriginalGunStartShooting = Gun.StartShooting
local ShotKey0 = utf8.char(0)
local ShotKey1 = utf8.char(1)
local ShotKey2 = utf8.char(2)
local ShotKey3 = utf8.char(3)
local WallbangRuntime = {
    Active = false,
    TargetPlayer = nil,
    Connection = nil,
    StopTask = nil,
    RestoreName = "_AxonicRivalsWallbangRestore",
    PendingRoot = nil,
    PendingCFrame = nil,
    PendingVelocity = nil,
    PendingRotVelocity = nil,
}
local function restoreWallbangFrame()
    pcall(function()
        RunService:UnbindFromRenderStep(WallbangRuntime.RestoreName)
    end)
    local root = WallbangRuntime.PendingRoot
    if root and root.Parent and WallbangRuntime.PendingCFrame then
        pcall(function()
            root.CFrame = WallbangRuntime.PendingCFrame
            if WallbangRuntime.PendingVelocity then
                root.Velocity = WallbangRuntime.PendingVelocity
            end
            if WallbangRuntime.PendingRotVelocity then
                root.RotVelocity = WallbangRuntime.PendingRotVelocity
            end
        end)
    end
    WallbangRuntime.PendingRoot = nil
    WallbangRuntime.PendingCFrame = nil
    WallbangRuntime.PendingVelocity = nil
    WallbangRuntime.PendingRotVelocity = nil
end
local function stopWallbangDesync()
    WallbangRuntime.Active = false
    WallbangRuntime.TargetPlayer = nil
    if WallbangRuntime.Connection then
        pcall(function()
            WallbangRuntime.Connection:Disconnect()
        end)
        WallbangRuntime.Connection = nil
    end
    if WallbangRuntime.StopTask then
        pcall(task.cancel, WallbangRuntime.StopTask)
        WallbangRuntime.StopTask = nil
    end
    -- Restore any pending frame before stopping.
    restoreWallbangFrame()
end
local function startWallbangDesync(targetPlayer)
    if WallbangRuntime.Active and WallbangRuntime.TargetPlayer == targetPlayer then
        return true, false
    end
    stopWallbangDesync()
    local character = LocalPlayer.Character
    local root = character and character:FindFirstChild("HumanoidRootPart")
    local targetRoot = targetPlayer
        and targetPlayer.Character
        and targetPlayer.Character:FindFirstChild("HumanoidRootPart")
    if not root or not targetRoot then
        return false, false
    end
    WallbangRuntime.Active = true
    WallbangRuntime.TargetPlayer = targetPlayer
    WallbangRuntime.Connection = RunService.Heartbeat:Connect(function()
        if not WallbangRuntime.Active then
            return
        end
        local myCharacter = LocalPlayer.Character
        local myRoot = myCharacter and myCharacter:FindFirstChild("HumanoidRootPart")
        local enemyRoot = targetPlayer.Character
            and targetPlayer.Character:FindFirstChild("HumanoidRootPart")
        if not myRoot or not enemyRoot then
            stopWallbangDesync()
            return
        end
        -- A previous heartbeat should already have restored, but force it here too
        -- so toggle timing can never strand the local root at the spoof position.
        restoreWallbangFrame()
        WallbangRuntime.PendingRoot = myRoot
        WallbangRuntime.PendingCFrame = myRoot.CFrame
        WallbangRuntime.PendingVelocity = myRoot.Velocity
        WallbangRuntime.PendingRotVelocity = myRoot.RotVelocity
        myRoot.CFrame = enemyRoot.CFrame * CFrame.new(0, -5, 0)
        RunService:BindToRenderStep(WallbangRuntime.RestoreName, 101, restoreWallbangFrame)
    end)
    return true, true
end
local function keepWallbangAlive(targetPlayer)
    local ok, startedNow = startWallbangDesync(targetPlayer)
    if not ok then
        return false, false
    end
    if WallbangRuntime.StopTask then
        pcall(task.cancel, WallbangRuntime.StopTask)
    end
    WallbangRuntime.StopTask = task.delay(0.22, function()
        WallbangRuntime.StopTask = nil
        stopWallbangDesync()
    end)
    return true, startedNow
end
local function buildWallbangPayload(targetPart)
    local targetPosition = targetPart.Position
    local origin = targetPosition - Vector3.new(0, 5, 0)
    local facing = CFrame.lookAt(origin, targetPosition)
    local rx, ry, rz = facing:ToOrientation()
    local orientation = CFrame.Angles(rx, ry, rz)
    local localOffset = targetPart.CFrame:ToObjectSpace(
        CFrame.new(
            targetPosition + Vector3.new(math.random(), math.random(), math.random())
        )
    )
    return {
        [ShotKey0] = Utility:EncodeCFrame(CFrame.new(origin, targetPosition) * orientation),
        [ShotKey1] = Utility:EncodeCFrame(CFrame.new(targetPosition) * orientation),
        [ShotKey2] = targetPart,
        [ShotKey3] = Utility:EncodeCFrame(localOffset),
    }
end
local function writeShotPayload(cameraData, payload)
    if type(cameraData) ~= "table" then
        return payload
    end
    cameraData[ShotKey0] = payload[ShotKey0]
    cameraData[ShotKey1] = payload[ShotKey1]
    cameraData[ShotKey2] = payload[ShotKey2]
    cameraData[ShotKey3] = payload[ShotKey3]
    return cameraData
end

local function wallbangStartShooting(self, ...)
    local results = table.pack(OriginalGunStartShooting(self, ...))
    if not self or not self.ClientFighter or not self.ClientFighter.IsLocalPlayer then
        return table.unpack(results, 1, results.n)
    end
    if results[1] ~= true or results[2] ~= "StartShooting" then
        return table.unpack(results, 1, results.n)
    end
    if math.random(1, 100) > State.HitChance then
        return table.unpack(results, 1, results.n)
    end

    local targetPlayer, part = acquireTarget(true)
    local character = LocalPlayer.Character
    local root = character and character:FindFirstChild("HumanoidRootPart")
    if not targetPlayer or not part or not part.Parent or not root then
        stopWallbangDesync()
        return table.unpack(results, 1, results.n)
    end
    if rawVisibleFrom(root.Position, targetPlayer.Character, part) then
        stopWallbangDesync()
        return table.unpack(results, 1, results.n)
    end

    local ok, startedNow = keepWallbangAlive(targetPlayer)
    if ok then
        if startedNow then
            task.wait(0.10)
        end
        if WallbangRuntime.Active and part.Parent then
            results[3] = writeShotPayload(results[3], buildWallbangPayload(part))
            results[4] = true
            results.n = math.max(results.n, 4)
        end
    end
    return table.unpack(results, 1, results.n)
end

Gun.StartShooting = wallbangStartShooting

-- ESP ------------------------------------------------------------------------
local ESPFolder = Instance.new("Folder")
ESPFolder.Name = "_AxonicRivalsESP"
ESPFolder.Parent = Workspace
local ESPObjects = {}
local function removeESP(player)
    local obj = ESPObjects[player]
    if not obj then
        return
    end
    if obj.Highlight then
        obj.Highlight:Destroy()
    end
    if obj.Gui then
        obj.Gui:Destroy()
    end
    if obj.Tracer then
        pcall(function()
            obj.Tracer:Remove()
        end)
    end
    ESPObjects[player] = nil
end
local function enemyWeaponName(player)
    if not FighterController or not FighterController.GetFighter then
        return nil
    end
    local ok, fighter = pcall(FighterController.GetFighter, FighterController, player)
    if ok and fighter and fighter.EquippedItem then
        return fighter.EquippedItem.Name
    end
    return nil
end
local function ensureESP(player)
    if not State.PlayerESP or not isEnemy(player) or not isAlive(player) then
        removeESP(player)
        return
    end
    local character = player.Character
    local head = character and character:FindFirstChild("Head")
    if not character or not head then
        removeESP(player)
        return
    end
    local obj = ESPObjects[player]
    if obj and obj.Character ~= character then
        removeESP(player)
        obj = nil
    end
    if not obj then
        local highlight = Instance.new("Highlight")
        highlight.Name = "AxonicESP"
        highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
        highlight.FillTransparency = 0.72
        highlight.OutlineTransparency = 0
        highlight.Adornee = character
        highlight.Parent = ESPFolder
        local gui = Instance.new("BillboardGui")
        gui.Name = "AxonicName"
        gui.Size = UDim2.fromOffset(240, 52)
        gui.StudsOffset = Vector3.new(0, 2.8, 0)
        gui.AlwaysOnTop = true
        gui.Adornee = head
        gui.Parent = ESPFolder
        local label = Instance.new("TextLabel")
        label.Name = "Text"
        label.Size = UDim2.fromScale(1, 1)
        label.BackgroundTransparency = 1
        label.TextScaled = false
        label.TextSize = 14
        label.Font = Enum.Font.GothamSemibold
        label.TextStrokeTransparency = 0.45
        label.TextColor3 = Color3.new(1, 1, 1)
        label.TextWrapped = true
        label.Parent = gui
        local tracer
        pcall(function()
            if Drawing and Drawing.new then
                tracer = Drawing.new("Line")
                tracer.Thickness = 1
                tracer.Transparency = 0.9
                tracer.Color = Color3.new(1, 1, 1)
                tracer.Visible = false
            end
        end)
        obj = {
            Character = character,
            Highlight = highlight,
            Gui = gui,
            Label = label,
            Tracer = tracer,
        }
        ESPObjects[player] = obj
    end
    local mode = State.ESPMode
    obj.Highlight.Enabled = mode == "Highlight" or mode == "Highlight + Lines"
    local root = character:FindFirstChild("HumanoidRootPart")
    local humanoid = getHumanoid(character)
    local line1 = {}
    local line2 = {}
    if State.ESPNames then
        table.insert(line1, player.DisplayName)
    end
    if State.ESPDistance and root and LocalPlayer.Character then
        local myRoot = LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
        if myRoot then
            table.insert(
                line1,
                tostring(math.floor((root.Position - myRoot.Position).Magnitude + 0.5)) .. "m"
            )
        end
    end
    if State.ESPHealth and humanoid then
        table.insert(line2, "HP " .. tostring(math.floor(humanoid.Health + 0.5)))
    end
    if State.ESPWeapon then
        local weapon = enemyWeaponName(player)
        if weapon then
            table.insert(line2, weapon)
        end
    end
    local text = table.concat(line1, "  |  ")
    if #line2 > 0 then
        if text ~= "" then
            text = text .. "\n"
        end
        text = text .. table.concat(line2, "  |  ")
    end
    obj.Label.Text = text
    obj.Gui.Enabled = text ~= ""
end
local function updateESP()
    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer then
            ensureESP(player)
        end
    end
    for player in pairs(ESPObjects) do
        if not player.Parent or not State.PlayerESP or not isEnemy(player) then
            removeESP(player)
        end
    end
end
local function updateESPTracers()
    local showLines = State.PlayerESP
        and (State.ESPMode == "Lines" or State.ESPMode == "Highlight + Lines")
    Camera = Workspace.CurrentCamera
    for _, obj in pairs(ESPObjects) do
        local tracer = obj.Tracer
        local root = obj.Character
            and obj.Character:FindFirstChild("HumanoidRootPart")
        if tracer and showLines and Camera and root then
            local point, onScreen = Camera:WorldToViewportPoint(root.Position)
            local viewport = Camera.ViewportSize
            tracer.Visible = onScreen and point.Z > 0
            if tracer.Visible then
                tracer.From = Vector2.new(viewport.X * 0.5, viewport.Y)
                tracer.To = Vector2.new(point.X, point.Y)
            end
        elseif tracer then
            tracer.Visible = false
        end
    end
end
connect(Players.PlayerRemoving, removeESP)

local targetAccumulator = 0
local espAccumulator = 0
connect(RunService.RenderStepped, function(dt)
    targetAccumulator = targetAccumulator + dt
    if targetAccumulator >= 0.016 then
        targetAccumulator = 0
        acquireTarget()
    end
    espAccumulator = espAccumulator + dt
    if espAccumulator >= 0.10 then
        espAccumulator = 0
        updateESP()
    end
    updateESPTracers()
end)
updateESP()

print("Join Discord https://discord.gg/axonic")

local function popup()
    local parent = LocalPlayer:WaitForChild("PlayerGui")
    local old = parent:FindFirstChild("AxonicWallbangDiscord")
    if old then old:Destroy() end

    local gui = Instance.new("ScreenGui")
    gui.Name = "AxonicWallbangDiscord"
    gui.IgnoreGuiInset = true
    gui.ResetOnSpawn = false
    gui.DisplayOrder = 100
    gui.Parent = parent
    Gui = gui

    local theme = {
        Window = Color3.fromRGB(13, 13, 15),
        Header = Color3.fromRGB(17, 17, 20),
        Card = Color3.fromRGB(20, 20, 24),
        Button = Color3.fromRGB(22, 22, 26),
        Hover = Color3.fromRGB(29, 30, 35),
        Border = Color3.fromRGB(40, 41, 47),
        BorderBright = Color3.fromRGB(64, 66, 75),
        Text = Color3.fromRGB(242, 243, 246),
        Muted = Color3.fromRGB(156, 158, 167),
        Faint = Color3.fromRGB(98, 100, 109)
    }

    local function make(class, props, parentObj)
        local obj = Instance.new(class)
        for k, v in pairs(props) do obj[k] = v end
        obj.Parent = parentObj
        return obj
    end

    local function round(obj, amount)
        make("UICorner", {CornerRadius = UDim.new(0, amount)}, obj)
    end

    local function outline(obj, color, transparency)
        make("UIStroke", {
            Color = color,
            Transparency = transparency or 0,
            Thickness = 1
        }, obj)
    end

    local function label(parentObj, value, x, y, w, h, size, color, font)
        return make("TextLabel", {
            Position = UDim2.fromOffset(x, y),
            Size = UDim2.fromOffset(w, h),
            BackgroundTransparency = 1,
            Text = value,
            TextColor3 = color,
            TextSize = size,
            Font = font or Enum.Font.Gotham,
            TextXAlignment = Enum.TextXAlignment.Left
        }, parentObj)
    end

    local width, height = 360, 273

    local panel = make("Frame", {
        AnchorPoint = Vector2.new(.5, .5),
        Position = UDim2.fromScale(.5, .5),
        Size = UDim2.fromOffset(width, height),
        BackgroundColor3 = theme.Window,
        BorderSizePixel = 0,
        ClipsDescendants = true
    }, gui)
    round(panel, 7)
    outline(panel, theme.BorderBright, .34)

    local scale = make("UIScale", {Scale = 1}, panel)

    local header = make("Frame", {
        Size = UDim2.new(1, 0, 0, 49),
        BackgroundColor3 = theme.Header,
        BorderSizePixel = 0
    }, panel)

    round(header, 7)

    make("Frame", {
        Position = UDim2.fromOffset(0, 7),
        Size = UDim2.new(1, 0, 1, -7),
        BackgroundColor3 = theme.Header,
        BorderSizePixel = 0
    }, header)

    make("Frame", {
        Position = UDim2.new(0, 0, 1, -1),
        Size = UDim2.new(1, 0, 0, 1),
        BackgroundColor3 = theme.Border,
        BorderSizePixel = 0
    }, header)

    label(header, "Axonic", 15, 6, 220, 20, 15, theme.Text, Enum.Font.GothamBold)
    label(header, "RIVALS  /  Open Source", 15, 26, 225, 13, 10, theme.Muted)

    local dragHandle = make("TextButton", {
        Size = UDim2.new(1, -48, 1, 0),
        BackgroundTransparency = 1,
        Text = "",
        Active = true,
        AutoButtonColor = false,
        ZIndex = 2
    }, header)

    local close = make("TextButton", {
        Position = UDim2.new(1, -40, 0, 11),
        Size = UDim2.fromOffset(27, 27),
        BackgroundColor3 = theme.Button,
        Text = "×",
        TextSize = 15,
        Font = Enum.Font.GothamMedium,
        TextColor3 = theme.Muted,
        AutoButtonColor = false,
        BorderSizePixel = 0,
        ZIndex = 3
    }, header)
    round(close, 3)
    outline(close, theme.Border, .3)

    local popupConnections = {}

    local function popupConnect(signal, callback)
        local c = signal:Connect(callback)
        table.insert(popupConnections, c)
        return c
    end

    local function closePopup()
        for _, c in ipairs(popupConnections) do
            c:Disconnect()
        end
        table.clear(popupConnections)
        if gui.Parent then gui:Destroy() end
        if Gui == gui then Gui = nil end
        if ClosePopup == closePopup then ClosePopup = nil end
    end
    ClosePopup = closePopup

    close.MouseEnter:Connect(function()
        close.BackgroundColor3 = theme.Hover
    end)

    close.MouseLeave:Connect(function()
        close.BackgroundColor3 = theme.Button
    end)

    close.Activated:Connect(closePopup)

    local dragging = false
    local dragStart, startPosition, touchInput

    dragHandle.InputBegan:Connect(function(input)
        local kind = input.UserInputType
        if kind ~= Enum.UserInputType.MouseButton1 and kind ~= Enum.UserInputType.Touch then return end

        dragging = true
        dragStart = input.Position
        startPosition = panel.Position
        touchInput = kind == Enum.UserInputType.Touch and input or nil
    end)

    popupConnect(UIS.InputChanged, function(input)
        if not dragging or not panel.Parent then return end
        if input.UserInputType ~= Enum.UserInputType.MouseMovement and input ~= touchInput then return end

        local viewport = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize
        if not viewport then return end

        local delta = input.Position - dragStart
        local hw, hh = panel.AbsoluteSize.X * .5, panel.AbsoluteSize.Y * .5
        local x = viewport.X * startPosition.X.Scale + startPosition.X.Offset + delta.X
        local y = viewport.Y * startPosition.Y.Scale + startPosition.Y.Offset + delta.Y

        panel.Position = UDim2.fromOffset(
            math.clamp(x, math.min(hw + 8, viewport.X * .5), math.max(viewport.X - hw - 8, viewport.X * .5)),
            math.clamp(y, math.min(hh + 8, viewport.Y * .5), math.max(viewport.Y - hh - 8, viewport.Y * .5))
        )
    end)

    popupConnect(UIS.InputEnded, function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input == touchInput then
            dragging = false
            touchInput = nil
        end
    end)

    label(panel, "OPEN-SOURCE SCRIPTS", 15, 59, 220, 14, 10, theme.Faint, Enum.Font.GothamBold)

    for i, name in ipairs({"Blox Fruits", "Steal An Egg", "Murder Mystery 2", "RIVALS"}) do
        local row = make("Frame", {
            Position = UDim2.fromOffset(15, 79 + (i - 1) * 33),
            Size = UDim2.new(1, -30, 0, 29),
            BackgroundColor3 = theme.Card,
            BorderSizePixel = 0
        }, panel)

        round(row, 3)
        outline(row, theme.Border, .27)
        label(row, name, 13, 0, 285, 29, 12, theme.Text, Enum.Font.GothamMedium)
    end

    label(panel, "discord.gg/axonic", 15, 217, 180, 13, 10, theme.Muted)

    local copy = make("TextButton", {
        Position = UDim2.fromOffset(15, 237),
        Size = UDim2.new(1, -30, 0, 28),
        BackgroundColor3 = theme.Button,
        BorderSizePixel = 0,
        Text = "COPY DISCORD",
        TextSize = 11,
        TextColor3 = theme.Text,
        Font = Enum.Font.GothamMedium,
        AutoButtonColor = false
    }, panel)

    round(copy, 4)
    outline(copy, theme.BorderBright, .3)

    copy.MouseEnter:Connect(function()
        copy.BackgroundColor3 = theme.Hover
    end)

    copy.MouseLeave:Connect(function()
        copy.BackgroundColor3 = theme.Button
    end)

    copy.Activated:Connect(function()
        local clipboard = setclipboard or toclipboard
        local copied = type(clipboard) == "function" and pcall(clipboard, "https://discord.gg/axonic")
        copy.Text = copied and "COPIED" or "discord.gg/axonic"
    end)

    local lastViewport

    local function fit()
        local camera = workspace.CurrentCamera
        local viewport = camera and camera.ViewportSize
        if not viewport or viewport == lastViewport then return end

        lastViewport = viewport
        scale.Scale = math.clamp(
            math.min((viewport.X - 24) / width, (viewport.Y - 24) / height),
            .6, 1
        )
    end

    fit()
    popupConnect(RunService.RenderStepped, function()
        if gui.Parent then fit() end
    end)
end

pcall(popup)

local function hubPopup()
    local parent = LocalPlayer:WaitForChild("PlayerGui")
    local old = parent:FindFirstChild("AxonicHubPromo")
    if old then old:Destroy() end

    local gui = Instance.new("ScreenGui")
    gui.Name = "AxonicHubPromo"
    gui.ResetOnSpawn = false
    gui.DisplayOrder = 101
    gui.Parent = parent
    HubGui = gui

    local function make(class, props, parentObj)
        local obj = Instance.new(class)
        for k, v in pairs(props) do obj[k] = v end
        obj.Parent = parentObj
        return obj
    end

    local panel = make("Frame", {
        AnchorPoint = Vector2.new(1, 1),
        Position = UDim2.new(1, -14, 1, -14),
        Size = UDim2.new(1, -28, 0, 108),
        BackgroundColor3 = Color3.fromRGB(13, 13, 15),
        BorderSizePixel = 0
    }, gui)
    make("UICorner", {CornerRadius = UDim.new(0, 7)}, panel)
    make("UIStroke", {Color = Color3.fromRGB(64, 66, 75), Transparency = .34}, panel)
    make("UISizeConstraint", {MaxSize = Vector2.new(264, 108)}, panel)

    make("TextLabel", {
        Position = UDim2.fromOffset(12, 8),
        Size = UDim2.new(1, -48, 0, 21),
        BackgroundTransparency = 1,
        Text = "Try Axonic Hub",
        Font = Enum.Font.GothamBold,
        TextSize = 14,
        TextColor3 = Color3.fromRGB(242, 243, 246),
        TextXAlignment = Enum.TextXAlignment.Left
    }, panel)

    make("TextLabel", {
        Position = UDim2.fromOffset(12, 31),
        Size = UDim2.new(1, -24, 0, 26),
        BackgroundTransparency = 1,
        Text = "Get access to more features.",
        Font = Enum.Font.Gotham,
        TextSize = 11,
        TextColor3 = Color3.fromRGB(156, 158, 167),
        TextXAlignment = Enum.TextXAlignment.Left
    }, panel)

    local close = make("TextButton", {
        Position = UDim2.new(1, -35, 0, 8),
        Size = UDim2.fromOffset(25, 25),
        BackgroundColor3 = Color3.fromRGB(22, 22, 26),
        BorderSizePixel = 0,
        Text = "×",
        Font = Enum.Font.GothamMedium,
        TextSize = 15,
        TextColor3 = Color3.fromRGB(156, 158, 167),
        AutoButtonColor = false
    }, panel)
    make("UICorner", {CornerRadius = UDim.new(0, 3)}, close)
    close.Activated:Connect(function()
        gui:Destroy()
        if HubGui == gui then HubGui = nil end
    end)

    local load = make("TextButton", {
        Position = UDim2.fromOffset(12, 66),
        Size = UDim2.new(1, -24, 0, 30),
        BackgroundColor3 = Color3.fromRGB(22, 22, 26),
        BorderSizePixel = 0,
        Text = "Load Script",
        Font = Enum.Font.GothamMedium,
        TextSize = 12,
        TextColor3 = Color3.fromRGB(242, 243, 246),
        AutoButtonColor = false
    }, panel)
    make("UICorner", {CornerRadius = UDim.new(0, 4)}, load)
    make("UIStroke", {Color = Color3.fromRGB(64, 66, 75), Transparency = .3}, load)

    load.MouseEnter:Connect(function()
        load.BackgroundColor3 = Color3.fromRGB(29, 30, 35)
    end)
    load.MouseLeave:Connect(function()
        load.BackgroundColor3 = Color3.fromRGB(22, 22, 26)
    end)

    local loading = false
    load.Activated:Connect(function()
        if loading then return end
        loading = true
        load.Text = "Loading..."
        local ok, loader = pcall(function()
            return assert(loadstring(game:HttpGet("https://raw.githubusercontent.com/Kenniel123/AxonicHubLoader/refs/heads/main/AxonicHubLoader")))
        end)
        if not ok then
            loading = false
            if gui.Parent then load.Text = "Failed - Retry" end
            warn("[Axonic] Loader failed:", loader)
            return
        end
        if not gui.Parent then return end
        if type(env.AxonicWallbangStop) == "function" then
            env.AxonicWallbangStop()
        end
        local success, err = pcall(loader)
        if not success then warn("[Axonic] Hub failed:", err) end
    end)
end

env.AxonicWallbangStop = function()
    stopWallbangDesync()
    if Gun.StartShooting == wallbangStartShooting then
        Gun.StartShooting = OriginalGunStartShooting
    end
    for _, c in ipairs(Connections) do
        c:Disconnect()
    end
    table.clear(Connections)
    for player in pairs(ESPObjects) do
        removeESP(player)
    end
    ESPFolder:Destroy()
    if ClosePopup then
        ClosePopup()
    elseif Gui and Gui.Parent then
        Gui:Destroy()
    end
    if HubGui then
        HubGui:Destroy()
        HubGui = nil
    end
    env.AxonicWallbangStop = nil
end

pcall(hubPopup)
