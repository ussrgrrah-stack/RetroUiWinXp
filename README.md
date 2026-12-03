
# RetroUI

A retro (Win95/98 style) GUI library for Roblox executors, drawn entirely with the `Drawing` API. It never touches the Roblox Instance tree.

Requires an executor with `Drawing`, `loadstring` and `game:HttpGet`.

## 1. Load it

```lua
local RetroUI = loadstring(game:HttpGet("https://raw.githubusercontent.com/ussrgrrah-stack/RetroUiWinXp/refs/heads/main/RetroUI.lua"))()
```

For a script you share with others, replace `refs/heads/main` in the URL with a commit hash so later edits to the library can't break your script.

## 2. Make a window

```lua
local Window = RetroUI:CreateWindow({
    Title = "My Script",
    Position = Vector2.new(180, 60),
    Size = Vector2.new(560, 480),
    Theme = "Classic98",   -- "Classic98" or "Pastel"
    Font = 1,              -- Drawing font number: 0 UI, 1 System, 2 Plex, 3 Monospace
    MenuBar = false,       -- true if you want File/View/Help style menus
    StatusBar = true,      -- the bar at the bottom
})
```

All options are optional. Drag the window by its title bar. The `x` hides it.

## 3. Tabs and groupboxes

A window has tabs. A tab has a left column and a right column. Each column holds groupboxes, and every control lives inside a groupbox.

```lua
local Main = Window:AddTab("Main")
local Left = Main:AddLeftGroupbox("Combat")
local Right = Main:AddRightGroupbox("Visuals")
```

## 4. Controls

Every control takes a **unique name** as its first argument. The name is how you read the control later (see section 5), so two controls must never share one.

### Toggle

```lua
Left:AddToggle("AutoThing", {
    Text = "Auto thing",
    Default = false,
    Callback = function(value) print("Auto thing:", value) end,
})
```

### Slider

```lua
Left:AddSlider("Range", {
    Text = "Range",
    Default = 50, Min = 0, Max = 200,
    Rounding = 0,      -- decimal places
    Suffix = "m",
    Callback = function(value) print(value) end,
})
```

### Button

```lua
Left:AddButton({
    Text = "Do it",
    Func = function() print("clicked") end,
})
```

### Dropdown (single choice)

```lua
Left:AddDropdown("Part", {
    Text = "Hit part",
    Values = { "Head", "Torso" },
    Default = "Head",
    Callback = function(value) print(value) end,
})
```

### Dropdown (multiple choice)

Add `Multi = true`. `Default` is a list of names, and the callback receives a set such as `{ Name = true }`. The list stays open while you tick items.

```lua
Left:AddDropdown("Flags", {
    Text = "Show",
    Values = { "Name", "Distance", "Health" },
    Multi = true,
    Default = { "Name" },
    Callback = function(set)
        print("Name on:", set.Name == true)
    end,
})
```

### Text input

```lua
Left:AddInput("Nickname", {
    Text = "Nickname",
    Default = "",
    Placeholder = "type here",
    MaxLength = 30,        -- up to 256
    Numeric = false,       -- true allows only digits, "." and "-"
    Finished = true,       -- true: callback fires on Enter or click-away; false: on every edit
    Callback = function(text) print(text) end,
})
```

Click the box to type. Enter confirms, Escape cancels and restores the old text. While a box is focused, your typing is captured so it should not move your character.

### Radio group

```lua
Left:AddRadio("Mode", {
    Text = "Mode",
    Values = { "Easy", "Hard" },
    Default = "Easy",
    Callback = function(value) print(value) end,
})
```

### Progress bar

```lua
local Bar = Left:AddProgress("Loading", { Text = "Loading", Min = 0, Max = 100, Default = 35 })
Bar:SetValue(80)
```

### Label and divider

```lua
Left:AddLabel("Just some text")
Left:AddDivider()
```

### Key picker

A key picker goes on a label or toggle row. Click it, then press the key you want to bind. Backspace or Delete clears the bind and Escape cancels.

```lua
Left:AddLabel("Menu key"):AddKeyPicker("MenuKey", {
    Default = "RightShift",
    Mode = "Toggle",
    Callback = function(state) Window:Toggle() end,
})
```

Right-click a key picker to cycle its mode:

| Mode | What it does |
| --- | --- |
| `Toggle` | Each press flips the state. `Callback(state)` fires on every press. |
| `Hold` | State is true while the key is held. `Callback(true)` on press, `Callback(false)` on release. |
| `Always` | State is permanently true. No callbacks. |

Read the current state any time with `Options.MenuKey:GetState()`.

You can also chain a key picker onto a toggle:

```lua
Left:AddToggle("Fly", { Text = "Fly" }):AddKeyPicker("FlyKey", { Default = "F", Mode = "Toggle" })
```

### Color picker

A color picker is a small swatch. Each click cycles to the next color in a palette (it is not a full color wheel). It also chains onto a toggle or label.

```lua
Right:AddToggle("Outline", { Text = "Outline" }):AddColorPicker("OutlineColor", {
    Default = Color3.fromRGB(255, 255, 255),
    Palette = { Color3.fromRGB(255, 255, 255), Color3.fromRGB(255, 0, 0), Color3.fromRGB(0, 128, 255) }, -- optional
    Callback = function(color) print(color) end,
})
```

## 5. Reading and changing values

Every control is stored by its name:

```lua
local Options, Toggles = RetroUI.Options, RetroUI.Toggles

print(Toggles.AutoThing.Value)      -- true / false
print(Options.Range.Value)          -- a number
print(Options.Nickname.Value)       -- a string
print(Options.Part.Value)           -- "Head"
print(Options.Flags.Value.Name)     -- true or nil (multi dropdown)

Options.Range:SetValue(120)         -- changes it and fires its Callback
Toggles.AutoThing:SetValue(true)
```

A toggle's `Default = true` sets the starting state but does **not** fire its `Callback`. Apply the starting value yourself if your code needs it.

## 6. Window extras

```lua
Window:Notify("Hello!", 4, "info", "Title")    -- kinds: "info", "done", "warning", "error"
Window:SetStatus("Ready")                      -- text in the status bar
Window:SetScanlines(true)                      -- optional CRT overlay
Window:Toggle()                                -- show or hide
Window:Loading("Please wait...", 1.5, function() print("done") end)
```

`Notify` is drawn inside the window, so it is not visible while the window is hidden.

### Menu bar

Create the window with `MenuBar = true`, then:

```lua
Window:AddMenu("File", {
    { Text = "Say hi", Func = function() print("hi") end },
    "-",  -- separator
    { Text = "Unload", Func = function() RetroUI:Unload() end },
})
```

## 7. Unloading

```lua
RetroUI:OnUnload(function() print("cleaning up my own stuff") end)  -- runs first
RetroUI:Unload()                                                    -- removes every window and Drawing object
```

## 8. Optional: toggle sounds

The library has no sounds of its own. Set a hook and it is called when a toggle changes:

```lua
RetroUI.SoundHook = function(kind)   -- kind is "ToggleOn" or "ToggleOff"
    -- play your own sound here
end
```

## 9. Full example

```lua
local RetroUI = loadstring(game:HttpGet("https://raw.githubusercontent.com/ussrgrrah-stack/RetroUiWinXp/refs/heads/main/RetroUI.lua"))()
local Options, Toggles = RetroUI.Options, RetroUI.Toggles

local Window = RetroUI:CreateWindow({
    Title = "Demo", Size = Vector2.new(520, 420), Theme = "Classic98", Font = 1,
})

local Main = Window:AddTab("Main")
local Box = Main:AddLeftGroupbox("Stuff")

Box:AddToggle("Foo", { Text = "Foo", Callback = function(v) print("Foo", v) end })
Box:AddSlider("Bar", { Text = "Bar", Default = 10, Min = 0, Max = 100, Callback = print })
Box:AddInput("Name", { Text = "Name", Placeholder = "type here", Finished = true, Callback = print })
Box:AddDropdown("Picks", { Text = "Picks", Values = { "A", "B", "C" }, Multi = true, Default = { "A" } })
Box:AddButton({ Text = "Say hi", Func = function() Window:Notify("hi!", 3, "done") end })

Box:AddLabel("Menu key"):AddKeyPicker("MenuKey", {
    Default = "RightShift", Mode = "Toggle",
    Callback = function() Window:Toggle() end,
})
```

## Notes and limits

- No color wheel, no config saving, and no themes beyond `Pastel` and `Classic98`.
- Text input uses a US keyboard layout for shifted symbols, ignores Caps Lock, and pastes only if your executor provides `getclipboard`.
- Control names must be unique across the whole library, not just per window.
