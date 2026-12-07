name = "皮弗娄牛驯养优化"
description = "专为《饥荒：单机版》打造的皮弗娄牛驯养与骑乘体验优化包（全部功能可在配置页独立开关）：\n\n• 检查驯养牛追加驯服度与详细状态（顺从/饱食/倾向/刷毛/盐舔）\n• 驯养牛防误伤保护（手杖/武器/工具禁左键误打并防 F 键误锁，保留 Ctrl 强攻）\n• 防过饱呕吐保护（吃饱拦截误喂防扣顺从驯服，按住 Ctrl 可强行喂食）\n• 驯养牛专属小地图图标（野牛不显示，下牛停放轻松定位）\n• 骑乘迷你状态栏 HUD（实时展示坐骑血量/饱食/驯服/顺从）\n• 舔盐块检查显示剩余天数 + 修复原版寻盐与巨人国牛回血缺失 Bug\n• 骑牛享受道路与桥梁加速（原自「生存体验优化」迁移整合）\n\n全 DLC 兼容（本体/巨人国/海难/哈姆雷特），停用零坏档。"
author = "fuliez"
version = "1.0.0"
forumthread = ""

-- 饥荒单机版（含 WeGame / Steam 全 DLC）固定为 API Version 6
api_version = 6

dont_starve_compatible = true
reign_of_giants_compatible = true
shipwrecked_compatible = true
hamlet_compatible = true

icon_atlas = "modicon.xml"
icon = "modicon.tex"

configuration_options =
{
    {
        name = "inspect_info_mode",
        label = "检查驯养信息",
        options =
        {
            { description = "详细(推荐)", data = "detailed" },
            { description = "仅驯服度", data = "domestication_only" },
            { description = "关闭", data = "off" },
        },
        default = "detailed",
    },
    {
        name = "protect_taming_attack",
        label = "驯养牛防误伤",
        options =
        {
            { description = "开启(推荐)", data = true },
            { description = "关闭", data = false },
        },
        default = true,
    },
    {
        name = "prevent_overfeed",
        label = "防过饱呕吐",
        options =
        {
            { description = "开启(推荐)", data = true },
            { description = "关闭", data = false },
        },
        default = true,
    },
    {
        name = "beefalo_minimap_icon",
        label = "驯养牛地图标",
        options =
        {
            { description = "开启(推荐)", data = true },
            { description = "关闭", data = false },
        },
        default = true,
    },
    {
        name = "mount_hud_mode",
        label = "骑乘状态栏",
        options =
        {
            { description = "完整(推荐)", data = "full" },
            { description = "精简血饱", data = "compact" },
            { description = "关闭", data = "off" },
        },
        default = "full",
    },
    {
        name = "saltlick_and_fixes",
        label = "盐舔与修复",
        options =
        {
            { description = "开启(推荐)", data = true },
            { description = "关闭", data = false },
        },
        default = true,
    },
    {
        name = "beefalo_road_speed",
        label = "骑牛道路加速",
        options =
        {
            { description = "原版+30%", data = 1.3 },
            { description = "适度+20%", data = 1.2 },
            { description = "轻度+15%", data = 1.15 },
            { description = "关闭", data = 0 },
        },
        default = 1.3,
    },
}
