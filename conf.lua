function love.conf(t)
    t.identity = "super_extinction_event"
    t.version = "11.5"
    t.console = false

    t.window.title = "SUPER EXTINCTION EVENT"
    t.window.width = 768
    t.window.height = 768
    t.window.minwidth = 384
    t.window.minheight = 384
    t.window.resizable = true
    t.window.vsync = 1
    t.window.msaa = 4

    -- Restore saved fullscreen/windowed preference before window creation
    local ok, contents = pcall(function()
        love.filesystem.setIdentity(t.identity)
        return love.filesystem.read("settings.cfg")
    end)
    if ok and type(contents) == "string" and contents:match("fullscreen%s*=%s*true") then
        t.window.fullscreen = true
    end

    t.modules.audio = true
    t.modules.data = true
    t.modules.event = true
    t.modules.font = true
    t.modules.graphics = true
    t.modules.image = true
    t.modules.joystick = true
    t.modules.keyboard = true
    t.modules.math = true
    t.modules.mouse = true
    t.modules.physics = false
    t.modules.sound = true
    t.modules.system = true
    t.modules.thread = false
    t.modules.timer = true
    t.modules.touch = false
    t.modules.video = false
    t.modules.window = true
end
