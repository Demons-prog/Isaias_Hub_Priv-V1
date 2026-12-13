--==================================================
-- ISAÍAS HUB PRIV v2 (ELERIUM) - Optimizado
-- UI: Elerium v2 | Créditos: Isaías
--
-- ÍNDICE (busca el título con Ctrl+F)
--   JUEGO / ESTADO / CARGAR ELERIUM / UTILIDADES
--   REPS · PETS · PET/AURA 2x · FAST PUNCH · BOSSES · REBIRTH
--   JUGADORES / KILL · CONTADOR DE RENAS · EVENTO DE NAVIDAD
--   BARRAS DE VIDA · ANTI LAG · VENTANA ARRASTRABLE · CALCULADORA
--   TELEPORT A PORTALES · GIMNASIO CERO · OPTIMIZAR RENDIMIENTO
--   UI (pestañas) · CONEXIONES y bucles
--
-- Los módulos nuevos usan una sola tabla cada uno (PORTAL, GYM, PERF)
-- para mantener el orden y no pasar el límite de variables locales de Lua.
--==================================================

local env = (getgenv and getgenv()) or _G
if env.IsaiasHubDestroy then pcall(env.IsaiasHubDestroy) end -- evita cargas duplicadas

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local UIS = game:GetService("UserInputService")
local VU = game:GetService("VirtualUser")
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local CollectionService = game:GetService("CollectionService")
local TeleportService = game:GetService("TeleportService")
local VirtualInputManager = game:GetService("VirtualInputManager")
local StarterGui = game:GetService("StarterGui")
local HttpService = game:GetService("HttpService")
local player = Players.LocalPlayer

-- === JUEGO ===
local MUSCLE_LEGENDS_PLACE_ID = 3623096087

if game.PlaceId ~= MUSCLE_LEGENDS_PLACE_ID then
    return warn("[Hub] Solo funciona en Muscle Legends.")
end

-- === ESTADO ===
local State = {
    Alive = true,
    AutoRepFarm = false, RepMode = "normal",
    AutoSell = { Enabled = false, SelectedPets = {}, KeepOnePerType = false },
    AutoEvo = { Enabled = false, SelectedPets = {}, KeepOneBase = false },
    AutoFarmBoss = false,
    BossSelection = { Boss1 = true, Boss2 = true, Boss3 = true, Boss4 = true, Boss5 = true, RainbowBoss = true },
    AutoFarmingNormal = false, AutoFarmingRebirth = false, FastRebirth = false,
    AutoKill = false, AutoWhitelistFriends = true,
    AutoKillWhitelist = {}, -- por UserId
    FastPunch = false, SpamPack = false, SpamPackType = "dano", ShowHealth = false,
    RebirthBoost = true, BoostTerms = {}, AntiLag = false,
    ShowOwnHP = true, ShowBossHP = false,
    KillTarget = nil, KillTargetEnabled = false,
    AutoSpinWheel = false, AntiAFK = true,
    Noclip = false, InfJump = false,
    AutoChristmasBoss = false, AutoChristmasSpots = false,
    AutoEquipWeight = false, ReequipWeightAfterRebirth = true,
    WalkSpeed = nil, JumpPower = nil, LowGraphics = false,
}

local Connections = {}
local function Track(c) table.insert(Connections, c); return c end

-- === CARGAR ELERIUM ===
-- Consejo: reemplaza "main" por el hash de un commit para fijar la versión.
local library
for _, url in ipairs({
    "https://raw.githubusercontent.com/memejames/elerium-v2-ui-library/main/Library",
    "https://raw.githubusercontent.com/memejames/elerium-v2-ui-library//main/Library",
}) do
    local ok, lib = pcall(function() return loadstring(game:HttpGet(url, true))() end)
    if ok and lib then library = lib; break end
end
if not library then
    return warn("[Hub] No se pudo cargar Elerium.")
end

local function Notify(titulo, texto)
    pcall(function()
        StarterGui:SetCore("SendNotification", { Title = titulo, Text = texto, Duration = 4 })
    end)
end

-- === UTILIDADES (con caché) ===
local cache = { hrp = nil, hum = nil }

local function GetCharacter() return player.Character end

local function GetHRP()
    local c = player.Character
    if not c then return nil end
    local h = cache.hrp
    if h and h.Parent == c then return h end
    h = c:FindFirstChild("HumanoidRootPart")
    cache.hrp = h
    return h
end

local function GetHum()
    local c = player.Character
    if not c then return nil end
    local h = cache.hum
    if h and h.Parent == c then return h end
    h = c:FindFirstChildOfClass("Humanoid")
    cache.hum = h
    return h
end

local SUFFIX = { K = 1e3, M = 1e6, B = 1e9, T = 1e12 }
local function ToNum(v)
    if type(v) == "number" then return v end
    if type(v) ~= "string" then return tonumber(v) or 0 end
    local clean = v:gsub(",", "")
    local n = tonumber(clean)
    if n then return n end
    local num, suf = clean:match("^([%d%.]+)%s*(%a+)$")
    local mult = suf and SUFFIX[suf:upper()]
    if num and mult then return (tonumber(num) or 0) * mult end
    return 0
end

local function GetStats() -- devuelve fuerza, rebirths
    local ls = player:FindFirstChild("leaderstats")
    if not ls then return 0, 0 end
    local s, r = ls:FindFirstChild("Strength"), ls:FindFirstChild("Rebirths")
    return s and ToNum(s.Value) or 0, r and ToNum(r.Value) or 0
end
local function GetRequiredStrength(reb) return math.floor(5000 + 2500 * reb) end

-- Remotes en caché
local RemoteCache = {}
local function FindRemote(key, folders, names)
    local r = RemoteCache[key]
    if r and r.Parent then return r end
    for _, fname in ipairs(folders) do
        local f = RS:FindFirstChild(fname)
        if f then
            for _, n in ipairs(names) do
                local o = f:FindFirstChild(n)
                if o and (o:IsA("RemoteEvent") or o:IsA("RemoteFunction")) then
                    RemoteCache[key] = o
                    return o
                end
            end
        end
    end
    return nil
end

local function GetMuscleEvent()
    local e = RemoteCache.muscle
    if e and e.Parent then return e end
    e = player:FindFirstChild("muscleEvent")
    RemoteCache.muscle = e
    return e
end

local function FirePunch()
    local ev = GetMuscleEvent()
    if ev then pcall(function() ev:FireServer("punch", "leftHand"); ev:FireServer("punch", "rightHand") end) end
end

local function FireRep(n)
    local ev = GetMuscleEvent()
    if not ev then return end
    pcall(function() for _ = 1, n or 1 do ev:FireServer("rep") end end)
end

local function CallRemote(remote, action, arg)
    return pcall(function()
        if remote:IsA("RemoteFunction") then remote:InvokeServer(action, arg)
        else remote:FireServer(action, arg) end
    end)
end

local function EquipWeightOnce()
    local bp = player:FindFirstChild("Backpack")
    local char = player.Character
    if not bp or not char then return end
    for _, t in ipairs(bp:GetChildren()) do
        if t:IsA("Tool") and string.find(string.lower(t.Name), "weight", 1, true) then
            t.Parent = char
        end
    end
end

-- Convierte "a, b, c" en un set { ["a"]=true, ... } (minúsculas)
local function ParseNames(text)
    local set = {}
    for name in string.gmatch(text or "", "[^,]+") do
        local clean = string.lower((name:gsub("^%s+", ""):gsub("%s+$", "")))
        if clean ~= "" then set[clean] = true end
    end
    return set
end

-- === RENDIMIENTO (ping / FPS) ===
local Perf = { Ping = nil, Fps = 0, Lag = false }
local pingItem
local function ReadPing()
    if not pingItem then
        pcall(function() pingItem = Stats.Network.ServerStatsItem["Data Ping"] end)
    end
    if pingItem then
        local ok, v = pcall(pingItem.GetValue, pingItem)
        if ok and type(v) == "number" then return v end
    end
    return nil
end

local frames = 0
Track(RunService.Heartbeat:Connect(function() frames = frames + 1 end))

-- === AUTO REP ===
-- Cantidad de reps por tanda y pausa entre tandas (velocidad real aproximada)
local REP_MODES = {
    normal = { batch = 55,  delay = 0.05 }, -- ~1100/s
    fast   = { batch = 100, delay = 0.05 }, -- ~2000/s
    ultra  = { batch = 100, delay = 0.01 }, -- lo máximo que permita el scheduler
}

local repThread = nil
local function StopAutoRep()
    State.AutoRepFarm = false
    Perf.Lag = false
    if repThread then
        pcall(task.cancel, repThread)
        repThread = nil
    end
end

local function StartAutoRep()
    if repThread then pcall(task.cancel, repThread); repThread = nil end
    State.AutoRepFarm = true
    repThread = task.spawn(function()
        local nextPing, lag = 0, false
        while State.Alive and State.AutoRepFarm do
            local now = os.clock()
            if now >= nextPing then -- el ping se revisa cada 0.5s, no en cada tanda
                nextPing = now + 0.5
                local p = ReadPing() or 0
                if p > 500 then lag = true elseif p <= 250 then lag = false end
                Perf.Lag = lag
            end
            if lag then
                task.wait(0.2)
            else
                local m = REP_MODES[State.RepMode] or REP_MODES.normal
                FireRep(m.batch)
                task.wait(m.delay)
            end
        end
    end)
end

-- === PETS ===
local function GetAllPets()
    local out = {}
    local f = player:FindFirstChild("petsFolder")
    if not f then return out end
    for _, s in ipairs(f:GetChildren()) do
        if not string.find(string.lower(s.Name), "aura", 1, true) then
            if s:IsA("Folder") then
                for _, p in ipairs(s:GetChildren()) do out[#out + 1] = p end
            else
                out[#out + 1] = s
            end
        end
    end
    return out
end

-- Se calcula una sola vez por ciclo en vez de por cada mascota
local function GetEquippedSet()
    local set = {}
    local eq = player:FindFirstChild("equippedPets")
    if not eq then return set end
    for _, h in ipairs(eq:GetChildren()) do
        set[h] = true
        for _, d in ipairs(h:GetDescendants()) do
            if d:IsA("ObjectValue") and d.Value then set[d.Value] = true end
        end
    end
    return set
end

local SELL_NAMES = { "sellPetEvent", "sellPetRemote", "sellPet", "sellPetsEvent", "sellPetFunction" }
local EVO_NAMES = { "evolvePetEvent", "evolvePetRemote", "evoPetEvent", "evoPetRemote", "petEvolutionEvent" }
local EQUIP_NAMES = { "equipPetEvent", "equipPetRemote", "equipPet", "EquipPet", "equipPetsEvent", "EquipPetEvent" }

local function GetSellRemote() return FindRemote("sell", { "rEvents" }, SELL_NAMES) end
local function GetEvoRemote() return FindRemote("evo", { "rEvents" }, EVO_NAMES) end
local function GetEquipRemote() return FindRemote("equip", { "rEvents", "Remotes" }, EQUIP_NAMES) end

local function StartAutoSell()
    if State.AutoSell.Enabled then return end
    State.AutoSell.Enabled = true
    task.spawn(function()
        local remote = GetSellRemote()
        if not remote then
            State.AutoSell.Enabled = false
            return Notify("Auto Sell", "Remote de venta no encontrado.")
        end
        while State.Alive and State.AutoSell.Enabled do
            local selected = State.AutoSell.SelectedPets
            if next(selected) then
                local equipped = GetEquippedSet()
                local groups = {}
                for _, p in ipairs(GetAllPets()) do
                    if selected[string.lower(p.Name)] and not equipped[p] then
                        local g = groups[p.Name]
                        if not g then g = {}; groups[p.Name] = g end
                        g[#g + 1] = p
                    end
                end
                for _, list in pairs(groups) do
                    local limit = State.AutoSell.KeepOnePerType and (#list - 1) or #list
                    for i = 1, math.max(0, limit) do
                        if not State.AutoSell.Enabled then break end
                        if list[i] and list[i].Parent then CallRemote(remote, "sellPet", list[i]) end
                        task.wait(0.03)
                    end
                end
            end
            task.wait(0.5)
        end
    end)
end

local function StartAutoEvo()
    if State.AutoEvo.Enabled then return end
    State.AutoEvo.Enabled = true
    task.spawn(function()
        local remote = GetEvoRemote()
        if not remote then
            State.AutoEvo.Enabled = false
            return Notify("Auto Evo", "Remote de evolución no encontrado.")
        end
        while State.Alive and State.AutoEvo.Enabled do
            local selected = State.AutoEvo.SelectedPets
            if next(selected) then
                local groups = {}
                for _, p in ipairs(GetAllPets()) do
                    if selected[string.lower(p.Name)] then
                        local g = groups[p.Name]
                        if not g then g = {}; groups[p.Name] = g end
                        g[#g + 1] = p
                    end
                end
                for _, list in pairs(groups) do
                    local keep = State.AutoEvo.KeepOneBase and 1 or 0
                    for i = 1, #list - keep do
                        if not State.AutoEvo.Enabled then break end
                        if list[i] and list[i].Parent then CallRemote(remote, "evolvePet", list[i]) end
                        task.wait(0.08)
                    end
                end
            end
            task.wait(0.6)
        end
    end)
end

-- Equipa hasta "count" mascotas por nombre; no reenvía las que ya están puestas
local function EquipPetsByName(names, count)
    local folder = player:FindFirstChild("petsFolder")
    local eq = GetEquipRemote()
    if not folder or not eq then return end
    local equipped = GetEquippedSet()
    local n = 0
    local function try(pet)
        if not equipped[pet] then CallRemote(eq, "equipPet", pet) end
        n = n + 1
        return n >= count
    end
    for _, want in ipairs(names) do
        for _, sub in ipairs(folder:GetChildren()) do
            if sub:IsA("Folder") then
                for _, pet in ipairs(sub:GetChildren()) do
                    if pet.Name == want and try(pet) then return end
                end
            elseif sub.Name == want and try(sub) then
                return
            end
        end
    end
end

-- === CHAOS PACK ===
local CHAOS_HEALTH = { "Mighty Monster" }
local CHAOS_DAMAGE = { "Wild Wizard" }

local function EquipChaosPack(tipo)
    if tipo == "vida" then EquipPetsByName(CHAOS_HEALTH, 12)
    elseif tipo == "dano" then EquipPetsByName(CHAOS_DAMAGE, 12) end
end

-- === PET/AURA 2x RENACIMIENTOS ===
local boostWarned = false

-- Equipa hasta "count" pets/auras cuyo nombre (en minúsculas) cumpla matchFn
local function EquipOwned(matchFn, count)
    local folder = player:FindFirstChild("petsFolder")
    local eq = GetEquipRemote()
    if not folder or not eq then return 0 end
    local equipped = GetEquippedSet()
    local n, targets = 0, {}
    local function visit(item)
        if n < count and matchFn(string.lower(item.Name), item) then
            if not equipped[item] then CallRemote(eq, "equipPet", item) end
            n = n + 1
            targets[#targets + 1] = item
        end
    end
    for _, sub in ipairs(folder:GetChildren()) do
        visit(sub)
        if sub:IsA("Folder") then
            for _, it in ipairs(sub:GetChildren()) do visit(it) end
        end
    end
    return n, targets
end

-- true si alguno de los pets/auras dados ya figura como equipado
local function AnyEquipped(list)
    local set = GetEquippedSet()
    for _, p in ipairs(list) do
        if set[p] then return true end
    end
    return false
end

-- Un pet/aura es "de renacimientos" si lo dice el nombre o si su perksFolder tiene un perk con "rebirth"
local function IsRebirthItem(name, item)
    if string.find(name, "rebirth", 1, true) or string.find(name, "renac", 1, true) then return true end
    local pf = item and item:FindFirstChild("perksFolder")
    if pf then
        for _, c in ipairs(pf:GetChildren()) do
            if string.find(string.lower(c.Name), "rebirth", 1, true) then return true end
        end
    end
    return false
end

-- Auras (powerUpsFolder): se equipan con equipPowerUpEvent; se confirma con equippedPowerUp.
-- El formato exacto del remote (FireServer("equipPowerUp", aura)) NO está confirmado: si no se equipa, avisa.
local auraWarned = false
local function EquipRebirthAura()
    local folder = player:FindFirstChild("powerUpsFolder")
    local ev = player:FindFirstChild("equipPowerUpEvent")
    if not folder or not ev then return false end
    local current = player:FindFirstChild("equippedPowerUp")
    local function try(aura)
        if not IsRebirthItem(string.lower(aura.Name), aura) then return false end
        if current and current.Value == aura then return true end
        pcall(function() ev:FireServer("equipPowerUp", aura) end)
        task.wait(0.3)
        if current and current.Value ~= aura and not auraWarned then
            auraWarned = true
            Notify("Rebirth", "Encontré un aura de renacimientos pero el juego no la equipó (formato del remote sin confirmar).")
        end
        return true
    end
    for _, child in ipairs(folder:GetChildren()) do
        if child:IsA("Folder") then
            for _, aura in ipairs(child:GetChildren()) do
                if try(aura) then return true end
            end
        elseif try(child) then
            return true
        end
    end
    return false
end

-- Automático: equipa cualquier pet/aura de renacimientos (hasta 12 pets). Sin opciones.
-- Reintenta hasta 3 veces y espera a que el juego los marque como equipados antes de seguir.
local function EquipRebirthBoost()
    local found = 0
    for _ = 1, 3 do
        local n, targets = EquipOwned(IsRebirthItem, 12)
        found = n
        if n == 0 or AnyEquipped(targets) then break end
        task.wait(0.25)
        if AnyEquipped(targets) then break end
    end
    local auraOk = false
    pcall(function() auraOk = EquipRebirthAura() end)
    if found == 0 and not auraOk and not boostWarned then
        boostWarned = true
        Notify("Rebirth", "No se encontró ningún pet/aura de renacimientos en tu inventario.")
    end
    return found
end

-- === FAST PUNCH / SPAM PACK ===
local fastPunchRunning = false
local function StartFastPunch()
    if fastPunchRunning then return end
    fastPunchRunning = true
    task.spawn(function()
        while State.Alive and State.FastPunch do
            if (Perf.Ping or 0) <= 500 then -- se pausa si hay mucho lag
                local ev = GetMuscleEvent()
                if ev then
                    pcall(function()
                        for _ = 1, 6 do
                            ev:FireServer("punch", "leftHand")
                            ev:FireServer("punch", "rightHand")
                        end
                    end)
                end
                local char, hum = player.Character, GetHum()
                if char and hum and hum.Health > 0 then
                    local punch = char:FindFirstChild("Punch")
                    if not punch then
                        local bp = player:FindFirstChild("Backpack")
                        punch = bp and bp:FindFirstChild("Punch")
                        if punch then pcall(function() hum:EquipTool(punch) end) end
                    end
                    if punch and punch.Parent == char then pcall(function() punch:Activate() end) end
                end
            end
            task.wait(0.03)
        end
        fastPunchRunning = false
    end)
end

-- Mantiene equipado el pack elegido (Daño o Vida); no reenvía las pets que ya están puestas
local spamPackRunning = false
local function StartSpamPack()
    if spamPackRunning then return end
    spamPackRunning = true
    task.spawn(function()
        while State.Alive and State.SpamPack do
            pcall(EquipChaosPack, State.SpamPackType or "dano")
            task.wait(2)
        end
        spamPackRunning = false
    end)
end

-- === POSICIONES / TAGS ===
local function PosOf(inst)
    if not inst then return nil end
    if inst:IsA("BasePart") then return inst.Position end
    if inst:IsA("Attachment") then return inst.WorldPosition end
    if inst:IsA("Model") then
        local ok, cf = pcall(function() return inst:GetPivot() end)
        if ok and cf then return cf.Position end
    end
    local p = inst:FindFirstChildWhichIsA("BasePart", true)
    if p then return p.Position end
    local par = inst.Parent
    if par and par ~= Workspace then return PosOf(par) end
    return nil
end

local function TeleportToPos(pos, up)
    local hrp = GetHRP()
    if hrp and pos then
        hrp.CFrame = CFrame.new(pos + Vector3.new(0, up or 4, 0))
        hrp.AssemblyLinearVelocity = Vector3.zero
        return true
    end
    return false
end

local function TaggedInWorkspace(tag)
    local list = {}
    for _, o in ipairs(CollectionService:GetTagged(tag)) do
        if o:IsDescendantOf(Workspace) then list[#list + 1] = o end
    end
    return list
end

-- === BOSSES ===
local BOSS_DISPLAY = { Boss1 = "Common", Boss2 = "Rare", Boss3 = "Epic", Boss4 = "Legendary", Boss5 = "Mythical", RainbowBoss = "Rainbow" }
local ChestSeen = setmetatable({}, { __mode = "k" }) -- chest -> os.clock() del último intento
local BossCache = setmetatable({}, { __mode = "k" }) -- boss -> { hb, head }

local function MakeHitbox(boss)
    if not boss then return nil end
    local e = boss:FindFirstChild("Hitbox")
    if e and e:IsA("BasePart") then return e end
    local base = boss:FindFirstChild("BossDamageHitbox", true) or boss:FindFirstChild("HumanoidRootPart", true) or boss.PrimaryPart or boss:FindFirstChildWhichIsA("BasePart")
    if not base then return nil end
    local hb = Instance.new("Part")
    hb.Name = "Hitbox"; hb.Size = Vector3.new(12, 12, 12); hb.Transparency = 1
    hb.CanCollide = false; hb.CanTouch = true; hb.Massless = true; hb.Anchored = false
    hb.CFrame = base.CFrame
    local w = Instance.new("WeldConstraint"); w.Part0 = base; w.Part1 = hb; w.Parent = hb
    hb.Parent = boss
    return hb
end

-- Busca hitbox y cabeza una sola vez por boss (antes se buscaba en cada vuelta)
local function BossParts(boss)
    local c = BossCache[boss]
    if c and c.hb and c.hb.Parent then return c end
    c = c or {}
    local hb = boss:FindFirstChild("BossDamageHitbox", true)
    if not (hb and hb:IsA("BasePart")) then hb = MakeHitbox(boss) end
    c.hb = hb
    c.head = boss:FindFirstChild("Head", true)
    BossCache[boss] = c
    return c
end

local function GetBossList()
    local list, seen = {}, {}
    local function add(c)
        if not seen[c] and State.BossSelection[c.Name] then
            seen[c] = true
            list[#list + 1] = c
        end
    end
    local ev = Workspace:FindFirstChild("Events")
    local arena = ev and ev:FindFirstChild("BossArena")
    if arena then
        for _, c in ipairs(arena:GetChildren()) do
            if c:IsA("Model") then add(c) end
        end
    end
    for _, c in ipairs(CollectionService:GetTagged("BossEventBoss")) do add(c) end
    return list
end

local function GetBossHealth(boss)
    local s = boss:FindFirstChild("stats")
    local hp = s and s:FindFirstChild("Health")
    if hp and hp:IsA("ValueBase") and type(hp.Value) == "number" then return hp.Value end
    local hum = boss:FindFirstChildOfClass("Humanoid")
    if hum then return hum.Health end
    return nil
end

local function AttackTarget(parts)
    local hrp, hum = GetHRP(), GetHum()
    if not hrp or not hum or hum.Health <= 0 then return end
    local hitbox = parts.hb
    if not hitbox then return end
    local char = player.Character
    local punch = char:FindFirstChild("Punch")
    if not punch then
        local bp = player:FindFirstChild("Backpack")
        punch = bp and bp:FindFirstChild("Punch")
        if punch then hum:EquipTool(punch) end
    end
    local head = parts.head
    local pos = (head and head.Parent) and head.Position or (hitbox.Position + Vector3.new(0, hitbox.Size.Y * 0.35, 0))
    hrp.CFrame = CFrame.lookAt(pos + Vector3.new(0, 8, 0), pos)
    hrp.AssemblyLinearVelocity = Vector3.zero
    hrp.AssemblyAngularVelocity = Vector3.zero
    if type(firetouchinterest) == "function" then
        local lh, rh = char:FindFirstChild("LeftHand"), char:FindFirstChild("RightHand")
        if lh and rh then
            pcall(function()
                firetouchinterest(hitbox, rh, 0); firetouchinterest(hitbox, rh, 1)
                firetouchinterest(hitbox, lh, 0); firetouchinterest(hitbox, lh, 1)
            end)
        end
    end
    FirePunch()
    if punch and punch.Parent == char then pcall(function() punch:Activate() end) end
end

local function ClaimChest(chest, prompt, part)
    ChestSeen[chest] = os.clock()
    task.wait(0.3)
    local hrp = GetHRP()
    if hrp and part.Parent then
        pcall(function()
            hrp.CFrame = CFrame.lookAt(part.Position + Vector3.new(0, 3, 4), part.Position)
            hrp.AssemblyLinearVelocity = Vector3.zero
        end)
    end
    task.wait(0.2)
    for _ = 1, 6 do
        if not State.AutoFarmBoss or not chest.Parent then break end
        local ok = false
        if prompt and prompt.Parent and type(fireproximityprompt) == "function" then
            ok = pcall(fireproximityprompt, prompt)
        end
        if not ok then
            pcall(function()
                VirtualInputManager:SendKeyEvent(true, Enum.KeyCode.E, false, game)
                task.wait(0.1)
                VirtualInputManager:SendKeyEvent(false, Enum.KeyCode.E, false, game)
            end)
        end
        task.wait(0.5)
    end
end

local function FindChest()
    local now = os.clock()
    for _, c in ipairs(CollectionService:GetTagged("BossEventChest")) do
        local seen = ChestSeen[c]
        if c:IsDescendantOf(Workspace) and not (seen and now - seen < 30) then -- reintenta tras 30s
            local p = c:FindFirstChild("bossChestPrompt", true)
            local part = p and p.Parent or c:FindFirstChildWhichIsA("BasePart", true)
            if part and part:IsA("BasePart") then return c, p, part end
        end
    end
    return nil
end

local bossRunning = false
local function StartBossFarm()
    if bossRunning then return end
    bossRunning = true
    task.spawn(function()
        while State.Alive and State.AutoFarmBoss do
            pcall(function()
                local chest, prompt, part = FindChest()
                if chest and part then ClaimChest(chest, prompt, part); return end
                local hrp = GetHRP()
                local best, bestD = nil, math.huge
                for _, b in ipairs(GetBossList()) do
                    local hp = GetBossHealth(b)
                    if hp == nil or hp > 0 then
                        local pos = PosOf(b)
                        local d = (hrp and pos) and (hrp.Position - pos).Magnitude or 0
                        if d < bestD then best = b; bestD = d end
                    end
                end
                if best then AttackTarget(BossParts(best)) end
            end)
            task.wait(0.03)
        end
        bossRunning = false
    end)
end

-- === REBIRTH ===
local REBIRTH_PACK_PETS = { "Swift Samurai", "Omega Overlord", "Mythic Boss Pet", "Legendary Boss Pet", "Rainbow Boss Pet", "Zeus Spark", "Epic Boss Pet" }
local rebirthRunning = {}

local function DoRebirthLoop(flagKey, usePacks, fast)
    if rebirthRunning[flagKey] then return end
    rebirthRunning[flagKey] = true
    task.spawn(function()
        while State.Alive and State[flagKey] do
            if usePacks then pcall(EquipPetsByName, REBIRTH_PACK_PETS, 12) end
            if State.ReequipWeightAfterRebirth then pcall(EquipWeightOnce) end -- sin pesa no suben las reps
            task.wait(fast and 0.35 or 0.5) -- deja que el juego registre los pets antes de farmear
            local _, reb = GetStats()
            local need = GetRequiredStrength(reb)
            local batch, delay = fast and 100 or 31, fast and 0.01 or 0.05
            local tick = 0
            while State.Alive and State[flagKey] do
                local str = GetStats()
                if str >= need then break end
                tick = tick + 1
                if fast and tick % 25 == 0 then -- si hay mucho lag, frena para no saturar el servidor
                    local ok, ping = pcall(function() return Stats.Network.ServerStatsItem["Data Ping"]:GetValue() end)
                    if ok and ping and ping > 500 then task.wait(0.2) end
                end
                FireRep(batch)
                task.wait(delay)
            end
            if not (State.Alive and State[flagKey]) then break end

            -- Con la fuerza lista, equipa solo los pets/auras x2 de renacimientos (en todos los modos).
            -- Los de repetición se equiparon antes, al inicio del ciclo.
            pcall(EquipRebirthBoost)
            task.wait(0.4)

            local before = select(2, GetStats())
            local rr = FindRemote("rebirth", { "rEvents" }, { "rebirthRemote" })
            if not rr then
                Notify("Rebirth", "rebirthRemote no encontrado.")
                State[flagKey] = false
                break
            end

            local attempts = 0
            repeat
                pcall(function()
                    if rr:IsA("RemoteFunction") then rr:InvokeServer("rebirthRequest")
                    else rr:FireServer("rebirthRequest") end
                end)
                task.wait(fast and 0.1 or 0.3)
                attempts = attempts + 1
            until select(2, GetStats()) > before or not State[flagKey] or attempts > 20

            if State.ReequipWeightAfterRebirth then
                task.wait(0.5)
                pcall(EquipWeightOnce)
            end
            task.wait(fast and 0.3 or 1)
        end
        rebirthRunning[flagKey] = nil
    end)
end

-- === JUGADORES / KILL ===
local function IsFriend(plr)
    local ok, r = pcall(function() return player:IsFriendsWith(plr.UserId) end)
    return ok and r
end

local function AddFriendsToWhitelist()
    local n = 0
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= player and not State.AutoKillWhitelist[plr.UserId] and IsFriend(plr) then
            State.AutoKillWhitelist[plr.UserId] = true
            n = n + 1
        end
    end
    return n
end

Track(Players.PlayerAdded:Connect(function(plr)
    if State.AutoWhitelistFriends and IsFriend(plr) then
        State.AutoKillWhitelist[plr.UserId] = true
    end
end))

local function FindPlayerByName(txt)
    if not txt or txt == "" then return nil end
    local exact = Players:FindFirstChild(txt)
    if exact then return exact end
    local low = string.lower(txt)
    for _, p in ipairs(Players:GetPlayers()) do
        if string.sub(string.lower(p.Name), 1, #low) == low or string.sub(string.lower(p.DisplayName), 1, #low) == low then
            return p
        end
    end
    return nil
end

local function HitPlayer(plr)
    local char = player.Character
    local hrp = GetHRP()
    if not hrp or not plr or not plr.Character then return false end
    local tchar = plr.Character
    local thrp = tchar:FindFirstChild("HumanoidRootPart")
    local hum = tchar:FindFirstChildOfClass("Humanoid")
    if not (thrp and hum and hum.Health > 0) then return false end
    if tchar:FindFirstChildOfClass("ForceField") then return false end -- zona segura
    hrp.CFrame = thrp.CFrame * CFrame.new(0, 0, 2)
    task.wait(0.05)
    if hum.Health > 0 then
        FirePunch()
        local punch = char:FindFirstChild("Punch")
        if punch then pcall(function() punch:Activate() end) end
    end
    return true
end

-- === CONTADOR DE RENAS ===
local RENA_FILE = "IsaiasHub_Renas.json"
local RenaCounter = { Name = nil, Source = nil, Last = nil, Total = 0, Log = {}, Warm = 0 }

local function RenaFmt(n)
    n = n or 0
    if n >= 1e12 then return string.format("%.2fT", n / 1e12)
    elseif n >= 1e9 then return string.format("%.2fB", n / 1e9)
    elseif n >= 1e6 then return string.format("%.2fM", n / 1e6)
    elseif n >= 1e3 then return string.format("%.2fK", n / 1e3)
    else return string.format("%.0f", n) end
end

local function RenaLoad()
    if not (isfile and readfile) then return end
    pcall(function()
        if not isfile(RENA_FILE) then return end
        local data = HttpService:JSONDecode(readfile(RENA_FILE))
        if type(data) ~= "table" then return end
        if type(data.Log) == "table" then
            for k, v in pairs(data.Log) do
                local key, val = tonumber(k), tonumber(v)
                if key and val then RenaCounter.Log[key] = val end
            end
        end
        if type(data.Name) == "string" and data.Name ~= "" then RenaCounter.Name = data.Name end
    end)
end

local function RenaSave()
    if not writefile then return end
    pcall(function()
        local log = {}
        for k, v in pairs(RenaCounter.Log) do log[tostring(k)] = v end
        writefile(RENA_FILE, HttpService:JSONEncode({ Name = RenaCounter.Name or "", Log = log }))
    end)
end

local function RenaPrune() -- borra registros de más de 31 días
    local limit = math.floor((os.time() - 31 * 86400) / 60)
    for k in pairs(RenaCounter.Log) do
        if k < limit then RenaCounter.Log[k] = nil end
    end
end

local function RenaSum(seconds)
    local from = math.floor((os.time() - seconds) / 60)
    local s = 0
    for k, v in pairs(RenaCounter.Log) do
        if k >= from then s = s + v end
    end
    return s
end

local RENA_KEYS = { "reindeer", "deer", "renas", "rena" }
local function RenaMatch(n)
    for _, k in ipairs(RENA_KEYS) do
        if string.find(n, k, 1, true) then return true end
    end
    return false
end

-- El valor encontrado se guarda; solo se vuelve a escanear si desaparece (máx. cada 30s)
local renaValue, renaScanAt = nil, 0
local function RenaFind()
    if renaValue and renaValue.Parent then return renaValue end
    renaValue = nil
    if os.clock() - renaScanAt < 30 then return nil end
    renaScanAt = os.clock()
    local want = RenaCounter.Name and string.lower(RenaCounter.Name) or nil
    local ls = player:FindFirstChild("leaderstats")
    for _, root in ipairs({ ls or player, player }) do
        for _, d in ipairs(root:GetDescendants()) do
            if d:IsA("IntValue") or d:IsA("NumberValue") then
                local n = string.lower(d.Name)
                if (want and n == want) or (not want and RenaMatch(n)) then
                    renaValue = d
                    return d
                end
            end
        end
    end
    return nil
end

local function RenaTick()
    local v = RenaFind()
    local cur
    if v then
        RenaCounter.Source = v.Name
        cur = tonumber(v.Value) or 0
    else
        local n = 0
        for _, p in ipairs(GetAllPets()) do
            if RenaMatch(string.lower(p.Name)) then n = n + 1 end
        end
        RenaCounter.Source = "Mascotas reno (inventario)"
        cur = n
    end
    RenaCounter.Total = cur
    RenaCounter.Warm = RenaCounter.Warm + 1
    -- solo cuenta lo que sube (y no en las primeras lecturas, mientras carga el inventario)
    if RenaCounter.Warm > 2 and RenaCounter.Last and cur > RenaCounter.Last then
        local bucket = math.floor(os.time() / 60)
        RenaCounter.Log[bucket] = (RenaCounter.Log[bucket] or 0) + (cur - RenaCounter.Last)
    end
    RenaCounter.Last = cur
end

local function RenaText()
    if not RenaCounter.Source then
        return "No se encontró el valor de renas. Escribe su nombre exacto abajo."
    end
    return string.format(
        "Fuente: %s\nActual: %s\nÚltima hora: +%s\nÚltimo día: +%s\nÚltima semana: +%s\nÚltimo mes: +%s",
        RenaCounter.Source,
        RenaFmt(RenaCounter.Total),
        RenaFmt(RenaSum(3600)),
        RenaFmt(RenaSum(86400)),
        RenaFmt(RenaSum(7 * 86400)),
        RenaFmt(RenaSum(30 * 86400))
    )
end

RenaLoad()

-- === EVENTO DE NAVIDAD ===
local function TeleportToTag(tag, label)
    local target = TaggedInWorkspace(tag)[1]
    if target and TeleportToPos(PosOf(target)) then
        Notify("Navidad", "Teletransportado: " .. label)
    else
        Notify("Navidad", label .. " no encontrado ahora mismo.")
    end
end

local function FirePromptsIn(inst)
    if type(fireproximityprompt) ~= "function" then return false end
    local prompts = {}
    if inst:IsA("ProximityPrompt") then
        prompts[1] = inst
    else
        for _, d in ipairs(inst:GetDescendants()) do
            if d:IsA("ProximityPrompt") then prompts[#prompts + 1] = d end
        end
    end
    local fired = false
    for _, p in ipairs(prompts) do
        if p.Enabled then
            pcall(fireproximityprompt, p)
            fired = true
        end
    end
    return fired
end

local function OpenAdventCalendar()
    local target = TaggedInWorkspace("AdventCalendarPrompt")[1]
    if not target then
        return Notify("Navidad", "Calendario de adviento no encontrado ahora mismo.")
    end
    TeleportToPos(PosOf(target), 3)
    task.wait(0.4)
    if FirePromptsIn(target) then
        Notify("Navidad", "Calendario de adviento activado.")
    else
        Notify("Navidad", "Estás junto al calendario: pulsa el botón del juego para abrirlo.")
    end
end

local christmasBossRunning = false
local function StartChristmasBossFarm()
    if christmasBossRunning then return end
    christmasBossRunning = true
    task.spawn(function()
        local lastChest = setmetatable({}, { __mode = "k" })
        while State.Alive and State.AutoChristmasBoss do
            pcall(function()
                local hrp = GetHRP()
                local best, bestD = nil, math.huge
                for _, b in ipairs(TaggedInWorkspace("ChristmasBoss")) do
                    local model = b:IsA("Model") and b or (b:FindFirstAncestorOfClass("Model") or b)
                    local hp = GetBossHealth(model)
                    if hp == nil or hp > 0 then
                        local pos = PosOf(model)
                        local d = (hrp and pos) and (hrp.Position - pos).Magnitude or 0
                        if d < bestD then best, bestD = model, d end
                    end
                end
                if best then
                    AttackTarget(BossParts(best))
                    return
                end
                -- sin boss vivo: reclama los cofres activos
                for _, spot in ipairs(TaggedInWorkspace("ChristmasBossChestSpot")) do
                    if not State.AutoChristmasBoss then return end
                    if not lastChest[spot] or os.clock() - lastChest[spot] > 20 then
                        local prompt = spot:IsA("ProximityPrompt") and spot or spot:FindFirstChildWhichIsA("ProximityPrompt", true)
                        if prompt and prompt.Enabled then
                            lastChest[spot] = os.clock()
                            TeleportToPos(PosOf(spot), 3)
                            task.wait(0.3)
                            for _ = 1, 4 do
                                FirePromptsIn(spot)
                                task.wait(0.4)
                            end
                        end
                    end
                end
            end)
            task.wait(0.05)
        end
        christmasBossRunning = false
    end)
end

local christmasSpotsRunning = false
local function StartChristmasSpots()
    if christmasSpotsRunning then return end
    christmasSpotsRunning = true
    task.spawn(function()
        while State.Alive and State.AutoChristmasSpots do
            for _, spot in ipairs(TaggedInWorkspace("ChristmasQuestSpot")) do
                if not (State.Alive and State.AutoChristmasSpots) then break end
                pcall(function()
                    local pos = PosOf(spot)
                    if pos then
                        TeleportToPos(pos, 3)
                        task.wait(0.25)
                        FirePromptsIn(spot)
                        task.wait(0.25)
                    end
                end)
            end
            task.wait(1)
        end
        christmasSpotsRunning = false
    end)
end

-- === BARRAS DE VIDA (tu personaje + bosses) ===
-- Todo va dentro de la tabla HP para no pasar el límite de variables locales de Lua.
local HP = { ownBar = nil, bossBars = setmetatable({}, { __mode = "k" }), maxSeen = setmetatable({}, { __mode = "k" }) }
local HP_SUFFIXES = { "", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc" }

-- Abrevia como en el juego: 800Qa, 1.5T, 25K...
function HP.Format(n)
    n = tonumber(n) or 0
    local neg = n < 0
    n = math.abs(n)
    local i = 1
    while n >= 1000 and i < #HP_SUFFIXES do
        n = n / 1000
        i = i + 1
    end
    local s
    if i == 1 and n >= 100 then s = tostring(math.floor(n))
    else s = string.format("%.2f", n):gsub("%.?0+$", "") end
    return (neg and "-" or "") .. s .. HP_SUFFIXES[i]
end

function HP.Make(adornee, width)
    local bb = Instance.new("BillboardGui")
    bb.Name = "IsaiasHP"; bb.Adornee = adornee; bb.AlwaysOnTop = true
    bb.Size = UDim2.fromOffset(width or 120, 22); bb.StudsOffset = Vector3.new(0, 3, 0)
    local bg = Instance.new("Frame")
    bg.Size = UDim2.fromScale(1, 1); bg.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
    bg.BorderSizePixel = 0; bg.Parent = bb
    local fill = Instance.new("Frame")
    fill.Name = "Fill"; fill.Size = UDim2.fromScale(1, 1); fill.BorderSizePixel = 0
    fill.BackgroundColor3 = Color3.fromRGB(60, 200, 80); fill.Parent = bg
    local txt = Instance.new("TextLabel")
    txt.Name = "Txt"; txt.Size = UDim2.fromScale(1, 1); txt.BackgroundTransparency = 1
    txt.TextColor3 = Color3.new(1, 1, 1); txt.TextStrokeTransparency = 0.5
    txt.TextScaled = true; txt.Font = Enum.Font.GothamBold; txt.Parent = bg
    bb.Parent = adornee
    return bb
end

function HP.Update(bb, cur, max)
    local fill, txt = bb:FindFirstChild("Fill", true), bb:FindFirstChild("Txt", true)
    if not (fill and txt) then return end
    local frac = (max and max > 0) and math.clamp(cur / max, 0, 1) or 0
    fill.Size = UDim2.fromScale(frac, 1)
    fill.BackgroundColor3 = Color3.fromRGB(math.floor(220 * (1 - frac) + 40), math.floor(200 * frac + 20), 40)
    txt.Text = HP.Format(cur) .. " / " .. HP.Format(max or 0)
end

function HP.BossMax(boss, hp)
    local s = boss:FindFirstChild("stats")
    local m = s and (s:FindFirstChild("MaxHealth") or s:FindFirstChild("MaxHP"))
    if m and m:IsA("ValueBase") and type(m.Value) == "number" then return m.Value end
    local hum = boss:FindFirstChildOfClass("Humanoid")
    if hum and not (s and s:FindFirstChild("Health")) then return hum.MaxHealth end
    HP.maxSeen[boss] = math.max(HP.maxSeen[boss] or 0, hp) -- sin dato de máximo: usa el mayor visto
    return HP.maxSeen[boss]
end

function HP.ClearBossBars()
    for b, bb in pairs(HP.bossBars) do
        pcall(function() bb:Destroy() end)
        HP.bossBars[b] = nil
    end
end

function HP.ClearBars()
    if HP.ownBar then pcall(function() HP.ownBar:Destroy() end); HP.ownBar = nil end
    HP.ClearBossBars()
end

-- === ANTI LAG (pantalla negra) ===
local antiLagGui = nil

local function GetHubGuiParent()
    local cg = game:GetService("CoreGui")
    local parents = { cg }
    if gethui then
        local ok, h = pcall(gethui)
        if ok and h then parents[#parents + 1] = h end
    end
    for _, par in ipairs(parents) do
        local g = par:FindFirstChild("imgui")
        if g then return g, par end
    end
    return nil, parents[#parents]
end

local function SetAntiLag(on)
    State.AntiLag = on and true or false
    if on then
        if antiLagGui then return end
        pcall(function()
            local hubGui, parent = GetHubGuiParent()
            if hubGui then pcall(function() hubGui.DisplayOrder = 10 end) end -- el menú queda encima
            local gui = Instance.new("ScreenGui")
            gui.Name = "IsaiasAntiLag"
            gui.IgnoreGuiInset = true
            gui.ResetOnSpawn = false
            gui.DisplayOrder = -10
            local f = Instance.new("Frame")
            f.Size = UDim2.fromScale(1, 1)
            f.BackgroundColor3 = Color3.new(0, 0, 0)
            f.BorderSizePixel = 0
            f.Parent = gui
            local t = Instance.new("TextLabel")
            t.Size = UDim2.new(1, 0, 0, 30)
            t.Position = UDim2.new(0, 0, 1, -40)
            t.BackgroundTransparency = 1
            t.TextColor3 = Color3.fromRGB(120, 120, 120)
            t.TextSize = 16
            t.Text = "Anti Lag activo"
            t.Parent = f
            gui.Parent = parent
            antiLagGui = gui
        end)
        pcall(function() RunService:Set3dRenderingEnabled(false) end) -- deja de dibujar el mundo
    else
        if antiLagGui then pcall(function() antiLagGui:Destroy() end); antiLagGui = nil end
        pcall(function() RunService:Set3dRenderingEnabled(true) end)
    end
end

-- === TELEPORT A PORTALES ===
-- Busca en el mapa todo lo que se llame "portal" (y objetos con tags que lo contengan).
local PORTAL = { List = {}, Items = {}, Selected = nil }

local function HasWord(inst, words)
    local n = string.lower(inst.Name)
    for _, w in ipairs(words) do
        if string.find(n, w, 1, true) then return true end
    end
    return false
end

-- true si ningún ancestro (Model/Part) coincide también: así cada portal sale una sola vez
local function IsTopmostMatch(inst, words)
    local p = inst.Parent
    while p and p ~= Workspace do
        if (p:IsA("Model") or p:IsA("BasePart")) and HasWord(p, words) then return false end
        p = p.Parent
    end
    return true
end

-- "zeroDegreesGymCircle" -> "Zero Degrees Gym Circle"
local function PrettyName(n)
    local s = n:gsub("(%l)(%u)", "%1 %2")
    s = s:gsub("^%l", string.upper)
    return s
end

-- Fuentes reales del juego: Workspace.areaCircles (portales de áreas), Workspace.areaTeleportParts
-- y objetos con el tag "Portal". Si no hay ninguno, cae al escaneo por nombre.
function PORTAL.Scan()
    local found, seen = {}, {}
    local function add(inst)
        if inst and not seen[inst] and #found < 60 then
            seen[inst] = true
            local base = PrettyName(inst.Name)
            if string.find(string.lower(inst.Name), "^areacircle") then -- nombre genérico: usa el cartel si existe
                local lbl = inst:FindFirstChild("priceLabel", true)
                if lbl and lbl:IsA("TextLabel") and lbl.Text ~= "" then base = base .. " - " .. string.sub(lbl.Text, 1, 24) end
            end
            found[#found + 1] = { inst = inst, base = base }
        end
    end
    for _, folderName in ipairs({ "areaCircles", "areaTeleportParts" }) do
        local f = Workspace:FindFirstChild(folderName)
        if f then
            for _, c in ipairs(f:GetChildren()) do
                if c:IsA("Model") or c:IsA("BasePart") then add(c) end
            end
        end
    end
    for _, o in ipairs(TaggedInWorkspace("Portal")) do add(o) end
    if #found == 0 then return PORTAL.ScanByName() end
    local counts, out = {}, {}
    for _, it in ipairs(found) do
        counts[it.base] = (counts[it.base] or 0) + 1
        local label = counts[it.base] == 1 and it.base or (it.base .. " (" .. counts[it.base] .. ")")
        out[#out + 1] = { label = label, inst = it.inst }
    end
    PORTAL.List = out
    return out
end

function PORTAL.ScanByName()
    local words, found, seen = { "portal" }, {}, {}
    local list = Workspace:GetDescendants()
    for i, d in ipairs(list) do
        if (d:IsA("Model") or d:IsA("BasePart")) and HasWord(d, words) and IsTopmostMatch(d, words) then
            seen[d] = true
            found[#found + 1] = d
            if #found >= 60 then break end
        end
        if i % 4000 == 0 then task.wait() end -- no congela el juego en mapas grandes
    end
    for _, tag in ipairs(CollectionService:GetAllTags()) do
        if string.find(string.lower(tag), "portal", 1, true) then
            for _, o in ipairs(TaggedInWorkspace(tag)) do
                if not seen[o] and #found < 60 then seen[o] = true; found[#found + 1] = o end
            end
        end
    end
    -- nombres únicos para el menú
    local counts, out = {}, {}
    for _, inst in ipairs(found) do
        local base = inst.Name
        counts[base] = (counts[base] or 0) + 1
        local label = counts[base] == 1 and base or (base .. " (" .. counts[base] .. ")")
        out[#out + 1] = { label = label, inst = inst }
    end
    PORTAL.List = out
    return out
end

-- onTop = false: te deja junto al portal sin cruzarlo | true: te pone encima (lo activa)
function PORTAL.GoTo(label, onTop)
    for _, it in ipairs(PORTAL.List) do
        if it.label == label then
            local pos = it.inst.Parent and PosOf(it.inst)
            local target = pos and (onTop and pos or (pos + Vector3.new(6, 0, 0)))
            if target and TeleportToPos(target, onTop and 3 or 4) then
                Notify("Teleport", (onTop and "Entrando a: " or "Estás junto a: ") .. label)
            else
                Notify("Teleport", label .. " ya no está disponible. Reescanea.")
            end
            return
        end
    end
end

-- === GIMNASIO CERO (Auto Squat / Auto Lift) ===
-- Las máquinas viven en Workspace.machinesFolder. Se buscan las de squat/lift y se prefieren las que
-- tengan "zero/zd/cero/frost/degree" en su nombre o en el de algún contenedor.
local GYM = { Mode = nil, Running = false }
local GYM_ZERO_WORDS = { "zero", "zd", "cero", "frost", "degree" }
local GYM_KIND_WORDS = { squat = { "squat" }, lift = { "lift" } }

-- Devuelve (máquinas del gimnasio cero, todas las que coinciden con squat/lift)
function GYM.Machines(kind)
    local words = GYM_KIND_WORDS[kind]
    local root = Workspace:FindFirstChild("machinesFolder") or Workspace
    local all, zero = {}, {}
    for i, d in ipairs(root:GetDescendants()) do
        if (d:IsA("Model") or d:IsA("BasePart")) and HasWord(d, words) and IsTopmostMatch(d, words) then
            all[#all + 1] = d
            local p = d
            while p and p ~= Workspace do
                if HasWord(p, GYM_ZERO_WORDS) then zero[#zero + 1] = d; break end
                p = p.Parent
            end
        end
        if i % 4000 == 0 then task.wait() end
    end
    return zero, all
end

function GYM.Use(machine)
    FirePromptsIn(machine)
    if type(fireclickdetector) == "function" then
        for _, d in ipairs(machine:GetDescendants()) do
            if d:IsA("ClickDetector") then pcall(fireclickdetector, d) end
        end
    end
end

function GYM.Start(kind)
    GYM.Mode = kind
    if GYM.Running then return end
    GYM.Running = true
    task.spawn(function()
        local machines, scannedAt, warned, lastMode, current, usedAt = {}, 0, false, nil, nil, 0
        while State.Alive and GYM.Mode do
            pcall(function()
                if lastMode ~= GYM.Mode then lastMode, machines, current, warned = GYM.Mode, {}, nil, false end
                if #machines == 0 or os.clock() - scannedAt > 20 then
                    machines = GYM.Machines(GYM.Mode)
                    scannedAt = os.clock()
                end
                if #machines == 0 then
                    if not warned then
                        warned = true
                        Notify("Gimnasio Cero", "No encontré máquinas de " .. GYM.Mode .. " en el gimnasio. Reintentando...")
                    end
                    task.wait(2)
                    return
                end
                local hrp = GetHRP()
                if not hrp then return end
                if not (current and current.Parent) then -- elige la máquina más cercana
                    local bestD = math.huge
                    current = nil
                    for _, m in ipairs(machines) do
                        local pos = m.Parent and PosOf(m)
                        local d = pos and (hrp.Position - pos).Magnitude or math.huge
                        if d < bestD then current, bestD = m, d end
                    end
                end
                if not current then return end
                local pos = PosOf(current)
                local inUse = player:FindFirstChild("machineInUse") -- el juego lo llena cuando estás en una máquina
                local using = inUse and inUse.Value ~= nil
                if pos and (hrp.Position - pos).Magnitude > 10 then
                    TeleportToPos(pos, 3)
                    task.wait(0.25)
                    GYM.Use(current)
                    usedAt = os.clock()
                elseif not using and os.clock() - usedAt > 2 then -- no estás en la máquina: actívala otra vez
                    GYM.Use(current)
                    usedAt = os.clock()
                end
                FireRep(30)
            end)
            task.wait(0.05)
        end
        GYM.Running = false
    end)
end

-- === OPTIMIZAR RENDIMIENTO ===
-- Apaga partículas, trails, humo/fuego y efectos de Lighting. Se puede revertir con el mismo interruptor.
local PERF = { On = false, Saved = setmetatable({}, { __mode = "k" }), Shadows = nil, Decoration = nil }
local PERF_CLASSES = { "ParticleEmitter", "Trail", "Beam", "Smoke", "Fire", "Sparkles",
    "BlurEffect", "BloomEffect", "SunRaysEffect", "DepthOfFieldEffect" }

local function IsPerfTarget(d)
    for _, c in ipairs(PERF_CLASSES) do
        if d:IsA(c) then return true end
    end
    return false
end

function PERF.Apply(on)
    PERF.On = on and true or false
    task.spawn(function()
        if PERF.On then
            PERF.Shadows = Lighting.GlobalShadows
            pcall(function() Lighting.GlobalShadows = false end)
            pcall(function()
                local t = Workspace.Terrain
                PERF.Decoration = t.Decoration
                t.Decoration = false
            end)
            for _, root in ipairs({ Workspace, Lighting }) do
                for i, d in ipairs(root:GetDescendants()) do
                    if not PERF.On then return end
                    if IsPerfTarget(d) and d.Enabled then
                        PERF.Saved[d] = true
                        d.Enabled = false
                    end
                    if i % 1500 == 0 then task.wait() end
                end
            end
        else
            if PERF.Shadows ~= nil then pcall(function() Lighting.GlobalShadows = PERF.Shadows end) end
            pcall(function() if PERF.Decoration ~= nil then Workspace.Terrain.Decoration = PERF.Decoration end end)
            for d in pairs(PERF.Saved) do
                if d.Parent then pcall(function() d.Enabled = true end) end
                PERF.Saved[d] = nil
            end
        end
    end)
end

-- === ESPÍA DE REMOTES ===
-- Registra los remotes que dispara el juego (con sus argumentos) para ver cómo funciona una compra.
-- Uso: activa el interruptor, compra UNA vez a mano y pulsa "Copiar registro".
local SPY = { Active = false, Log = {}, Label = nil }
local SPY_IGNORE = {
    muscleEvent = true, bodyMovementEvent = true, guiDamageEvent = true, Fps = true, Data = true,
    Emit = true, LiveRequest = true, LiveResponse = true, getServerTimeRemote = true, Update = true,
}

function SPY.Fmt(v, depth)
    depth = depth or 0
    local t = typeof(v)
    if t == "Instance" then return "<" .. v.ClassName .. " " .. v:GetFullName() .. ">" end
    if t == "string" then return string.format("%q", v) end
    if t == "table" then
        if depth >= 2 then return "{...}" end
        local parts = {}
        for k, x in pairs(v) do parts[#parts + 1] = "[" .. tostring(k) .. "]=" .. SPY.Fmt(x, depth + 1) end
        return "{" .. table.concat(parts, ", ") .. "}"
    end
    return tostring(v)
end

function SPY.Record(remote, method, ...)
    local args = table.pack(...)
    local parts = {}
    for i = 1, args.n do parts[i] = SPY.Fmt(args[i]) end
    local line = string.format("%s:%s(%s)", remote:GetFullName(), method, table.concat(parts, ", "))
    SPY.Log[#SPY.Log + 1] = line
    if #SPY.Log > 300 then table.remove(SPY.Log, 1) end
    print("[Espía] " .. line)
    if SPY.OnRecord then pcall(SPY.OnRecord, "Último: " .. string.sub(remote.Name .. " (" .. method .. ")", 1, 60)) end
end

-- El hook se instala una sola vez por sesión del ejecutor; apunta siempre al SPY actual
function SPY.Install()
    if not (hookmetamethod and getnamecallmethod and newcclosure) then return false end
    env.IsaiasSpyTarget = SPY
    if env.IsaiasSpyHooked then return true end
    env.IsaiasSpyHooked = true
    local old
    old = hookmetamethod(game, "__namecall", newcclosure(function(self, ...)
        local spy = env.IsaiasSpyTarget
        if spy and spy.Active then
            local method = getnamecallmethod()
            if (method == "FireServer" or method == "InvokeServer") and typeof(self) == "Instance" and not SPY_IGNORE[self.Name] then
                pcall(spy.Record, self, method, ...)
            end
        end
        return old(self, ...)
    end))
    return true
end

-- === VENTANA ARRASTRABLE (mouse y táctil) ===
-- Arrastra la ventana tomándola de la barra de arriba o del título.
local function EnableWindowDrag()
    local hubGui = GetHubGuiParent()
    if not hubGui then return end
    local win
    for _, d in ipairs(hubGui:GetDescendants()) do
        if d.Name == "Window" and d:IsA("GuiObject") then
            local t = d:FindFirstChild("Title")
            if t and t:IsA("TextLabel") and t.Text == "Isaías Hub Priv v2" then win = d; break end
        end
    end
    if not win then return end

    local handles = {}
    local bar = win:FindFirstChild("Bar")
    if bar then
        handles[#handles + 1] = bar
        for _, c in ipairs(bar:GetDescendants()) do
            if c:IsA("GuiObject") and not c:IsA("GuiButton") then handles[#handles + 1] = c end
        end
    end
    local title = win:FindFirstChild("Title")
    if title then handles[#handles + 1] = title end

    local dragging, startMouse, startPos = false, nil, nil
    local function isPointer(i)
        return i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch
    end
    for _, h in ipairs(handles) do
        Track(h.InputBegan:Connect(function(input)
            if not isPointer(input) then return end
            dragging, startMouse, startPos = true, input.Position, win.Position
            pcall(function() win.Draggable = false end) -- evita que se mueva doble
        end))
    end
    Track(UIS.InputChanged:Connect(function(input)
        if not dragging then return end
        if input.UserInputType ~= Enum.UserInputType.MouseMovement and input.UserInputType ~= Enum.UserInputType.Touch then return end
        local d = input.Position - startMouse
        win.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
    end))
    Track(UIS.InputEnded:Connect(function(input)
        if dragging and isPointer(input) then
            dragging = false
            pcall(function() win.Draggable = true end)
        end
    end))
end

-- === CALCULADORA (renas, fuerza y durabilidad) ===
-- Ritmo = promedio de los últimos 10 min (o lo que lleve de sesión); lo demás es proyección de ese ritmo.
local CALC = {
    File = "IsaiasHub_Calc.json",
    Start = os.time(),
    Window = 600,
    Labels = {},
    Str = { Log = {}, Last = nil, Warm = 0 },
    Dur = { Log = {}, Last = nil, Warm = 0, Value = nil, Obj = nil, Scan = 0 },
}

function CALC.Load()
    if not (isfile and readfile) then return end
    pcall(function()
        if not isfile(CALC.File) then return end
        local data = HttpService:JSONDecode(readfile(CALC.File))
        if type(data) ~= "table" then return end
        for _, key in ipairs({ "Str", "Dur" }) do
            if type(data[key]) == "table" then
                for k, v in pairs(data[key]) do
                    local kk, vv = tonumber(k), tonumber(v)
                    if kk and vv then CALC[key].Log[kk] = vv end
                end
            end
        end
    end)
end

function CALC.Save()
    if not writefile then return end
    pcall(function()
        local out = {}
        for _, key in ipairs({ "Str", "Dur" }) do
            out[key] = {}
            for k, v in pairs(CALC[key].Log) do out[key][tostring(k)] = v end
        end
        writefile(CALC.File, HttpService:JSONEncode(out))
    end)
end

function CALC.Prune() -- borra registros de más de 31 días
    local limit = math.floor((os.time() - 31 * 86400) / 60)
    for _, key in ipairs({ "Str", "Dur" }) do
        for k in pairs(CALC[key].Log) do
            if k < limit then CALC[key].Log[k] = nil end
        end
    end
end

function CALC.Sum(log, seconds)
    local from = math.floor((os.time() - seconds) / 60)
    local s = 0
    for k, v in pairs(log) do
        if k >= from then s = s + v end
    end
    return s
end

-- Busca el valor de durabilidad (nombre exacto "Durability" primero; si no, cualquiera con "durab")
function CALC.FindDur()
    local d = CALC.Dur
    if d.Obj and d.Obj.Parent then return d.Obj end
    d.Obj = nil
    if os.clock() - d.Scan < 30 then return nil end
    d.Scan = os.clock()
    local ls = player:FindFirstChild("leaderstats")
    local partial
    for _, root in ipairs({ ls or player, player }) do
        for _, v in ipairs(root:GetDescendants()) do
            if v:IsA("IntValue") or v:IsA("NumberValue") or v:IsA("StringValue") then
                local n = string.lower(v.Name)
                if n == "durability" then d.Obj = v; return v end
                if not partial and string.find(n, "durab", 1, true) then partial = v end
            end
        end
    end
    d.Obj = partial
    return partial
end

function CALC.Count(m, cur) -- solo cuenta lo que sube (ignora las primeras lecturas)
    m.Warm = m.Warm + 1
    if m.Warm > 2 and m.Last and cur > m.Last then
        local b = math.floor(os.time() / 60)
        m.Log[b] = (m.Log[b] or 0) + (cur - m.Last)
    end
    m.Last = cur
end

function CALC.Tick()
    CALC.Count(CALC.Str, (GetStats()))
    local dv = CALC.FindDur()
    if dv then
        CALC.Dur.Value = ToNum(dv.Value)
        CALC.Count(CALC.Dur, CALC.Dur.Value)
    end
end

function CALC.Lines(current, log)
    if current == nil then return { "No se encontró este valor.", "", "", "", "" } end
    local head = "Actual: " .. HP.Format(current)
    local elapsed = os.time() - CALC.Start
    if elapsed < 60 then return { head, "Calculando ritmo... (espera 1 min)", "", "", "" } end
    local win = math.min(CALC.Window, elapsed)
    local rate = CALC.Sum(log, win) / win * 3600
    return {
        head,
        "Por hora: +" .. HP.Format(rate),
        "Por día: +" .. HP.Format(rate * 24),
        "Por semana: +" .. HP.Format(rate * 168),
        "Por mes (30 d): +" .. HP.Format(rate * 720),
    }
end

-- === UI (Elerium) ===
local window = library:AddWindow("Isaías Hub Priv v2", {
    main_color = Color3.fromRGB(170, 20, 20),
    min_size = Vector2.new(520, 430),
    can_resize = true,
})

local function SetLabelText(lbl, txt)
    pcall(function()
        if typeof(lbl) == "Instance" then lbl.Text = txt
        elseif type(lbl) == "table" then
            if lbl.SetText then lbl:SetText(txt)
            elseif lbl.Set then lbl:Set(txt)
            else lbl.Text = txt end
        end
    end)
end

local function Switch(tab, titulo, default, cb)
    local sw = tab:AddSwitch(titulo, cb)
    if default then
        pcall(function() sw:Set(true) end) -- marca el interruptor en la interfaz
        pcall(cb, true)                    -- y aplica el estado por si Set no dispara el callback
    end
    return sw
end

-- 1. FARM (Reps + medidor de ping/FPS)
local TabFarm = window:AddTab("Farm")
TabFarm:AddLabel("— RENDIMIENTO —")
local pingLabel = TabFarm:AddLabel("Ping: ...")
local fpsLabel = TabFarm:AddLabel("FPS: ...")
TabFarm:AddSwitch("Anti Lag (pantalla negra)", function(e) SetAntiLag(e) end)
TabFarm:AddLabel("— REPS —")

local REP_OPTIONS = {
    ["Ultra (máximo)"] = "ultra",
    ["Fast (~2000/s)"] = "fast",
    ["Normal (~1100/s)"] = "normal",
}
local repDD = TabFarm:AddDropdown("Velocidad de Reps", function(o)
    State.RepMode = REP_OPTIONS[o] or "normal"
end)
-- La lista queda seleccionada en la última opción agregada, así que Normal va al final
for _, o in ipairs({ "Ultra (máximo)", "Fast (~2000/s)", "Normal (~1100/s)" }) do
    pcall(function() repDD:Add(o) end)
end
pcall(function() repDD:Set("Normal (~1100/s)") end)
State.RepMode = "normal"

TabFarm:AddSwitch("Auto Rep Farm", function(e)
    if e then StartAutoRep() else StopAutoRep() end
end)
TabFarm:AddSwitch("Auto Equipar Pesa", function(e)
    local wasOn = State.AutoEquipWeight
    State.AutoEquipWeight = e
    if e and not wasOn then
        task.spawn(function()
            while State.Alive and State.AutoEquipWeight do
                pcall(EquipWeightOnce)
                task.wait(1)
            end
        end)
    end
end)
Switch(TabFarm, "Reequipar pesa al renacer", true, function(e) State.ReequipWeightAfterRebirth = e end)

-- 2. REBIRTHS
local TabReb = window:AddTab("Rebirths")
TabReb:AddLabel("— Un modo a la vez —")
local rebToggles = {}
local function RebirthSwitch(titulo, key, packs, fast)
    rebToggles[key] = TabReb:AddSwitch(titulo, function(e)
        State[key] = e
        if e then
            for k, other in pairs(rebToggles) do
                if k ~= key and State[k] then
                    State[k] = false
                    pcall(function() other:Set(false) end)
                end
            end
            DoRebirthLoop(key, packs, fast)
        end
    end)
end
RebirthSwitch("Auto Rebirth Normal", "AutoFarmingNormal", false, false)
RebirthSwitch("Auto Rebirth Packs", "AutoFarmingRebirth", true, false)
RebirthSwitch("Fast Rebirth", "FastRebirth", true, true)
TabReb:AddLabel("Pets/auras x2 de renacimientos: se equipan solos")

-- 3. BOSSES
local TabBoss = window:AddTab("Bosses")
TabBoss:AddSwitch("Auto Farm Boss Arena", function(e)
    State.AutoFarmBoss = e
    if e then StartBossFarm() end
end)
TabBoss:AddSwitch("Mostrar vida de bosses", function(e)
    State.ShowBossHP = e
    if not e then HP.ClearBossBars() end
end)
TabBoss:AddLabel("— Bosses a farmear —")
for _, boss in ipairs({ "Boss1", "Boss2", "Boss3", "Boss4", "Boss5", "RainbowBoss" }) do
    Switch(TabBoss, "Farmear " .. (BOSS_DISPLAY[boss] or boss), true, function(e) State.BossSelection[boss] = e end)
end

-- 4. PETS
local TabPets = window:AddTab("Pets")
TabPets:AddLabel("— Nombres separados por coma —")
TabPets:AddTextBox("Pets a vender", function(t) State.AutoSell.SelectedPets = ParseNames(t) end)
Switch(TabPets, "Conservar 1 por tipo (vender)", false, function(e) State.AutoSell.KeepOnePerType = e end)
TabPets:AddSwitch("Auto Sell", function(e)
    if e then StartAutoSell() else State.AutoSell.Enabled = false end
end)
TabPets:AddTextBox("Pets a evolucionar", function(t) State.AutoEvo.SelectedPets = ParseNames(t) end)
Switch(TabPets, "Conservar 1 base (evo)", false, function(e) State.AutoEvo.KeepOneBase = e end)
TabPets:AddSwitch("Auto Evo", function(e)
    if e then StartAutoEvo() else State.AutoEvo.Enabled = false end
end)
TabPets:AddLabel("— Chaos Pack —")
TabPets:AddButton("Equipar pack Vida", function() pcall(EquipChaosPack, "vida") end)
TabPets:AddButton("Equipar pack Daño", function() pcall(EquipChaosPack, "dano") end)

-- 5. JUGADORES
local TabPly = window:AddTab("Jugadores")
Switch(TabPly, "Auto whitelist de amigos", true, function(e)
    State.AutoWhitelistFriends = e
    if e then AddFriendsToWhitelist() end
end)
TabPly:AddSwitch("Auto Kill (todos menos whitelist)", function(e) State.AutoKill = e end)
TabPly:AddSwitch("Fast Punch", function(e)
    State.FastPunch = e
    if e then StartFastPunch() end
end)
local packDD = TabPly:AddDropdown("Pack para Spam Pack", function(o)
    State.SpamPackType = (o == "Vida") and "vida" or "dano"
end)
-- La lista queda seleccionada en la última opción agregada, así que Daño va al final
for _, o in ipairs({ "Vida", "Daño" }) do
    pcall(function() packDD:Add(o) end)
end
pcall(function() packDD:Set("Daño") end)
State.SpamPackType = "dano"
TabPly:AddSwitch("Spam Pack (mantener equipado)", function(e)
    State.SpamPack = e
    if e then StartSpamPack() end
end)

-- Elegir objetivo desde una lista
TabPly:AddLabel("— Elegir objetivo —")
local ddRefreshing, ddNames = false, {}
local plyDD = TabPly:AddDropdown("Jugador a matar", function(o)
    if ddRefreshing or not o then return end
    State.KillTarget = o
end)

local function AddPlayerToList(name)
    if ddNames[name] then return end
    ddNames[name] = true
    ddRefreshing = true
    pcall(function() plyDD:Add(name) end)
    ddRefreshing = false
end

local function RefreshPlayerList()
    local cleared = false
    ddRefreshing = true
    pcall(function()
        if plyDD.Clear then plyDD:Clear(); cleared = true end
    end)
    ddRefreshing = false
    if cleared then ddNames = {} end
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= player then AddPlayerToList(p.Name) end
    end
end
RefreshPlayerList()

Track(Players.PlayerAdded:Connect(function(p) AddPlayerToList(p.Name) end))
Track(Players.PlayerRemoving:Connect(function(p)
    ddNames[p.Name] = nil
    pcall(function() if plyDD.Remove then plyDD:Remove(p.Name) end end)
end))

TabPly:AddButton("Actualizar lista de jugadores", RefreshPlayerList)
TabPly:AddTextBox("Jugador objetivo (manual, opcional)", function(t) State.KillTarget = t end)
TabPly:AddSwitch("Kill al objetivo", function(e) State.KillTargetEnabled = e end)

-- Vida de los jugadores (los más débiles primero)
local targetLabel
local healthLabels = {}

local function HealthLine(plr)
    local char = plr.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not hum then return plr.Name .. ": --" end
    local mx = hum.MaxHealth
    local pct = mx > 0 and math.floor(hum.Health / mx * 100 + 0.5) or 0
    local safe = char:FindFirstChildOfClass("ForceField") and " [safe]" or ""
    return string.format("%s: %s/%s (%d%%)%s", plr.Name, RenaFmt(hum.Health), RenaFmt(mx), pct, safe)
end

local function ClearHealthList()
    SetLabelText(targetLabel, "Objetivo: ninguno")
    for _, lbl in ipairs(healthLabels) do SetLabelText(lbl, "") end
end

local function UpdateHealthList()
    local rows = {}
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= player then
            local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
            local pct = (hum and hum.MaxHealth > 0) and (hum.Health / hum.MaxHealth) or 2
            rows[#rows + 1] = { p = p, pct = pct }
        end
    end
    table.sort(rows, function(a, b) return a.pct < b.pct end)
    for i, lbl in ipairs(healthLabels) do
        local r = rows[i]
        SetLabelText(lbl, r and HealthLine(r.p) or "")
    end
    local t = State.KillTarget and FindPlayerByName(State.KillTarget)
    SetLabelText(targetLabel, t and ("Objetivo: " .. HealthLine(t)) or "Objetivo: ninguno")
end

TabPly:AddLabel("— Vida de jugadores —")
TabPly:AddSwitch("Ver vida de jugadores", function(e)
    State.ShowHealth = e
    if not e then pcall(ClearHealthList) end
end)
targetLabel = TabPly:AddLabel("Objetivo: ninguno")
for i = 1, 10 do healthLabels[i] = TabPly:AddLabel("") end

task.spawn(function()
    while State.Alive do
        if State.ShowHealth then pcall(UpdateHealthList) end
        task.wait(1)
    end
end)

-- 6. MISC
local noclipParts = {}
local function RefreshNoclipParts()
    table.clear(noclipParts)
    local char = player.Character
    if not char then return end
    for _, p in ipairs(char:GetDescendants()) do
        if p:IsA("BasePart") then noclipParts[#noclipParts + 1] = p end
    end
end

local TabMisc = window:AddTab("Misc")
TabMisc:AddSwitch("Noclip", function(e)
    State.Noclip = e
    if e then RefreshNoclipParts() end
end)
TabMisc:AddSwitch("Salto infinito", function(e) State.InfJump = e end)
Switch(TabMisc, "Barra de vida sobre mi cabeza", true, function(e) State.ShowOwnHP = e end)
Switch(TabMisc, "Anti AFK", true, function(e) State.AntiAFK = e end)
TabMisc:AddSwitch("Auto Spin Wheel", function(e) State.AutoSpinWheel = e end)
TabMisc:AddTextBox("WalkSpeed", function(t)
    local n = tonumber(t)
    State.WalkSpeed = n
    local h = GetHum()
    if n and h then h.WalkSpeed = n end
end)
TabMisc:AddTextBox("JumpPower", function(t)
    local n = tonumber(t)
    State.JumpPower = n
    local h = GetHum()
    if n and h then h.UseJumpPower = true; h.JumpPower = n end
end)

-- 7. NAVIDAD
local TabXmas = window:AddTab("Navidad")
Switch(TabXmas, "Auto Farm Boss navideño (+ cofres)", false, function(e)
    State.AutoChristmasBoss = e
    if e then StartChristmasBossFarm() end
end)
Switch(TabXmas, "Recorrer spots de misiones (experimental)", false, function(e)
    State.AutoChristmasSpots = e
    if e then StartChristmasSpots() end
end)
TabXmas:AddButton("Abrir calendario de adviento", OpenAdventCalendar)
TabXmas:AddButton("Ir al boss navideño", function() TeleportToTag("ChristmasBossSpawn", "Boss navideño") end)
TabXmas:AddButton("Ir a la casa navideña (cofres)", function() TeleportToTag("ChristmasHouseChestSpot", "Casa navideña") end)
TabXmas:AddButton("Ir a los duelos navideños", function() TeleportToTag("ChristmasDuelPad", "Duelos navideños") end)
TabXmas:AddButton("Ir a los gingerbread", function() TeleportToTag("ChristmasGingerbreadSpawn", "Gingerbread") end)

-- 8. RENAS (contador)
local TabRenas = window:AddTab("Renas")
local renaLabels = {}
for i = 1, 6 do renaLabels[i] = TabRenas:AddLabel("...") end

local function RenaRefresh()
    pcall(RenaTick)
    local lines = {}
    for l in string.gmatch(RenaText(), "[^\n]+") do lines[#lines + 1] = l end
    for i, lbl in ipairs(renaLabels) do SetLabelText(lbl, lines[i] or "") end
end

local function RenaReset(keepName)
    RenaCounter.Last = nil
    RenaCounter.Warm = 0
    renaValue, renaScanAt = nil, 0
end

TabRenas:AddTextBox("Nombre del valor (vacío = auto)", function(t)
    local clean = (t or ""):gsub("^%s+", ""):gsub("%s+$", "")
    RenaCounter.Name = (clean ~= "") and clean or nil
    RenaReset()
    RenaSave()
    RenaRefresh()
end)
TabRenas:AddButton("Actualizar ahora", RenaRefresh)
TabRenas:AddButton("Reiniciar contador", function()
    RenaCounter.Log = {}
    RenaReset()
    RenaSave()
    RenaRefresh()
    Notify("Renas", "Contador reiniciado.")
end)

-- 8b. CALCULADORA
local TabCalc = window:AddTab("Calculadora")
for _, sec in ipairs({ { "Renas", "RENAS" }, { "Str", "FUERZA" }, { "Dur", "DURABILIDAD" } }) do
    TabCalc:AddLabel("— " .. sec[2] .. " —")
    CALC.Labels[sec[1]] = {}
    for i = 1, 5 do CALC.Labels[sec[1]][i] = TabCalc:AddLabel("...") end
end
TabCalc:AddLabel("Ritmo = promedio de los últimos 10 min")

function CALC.Refresh()
    pcall(CALC.Tick)
    local sets = {
        { "Renas", RenaCounter.Source and RenaCounter.Total or nil, RenaCounter.Log },
        { "Str", CALC.Str.Last, CALC.Str.Log },
        { "Dur", CALC.Dur.Value, CALC.Dur.Log },
    }
    for _, s in ipairs(sets) do
        local lines = CALC.Lines(s[2], s[3])
        for i, lbl in ipairs(CALC.Labels[s[1]]) do SetLabelText(lbl, lines[i] or "") end
    end
end

TabCalc:AddButton("Actualizar ahora", function() CALC.Refresh() end)
TabCalc:AddButton("Reiniciar calculadora", function()
    CALC.Str.Log, CALC.Dur.Log, RenaCounter.Log = {}, {}, {}
    CALC.Start = os.time()
    CALC.Save(); RenaSave()
    CALC.Refresh()
    Notify("Calculadora", "Reiniciada.")
end)

-- 8c. TELEPORTS (portales)
local TabTp = window:AddTab("Teleports")
TabTp:AddLabel("— Portales del mapa —")
local portalLabel = TabTp:AddLabel("Escaneando portales...")
local portalDD = TabTp:AddDropdown("Elegir portal (te lleva junto a él)", function(label)
    PORTAL.Selected = label
    PORTAL.GoTo(label, false)
end)
TabTp:AddButton("Entrar al portal elegido (pisarlo)", function()
    if PORTAL.Selected then PORTAL.GoTo(PORTAL.Selected, true)
    else Notify("Teleport", "Elige primero un portal en el menú.") end
end)

function PORTAL.Refresh()
    for _, o in ipairs(PORTAL.Items) do pcall(function() o:Remove() end) end
    PORTAL.Items = {}
    local list = PORTAL.Scan()
    for _, it in ipairs(list) do
        local _, objData = portalDD:Add(it.label)
        PORTAL.Items[#PORTAL.Items + 1] = objData
    end
    SetLabelText(portalLabel, #list > 0 and (#list .. " portales encontrados") or "No se encontró ningún portal.")
end

TabTp:AddButton("Reescanear portales", function() task.spawn(PORTAL.Refresh) end)
task.spawn(PORTAL.Refresh)

-- 8d. GIMNASIO CERO
local TabGym = window:AddTab("Gimnasio Cero")
TabGym:AddLabel("Gimnasio de cero grados (lado izq. y der.)")
local gymSwitches = {}
local function GymSwitch(title, kind)
    gymSwitches[kind] = TabGym:AddSwitch(title, function(e)
        if e then
            for k, other in pairs(gymSwitches) do -- una máquina a la vez
                if k ~= kind then pcall(function() other:Set(false) end) end
            end
            GYM.Start(kind)
        elseif GYM.Mode == kind then
            GYM.Mode = nil
        end
    end)
end
GymSwitch("Auto Squat Cero", "squat")
GymSwitch("Auto Lift Cero", "lift")
TabGym:AddButton("Ver máquinas encontradas", function()
    task.spawn(function()
        local sz, sa = GYM.Machines("squat")
        local lz, la = GYM.Machines("lift")
        Notify("Gimnasio Cero", string.format("Squat: %d cero (%d en total) | Lift: %d cero (%d en total)", #sz, #sa, #lz, #la))
        for _, m in ipairs(sa) do print("[Gimnasio] squat:", m:GetFullName()) end -- consola F9
        for _, m in ipairs(la) do print("[Gimnasio] lift:", m:GetFullName()) end
    end)
end)

-- 8f. STATS DE JUGADORES (solo datos públicos del tablero: fuerza, rebirths, durabilidad y kills)
local TabStats = window:AddTab("Stats")
local PSTATS = { Active = false, Labels = {}, Header = nil }

function PSTATS.Value(plr, name)
    local v = plr:FindFirstChild(name)
    if not v then
        local ls = plr:FindFirstChild("leaderstats")
        v = ls and ls:FindFirstChild(name)
    end
    return v and ToNum(v.Value) or 0
end

function PSTATS.Refresh()
    local rows = {}
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= player then
            rows[#rows + 1] = {
                name = string.sub(plr.DisplayName, 1, 12),
                str = PSTATS.Value(plr, "Strength"), reb = PSTATS.Value(plr, "Rebirths"),
                dur = PSTATS.Value(plr, "Durability"), kills = PSTATS.Value(plr, "Kills"),
            }
        end
    end
    table.sort(rows, function(a, b) return a.str > b.str end)
    SetLabelText(PSTATS.Header, #rows .. " jugadores (top " .. #PSTATS.Labels .. " por fuerza)")
    for i, lbl in ipairs(PSTATS.Labels) do
        local r = rows[i]
        SetLabelText(lbl, r and string.format("%s | Fza %s | Reb %s | Dura %s | Kills %s",
            r.name, HP.Format(r.str), HP.Format(r.reb), HP.Format(r.dur), HP.Format(r.kills)) or "")
    end
end

TabStats:AddSwitch("Ver stats de los demás jugadores", function(e)
    PSTATS.Active = e
    if e then
        pcall(PSTATS.Refresh)
    else
        SetLabelText(PSTATS.Header, "Apagado")
        for _, lbl in ipairs(PSTATS.Labels) do SetLabelText(lbl, "") end
    end
end)
PSTATS.Header = TabStats:AddLabel("Apagado")
for i = 1, 15 do PSTATS.Labels[i] = TabStats:AddLabel("") end
task.spawn(function()
    while State.Alive do
        if PSTATS.Active then pcall(PSTATS.Refresh) end
        task.wait(2)
    end
end)

-- 8e. ESPÍA DE REMOTES
local TabSpy = window:AddTab("Espía")
TabSpy:AddLabel("Para sacar cómo se hace una compra:")
TabSpy:AddLabel("1) Activa  2) Compra una vez a mano  3) Copia")
local spySwitch
spySwitch = TabSpy:AddSwitch("Capturar remotes", function(e)
    if e then
        if SPY.Install() then
            SPY.Active = true
        else
            SPY.Active = false
            Notify("Espía", "Tu ejecutor no soporta hookmetamethod.")
            pcall(function() spySwitch:Set(false) end)
        end
    else
        SPY.Active = false
    end
end)
SPY.Label = TabSpy:AddLabel("Último: -")
SPY.OnRecord = function(text) SetLabelText(SPY.Label, text) end
TabSpy:AddButton("Copiar registro al portapapeles", function()
    if #SPY.Log == 0 then return Notify("Espía", "El registro está vacío.") end
    if setclipboard then
        setclipboard(table.concat(SPY.Log, "\n"))
        Notify("Espía", #SPY.Log .. " líneas copiadas.")
    else
        Notify("Espía", "Sin portapapeles: míralas en la consola (F9).")
    end
end)
TabSpy:AddButton("Borrar registro", function()
    SPY.Log = {}
    SetLabelText(SPY.Label, "Último: -")
end)

-- 9. AJUSTES
local TabSet = window:AddTab("Ajustes")
TabSet:AddSwitch("Modo bajos gráficos", function(e)
    State.LowGraphics = e
    pcall(function()
        Lighting.GlobalShadows = not e
        settings().Rendering.QualityLevel = e and Enum.QualityLevel.Level01 or Enum.QualityLevel.Automatic
    end)
end)
TabSet:AddButton("Reconectar al servidor", function()
    pcall(function() TeleportService:Teleport(game.PlaceId, player) end)
end)

TabSet:AddSwitch("Optimizar rendimiento (sin partículas ni efectos)", function(e) PERF.Apply(e) end)

local function RemoveGui()
    pcall(function()
        local parents = { game:GetService("CoreGui") }
        if gethui then table.insert(parents, gethui()) end
        for _, parent in ipairs(parents) do
            local g = parent and parent:FindFirstChild("imgui")
            if g then g:Destroy() end
        end
    end)
end

local function Destroy()
    pcall(SetAntiLag, false)
    pcall(HP.ClearBars)
    pcall(CALC.Save)
    GYM.Mode = nil
    SPY.Active = false
    pcall(PERF.Apply, false)
    State.Alive = false
    for k, v in pairs(State) do
        if type(v) == "boolean" and k ~= "Alive" then State[k] = false end
    end
    State.AutoSell.Enabled = false
    State.AutoEvo.Enabled = false
    StopAutoRep()
    for _, c in ipairs(Connections) do pcall(function() c:Disconnect() end) end
    RenaSave()
    RemoveGui()
    env.IsaiasHubDestroy = nil
end
env.IsaiasHubDestroy = Destroy
TabSet:AddButton("Cerrar y detener todo", Destroy)

TabFarm:Show()
pcall(EnableWindowDrag)

-- === CONEXIONES ===
local noclipClock = 0
Track(RunService.Stepped:Connect(function()
    if not State.Noclip then return end
    local now = os.clock()
    if now - noclipClock > 2 then -- refresca la lista (accesorios nuevos) cada 2s
        noclipClock = now
        RefreshNoclipParts()
    end
    for i = 1, #noclipParts do
        local p = noclipParts[i]
        if p.CanCollide then p.CanCollide = false end
    end
end))
Track(UIS.JumpRequest:Connect(function()
    if not State.InfJump then return end
    local h = GetHum()
    if h then h:ChangeState(Enum.HumanoidStateType.Jumping) end
end))
Track(player.Idled:Connect(function()
    if State.AntiAFK then VU:CaptureController(); VU:ClickButton2(Vector2.new()) end
end))
Track(player.CharacterAdded:Connect(function(char)
    cache.hrp, cache.hum = nil, nil
    local hum = char:WaitForChild("Humanoid", 10)
    if not hum then return end
    if State.WalkSpeed then hum.WalkSpeed = State.WalkSpeed end
    if State.JumpPower then hum.UseJumpPower = true; hum.JumpPower = State.JumpPower end
    if State.Noclip then task.defer(RefreshNoclipParts) end
end))

-- === MEDIDOR DE PING / FPS ===
task.spawn(function()
    local last = os.clock()
    while State.Alive do
        task.wait(1)
        local now = os.clock()
        Perf.Fps = math.floor(frames / math.max(now - last, 0.001) + 0.5)
        frames = 0
        last = now
        Perf.Ping = ReadPing()

        local pingTxt = "Ping: --"
        if Perf.Ping then
            local ms = math.floor(Perf.Ping + 0.5)
            local estado = ms < 100 and "Bueno" or (ms < 250 and "Normal" or "Alto")
            pingTxt = string.format("Ping: %d ms (%s)", ms, estado)
        end
        if Perf.Lag then pingTxt = pingTxt .. " - Auto Rep en pausa" end
        SetLabelText(pingLabel, pingTxt)
        SetLabelText(fpsLabel, "FPS: " .. Perf.Fps)
    end
end)

-- === AUTO KILL + TARGET KILL ===
task.spawn(function()
    while State.Alive do
        if State.AutoKill or State.KillTargetEnabled then
            pcall(function()
                if not GetHRP() then return end
                if State.KillTargetEnabled and State.KillTarget then
                    local tp = FindPlayerByName(State.KillTarget)
                    if tp and tp ~= player and HitPlayer(tp) then return end
                end
                if State.AutoKill then
                    for _, plr in ipairs(Players:GetPlayers()) do
                        if plr ~= player and not State.AutoKillWhitelist[plr.UserId] then
                            if HitPlayer(plr) then break end
                        end
                    end
                end
            end)
            task.wait(0.1)
        else
            task.wait(0.5) -- inactivo: casi sin costo
        end
    end
end)

-- === AUTO SPIN WHEEL ===
task.spawn(function()
    while State.Alive do
        if State.AutoSpinWheel then
            pcall(function()
                local rf = FindRemote("wheel", { "rEvents" }, { "openFortuneWheelRemote" })
                if rf then rf:InvokeServer("openFortuneWheel") end
            end)
            task.wait(0.5)
        else
            task.wait(1)
        end
    end
end)

-- === CONTADOR DE RENAS (bucle) ===
task.spawn(function()
    local sinGuardar = 0
    while State.Alive do
        pcall(RenaRefresh)
        sinGuardar = sinGuardar + 3
        if sinGuardar >= 30 then
            sinGuardar = 0
            pcall(RenaPrune)
            RenaSave()
        end
        task.wait(3)
    end
end)

-- === ACTUALIZAR BARRAS DE VIDA ===
task.spawn(function()
    while State.Alive do
        pcall(function()
            local char = GetCharacter()
            local hum = GetHum()
            local head = char and char:FindFirstChild("Head")
            if State.ShowOwnHP and hum and head then
                if not HP.ownBar or HP.ownBar.Adornee ~= head or not HP.ownBar.Parent then
                    if HP.ownBar then HP.ownBar:Destroy() end
                    HP.ownBar = HP.Make(head, 130)
                end
                HP.Update(HP.ownBar, hum.Health, hum.MaxHealth)
            elseif HP.ownBar then
                HP.ownBar:Destroy(); HP.ownBar = nil
            end

            if State.ShowBossHP then
                for _, b in ipairs(GetBossList()) do
                    local hpv = GetBossHealth(b)
                    local base = b:FindFirstChild("Head", true) or b:FindFirstChild("BossDamageHitbox", true)
                        or b.PrimaryPart or b:FindFirstChildWhichIsA("BasePart", true)
                    if hpv and base then
                        local bb = HP.bossBars[b]
                        if not bb or bb.Adornee ~= base or not bb.Parent then
                            if bb then bb:Destroy() end
                            bb = HP.Make(base, 160)
                            bb.StudsOffset = Vector3.new(0, 6, 0)
                            HP.bossBars[b] = bb
                        end
                        HP.Update(bb, hpv, HP.BossMax(b, hpv))
                    end
                end
            end
        end)
        task.wait(0.2)
    end
end)

-- === CALCULADORA (bucle) ===
task.spawn(function()
    CALC.Load()
    local n = 0
    while State.Alive do
        pcall(CALC.Refresh)
        n = n + 3
        if n >= 30 then
            n = 0
            pcall(CALC.Prune)
            CALC.Save()
        end
        task.wait(3)
    end
end)

-- Amigos que ya estaban en el servidor
if State.AutoWhitelistFriends then AddFriendsToWhitelist() end

Notify("Isaías Hub Priv v2", "Cargado correctamente. Créditos: Isaías.")
print("[Hub Priv v2] Cargado correctamente. Créditos: Isaías.")
