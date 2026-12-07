-- ============================================================================
-- 模块 3：防过饱喂食保护（Anti-Overfeed）
-- 源码核查关键点（eater.lua + beefalo.lua）：
--   原版 Eater:Eat() 先执行 hunger:DoDelta(delta) 将饱食度钳制到 max，
--   再调用 beefalo.lua:OnEat() 判断 hunger:GetPercent() >= 1。
--   因此哪怕当前饱食度只有 340/375，只要喂一个 +75 的火龙果派就会在 OnEat 前
--   触及 100%，立刻触发过饱呕吐惩罚（-30% 顺从度、-1% 驯服度、吐腐烂物）！
--
-- 设计原则：
--   1. 在 ACTIONS.GIVE.fn 外层拦截玩家对皮弗娄牛的喂食动作，按原版 Eater:Eat 同款公式
--      精确预判「当前饱食度 + 该食物增益 >= 饱食上限」时阻止喂食（食物保留在手中/包内）。
--   2. 自动调用 PlayerController:ClearActionHold() 终止长按连喂循环，避免按住鼠标喂草时
--      最后一口突然喂撑；同时以 1.2s 节流提示玩家「按住 Ctrl 可强行喂食」（方便刻意养肥牛）。
--   3. 零每帧开销、零存档写入，不影响喂食其他生物或使用鞍具/牛刷/鞍角。
-- ============================================================================

local BeefaloUtils = require("beefalo_utils")

local BeefaloAntiOverfeed = {}

local EPSILON = 0.001
local SAY_COOLDOWN = 1.2

local function ComputeBeefaloHungerGain(beefalo, food)
    if beefalo == nil or food == nil then
        return nil
    end
    local eater = beefalo.components and beefalo.components.eater or nil
    local edible = food.components and food.components.edible or nil
    if eater == nil or edible == nil then
        return nil
    end
    if not eater:CanEat(food) then
        return nil
    end
    local base_hunger = type(edible.GetHunger) == "function" and edible:GetHunger(beefalo) or (edible.hungervalue or 0)
    local mult = type(eater.hungerabsorption) == "number" and eater.hungerabsorption or 1
    return base_hunger * mult
end

function BeefaloAntiOverfeed.Init(env)
    local GLOBAL = env.GLOBAL
    local ACTIONS = GLOBAL.ACTIONS
    if ACTIONS == nil or ACTIONS.GIVE == nil or type(ACTIONS.GIVE.fn) ~= "function" then
        return
    end
    if ACTIONS.GIVE._bd_anti_overfeed_hooked then
        return
    end
    ACTIONS.GIVE._bd_anti_overfeed_hooked = true

    local old_give_fn = ACTIONS.GIVE.fn
    local last_warn_time = -100

    ACTIONS.GIVE.fn = function(act)
        if act ~= nil and act.doer ~= nil and act.target ~= nil and act.invobject ~= nil then
            local player = GLOBAL.GetPlayer ~= nil and GLOBAL.GetPlayer() or nil
            local target = act.target
            local food = act.invobject

            if player ~= nil
                and act.doer == player
                and BeefaloUtils.IsBeefalo(target)
                and BeefaloUtils.IsAlive(target)
                and food:IsValid()
            then
                local trader = target.components and target.components.trader or nil
                local combat = target.components and target.components.combat or nil
                local hunger = target.components and target.components.hunger or nil

                if trader ~= nil
                    and trader.enabled
                    and (combat == nil or combat.target == nil)
                    and hunger ~= nil
                then
                    local gain = ComputeBeefaloHungerGain(target, food)
                    if type(gain) == "number" then
                        local TheInput = GLOBAL.TheInput
                        local force_ctrl = TheInput ~= nil
                            and GLOBAL.CONTROL_FORCE_ATTACK ~= nil
                            and TheInput:IsControlPressed(GLOBAL.CONTROL_FORCE_ATTACK)

                        if not force_ctrl then
                            local cur = hunger.current or 0
                            local max = hunger.max or 375
                            local already_full = (cur >= max - EPSILON)
                            local would_overfeed = already_full or (gain > 0 and (cur + gain) >= (max - EPSILON))

                            if would_overfeed then
                                -- 终止长按连喂动作循环，防止继续刷屏尝试喂食
                                local pc = player.components and player.components.playercontroller or nil
                                if pc ~= nil and type(pc.ClearActionHold) == "function" then
                                    pc:ClearActionHold()
                                end

                                local now = GLOBAL.GetTime ~= nil and GLOBAL.GetTime() or 0
                                local talker = player.components and player.components.talker or nil
                                if talker ~= nil and type(talker.Say) == "function" and (now - last_warn_time >= SAY_COOLDOWN) then
                                    last_warn_time = now
                                    local msg
                                    if already_full then
                                        msg = "它已经吃饱了（按住 Ctrl 可强行喂食）"
                                    else
                                        msg = string.format(
                                            "它已吃饱 %d/%d，再喂这个会撑吐（按住 Ctrl 可强行喂食）",
                                            math.floor(cur + 0.5),
                                            math.floor(max + 0.5)
                                        )
                                    end
                                    talker:Say(msg, 2.5)
                                end
                                return true
                            end
                        end
                    end
                end
            end
        end

        return old_give_fn(act)
    end
end

return BeefaloAntiOverfeed
