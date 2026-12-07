-- ============================================================================
-- 皮弗娄牛驯养优化 (Beefalo Domestication & QoL Tweaks)
-- 适用于《饥荒：单机版》（本体 / 巨人国 / 海难 / 哈姆雷特，API Version 6）
-- ============================================================================

Assets =
{
    Asset("ATLAS", "images/minimap/beefalo_tamed_map.xml"),
    Asset("IMAGE", "images/minimap/beefalo_tamed_map.tex"),
}

-- 注册驯养牛专属小地图图标图集（同步供骑乘状态栏 HUD 复用）
AddMinimapAtlas("images/minimap/beefalo_tamed_map.xml")

-- 读取配置项
local INSPECT_INFO_MODE = GetModConfigData("inspect_info_mode")
if INSPECT_INFO_MODE == nil then
    INSPECT_INFO_MODE = "detailed"
end

local PROTECT_TAMING_ATTACK = GetModConfigData("protect_taming_attack")
if PROTECT_TAMING_ATTACK == nil then
    PROTECT_TAMING_ATTACK = true
end

local PREVENT_OVERFEED = GetModConfigData("prevent_overfeed")
if PREVENT_OVERFEED == nil then
    PREVENT_OVERFEED = true
end

local BEEFALO_MINIMAP_ICON = GetModConfigData("beefalo_minimap_icon")
if BEEFALO_MINIMAP_ICON == nil then
    BEEFALO_MINIMAP_ICON = true
end

local MOUNT_HUD_MODE = GetModConfigData("mount_hud_mode")
if MOUNT_HUD_MODE == nil then
    MOUNT_HUD_MODE = "full"
end

local SALTLICK_AND_FIXES = GetModConfigData("saltlick_and_fixes")
if SALTLICK_AND_FIXES == nil then
    SALTLICK_AND_FIXES = true
end

local BEEFALO_ROAD_SPEED = GetModConfigData("beefalo_road_speed")
if type(BEEFALO_ROAD_SPEED) ~= "number" then
    BEEFALO_ROAD_SPEED = 1.3
end

-- 向各子模块暴露统一上下文
local ENV = {
    GLOBAL = GLOBAL,
    AddPrefabPostInit = AddPrefabPostInit,
    AddComponentPostInit = AddComponentPostInit,
    AddClassPostConstruct = AddClassPostConstruct,
    AddPlayerPostInit = AddPlayerPostInit,
    AddGamePostInit = AddGamePostInit,
    AddSimPostInit = AddSimPostInit,
}

-- 模块 1：检查开始驯养的牛显示驯服度与详细状态（同时协调检查气泡停留时长）
if INSPECT_INFO_MODE == "detailed" or INSPECT_INFO_MODE == "domestication_only" or SALTLICK_AND_FIXES then
    local BeefaloInspect = GLOBAL.require("beefalo_inspect")
    BeefaloInspect.Init(ENV, {
        mode = INSPECT_INFO_MODE,
        enable_saltlick_inspect = SALTLICK_AND_FIXES,
    })
end

-- 模块 2：驯养牛防误伤保护（装备手杖/武器/工具禁左键攻击，并防 F 键误锁，保留 Ctrl 强攻）
if PROTECT_TAMING_ATTACK then
    local BeefaloProtect = GLOBAL.require("beefalo_protect")
    BeefaloProtect.Init(ENV)
end

-- 模块 3：防过饱喂食保护（拦截会导致 100% 呕吐扣顺从/驯服度的喂食，按住 Ctrl 仍可强行喂食）
if PREVENT_OVERFEED then
    local BeefaloAntiOverfeed = GLOBAL.require("beefalo_anti_overfeed")
    BeefaloAntiOverfeed.Init(ENV)
end

-- 模块 4：驯养牛专属小地图图标（未驯养野牛不显示，骑乘态自动隐藏防遮挡玩家头像）
if BEEFALO_MINIMAP_ICON then
    local BeefaloMinimap = GLOBAL.require("beefalo_minimap")
    BeefaloMinimap.Init(ENV)
end

-- 模块 5：骑乘迷你状态栏 HUD（纯事件驱动零 OnUpdate，左上角零重叠）
if MOUNT_HUD_MODE == "full" or MOUNT_HUD_MODE == "compact" then
    local BeefaloMountHud = GLOBAL.require("beefalo_mount_hud")
    BeefaloMountHud.Init(ENV, MOUNT_HUD_MODE)
end

-- 模块 6：原版寻盐 Bug 修复 + 本体/巨人国牛自动回血修复（舔盐块检查提示已随模块 1 协同注入）
if SALTLICK_AND_FIXES then
    local BeefaloSaltlickFixes = GLOBAL.require("beefalo_saltlick_fixes")
    BeefaloSaltlickFixes.Init(ENV)
end

-- 模块 7：骑牛享受道路与桥梁加速（原自「生存体验优化」迁移整合）
if BEEFALO_ROAD_SPEED and BEEFALO_ROAD_SPEED > 1.0 then
    local BeefaloRoadSpeed = GLOBAL.require("beefalo_road_speed")
    BeefaloRoadSpeed.Init(ENV, BEEFALO_ROAD_SPEED)
end
