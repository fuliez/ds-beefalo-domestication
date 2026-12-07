-- ============================================================================
-- 模块 2：驯养牛防误伤保护（全武器/手杖/工具禁左键误伤 + 防 F 键误锁，保留 Ctrl 强攻）
-- 设计原则：
--   1. 原型级 Hook Combat:IsAlly，将「开始驯养或已驯化的存活皮弗娄牛」视为玩家友方：
--      - Weapon:CollectEquippedActions 全 DLC 均校验 not doer.components.combat:IsAlly(target)，
--        装备步行手杖/火把/提灯/斧镐/武器/剃毛后的牛刷/空鞍时的鞍角时，左键悬停自动回落为「检查」；
--      - PlayerController:GetAttackTarget 同步过滤友方，按 F 键自动攻击不再误锁自家牛；
--      - PlayerActionPicker:GetClickActions 在按住 Ctrl（CONTROL_FORCE_ATTACK）时先走 CanTarget
--        （不校验 IsAlly），故 Ctrl + 左键强制攻击 100% 原版保留。
--      - 不改动原版 "companion" 标签，避免干扰 OnSaddleChanged 与蜘蛛/虎鲨等怪物索敌逻辑。
--   2. 原型级 Hook Weapon:CollectUseActions，同步阻断「鼠标抓起手杖/武器直接点牛」误打
--      （按住 Ctrl 仍允许强攻），不影响牛刷/鞍角/喂食/上鞍等正常交互。
-- ============================================================================

local BeefaloUtils = require("beefalo_utils")

local BeefaloProtect = {}

function BeefaloProtect.Init(env)
    local GLOBAL = env.GLOBAL
    local getmetatable = GLOBAL.getmetatable
    local type = GLOBAL.type

    -- 1. 原型级 Hook Combat:IsAlly
    env.AddComponentPostInit("combat", function(self)
        local mt = getmetatable(self)
        local proto = (mt ~= nil and type(mt.__index) == "table") and mt.__index or mt
        if type(proto) ~= "table" or proto._bd_protect_ally_hooked or type(proto.IsAlly) ~= "function" then
            return
        end
        proto._bd_protect_ally_hooked = true

        local old_is_ally = proto.IsAlly
        proto.IsAlly = function(cself, guy, ...)
            if old_is_ally(cself, guy, ...) then
                return true
            end
            if cself ~= nil
                and cself.inst ~= nil
                and cself.inst:HasTag("player")
                and BeefaloUtils.IsTamingOrDomesticated(guy)
            then
                return true
            end
            return false
        end
    end)

    -- 2. 原型级 Hook Weapon:CollectUseActions（防鼠标拿起武器/手杖直接点驯养牛误攻击）
    env.AddComponentPostInit("weapon", function(self)
        local mt = getmetatable(self)
        local proto = (mt ~= nil and type(mt.__index) == "table") and mt.__index or mt
        if type(proto) ~= "table" or proto._bd_protect_use_hooked or type(proto.CollectUseActions) ~= "function" then
            return
        end
        proto._bd_protect_use_hooked = true

        local old_collect_use = proto.CollectUseActions
        proto.CollectUseActions = function(wself, doer, target, actions, right, ...)
            local prev_len = type(actions) == "table" and #actions or 0
            old_collect_use(wself, doer, target, actions, right, ...)

            if type(actions) ~= "table" or #actions <= prev_len then
                return
            end

            if doer == nil or not doer:HasTag("player") or not BeefaloUtils.IsTamingOrDomesticated(target) then
                return
            end

            local TheInput = GLOBAL.TheInput
            local force_ctrl = TheInput ~= nil
                and GLOBAL.CONTROL_FORCE_ATTACK ~= nil
                and TheInput:IsControlPressed(GLOBAL.CONTROL_FORCE_ATTACK)
            if force_ctrl then
                return
            end

            local ATTACK = GLOBAL.ACTIONS and GLOBAL.ACTIONS.ATTACK or nil
            if ATTACK ~= nil then
                for i = #actions, prev_len + 1, -1 do
                    if actions[i] == ATTACK then
                        table.remove(actions, i)
                    end
                end
            end
        end
    end)
end

return BeefaloProtect
