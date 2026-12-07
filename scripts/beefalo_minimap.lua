-- ============================================================================
-- 模块 4：驯养牛专属小地图图标（BeefaloMinimap）
-- 设计原则：
--   1. 使用引擎原生 MiniMapEntity（64x64 图集规格对齐原版比例），零 OnUpdate、零写存档。
--   2. 严格仅在「开始驯养或已驯化且未处于骑乘 limbo 态」时启用显示：
--      - 未开始驯养的野生牛群不显示，绝不污染大地图；
--      - 骑乘态（enterlimbo）自动隐藏防遮挡玩家头像，下牛（exitlimbo）瞬间重现；
--      - 若长期遗忘彻底退化野生或死亡，自动隐藏。
--   3. 通过事件驱动 + DoTaskInTime(0)（晚于 OnLoad 读档恢复）完成全部状态同步。
-- ============================================================================

local BeefaloUtils = require("beefalo_utils")

local BeefaloMinimap = {}

local function UpdateBeefaloMinimap(inst)
    if inst == nil or not inst:IsValid() or inst.MiniMapEntity == nil then
        return
    end
    local should_show = BeefaloUtils.IsTamingOrDomesticated(inst) and not inst:IsInLimbo()
    inst.MiniMapEntity:SetEnabled(should_show)
end

local function DisableBeefaloMinimap(inst)
    if inst ~= nil and inst:IsValid() and inst.MiniMapEntity ~= nil then
        inst.MiniMapEntity:SetEnabled(false)
    end
end

function BeefaloMinimap.Init(env)
    env.AddPrefabPostInit("beefalo", function(inst)
        if inst == nil or inst._bd_minimap_bound then
            return
        end
        inst._bd_minimap_bound = true

        local mm = inst.MiniMapEntity or inst.entity:AddMiniMapEntity()
        if mm == nil then
            return
        end

        mm:SetIcon(BeefaloUtils.MINIMAP_ICON)
        mm:SetPriority(7)
        mm:SetEnabled(false)

        inst:ListenForEvent("domesticationdelta", UpdateBeefaloMinimap)
        inst:ListenForEvent("obediencedelta", UpdateBeefaloMinimap)
        inst:ListenForEvent("domesticated", UpdateBeefaloMinimap)
        inst:ListenForEvent("goneferal", UpdateBeefaloMinimap)
        inst:ListenForEvent("saddlechanged", UpdateBeefaloMinimap)
        inst:ListenForEvent("riderchanged", UpdateBeefaloMinimap)
        inst:ListenForEvent("enterlimbo", DisableBeefaloMinimap)
        inst:ListenForEvent("exitlimbo", UpdateBeefaloMinimap)
        inst:ListenForEvent("death", DisableBeefaloMinimap)

        -- OnLoad 晚于 PrefabPostInit，延迟 0 秒同步读档后的驯养状态
        inst:DoTaskInTime(0, UpdateBeefaloMinimap)
    end)
end

return BeefaloMinimap
