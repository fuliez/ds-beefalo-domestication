-- ============================================================================
-- 模块 5：骑乘迷你状态栏 HUD 控制器（BeefaloMountHud）
-- 挂载在独立左上角缩放根节点（ANCHOR_LEFT + ANCHOR_TOP），同步跟随 Controls:SetHUDSize，
-- 监听玩家 mounted / dismounted 与读档 DoTaskInTime(0) 恢复，非骑乘态 0.000ms 开销。
-- ============================================================================

local BeefaloMountHud = {}

function BeefaloMountHud.Init(env, mode)
    if mode ~= "full" and mode ~= "compact" then
        return
    end

    local GLOBAL = env.GLOBAL
    local Widget = GLOBAL.require("widgets/widget")
    local BeefaloMountHudWidget = GLOBAL.require("widgets/beefalo_mount_hud")

    local function SyncPlayerMountHud(player)
        if player == nil or not player:IsValid() then
            return
        end
        local hud = player.HUD
        local controls = hud ~= nil and hud.controls or nil
        local widget = controls ~= nil and controls._bd_mount_hud or nil
        if widget == nil then
            return
        end

        local rider = player.components and player.components.rider or nil
        if rider ~= nil and rider:IsRiding() then
            local mount = rider:GetMount()
            if mount ~= nil and mount:IsValid() then
                widget:BindMount(mount)
                return
            end
        end
        widget:UnbindMount()
    end

    -- 1. 在 Controls 构造时挂载左上角独立缩放锚点与坐骑状态栏，并同步 SetHUDSize
    env.AddClassPostConstruct("widgets/controls", function(controls)
        if controls == nil or controls._bd_mount_hud ~= nil then
            return
        end

        local anchor = controls:AddChild(Widget("BDMountHudAnchor"))
        anchor:SetScaleMode(GLOBAL.SCALEMODE_PROPORTIONAL)
        anchor:SetHAnchor(GLOBAL.ANCHOR_LEFT)
        anchor:SetVAnchor(GLOBAL.ANCHOR_TOP)
        anchor:SetMaxPropUpscale(1.25)
        anchor:SetClickable(false)

        local scale_root = anchor:AddChild(Widget("BDMountHudScaleRoot"))
        scale_root:SetClickable(false)

        local scale = (GLOBAL.TheFrontEnd ~= nil and type(GLOBAL.TheFrontEnd.GetHUDScale) == "function")
            and GLOBAL.TheFrontEnd:GetHUDScale()
            or 1
        scale_root:SetScale(scale, scale, scale)

        local widget = scale_root:AddChild(BeefaloMountHudWidget(mode))
        -- X=212（半宽 108 -> 占 X=104..320），避开左侧制作栏(0..82)与顶部居中 Boss 血条(408..878)
        widget:SetPosition(212, -16, 0)

        controls._bd_mount_hud_anchor = anchor
        controls._bd_mount_hud_scale = scale_root
        controls._bd_mount_hud = widget

        if type(controls.SetHUDSize) == "function" and not controls._bd_mount_hud_size_wrapped then
            controls._bd_mount_hud_size_wrapped = true
            local old_set_hud_size = controls.SetHUDSize
            controls.SetHUDSize = function(cself, ...)
                old_set_hud_size(cself, ...)
                if cself._bd_mount_hud_scale ~= nil
                    and GLOBAL.TheFrontEnd ~= nil
                    and type(GLOBAL.TheFrontEnd.GetHUDScale) == "function"
                then
                    local s = GLOBAL.TheFrontEnd:GetHUDScale()
                    cself._bd_mount_hud_scale:SetScale(s, s, s)
                end
            end
        end

        -- 读档瞬间若已处于骑乘态，补做一次同步
        if controls.owner ~= nil then
            SyncPlayerMountHud(controls.owner)
        end
    end)

    -- 2. 监听玩家上下牛事件与读档完成后的初始同步
    env.AddPlayerPostInit(function(player)
        if player == nil or player._bd_mount_hud_events_bound then
            return
        end
        player._bd_mount_hud_events_bound = true

        player:ListenForEvent("mounted", function(inst)
            SyncPlayerMountHud(inst)
        end)
        player:ListenForEvent("dismounted", function(inst)
            SyncPlayerMountHud(inst)
        end)
        player:ListenForEvent("death", function(inst)
            SyncPlayerMountHud(inst)
        end)

        -- 兼容 Rider:OnLoad 在 HUD 构造后异步完成的场景
        player:DoTaskInTime(0, SyncPlayerMountHud)
    end)
end

return BeefaloMountHud
