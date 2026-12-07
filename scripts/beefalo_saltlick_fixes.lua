-- ============================================================================
-- 模块 6：原版养牛相关底层小 Bug 修复（寻盐脑循环笔误 + 本体/巨人国牛自动回血缺失）
-- 注：舔盐块（saltlick）检查追加剩余耐久与预计天数已由 beefalo_inspect.lua 协同接管。
--
-- 修复清单（均经本地全 DLC 源码逐行核实）：
--   1. 修复 braincommon.lua:17 FindSaltlick 源码笔误：
--      原版写成 `not inst:HasTag("saltlick")`（误查牛自身而非 inst._brainsaltlick），
--      导致所有舔盐生物每 0.25s 脑循环都在重复调用 FindEntity 全范围搜盐。
--      修正为 `not inst._brainsaltlick:HasTag("saltlick")`，净正向降低 CPU 开销。
--   2. 修复本体/巨人国（data/scripts/prefabs/beefalo.lua）缺失自动回血与残血提示事件：
--      海难（DLC0002）与哈姆雷特（DLC0003）的 beefalo.lua 均正确调用了
--      `health:StartRegen(TUNING.BEEFALO_HEALTH_REGEN, TUNING.BEEFALO_HEALTH_REGEN_PERIOD)`
--      与 `ListenForEvent("healthdelta", OnHealthDelta)`，而本体/巨人国虽然定义了常量
--      与函数却漏掉了这两行调用，导致纯巨人国牛永远不会自然回血。
--      本模块仅在 `health.regen == nil` 时补齐，海难/哈姆雷特下自动空过零重复。
-- ============================================================================

local BeefaloSaltlickFixes = {}

local function PatchBrainCommonSaltlick(GLOBAL)
    local ok, BrainCommon = GLOBAL.pcall(GLOBAL.require, "brains/braincommon")
    if not ok or type(BrainCommon) ~= "table" or BrainCommon._bd_saltlick_bugfix_applied then
        return
    end
    BrainCommon._bd_saltlick_bugfix_applied = true

    local WhileNode = GLOBAL.rawget(GLOBAL, "WhileNode")
    local Wander = GLOBAL.rawget(GLOBAL, "Wander")
    local FindEntity = GLOBAL.rawget(GLOBAL, "FindEntity")
    local Remap = GLOBAL.rawget(GLOBAL, "Remap")
    if WhileNode == nil or Wander == nil or FindEntity == nil or Remap == nil then
        return
    end

    local TIME_TO_SEEK_SALT = 16

    local function OnSaltlickPlaced(inst)
        inst._brainsaltlick = nil
        inst:RemoveEventCallback("saltlick_placed", OnSaltlickPlaced)
    end

    local function FindSaltlickFixed(inst)
        if inst._brainsaltlick == nil
            or not inst._brainsaltlick:IsValid()
            or not inst._brainsaltlick:HasTag("saltlick")
            or inst._brainsaltlick:IsInLimbo()
            or (inst._brainsaltlick.components.burnable ~= nil and inst._brainsaltlick.components.burnable:IsBurning())
            or inst._brainsaltlick:HasTag("burnt")
        then
            local hadsaltlick = inst._brainsaltlick ~= nil
            local check_dist = (GLOBAL.TUNING ~= nil and GLOBAL.TUNING.SALTLICK_CHECK_DIST) or 20
            inst._brainsaltlick = FindEntity(inst, check_dist, nil, { "saltlick" }, { "INLIMBO", "fire", "burnt" })
            if inst._brainsaltlick ~= nil then
                if not hadsaltlick then
                    inst:ListenForEvent("saltlick_placed", OnSaltlickPlaced)
                end
            elseif hadsaltlick then
                inst:RemoveEventCallback("saltlick_placed", OnSaltlickPlaced)
            end
        end
        return inst._brainsaltlick ~= nil
    end

    local function WanderFromSaltlickDistFn(inst)
        local TUNING = GLOBAL.TUNING
        local use_dist = (TUNING ~= nil and TUNING.SALTLICK_USE_DIST) or 4
        local check_dist = (TUNING ~= nil and TUNING.SALTLICK_CHECK_DIST) or 20
        local t = inst.components.timer ~= nil and (inst.components.timer:GetTimeLeft("salt") or 0) or nil
        return t ~= nil
            and t < TIME_TO_SEEK_SALT
            and Remap(math.max(TIME_TO_SEEK_SALT * 0.5, t), TIME_TO_SEEK_SALT * 0.5, TIME_TO_SEEK_SALT, use_dist * 0.75, check_dist * 0.75)
            or check_dist * 0.75
    end

    BrainCommon.AnchorToSaltlick = function(inst)
        local node = WhileNode(
            function()
                return FindSaltlickFixed(inst)
            end,
            "Stay Near Salt",
            Wander(
                inst,
                function()
                    return inst._brainsaltlick ~= nil
                        and inst._brainsaltlick:IsValid()
                        and inst._brainsaltlick:GetPosition()
                        or inst:GetPosition()
                end,
                WanderFromSaltlickDistFn
            )
        )

        local old_onstop = node.OnStop
        node.OnStop = function()
            if inst._brainsaltlick ~= nil then
                inst:RemoveEventCallback("saltlick_placed", OnSaltlickPlaced)
                inst._brainsaltlick = nil
            end
            if old_onstop ~= nil then
                old_onstop(node)
            end
        end

        return node
    end
end

local function OnMountHealthDeltaFallback(inst, data)
    if data ~= nil
        and type(data.oldpercent) == "number"
        and type(data.newpercent) == "number"
        and data.oldpercent >= 0.2
        and data.newpercent < 0.2
        and inst.components ~= nil
        and inst.components.rideable ~= nil
        and inst.components.rideable.rider ~= nil
    then
        inst.components.rideable.rider:PushEvent("mountwounded")
    end
end

function BeefaloSaltlickFixes.Init(env)
    local GLOBAL = env.GLOBAL

    -- 1. 立即修补 brains/braincommon（早于任何牛/羊/象脑实例构造）
    PatchBrainCommonSaltlick(GLOBAL)

    -- 2. 补齐本体/巨人国 beefalo 缺失的自动回血与残血骑手提醒事件
    env.AddPrefabPostInit("beefalo", function(inst)
        if inst == nil or inst.components == nil then
            return
        end

        local health = inst.components.health
        local TUNING = GLOBAL.TUNING
        if health ~= nil and health.regen == nil and TUNING ~= nil
            and type(TUNING.BEEFALO_HEALTH_REGEN) == "number"
            and type(TUNING.BEEFALO_HEALTH_REGEN_PERIOD) == "number"
        then
            health:StartRegen(TUNING.BEEFALO_HEALTH_REGEN, TUNING.BEEFALO_HEALTH_REGEN_PERIOD)

            -- 仅在本体/巨人国漏掉 healthdelta 监听时补挂（避免海难/哈姆雷特重复触发）
            local listeners = inst.event_listeners and inst.event_listeners["healthdelta"]
            local has_self_listener = listeners ~= nil and listeners[inst] ~= nil and #listeners[inst] > 0
            if not has_self_listener then
                inst:ListenForEvent("healthdelta", OnMountHealthDeltaFallback)
            end
        end
    end)
end

return BeefaloSaltlickFixes
