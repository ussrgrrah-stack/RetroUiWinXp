--========================================================================
-- RetroUI 1.1.0 - a retro (Win95/98 era) GUI library built entirely from Drawing objects.
-- Apart from the toggle Sound objects in SoundService, nothing here touches the Roblox Instance tree.
--
-- Usage:
--   local RetroUI = loadstring(game:HttpGet("<raw url>/RetroUI.lua"))()
--   local Win = RetroUI:CreateWindow({ Title = "Demo", Size = Vector2.new(520, 400), Theme = "Classic98", Font = 1 })
--   local Box = Win:AddTab("Main"):AddLeftGroupbox("Stuff")
--   Box:AddToggle("Foo", { Text = "Foo", Callback = function(v) print(v) end })
--   Box:AddInput("Name", { Text = "Name", Placeholder = "type here", Finished = true, Callback = print })
--   Box:AddDropdown("Flags", { Text = "Flags", Values = { "A", "B", "C" }, Multi = true, Default = { "A" } })
--   Box:AddLabel("Bind"):AddKeyPicker("Bind", { Default = "F", Mode = "Hold", Callback = function(state) end })
--
-- Needs an executor with Drawing, loadstring, HttpGet.
--========================================================================

if not (Drawing and Drawing.new) then
    error("RetroUI needs the Drawing API")
end

local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local CAS = game:GetService("ContextActionService")

-- ==================== THEMES ====================
local THEMES = {
    Pastel = {
        FACE = Color3.fromRGB(228, 221, 210),
        HI = Color3.fromRGB(255, 255, 255),
        SHADOW = Color3.fromRGB(170, 163, 150),
        DKSHADOW = Color3.fromRGB(112, 106, 96),
        OUTLINE = Color3.fromRGB(0, 0, 0),
        TITLE_A = Color3.fromRGB(168, 208, 240),
        TITLE_B = Color3.fromRGB(168, 208, 240),
        TITLE_OUTLINE = true,
        TITLE_TXT = Color3.fromRGB(0, 0, 0),
        TEXT = Color3.fromRGB(0, 0, 0),
        TEXT_OFF = Color3.fromRGB(120, 114, 104),
        FIELD = Color3.fromRGB(255, 255, 255),
        ACCENT = Color3.fromRGB(40, 104, 200),
        ACCENT_TXT = Color3.fromRGB(255, 255, 255),
    },
    Classic98 = {
        FACE = Color3.fromRGB(192, 192, 192),
        HI = Color3.fromRGB(255, 255, 255),
        SHADOW = Color3.fromRGB(128, 128, 128),
        DKSHADOW = Color3.fromRGB(64, 64, 64),
        OUTLINE = Color3.fromRGB(32, 32, 32),
        TITLE_A = Color3.fromRGB(0, 0, 128),
        TITLE_B = Color3.fromRGB(16, 132, 208),
        TITLE_OUTLINE = false,
        TITLE_TXT = Color3.fromRGB(255, 255, 255),
        TEXT = Color3.fromRGB(0, 0, 0),
        TEXT_OFF = Color3.fromRGB(128, 128, 128),
        FIELD = Color3.fromRGB(255, 255, 255),
        ACCENT = Color3.fromRGB(0, 0, 128),
        ACCENT_TXT = Color3.fromRGB(255, 255, 255),
    },
}

local FACE, HI, SHADOW, DKSHADOW, OUTLINE
local TITLE_A, TITLE_B, TITLE_OUTLINE, TITLE_TXT
local TEXT_COL, TEXT_OFF, FIELD, ACCENT, ACCENT_TXT

local function ApplyTheme(name)
    local t = THEMES[name] or THEMES.Pastel
    FACE, HI, SHADOW, DKSHADOW, OUTLINE = t.FACE, t.HI, t.SHADOW, t.DKSHADOW, t.OUTLINE
    TITLE_A, TITLE_B, TITLE_OUTLINE, TITLE_TXT = t.TITLE_A, t.TITLE_B, t.TITLE_OUTLINE, t.TITLE_TXT
    TEXT_COL, TEXT_OFF, FIELD, ACCENT, ACCENT_TXT = t.TEXT, t.TEXT_OFF, t.FIELD, t.ACCENT, t.ACCENT_TXT
end
ApplyTheme("Pastel")
local FONT = 2

-- dialog icon colors (theme independent)
local ICON_BAD = Color3.fromRGB(205, 40, 40)
local ICON_GOOD = Color3.fromRGB(40, 160, 60)
local ICON_WARN = Color3.fromRGB(245, 205, 40)
local ICON_INFO = Color3.fromRGB(40, 104, 200)
local WHITE = Color3.fromRGB(255, 255, 255)
local BLACK = Color3.fromRGB(0, 0, 0)

local NOTIFY_KINDS = {
    info = { title = "Information", color = ICON_INFO, glyph = "i", glyphColor = WHITE },
    done = { title = "Done", color = ICON_GOOD, glyph = "v", glyphColor = WHITE },
    error = { title = "Error!", color = ICON_BAD, glyph = "x", glyphColor = WHITE },
    warning = { title = "Warning", color = ICON_WARN, glyph = "!", glyphColor = BLACK, triangle = true },
}

-- ==================== HELPERS ====================
local function NewDraw(kind, props)
    local ok, obj = pcall(Drawing.new, kind)
    if not ok or not obj then return nil end
    pcall(function() obj.Visible = true end)
    if props then
        for key, val in pairs(props) do
            pcall(function() obj[key] = val end)
        end
    end
    return obj
end

local function PointIn(px, py, x, y, w, h)
    return px >= x and px <= x + w and py >= y and py <= y + h
end

local function RemoveObj(win, obj)
    for i = #win.Elements, 1, -1 do
        if win.Elements[i].obj == obj then table.remove(win.Elements, i) end
    end
end

local function RemoveClickable(win, c)
    for i = #win._clickables, 1, -1 do
        if win._clickables[i] == c then table.remove(win._clickables, i) end
    end
end

local function WrapText(text, maxChars)
    local lines, line = {}, ""
    for word in tostring(text):gmatch("%S+") do
        if line == "" then
            line = word
        elseif #line + 1 + #word <= maxChars then
            line = line .. " " .. word
        else
            table.insert(lines, line)
            line = word
        end
    end
    if line ~= "" then table.insert(lines, line) end
    if #lines == 0 then lines[1] = "" end
    return lines
end

-- Simple ease-out tween driver: calls updateFn(progress01) every frame for `duration` seconds.
local function TweenValue(duration, updateFn, onDone)
    duration = math.max(0.02, duration or 0.15)
    local t0 = os.clock()
    task.spawn(function()
        while true do
            local a = math.clamp((os.clock() - t0) / duration, 0, 1)
            local ease = 1 - (1 - a) * (1 - a) -- quad ease-out
            updateFn(ease)
            if a >= 1 then break end
            task.wait()
        end
        if onDone then pcall(onDone) end
    end)
end

-- Largest n such that s:sub(1, n) fits in maxW pixels (monotonic, so binary search).
local function FitCount(win, s, maxW)
    if win:_Measure(s) <= maxW then return #s end
    local lo, hi = 0, #s
    while lo < hi do
        local mid = math.ceil((lo + hi) / 2)
        if win:_Measure(s:sub(1, mid)) <= maxW then lo = mid else hi = mid - 1 end
    end
    return lo
end

-- Text input captures keyboard input by sinking it at high ContextAction priority while a box has focus.
-- UIS.InputBegan still fires for sunk input, which is what the input box reads.
local SINK_NAME = "RetroUI_InputSink"
local function BindSink()
    pcall(function()
        CAS:BindActionAtPriority(SINK_NAME, function()
            return Enum.ContextActionResult.Sink
        end, false, 3000, Enum.UserInputType.Keyboard)
    end)
end
local function UnbindSink()
    pcall(function() CAS:UnbindAction(SINK_NAME) end)
end

-- US-layout shift map; other layouts get the unshifted character for symbols.
local SHIFT_MAP = {
    ["1"] = "!", ["2"] = "@", ["3"] = "#", ["4"] = "$", ["5"] = "%", ["6"] = "^", ["7"] = "&", ["8"] = "*",
    ["9"] = "(", ["0"] = ")", ["-"] = "_", ["="] = "+", ["["] = "{", ["]"] = "}", ["\\"] = "|", [";"] = ":",
    ["'"] = "\"", [","] = "<", ["."] = ">", ["/"] = "?", ["`"] = "~",
}

local function KeyToChar(code, shift)
    if code == Enum.KeyCode.Space then return " " end
    local ok, s = pcall(function() return UIS:GetStringForKeyCode(code) end)
    if not ok or type(s) ~= "string" or #s ~= 1 then return nil end
    local b = s:byte()
    if b < 33 or b > 126 then return nil end
    if s:match("%a") then return shift and s:upper() or s:lower() end
    if shift then return SHIFT_MAP[s] or s end
    return s
end

local MODIFIER_KEYS = {
    [Enum.KeyCode.LeftShift] = true, [Enum.KeyCode.RightShift] = true,
    [Enum.KeyCode.LeftControl] = true, [Enum.KeyCode.RightControl] = true,
    [Enum.KeyCode.LeftAlt] = true, [Enum.KeyCode.RightAlt] = true,
    [Enum.KeyCode.CapsLock] = true,
}

-- ==================== LIBRARY ROOT ====================
local RetroUI = {}
RetroUI.Version = "1.1.0"
RetroUI.Options = {}
RetroUI.Toggles = {}
RetroUI.Windows = {}
RetroUI.UnloadCallbacks = {}
RetroUI.Unloaded = false

-- ==================== TOGGLE SOUNDS ====================
-- Change the url, vol or pitch here to pick your own sounds.
RetroUI.SoundFolder = "rnw_sfx"
local TOGGLE_URL = "https://raw.githubusercontent.com/ussrgrrah-stack/rnw-sounds/main/windows-xp-hardware-insert.mp3"
local TOGGLE_SOUNDS = {
    On  = { vol = 0.6, pitch = 1.0 },
    Off = { vol = 0.4, pitch = 0.85 },
}

local function IsAudio(data)
    if type(data) ~= "string" or #data < 128 then return false end
    if data:sub(1, 3) == "ID3" or data:sub(1, 4) == "OggS" or data:sub(1, 4) == "RIFF" then return true end
    local a, b = data:byte(1, 2)
    return a == 0xFF and b >= 0xE0
end

-- getcustomasset can refuse a file ("Failed to publish asset file"), so each attempt writes a
-- fresh download under a name not used before. One asset id is shared by both sounds.
local function LoadToggleAsset()
    local okGet, body = pcall(function() return game:HttpGet(TOGGLE_URL) end)
    if not okGet or not IsAudio(body) then
        warn("RetroUI toggle sound: download failed: " .. (okGet and "not audio" or tostring(body)))
        return nil
    end
    pcall(function()
        if not isfolder(RetroUI.SoundFolder) then makefolder(RetroUI.SoundFolder) end
    end)
    local stamp = tostring(math.floor(os.clock() * 1000)) .. tostring(math.random(1000, 9999))
    local paths = {
        RetroUI.SoundFolder .. "/toggle" .. stamp .. ".mp3",
        "rnwtoggle" .. stamp .. ".mp3",
    }
    for _, path in ipairs(paths) do
        local ok, result = pcall(function()
            writefile(path, body)
            task.wait(0.2)
            return getcustomasset(path)
        end)
        if ok and result then
            print(("RetroUI toggle sound: asset ready from %s (%d bytes)"):format(path, #body))
            return result
        end
        warn(("RetroUI toggle sound: %s (%d bytes) failed: %s"):format(path, #body, tostring(result)))
    end
    return nil
end

local LoadedSounds = {}
local toggleAsset = LoadToggleAsset()
if toggleAsset then
    for name, entry in pairs(TOGGLE_SOUNDS) do
        local sound = Instance.new("Sound")
        sound.Name = "RetroUI_Toggle" .. name
        sound.SoundId = toggleAsset
        sound.Volume = entry.vol
        sound.PlaybackSpeed = entry.pitch
        sound.Parent = game:GetService("SoundService")
        LoadedSounds[name] = sound
    end
end

function RetroUI.PlayToggleSound(on)
    local sound = LoadedSounds[on and "On" or "Off"]
    if not sound then
        warn("RetroUI toggle sound is not loaded")
        return
    end
    local ok, err = pcall(function() sound.TimePosition = 0; sound:Play() end)
    print(("RetroUI toggle sound: loaded=%s length=%.2f"):format(tostring(sound.IsLoaded), sound.TimeLength))
    if not ok then warn("RetroUI toggle sound: " .. tostring(err)) end
end
table.insert(RetroUI.UnloadCallbacks, function()
    for _, sound in pairs(LoadedSounds) do sound:Destroy() end
end)
-- ================== END TOGGLE SOUNDS ==================

local Window = {}
Window.__index = Window

RetroUI.Tab = {}
RetroUI.Tab.__index = RetroUI.Tab

RetroUI.Groupbox = {}
RetroUI.Groupbox.__index = RetroUI.Groupbox

RetroUI.Row = {} -- mixin for Label/Toggle rows that can chain AddKeyPicker/AddColorPicker
                 -- (copied into Toggle and LabelRow after the Row methods are defined, see below)

RetroUI.Toggle = {}
RetroUI.Toggle.__index = RetroUI.Toggle

RetroUI.LabelRow = {}
RetroUI.LabelRow.__index = RetroUI.LabelRow

RetroUI.Slider = {}
RetroUI.Slider.__index = RetroUI.Slider

RetroUI.Dropdown = {}
RetroUI.Dropdown.__index = RetroUI.Dropdown

RetroUI.Input = {}
RetroUI.Input.__index = RetroUI.Input

RetroUI.KeyPicker = {}
RetroUI.KeyPicker.__index = RetroUI.KeyPicker

RetroUI.ColorPicker = {}
RetroUI.ColorPicker.__index = RetroUI.ColorPicker

RetroUI.Button = {}
RetroUI.Button.__index = RetroUI.Button

RetroUI.Radio = {}
RetroUI.Radio.__index = RetroUI.Radio

RetroUI.Progress = {}
RetroUI.Progress.__index = RetroUI.Progress

RetroUI.Menu = {}
RetroUI.Menu.__index = RetroUI.Menu

-- ==================== WINDOW ====================
function RetroUI:CreateWindow(opts)
    opts = opts or {}
    ApplyTheme(opts.Theme)
    FONT = opts.Font or 2
    local self = setmetatable({}, Window)
    self.Pos = opts.Position or Vector2.new(200, 120)
    self.Size = opts.Size or Vector2.new(520, 420)
    self.Title = opts.Title or "Window"
    self.MenuBar = opts.MenuBar == true
    self.StatusBar = opts.StatusBar ~= false
    self.Visible = true
    self.Destroyed = false
    self.Elements = {}
    self.Tabs = {}
    self.ActiveTab = nil
    self.Dragging = false
    self.DragOffset = Vector2.new(0, 0)
    self.ActiveSlider = nil
    self.OpenPopup = nil
    self.KeyBinds = {}
    self.Connections = {}
    self._clickables = {}
    self._sliders = {}
    self._notifies = {}
    self._slots = {}
    self._menus = {}
    self._special = {} -- visibility syncers for things that depend on more than their tab
    self._focusedInput = nil
    self.ScanlinesOn = false
    self.Options = RetroUI.Options

    self:_BuildChrome()
    self:_HookInput()
    self:_PlayShowAnim()
    table.insert(RetroUI.Windows, self)
    return self
end

-- Pixel width of s at the window font, size 12. Falls back to 7 px per character when TextBounds is unavailable.
function Window:_Measure(s)
    if s == "" then return 0 end
    local m = self._measureObj
    if m == nil then
        m = NewDraw("Text", { Size = 12, Font = FONT, Transparency = 0, Text = "", Position = Vector2.new(-1000, -1000), ZIndex = 1 }) or false
        self._measureObj = m
    end
    if m then
        local ok, w = pcall(function()
            m.Text = s
            return m.TextBounds.X
        end)
        if ok and type(w) == "number" and w > 0 then return w end
    end
    return #s * 7
end

function Window:_Place(e)
    pcall(function()
        if e.kind == "line" then
            e.obj.From = self.Pos + Vector2.new(e.dx, e.dy)
            e.obj.To = self.Pos + Vector2.new(e.dx2, e.dy2)
        elseif e.kind == "tri" then
            local p = e.pts
            e.obj.PointA = self.Pos + Vector2.new(p[1][1], p[1][2])
            e.obj.PointB = self.Pos + Vector2.new(p[2][1], p[2][2])
            e.obj.PointC = self.Pos + Vector2.new(p[3][1], p[3][2])
        else
            e.obj.Position = self.Pos + Vector2.new(e.dx, e.dy)
        end
    end)
end

function Window:_ApplyVisible(obj, tab)
    local show = self.Visible and (tab == nil or tab == self.ActiveTab)
    pcall(function() obj.Visible = show end)
end

function Window:_Reg(obj, dx, dy, tab)
    if not obj then return obj end
    table.insert(self.Elements, { obj = obj, dx = dx, dy = dy, tab = tab, kind = "point" })
    self:_Place(self.Elements[#self.Elements])
    self:_ApplyVisible(obj, tab)
    return obj
end

function Window:_RegLine(obj, dx1, dy1, dx2, dy2, tab)
    if not obj then return obj end
    table.insert(self.Elements, { obj = obj, dx = dx1, dy = dy1, dx2 = dx2, dy2 = dy2, tab = tab, kind = "line" })
    self:_Place(self.Elements[#self.Elements])
    self:_ApplyVisible(obj, tab)
    return obj
end

function Window:_RegTri(obj, a, b, c, tab)
    if not obj then return obj end
    table.insert(self.Elements, { obj = obj, pts = { a, b, c }, tab = tab, kind = "tri" })
    self:_Place(self.Elements[#self.Elements])
    self:_ApplyVisible(obj, tab)
    return obj
end

function Window:_Reposition()
    for _, e in ipairs(self.Elements) do self:_Place(e) end
    self:_PlaceTabBar()
    self:_PlaceScanlines()
end

function Window:_Bevel(dx, dy, w, h, raised, tab, z)
    z = z or 102
    local tl = raised and HI or DKSHADOW
    local br = raised and DKSHADOW or HI
    return {
        self:_RegLine(NewDraw("Line", { Color = tl, Thickness = 1, ZIndex = z }), dx, dy, dx + w, dy, tab),
        self:_RegLine(NewDraw("Line", { Color = tl, Thickness = 1, ZIndex = z }), dx, dy, dx, dy + h, tab),
        self:_RegLine(NewDraw("Line", { Color = br, Thickness = 1, ZIndex = z }), dx + w, dy, dx + w, dy + h, tab),
        self:_RegLine(NewDraw("Line", { Color = br, Thickness = 1, ZIndex = z }), dx, dy + h, dx + w, dy + h, tab),
    }
end

function Window:_Outline(dx, dy, w, h, color, z, tab)
    return self:_Reg(NewDraw("Square", { Filled = false, Color = color, Thickness = 1, Size = Vector2.new(w, h), ZIndex = z }), dx, dy, tab)
end

function Window:_SyncSpecial()
    for _, fn in ipairs(self._special) do pcall(fn) end
end

function Window:_AddSpecial(fn)
    table.insert(self._special, fn)
    return fn
end

function Window:_RemoveSpecial(fn)
    for i = #self._special, 1, -1 do
        if self._special[i] == fn then table.remove(self._special, i) end
    end
end

function Window:Toggle()
    self:SetVisible(not self.Visible)
end

-- Slides a set of already-placed element records in vertically from fromDy (positive = starts
-- lower, settles upward into place) over duration seconds. Used for dialogs and popups opening.
function Window:_SlideInRecords(records, fromDy, duration)
    local base = {}
    for i, e in ipairs(records) do
        if e.kind == "tri" then
            base[i] = { e.pts[1][2], e.pts[2][2], e.pts[3][2] }
        elseif e.kind == "line" then
            base[i] = { e.dy, e.dy2 }
        else
            base[i] = { e.dy }
        end
    end
    TweenValue(duration, function(a)
        local delta = fromDy * (1 - a)
        for i, e in ipairs(records) do
            if e.kind == "tri" then
                e.pts[1][2] = base[i][1] + delta
                e.pts[2][2] = base[i][2] + delta
                e.pts[3][2] = base[i][3] + delta
            elseif e.kind == "line" then
                e.dy = base[i][1] + delta
                e.dy2 = base[i][2] + delta
            else
                e.dy = base[i][1] + delta
            end
            self:_Place(e)
        end
    end)
end

-- Window slides down slightly into place whenever it is created or re-shown.
function Window:_PlayShowAnim()
    self._animId = (self._animId or 0) + 1
    local id = self._animId
    local target = self._home or self.Pos
    self._home = target
    self.Pos = target - Vector2.new(0, 18)
    self:_Reposition()
    TweenValue(0.18, function(a)
        if self._animId ~= id or self.Dragging or self.Destroyed then return end
        self.Pos = target - Vector2.new(0, 18 * (1 - a))
        self:_Reposition()
    end)
end

-- NOTE: Drawing Text with Center = true centers horizontally only; the Y given is always the
-- top of the text. Every centered label below therefore uses (box top + small pad), not box middle.
function Window:_BuildChrome()
    local W, H = self.Size.X, self.Size.Y
    local TB_H = 20

    -- hard drop shadow, face, outline, raised bevel
    self:_Reg(NewDraw("Square", { Filled = true, Color = OUTLINE, Transparency = 0.5, Size = self.Size, ZIndex = 98 }), 5, 5, nil)
    self:_Reg(NewDraw("Square", { Filled = true, Color = FACE, Size = self.Size, ZIndex = 100 }), 0, 0, nil)
    self:_Outline(0, 0, W, H, OUTLINE, 102, nil)
    self:_Bevel(1, 1, W - 3, H - 3, true, nil, 101)

    -- title bar (flat for Pastel, gradient bands for Classic98)
    local bands = (TITLE_A == TITLE_B) and 1 or 8
    for i = 0, bands - 1 do
        local bw = (W - 4) / bands
        local col = (bands == 1) and TITLE_A or TITLE_A:Lerp(TITLE_B, (i + 0.5) / bands)
        self:_Reg(NewDraw("Square", { Filled = true, Color = col, Size = Vector2.new(bw + 1, TB_H), ZIndex = 103 }), 2 + i * bw, 2, nil)
    end
    if TITLE_OUTLINE then self:_Outline(2, 2, W - 4, TB_H, OUTLINE, 104, nil) end

    -- tiny window icon in the title bar
    self:_Reg(NewDraw("Square", { Filled = true, Color = FACE, Size = Vector2.new(13, 11), ZIndex = 105 }), 6, 6, nil)
    self:_Reg(NewDraw("Square", { Filled = true, Color = ACCENT, Size = Vector2.new(11, 3), ZIndex = 106 }), 7, 7, nil)
    self:_Outline(6, 6, 13, 11, OUTLINE, 107, nil)
    self:_Reg(NewDraw("Text", { Text = self.Title, Size = 14, Color = TITLE_TXT, Center = false, Font = FONT, ZIndex = 105 }), 24, 4, nil)

    local cbx, cby = W - 22, 5
    self:_Reg(NewDraw("Square", { Filled = true, Color = FACE, Size = Vector2.new(16, 14), ZIndex = 105 }), cbx, cby, nil)
    self:_Bevel(cbx, cby, 15, 13, true, nil, 106)
    self:_Outline(cbx - 1, cby - 1, 17, 15, OUTLINE, 107, nil)
    self:_Reg(NewDraw("Text", { Text = "x", Size = 12, Color = TEXT_COL, Center = true, Font = FONT, ZIndex = 108 }), cbx + 8, cby + 1, nil)
    self._closeBtnBounds = function() return Vector2.new(cbx, cby), Vector2.new(16, 14) end

    -- optional menu bar
    local menuY = TB_H + 4
    self._menuY, self._menuBarH = menuY, 18
    if self.MenuBar then
        self:_RegLine(NewDraw("Line", { Color = SHADOW, Thickness = 1, ZIndex = 103 }), 6, menuY + 18, W - 6, menuY + 18, nil)
        self:_RegLine(NewDraw("Line", { Color = HI, Thickness = 1, ZIndex = 103 }), 6, menuY + 19, W - 6, menuY + 19, nil)
        self._tabY = menuY + 22
    else
        self._tabY = menuY
    end
    self._tabX = 6
    self._contentY = self._tabY + 20

    -- optional status bar
    if self.StatusBar then
        local statusH = 18
        self._statusY = H - 6 - statusH
        self._contentH = self._statusY - 4 - self._contentY
        self:_Bevel(6, self._statusY, W - 13, statusH - 1, false, nil, 102)
        self._statusTxt = self:_Reg(NewDraw("Text", { Text = "Ready", Size = 12, Color = TEXT_COL, Center = false, Font = FONT, ZIndex = 104 }), 11, self._statusY + 3, nil)
    else
        self._contentH = H - self._contentY - 8
    end

    -- page panel (raised); the selected tab's cover hides its top edge so the tab joins the page
    self:_Bevel(6, self._contentY, W - 13, self._contentH - 1, true, nil, 101)

    -- retro corner rivets (bottom corners only; the top corners are already busy with the
    -- window icon and close button)
    local function rivet(cx, cy)
        self:_Reg(NewDraw("Circle", { Filled = true, Color = DKSHADOW, Radius = 2.5, NumSides = 10, ZIndex = 103 }), cx, cy, nil)
        self:_Reg(NewDraw("Circle", { Filled = true, Color = HI, Radius = 1, NumSides = 8, ZIndex = 104 }), cx - 1, cy - 1, nil)
    end
    rivet(9, H - 9)
    rivet(W - 9, H - 9)

    self:_BuildScanlines()
end

-- ==================== CRT SCANLINE OVERLAY ====================
function Window:_BuildScanlines()
    self._scanlines = {}
    local bottom = self.StatusBar and (self._statusY - 4) or (self.Size.Y - 8)
    local yy = self._contentY + 4
    while yy < bottom do
        local ln = NewDraw("Line", { Color = OUTLINE, Thickness = 1, Transparency = 0.12, Visible = false, ZIndex = 175 })
        if ln then table.insert(self._scanlines, { obj = ln, dy = yy }) end
        yy = yy + 3
    end
    self:_PlaceScanlines()
end

function Window:_PlaceScanlines()
    for _, s in ipairs(self._scanlines or {}) do
        pcall(function()
            s.obj.From = self.Pos + Vector2.new(7, s.dy)
            s.obj.To = self.Pos + Vector2.new(self.Size.X - 7, s.dy)
        end)
    end
end

function Window:SetScanlines(v)
    self.ScanlinesOn = v and true or false
    for _, s in ipairs(self._scanlines or {}) do
        pcall(function() s.obj.Visible = self.ScanlinesOn and self.Visible end)
    end
end

function Window:SetStatus(text)
    if not self._statusTxt then return end
    pcall(function() self._statusTxt.Text = tostring(text) end)
end

function Window:AddTab(name)
    local tab = setmetatable({ Name = name, Window = self, Groupboxes = {} }, RetroUI.Tab)

    local tabW = math.max(70, #name * 7 + 16)
    local tabX = self._tabX
    for _, t in ipairs(self.Tabs) do tabX = tabX + t._w + 2 end
    tab._x, tab._w = tabX, tabW
    local tabY = self._tabY

    self:_Reg(NewDraw("Square", { Filled = true, Color = FACE, Size = Vector2.new(tabW, 20), ZIndex = 102 }), tabX, tabY, nil)
    -- tab edges: top and left light, right dark; no bottom edge so the page line shows through
    self:_RegLine(NewDraw("Line", { Color = HI, Thickness = 1, ZIndex = 103 }), tabX, tabY, tabX + tabW - 1, tabY, nil)
    self:_RegLine(NewDraw("Line", { Color = HI, Thickness = 1, ZIndex = 103 }), tabX, tabY, tabX, tabY + 20, nil)
    self:_RegLine(NewDraw("Line", { Color = DKSHADOW, Thickness = 1, ZIndex = 103 }), tabX + tabW - 1, tabY, tabX + tabW - 1, tabY + 20, nil)
    tab._cover = self:_Reg(NewDraw("Square", { Filled = true, Color = FACE, Size = Vector2.new(tabW - 2, 2), ZIndex = 104 }), tabX + 1, tabY + 20, nil)
    tab._txt = self:_Reg(NewDraw("Text", { Text = name, Size = 13, Color = TEXT_OFF, Center = true, Font = FONT, ZIndex = 105 }), tabX + tabW / 2, tabY + 4, nil)

    tab._bounds = function() return self.Pos + Vector2.new(tabX, tabY), Vector2.new(tabW, 20) end

    table.insert(self.Tabs, tab)
    table.insert(self._special, function()
        tab._cover.Visible = self.Visible and (self.ActiveTab == tab)
    end)

    local contentW = self.Size.X - 12
    tab.LeftX = 6 + 6
    tab.RightX = 6 + contentW / 2 + 4
    tab.ColW = contentW / 2 - 10

    if not self.ActiveTab then self:_SelectTab(tab) end
    self:_SyncSpecial()
    return tab
end

-- A short accent bar slides under the tab row to the newly selected tab.
function Window:_AnimateTabBar(tab)
    local targetX, targetW = tab._x, tab._w

    if not self._tabBarObj then
        self._tabBarObj = NewDraw("Line", { Color = ACCENT, Thickness = 2, ZIndex = 106, Visible = self.Visible })
        self._tabBarX, self._tabBarW = targetX, targetW
        self:_PlaceTabBar()
        return
    end

    self._tabAnimId = (self._tabAnimId or 0) + 1
    local id = self._tabAnimId
    local fromX, fromW = self._tabBarX, self._tabBarW
    TweenValue(0.15, function(a)
        if self._tabAnimId ~= id then return end
        self._tabBarX = fromX + (targetX - fromX) * a
        self._tabBarW = fromW + (targetW - fromW) * a
        self:_PlaceTabBar()
    end)
end

function Window:_PlaceTabBar()
    if not self._tabBarObj then return end
    local y = self._tabY + 21
    pcall(function()
        self._tabBarObj.From = self.Pos + Vector2.new(self._tabBarX, y)
        self._tabBarObj.To = self.Pos + Vector2.new(self._tabBarX + self._tabBarW, y)
    end)
end

function Window:_SelectTab(tab)
    self.ActiveTab = tab
    for _, t in ipairs(self.Tabs) do
        pcall(function() t._txt.Color = (t == tab) and TEXT_COL or TEXT_OFF end)
    end
    for _, e in ipairs(self.Elements) do
        if e.tab ~= nil then
            pcall(function() e.obj.Visible = (e.tab == tab) and self.Visible end)
        end
    end
    self:_AnimateTabBar(tab)
    self:_SyncSpecial()
end

function Window:SetVisible(v)
    local wasHidden = not self.Visible
    self.Visible = v
    if not v then
        if self.OpenPopup then self.OpenPopup:Close() end
        if self._focusedInput then self._focusedInput:Blur(true) end
        self.Dragging, self.ActiveSlider = false, nil

        local armed = self._armedKeyPicker
        if armed then
            self._armedKeyPicker = nil
            armed:_Refresh()
        end
    end
    for _, e in ipairs(self.Elements) do
        pcall(function()
            if e.tab == nil then e.obj.Visible = v else e.obj.Visible = v and (e.tab == self.ActiveTab) end
        end)
    end
    if self._tabBarObj then pcall(function() self._tabBarObj.Visible = v end) end
    self:SetScanlines(self.ScanlinesOn)
    self:_SyncSpecial()
    if v and wasHidden then self:_PlayShowAnim() end
end

-- kind: "info" (default), "done", "warning", "error"; title overrides the dialog's title text
function Window:Notify(text, duration, kind, title)
    duration = duration or 2
    local spec = NOTIFY_KINDS[kind or "info"] or NOTIFY_KINDS.info
    local lines = WrapText(text, 30)
    local w = 300
    local h = math.max(92, 34 + #lines * 14 + 36)

    local offset, slot = 0, 0
    while self._slots[slot] do
        offset = offset + self._slots[slot] + 8
        slot = slot + 1
    end
    self._slots[slot] = h

    local dx = self.Size.X - w - 10
    local dy = self.Size.Y - h - 10 - offset
    local first = #self.Elements + 1

    self:_Reg(NewDraw("Square", { Filled = true, Color = OUTLINE, Transparency = 0.5, Size = Vector2.new(w, h), ZIndex = 198 }), dx + 4, dy + 4, nil)
    self:_Reg(NewDraw("Square", { Filled = true, Color = FACE, Size = Vector2.new(w, h), ZIndex = 200 }), dx, dy, nil)
    self:_Outline(dx, dy, w, h, OUTLINE, 202, nil)
    self:_Bevel(dx + 1, dy + 1, w - 3, h - 3, true, nil, 201)

    self:_Reg(NewDraw("Square", { Filled = true, Color = TITLE_A, Size = Vector2.new(w - 4, 18), ZIndex = 203 }), dx + 2, dy + 2, nil)
    if TITLE_OUTLINE then self:_Outline(dx + 2, dy + 2, w - 4, 18, OUTLINE, 204, nil) end
    self:_Reg(NewDraw("Text", { Text = tostring(title or spec.title), Size = 13, Color = TITLE_TXT, Center = false, Font = FONT, ZIndex = 205 }), dx + 8, dy + 4, nil)

    -- icon (32x32 area at dx+16, dy+30)
    local icx, icy = dx + 32, dy + 46
    if spec.triangle then
        self:_RegTri(NewDraw("Triangle", { Filled = true, Color = spec.color, ZIndex = 204 }), { icx, icy - 14 }, { icx - 13, icy + 12 }, { icx + 13, icy + 12 }, nil)
        self:_RegTri(NewDraw("Triangle", { Filled = false, Color = OUTLINE, Thickness = 1, ZIndex = 205 }), { icx, icy - 14 }, { icx - 13, icy + 12 }, { icx + 13, icy + 12 }, nil)
        self:_Reg(NewDraw("Text", { Text = spec.glyph, Size = 14, Color = spec.glyphColor, Center = true, Font = FONT, ZIndex = 206 }), icx, icy - 3, nil)
    else
        self:_Reg(NewDraw("Circle", { Filled = true, Color = spec.color, Radius = 12, NumSides = 24, ZIndex = 204 }), icx, icy, nil)
        self:_Reg(NewDraw("Circle", { Filled = false, Color = OUTLINE, Radius = 12, NumSides = 24, Thickness = 1, ZIndex = 205 }), icx, icy, nil)
        self:_Reg(NewDraw("Text", { Text = spec.glyph, Size = 16, Color = spec.glyphColor, Center = true, Font = FONT, ZIndex = 206 }), icx, icy - 8, nil)
    end

    for i, line in ipairs(lines) do
        self:_Reg(NewDraw("Text", { Text = line, Size = 13, Color = TEXT_COL, Center = false, Font = FONT, ZIndex = 204 }), dx + 60, dy + 30 + (i - 1) * 14, nil)
    end

    local bx, by, bw, bh = dx + w / 2 - 28, dy + h - 30, 56, 20
    self:_Reg(NewDraw("Square", { Filled = true, Color = FACE, Size = Vector2.new(bw, bh), ZIndex = 203 }), bx, by, nil)
    self:_Bevel(bx + 1, by + 1, bw - 3, bh - 3, true, nil, 204)
    self:_Outline(bx, by, bw, bh, OUTLINE, 205, nil)
    self:_Reg(NewDraw("Text", { Text = "OK", Size = 12, Color = TEXT_COL, Center = true, Font = FONT, ZIndex = 206 }), bx + bw / 2, by + 4, nil)

    local objs, elRecords = {}, {}
    for i = first, #self.Elements do
        table.insert(objs, self.Elements[i].obj)
        table.insert(elRecords, self.Elements[i])
    end
    table.insert(self._notifies, objs)
    self:_SlideInRecords(elRecords, 22, 0.16)

    local btn = { _rx = bx, _ry = by, _rw = bw, _rh = bh }
    local dead = false
    local function dismiss()
        if dead then return end
        dead = true
        RemoveClickable(self, btn)
        for _, o in ipairs(objs) do
            RemoveObj(self, o)
            pcall(function() o:Remove() end)
        end
        self._slots[slot] = nil
        for i, nn in ipairs(self._notifies) do if nn == objs then table.remove(self._notifies, i) break end end
    end
    btn._onClick = dismiss
    table.insert(self._clickables, btn)
    task.delay(duration, dismiss)
end

-- Win95-style "Please wait" dialog with a filling block bar.
-- onDone runs when the bar completes; Cancel closes the dialog without running it.
function Window:Loading(text, seconds, onDone)
    seconds = math.max(0.2, seconds or 1.5)
    local lines = WrapText(text or "Loading...", 34)
    local w = 280
    local h = 94 + #lines * 14
    local dx = (self.Size.X - w) / 2
    local dy = (self.Size.Y - h) / 2
    local first = #self.Elements + 1

    self:_Reg(NewDraw("Square", { Filled = true, Color = OUTLINE, Transparency = 0.5, Size = Vector2.new(w, h), ZIndex = 218 }), dx + 4, dy + 4, nil)
    self:_Reg(NewDraw("Square", { Filled = true, Color = FACE, Size = Vector2.new(w, h), ZIndex = 220 }), dx, dy, nil)
    self:_Outline(dx, dy, w, h, OUTLINE, 222, nil)
    self:_Bevel(dx + 1, dy + 1, w - 3, h - 3, true, nil, 221)
    self:_Reg(NewDraw("Square", { Filled = true, Color = TITLE_A, Size = Vector2.new(w - 4, 18), ZIndex = 223 }), dx + 2, dy + 2, nil)
    if TITLE_OUTLINE then self:_Outline(dx + 2, dy + 2, w - 4, 18, OUTLINE, 224, nil) end
    self:_Reg(NewDraw("Text", { Text = "Please wait...", Size = 13, Color = TITLE_TXT, Center = false, Font = FONT, ZIndex = 225 }), dx + 8, dy + 4, nil)

    for i, line in ipairs(lines) do
        self:_Reg(NewDraw("Text", { Text = line, Size = 13, Color = TEXT_COL, Center = false, Font = FONT, ZIndex = 224 }), dx + 16, dy + 30 + (i - 1) * 14, nil)
    end

    local barY = dy + 30 + #lines * 14 + 6
    local barW = w - 32
    self:_Reg(NewDraw("Square", { Filled = true, Color = FIELD, Size = Vector2.new(barW, 18), ZIndex = 224 }), dx + 16, barY, nil)
    self:_Bevel(dx + 16, barY, barW - 1, 17, false, nil, 225)

    local blocks = {}
    local count = math.max(1, math.floor((barW - 6) / 10))
    for i = 1, count do
        table.insert(blocks, self:_Reg(NewDraw("Square", { Filled = true, Color = ACCENT, Size = Vector2.new(8, 12), ZIndex = 226 }), dx + 19 + (i - 1) * 10, barY + 3, nil))
    end

    local bx, by, bw, bh = dx + w / 2 - 30, barY + 28, 60, 20
    self:_Reg(NewDraw("Square", { Filled = true, Color = FACE, Size = Vector2.new(bw, bh), ZIndex = 224 }), bx, by, nil)
    self:_Bevel(bx + 1, by + 1, bw - 3, bh - 3, true, nil, 225)
    self:_Outline(bx, by, bw, bh, OUTLINE, 226, nil)
    self:_Reg(NewDraw("Text", { Text = "Cancel", Size = 12, Color = TEXT_COL, Center = true, Font = FONT, ZIndex = 227 }), bx + bw / 2, by + 4, nil)

    local objs, elRecords = {}, {}
    for i = first, #self.Elements do
        table.insert(objs, self.Elements[i].obj)
        table.insert(elRecords, self.Elements[i])
    end
    self:_SlideInRecords(elRecords, 16, 0.14)

    local filled = 0
    local function applyBlocks()
        for i, b in ipairs(blocks) do
            pcall(function() b.Visible = (self.Visible and i <= filled) and true or false end)
        end
    end
    local special = self:_AddSpecial(applyBlocks)
    applyBlocks()

    local cancel = { _rx = bx, _ry = by, _rw = bw, _rh = bh }
    local dead = false
    local function finish(completed)
        if dead then return end
        dead = true
        self:_RemoveSpecial(special)
        RemoveClickable(self, cancel)
        for _, o in ipairs(objs) do
            RemoveObj(self, o)
            pcall(function() o:Remove() end)
        end
        if completed and onDone then pcall(onDone) end
    end
    cancel._onClick = function() finish(false) end
    table.insert(self._clickables, cancel)

    task.spawn(function()
        for i = 1, #blocks do
            task.wait(seconds / #blocks)
            if dead or self.Destroyed then return end
            filled = i
            applyBlocks()
        end
        finish(true)
    end)
end

-- Menu bar: needs CreateWindow({ MenuBar = true }).
-- items: { { Text = "Open", Func = function() end }, "-", { Text = "Exit", Func = ... } }
function Window:AddMenu(name, items)
    if not self.MenuBar then
        warn("RetroUI: AddMenu needs CreateWindow({ MenuBar = true })")
        return nil
    end
    local x = 8
    for _, mm in ipairs(self._menus) do x = x + mm._rw end
    local w = #name * 7 + 16

    local menu = setmetatable({ Window = self, Type = "Menu", Name = name, Items = items or {}, Open = false, _rows = {}, _objs = {} }, RetroUI.Menu)
    menu._hl = self:_Reg(NewDraw("Square", { Filled = true, Color = ACCENT, Size = Vector2.new(w, self._menuBarH), ZIndex = 103 }), x, self._menuY, nil)
    menu._txt = self:_Reg(NewDraw("Text", { Text = name, Size = 13, Color = TEXT_COL, Center = false, Font = FONT, ZIndex = 104 }), x + 8, self._menuY + 3, nil)
    menu._rx, menu._ry, menu._rw, menu._rh = x, self._menuY, w, self._menuBarH
    menu._onClick = function(mself) mself:Toggle() end

    table.insert(self._clickables, menu)
    table.insert(self._menus, menu)
    table.insert(self._special, function()
        menu._hl.Visible = self.Visible and menu.Open
    end)
    self:_SyncSpecial()
    return menu
end

function RetroUI.Menu:Toggle()
    if self.Open then self:CloseList() else self:OpenList() end
end

RetroUI.Menu.Close = function(self) self:CloseList() end

function RetroUI.Menu:OpenList()
    local win = self.Window
    if win.OpenPopup then win.OpenPopup:Close() end
    self.Open = true
    win.OpenPopup = self
    pcall(function() self._txt.Color = ACCENT_TXT end)

    local maxChars = 8
    for _, it in ipairs(self.Items) do
        if type(it) == "table" then maxChars = math.max(maxChars, #tostring(it.Text or "")) end
    end
    local pw = maxChars * 7 + 28
    local ph = 4
    for _, it in ipairs(self.Items) do ph = ph + (type(it) == "table" and 18 or 8) end
    local px, py = self._rx, self._ry + self._rh
    self._pop = { x = px, y = py, w = pw, h = ph }

    local first = #win.Elements + 1
    win:_Reg(NewDraw("Square", { Filled = true, Color = OUTLINE, Transparency = 0.5, Size = Vector2.new(pw, ph), ZIndex = 158 }), px + 3, py + 3, nil)
    win:_Reg(NewDraw("Square", { Filled = true, Color = FACE, Size = Vector2.new(pw, ph), ZIndex = 160 }), px, py, nil)
    win:_Outline(px, py, pw, ph, OUTLINE, 162, nil)
    win:_Bevel(px + 1, py + 1, pw - 3, ph - 3, true, nil, 161)

    local ry = py + 2
    self._rowHl = win:_Reg(NewDraw("Square", { Filled = true, Color = ACCENT, Size = Vector2.new(pw - 4, 18), ZIndex = 162 }), px + 2, py + 2, nil)
    self._rowHlEl = win.Elements[#win.Elements]
    pcall(function() self._rowHl.Visible = false end)
    self._hovered = nil
    for _, it in ipairs(self.Items) do
        if type(it) == "table" then
            local txt = win:_Reg(NewDraw("Text", { Text = tostring(it.Text or "?"), Size = 13, Color = TEXT_COL, Center = false, Font = FONT, ZIndex = 163 }), px + 14, ry + 3, nil)
            local row = { _txt = txt, _rx = px + 2, _ry = ry, _rw = pw - 4, _rh = 18 }
            row._onClick = function()
                self:CloseList()
                local fn = it.Func or it.Callback
                if fn then pcall(fn) end
            end
            table.insert(self._rows, row)
            table.insert(win._clickables, row)
            ry = ry + 18
        else
            win:_RegLine(NewDraw("Line", { Color = SHADOW, Thickness = 1, ZIndex = 163 }), px + 4, ry + 3, px + pw - 4, ry + 3, nil)
            win:_RegLine(NewDraw("Line", { Color = HI, Thickness = 1, ZIndex = 163 }), px + 4, ry + 4, px + pw - 4, ry + 4, nil)
            ry = ry + 8
        end
    end

    self._objs = {}
    local elRecords = {}
    for i = first, #win.Elements do
        table.insert(self._objs, win.Elements[i].obj)
        table.insert(elRecords, win.Elements[i])
    end
    win:_SlideInRecords(elRecords, 10, 0.12)
    win:_SyncSpecial()
end

function RetroUI.Menu:CloseList()
    local win = self.Window
    self.Open = false
    if win.OpenPopup == self then win.OpenPopup = nil end
    pcall(function() self._txt.Color = TEXT_COL end)
    for _, row in ipairs(self._rows) do RemoveClickable(win, row) end
    self._rows = {}
    for _, o in ipairs(self._objs) do
        RemoveObj(win, o)
        pcall(function() o:Remove() end)
    end
    self._objs = {}
    self._pop = nil
    self._rowHl, self._rowHlEl, self._hovered = nil, nil, nil
    win:_SyncSpecial()
end

function RetroUI.Menu:_HitTest(mm)
    if not self.Open then return false end
    local win = self.Window
    if PointIn(mm.X, mm.Y, win.Pos.X + self._rx, win.Pos.Y + self._ry, self._rw, self._rh) then return true end
    local p = self._pop
    return p ~= nil and PointIn(mm.X, mm.Y, win.Pos.X + p.x, win.Pos.Y + p.y, p.w, p.h)
end

-- Highlights the row under the mouse; hovering a neighbouring header while open switches menus.
function RetroUI.Menu:UpdateHover(mm)
    local win = self.Window
    for _, other in ipairs(win._menus) do
        if other ~= self and PointIn(mm.X, mm.Y, win.Pos.X + other._rx, win.Pos.Y + other._ry, other._rw, other._rh) then
            self:CloseList()
            other:OpenList()
            return
        end
    end
    if not self._rowHlEl then return end

    local hovered
    for _, row in ipairs(self._rows) do
        if PointIn(mm.X, mm.Y, win.Pos.X + row._rx, win.Pos.Y + row._ry, row._rw, row._rh) then
            hovered = row
            break
        end
    end
    if hovered == self._hovered then return end

    if self._hovered then pcall(function() self._hovered._txt.Color = TEXT_COL end) end
    self._hovered = hovered
    if hovered then
        pcall(function() hovered._txt.Color = ACCENT_TXT end)
        self._rowHlEl.dy = hovered._ry
        win:_Place(self._rowHlEl)
        pcall(function() self._rowHl.Visible = true end)
    else
        pcall(function() self._rowHl.Visible = false end)
    end
end

function Window:Unload()
    if self.Destroyed then return end
    self.Destroyed = true
    if self._focusedInput then
        self._focusedInput = nil
        UnbindSink()
    end
    for _, conn in ipairs(self.Connections) do pcall(function() conn:Disconnect() end) end
    for _, e in ipairs(self.Elements) do pcall(function() e.obj:Remove() end) end
    for _, group in ipairs(self._notifies) do
        for _, o in ipairs(group) do pcall(function() o:Remove() end) end
    end
    if self._tabBarObj then pcall(function() self._tabBarObj:Remove() end) end
    if self._measureObj then pcall(function() self._measureObj:Remove() end) end
    for _, s in ipairs(self._scanlines or {}) do pcall(function() s.obj:Remove() end) end
    self.Elements, self._clickables, self._sliders, self._notifies = {}, {}, {}, {}
    self._special, self._menus, self._slots, self._scanlines = {}, {}, {}, {}
    self.KeyBinds = {}
end

-- Handles a press while the window is visible; returns true when the press was consumed.
function Window:_HandlePress(input)
    local function mouse() return UIS:GetMouseLocation() end
    local kind = input.UserInputType

    if kind == Enum.UserInputType.MouseButton2 then
        local mm = mouse()
        if self.OpenPopup and not self.OpenPopup:_HitTest(mm) then
            self.OpenPopup:Close()
        end
        for _, menu in ipairs(self._menus) do
            if PointIn(mm.X, mm.Y, self.Pos.X + menu._rx, self.Pos.Y + menu._ry, menu._rw, menu._rh) then
                menu:Toggle()
                return true
            end
        end
        -- right-click a key picker to cycle its mode (Toggle -> Hold -> Always)
        for _, c in ipairs(self._clickables) do
            if c.Type == "KeyPicker" and c.Tab == self.ActiveTab
                and PointIn(mm.X, mm.Y, self.Pos.X + c._rx, self.Pos.Y + c._ry, c._rw, c._rh) then
                c:CycleMode()
                self:SetStatus(("Keybind %s: %s mode"):format(tostring(c.Name), c.Mode))
                return true
            end
        end
    end

    if kind == Enum.UserInputType.MouseButton1 then
        local mm = mouse()

        local fi = self._focusedInput
        if fi and not PointIn(mm.X, mm.Y, self.Pos.X + fi._rx, self.Pos.Y + fi._ry, fi._rw, fi._rh) then
            fi:Blur(true)
        end

        if self.OpenPopup and not self.OpenPopup:_HitTest(mm) then
            self.OpenPopup:Close()
        end

        if PointIn(mm.X, mm.Y, self.Pos.X + 2, self.Pos.Y + 2, self.Size.X - 24, 20) then
            self.Dragging = true
            self.DragOffset = mm - self.Pos
            return true
        end

        local cp, cs = self._closeBtnBounds()
        if PointIn(mm.X, mm.Y, (self.Pos + cp).X, (self.Pos + cp).Y, cs.X, cs.Y) then
            self:SetVisible(false)
            return true
        end

        -- Skipped while a menu/dropdown popup is open: the File/View/Help list sits right on
        -- top of the tab row, so without this guard a click meant for a popup row was being
        -- swallowed by the tab underneath it.
        if not self.OpenPopup then
            for _, t in ipairs(self.Tabs) do
                local p, s = t._bounds()
                if PointIn(mm.X, mm.Y, p.X, p.Y, s.X, s.Y) then
                    self:_SelectTab(t)
                    return true
                end
            end
        end

        -- newest first: popups and dialogs are added last, so they sit on top and win the click
        for i = #self._clickables, 1, -1 do
            local c = self._clickables[i]
            if c and (c.Tab == nil or c.Tab == self.ActiveTab) then
                local ax, ay = self.Pos.X + c._rx, self.Pos.Y + c._ry
                if PointIn(mm.X, mm.Y, ax, ay, c._rw, c._rh) then
                    if c._onClick then c:_onClick() end
                    return true
                end
            end
        end

        for _, s in ipairs(self._sliders) do
            if s.Tab == nil or s.Tab == self.ActiveTab then
                local ax, ay = self.Pos.X + s._rx, self.Pos.Y + s._ry
                if PointIn(mm.X, mm.Y, ax - 4, ay - 4, s._rw + 8, s._rh + 8) then
                    self.ActiveSlider = s
                    s:_UpdateFromMouse(mm.X)
                    return true
                end
            end
        end
    end

    if self._armedKeyPicker then
        local kp = self._armedKeyPicker
        local function disarm()
            self._armedKeyPicker = nil
            kp:_Refresh()
        end
        if kind == Enum.UserInputType.Keyboard then
            local code = input.KeyCode
            if code == Enum.KeyCode.Unknown then return false end
            if code == Enum.KeyCode.Escape then
                disarm()
            elseif code == Enum.KeyCode.Backspace or code == Enum.KeyCode.Delete then
                kp:_Unbind()
                disarm()
            else
                kp:_Bind(code)
                self._armedKeyPicker = nil
            end
            return true
        elseif kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.MouseButton2 then
            local mm = mouse()
            if PointIn(mm.X, mm.Y, self.Pos.X, self.Pos.Y, self.Size.X, self.Size.Y) then
                disarm() -- a click on the window itself cancels; only clicks outside bind a mouse button
            else
                kp:_Bind(kind)
                self._armedKeyPicker = nil
            end
            return true
        end
    end

    return false
end

function Window:_ReleaseHolds()
    for _, kp in ipairs(self.KeyBinds) do kp:_Release() end
end

function Window:_HookInput()
    local function mouse() return UIS:GetMouseLocation() end

    table.insert(self.Connections, UIS.InputBegan:Connect(function(input)
        if self.Destroyed then return end
        if self.Visible and self:_HandlePress(input) then return end

        local fi = self._focusedInput
        if fi and input.UserInputType == Enum.UserInputType.Keyboard then
            fi:_KeyDown(input.KeyCode)
            return
        end

        -- keybinds stay live while the window is hidden, so the menu key can bring it back
        if UIS:GetFocusedTextBox() then return end
        for _, kp in ipairs(self.KeyBinds) do
            if self.Destroyed then break end
            if kp._bound and (input.KeyCode == kp._bound or input.UserInputType == kp._bound) then
                kp:_Press()
            end
        end
    end))

    table.insert(self.Connections, UIS.InputEnded:Connect(function(input)
        if self.Destroyed then return end
        if input.UserInputType == Enum.UserInputType.MouseButton1 then
            self.Dragging = false
            self.ActiveSlider = nil
        end
        for _, kp in ipairs(self.KeyBinds) do
            if kp._bound and (input.KeyCode == kp._bound or input.UserInputType == kp._bound) then
                kp:_Release()
            end
        end
    end))

    table.insert(self.Connections, UIS.WindowFocusReleased:Connect(function()
        self.Dragging = false
        self.ActiveSlider = nil
        self:_ReleaseHolds()
    end))

    table.insert(self.Connections, RunService.RenderStepped:Connect(function()
        if self.Destroyed then return end
        local held = true
        pcall(function() held = UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) end)
        if not held then
            self.Dragging = false
            self.ActiveSlider = nil
        end
        if self.Dragging then
            self.Pos = mouse() - self.DragOffset
            self._home = self.Pos
            self:_Reposition()
        elseif self.ActiveSlider then
            self.ActiveSlider:_UpdateFromMouse(mouse().X)
        elseif self.OpenPopup and self.OpenPopup.UpdateHover then
            self.OpenPopup:UpdateHover(mouse())
        end
        local fi = self._focusedInput
        if fi then fi:_Tick() end
    end))
end

-- ==================== TAB -> GROUPBOX ====================
local function MakeGroupbox(tab, title, side)
    local win = tab.Window
    local x = (side == "left") and tab.LeftX or tab.RightX
    local w = tab.ColW

    local y0 = win._contentY + 10
    for _, g in ipairs(tab.Groupboxes) do
        if g.Side == side then y0 = math.max(y0, g.CursorY + 8 + 12) end
    end

    local gb = setmetatable({}, RetroUI.Groupbox)
    gb.Window, gb.Tab, gb.X, gb.W, gb.Side = win, tab, x, w, side
    gb._y0 = y0
    gb.CursorY = y0 + 10
    gb._title = title

    table.insert(tab.Groupboxes, gb)
    gb:_UpdateBorder()
    return gb
end

function RetroUI.Tab:AddLeftGroupbox(title) return MakeGroupbox(self, title, "left") end
function RetroUI.Tab:AddRightGroupbox(title) return MakeGroupbox(self, title, "right") end

function RetroUI.Groupbox:_UpdateBorder()
    local win, tab = self.Window, self.Tab
    local x, y0, w = self.X, self._y0, self.W
    local h = math.max(20, self.CursorY - y0 + 8)

    if not self._b then
        local function mkline(color)
            local obj = NewDraw("Line", { Color = color, Thickness = 1, ZIndex = 103, Visible = win.Visible and (tab == win.ActiveTab) })
            local e = { obj = obj, dx = 0, dy = 0, dx2 = 0, dy2 = 0, tab = tab, kind = "line" }
            table.insert(win.Elements, e)
            return e
        end
        self._b = {
            top = mkline(DKSHADOW), left = mkline(DKSHADOW),
            right = mkline(HI), bottom = mkline(HI),
            topIn = mkline(HI), leftIn = mkline(HI),
        }
    end

    local function setline(e, x1, y1, x2, y2)
        e.dx, e.dy, e.dx2, e.dy2 = x1, y1, x2, y2
        win:_Place(e)
    end

    setline(self._b.top, x, y0, x + w, y0)
    setline(self._b.left, x, y0, x, y0 + h)
    setline(self._b.right, x + w, y0, x + w, y0 + h)
    setline(self._b.bottom, x, y0 + h, x + w, y0 + h)
    setline(self._b.topIn, x + 1, y0 + 1, x + w, y0 + 1)
    setline(self._b.leftIn, x + 1, y0 + 1, x + 1, y0 + h)

    if not self._labelText then
        local label = " " .. self._title .. " "
        self._labelPatch = win:_Reg(NewDraw("Square", { Filled = true, Color = FACE, Size = Vector2.new(#label * 7, 12), ZIndex = 105 }), x + 6, y0 - 6, tab)
        self._labelText = win:_Reg(NewDraw("Text", { Text = label, Size = 13, Color = TEXT_COL, Center = false, Font = FONT, ZIndex = 106 }), x + 8, y0 - 8, tab)
    end
end

function RetroUI.Groupbox:_Row(h)
    local y = self.CursorY
    self.CursorY = self.CursorY + h
    self:_UpdateBorder()
    return y
end

-- ==================== CONTROLS ====================
function RetroUI.Groupbox:AddLabel(text)
    local win, tab = self.Window, self.Tab
    local y = self:_Row(16)
    local txt = win:_Reg(NewDraw("Text", { Text = text, Size = 13, Color = TEXT_COL, Center = false, Font = FONT, ZIndex = 107 }), self.X + 8, y, tab)
    return setmetatable({ Window = win, Tab = tab, Groupbox = self, _y = y, _rightEdge = self.X + self.W - 8, _txt = txt }, RetroUI.LabelRow)
end

function RetroUI.Groupbox:AddDivider()
    local win, tab = self.Window, self.Tab
    local y = self:_Row(10)
    win:_RegLine(NewDraw("Line", { Color = SHADOW, Thickness = 1, ZIndex = 107 }), self.X + 6, y + 4, self.X + self.W - 6, y + 4, tab)
    win:_RegLine(NewDraw("Line", { Color = HI, Thickness = 1, ZIndex = 107 }), self.X + 6, y + 5, self.X + self.W - 6, y + 5, tab)
    return self
end

function RetroUI.Groupbox:AddToggle(name, opts)
    opts = opts or {}
    local win, tab = self.Window, self.Tab
    local y = self:_Row(20)

    local box = setmetatable({ Window = win, Tab = tab, Groupbox = self, Type = "Toggle", Name = name }, RetroUI.Toggle)
    box.Value = opts.Default or false
    box.Callback = opts.Callback

    win:_Reg(NewDraw("Square", { Filled = true, Color = FIELD, Size = Vector2.new(13, 13), ZIndex = 107 }), self.X + 8, y + 2, tab)
    win:_Bevel(self.X + 8, y + 2, 12, 12, false, tab, 108)
    box._checks = {
        win:_RegLine(NewDraw("Line", { Color = TEXT_COL, Thickness = 2, ZIndex = 109 }), self.X + 11, y + 8, self.X + 13, y + 10, tab),
        win:_RegLine(NewDraw("Line", { Color = TEXT_COL, Thickness = 2, ZIndex = 109 }), self.X + 13, y + 10, self.X + 17, y + 5, tab),
    }
    win:_Reg(NewDraw("Text", { Text = opts.Text or name, Size = 13, Color = TEXT_COL, Center = false, Font = FONT, ZIndex = 107 }), self.X + 26, y + 3, tab)

    box._rx, box._ry, box._rw, box._rh = self.X + 8, y + 2, 13, 13
    box._y, box._rightEdge = y, self.X + self.W - 8
    box._onClick = function(self) self:SetValue(not self.Value) end

    table.insert(win._clickables, box)
    table.insert(win._special, function() box:_SyncVisual() end)
    win.Options[name] = box
    RetroUI.Toggles[name] = box
    box:_SyncVisual()
    return box
end

function RetroUI.Toggle:SetValue(v)
    self.Value = v
    self:_SyncVisual()
    if v then self:_Flash() end
    RetroUI.PlayToggleSound(v)
    if self.Callback then pcall(self.Callback, v) end
end

-- Brief thickness pulse on the checkmark when switched on; a cheap, fast "pop" animation.
function RetroUI.Toggle:_Flash()
    for _, ln in ipairs(self._checks or {}) do
        pcall(function() ln.Thickness = 3.5 end)
    end
    task.delay(0.1, function()
        for _, ln in ipairs(self._checks or {}) do
            pcall(function() ln.Thickness = 2 end)
        end
    end)
end

function RetroUI.Toggle:_SyncVisual()
    local show = (self.Value and (self.Tab == self.Window.ActiveTab) and self.Window.Visible) and true or false
    for _, l in ipairs(self._checks or {}) do
        pcall(function() l.Visible = show end)
    end
end

function RetroUI.Groupbox:AddButton(opts)
    opts = opts or {}
    local win, tab = self.Window, self.Tab
    local y = self:_Row(22)
    local w = self.W - 16

    local btn = setmetatable({ Window = win, Tab = tab, Type = "Button" }, RetroUI.Button)
    btn.Callback = opts.Func or opts.Callback

    win:_Reg(NewDraw("Square", { Filled = true, Color = FACE, Size = Vector2.new(w, 18), ZIndex = 107 }), self.X + 8, y, tab)
    btn._bevel = win:_Bevel(self.X + 9, y + 1, w - 3, 15, true, tab, 108)
    win:_Outline(self.X + 8, y, w, 18, OUTLINE, 109, tab)
    win:_Reg(NewDraw("Text", { Text = opts.Text or "Button", Size = 12, Color = TEXT_COL, Center = true, Font = FONT, ZIndex = 110 }), self.X + 8 + w / 2, y + 3, tab)

    btn._rx, btn._ry, btn._rw, btn._rh = self.X + 8, y, w, 18
    btn._onClick = function(self)
        self:_Press()
        if self.Callback then pcall(self.Callback) end
    end

    table.insert(win._clickables, btn)
    return btn
end

-- brief sunken look so a click feels like a real press
function RetroUI.Button:_Press()
    local b = self._bevel
    if not b then return end
    local function paint(raised)
        local tl = raised and HI or DKSHADOW
        local br = raised and DKSHADOW or HI
        pcall(function()
            b[1].Color, b[2].Color, b[3].Color, b[4].Color = tl, tl, br, br
        end)
    end
    paint(false)
    task.delay(0.12, function() paint(true) end)
end

function RetroUI.Groupbox:AddSlider(name, opts)
    opts = opts or {}
    local win, tab = self.Window, self.Tab
    local y = self:_Row(34)
    local min, max = opts.Min or 0, opts.Max or 100

    local s = setmetatable({ Window = win, Tab = tab, Type = "Slider", Name = name, Groupbox = self }, RetroUI.Slider)
    s.Min, s.Max, s.Rounding, s.Suffix = min, max, opts.Rounding or 0, opts.Suffix or ""
    s.Value = math.clamp(opts.Default or min, min, max)
    s.Callback = opts.Callback

    win:_Reg(NewDraw("Text", { Text = opts.Text or name, Size = 12, Color = TEXT_COL, Center = false, Font = FONT, ZIndex = 107 }), self.X + 8, y, tab)
    s._valtxt = win:_Reg(NewDraw("Text", { Text = "", Size = 12, Color = TEXT_COL, Center = false, Font = FONT, ZIndex = 107 }), self.X + self.W - 50, y, tab)

    local trackX, trackY, trackW, trackH = self.X + 8, y + 18, self.W - 16, 6
    win:_Reg(NewDraw("Square", { Filled = true, Color = FIELD, Size = Vector2.new(trackW, trackH), ZIndex = 107 }), trackX, trackY, tab)
    win:_Bevel(trackX, trackY, trackW - 1, trackH - 1, false, tab, 108)

    -- the thumb is a square plus four bevel lines; all five must move together
    local firstIdx = #win.Elements + 1
    s._thumb = win:_Reg(NewDraw("Square", { Filled = true, Color = FACE, Size = Vector2.new(8, 14), ZIndex = 109 }), trackX, trackY - 4, tab)
    win:_Bevel(trackX, trackY - 4, 7, 13, true, tab, 110)
    s._thumbEls = {}
    for i = firstIdx, #win.Elements do
        local e = win.Elements[i]
        e._bx, e._bx2 = e.dx, e.dx2
        table.insert(s._thumbEls, e)
    end

    s._trackX, s._trackY, s._trackW = trackX, trackY, trackW
    s._rx, s._ry, s._rw, s._rh = trackX, trackY - 4, trackW, 14

    table.insert(win._sliders, s)
    win.Options[name] = s
    s:_Redraw()
    return s
end

function RetroUI.Slider:_Format(v)
    if self.Rounding > 0 then
        local m = 10 ^ self.Rounding
        v = math.floor(v * m + 0.5) / m
    else
        v = math.floor(v + 0.5)
    end
    return tostring(v) .. self.Suffix
end

function RetroUI.Slider:_Redraw()
    local t = (self.Value - self.Min) / math.max(1e-6, (self.Max - self.Min))
    local shift = t * (self._trackW - 8)
    for _, e in ipairs(self._thumbEls) do
        e.dx = e._bx + shift
        if e.kind == "line" then e.dx2 = e._bx2 + shift end
        self.Window:_Place(e)
    end
    pcall(function() self._valtxt.Text = self:_Format(self.Value) end)
end

function RetroUI.Slider:SetValue(v)
    local m = 10 ^ self.Rounding
    v = math.clamp(math.floor(math.clamp(v, self.Min, self.Max) * m + 0.5) / m, self.Min, self.Max)
    if v == self.Value then return end
    self.Value = v
    self:_Redraw()
    if self.Callback then pcall(self.Callback, self.Value) end
end

function RetroUI.Slider:_UpdateFromMouse(mx)
    local t = math.clamp((mx - self.Window.Pos.X - self._trackX - 4) / math.max(1, self._trackW - 8), 0, 1)
    self:SetValue(self.Min + t * (self.Max - self.Min))
end

-- Dropdown. opts.Multi = true makes it multi-select: Value is then a set { [name] = true }
-- and Callback receives that set. opts.Default is a name (single), or a list / set of names (multi).
local function ToSet(v)
    local set = {}
    if type(v) == "table" then
        for k, x in pairs(v) do
            if type(k) == "number" then set[x] = true elseif x then set[k] = true end
        end
    elseif v ~= nil then
        set[v] = true
    end
    return set
end

function RetroUI.Groupbox:AddDropdown(name, opts)
    opts = opts or {}
    local win, tab = self.Window, self.Tab
    local y = self:_Row(34)
    local w = self.W - 16

    local dd = setmetatable({ Window = win, Tab = tab, Type = "Dropdown", Name = name, Groupbox = self }, RetroUI.Dropdown)
    dd.Values = opts.Values or {}
    dd.Multi = opts.Multi == true
    if dd.Multi then
        dd.Value = ToSet(opts.Default)
    else
        dd.Value = opts.Default or dd.Values[1]
    end
    dd.Callback = opts.Callback
    dd.Open = false
    dd._rows = {}
    dd._objs = {}
    dd._rx, dd._ry, dd._rw, dd._rh = self.X + 8, y + 16, w, 18
    dd._listX, dd._listY, dd._listW = self.X + 8, y + 34, w

    win:_Reg(NewDraw("Text", { Text = opts.Text or name, Size = 12, Color = TEXT_COL, Center = false, Font = FONT, ZIndex = 107 }), self.X + 8, y, tab)
    win:_Reg(NewDraw("Square", { Filled = true, Color = FIELD, Size = Vector2.new(w, 18), ZIndex = 107 }), self.X + 8, y + 16, tab)
    win:_Bevel(self.X + 8, y + 16, w - 1, 17, false, tab, 108)
    dd._txt = win:_Reg(NewDraw("Text", { Text = dd:_Label(), Size = 12, Color = TEXT_COL, Center = false, Font = FONT, ZIndex = 109 }), self.X + 12, y + 19, tab)

    -- arrow button with a drawn down-triangle
    local bx, by = self.X + 8 + w - 17, y + 17
    win:_Reg(NewDraw("Square", { Filled = true, Color = FACE, Size = Vector2.new(16, 16), ZIndex = 109 }), bx, by, tab)
    win:_Bevel(bx, by, 15, 15, true, tab, 110)
    win:_RegTri(NewDraw("Triangle", { Filled = true, Color = TEXT_COL, ZIndex = 111 }), { bx + 4, by + 6 }, { bx + 12, by + 6 }, { bx + 8, by + 10 }, tab)

    dd._onClick = function(self) self:Toggle() end

    table.insert(win._clickables, dd)
    win.Options[name] = dd
    return dd
end

function RetroUI.Dropdown:_Label()
    local s
    if self.Multi then
        local picked = {}
        for _, v in ipairs(self.Values) do
            if self.Value[v] then picked[#picked + 1] = tostring(v) end
        end
        s = (#picked > 0) and table.concat(picked, ", ") or "None"
    else
        s = tostring(self.Value)
    end
    local maxChars = math.max(4, math.floor((self._rw - 24) / 7))
    if #s > maxChars then s = s:sub(1, maxChars - 2) .. ".." end
    return s
end

function RetroUI.Dropdown:_IsSelected(v)
    if self.Multi then return self.Value[v] == true end
    return v == self.Value
end

function RetroUI.Dropdown:_PaintRows()
    for _, row in ipairs(self._rows) do
        local sel = self:_IsSelected(row._value)
        pcall(function()
            row._hl.Visible = sel
            row._txt.Color = sel and ACCENT_TXT or TEXT_COL
        end)
    end
end

function RetroUI.Dropdown:Toggle() if self.Open then self:CloseList() else self:OpenList() end end
RetroUI.Dropdown.Close = function(self) self:CloseList() end

function RetroUI.Dropdown:OpenList()
    local win = self.Window
    if win.OpenPopup then win.OpenPopup:Close() end
    self.Open = true
    win.OpenPopup = self

    local rowH = 16
    local n = #self.Values
    local first = #win.Elements + 1
    win:_Reg(NewDraw("Square", { Filled = true, Color = FIELD, Size = Vector2.new(self._listW, n * rowH), ZIndex = 150 }), self._listX, self._listY, self.Tab)
    win:_Outline(self._listX, self._listY, self._listW, n * rowH, OUTLINE, 153, self.Tab)
    for i, v in ipairs(self.Values) do
        local ry = self._listY + (i - 1) * rowH
        local hl = win:_Reg(NewDraw("Square", { Filled = true, Color = ACCENT, Size = Vector2.new(self._listW - 2, rowH), ZIndex = 151 }), self._listX + 1, ry, self.Tab)
        local txt = win:_Reg(NewDraw("Text", { Text = tostring(v), Size = 12, Color = TEXT_COL, Center = false, Font = FONT, ZIndex = 152 }), self._listX + 4, ry + 2, self.Tab)
        local row = { _rx = self._listX, _ry = ry, _rw = self._listW, _rh = rowH, _hl = hl, _txt = txt, _value = v }
        row._onClick = function() self:Select(v) end
        table.insert(self._rows, row)
        table.insert(win._clickables, row)
    end
    self:_PaintRows()
    self._objs = {}
    local elRecords = {}
    for i = first, #win.Elements do
        table.insert(self._objs, win.Elements[i].obj)
        table.insert(elRecords, win.Elements[i])
    end
    win:_SlideInRecords(elRecords, 8, 0.12)
end

function RetroUI.Dropdown:CloseList()
    local win = self.Window
    self.Open = false
    if win.OpenPopup == self then win.OpenPopup = nil end
    for _, row in ipairs(self._rows) do RemoveClickable(win, row) end
    self._rows = {}
    for _, o in ipairs(self._objs) do
        RemoveObj(win, o)
        pcall(function() o:Remove() end)
    end
    self._objs = {}
end

-- Single: sets the value and closes. Multi: toggles the value and keeps the list open.
function RetroUI.Dropdown:Select(v)
    if self.Multi then
        self.Value[v] = (not self.Value[v]) or nil
        pcall(function() self._txt.Text = self:_Label() end)
        self:_PaintRows()
        if self.Callback then pcall(self.Callback, self.Value) end
        return
    end
    self.Value = v
    pcall(function() self._txt.Text = self:_Label() end)
    self:CloseList()
    if self.Callback then pcall(self.Callback, v) end
end

-- Single: v is a value. Multi: v is a list or set of values. Fires Callback.
function RetroUI.Dropdown:SetValue(v)
    if self.Multi then self.Value = ToSet(v) else self.Value = v end
    pcall(function() self._txt.Text = self:_Label() end)
    if self.Open then self:_PaintRows() end
    if self.Callback then pcall(self.Callback, self.Value) end
end

function RetroUI.Dropdown:_HitTest(mm)
    if not self.Open then return false end
    if PointIn(mm.X, mm.Y, self.Window.Pos.X + self._rx, self.Window.Pos.Y + self._ry, self._rw, self._rh) then return true end
    for _, row in ipairs(self._rows) do
        if PointIn(mm.X, mm.Y, self.Window.Pos.X + row._rx, self.Window.Pos.Y + row._ry, row._rw, row._rh) then return true end
    end
    return false
end

-- ==================== TEXT INPUT ====================
-- AddInput("Name", { Text, Default, Placeholder, MaxLength = 100, Numeric = false, Finished = false, Callback })
-- Finished = true fires Callback only when the box commits (Enter or click-away) with a changed value;
-- otherwise it fires on every edit. Escape reverts. Value is always a string; GetNumber() for Numeric boxes.
function RetroUI.Groupbox:AddInput(name, opts)
    opts = opts or {}
    local win, tab = self.Window, self.Tab
    local y = self:_Row(34)
    local w = self.W - 16

    local inp = setmetatable({ Window = win, Tab = tab, Type = "Input", Name = name, Groupbox = self }, RetroUI.Input)
    inp.MaxLength = math.clamp(math.floor(opts.MaxLength or 100), 1, 256)
    inp.Numeric = opts.Numeric == true
    inp.Finished = opts.Finished == true
    inp.Placeholder = tostring(opts.Placeholder or "")
    inp.Callback = opts.Callback
    inp.Value = tostring(opts.Default or ""):sub(1, inp.MaxLength)
    inp.Caret, inp._scroll = #inp.Value, 0
    inp._focused, inp._blinkT0 = false, os.clock()
    inp._lastFired = inp.Value

    win:_Reg(NewDraw("Text", { Text = opts.Text or name, Size = 12, Color = TEXT_COL, Center = false, Font = FONT, ZIndex = 107 }), self.X + 8, y, tab)
    win:_Reg(NewDraw("Square", { Filled = true, Color = FIELD, Size = Vector2.new(w, 18), ZIndex = 107 }), self.X + 8, y + 16, tab)
    win:_Bevel(self.X + 8, y + 16, w - 1, 17, false, tab, 108)
    inp._txt = win:_Reg(NewDraw("Text", { Text = "", Size = 12, Color = TEXT_COL, Center = false, Font = FONT, ZIndex = 109 }), self.X + 13, y + 19, tab)
    inp._cx0 = self.X + 13
    inp._caret = win:_RegLine(NewDraw("Line", { Color = TEXT_COL, Thickness = 1, ZIndex = 110 }), self.X + 13, y + 19, self.X + 13, y + 31, tab)
    inp._caretEl = inp._caret and win.Elements[#win.Elements] or nil

    inp._rx, inp._ry, inp._rw, inp._rh = self.X + 8, y + 16, w, 18
    inp._onClick = function(self) self:Focus() end

    table.insert(win._clickables, inp)
    table.insert(win._special, function() inp:_SyncCaret() end)
    win.Options[name] = inp
    inp:_Redraw()
    return inp
end

function RetroUI.Input:_SyncCaret()
    local win = self.Window
    local show = self._focused and ((os.clock() - self._blinkT0) % 1) < 0.5
        and win.Visible and self.Tab == win.ActiveTab
    if self._caret then pcall(function() self._caret.Visible = show and true or false end) end
end

function RetroUI.Input:_Redraw()
    local win = self.Window
    local innerW = self._rw - 10
    local text, color
    if self.Value == "" and not self._focused then
        self._scroll = 0
        text, color = self.Placeholder, TEXT_OFF
        text = text:sub(1, FitCount(win, text, innerW))
    else
        self.Caret = math.clamp(self.Caret, 0, #self.Value)
        if self._scroll > self.Caret then self._scroll = self.Caret end
        while self._scroll < self.Caret
            and win:_Measure(self.Value:sub(self._scroll + 1, self.Caret)) > innerW do
            self._scroll = self._scroll + 1
        end
        local tail = self.Value:sub(self._scroll + 1)
        text, color = tail:sub(1, FitCount(win, tail, innerW)), TEXT_COL
    end
    pcall(function()
        self._txt.Text = text
        self._txt.Color = color
    end)
    if self._caretEl then
        local cx = self._cx0 + win:_Measure(self.Value:sub(self._scroll + 1, self.Caret))
        self._caretEl.dx, self._caretEl.dx2 = cx, cx
        win:_Place(self._caretEl)
    end
    self:_SyncCaret()
end

function RetroUI.Input:_Fire()
    self._lastFired = self.Value
    if self.Callback then pcall(self.Callback, self.Value) end
end

function RetroUI.Input:_Changed()
    self:_Redraw()
    if not self.Finished then self:_Fire() end
end

function RetroUI.Input:Focus()
    local win = self.Window
    if win._focusedInput == self then return end
    if win._focusedInput then win._focusedInput:Blur(true) end
    local armed = win._armedKeyPicker
    if armed then
        win._armedKeyPicker = nil
        armed:_Refresh()
    end
    win._focusedInput = self
    self._focused = true
    self._origValue = self.Value
    self._lastFired = self.Value
    self._rep = nil
    self._blinkT0 = os.clock()
    self.Caret = #self.Value
    BindSink()
    self:_Redraw()
end

-- commit = true keeps the value (and fires Callback if it changed since the last fire); false reverts to the value at focus.
function RetroUI.Input:Blur(commit)
    if not self._focused then return end
    self._focused = false
    self._rep = nil
    local win = self.Window
    if win._focusedInput == self then win._focusedInput = nil end
    UnbindSink()

    if commit then
        if self.Numeric and self.Value ~= "" and tonumber(self.Value) == nil then
            self.Value = self._origValue
        end
    else
        self.Value = self._origValue
    end
    self.Caret, self._scroll = #self.Value, 0
    self:_Redraw()
    if self.Value ~= self._lastFired then self:_Fire() end
end

function RetroUI.Input:_Insert(s)
    if self.Numeric then s = s:gsub("[^%d%.%-]", "") end
    local room = self.MaxLength - #self.Value
    if room <= 0 or s == "" then return false end
    s = s:sub(1, room)
    self.Value = self.Value:sub(1, self.Caret) .. s .. self.Value:sub(self.Caret + 1)
    self.Caret = self.Caret + #s
    return true
end

function RetroUI.Input:_OnKey(code)
    local KC = Enum.KeyCode
    local ctrl = UIS:IsKeyDown(KC.LeftControl) or UIS:IsKeyDown(KC.RightControl)
    local shift = UIS:IsKeyDown(KC.LeftShift) or UIS:IsKeyDown(KC.RightShift)
    local changed = false

    if code == KC.Backspace then
        if self.Caret > 0 then
            self.Value = self.Value:sub(1, self.Caret - 1) .. self.Value:sub(self.Caret + 1)
            self.Caret = self.Caret - 1
            changed = true
        end
    elseif code == KC.Delete then
        if self.Caret < #self.Value then
            self.Value = self.Value:sub(1, self.Caret) .. self.Value:sub(self.Caret + 2)
            changed = true
        end
    elseif code == KC.Left then
        self.Caret = math.max(0, self.Caret - 1)
    elseif code == KC.Right then
        self.Caret = math.min(#self.Value, self.Caret + 1)
    elseif code == KC.Home then
        self.Caret = 0
    elseif code == KC.End then
        self.Caret = #self.Value
    elseif ctrl then
        if code == KC.V then
            -- needs an executor with getclipboard; silently does nothing without it
            local ok, clip = pcall(function() return getclipboard() end)
            if ok and type(clip) == "string" then
                clip = clip:gsub("[^\32-\126]", "")
                changed = self:_Insert(clip)
            end
        end
    else
        local ch = KeyToChar(code, shift)
        if ch and self.Numeric and not ch:match("[%d%.%-]") then ch = nil end
        if ch then changed = self:_Insert(ch) end
    end

    self._blinkT0 = os.clock()
    if changed then self:_Changed() else self:_Redraw() end
end

function RetroUI.Input:_KeyDown(code)
    local KC = Enum.KeyCode
    if code == KC.Return or code == KC.KeypadEnter then
        self:Blur(true)
        return
    end
    if code == KC.Escape then
        self:Blur(false)
        return
    end
    self:_OnKey(code)
    local ctrl = UIS:IsKeyDown(KC.LeftControl) or UIS:IsKeyDown(KC.RightControl)
    if self._focused and not ctrl and not MODIFIER_KEYS[code] then
        self._rep = { key = code, t = os.clock() + 0.4 }
    elseif not MODIFIER_KEYS[code] then
        self._rep = nil
    end
end

-- Per-frame: caret blink and held-key repeat.
function RetroUI.Input:_Tick()
    local now = os.clock()
    local on = ((now - self._blinkT0) % 1) < 0.5
    if on ~= self._blinkOn then
        self._blinkOn = on
        self:_SyncCaret()
    end
    local rep = self._rep
    if rep then
        if not UIS:IsKeyDown(rep.key) then
            self._rep = nil
        elseif now >= rep.t then
            rep.t = now + 0.035
            self:_OnKey(rep.key)
        end
    end
end

function RetroUI.Input:SetValue(v)
    self.Value = tostring(v == nil and "" or v):sub(1, self.MaxLength)
    self.Caret, self._scroll = #self.Value, 0
    self:_Redraw()
    self:_Fire()
end

function RetroUI.Input:GetNumber()
    return tonumber(self.Value)
end

-- Radio group: AddRadio("Name", { Text = "Title", Values = { "A", "B" }, Default = "A", Callback = fn })
function RetroUI.Groupbox:AddRadio(name, opts)
    opts = opts or {}
    local win, tab = self.Window, self.Tab
    local values = opts.Values or {}

    local rg = setmetatable({ Window = win, Tab = tab, Type = "Radio", Name = name, Groupbox = self }, RetroUI.Radio)
    rg.Values = values
    rg.Value = opts.Default or values[1]
    rg.Callback = opts.Callback
    rg._dots = {}

    if opts.Text then
        local ty = self:_Row(16)
        win:_Reg(NewDraw("Text", { Text = opts.Text, Size = 12, Color = TEXT_COL, Center = false, Font = FONT, ZIndex = 107 }), self.X + 8, ty, tab)
    end

    for _, v in ipairs(values) do
        local y = self:_Row(18)
        local cx, cy = self.X + 14, y + 9
        win:_Reg(NewDraw("Circle", { Filled = true, Color = FIELD, Radius = 6, NumSides = 20, ZIndex = 107 }), cx, cy, tab)
        win:_Reg(NewDraw("Circle", { Filled = false, Color = DKSHADOW, Radius = 6, NumSides = 20, Thickness = 1, ZIndex = 108 }), cx, cy, tab)
        local dot = win:_Reg(NewDraw("Circle", { Filled = true, Color = TEXT_COL, Radius = 3, NumSides = 12, ZIndex = 109 }), cx, cy, tab)
        table.insert(rg._dots, { obj = dot, value = v })
        win:_Reg(NewDraw("Text", { Text = tostring(v), Size = 13, Color = TEXT_COL, Center = false, Font = FONT, ZIndex = 107 }), self.X + 26, y + 2, tab)

        local row = { Tab = tab, _rx = self.X + 8, _ry = y, _rw = self.W - 16, _rh = 18 }
        row._onClick = function() rg:SetValue(v) end
        table.insert(win._clickables, row)
    end

    table.insert(win._special, function() rg:_SyncVisual() end)
    win.Options[name] = rg
    rg:_SyncVisual()
    return rg
end

function RetroUI.Radio:_SyncVisual()
    local active = (self.Tab == self.Window.ActiveTab) and self.Window.Visible
    for _, d in ipairs(self._dots) do
        local show = (active and d.value == self.Value) and true or false
        pcall(function() d.obj.Visible = show end)
    end
end

function RetroUI.Radio:SetValue(v)
    self.Value = v
    self:_SyncVisual()
    if self.Callback then pcall(self.Callback, v) end
end

-- Progress bar with Win95-style blue blocks: AddProgress("Name", { Text = "Loading", Min = 0, Max = 100, Default = 35 })
function RetroUI.Groupbox:AddProgress(name, opts)
    opts = opts or {}
    local win, tab = self.Window, self.Tab
    local y = self:_Row(36)
    local w = self.W - 16

    local p = setmetatable({ Window = win, Tab = tab, Type = "Progress", Name = name, Groupbox = self }, RetroUI.Progress)
    p.Min, p.Max = opts.Min or 0, opts.Max or 100
    p.Value = math.clamp(opts.Default or p.Min, p.Min, p.Max)
    p.Callback = opts.Callback

    win:_Reg(NewDraw("Text", { Text = opts.Text or name, Size = 12, Color = TEXT_COL, Center = false, Font = FONT, ZIndex = 107 }), self.X + 8, y, tab)
    p._valtxt = win:_Reg(NewDraw("Text", { Text = "", Size = 12, Color = TEXT_COL, Center = false, Font = FONT, ZIndex = 107 }), self.X + self.W - 44, y, tab)

    local barX, barY, barH = self.X + 8, y + 16, 18
    win:_Reg(NewDraw("Square", { Filled = true, Color = FIELD, Size = Vector2.new(w, barH), ZIndex = 107 }), barX, barY, tab)
    win:_Bevel(barX, barY, w - 1, barH - 1, false, tab, 108)

    local blockW, gap = 8, 2
    local count = math.max(1, math.floor((w - 6) / (blockW + gap)))
    p._blocks = {}
    for i = 1, count do
        local b = win:_Reg(NewDraw("Square", { Filled = true, Color = ACCENT, Size = Vector2.new(blockW, barH - 6), ZIndex = 109 }), barX + 3 + (i - 1) * (blockW + gap), barY + 3, tab)
        table.insert(p._blocks, b)
    end

    table.insert(win._special, function() p:_SyncVisual() end)
    win.Options[name] = p
    p:_SyncVisual()
    return p
end

function RetroUI.Progress:_Fraction()
    return math.clamp((self.Value - self.Min) / math.max(1e-6, self.Max - self.Min), 0, 1)
end

function RetroUI.Progress:_SyncVisual()
    local active = (self.Tab == self.Window.ActiveTab) and self.Window.Visible
    local filled = math.floor(self:_Fraction() * #self._blocks + 0.5)
    for i, b in ipairs(self._blocks) do
        local show = (active and i <= filled) and true or false
        pcall(function() b.Visible = show end)
    end
    pcall(function() self._valtxt.Text = tostring(math.floor(self:_Fraction() * 100 + 0.5)) .. "%" end)
end

function RetroUI.Progress:SetValue(v)
    self.Value = math.clamp(v, self.Min, self.Max)
    self:_SyncVisual()
    if self.Callback then pcall(self.Callback, self.Value) end
end

-- Row mixin: lets a Label or Toggle chain :AddKeyPicker / :AddColorPicker onto the same row
local function ResolveBind(name)
    if type(name) ~= "string" or name == "" then return nil end
    local ok, v = pcall(function() return Enum.KeyCode[name] end)
    if ok and v then return v end
    ok, v = pcall(function() return Enum.UserInputType[name] end)
    if ok and (v == Enum.UserInputType.MouseButton1 or v == Enum.UserInputType.MouseButton2) then
        return v
    end
    return nil
end

-- KeyPicker modes (right-click the picker to cycle):
--   Toggle: each press flips State; Callback(State) fires on every press.
--   Hold:   State is true while the key is down; Callback(true) on press, Callback(false) on release,
--           on rebind/unbind, and when the game window loses focus.
--   Always: State is permanently true; no callbacks.
-- Read the current state with kp:GetState().
local KEY_MODES = { Toggle = true, Hold = true, Always = true }
local MODE_ORDER = { "Toggle", "Hold", "Always" }

function RetroUI.Row:AddKeyPicker(name, opts)
    opts = opts or {}
    local win, tab = self.Window, self.Tab
    local w = 70
    local x = self._rightEdge - (self._rightUsed or 0) - w
    self._rightUsed = (self._rightUsed or 0) + w + 4

    local kp = setmetatable({ Window = win, Tab = tab, Type = "KeyPicker", Name = name }, RetroUI.KeyPicker)
    kp.Mode = KEY_MODES[opts.Mode] and opts.Mode or "Toggle"
    kp.State = (kp.Mode == "Always")
    kp.Callback = opts.Callback
    kp._bound = nil

    win:_Reg(NewDraw("Square", { Filled = true, Color = FACE, Size = Vector2.new(w, 16), ZIndex = 107 }), x, self._y, tab)
    win:_Bevel(x + 1, self._y + 1, w - 3, 13, true, tab, 108)
    win:_Outline(x, self._y, w, 16, OUTLINE, 109, tab)
    kp._txt = win:_Reg(NewDraw("Text", { Text = "...", Size = 12, Color = TEXT_COL, Center = true, Font = FONT, ZIndex = 110 }), x + w / 2, self._y + 2, tab)

    local defaultBind = ResolveBind(opts.Default)
    if defaultBind then kp:_Bind(defaultBind) else kp:_Refresh() end

    kp._rx, kp._ry, kp._rw, kp._rh = x, self._y, w, 16
    kp._onClick = function(self)
        local window = self.Window
        if window._armedKeyPicker == self then
            window._armedKeyPicker = nil
            self:_Refresh()
        else
            local prev = window._armedKeyPicker
            if prev then prev:_Refresh() end
            window._armedKeyPicker = self
            self:_Refresh(true)
        end
    end

    table.insert(win._clickables, kp)
    win.Options[name] = kp
    return self
end

function RetroUI.KeyPicker:_Name()
    local s = tostring(self._bound)
    return (s:gsub("Enum%.KeyCode%.", ""):gsub("Enum%.UserInputType%.", ""))
end

function RetroUI.KeyPicker:_Refresh(armed)
    local base = armed and "..." or (self._bound and self:_Name() or "...")
    local tag = (self.Mode == "Hold" and "[H]") or (self.Mode == "Always" and "[A]") or ""
    if tag ~= "" then
        local room = 10 - #tag - 1
        if #base > room then base = base:sub(1, room) end
        base = base .. " " .. tag
    end
    pcall(function() self._txt.Text = base end)
end

function RetroUI.KeyPicker:_Press()
    if self.Mode == "Always" then return end
    if self.Mode == "Toggle" then self.State = not self.State else self.State = true end
    if self.Callback then pcall(self.Callback, self.State) end
end

function RetroUI.KeyPicker:_Release()
    if self.Mode ~= "Hold" or not self.State then return end
    self.State = false
    if self.Callback then pcall(self.Callback, false) end
end

function RetroUI.KeyPicker:_Unbind()
    self:_Release()
    self._bound = nil
    local i = table.find(self.Window.KeyBinds, self)
    if i then table.remove(self.Window.KeyBinds, i) end
    self:_Refresh()
end

function RetroUI.KeyPicker:_Bind(bound)
    self:_Release()
    self._bound = bound
    if not table.find(self.Window.KeyBinds, self) then
        table.insert(self.Window.KeyBinds, self)
    end
    self:_Refresh()
end

-- Changing mode resets State (true for Always, false otherwise) and does not fire Callback.
function RetroUI.KeyPicker:SetMode(mode)
    if not KEY_MODES[mode] or mode == self.Mode then return end
    self.Mode = mode
    self.State = (mode == "Always")
    self:_Refresh(self.Window._armedKeyPicker == self)
end

function RetroUI.KeyPicker:CycleMode()
    local idx = table.find(MODE_ORDER, self.Mode) or 1
    self:SetMode(MODE_ORDER[(idx % #MODE_ORDER) + 1])
end

function RetroUI.KeyPicker:GetState()
    return self.Mode == "Always" or self.State == true
end

function RetroUI.Row:AddColorPicker(name, opts)
    opts = opts or {}
    local win, tab = self.Window, self.Tab
    local palette = opts.Palette or {
        Color3.fromRGB(255, 255, 255), Color3.fromRGB(255, 0, 0), Color3.fromRGB(0, 255, 0),
        Color3.fromRGB(0, 128, 255), Color3.fromRGB(255, 255, 0), Color3.fromRGB(255, 0, 255),
        Color3.fromRGB(0, 0, 0),
    }
    local idx = 1
    for i, c in ipairs(palette) do if opts.Default and c == opts.Default then idx = i break end end

    local w, h = 20, 14
    local x = self._rightEdge - (self._rightUsed or 0) - w
    self._rightUsed = (self._rightUsed or 0) + w + 4

    local cp = setmetatable({ Window = win, Tab = tab, Type = "ColorPicker", Name = name }, RetroUI.ColorPicker)
    cp.Palette, cp._idx = palette, idx
    cp.Value = palette[idx]
    cp.Callback = opts.Callback

    cp._swatch = win:_Reg(NewDraw("Square", { Filled = true, Color = cp.Value, Size = Vector2.new(w, h), ZIndex = 108 }), x, self._y, tab)
    win:_Bevel(x, self._y, w - 1, h - 1, true, tab, 109)
    win:_Outline(x - 1, self._y - 1, w + 1, h + 1, OUTLINE, 110, tab)

    cp._rx, cp._ry, cp._rw, cp._rh = x, self._y, w, h
    cp._onClick = function(self)
        self._idx = (self._idx % #self.Palette) + 1
        self.Value = self.Palette[self._idx]
        pcall(function() self._swatch.Color = self.Value end)
        if self.Callback then pcall(self.Callback, self.Value) end
    end

    table.insert(win._clickables, cp)
    win.Options[name] = cp
    return self
end

-- Mixin copy: must run after every RetroUI.Row method above is defined
for _, mixinTarget in ipairs({ RetroUI.Toggle, RetroUI.LabelRow }) do
    for kk, vv in pairs(RetroUI.Row) do
        mixinTarget[kk] = vv
    end
end

-- ==================== LIBRARY-LEVEL API ====================
function RetroUI:OnUnload(fn)
    table.insert(self.UnloadCallbacks, fn)
end

function RetroUI:Unload()
    if self.Unloaded then return end
    self.Unloaded = true
    for _, fn in ipairs(self.UnloadCallbacks) do pcall(fn) end
    for _, win in ipairs(self.Windows) do pcall(win.Unload, win) end
    self.Windows = {}
end

function RetroUI:Notify(text, duration, kind, title)
    local win = self.Windows[1]
    if win then win:Notify(text, duration, kind, title) end
end

return RetroUI
