-- ============================================================================
-- 模块 1：检查开始驯养的皮弗娄牛时追加驯服度与详细状态（并协同舔盐块检查提示）
-- 设计原则：
--   1. 原型级 Hook Inspectable:GetDescription，保留全部角色原版检查台词与状态
--      （含 FOLLOWER / NAKED / DOMESTICATED / ORNERY / RIDER / PUDGY / SLEEPING 等），
--      在其后以换行拼接附加数值，绝不覆盖原版台词。
--   2. 严格排除全黑无法视物（DARK_CUTOFF）与近视模糊（DESCRIBE_NEARSIGHTED）场景，
--      仅对存活且已开始驯养的皮弗娄牛生效，未开始驯养的野生牛保持 100% 原版文案。
--   3. 包装 ACTIONS.LOOKAT.fn（与 survival_qol_tweaks 的雪球机范围显示 100% 正交兼容），
--      为附带数值的检查气泡适度延长显示时间，并兼容维斯/威尔伯特殊台词（special_speech）。
-- ============================================================================

local BeefaloUtils = require("beefalo_utils")

local BeefaloInspect = {}

local function IsBlockedByDarkOrVision(GLOBAL, target, viewer)
    if target == nil or not target:IsValid() then
        return true
    end

    local TheSim = GLOBAL.TheSim
    local TUNING = GLOBAL.TUNING
    if TheSim ~= nil and TUNING ~= nil and type(TUNING.DARK_CUTOFF) == "number" and target.Transform ~= nil then
        local light = TheSim:GetLightAtPoint(target.Transform:GetWorldPosition())
        if type(light) == "number" and light < TUNING.DARK_CUTOFF then
            return true
        end
    end

    if viewer ~= nil and viewer.components ~= nil and viewer.components.vision ~= nil then
        local vision = viewer.components.vision
        if not vision.focused and type(vision.testsight) == "function" and not vision:testsight(target) then
            return true
        end
    end

    return false
end

local function BuildBeefaloSuffix(inst, mode)
    local snap = BeefaloUtils.GetStatusSnapshot(inst)
    if snap == nil then
        return nil
    end

    local dom_str = BeefaloUtils.FormatDomesticationPercent(snap.domestication, snap.is_domesticated, snap.domestication_latch)

    if mode == "domestication_only" then
        if snap.is_domesticated then
            return "驯服度：100%（已驯化·" .. snap.tendency_label .. "）"
        elseif snap.domestication_latch then
            return "驯服度：100%（喂一口完成驯化）"
        else
            return "驯服度：" .. dom_str
        end
    end

    -- detailed 模式：两行清爽信息
    local obe_str = BeefaloUtils.FormatSimplePercent(snap.obedience)
    local line1
    if snap.is_domesticated then
        line1 = "驯服度：100%（已驯化·" .. snap.tendency_label .. "） | 顺从度：" .. obe_str
    elseif snap.domestication_latch then
        line1 = "驯服度：100%（待喂食完成驯化） | 顺从度：" .. obe_str
    else
        line1 = "驯服度：" .. dom_str .. "（倾向：" .. snap.tendency_label .. "） | 顺从度：" .. obe_str
    end

    local hun_str = BeefaloUtils.FormatInt(snap.hunger_cur)
        .. "/" .. BeefaloUtils.FormatInt(snap.hunger_max)
        .. " (" .. BeefaloUtils.FormatSimplePercent(snap.hunger_pct) .. ")"
    local hp_str = BeefaloUtils.FormatInt(snap.hp_cur) .. "/" .. BeefaloUtils.FormatInt(snap.hp_max)

    local parts = {
        "饱食：" .. hun_str,
        "血量：" .. hp_str,
    }
    if snap.brush_label ~= nil then
        table.insert(parts, snap.brush_label)
    end
    if snap.is_salted then
        table.insert(parts, "舔盐保护中")
    end
    if snap.is_in_mood then
        table.insert(parts, "发情中")
    end

    return line1 .. "\n" .. table.concat(parts, " | ")
end

local function BuildSaltlickSuffix(GLOBAL, inst)
    if inst == nil or not inst:IsValid() or inst.prefab ~= "saltlick" or inst:HasTag("burnt") then
        return nil
    end

    local fu = inst.components and inst.components.finiteuses or nil
    if fu == nil then
        return nil
    end

    local cur = math.max(0, fu.current or (type(fu.GetUses) == "function" and fu:GetUses()) or 0)
    local total = math.max(1, fu.total or 240)
    if cur <= 0 then
        return "舔盐块已耗尽（0%）"
    end

    local pct = math.floor(BeefaloUtils.Clamp01(cur / total) * 100 + 0.5)
    local TUNING = GLOBAL.TUNING
    local uses_per_day = 16
    if TUNING ~= nil
        and type(TUNING.TOTAL_DAY_TIME) == "number"
        and type(TUNING.SALTLICK_DURATION) == "number"
        and TUNING.SALTLICK_DURATION > 0
        and type(TUNING.SALTLICK_BEEFALO_USES) == "number"
        and TUNING.SALTLICK_BEEFALO_USES > 0
    then
        uses_per_day = (TUNING.TOTAL_DAY_TIME / TUNING.SALTLICK_DURATION) * TUNING.SALTLICK_BEEFALO_USES
    end

    local days_left = cur / uses_per_day
    return string.format("剩余耐久：%d%%（约可供 1 头牛维持 %.1f 天）", pct, days_left)
end

local function GetInspectExtra(GLOBAL, inst, viewer, opts)
    if inst == nil or not inst:IsValid() then
        return nil, nil
    end

    local player = GLOBAL.GetPlayer ~= nil and GLOBAL.GetPlayer() or nil
    if player ~= nil and viewer ~= nil and viewer ~= player then
        return nil, nil
    end

    if IsBlockedByDarkOrVision(GLOBAL, inst, viewer) then
        return nil, nil
    end

    if (opts.mode == "detailed" or opts.mode == "domestication_only")
        and BeefaloUtils.IsTamingOrDomesticated(inst)
    then
        local suffix = BuildBeefaloSuffix(inst, opts.mode)
        local duration = (opts.mode == "detailed") and 4.2 or 3.2
        return suffix, duration
    end

    if opts.enable_saltlick_inspect and inst.prefab == "saltlick" then
        local suffix = BuildSaltlickSuffix(GLOBAL, inst)
        return suffix, 3.5
    end

    return nil, nil
end

function BeefaloInspect.Init(env, opts)
    opts = opts or {}
    local mode = opts.mode or "off"
    local enable_saltlick_inspect = opts.enable_saltlick_inspect == true
    if mode ~= "detailed" and mode ~= "domestication_only" and not enable_saltlick_inspect then
        return
    end

    local GLOBAL = env.GLOBAL
    local ACTIONS = GLOBAL.ACTIONS
    local getmetatable = GLOBAL.getmetatable
    local pcall = GLOBAL.pcall
    local type = GLOBAL.type

    -- 1. 原型级 Hook Inspectable:GetDescription：为常规检查台词换行追加驯养/盐舔信息
    env.AddComponentPostInit("inspectable", function(self)
        local mt = getmetatable(self)
        local proto = (mt ~= nil and type(mt.__index) == "table") and mt.__index or mt
        if type(proto) ~= "table" or proto._bd_inspect_hooked or type(proto.GetDescription) ~= "function" then
            return
        end
        proto._bd_inspect_hooked = true

        local old_get_desc = proto.GetDescription
        proto.GetDescription = function(iself, viewer, ...)
            local desc = old_get_desc(iself, viewer, ...)
            local inst = iself ~= nil and iself.inst or nil
            local suffix = GetInspectExtra(GLOBAL, inst, viewer, opts)
            if suffix ~= nil and suffix ~= "" then
                if type(desc) == "string" and desc ~= "" then
                    return desc .. "\n" .. suffix
                end
                return suffix
            end
            return desc
        end
    end)

    -- 2. 包装 ACTIONS.LOOKAT.fn：仅对带额外数值的检查适度延长显示时间，并兼容维斯/威尔伯
    if ACTIONS ~= nil and ACTIONS.LOOKAT ~= nil and not ACTIONS.LOOKAT._bd_inspect_duration_hooked
        and type(ACTIONS.LOOKAT.fn) == "function"
    then
        ACTIONS.LOOKAT._bd_inspect_duration_hooked = true
        local old_lookat_fn = ACTIONS.LOOKAT.fn

        ACTIONS.LOOKAT.fn = function(act)
            if act == nil or act.doer == nil then
                return old_lookat_fn(act)
            end

            local targ = act.target or act.invobject
            local suffix, duration = GetInspectExtra(GLOBAL, targ, act.doer, opts)
            local talker = act.doer.components and act.doer.components.talker or nil

            if suffix == nil or duration == nil or talker == nil or type(talker.Say) ~= "function" then
                return old_lookat_fn(act)
            end

            -- 在单次 pcall 作用域内包装本次 talker.Say，既保持与第三方 LOOKAT Hook 100% 链式兼容，
            -- 又能在维斯/威尔伯（special_speech）模式下保留原特殊台词后正常展示驯服度数值。
            local raw_say = GLOBAL.rawget(talker, "Say")
            local orig_say = talker.Say

            talker.Say = function(tself, script, time, noanim, ...)
                local final_time = (type(time) == "number" and time > duration) and time or duration
                if tself.special_speech and type(script) == "string" then
                    local base_speech = ""
                    if type(tself.specialspeechfn) == "function" then
                        base_speech = tself.specialspeechfn(tself.inst.prefab) or ""
                    elseif GLOBAL.rawget(GLOBAL, "GetSpecialCharacterString") ~= nil then
                        base_speech = GLOBAL.GetSpecialCharacterString(tself.inst.prefab) or ""
                    end
                    local combined = (type(base_speech) == "string" and base_speech ~= "")
                        and (base_speech .. "\n" .. suffix)
                        or suffix
                    local saved_special = tself.special_speech
                    tself.special_speech = false
                    local ok_s, res_s = pcall(orig_say, tself, combined, final_time, noanim, ...)
                    tself.special_speech = saved_special
                    if not ok_s then
                        GLOBAL.error(res_s, 0)
                    end
                    return res_s
                end
                return orig_say(tself, script, final_time, noanim, ...)
            end

            local ok, res = pcall(old_lookat_fn, act)
            GLOBAL.rawset(talker, "Say", raw_say)
            if not ok then
                GLOBAL.error(res, 0)
            end
            return res
        end
    end
end

return BeefaloInspect
