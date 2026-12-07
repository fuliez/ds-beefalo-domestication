-- ============================================================================
-- BeefaloUtils：皮弗娄牛驯养状态判定与数值格式化公共工具库
-- 严格对齐《饥荒：单机版》（本体 / 巨人国 / 海难 / 哈姆雷特）源码逻辑。
-- ============================================================================

local BeefaloUtils = {}

BeefaloUtils.MINIMAP_ATLAS = "images/minimap/beefalo_tamed_map.xml"
BeefaloUtils.MINIMAP_ICON = "beefalo_tamed_map.tex"

local TENDENCY_LABELS = {
    DEFAULT = "普通",
    RIDER = "行者",
    ORNERY = "战牛",
    PUDGY = "肥牛",
}

function BeefaloUtils.IsBeefalo(inst)
    return inst ~= nil and inst:IsValid() and inst.prefab == "beefalo"
end

function BeefaloUtils.IsAlive(inst)
    if inst == nil or not inst:IsValid() then
        return false
    end
    local health = inst.components and inst.components.health or nil
    return health == nil or not health:IsDead()
end

-- 判断是否为「开始驯养或已驯化」的皮弗娄牛：
--   - 喂 1 口草/树枝即获得顺从度(+10%)并立即开始涨驯服度，立刻纳入判定；
--   - 仅吹牛角吸引的野生牛顺从度与驯服度均为 0 且未上鞍，不会误判；
--   - 若长期未照料彻底退化为野生（驯服度=0、顺从度=0、未驯化、未上鞍），自动解除判定。
function BeefaloUtils.IsTamingOrDomesticated(inst)
    if not BeefaloUtils.IsBeefalo(inst) or not BeefaloUtils.IsAlive(inst) then
        return false
    end

    local comps = inst.components
    if comps == nil then
        return false
    end

    local dom = comps.domesticatable
    if dom ~= nil then
        if dom:IsDomesticated() then
            return true
        end
        local dom_val = dom:GetDomestication()
        if type(dom_val) == "number" and dom_val > 0 then
            return true
        end
        local obe_val = dom:GetObedience()
        if type(obe_val) == "number" and obe_val > 0 then
            return true
        end
    end

    local rideable = comps.rideable
    if rideable ~= nil and rideable:IsSaddled() then
        return true
    end

    return false
end

-- 按原版 beefalo.lua:SetTendency 规则精确计算当前主导倾向
function BeefaloUtils.ComputeEffectiveTendency(inst)
    if inst == nil or inst.components == nil then
        return "DEFAULT"
    end

    local dom = inst.components.domesticatable
    if dom == nil then
        return inst.tendency or "DEFAULT"
    end

    if dom:IsDomesticated() then
        return inst.tendency or "DEFAULT"
    end

    local tendencies = dom.tendencies
    if type(tendencies) ~= "table" then
        return inst.tendency or "DEFAULT"
    end

    local sum = 0
    local max_key = nil
    local max_val = 0
    for k, v in pairs(tendencies) do
        if type(v) == "number" and v > 0 then
            sum = sum + v
            if v > max_val then
                max_val = v
                max_key = k
            end
        end
    end

    if sum < 0.1 or max_val * 2 < sum or max_key == nil then
        return "DEFAULT"
    end
    return max_key
end

function BeefaloUtils.GetTendencyLabel(tendency_key)
    return TENDENCY_LABELS[tendency_key] or TENDENCY_LABELS.DEFAULT
end

function BeefaloUtils.IsInMood(inst)
    if inst == nil or inst.components == nil then
        return false
    end
    if inst.components.mood ~= nil and inst.components.mood:IsInMood() then
        return true
    end
    local hm = inst.components.herdmember
    local herd = hm ~= nil and hm:GetHerd() or nil
    if herd ~= nil and herd.components ~= nil and herd.components.mood ~= nil and herd.components.mood:IsInMood() then
        return true
    end
    return false
end

function BeefaloUtils.IsSalted(inst)
    local sl = inst ~= nil and inst.components and inst.components.saltlicker or nil
    return sl ~= nil and sl.salted == true
end

function BeefaloUtils.GetBrushStatus(inst)
    local brushable = inst ~= nil and inst.components and inst.components.brushable or nil
    if brushable == nil then
        return false, nil
    end
    if not brushable.brushable then
        return false, "已剃毛"
    end
    local ok, prizes = pcall(function()
        return brushable:CalculateNumPrizes()
    end)
    if ok and type(prizes) == "number" and prizes > 0 then
        return true, "今日可刷毛"
    end
    return false, "今日已刷"
end

function BeefaloUtils.Clamp01(v)
    if type(v) ~= "number" or v ~= v then
        return 0
    end
    if v < 0 then
        return 0
    elseif v > 1 then
        return 1
    end
    return v
end

function BeefaloUtils.FormatInt(v)
    if type(v) ~= "number" or v ~= v then
        return "0"
    end
    return tostring(math.max(0, math.floor(v + 0.5)))
end

function BeefaloUtils.FormatDomesticationPercent(val, is_domesticated, is_latched)
    if is_domesticated or is_latched then
        return "100%"
    end
    local p = BeefaloUtils.Clamp01(val)
    if p >= 1.0 then
        return "100%"
    elseif p >= 0.9995 then
        return "99.9%"
    elseif p > 0 and p < 0.0005 then
        return "0.1%"
    end
    return string.format("%.1f%%", p * 100)
end

function BeefaloUtils.FormatSimplePercent(val)
    local p = BeefaloUtils.Clamp01(val)
    return tostring(math.floor(p * 100 + 0.5)) .. "%"
end

-- 采集一帧完整的驯养与生命体征快照（供检查文案与骑乘状态栏共享）
function BeefaloUtils.GetStatusSnapshot(inst)
    if not BeefaloUtils.IsBeefalo(inst) then
        return nil
    end

    local comps = inst.components or {}
    local dom = comps.domesticatable
    local health = comps.health
    local hunger = comps.hunger
    local rideable = comps.rideable

    local is_domesticated = dom ~= nil and dom:IsDomesticated() or false
    local dom_val = dom ~= nil and BeefaloUtils.Clamp01(dom:GetDomestication()) or 0
    local dom_latch = dom ~= nil and dom.domestication_latch == true or false
    local obe_val = dom ~= nil and BeefaloUtils.Clamp01(dom:GetObedience()) or 0

    local hp_cur = health ~= nil and math.max(0, health.currenthealth or 0) or 0
    local hp_max = health ~= nil and math.max(1, health.maxhealth or 500) or 500
    local hp_pct = BeefaloUtils.Clamp01(hp_cur / hp_max)

    local hun_cur = hunger ~= nil and math.max(0, hunger.current or 0) or 0
    local hun_max = hunger ~= nil and math.max(1, hunger.max or 375) or 375
    local hun_pct = BeefaloUtils.Clamp01(hun_cur / hun_max)

    local tendency_key = BeefaloUtils.ComputeEffectiveTendency(inst)
    local can_brush, brush_label = BeefaloUtils.GetBrushStatus(inst)

    return {
        is_domesticated = is_domesticated,
        domestication = dom_val,
        domestication_latch = dom_latch,
        obedience = obe_val,
        hp_cur = hp_cur,
        hp_max = hp_max,
        hp_pct = hp_pct,
        hunger_cur = hun_cur,
        hunger_max = hun_max,
        hunger_pct = hun_pct,
        tendency = tendency_key,
        tendency_label = BeefaloUtils.GetTendencyLabel(tendency_key),
        is_saddled = rideable ~= nil and rideable:IsSaddled() or false,
        is_in_mood = BeefaloUtils.IsInMood(inst),
        is_salted = BeefaloUtils.IsSalted(inst),
        decay_paused = dom ~= nil and dom.domesticationdecaypaused == true or false,
        can_brush = can_brush,
        brush_label = brush_label,
    }
end

return BeefaloUtils
