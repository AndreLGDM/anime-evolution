-- =====================================================
-- André HUB V3.0 - AUTO FARM INTELIGENTE OPORTUNISTA
-- Autor: Andre / André
-- Sistema completo: DPS, Souls, Seleção de Mobs e Farm Oportunista
-- ⚡ Novo: Farma mobs "one-shot" enquanto aguarda respawn do mob ideal
-- =====================================================

local Rayfield = loadstring(game:HttpGet('https://sirius.menu/rayfield'))()

local Window = Rayfield:CreateWindow({
   Name = "André Hub",
   LoadingTitle = "André Hub",
   LoadingSubtitle = "Sistema Inteligente de Farm",
   ConfigurationSaving = {
      Enabled = false, -- ❌ DESABILITADO - Causa bug com dropdowns
      FolderName = "AndréHub",
      FileName = "ConfigV3"
   },
   Discord = {
      Enabled = false,
      Invite = "noinvitelink",
      RememberJoins = true
   },
   KeySystem = false,
})

-- ==========================================
-- CONFIGURAÇÕES GLOBAIS
-- ==========================================
_G.AutoFarm = false
_G.FarmMode = "Inteligente" -- Inteligente, Especifico, MultiAtaque (SEM ACENTO)
_G.SelectedMob = nil
_G.BestMobCached = nil -- CACHE do melhor mob (Modo Inteligente)
_G.Distance = 5
_G.MaxKillTime = 10
_G.LastValidDPS = 0 -- Último DPS válido (fallback)
_G.LastDPSRefresh = 0 -- Timestamp do último refresh de DPS

-- ⚡ MULTI-ATAQUE
_G.MultiAttackCount = 3 -- Quantidade de mobs simultâneos (1-10)
_G.MultiAttackRange = 50 -- Área de ataque em studs (10-100)
_G.MultiAttackSpeed = 0.0002 -- Delay entre ataques em segundos (EXTREMO: 0.2ms)

-- ⚡ FAST CLICK (Simula gamepass de 599 robux)
_G.FastClickEnabled = false -- Toggle do Fast Click
_G.FastClickSpeed = 0.001 -- Velocidade de clique (1ms = 1000 ataques/segundo)

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local VirtualUser = game:GetService("VirtualUser")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local LocalPlayer = Players.LocalPlayer

local ClientFolder = Workspace:WaitForChild("Client")
local EnemiesFolder = ClientFolder:WaitForChild("Enemies"):WaitForChild("World")

local CurrentTarget = nil
local CurrentTargetIsOpportunistic = false -- ⚡ NOVO: Flag se está farmando mob oportunista
local CurrentMultiTargets = {} -- ⚡ MULTI-ATAQUE: Lista de alvos simultâneos
local MultiTargetIndex = 1 -- ⚡ MULTI-ATAQUE: Índice do alvo atual na rotação
local AttackMethod = nil
local KilledMobsBlacklist = {} -- Tabela com {[UUID] = timestamp_morte}
local TeleportAttempts = {} -- ⚡ NOVO: Conta tentativas de teleporte por UUID {[UUID] = count}
local Stats = {
    kills = 0,
    soulsGained = 0,
    startTime = 0,
    lastSouls = 0
}

-- ==========================================
-- CONVERSOR DE POWER
-- ==========================================
local SCALE_MAP = {
    -- Básico (documentação confirmada)
    k = 1e3, m = 1e6, b = 1e9, t = 1e12,
    
    -- CORREÇÕES CONFIRMADAS PELO USUÁRIO:
    qd = 1e15,   -- ❌ doc: qa → ✅ jogo: qd (e15)
    qn = 1e18,   -- ❌ doc: qi → ✅ jogo: qn (e18)
    sx = 1e21, sp = 1e24,
    o = 1e27,    -- ❌ doc: oc → ✅ jogo: o (e27)
    n = 1e30,    -- ❌ doc: no → ✅ jogo: n (e30)
    dc = 1e33, ud = 1e36,
    dd = 1e39, tdD = 1e42, 
    qdd = 1e45,  -- ❌ doc: qd → ✅ jogo: qdd (e45)
    qnd = 1e48,  -- ❌ doc: qid → ✅ jogo: qnd (e48)
    sxd = 1e51, spd = 1e54,
    oc = 1e57,   -- ❌ doc: od → ✅ jogo: oc (e57)
    nvd = 1e60,
    vgn = 1e63,  -- ❌ doc: vg → ✅ jogo: vgn (e63)
    uvg = 1e66, dvg = 1e69, tvg = 1e72,
    qtv = 1e75, qnv = 1e78, sev = 1e81, spg = 1e84,
    ocvg = 1e87, novg = 1e90, dcvg = 1e93,
    
    -- Aliases para compatibilidade com código antigo
    qa = 1e15, qi = 1e18, -- Redirecionam para qd/qn
    vig = 1e63  -- Alias de vgn
}

local function ParsePower(text)
    if not text or typeof(text) ~= "string" then return nil end
    text = text:lower():gsub(",", ""):gsub("%s+", "")
    local num, scale = text:match("([%d%.]+)(%a+)")
    if num and scale and SCALE_MAP[scale] then
        return tonumber(num) * SCALE_MAP[scale]
    end
    return tonumber(text)
end

-- ==========================================
-- FORMATADOR GLOBAL DE NÚMEROS (CORRIGIDO)
-- ==========================================
local function FormatNumber(num)
    if not num or num == 0 then return "0" end
    
    -- Ordem DECRESCENTE (maior para menor)
    if num >= 1e93 then return string.format("%.2f DcVg", num / 1e93)
    elseif num >= 1e90 then return string.format("%.2f NoVg", num / 1e90)
    elseif num >= 1e87 then return string.format("%.2f OcVg", num / 1e87)
    elseif num >= 1e84 then return string.format("%.2f Spg", num / 1e84)
    elseif num >= 1e81 then return string.format("%.2f SeV", num / 1e81)
    elseif num >= 1e78 then return string.format("%.2f QnV", num / 1e78)
    elseif num >= 1e75 then return string.format("%.2f QtV", num / 1e75)
    elseif num >= 1e72 then return string.format("%.2f TVg", num / 1e72)
    elseif num >= 1e69 then return string.format("%.2f DVg", num / 1e69)
    elseif num >= 1e66 then return string.format("%.2f UVg", num / 1e66)  -- ✅ Unvigintilhão
    elseif num >= 1e63 then return string.format("%.2f Vgn", num / 1e63) -- ✅ Vigintilhão (corrigido)
    elseif num >= 1e60 then return string.format("%.2f NoD", num / 1e60)
    elseif num >= 1e57 then return string.format("%.2f Oc", num / 1e57)  -- ✅ Corrigido (era Od na doc)
    elseif num >= 1e54 then return string.format("%.2f SpD", num / 1e54)
    elseif num >= 1e51 then return string.format("%.2f SxD", num / 1e51)
    elseif num >= 1e48 then return string.format("%.2f QnD", num / 1e48) -- ✅ Corrigido (era QiD)
    elseif num >= 1e45 then return string.format("%.2f QdD", num / 1e45) -- ✅ Corrigido (era QD)
    elseif num >= 1e42 then return string.format("%.2f TdD", num / 1e42)
    elseif num >= 1e39 then return string.format("%.2f DD", num / 1e39)
    elseif num >= 1e36 then return string.format("%.2f UD", num / 1e36)
    elseif num >= 1e33 then return string.format("%.2f Dc", num / 1e33)
    elseif num >= 1e30 then return string.format("%.2f N", num / 1e30)   -- ✅ Corrigido (era No)
    elseif num >= 1e27 then return string.format("%.2f O", num / 1e27)   -- ✅ Corrigido (era Oc)
    elseif num >= 1e24 then return string.format("%.2f Sp", num / 1e24)
    elseif num >= 1e21 then return string.format("%.2f Sx", num / 1e21)
    elseif num >= 1e18 then return string.format("%.2f Qn", num / 1e18)  -- ✅ Corrigido (era Qi)
    elseif num >= 1e15 then return string.format("%.2f Qd", num / 1e15)  -- ✅ Corrigido (era Qa)
    elseif num >= 1e12 then return string.format("%.2f T", num / 1e12)
    elseif num >= 1e9 then return string.format("%.2f B", num / 1e9)
    elseif num >= 1e6 then return string.format("%.2f M", num / 1e6)
    elseif num >= 1e3 then return string.format("%.2f K", num / 1e3)
    else return string.format("%.0f", num)
    end
end

-- ==========================================
-- LEITURA DE STATS DO PLAYER
-- ==========================================
-- ⚡ NOVO: Monitora DPS PROGRESSIVO por 5 segundos e retorna o MAIOR valor
local function GetPlayerDPS(monitorForSeconds)
    local function readCurrentDPS()
        local success, dps = pcall(function()
            local dpsObj = LocalPlayer.PlayerGui.UI.HUD.LeftContainer.DPS.Frame.Value
            return ParsePower(dpsObj.Text)
        end)
        return success and dps or 0
    end
    
    -- Se não precisa monitorar, lê 1 vez só
    if not monitorForSeconds or monitorForSeconds <= 0 then
        local currentDPS = readCurrentDPS()
        
        -- Se DPS válido, salva como fallback
        if currentDPS > 0 then
            _G.LastValidDPS = currentDPS
            return currentDPS
        end
        
        -- Se DPS = 0, usa último válido
        return _G.LastValidDPS or 0
    end
    
    -- ⚡ MODO MONITORAMENTO: Lê DPS a cada 0.2s por X segundos e retorna o MAIOR
    print(string.format("📊 Monitorando DPS por %.1fs (progressivo)...", monitorForSeconds))
    
    local maxDPS = 0
    local samples = {}
    local startTime = tick()
    
    while (tick() - startTime) < monitorForSeconds do
        local currentDPS = readCurrentDPS()
        
        if currentDPS > 0 then
            table.insert(samples, currentDPS)
            
            if currentDPS > maxDPS then
                maxDPS = currentDPS
                print(string.format("  📈 Novo DPS máximo: %s", FormatNumber(currentDPS)))
            end
        end
        
        task.wait(0.2) -- Lê 5x por segundo
    end
    
    if maxDPS > 0 then
        _G.LastValidDPS = maxDPS
        print(string.format("✅ DPS real detectado: %s (pico após %.1fs)", FormatNumber(maxDPS), monitorForSeconds))
        return maxDPS
    else
        print("⚠️ Nenhum DPS detectado durante monitoramento")
        return _G.LastValidDPS or 0
    end
end

local function GetPlayerPower()
    local success, power = pcall(function()
        local powerStat = LocalPlayer.leaderstats.Power
        if powerStat:IsA("StringValue") then
            return ParsePower(powerStat.Value)
        else
            return powerStat.Value
        end
    end)
    return success and power or 0
end

local function GetPlayerSouls()
    local success, souls = pcall(function()
        return LocalPlayer.leaderstats.Souls.Value
    end)
    return success and souls or 0
end

-- ==========================================
-- EXTRAÇÃO DE INFO DOS MOBS
-- ==========================================
local function GetMobInfo(mob)
    local info = {
        name = "Unknown",
        difficulty = "N/A",
        hp_current = nil,
        hp_max = nil,
        is_alive = false  -- ⚠️ NOVO: Flag de vida real
    }
    
    pcall(function()
        local billboard = mob:FindFirstChildWhichIsA("BillboardGui", true)
        if not billboard then return end
        
        for _, obj in pairs(billboard:GetDescendants()) do
            if obj:IsA("TextLabel") then
                if obj.Name == "EnemyName" then
                    info.name = obj.Text
                end
                
                if obj.Name == "Difficult" then
                    info.difficulty = obj.Text
                end
                
                if obj.Name == "Amount" and obj.Text:find("/") and not info.hp_current then
                    local current, max = obj.Text:match("([^/]+)/([^/]+)")
                    if current and max then
                        info.hp_current = ParsePower(current)
                        info.hp_max = ParsePower(max)
                        
                        -- ⚠️ VIDA REAL: Amount > 0 = vivo
                        info.is_alive = info.hp_current and info.hp_current > 0
                    end
                end
            end
        end
    end)
    
    return info
end

local function IsUUID(name)
    return name:match("^%x%x%x%x%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%x%x%x%x%x%x%x%x$")
end

local function IsRealMob(model)
    local success, result = pcall(function()
        if not model:IsA("Model") then return false end
        if not model:FindFirstChild("Humanoid") then return false end
        if not model:FindFirstChild("HumanoidRootPart") then return false end
        if Players:GetPlayerFromCharacter(model) then return false end
        
        if model.Parent then
            if model.Parent.Name == "Pets" or model.Parent.Name == "Generals" then
                return false
            end
        end
        
        return IsUUID(model.Name)
    end)
    
    return success and result or false
end

-- ==========================================
-- SISTEMA DE SCAN DE MOBS
-- ==========================================
local MobDatabase = {}

local function ScanAllMobs()
    -- ⚡ NOVO: Escaneia mobs SEM precisar de DPS (só registra HP)
    local mobsScanned = 0
    
    for _, mob in pairs(EnemiesFolder:GetChildren()) do
        if IsRealMob(mob) then
            local info = GetMobInfo(mob)
            
            if info.name and info.name ~= "Unknown" and info.hp_max then
                if not MobDatabase[info.name] then
                    MobDatabase[info.name] = {
                        name = info.name,
                        difficulty = info.difficulty,
                        hp_max = info.hp_max,
                        count = 1
                    }
                    mobsScanned = mobsScanned + 1
                else
                    MobDatabase[info.name].count = MobDatabase[info.name].count + 1
                end
            end
        end
    end
    
    print(string.format("📊 Scan completo: %d tipos de mobs encontrados", mobsScanned))
    return mobsScanned
end

-- ⚡ NOVA FUNÇÃO: Recalcula eficiência com DPS atual
local function RecalculateMobEfficiency(providedDPS, previousDPS)
    -- ⚡ USA DPS FORNECIDO OU MONITORA PROGRESSIVO (5s)
    local currentDPS = providedDPS or GetPlayerDPS(5)
    
    if currentDPS == 0 then
        print("⚠️ DPS = 0, mantendo análise anterior")
        return false
    end
    
    -- ⚡ USA DPS ANTERIOR FORNECIDO OU O GLOBAL
    local lastDPS = previousDPS or _G.LastValidDPS
    
    -- ⚡ NOVA LÓGICA: Recalcula se DPS aumentou OU caiu >50%
    local dpsChange = currentDPS - lastDPS
    local dpsChangePercent = (lastDPS > 0) and (dpsChange / lastDPS * 100) or 0
    
    -- Se DPS praticamente igual (variação <5%), mantém análise
    if math.abs(dpsChangePercent) < 5 then
        print(string.format("📊 DPS estável (%.1f%%), mantendo análise", dpsChangePercent))
        return false
    end      -- ⚠️ Se DPS caiu >50%, RECALCULA com DPS mais baixo
    if dpsChangePercent <= -50 then
        print(string.format("⚠️ DPS caiu %.1f%% (%s → %s) | Recalculando...", 
            math.abs(dpsChangePercent), FormatNumber(lastDPS), FormatNumber(currentDPS)))
    -- ✅ Se DPS aumentou >5%, RECALCULA com DPS mais alto
    elseif dpsChangePercent > 5 then
        print(string.format("📈 DPS aumentou %.1f%% (%s → %s) | Recalculando...", 
            dpsChangePercent, FormatNumber(lastDPS), FormatNumber(currentDPS)))
    else
        -- Mudança pequena (<5% e >-50%), mantém
        print(string.format("📊 DPS variou %.1f%%, mantendo análise", dpsChangePercent))
        return false
    end
    
    -- ✅ RECALCULA EFICIÊNCIA COM O NOVO DPS (maior ou menor)
    for name, data in pairs(MobDatabase) do
        local timeToKill = data.hp_max / currentDPS
        local efficiency = 1 / timeToKill
        
        data.timeToKill = timeToKill
        data.efficiency = efficiency
        data.calculatedWithDPS = currentDPS
    end
    
    _G.LastValidDPS = currentDPS
      -- ⚡ ATUALIZA MODO INTELIGENTE AUTOMATICAMENTE
    if _G.FarmMode == "Inteligente" then
        local oldBest = _G.BestMobCached
        _G.BestMobCached = GetBestMobByEfficiency()
        
        if oldBest ~= _G.BestMobCached then
            print(string.format("🎯 Modo Inteligente atualizado: %s → %s", oldBest or "?", _G.BestMobCached or "?"))
            
            Rayfield:Notify({
                Title = "🔄 Modo Inteligente Atualizado",
                Content = string.format("Novo alvo: %s", _G.BestMobCached),
                Duration = 4
            })
            
            -- ⚡ FORÇA TROCAR DE TARGET IMEDIATAMENTE (reseta cooldown)
            if _G.AutoFarm then
                CurrentTarget = nil
                CurrentTargetIsOpportunistic = false
                LastTargetSwitch = 0 -- ⚡ CORREÇÃO: Reseta cooldown para trocar AGORA
            end
        end
    end
    
    return true
end

-- ⚡ SISTEMA DE UPGRADE AUTOMÁTICO: Detecta one-shot e força troca para mob mais forte
local function ForceUpgradeToStrongerMob(providedDPS)
    if _G.FarmMode ~= "Inteligente" then
        print("⚠️ Upgrade automático só funciona no Modo Inteligente")
        return false
    end
    
    if not _G.BestMobCached or not MobDatabase[_G.BestMobCached] then
        print("⚠️ Nenhum mob selecionado para verificar upgrade")
        return false
    end
      local currentMob = MobDatabase[_G.BestMobCached]
    
    -- ⚡ USA DPS FORNECIDO OU MONITORA PROGRESSIVO (5s)
    local currentDPS = providedDPS or GetPlayerDPS(5)
    local timeToKill = currentMob.hp_max / currentDPS
    
    -- ✅ DETECTA ONE-SHOT: Se mata em menos de 1 segundo
    if timeToKill >= 1.1 then
        print(string.format("✅ Mob atual OK (%.1fs com DPS %s), sem necessidade de upgrade", 
            timeToKill, FormatNumber(currentDPS)))
        return false
    end
    print(string.format("⚡ ONE-SHOT DETECTADO! %s leva apenas %.2fs (DPS %s)", 
        currentMob.name, timeToKill, FormatNumber(currentDPS)))
    
    -- 🔍 BUSCA PRÓXIMO MOB MAIS FORTE (HP maior)
    local nextMob = nil
    local minHP = math.huge
    
    for name, data in pairs(MobDatabase) do
        -- Procura mob com HP MAIOR que o atual, mas o MENOR possível (próximo tier)
        if data.hp_max > currentMob.hp_max and data.hp_max < minHP then
            nextMob = name
            minHP = data.hp_max
        end
    end
    
    if not nextMob then
        print("⚠️ Não há mobs mais fortes disponíveis (você já está no máximo)")
        
        Rayfield:Notify({
            Title = "🏆 Mob Máximo Alcançado",
            Content = "Você já está no mob mais forte!",
            Duration = 5
        })
        
        return false
    end
    
    -- ✅ FORÇA UPGRADE!
    local oldMob = _G.BestMobCached
    _G.BestMobCached = nextMob
    
    print(string.format("🔼 UPGRADE AUTOMÁTICO: %s (%.2e HP) → %s (%.2e HP)", 
        oldMob, currentMob.hp_max, nextMob, MobDatabase[nextMob].hp_max))
    
    Rayfield:Notify({
        Title = "🔼 Upgrade Automático",
        Content = string.format("%s → %s", oldMob, nextMob),
        Duration = 5
    })
    
    -- 🔄 RECALCULA EFICIÊNCIA COM O NOVO MOB
    CurrentTarget = nil -- Força trocar de alvo
    RecalculateMobEfficiency()
    
    return true
end


local function GetMobList()
    local list = {}
    for name, _ in pairs(MobDatabase) do
        table.insert(list, name)
    end
    table.sort(list)
    return list
end

local function GetBestMobByEfficiency()
    local playerDPS = GetPlayerDPS()
    if playerDPS == 0 then 
        print("⚠️ GetBestMobByEfficiency: DPS = 0")
        return nil 
    end
    
    local best = nil
    local bestScore = -math.huge
    
    for name, data in pairs(MobDatabase) do
        -- ⚡ GARANTE QUE EFICIÊNCIA ESTÁ CALCULADA
        local timeToKill = data.timeToKill or (data.hp_max / playerDPS)
        
        -- NOVA LÓGICA: Penaliza mobs muito fracos e muito fortes
        -- Prioriza mobs que levam entre 1-5 segundos para matar
        local score = 0
        
        if timeToKill < 1 then
            -- Muito fraco: desperdiça tempo teleportando
            score = timeToKill * 0.3
        elseif timeToKill >= 1 and timeToKill <= 5 then
            -- IDEAL: mata rápido e não desperdiça tempo
            score = 100 / timeToKill
        elseif timeToKill > 5 and timeToKill <= 15 then
            -- BOM: ainda eficiente
            score = 50 / timeToKill
        else
            -- Muito forte: perde muito tempo
            score = 10 / timeToKill
        end
        
        -- Bônus por quantidade (mais mobs = menos teleporte)
        score = score * (1 + (data.count * 0.1))
        
        if score > bestScore then
            bestScore = score
            best = name
        end
    end
    
    return best
end

-- ==========================================
-- SISTEMA DE SELEÇÃO DE ALVO
-- ==========================================
-- ⚡ NOVO: Busca mobs "one-shot" (insta-kill) para farm oportunista
local function GetOpportunisticTarget()
    local currentDPS = _G.LastValidDPS
    if currentDPS == 0 then return nil end
    
    local oneShotMobs = {}
    
    -- Filtra mobs que podem ser mortos INSTANTANEAMENTE (<1.1s)
    for name, data in pairs(MobDatabase) do
        local timeToKill = data.hp_max / currentDPS
        
        if timeToKill < 1.1 then
            table.insert(oneShotMobs, {
                name = name,
                timeToKill = timeToKill,
                count = data.count
            })
        end
    end
      if #oneShotMobs == 0 then return nil end
    
    -- ⚡ PRIORIZA: Mob one-shot MAIS FORTE primeiro (maior HP) → menor HP
    -- Maximiza ganho matando os mobs mais fortes disponíveis enquanto aguarda ideal
    table.sort(oneShotMobs, function(a, b)
        -- Ordena por HP (maior para menor)
        local hpA = MobDatabase[a.name].hp_max
        local hpB = MobDatabase[b.name].hp_max
        return hpA > hpB
    end)
      -- ⚡ ITERA POR TODOS OS MOBS ONE-SHOT (do mais forte ao mais fraco)
    -- Se o primeiro não estiver disponível, tenta o próximo automaticamente
    if not LocalPlayer.Character or not LocalPlayer.Character:FindFirstChild("HumanoidRootPart") then
        return nil
    end
    
    local myPos = LocalPlayer.Character.HumanoidRootPart.Position
    local now = tick()
    
    -- Tenta cada mob one-shot na ordem de HP (maior → menor)
    for _, oneShotMob in ipairs(oneShotMobs) do
        local targetName = oneShotMob.name
        local closest = nil
        local minDist = math.huge
        
        -- Busca instâncias deste mob no mapa
        for _, mob in pairs(EnemiesFolder:GetChildren()) do
            if IsRealMob(mob) then
                local info = GetMobInfo(mob)
                
                if info.name == targetName and info.is_alive then
                    local uuid = mob.Name
                    local blacklistedUntil = KilledMobsBlacklist[uuid]
                    
                    if not blacklistedUntil or (now - blacklistedUntil) >= 5 then
                        local hrp = mob:FindFirstChild("HumanoidRootPart")
                        if hrp then
                            local dist = (hrp.Position - myPos).Magnitude
                            if dist < minDist then
                                minDist = dist
                                closest = mob
                            end
                        end
                    end
                end
            end
        end
        
        -- Se encontrou instância viva deste mob, retorna imediatamente
        if closest then
            return closest, true -- Retorna (mob, isOpportunistic=true)
        end
        
        -- Se não encontrou, continua para o próximo mob da lista
    end
    
    -- Nenhum mob one-shot disponível
    return nil
end

local function GetTargetMob()
    local targetName = nil
    
    if _G.FarmMode == "Inteligente" then
        -- USA CACHE (não recalcula toda hora)
        targetName = _G.BestMobCached
    elseif _G.FarmMode == "Especifico" then
        targetName = _G.SelectedMob
        
        -- CORREÇÃO: Se vier como tabela, converte para string
        if type(targetName) == "table" then
            targetName = targetName[1] or tostring(targetName)
        end
        
        -- Garante que seja string
        if targetName then
            targetName = tostring(targetName)
        end
    end
    
    -- Valida se o nome é válido
    if not targetName or targetName == "" or targetName == "Nenhum" or targetName == "(Escaneie primeiro)" then 
        return nil 
    end
      -- Procura QUALQUER mob VIVO mais próximo com esse nome (TIPO, não instância)
    local closest = nil
    local minDist = math.huge
    local mobsFound = 0
    local mobsAlive = 0
    
    if not LocalPlayer.Character or not LocalPlayer.Character:FindFirstChild("HumanoidRootPart") then
        return nil
    end    local myPos = LocalPlayer.Character.HumanoidRootPart.Position
    local now = tick()
    
    -- ⏱️ LIMPA BLACKLIST DE MOBS QUE JÁ RESPAWNARAM (>5s)
    for uuid, deathTime in pairs(KilledMobsBlacklist) do
        if (now - deathTime) > 5 then
            KilledMobsBlacklist[uuid] = nil
        end
    end
    
    -- ⚡ LIMPA CONTADOR DE TENTATIVAS DE MOBS MORTOS/EXPIRADOS
    for uuid, _ in pairs(TeleportAttempts) do
        local mobExists = false
        for _, mob in pairs(EnemiesFolder:GetChildren()) do
            if mob.Name == uuid then
                mobExists = true
                break
            end
        end
        
        if KilledMobsBlacklist[uuid] or not mobExists then
            TeleportAttempts[uuid] = nil
        end
    end
      -- ⚡ PRIORIDADE 1: Busca mob IDEAL
    for _, mob in pairs(EnemiesFolder:GetChildren()) do
        if IsRealMob(mob) then
            local hum = mob:FindFirstChild("Humanoid")
            local hrp = mob:FindFirstChild("HumanoidRootPart")
            local info = GetMobInfo(mob)
            
            -- DEBUG: Conta mobs deste tipo
            if info.name == targetName then
                mobsFound = mobsFound + 1
                
                -- ⚠️ IGNORA TODOS OS UUIDS NA BLACKLIST
                if KilledMobsBlacklist[mob.Name] then
                    -- Não conta como vivo
                else
                    -- ⚠️ USA VIDA REAL (Amount) AO INVÉS DE Humanoid.Health
                    if hum and hrp and info.is_alive then
                        mobsAlive = mobsAlive + 1
                        
                        local dist = (hrp.Position - myPos).Magnitude
                        if dist < minDist then
                            minDist = dist
                            closest = mob
                        end
                    end
                end
            end        end
    end
    
    -- ✅ Se encontrou o mob ideal, retorna imediatamente
    if closest then
        return closest, false -- Retorna (mob, isOpportunistic=false)
    end
    
    -- ⚡ PRIORIDADE 2: Se mob ideal não disponível, busca ONE-SHOT (modo inteligente apenas)
    if _G.FarmMode == "Inteligente" then
        return GetOpportunisticTarget() -- Retorna (mob, true) ou (nil)
    end
      return nil
end

-- ==========================================
-- MULTI-ATAQUE: BUSCA MÚLTIPLOS MOBS NA ÁREA
-- ==========================================
local function GetMultipleTargets()
    if not LocalPlayer.Character or not LocalPlayer.Character:FindFirstChild("HumanoidRootPart") then
        return {}
    end
    
    local myPos = LocalPlayer.Character.HumanoidRootPart.Position
    local now = tick()
    local targets = {}
    
    -- ⏱️ LIMPA BLACKLIST DE MOBS QUE JÁ RESPAWNARAM (>5s)
    for uuid, deathTime in pairs(KilledMobsBlacklist) do
        if (now - deathTime) > 5 then
            KilledMobsBlacklist[uuid] = nil
        end
    end
    
    -- Busca todos os mobs vivos na área especificada
    for _, mob in pairs(EnemiesFolder:GetChildren()) do
        if IsRealMob(mob) and not KilledMobsBlacklist[mob.Name] then
            local hum = mob:FindFirstChild("Humanoid")
            local hrp = mob:FindFirstChild("HumanoidRootPart")
            local info = GetMobInfo(mob)
            
            if hum and hrp and info.is_alive then
                local dist = (hrp.Position - myPos).Magnitude
                
                -- Verifica se está dentro da área de multi-ataque
                if dist <= _G.MultiAttackRange then
                    table.insert(targets, {
                        mob = mob,
                        distance = dist,
                        name = info.name,
                        hp = info.hp_current
                    })
                end
            end
        end
    end
    
    -- Ordena por distância (mais próximos primeiro)
    table.sort(targets, function(a, b)
        return a.distance < b.distance
    end)
    
    -- Retorna apenas a quantidade solicitada
    local result = {}
    for i = 1, math.min(#targets, _G.MultiAttackCount) do
        table.insert(result, targets[i].mob)
    end
    
    return result
end

-- ==========================================
-- SISTEMA DE ATAQUE
-- ==========================================
local function DetectAttackMethod()
    if AttackMethod then return end
    
    local Bridge = ReplicatedStorage:FindFirstChild("Bridge")
    if not Bridge then 
        AttackMethod = "click_only"
        return 
    end
    
    local success1 = pcall(function()
        if CurrentTarget then
            Bridge:FireServer("Attack", CurrentTarget)
        end
    end)
    
    if success1 then
        AttackMethod = "with_target"
        return
    end
    
    local success2 = pcall(function()
        Bridge:FireServer("Attack")
    end)
    
    AttackMethod = success2 and "without_target" or "click_only"
end

local function AttackTarget()
    if not CurrentTarget then return end
    
    local Bridge = ReplicatedStorage:FindFirstChild("Bridge")
    
    if not AttackMethod and Bridge then
        DetectAttackMethod()
    end
    
    -- ⚡ FUNÇÃO INTERNA: Executa ataque uma vez
    local function SingleAttack()
        if AttackMethod == "with_target" and Bridge then
            pcall(function()
                Bridge:FireServer("Attack", CurrentTarget)
            end)
        elseif AttackMethod == "without_target" and Bridge then
            pcall(function()
                Bridge:FireServer("Attack")
            end)
        else
            VirtualUser:CaptureController()
            VirtualUser:ClickButton1(Vector2.new(98, 98))
        end
    end
    
    -- ⚡ FAST CLICK: Ataca múltiplas vezes rapidamente
    if _G.FastClickEnabled then
        -- Executa 3-5 ataques consecutivos (simula spam de clique)
        for i = 1, 3 do
            SingleAttack()
            task.wait(_G.FastClickSpeed)
        end
    else
        -- Ataque normal (1x)
        SingleAttack()
    end
end

-- ==========================================
-- MONITORAMENTO DE SOULS
-- ==========================================
task.spawn(function()
    Stats.lastSouls = GetPlayerSouls()
    Stats.startTime = tick()
    
    while true do
        task.wait(0.5)
        
        local currentSouls = GetPlayerSouls()
        if currentSouls > Stats.lastSouls then
            local gained = currentSouls - Stats.lastSouls
            Stats.soulsGained = Stats.soulsGained + gained
            Stats.kills = Stats.kills + 1
            Stats.lastSouls = currentSouls
        end
    end
end)

-- ==========================================
-- LOOP PRINCIPAL DE FARM
-- ==========================================
local LastTargetSwitch = 0 -- ⚡ Timestamp da última troca de alvo
local MIN_TARGET_TIME = 0.1 -- ⚡ INSTANTÂNEO: Troca quase instantânea
local LastTeleport = 0 -- ⚡ Timestamp do último teleporte REAL
local MIN_TELEPORT_DISTANCE = 1 -- ⚡ MÍNIMO: Teleporta em qualquer distância
local TELEPORT_COOLDOWN = 0 -- ⚡ REMOVIDO: Sem cooldown (teleporte instantâneo)

local function StartFarm()
    while _G.AutoFarm do
        task.wait(0.1) -- ⚡ INSTANTÂNEO: 100+ FPS (máxima velocidade possível)
        
        pcall(function()
            if not LocalPlayer.Character or not LocalPlayer.Character:FindFirstChild("HumanoidRootPart") then 
                CurrentTarget = nil
                return 
            end
            
            local myRoot = LocalPlayer.Character.HumanoidRootPart
            local now = tick()
              -- FORÇA VERIFICAÇÃO A CADA LOOP (corrige bug de travamento)
            local isTargetValid = false
            
            if CurrentTarget and CurrentTarget.Parent then
                local hum = CurrentTarget:FindFirstChild("Humanoid")
                local hrp = CurrentTarget:FindFirstChild("HumanoidRootPart")
                
                -- ⚠️ USA VIDA REAL (Amount) AO INVÉS DE Humanoid.Health
                if hum and hrp then
                    local info = GetMobInfo(CurrentTarget)
                    if info.is_alive then
                        -- ⚡ VALIDAÇÃO EXTRA: Verifica se ainda é o mob ideal (Modo Inteligente)
                        if _G.FarmMode == "Inteligente" and _G.BestMobCached then
                            -- Se o mob ideal mudou (ex: Korveth → Venmor), invalida o target atual
                            if info.name ~= _G.BestMobCached and not CurrentTargetIsOpportunistic then
                                print(string.format("🔄 Mob ideal mudou (%s → %s), trocando alvo...", 
                                    info.name, _G.BestMobCached))
                                isTargetValid = false
                            else
                                isTargetValid = true
                            end
                        else
                            isTargetValid = true
                        end
                    end
                end
            end            -- ⚡ PERMANÊNCIA NO ALVO: Só troca se passou tempo mínimo E target morreu
            local canSwitchTarget = (now - LastTargetSwitch) >= MIN_TARGET_TIME            -- ⚡ MULTI-ATAQUE: Lógica completamente diferente
            if _G.FarmMode == "MultiAtaque" then
                -- Busca múltiplos alvos na área
                local targets = GetMultipleTargets()
                
                if #targets == 0 then
                    task.wait(1)
                    return
                end
                
                -- ⚡ TELEPORTA RAPIDAMENTE PARA CADA MOB E ATACA (efeito de ataque simultâneo)
                CurrentMultiTargets = targets
                
                for i, mob in ipairs(targets) do
                    local hrp = mob:FindFirstChild("HumanoidRootPart")
                    local hum = mob:FindFirstChild("Humanoid")
                    
                    if hrp and hum and mob.Parent then
                        local info = GetMobInfo(mob)
                          -- Só ataca se estiver vivo
                        if info.is_alive and info.hp_current and info.hp_current > 0 then
                            -- ⚡ TELEPORTA PARA O MOB (INSTANTÂNEO)
                            myRoot.CFrame = hrp.CFrame * CFrame.new(0, 0, _G.Distance)
                            myRoot.CFrame = CFrame.lookAt(myRoot.Position, hrp.Position)
                              -- ⚡ ATACA IMEDIATAMENTE (SEM DELAY)
                            CurrentTarget = mob
                            AttackTarget()
                            
                            -- ⚡ DELAY CONFIGURÁVEL entre ataques
                            task.wait(_G.MultiAttackSpeed)
                        else
                            -- Mob morto, adiciona à blacklist
                            KilledMobsBlacklist[mob.Name] = tick()
                        end
                    end
                end
                
                -- Já atacou todos os mobs, aguarda próxima iteração
                return
                
            else
                -- LÓGICA NORMAL (Inteligente/Específico)
                -- SE TARGET INVÁLIDO E PODE TROCAR, BUSCA NOVO
                if not isTargetValid and canSwitchTarget then
                    CurrentTarget = nil
                    CurrentTargetIsOpportunistic = false
                    local newTarget, isOpportunistic = GetTargetMob()
                    
                    if not newTarget then
                        -- Sem mobs disponíveis, aguarda respawn
                        task.wait(1)
                        return
                    end
                      CurrentTarget = newTarget
                    CurrentTargetIsOpportunistic = isOpportunistic or false
                    LastTargetSwitch = now
                    TeleportAttempts[newTarget.Name] = 0
                elseif not isTargetValid then
                    -- Target morto MAS ainda não passou tempo mínimo
                    -- Aguarda um pouco antes de trocar (reduz trocas excessivas)
                    task.wait(0.2)
                    return
                end
            end-- ⚡ ATUALIZA DPS E VERIFICA UPGRADE (a cada 5 minutos)
            if _G.FarmMode == "Inteligente" and (now - _G.LastDPSRefresh) >= 300 then
                _G.LastDPSRefresh = now
                
                -- ⚡ SALVA DPS ANTERIOR ANTES DE MONITORAR (para comparação)
                local previousDPS = _G.LastValidDPS
                
                -- 📊 MONITORA DPS PROGRESSIVO 1 VEZ (compartilhado entre upgrade e recálculo)
                local sharedDPS = GetPlayerDPS(5)
                
                -- 🔼 TENTA UPGRADE AUTOMÁTICO (usa DPS compartilhado)
                local upgraded = ForceUpgradeToStrongerMob(sharedDPS)
                
                -- Se não houve upgrade, recalcula eficiência (usa MESMO DPS, sem monitorar de novo)
                if not upgraded then
                    RecalculateMobEfficiency(sharedDPS, previousDPS)
                end
            end              -- TELEPORTA E ATACA (só se target 100% válido)
            if CurrentTarget then
                local hrp = CurrentTarget:FindFirstChild("HumanoidRootPart")
                local hum = CurrentTarget:FindFirstChild("Humanoid")
                
                -- ⚠️ VALIDAÇÃO COM VIDA REAL (Amount)
                if hrp and hum and CurrentTarget.Parent then
                    local info = GetMobInfo(CurrentTarget)
                      -- ⚠️ DUPLA VALIDAÇÃO: is_alive E hp_current > 0
                    if info.is_alive and info.hp_current and info.hp_current > 0 then
                        -- ⚡ MULTI-ATAQUE: NÃO teleporta para cada mob (já está na posição central)
                        if _G.FarmMode ~= "MultiAtaque" then
                            local targetPos = hrp.Position
                            local currentPos = myRoot.Position
                            local distance = (targetPos - currentPos).Magnitude
                            
                            local timeSinceLastTeleport = now - LastTeleport
                            local canTeleport = distance > MIN_TELEPORT_DISTANCE and timeSinceLastTeleport >= TELEPORT_COOLDOWN
                            
                            if canTeleport then
                                myRoot.CFrame = hrp.CFrame * CFrame.new(0, 0, _G.Distance)
                                myRoot.CFrame = CFrame.lookAt(myRoot.Position, hrp.Position)
                                LastTeleport = now
                                
                                local uuid = CurrentTarget.Name
                                TeleportAttempts[uuid] = (TeleportAttempts[uuid] or 0) + 1
                            end
                        end
                        
                        -- ATACA SEMPRE (mesmo sem teleportar)
                        AttackTarget()
                    else
                        -- Mob morto, adiciona à blacklist e limpa
                        KilledMobsBlacklist[CurrentTarget.Name] = tick()
                        CurrentTarget = nil
                        LastTargetSwitch = now
                    end
                else
                    -- Target inválido, limpa
                    CurrentTarget = nil
                    LastTargetSwitch = now
                end
            end
        end)
    end
end

-- ==========================================
-- UI - TAB PRINCIPAL
-- ==========================================
local Tab = Window:CreateTab("🎯 Auto Farm", 4483362458)

Tab:CreateSection("Controles")

-- VARIÁVEL GLOBAL PARA O DROPDOWN
local MobDropdown = nil

Tab:CreateButton({
   Name = "🔍 Escanear Mobs do Mapa",
   Callback = function()
        ScanAllMobs()
        local mobList = GetMobList()
        
        -- Adiciona "Nenhum" no início
        table.insert(mobList, 1, "Nenhum")
          -- Atualiza o dropdown se já existir
        if MobDropdown then
            MobDropdown:Refresh(mobList, true)
        end
        
        -- ⚡ NÃO CALCULA EFICIÊNCIA AQUI! Apenas mostra quantos mobs foram encontrados
        Rayfield:Notify({
            Title = "✅ Scan Completo",
            Content = (#mobList - 1) .. " tipos de mobs encontrados",
            Duration = 4
        })
        
        print("✅ Mobs escaneados:", table.concat(mobList, ", "))
   end,
})

Tab:CreateButton({
   Name = "🗑️ Limpar Banco de Mobs",
   Callback = function()
        -- Para o farm se estiver ativo
        if _G.AutoFarm then
            _G.AutoFarm = false
            CurrentTarget = nil
        end
        
        -- Limpa TUDO relacionado aos mobs
        MobDatabase = {}
        KilledMobsBlacklist = {}
        TeleportAttempts = {}
        _G.BestMobCached = nil
        _G.SelectedMob = nil
        _G.LastValidDPS = 0
        _G.LastDPSRefresh = 0
        
        -- Reseta dropdown
        if MobDropdown then
            MobDropdown:Refresh({"Nenhum", "(Escaneie primeiro)"}, true)
        end
        
        print("🗑️ Banco de dados de mobs ZERADO!")
        
        Rayfield:Notify({
            Title = "🗑️ Banco de Mobs Limpo",
            Content = "Escaneie os mobs do novo mundo",
            Duration = 4
        })
   end,
})

Tab:CreateToggle({
   Name = "▶️ Ativar Auto Farm",
   CurrentValue = false,
   Flag = "AutoFarm",
   Callback = function(Value)
        _G.AutoFarm = Value
        
        if Value then
            -- Verifica se há mobs escaneados
            if next(MobDatabase) == nil then
                Rayfield:Notify({
                    Title = "❌ Erro",
                    Content = "Escaneie os mobs primeiro!",
                    Duration = 5
                })
                _G.AutoFarm = false
                return
            end
              -- Verifica modo especifico
            if _G.FarmMode == "Especifico" then
                if not _G.SelectedMob or _G.SelectedMob == "Nenhum" or _G.SelectedMob == "(Escaneie primeiro)" then                    Rayfield:Notify({
                        Title = "❌ Erro",
                        Content = "Selecione um mob especifico primeiro!",
                        Duration = 5
                    })
                    _G.AutoFarm = false
                    return
                end
            end            -- CALCULA MELHOR MOB 1 VEZ AQUI (MODO INTELIGENTE)
            if _G.FarmMode == "Inteligente" then
                -- ⚡ MONITORA DPS PROGRESSIVO (5s) para cálculo inicial preciso
                local currentDPS = GetPlayerDPS(5)
                
                -- ⚡ CALCULA EFICIÊNCIA SE DPS DISPONÍVEL
                if currentDPS > 0 then
                    -- Verifica se precisa calcular eficiência
                    local needsCalculation = false
                    for _, data in pairs(MobDatabase) do
                        if not data.timeToKill then
                            needsCalculation = true
                            break
                        end
                    end
                    
                    if needsCalculation then
                        print("📊 Calculando eficiência pela primeira vez...")
                        
                        -- Calcula manualmente sem chamar RecalculateMobEfficiency (já monitorou DPS)
                        for name, data in pairs(MobDatabase) do
                            local timeToKill = data.hp_max / currentDPS
                            local efficiency = 1 / timeToKill
                            
                            data.timeToKill = timeToKill
                            data.efficiency = efficiency
                            data.calculatedWithDPS = currentDPS
                        end
                        
                        _G.LastValidDPS = currentDPS
                    end
                end
                
                _G.BestMobCached = GetBestMobByEfficiency()
                _G.LastDPSRefresh = tick() -- Marca timestamp inicial
                
                if not _G.BestMobCached then
                    Rayfield:Notify({
                        Title = "❌ Erro",
                        Content = "DPS não detectado! Ataque um mob primeiro",
                        Duration = 5
                    })
                    _G.AutoFarm = false
                    return
                end
                
                print("🎯 Modo Inteligente | Melhor mob:", _G.BestMobCached, "| DPS:", FormatNumber(_G.LastValidDPS))
            end
            
            Stats.kills = 0
            Stats.soulsGained = 0
            Stats.startTime = tick()
            Stats.lastSouls = GetPlayerSouls()
              task.spawn(StartFarm)
              local mode = ""
            if _G.FarmMode == "Inteligente" then
                mode = "Inteligente (" .. (_G.BestMobCached or "calculando...") .. ")"
            elseif _G.FarmMode == "MultiAtaque" then
                mode = string.format("Multi-Ataque (%d mobs, %d studs)", _G.MultiAttackCount, _G.MultiAttackRange)
            else
                mode = "Especifico (" .. tostring(_G.SelectedMob) .. ")"
            end
            
            Rayfield:Notify({
                Title = "✅ Auto Farm Ativado",
                Content = mode,
                Duration = 4
            })else
            CurrentTarget = nil
            _G.BestMobCached = nil  -- Limpa cache
            _G.LastDPSRefresh = 0   -- Reseta timer
            
            Rayfield:Notify({
                Title = "⏸️ Auto Farm Pausado",
                Content = "Farm desativado",
                Duration = 2
            })
        end
   end,
})

Tab:CreateSection("Modo de Farm")

-- TOGGLE: Modo Inteligente
local ToggleInteligente = Tab:CreateToggle({
   Name = "🧠 Modo Inteligente",
   CurrentValue = true,
   Callback = function(Value)
        if Value then
            _G.FarmMode = "Inteligente"
            
            -- Limpa cache anterior
            _G.BestMobCached = nil
            
            -- Desliga o toggle Específico se estiver ligado
            if ToggleEspecifico and ToggleEspecifico.CurrentValue then
                ToggleEspecifico:Set(false)
            end
            
            -- Desliga o toggle Multi-Ataque se estiver ligado
            if ToggleMultiAtaque and ToggleMultiAtaque.CurrentValue then
                ToggleMultiAtaque:Set(false)
            end
            
            Rayfield:Notify({
                Title = "Modo Inteligente Ativo",
                Content = "Farmará o mob mais eficiente (calculado ao ativar farm)",
                Duration = 3
            })
        else
            -- Se desligar, liga o Específico automaticamente
            if ToggleEspecifico then
                ToggleEspecifico:Set(true)
            end
        end
   end,
})

-- TOGGLE: Modo Específico
local ToggleEspecifico = Tab:CreateToggle({
   Name = "🎯 Modo Especifico",
   CurrentValue = false,
   Callback = function(Value)
        if Value then
            _G.FarmMode = "Especifico"
            
            -- Desliga o toggle Inteligente se estiver ligado
            if ToggleInteligente and ToggleInteligente.CurrentValue then
                ToggleInteligente:Set(false)
            end
            
            -- Desliga o toggle Multi-Ataque se estiver ligado
            if ToggleMultiAtaque and ToggleMultiAtaque.CurrentValue then
                ToggleMultiAtaque:Set(false)
            end
            
            Rayfield:Notify({
                Title = "Modo Especifico Ativo",
                Content = "Selecione um mob abaixo",
                Duration = 2
            })
        else
            -- Se desligar, liga o Inteligente automaticamente
            if ToggleInteligente then
                ToggleInteligente:Set(true)
            end
        end
   end,
})

-- TOGGLE: Modo Multi-Ataque
local ToggleMultiAtaque = Tab:CreateToggle({
   Name = "⚡ Modo Multi-Ataque",
   CurrentValue = false,
   Callback = function(Value)
        if Value then
            _G.FarmMode = "MultiAtaque"
            
            -- Desliga o toggle Inteligente se estiver ligado
            if ToggleInteligente and ToggleInteligente.CurrentValue then
                ToggleInteligente:Set(false)
            end
            
            -- Desliga o toggle Específico se estiver ligado
            if ToggleEspecifico and ToggleEspecifico.CurrentValue then
                ToggleEspecifico:Set(false)
            end
            
            Rayfield:Notify({
                Title = "⚡ Modo Multi-Ataque Ativo",
                Content = "Atacará " .. _G.MultiAttackCount .. " mobs simultaneamente",
                Duration = 3
            })
        else
            -- Se desligar, liga o Inteligente automaticamente
            if ToggleInteligente then
                ToggleInteligente:Set(true)
            end
        end
   end,
})

Tab:CreateSection("⚡ Configurações Multi-Ataque")

Tab:CreateSlider({
   Name = "Quantidade de Mobs",
   Range = {1, 10},
   Increment = 1,
   Suffix = " mobs",
   CurrentValue = 3,
   Flag = "MultiAttackCount",
   Callback = function(Value)
        _G.MultiAttackCount = Value
        
        if _G.FarmMode == "MultiAtaque" then
            Rayfield:Notify({
                Title = "⚡ Multi-Ataque Atualizado",
                Content = "Atacará " .. Value .. " mobs simultaneamente",
                Duration = 2
            })
        end
   end,
})

Tab:CreateSlider({
   Name = "Área de Ataque",
   Range = {10, 100},
   Increment = 5,
   Suffix = " studs",
   CurrentValue = 50,
   Flag = "MultiAttackRange",
   Callback = function(Value)
        _G.MultiAttackRange = Value
        
        if _G.FarmMode == "MultiAtaque" then
            Rayfield:Notify({
                Title = "⚡ Área Atualizada",
                Content = "Raio de busca: " .. Value .. " studs",
                Duration = 2
            })
        end
   end,
})

Tab:CreateSlider({
   Name = "⚡ Velocidade de Rotação",
   Range = {0.2, 500}, -- 0.2ms (EXTREMO) até 500ms
   Increment = 0.1,
   Suffix = " ms",
   CurrentValue = 0.2, -- Padrão: 0.2ms (MODO EXTREMO)
   Flag = "MultiAttackSpeed",
   Callback = function(Value)
        _G.MultiAttackSpeed = Value / 1000 -- Converte ms para segundos
        
        if _G.FarmMode == "MultiAtaque" then
            Rayfield:Notify({
                Title = "⚡ Velocidade Atualizada",
                Content = "Delay: " .. Value .. "ms entre mobs",
                Duration = 2
            })
        end
   end,
})

Tab:CreateParagraph({
   Title = "⚡ Como Funciona",
   Content = [[
O Modo Multi-Ataque permite atacar vários mobs ao mesmo tempo usando rotação Round-Robin:

🎯 Quantidade: Define quantos mobs atacar (1-10)
📏 Área: Raio de busca em studs (10-100)
🔄 Rotação: Alterna entre alvos automaticamente
⚡ Eficiência: Ideal para mobs com baixo HP

Exemplo: Com 3 mobs e 50 studs, o sistema ataca os 3 mobs mais próximos alternando entre eles.
   ]]
})

Tab:CreateSection("Seleção de Mob (Modo Específico)")

-- DROPDOWN: Lista de Mobs (Corrigido)
MobDropdown = Tab:CreateDropdown({
   Name = "Selecionar Mob",
   Options = {"Nenhum", "(Escaneie primeiro)"},
   CurrentValue = "Nenhum",
   Callback = function(Option)
        -- IMPORTANTE: Converte para STRING se vier como tabela
        local selectedMob = Option
        
        -- Se for tabela, pega o primeiro elemento
        if type(Option) == "table" then
            selectedMob = Option[1] or Option
        end
          -- Converte para string garantido
        selectedMob = tostring(selectedMob)
        
        if selectedMob == "(Escaneie primeiro)" or selectedMob == "Nenhum" then
            _G.SelectedMob = nil
            
            Rayfield:Notify({
                Title = "Seleção Limpa",
                Content = "Nenhum mob selecionado",
                Duration = 2
            })
        else
            _G.SelectedMob = selectedMob
            
            Rayfield:Notify({
                Title = "✅ Mob Selecionado",
                Content = selectedMob,
                Duration = 2
            })
        end
   end,
})

Tab:CreateSection("Configurações")

Tab:CreateSlider({
   Name = "Distância do Alvo",
   Range = {3, 15},
   Increment = 1,
   Suffix = " studs",
   CurrentValue = 5,
   Flag = "Distance",
   Callback = function(Value)
        _G.Distance = Value
   end,
})

Tab:CreateSection("ℹ️ Farm Oportunista")

Tab:CreateParagraph({
   Title = "⚡ Sistema Inteligente",
   Content = [[
No Modo Inteligente, quando o mob ideal não está disponível (respawn), o sistema automaticamente farma mobs "one-shot" (insta-kill) para maximizar ganho de souls/min.

✅ Prioriza sempre o mob ideal
⚡ Farma mobs fracos enquanto aguarda
📈 Elimina tempo ocioso
💎 Maximiza eficiência total
   ]]
})

-- ==========================================
-- UI - TAB ESTATÍSTICAS
-- ==========================================
local TabStats = Window:CreateTab("📊 Estatísticas", 4483345998)

TabStats:CreateSection("Stats em Tempo Real")

local StatsLabel = TabStats:CreateParagraph({Title = "Carregando...", Content = "Aguarde"})

task.spawn(function()
    while true do
        task.wait(1)
        
        local dps = GetPlayerDPS()
        local power = GetPlayerPower()
        local souls = GetPlayerSouls()
        local elapsed = tick() - Stats.startTime        local killsPerMin = elapsed > 0 and (Stats.kills / elapsed * 60) or 0
        local soulsPerMin = elapsed > 0 and (Stats.soulsGained / elapsed * 60) or 0
          -- ⚡ Monta string do target com indicador de farm oportunista ou multi-ataque
        local targetText = "Nenhum"
        if CurrentTarget then
            local mobInfo = GetMobInfo(CurrentTarget)
            if _G.FarmMode == "MultiAtaque" then
                targetText = string.format("⚡ Multi-Ataque (%d mobs)", #CurrentMultiTargets)
            elseif CurrentTargetIsOpportunistic then
                targetText = string.format("%s ⚡ (Oportunista)", mobInfo.name)
            else
                targetText = mobInfo.name
            end
        end
        
        local content = string.format([[
💪 Power: %s
⚡ DPS: %s
💎 Souls: %s

📈 FARM STATS:
- Kills: %d
- Souls Ganhas: %s
- Kills/Min: %.1f
- Souls/Min: %s
- Tempo: %.0f min

🎯 Target: %s
        ]], 
        FormatNumber(power), 
        FormatNumber(dps), 
        FormatNumber(souls),
        Stats.kills, 
        FormatNumber(Stats.soulsGained), 
        killsPerMin, 
        FormatNumber(soulsPerMin), 
        elapsed / 60,
        targetText)
        
        StatsLabel:Set({
            Title = "Stats do Player",
            Content = content
        })
    end
end)

TabStats:CreateButton({
   Name = "🔄 Resetar Estatísticas",
   Callback = function()
        Stats.kills = 0
        Stats.soulsGained = 0
        Stats.startTime = tick()
        Stats.lastSouls = GetPlayerSouls()
        
        Rayfield:Notify({
            Title = "Stats Resetadas",
            Content = "Contadores zerados!",
            Duration = 2
        })
   end,
})

-- ==========================================
-- UI - TAB ANÁLISE DE MOBS
-- ==========================================
local TabMobs = Window:CreateTab("👾 Mobs", 4483362458)

TabMobs:CreateSection("Banco de Dados de Mobs")

local MobsLabel = TabMobs:CreateParagraph({Title = "Escaneie primeiro", Content = "Use o botão Escanear no Auto Farm"})

-- ⚡ FUNÇÃO REUTILIZÁVEL: Atualiza análise de mobs
local function UpdateMobAnalysis()
    if next(MobDatabase) == nil then
        MobsLabel:Set({
            Title = "Nenhum mob escaneado",
            Content = "Use o botão Escanear no Auto Farm"
        })
        return
    end
    
    -- Verifica se já foi calculada eficiência
    local hasEfficiency = false
    for _, data in pairs(MobDatabase) do
        if data.timeToKill then
            hasEfficiency = true
            break
        end
    end
    
    if not hasEfficiency then
        -- Mostra apenas HP sem análise de tempo
        local sorted = {}
        for name, data in pairs(MobDatabase) do
            table.insert(sorted, data)
        end
        
        table.sort(sorted, function(a, b) 
            return a.hp_max < b.hp_max 
        end)
        
        local content = "⚠️ Análise pendente\n(Ative o farm para calcular)\n\n📋 MOBS ENCONTRADOS:\n\n"
        
        for i, data in ipairs(sorted) do
            content = content .. string.format(
                "#%d %s\nHP: %s | x%d no mapa\n\n",
                i, data.name, FormatNumber(data.hp_max), data.count
            )
        end
        
        MobsLabel:Set({
            Title = "Scan de " .. #sorted .. " Mobs",
            Content = content
        })
        return
    end
    
    -- Ordena por eficiência (só se foi calculada)
    local sorted = {}
    for name, data in pairs(MobDatabase) do
        table.insert(sorted, data)
    end
    
    table.sort(sorted, function(a, b) 
        local aTime = a.timeToKill or math.huge
        local bTime = b.timeToKill or math.huge
        return aTime < bTime
    end)
    
    -- Pega o DPS usado no cálculo
    local usedDPS = sorted[1] and sorted[1].calculatedWithDPS or 0
    
    local content = string.format("📊 DPS Usado: %s\n\n🎯 RANKING:\n\n", FormatNumber(usedDPS))
    
    for i, data in ipairs(sorted) do
        if data.timeToKill then
            local status = ""
            local emoji = ""
            if data.timeToKill < 1 then
                status = "Muito Fraco"
                emoji = "⚡"
            elseif data.timeToKill >= 1 and data.timeToKill <= 5 then
                status = "IDEAL ⭐"
                emoji = "✅"
            elseif data.timeToKill > 5 and data.timeToKill <= 15 then
                status = "BOM"
                emoji = "✅"
            else
                status = "Muito Forte"
                emoji = "❌"
            end
            
            content = content .. string.format(
                "%s #%d %s\nHP: %s | %.1fs\n%s | x%d no mapa\n\n",
                emoji, i, data.name, FormatNumber(data.hp_max), data.timeToKill, status, data.count
            )
        end
    end
    
    MobsLabel:Set({
        Title = "Análise de " .. #sorted .. " Mobs",
        Content = content
    })
end

-- ⚡ ATUALIZAÇÃO AUTOMÁTICA: Atualiza análise a cada 2 segundos
task.spawn(function()
    while true do
        task.wait(2)
        
        -- Só atualiza se houver mobs escaneados E eficiência calculada
        local hasData = next(MobDatabase) ~= nil
        local hasEfficiency = false
        
        if hasData then
            for _, data in pairs(MobDatabase) do
                if data.timeToKill then
                    hasEfficiency = true
                    break
                end
            end
        end
        
        if hasData and hasEfficiency then
            UpdateMobAnalysis()
        end
    end
end)

TabMobs:CreateButton({
   Name = "📋 Mostrar Análise Completa",
   Callback = function()
        if next(MobDatabase) == nil then
            Rayfield:Notify({
                Title = "Erro",
                Content = "Escaneie os mobs primeiro!",
                Duration = 3
            })
            return
        end
        
        -- ⚡ VERIFICA SE PRECISA CALCULAR EFICIÊNCIA
        local needsCalculation = false
        for _, data in pairs(MobDatabase) do
            if not data.timeToKill then
                needsCalculation = true
                break
            end
        end
        
        if needsCalculation then
            -- ⚡ FORÇA CÁLCULO COM MONITORAMENTO PROGRESSIVO (5s)
            Rayfield:Notify({
                Title = "📊 Calculando Eficiência",
                Content = "Monitorando DPS por 5 segundos...",
                Duration = 5
            })
            
            print("⚡ Forçando cálculo de eficiência (botão Mostrar Análise)")
            RecalculateMobEfficiency()
        end
        
        UpdateMobAnalysis()
   end,
})

TabMobs:CreateButton({
   Name = "🔍 Rescanear Mobs",
   Callback = function()
        ScanAllMobs()
        local mobList = GetMobList()
        
        -- Limpa cache do Modo Inteligente (força recálculo)
        _G.BestMobCached = nil
        
        Rayfield:Notify({
            Title = "Rescan Completo",
            Content = #mobList .. " mobs | Cache limpo",
            Duration = 3
        })
   end,
})

-- ==========================================
-- UI - TAB PLAYER
-- ==========================================
local TabPlayer = Window:CreateTab("⚙️ Player", 4483345998)

TabPlayer:CreateSection("Movimento")

TabPlayer:CreateSlider({
   Name = "Velocidade",
   Range = {16, 300},
   Increment = 1,
   Suffix = " speed",
   CurrentValue = 16,
   Callback = function(Value)
      if LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("Humanoid") then
          LocalPlayer.Character.Humanoid.WalkSpeed = Value
      end
   end,
})

TabPlayer:CreateSection("Informações")

local InfoLabel = TabPlayer:CreateParagraph({Title = "Sistema", Content = "Carregando..."})

task.spawn(function()
    while true do
        task.wait(2)
        
        local nextRefresh = 600 - (tick() - _G.LastDPSRefresh)
        if nextRefresh < 0 then nextRefresh = 0 end
        
        local info = string.format([[
✅ Auto Farm: %s
✅ Anti-AFK: Ativo
✅ Scan de Mobs: Ativo
✅ DPS Tracker: Ativo (10min)

🔧 Método de Ataque: %s
💾 DPS Atual: %.2e
⏱️ Próximo Refresh: %.0fs

📍 Versão: 3.0 OPORTUNISTA
⚡ Farm Inteligente com Sistema Oportunista
        ]], 
        _G.AutoFarm and "Ativo" or "Pausado",
        AttackMethod or "Detectando...",
        _G.LastValidDPS,
        nextRefresh)
        
        InfoLabel:Set({
            Title = "Status do Sistema",
            Content = info
        })
    end
end)

-- ==========================================
-- ANTI-AFK
-- ==========================================
LocalPlayer.Idled:Connect(function()
   VirtualUser:Button2Down(Vector2.new(0,0),workspace.CurrentCamera.CFrame)
   task.wait(1)
   VirtualUser:Button2Up(Vector2.new(0,0),workspace.CurrentCamera.CFrame)
end)

-- ==========================================
-- INICIALIZAÇÃO
-- ==========================================
print("✅ André Hub CORRIGIDO carregado!")
print("📍 PASSOS:")
print("1. Clique em 'Escanear Mobs do Mapa'")
print("2. Escolha o modo (Inteligente ou Específico)")
print("3. Se específico, selecione o mob")
print("4. Ative o Auto Farm")

Rayfield:Notify({
    Title = "André Hub",
    Content = "✅ Script carregado! Escaneie os mobs primeiro",
    Duration = 5
})

Rayfield:LoadConfiguration()
