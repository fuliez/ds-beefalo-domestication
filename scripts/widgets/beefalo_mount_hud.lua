-- ============================================================================
-- 骑乘迷你状态栏 HUD 控件（BeefaloMountHudWidget）
-- 布局定位：
--   挂载于独立左上角缩放锚点（ANCHOR_LEFT + ANCHOR_TOP），位于屏幕左上 X=104..320、
--   Y=-16..-124，与左侧制作栏（0..82）、顶部居中 Boss 血条（408..878）、右上状态栏
--   （1040..1280）、右侧背包及底部物品栏 100% 物理错开零重叠。
-- 性能保证：
--   纯事件驱动刷新（仅在骑乘期间监听坐骑 healthdelta/hungerdelta/domesticationdelta/
--   obediencedelta/mood 事件），零 OnUpdate、零定时轮询、全控件 SetClickable(false)。
-- ============================================================================

local Widget = require "widgets/widget"
local Image = require "widgets/image"
local Text = require "widgets/text"
local BeefaloUtils = require "beefalo_utils"

local PANEL_W = 216
local BAR_W = 148
local BAR_H = 12
local BAR_X = 24
local BAR_LEFT = BAR_X - BAR_W * 0.5
local LABEL_X = -82

local COLORS = {
    panel_bg      = { 24 / 255, 17 / 255, 13 / 255, 0.84 },
    outer_ink     = { 16 / 255, 11 / 255,  8 / 255, 0.95 },
    brass_rim     = { 196 / 255, 154 / 255, 84 / 255, 0.90 },
    inner_line    = { 68 / 255, 50 / 255, 34 / 255, 0.72 },
    track_bg      = { 34 / 255, 22 / 255, 18 / 255, 0.95 },

    title_text    = { 250 / 255, 232 / 255, 188 / 255, 1 },
    tag_dom       = { 252 / 255, 214 / 255,  96 / 255, 1 },
    tag_mood      = { 246 / 255,  98 / 255,  88 / 255, 1 },
    tag_latch     = { 134 / 255, 238 / 255, 168 / 255, 1 },
    tag_tendency  = { 214 / 255, 198 / 255, 164 / 255, 1 },
    row_label     = { 232 / 255, 214 / 255, 184 / 255, 1 },
    val_text      = { 252 / 255, 246 / 255, 234 / 255, 1 },

    hp_ok         = { 206 / 255,  54 / 255,  48 / 255, 1 },
    hp_mid        = { 224 / 255, 134 / 255,  42 / 255, 1 },
    hp_low        = { 246 / 255,  64 / 255,  54 / 255, 1 },

    hunger_ok     = { 222 / 255, 164 / 255,  52 / 255, 1 },
    hunger_full   = { 244 / 255, 194 / 255,  72 / 255, 1 },
    hunger_empty  = { 166 / 255,  88 / 255,  46 / 255, 1 },

    dom_progress  = {  68 / 255, 184 / 255, 126 / 255, 1 },
    dom_done      = { 232 / 255, 186 / 255,  66 / 255, 1 },

    obe_ok        = {  76 / 255, 158 / 255, 218 / 255, 1 },
    obe_warn      = { 228 / 255, 146 / 255,  48 / 255, 1 },
    obe_danger    = { 216 / 255,  64 / 255,  54 / 255, 1 },
}

local function MakeRect(parent, w, h, col)
    local img = parent:AddChild(Image("images/global.xml", "square.tex"))
    img:SetSize(w, h)
    img:SetTint(col[1], col[2], col[3], col[4] or 1)
    img:SetClickable(false)
    return img
end

local function MakeText(parent, font_sz, col)
    local txt = parent:AddChild(Text(UIFONT, font_sz))
    txt:SetHAlign(ANCHOR_MIDDLE)
    txt:SetVAlign(ANCHOR_MIDDLE)
    txt:SetColour(col[1], col[2], col[3], col[4] or 1)
    txt:SetClickable(false)
    return txt
end

local function CreateBarRow(parent, y, label_str, fill_col)
    local row = {}

    row.label = MakeText(parent, 15, COLORS.row_label)
    row.label:SetString(label_str)
    row.label:SetPosition(LABEL_X, y, 0)

    row.frame = MakeRect(parent, BAR_W + 2, BAR_H + 2, COLORS.outer_ink)
    row.frame:SetPosition(BAR_X, y, 0)

    row.track = MakeRect(parent, BAR_W, BAR_H, COLORS.track_bg)
    row.track:SetPosition(BAR_X, y, 0)

    row.fill = MakeRect(parent, BAR_W, BAR_H, fill_col)
    row.fill:SetPosition(BAR_X, y, 0)

    row.gloss = MakeRect(parent, BAR_W, 3, { 1, 1, 1, 0.22 })
    row.gloss:SetPosition(BAR_X, y + (BAR_H - 3) * 0.5, 0)

    row.val_shadow = MakeText(parent, 13, { 10 / 255, 8 / 255, 6 / 255, 0.92 })
    row.val_shadow:SetPosition(BAR_X + 1, y - 1, 0)

    row.val_text = MakeText(parent, 13, COLORS.val_text)
    row.val_text:SetPosition(BAR_X, y, 0)

    row.y = y
    row._last_text = nil
    return row
end

local function UpdateBarRow(row, pct, text_str, fill_col)
    if row == nil then
        return
    end
    pct = BeefaloUtils.Clamp01(pct)
    local w = BAR_W * pct
    if w <= 0.5 then
        row.fill:Hide()
        row.gloss:Hide()
    else
        row.fill:Show()
        row.fill:SetSize(w, BAR_H)
        row.fill:SetPosition(BAR_LEFT + w * 0.5, row.y, 0)
        if fill_col ~= nil then
            row.fill:SetTint(fill_col[1], fill_col[2], fill_col[3], fill_col[4] or 1)
        end

        row.gloss:Show()
        row.gloss:SetSize(w, 3)
        row.gloss:SetPosition(BAR_LEFT + w * 0.5, row.y + (BAR_H - 3) * 0.5, 0)
    end

    if row._last_text ~= text_str then
        row._last_text = text_str
        row.val_text:SetString(text_str)
        row.val_shadow:SetString(text_str)
    end
end

local BeefaloMountHudWidget = Class(Widget, function(self, mode)
    Widget._ctor(self, "BeefaloMountHudWidget")

    self.mode = (mode == "compact") and "compact" or "full"
    self.is_full = (self.mode == "full")
    self.panel_h = self.is_full and 108 or 70

    -- 面板整体以顶部中心为原点向下排布（Y = 0 .. -panel_h）
    local cy = -self.panel_h * 0.5

    self.shadow = MakeRect(self, PANEL_W + 8, self.panel_h + 8, { 0, 0, 0, 0.36 })
    self.shadow:SetPosition(0, cy - 2, 0)

    self.outer_ink = MakeRect(self, PANEL_W + 4, self.panel_h + 4, COLORS.outer_ink)
    self.outer_ink:SetPosition(0, cy, 0)

    self.rim = MakeRect(self, PANEL_W + 2, self.panel_h + 2, COLORS.brass_rim)
    self.rim:SetPosition(0, cy, 0)

    self.bg = MakeRect(self, PANEL_W, self.panel_h, COLORS.panel_bg)
    self.bg:SetPosition(0, cy, 0)

    -- 顶部标题区
    local header_y = -15
    self.icon = self:AddChild(Image(BeefaloUtils.MINIMAP_ATLAS, BeefaloUtils.MINIMAP_ICON))
    self.icon:SetSize(24, 24)
    self.icon:SetPosition(-PANEL_W * 0.5 + 18, header_y, 0)
    self.icon:SetClickable(false)

    self.title_text = MakeText(self, 17, COLORS.title_text)
    self.title_text:SetString("皮弗娄牛")
    self.title_text:SetPosition(-PANEL_W * 0.5 + 64, header_y, 0)

    self.badge_text = MakeText(self, 15, COLORS.tag_tendency)
    self.badge_text:SetPosition(PANEL_W * 0.5 - 46, header_y, 0)

    self.divider = MakeRect(self, PANEL_W - 14, 1.5, COLORS.inner_line)
    self.divider:SetPosition(0, -28, 0)

    -- 状态条行（从上到下依次为：血量、饱食、[驯服、顺从]）
    self.row_hp = CreateBarRow(self, -41, "血量", COLORS.hp_ok)
    self.row_hunger = CreateBarRow(self, -59, "饱食", COLORS.hunger_ok)

    if self.is_full then
        self.row_dom = CreateBarRow(self, -77, "驯服", COLORS.dom_progress)
        self.row_obe = CreateBarRow(self, -95, "顺从", COLORS.obe_ok)
    end

    self._bound_mount = nil
    self._cached_badge = nil
    self._on_mount_dirty = function()
        self:Refresh()
    end

    self:SetClickable(false)
    self:Hide()
end)

function BeefaloMountHudWidget:UnbindMount()
    local old = self._bound_mount
    if old ~= nil then
        self._bound_mount = nil
        if old:IsValid() then
            old:RemoveEventCallback("healthdelta", self._on_mount_dirty)
            old:RemoveEventCallback("hungerdelta", self._on_mount_dirty)
            old:RemoveEventCallback("domesticationdelta", self._on_mount_dirty)
            old:RemoveEventCallback("obediencedelta", self._on_mount_dirty)
            old:RemoveEventCallback("domesticated", self._on_mount_dirty)
            old:RemoveEventCallback("goneferal", self._on_mount_dirty)
            old:RemoveEventCallback("entermood", self._on_mount_dirty)
            old:RemoveEventCallback("leavemood", self._on_mount_dirty)
            old:RemoveEventCallback("death", self._on_mount_dirty)
        end
    end
    self:Hide()
end

function BeefaloMountHudWidget:BindMount(mount)
    if mount == self._bound_mount then
        if mount ~= nil and mount:IsValid() then
            self:Refresh()
            self:Show()
        end
        return
    end

    self:UnbindMount()

    if mount == nil or not BeefaloUtils.IsBeefalo(mount) then
        return
    end

    self._bound_mount = mount
    mount:ListenForEvent("healthdelta", self._on_mount_dirty)
    mount:ListenForEvent("hungerdelta", self._on_mount_dirty)
    mount:ListenForEvent("domesticationdelta", self._on_mount_dirty)
    mount:ListenForEvent("obediencedelta", self._on_mount_dirty)
    mount:ListenForEvent("domesticated", self._on_mount_dirty)
    mount:ListenForEvent("goneferal", self._on_mount_dirty)
    mount:ListenForEvent("entermood", self._on_mount_dirty)
    mount:ListenForEvent("leavemood", self._on_mount_dirty)
    mount:ListenForEvent("death", self._on_mount_dirty)

    self:Refresh()
    self:Show()
end

function BeefaloMountHudWidget:Refresh()
    local mount = self._bound_mount
    if mount == nil or not mount:IsValid() then
        self:UnbindMount()
        return
    end

    local snap = BeefaloUtils.GetStatusSnapshot(mount)
    if snap == nil then
        return
    end

    -- 标题右侧徽标：优先警示发情，其次已驯化/待喂食，否则显示当前倾向
    local badge_str
    local badge_col
    if snap.is_in_mood then
        badge_str = snap.tendency_label .. " · 发情"
        badge_col = COLORS.tag_mood
    elseif snap.is_domesticated then
        badge_str = "已驯化·" .. snap.tendency_label
        badge_col = COLORS.tag_dom
    elseif snap.domestication_latch then
        badge_str = "待喂食驯化"
        badge_col = COLORS.tag_latch
    else
        badge_str = "倾向：" .. snap.tendency_label
        badge_col = COLORS.tag_tendency
    end

    if self._cached_badge ~= badge_str then
        self._cached_badge = badge_str
        self.badge_text:SetString(badge_str)
        local bw = select(1, self.badge_text:GetRegionSize()) or 68
        self.badge_text:SetPosition(PANEL_W * 0.5 - 8 - bw * 0.5, -15, 0)
    end
    self.badge_text:SetColour(badge_col[1], badge_col[2], badge_col[3], badge_col[4])

    -- 1. 血量条
    local hp_col = COLORS.hp_ok
    if snap.hp_pct < 0.2 then
        hp_col = COLORS.hp_low
    elseif snap.hp_pct < 0.45 then
        hp_col = COLORS.hp_mid
    end
    local hp_text = BeefaloUtils.FormatInt(snap.hp_cur) .. " / " .. BeefaloUtils.FormatInt(snap.hp_max)
    UpdateBarRow(self.row_hp, snap.hp_pct, hp_text, hp_col)

    -- 2. 饱食条
    local hun_col = COLORS.hunger_ok
    local hun_suffix = ""
    if snap.hunger_pct >= 0.98 then
        hun_col = COLORS.hunger_full
        hun_suffix = " (满)"
    elseif snap.hunger_pct <= 0.01 then
        hun_col = COLORS.hunger_empty
    end
    local hun_text = BeefaloUtils.FormatInt(snap.hunger_cur)
        .. " / " .. BeefaloUtils.FormatInt(snap.hunger_max)
        .. hun_suffix
    UpdateBarRow(self.row_hunger, snap.hunger_pct, hun_text, hun_col)

    -- 3. 驯服度 & 顺从度（完整模式）
    if self.is_full then
        local dom_col = snap.is_domesticated and COLORS.dom_done or COLORS.dom_progress
        local dom_text
        if snap.is_domesticated then
            dom_text = "100% (已驯化)"
        elseif snap.domestication_latch then
            dom_text = "100% (喂一口)"
        else
            dom_text = BeefaloUtils.FormatDomesticationPercent(snap.domestication, false)
        end
        UpdateBarRow(self.row_dom, snap.is_domesticated and 1 or snap.domestication, dom_text, dom_col)

        local obe_col = COLORS.obe_ok
        if snap.obedience < 0.4 then
            obe_col = COLORS.obe_danger
        elseif snap.obedience < 0.5 then
            obe_col = COLORS.obe_warn
        end
        local obe_text = BeefaloUtils.FormatSimplePercent(snap.obedience)
        UpdateBarRow(self.row_obe, snap.obedience, obe_text, obe_col)
    end
end

function BeefaloMountHudWidget:Kill()
    self:UnbindMount()
    BeefaloMountHudWidget._base.Kill(self)
end

return BeefaloMountHudWidget
