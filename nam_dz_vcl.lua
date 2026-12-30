-- nam dz vcl | PIXEL HYDRA SMART HOP V5 (Auto Tele + Auto Fight)
local okBoot, errBoot = pcall(function()
    local Players = game:GetService("Players")
    local TeleportService = game:GetService("TeleportService")
    local HttpService = game:GetService("HttpService")
    local Workspace = game:GetService("Workspace")
    local LocalPlayer = Players.LocalPlayer
    local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

    local CFG = {
        PLACE_ID = 6381829480,      -- King Legacy Sea 2
        MAX_PAGES = 6,
        LIMIT = 100,
        LOCK_TIME = 150,            -- 2p30s khoá server đã kiểm tra
        BOSS_LOCK = 1200,           -- 20p khoá server đang đánh boss
        WAIT_BOSS = 300,            -- 5p chờ boss khi cửa sổ QOT mở
        FULL_RETRY = 3,
        FULL_DELAY = 0.5,
        QOT_TOTAL = 6 * 3600,       -- 6h
        WINDOW_NEAR = 20 * 60,      -- <=20p
        WINDOW_HOT = 5 * 60,        -- <=5p
        HYDRA_MIN_HP = 250000,
        STATE_FILE = "nam_dz_vcl_state.json",
        ORBIT_RADIUS = 12,
        ORBIT_HEIGHT = 6,
    }

    local State = {
        Running = true,
        Busy = false,
        Minimized = false,
        Hydra = "CHUA CO",
        SeaKing = "?",
        Chests = 0,
        Op = "IDLE",
        Target = "-",
        Checked = 0,
        Hops = 0,
        Scanned = 0,
        Eligible = 0,
        QotTarget = os.time() + CFG.QOT_TOTAL,
        Mem = {},
        Loot = {
            HydraTail = 0,
            SeaKingFin = 0,
            SeaKingBlood = 0,
            ChestHydraTail = 0,
            ChestSeaKingFin = 0,
            ChestSeaKingBlood = 0,
            ChestsOpened = 0,
        },
        Logs = {},
        Toggle = {
            AutoHop = true,
            AutoFarmHydra = true,   -- Bật mặc định để tự tele & đánh boss
            AutoChest = true,
            AutoWaitBoss = true,
            AutoFruit = false,
            RetryFull = true,
        },
    }

    -- ============================================================
    -- STATE PERSISTENCE (QOT lưu file, không reset khi chạy lại)
    -- ============================================================
    local function loadState()
        local ok, raw = pcall(readfile, CFG.STATE_FILE)
        if ok and type(raw) == "string" and #raw > 2 then
            local ok2, data = pcall(function() return HttpService:JSONDecode(raw) end)
            if ok2 and type(data) == "table" then
                if type(data.qotTarget) == "number" and data.qotTarget > 0 then
                    State.QotTarget = data.qotTarget
                end
                if type(data.mem) == "table" then
                    State.Mem = data.mem
                end
                if type(data.loot) == "table" then
                    for k, v in pairs(data.loot) do
                        if State.Loot[k] ~= nil then
                            State.Loot[k] = tonumber(v) or State.Loot[k]
                        end
                    end
                end
            end
        else
            State.QotTarget = os.time() + CFG.QOT_TOTAL
        end
    end

    local function saveState()
        local data = {
            qotTarget = State.QotTarget,
            mem = State.Mem,
            loot = State.Loot,
        }
        local ok, enc = pcall(function() return HttpService:JSONEncode(data) end)
        if ok then pcall(writefile, CFG.STATE_FILE, enc) end
    end

    local function getQOT()
        local rem = State.QotTarget - os.time()
        if rem <= 0 then
            State.QotTarget = os.time() + CFG.QOT_TOTAL
            rem = CFG.QOT_TOTAL
            saveState()
        end
        return rem
    end

    local function fmtTime(sec)
        sec = math.max(0, math.floor(sec))
        local h = math.floor(sec / 3600)
        local m = math.floor((sec % 3600) / 60)
        local s = sec % 60
        if h > 0 then return string.format("%dh%02dm", h, m) end
        return string.format("%02dm%02ds", m, s)
    end

    -- ============================================================
    -- PIXEL UI
    -- ============================================================
    local old = PlayerGui:FindFirstChild("nam_dz_vcl")
    if old then old:Destroy() end

    local sg = Instance.new("ScreenGui")
    sg.Name = "nam_dz_vcl"
    sg.ResetOnSpawn = false
    sg.IgnoreGuiInset = true
    sg.DisplayOrder = 999
    sg.Parent = PlayerGui

    local PIX = {
        bg     = Color3.fromRGB(12, 14, 18),
        panel  = Color3.fromRGB(20, 24, 32),
        border = Color3.fromRGB(0, 240, 180),
        text   = Color3.fromRGB(220, 240, 230),
        green  = Color3.fromRGB(45, 210, 120),
        yellow = Color3.fromRGB(240, 200, 50),
        red    = Color3.fromRGB(220, 70, 80),
        cyan   = Color3.fromRGB(40, 170, 220),
        purple = Color3.fromRGB(150, 90, 220),
        logbg  = Color3.fromRGB(8, 10, 14),
    }

    local main = Instance.new("Frame")
    main.Name = "Main"
    main.Size = UDim2.new(0, 350, 0, 610)
    main.Position = UDim2.new(0, 12, 0, 45)
    main.BackgroundColor3 = PIX.bg
    main.BorderSizePixel = 0
    main.Active = false
    main.Parent = sg

    local border1 = Instance.new("Frame")
    border1.Size = UDim2.new(1, 4, 1, 4)
    border1.Position = UDim2.new(0, -2, 0, -2)
    border1.BackgroundTransparency = 1
    border1.BorderColor3 = PIX.border
    border1.BorderSizePixel = 2
    border1.Active = false
    border1.Parent = main

    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, 0, 0, 28)
    title.BackgroundColor3 = PIX.panel
    title.Text = " nam dz vcl // PIXEL HYDRA V5 "
    title.TextColor3 = PIX.border
    title.Font = Enum.Font.Arcade
    title.TextScaled = true
    title.Active = false
    title.Parent = main

    local btnMin = Instance.new("TextButton")
    btnMin.Size = UDim2.new(0, 26, 0, 22)
    btnMin.Position = UDim2.new(1, -28, 0, 3)
    btnMin.BackgroundColor3 = PIX.red
    btnMin.Text = "-"
    btnMin.TextColor3 = Color3.new(1, 1, 1)
    btnMin.Font = Enum.Font.Arcade
    btnMin.TextScaled = true
    btnMin.Parent = main

    local statusBox = Instance.new("TextLabel")
    statusBox.Size = UDim2.new(1, -12, 0, 92)
    statusBox.Position = UDim2.new(0, 6, 0, 32)
    statusBox.BackgroundColor3 = PIX.panel
    statusBox.TextColor3 = PIX.text
    statusBox.Font = Enum.Font.Arcade
    statusBox.TextScaled = true
    statusBox.TextXAlignment = Enum.TextXAlignment.Left
    statusBox.TextYAlignment = Enum.TextYAlignment.Top
    statusBox.Text = "Booting..."
    statusBox.Active = false
    statusBox.Parent = main

    -- BẢNG BÁO ĐỒ TRONG RƯƠNG
    local lootBox = Instance.new("Frame")
    lootBox.Size = UDim2.new(1, -12, 0, 66)
    lootBox.Position = UDim2.new(0, 6, 0, 128)
    lootBox.BackgroundColor3 = PIX.panel
    lootBox.BorderSizePixel = 0
    lootBox.Active = false
    lootBox.Parent = main

    local lootTitle = Instance.new("TextLabel")
    lootTitle.Size = UDim2.new(1, 0, 0, 16)
    lootTitle.BackgroundColor3 = Color3.fromRGB(28, 34, 46)
    lootTitle.Text = " [ LOOT REPORT - RƯƠNG HYDRA ] "
    lootTitle.TextColor3 = PIX.yellow
    lootTitle.Font = Enum.Font.Arcade
    lootTitle.TextScaled = true
    lootTitle.Active = false
    lootTitle.Parent = lootBox

    local lootText = Instance.new("TextLabel")
    lootText.Size = UDim2.new(1, -6, 0, 48)
    lootText.Position = UDim2.new(0, 3, 0, 17)
    lootText.BackgroundTransparency = 1
    lootText.TextColor3 = PIX.text
    lootText.Font = Enum.Font.Arcade
    lootText.TextScaled = true
    lootText.TextXAlignment = Enum.TextXAlignment.Left
    lootText.TextYAlignment = Enum.TextYAlignment.Top
    lootText.Text = "Hydra Tail's: 0 | Sea King Fin: 0 | Sea King Blood: 0\nChests Found: 0 | Opened: 0"
    lootText.Active = false
    lootText.Parent = lootBox

    local function bindClick(btn, fn)
        local last = 0
        local function fire()
            local now = os.clock()
            if now - last < 0.25 then return end
            last = now
            pcall(fn)
        end
        btn.Activated:Connect(fire)
        btn.MouseButton1Click:Connect(fire)
    end

    local function mkBtn(txt, x, y, w, h, col, cb)
        local b = Instance.new("TextButton")
        b.Size = UDim2.new(0, w, 0, h)
        b.Position = UDim2.new(0, x, 0, y)
        b.BackgroundColor3 = col
        b.Text = txt
        b.TextColor3 = Color3.new(1, 1, 1)
        b.TextScaled = true
        b.Font = Enum.Font.Arcade
        b.Parent = main
        bindClick(b, cb)
        return b
    end

    mkBtn("HYDRA", 6, 200, 108, 24, PIX.cyan, function()
        State.Op = "SCAN_HYDRA"
        log("Quet Hydra thu cong...")
    end)
    mkBtn("SEA KING", 118, 200, 108, 24, Color3.fromRGB(50, 90, 120), function()
        log("Quet Sea King...")
    end)
    mkBtn("DEPTH K", 230, 200, 108, 24, Color3.fromRGB(50, 90, 120), function()
        log("Depth K mode")
    end)

    local bHop = mkBtn("AUTO HOP: ON", 6, 228, 336, 26, PIX.green, function()
        State.Toggle.AutoHop = not State.Toggle.AutoHop
        State.Running = State.Toggle.AutoHop
        bHop.Text = "AUTO HOP: " .. (State.Toggle.AutoHop and "ON" or "OFF")
        bHop.BackgroundColor3 = State.Toggle.AutoHop and PIX.green or PIX.yellow
    end)

    local bFarm = mkBtn("AUTO FARM HYDRA: ON", 6, 258, 336, 24, PIX.green, function()
        State.Toggle.AutoFarmHydra = not State.Toggle.AutoFarmHydra
        bFarm.Text = "AUTO FARM HYDRA: " .. (State.Toggle.AutoFarmHydra and "ON" or "OFF")
        bFarm.BackgroundColor3 = State.Toggle.AutoFarmHydra and PIX.green or PIX.red
        log("Auto Farm Hydra: " .. tostring(State.Toggle.AutoFarmHydra))
    end)

    local bWait = mkBtn("WAIT BOSS <=5P: ON", 6, 286, 164, 24, PIX.yellow, function()
        State.Toggle.AutoWaitBoss = not State.Toggle.AutoWaitBoss
        bWait.Text = "WAIT BOSS <=5P: " .. (State.Toggle.AutoWaitBoss and "ON" or "OFF")
    end)

    local bFull = mkBtn("RETRY SV FULL 3X", 176, 286, 166, 24, PIX.purple, function()
        State.Toggle.RetryFull = not State.Toggle.RetryFull
        bFull.Text = "RETRY FULL: " .. (State.Toggle.RetryFull and "3X" or "OFF")
    end)

    local bChest = mkBtn("AUTO CHEST: ON", 6, 314, 164, 24, PIX.cyan, function()
        State.Toggle.AutoChest = not State.Toggle.AutoChest
        bChest.Text = "AUTO CHEST: " .. (State.Toggle.AutoChest and "ON" or "OFF")
    end)

    local bFruit = mkBtn("AUTO FRUIT: OFF", 176, 314, 166, 24, Color3.fromRGB(50, 100, 140), function()
        State.Toggle.AutoFruit = not State.Toggle.AutoFruit
        bFruit.Text = "AUTO FRUIT: " .. (State.Toggle.AutoFruit and "ON" or "OFF")
    end)

    mkBtn("RESET HISTORY", 6, 342, 164, 24, Color3.fromRGB(80, 80, 95), function()
        State.Mem = {}
        State.Checked = 0
        State.Hops = 0
        State.Scanned = 0
        saveState()
        log("Da reset lich su server")
    end)

    mkBtn("COPY LOG", 176, 342, 166, 24, PIX.purple, function()
        if setclipboard then pcall(setclipboard, table.concat(State.Logs, "\n")) end
        log("Da copy log")
    end)

    local LogBox = Instance.new("ScrollingFrame")
    LogBox.Size = UDim2.new(1, -12, 0, 200)
    LogBox.Position = UDim2.new(0, 6, 0, 372)
    LogBox.BackgroundColor3 = PIX.logbg
    LogBox.BorderSizePixel = 0
    LogBox.CanvasSize = UDim2.new(0, 0, 0, 0)
    LogBox.AutomaticCanvasSize = Enum.AutomaticSize.Y
    LogBox.ScrollBarThickness = 4
    LogBox.Parent = main

    local ll = Instance.new("UIListLayout")
    ll.Padding = UDim.new(0, 2)
    ll.Parent = LogBox

    local function log(msg)
        local line = string.format("[%s] %s", os.date("%H:%M:%S"), tostring(msg))
        table.insert(State.Logs, line)
        if #State.Logs > 80 then table.remove(State.Logs, 1) end
        print(line)
        for _, c in ipairs(LogBox:GetChildren()) do
            if c:IsA("TextLabel") then c:Destroy() end
        end
        for i = math.max(1, #State.Logs - 12), #State.Logs do
            local l = Instance.new("TextLabel")
            l.Size = UDim2.new(1, -4, 0, 16)
            l.BackgroundTransparency = 1
            l.Text = State.Logs[i]
            l.TextColor3 = PIX.border
            l.TextScaled = true
            l.Font = Enum.Font.Arcade
            l.TextXAlignment = Enum.TextXAlignment.Left
            l.Active = false
            l.Parent = LogBox
        end
    end

    bindClick(btnMin, function()
        State.Minimized = not State.Minimized
        if State.Minimized then
            main.Size = UDim2.new(0, 180, 0, 28)
            statusBox.Visible = false
            lootBox.Visible = false
            LogBox.Visible = false
            for _, ch in ipairs(main:GetChildren()) do
                if ch:IsA("TextButton") and ch ~= btnMin then ch.Visible = false end
            end
            btnMin.Text = "+"
        else
            main.Size = UDim2.new(0, 350, 0, 610)
            statusBox.Visible = true
            lootBox.Visible = true
            LogBox.Visible = true
            for _, ch in ipairs(main:GetChildren()) do
                if ch:IsA("TextButton") and ch ~= btnMin then ch.Visible = true end
            end
            btnMin.Text = "-"
        end
    end)

    -- ============================================================
    -- LOOT SCANNER (Đếm đồ trong rương + túi đồ)
    -- ============================================================
    local function matchLootName(name)
        local low = string.lower(tostring(name or ""))
        if low:find("hydra", 1, true) and low:find("tail", 1, true) then
            return "HydraTail"
        end
        if (low:find("seaking", 1, true) or low:find("sea king", 1, true)) and low:find("fin", 1, true) then
            return "SeaKingFin"
        end
        if (low:find("seaking", 1, true) or low:find("sea king", 1, true)) and low:find("blood", 1, true) then
            return "SeaKingBlood"
        end
        return nil
    end

    local function scanInventoryLoot()
        local counts = { HydraTail = 0, SeaKingFin = 0, SeaKingBlood = 0 }
        local containers = {
            LocalPlayer:FindFirstChild("Backpack"),
            LocalPlayer.Character,
        }
        for _, cont in ipairs(containers) do
            if cont then
                for _, obj in ipairs(cont:GetChildren()) do
                    local hit = matchLootName(obj.Name)
                    if hit then counts[hit] = counts[hit] + 1 end
                    -- Kiểm tra thêm StringValue / Attribute nếu đồ lưu dạng số lượng
                    if obj:IsA("StringValue") then
                        local h2 = matchLootName(obj.Value)
                        if h2 then counts[h2] = counts[h2] + 1 end
                    end
                end
            end
        end
        return counts
    end

    local function scanWorkspaceLoot()
        local counts = { HydraTail = 0, SeaKingFin = 0, SeaKingBlood = 0 }
        for _, obj in ipairs(Workspace:GetDescendants()) do
            if obj:IsA("Model") or obj:IsA("BasePart") or obj:IsA("Tool") or obj:IsA("StringValue") then
                local hit = matchLootName(obj.Name)
                if hit then counts[hit] = counts[hit] + 1 end
            end
            if obj:IsA("ProximityPrompt") then
                local t = tostring(obj.ActionText or "") .. " " .. tostring(obj.ObjectText or "")
                local hit = matchLootName(t)
                if hit then counts[hit] = counts[hit] + 1 end
            end
        end
        return counts
    end

    -- ============================================================
    -- DETECTION
    -- ============================================================
    local function findHydraModel()
        local char = LocalPlayer.Character
        local best = nil
        for _, top in ipairs(Workspace:GetChildren()) do
            if top:IsA("Model") and not (char and top:IsDescendantOf(char)) then
                local nm = string.lower(top.Name)
                local hum = top:FindFirstChildOfClass("Humanoid")
                if hum and hum.Health > 0 then
                    local isHydra = nm:find("hydra", 1, true) ~= nil
                    local isSK = nm:find("seaking", 1, true) ~= nil or nm:find("sea king", 1, true) ~= nil
                    if isHydra or (hum.MaxHealth >= CFG.HYDRA_MIN_HP and not isSK) then
                        best = top
                        State.Hydra = string.format("ALIVE %d/%d", math.floor(hum.Health), math.floor(hum.MaxHealth))
                        break
                    end
                end
            elseif (top:IsA("Folder")) then
                for _, ch in ipairs(top:GetChildren()) do
                    if ch:IsA("Model") then
                        local nm = string.lower(ch.Name)
                        local hum = ch:FindFirstChildOfClass("Humanoid")
                        if hum and hum.Health > 0 then
                            local isHydra = nm:find("hydra", 1, true) ~= nil
                            local isSK = nm:find("seaking", 1, true) ~= nil or nm:find("sea king", 1, true) ~= nil
                            if isHydra or (hum.MaxHealth >= CFG.HYDRA_MIN_HP and not isSK) then
                                best = ch
                                State.Hydra = string.format("ALIVE %d/%d", math.floor(hum.Health), math.floor(hum.MaxHealth))
                                break
                            end
                        end
                    end
                end
            end
            if best then break end
        end
        if not best then State.Hydra = "CHUA CO" end
        return best
    end

    local function detectEnvironment()
        local char = LocalPlayer.Character
        local hydraModel = findHydraModel()
        local skAlive = 0
        local chests = {}
        local fruits = {}

        local function scanObj(o)
            if not o or o == char or (char and o:IsDescendantOf(char)) then return end
            local nm = string.lower(o.Name)
            if o:IsA("Model") then
                local hum = o:FindFirstChildOfClass("Humanoid")
                if hum and hum.Health > 0 then
                    if nm:find("seaking", 1, true) or nm:find("sea king", 1, true) then
                        skAlive = skAlive + 1
                    end
                end
            end
            if o:IsA("BasePart") or o:IsA("Model") then
                if nm:find("chest", 1, true) or nm:find("ruong", 1, true) then
                    table.insert(chests, o)
                elseif nm:find("fruit", 1, true) or nm:find("trai", 1, true) then
                    table.insert(fruits, o)
                end
            end
        end

        for _, top in ipairs(Workspace:GetChildren()) do
            scanObj(top)
            if top:IsA("Folder") or top:IsA("Model") then
                local n = 0
                for _, ch in ipairs(top:GetChildren()) do
                    scanObj(ch)
                    n = n + 1
                    if n >= 150 then break end
                end
            end
        end

        State.SeaKing = tostring(skAlive)
        State.Chests = #chests

        -- Cập nhật báo đồ
        local inv = scanInventoryLoot()
        local ws = scanWorkspaceLoot()
        State.Loot.HydraTail = inv.HydraTail + ws.HydraTail
        State.Loot.SeaKingFin = inv.SeaKingFin + ws.SeaKingFin
        State.Loot.SeaKingBlood = inv.SeaKingBlood + ws.SeaKingBlood
        State.Loot.ChestHydraTail = ws.HydraTail
        State.Loot.ChestSeaKingFin = ws.SeaKingFin
        State.Loot.ChestSeaKingBlood = ws.SeaKingBlood

        return hydraModel, skAlive, chests, fruits
    end

    -- ============================================================
    -- TELE RA BOSS + AUTO ATTACK
    -- ============================================================
    local function getBossRoot(boss)
        if not boss or not boss.Parent then return nil end
        return boss:FindFirstChild("HumanoidRootPart")
            or boss:FindFirstChildWhichIsA("BasePart", true)
    end

    local function getCharRoot()
        local char = LocalPlayer.Character
        if not char then return nil, nil end
        return char:FindFirstChild("HumanoidRootPart"), char
    end

    local function equipBestTool()
        local char = LocalPlayer.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if not hum then return nil end
        local equipped = char:FindFirstChildOfClass("Tool")
        if equipped then return equipped end
        local bp = LocalPlayer:FindFirstChild("Backpack")
        if not bp then return nil end
        local pick = nil
        for _, t in ipairs(bp:GetChildren()) do
            if t:IsA("Tool") then
                local nm = string.lower(t.Name)
                if nm:find("sword", 1, true) or nm:find("katana", 1, true)
                    or nm:find("blade", 1, true) or nm:find("fruit", 1, true)
                    or nm:find("dark", 1, true) or nm:find("dragon", 1, true)
                    or nm:find("venom", 1, true) or nm:find("shadow", 1, true)
                    or nm:find("dough", 1, true) or nm:find("buddha", 1, true)
                    or nm:find("rumble", 1, true) or nm:find("light", 1, true)
                    or nm:find("flame", 1, true) or nm:find("magma", 1, true)
                    or nm:find("ice", 1, true) or nm:find("soul", 1, true) then
                    pick = t
                    break
                end
                pick = pick or t
            end
        end
        if pick then
            pcall(function() hum:EquipTool(pick) end)
            return char:FindFirstChildOfClass("Tool") or pick
        end
        return nil
    end

    local function sendAttackTick(bossRoot, hrp)
        local char = LocalPlayer.Character
        local tool = equipBestTool()

        if tool and tool:IsA("Tool") then
            pcall(function() tool:Activate() end)
        end

        -- Click chuột (kích hoạt đòn đánh tay / fruit)
        pcall(function()
            if mouse1click then
                mouse1click()
            elseif mouse1press and mouse1release then
                mouse1press()
                task.wait(0.02)
                mouse1release()
            elseif VirtualUser and VirtualUser.ClickButton1 then
                VirtualUser:ClickButton1(Vector2.new(0, 0))
            end
        end)

        -- Spam phím kỹ năng King Legacy
        local keys = {"z", "x", "c", "v", "f", "r", "e", "q"}
        for _, k in ipairs(keys) do
            pcall(function()
                if keypress then
                    keypress(0.02, k)
                elseif keyclick then
                    keyclick(k)
                elseif VirtualUser and VirtualUser.ButtonDown and VirtualUser.ButtonUp then
                    VirtualUser:ButtonDown(k)
                    VirtualUser:ButtonUp(k)
                end
            end)
        end

        -- Kích TouchEvent để gây sát thương nếu game dùng Touched
        if bossRoot and hrp and firetouchinterest then
            pcall(firetouchinterest, hrp, bossRoot, 0)
            task.wait(0.01)
            pcall(firetouchinterest, hrp, bossRoot, 1)
        end
    end

    local function farmHydraLoop(boss)
        State.Op = "FARM_HYDRA"
        log("Auto Farm Hydra: bat dau tele & danh boss")

        local tick = 0
        local lastAttack = 0
        local lastEquip = 0

        while State.Running and State.Toggle.AutoHop do
            local hModel = findHydraModel()
            if not hModel then
                log("Hydra da chet")
                break
            end

            local bossRoot = getBossRoot(hModel)
            local hrp, char = getCharRoot()

            if not hrp or not char or not char:FindFirstChildOfClass("Humanoid") or char.Humanoid.Health <= 0 then
                State.Op = "RESPAWN_WAIT"
                task.wait(0.5)
                LocalPlayer.CharacterAdded:Wait()
                task.wait(1)
            else
                if bossRoot and State.Toggle.AutoFarmHydra then
                    tick = tick + 1
                    local now = os.clock()
                    local bPos = bossRoot.Position

                    -- 1. Tele/vòng quanh boss để vừa đánh vừa tránh đòn
                    local angle = tick * 0.15
                    local targetPos = bPos + Vector3.new(
                        math.cos(angle) * CFG.ORBIT_RADIUS,
                        CFG.ORBIT_HEIGHT,
                        math.sin(angle) * CFG.ORBIT_RADIUS
                    )
                    local dist = (hrp.Position - bPos).Magnitude
                    if dist > 60 then
                        -- Tele thẳng tới boss nếu đang ở quá xa
                        pcall(function()
                            hrp.CFrame = CFrame.lookAt(targetPos, bPos)
                        end)
                    else
                        -- Giữ vị trí vòng quanh boss + luôn hướng mặt vào boss
                        pcall(function()
                            hrp.CFrame = CFrame.lookAt(targetPos, bPos)
                        end)
                    end

                    -- 2. Tự trang bị vũ khí định kỳ
                    if now - lastEquip > 1 then
                        lastEquip = now
                        equipBestTool()
                    end

                    -- 3. Auto đánh boss
                    if now - lastAttack > 0.08 then
                        lastAttack = now
                        sendAttackTick(bossRoot, hrp)
                    end
                end
            end

            task.wait(0.05)
        end
        State.Op = "IDLE"
    end

    -- ============================================================
    -- SERVER DISCOVERY & SCORING
    -- ============================================================
    local function httpGet(url)
        if type(request) == "function" then
            local ok, r = pcall(request, { Url = url, Method = "GET" })
            if ok and type(r) == "table" and type(r.Body) == "string" then
                return r.Body
            end
        end
        local ok, r = pcall(function() return game:HttpGet(url) end)
        if ok and type(r) == "string" then return r end
        return nil
    end

    local function cleanMem()
        local now = os.time()
        for id, v in pairs(State.Mem) do
            if now - (v.lastChecked or 0) > (v.ttl or CFG.LOCK_TIME) and now - (v.firstSeen or 0) > 3600 then
                State.Mem[id] = nil
            end
        end
    end

    local function scanServers()
        local list, cursor, seen = {}, nil, {}
        local now = os.time()
        cleanMem()
        for p = 1, CFG.MAX_PAGES do
            local url = string.format(
                "https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Asc&limit=%d",
                CFG.PLACE_ID, CFG.LIMIT
            )
            if cursor then url = url .. "&cursor=" .. HttpService:UrlEncode(cursor) end
            local body = httpGet(url)
            if not body then break end
            local ok, d = pcall(function() return HttpService:JSONDecode(body) end)
            if not ok or type(d) ~= "table" or type(d.data) ~= "table" then break end
            for _, sv in ipairs(d.data) do
                if sv.id and sv.id ~= game.JobId and not seen[sv.id] then
                    seen[sv.id] = true
                    State.Scanned = State.Scanned + 1
                    local pl = sv.playing or 0
                    local mp = sv.maxPlayers or 100
                    local mem = State.Mem[sv.id]
                    if not mem then
                        State.Mem[sv.id] = { firstSeen = now, lastChecked = 0, ttl = CFG.LOCK_TIME, state = "NEW" }
                        mem = State.Mem[sv.id]
                    end
                    local locked = (now - (mem.lastChecked or 0)) < (mem.ttl or CFG.LOCK_TIME)
                    local isFull = pl >= mp
                    if not locked and (not isFull or State.Toggle.RetryFull) then
                        local score = 0
                        if pl >= 2 and pl <= 12 then score = score + 4 end
                        if pl > 12 and pl < mp then score = score + 1 end
                        if isFull then score = score - 1 end
                        local ageBonus = math.min(4, math.floor((now - (mem.firstSeen or now)) / 300))
                        score = score + ageBonus
                        if p >= 4 then score = score + 1 end
                        if mem.state == "PRIMED" then score = score + 5 end
                        table.insert(list, { id = sv.id, full = isFull, score = score, pl = pl })
                    end
                end
            end
            cursor = d.nextPageCursor
            if not cursor then break end
        end
        table.sort(list, function(a, b) return a.score > b.score end)
        State.Eligible = #list
        saveState()
        return list
    end

    local function teleportTo(id, isFull)
        State.Target = tostring(id):sub(1, 8)
        saveState()
        local tries = (isFull and State.Toggle.RetryFull) and CFG.FULL_RETRY or 1
        for i = 1, tries do
            local ok = pcall(function()
                TeleportService:TeleportToPlaceInstance(CFG.PLACE_ID, id, LocalPlayer)
            end)
            if not ok then
                ok = pcall(function()
                    local o = Instance.new("TeleportOptions")
                    o.ServerInstanceId = id
                    TeleportService:TeleportAsync(CFG.PLACE_ID, { LocalPlayer }, o)
                end)
            end
            if ok then
                State.Hops = State.Hops + 1
                State.Mem[id] = State.Mem[id] or { firstSeen = os.time() }
                State.Mem[id].lastChecked = os.time()
                State.Mem[id].ttl = CFG.LOCK_TIME
                saveState()
                log("TP -> " .. State.Target .. " (try " .. i .. ")")
                task.wait(CFG.FULL_DELAY)
                return true
            end
            task.wait(CFG.FULL_DELAY)
        end
        State.Mem[id] = State.Mem[id] or { firstSeen = os.time() }
        State.Mem[id].lastChecked = os.time()
        State.Mem[id].ttl = CFG.LOCK_TIME
        State.Mem[id].state = "FAIL"
        saveState()
        return false
    end

    -- ============================================================
    -- UPDATE UI
    -- ============================================================
    local function updateUI()
        if State.Minimized then return end
        local qot = getQOT()
        local qotTxt = fmtTime(qot)
        local phase = qot <= CFG.WINDOW_HOT and "HOT <=5P" or (qot <= CFG.WINDOW_NEAR and "NEAR <=20P" or "HUNT")

        statusBox.Text = string.format(
            "SEA 2 | Job:%s | Pl:%d\nQOT: %s [%s]\nHydra:%s | SK:%s\nScan:%d | OK:%d | Chk:%d | Hop:%d\nOp:%s | Tgt:%s",
            tostring(game.JobId):sub(1, 6),
            #Players:GetPlayers(),
            qotTxt, phase,
            State.Hydra, State.SeaKing,
            State.Scanned, State.Eligible, State.Checked, State.Hops,
            State.Op, State.Target
        )

        lootText.Text = string.format(
            "Hydra Tail's: %d | Sea King Fin: %d | Sea King Blood: %d\nChests: %d | Opened: %d (Trong rương: %d/%d/%d)",
            State.Loot.HydraTail, State.Loot.SeaKingFin, State.Loot.SeaKingBlood,
            State.Chests, State.Loot.ChestsOpened,
            State.Loot.ChestHydraTail, State.Loot.ChestSeaKingFin, State.Loot.ChestSeaKingBlood
        )
    end

    loadState()
    log("nam dz vcl Pixel V5 khoi dong | QOT con: " .. fmtTime(getQOT()))

    -- Lưu state định kỳ tránh mất khi teleport
    task.spawn(function()
        while true do
            task.wait(10)
            saveState()
        end
    end)

    -- ============================================================
    -- MAIN LOOP
    -- ============================================================
    task.spawn(function()
        task.wait(4)
        while true do
            updateUI()
            local qot = getQOT()
            local nearWindow = qot <= CFG.WINDOW_NEAR
            local hotWindow = qot <= CFG.WINDOW_HOT

            if State.Running and not State.Busy and State.Toggle.AutoHop then
                State.Busy = true
                State.Checked = State.Checked + 1
                State.Op = "PROBE"
                log("Kiem tra server...")
                local hydraModel, skAlive, chests, fruits = detectEnvironment()
                log(string.format("Hydra=%s | SK=%s | Chest=%d", State.Hydra, State.SeaKing, #chests))

                -- 1. Hydra còn sống
                if hydraModel then
                    State.Op = "HOLD_HYDRA"
                    State.Mem[game.JobId] = State.Mem[game.JobId] or { firstSeen = os.time() }
                    State.Mem[game.JobId].lastChecked = os.time()
                    State.Mem[game.JobId].ttl = CFG.BOSS_LOCK
                    State.Mem[game.JobId].state = "BOSS"
                    saveState()
                    log("Hydra song -> Giu server")

                    if State.Toggle.AutoFarmHydra then
                        farmHydraLoop(hydraModel)
                        -- Sau khi boss chết, quét lại rương rơi ra
                        hydraModel, skAlive, chests, fruits = detectEnvironment()
                    else
                        while State.Running and State.Toggle.AutoHop do
                            task.wait(4)
                            hydraModel, skAlive, chests, fruits = detectEnvironment()
                            updateUI()
                            if not hydraModel then break end
                        end
                    end
                end

                -- 2. Thu thập rương
                if #chests > 0 and State.Toggle.AutoChest then
                    State.Op = "AUTO_CHEST"
                    log("Phat hien " .. #chests .. " ruong")
                    for _, c in ipairs(chests) do
                        local hrp = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
                        local part = c:IsA("BasePart") and c or c:FindFirstChildWhichIsA("BasePart", true)
                        if hrp and part then
                            pcall(function()
                                hrp.CFrame = CFrame.new(part.Position + Vector3.new(0, 3, 0))
                            end)
                            task.wait(0.35)
                            local pr = c:FindFirstChildWhichIsA("ProximityPrompt", true)
                            if pr and fireproximityprompt then pcall(fireproximityprompt, pr) end
                            local cd = c:FindFirstChildWhichIsA("ClickDetector", true)
                            if cd and fireclickdetector then pcall(fireclickdetector, cd) end
                            State.Loot.ChestsOpened = State.Loot.ChestsOpened + 1
                            task.wait(0.3)
                        end
                    end
                    detectEnvironment()
                    saveState()
                end

                -- 3. Chờ hay hop
                if not hydraModel and #chests == 0 then
                    if State.Toggle.AutoWaitBoss and (nearWindow or skAlive == 0) then
                        local waitLimit = hotWindow and CFG.WAIT_BOSS or 90
                        State.Op = hotWindow and "WAIT_HOT" or "WAIT_BOSS"
                        log("Giu server cho boss toi da " .. waitLimit .. "s")
                        local w = 0
                        while State.Running and w < waitLimit do
                            task.wait(5)
                            w = w + 5
                            hydraModel, skAlive, chests, fruits = detectEnvironment()
                            updateUI()
                            if hydraModel then
                                if State.Toggle.AutoFarmHydra then
                                    farmHydraLoop(hydraModel)
                                end
                                break
                            end
                            if #chests > 0 then break end
                        end
                    else
                        State.Op = "FAST_SKIP"
                        task.wait(2)
                    end
                end

                -- 4. Ghi nhớ server
                State.Mem[game.JobId] = State.Mem[game.JobId] or { firstSeen = os.time() }
                State.Mem[game.JobId].lastChecked = os.time()
                State.Mem[game.JobId].ttl = CFG.LOCK_TIME
                if skAlive == 0 and not hydraModel then
                    State.Mem[game.JobId].state = "PRIMED"
                else
                    State.Mem[game.JobId].state = "CHECKED"
                end
                saveState()

                -- 5. Quét server & hop tiếp
                if State.Running then
                    State.Op = "DISCOVER"
                    local list = scanServers()
                    log("Quet xong: " .. State.Scanned .. " SV | Kha dung: " .. #list)
                    if #list > 0 then
                        State.Op = "HOPPING"
                        teleportTo(list[1].id, list[1].full)
                        task.wait(6)
                    else
                        State.Op = "NO_SERVER"
                        task.wait(10)
                    end
                end
                State.Busy = false
            end
            task.wait(0.5)
        end
    end)
end)

if not okBoot then
    pcall(function()
        local pg = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")
        local sg = Instance.new("ScreenGui")
        sg.Name = "nam_dz_vcl_ERR"
        sg.ResetOnSpawn = false
        sg.Parent = pg
        local l = Instance.new("TextLabel")
        l.Size = UDim2.new(1, -20, 0, 100)
        l.Position = UDim2.new(0, 10, 0, 80)
        l.BackgroundColor3 = Color3.fromRGB(140, 20, 20)
        l.TextColor3 = Color3.new(1, 1, 1)
        l.Font = Enum.Font.Arcade
        l.TextScaled = true
        l.Text = "BOOT ERR:\n" .. tostring(errBoot)
        l.Parent = sg
        if writefile then pcall(writefile, "nam_dz_vcl_err.txt", tostring(errBoot)) end
    end)
    warn("nam dz vcl boot error:", errBoot)
end
