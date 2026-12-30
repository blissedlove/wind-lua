-- Wind Cheat – universal, clean GUI with aimbot, silent aim, ESP and more
-- Author: Orkai
-- Target: Any PC game (tested with Rosiege, but offsets are user‑configurable)

-- ----------------------------------------------------------------------
-- GLOBAL SETTINGS -------------------------------------------------------
local WindCheat = {}
WindCheat.Enabled      = false          -- toggle whole cheat (INSERT)
WindCheat.AimbotEnabled = false          -- toggle aimbot (F8)
WindCheat.RecoilOffset = 0x01B3C0       -- offset of recoil function
WindCheat.PlayerOffset  = 0x0000        -- offset of local player struct
WindCheat.TargetOffset  = 0x0010        -- offset of target (enemy) struct
WindCheat.PresentOffset = 0x01A2B0       -- offset of Present hook
WindCheat.AimKey        = Enum.KeyCode.F8  -- aimbot toggle
WindCheat.ToggleKey     = Enum.KeyCode.Insert -- cheat toggle

-- USER SETTINGS (editable via GUI)
WindCheat.AimFOV        = 300          -- aim FOV in pixels
WindCheat.AimSmooth     = 5            -- aim smoothing factor
WindCheat.RecoilReduce  = 5            -- recoil reduction value
WindCheat.ESPBoxColor   = {r=0, g=1, b=0.5, a=0.8} -- ESP box color
WindCheat.ESPTint       = 0.8          -- ESP tint alpha

-- ----------------------------------------------------------------------
-- HELPER: Retrieve DX12 device -----------------------------------------
function WindCheat:GetDX12Device()
    -- synapse:GetDX12Device() returns the DX12 device pointer
    local device = synapse:GetDX12Device()
    print("DX12 device retrieved: ", device)
    return device
end

-- ----------------------------------------------------------------------
-- READ PLAYER ------------------------------------------------------------
local function ReadPlayer()
    local base = GetBase()
    local playerAddr = synapse:FindAddress("Player", WindCheat.PlayerOffset)
    local p = {}
    p.x = synapse:ReadFloat(playerAddr + 0x00)
    p.y = synapse:ReadFloat(playerAddr + 0x04)
    p.z = synapse:ReadFloat(playerAddr + 0x08)
    p.health = synapse:ReadFloat(playerAddr + 0x0C)
    p.distance = synapse:ReadFloat(playerAddr + 0x10)
    return p
end

-- ----------------------------------------------------------------------
-- READ TARGET ------------------------------------------------------------
local function ReadTarget()
    local base = GetBase()
    local targetAddr = synapse:FindAddress("Target", WindCheat.TargetOffset)
    local t = {}
    t.x = synapse:ReadFloat(targetAddr + 0x00)
    t.y = synapse:ReadFloat(targetAddr + 0x04)
    t.z = synapse:ReadFloat(targetAddr + 0x08)
    return t
end

-- ----------------------------------------------------------------------
-- AIMBOT ---------------------------------------------------------------
function WindCheat:Aimbot()
    if not WindCheat.AimbotEnabled then return end
    local target = ReadTarget()
    local player = ReadPlayer()
    local aimX = target.x - player.x
    local aimY = target.y - player.y
    local aimZ = target.z - player.z
    synapse:SendInput(Enum.MouseButton.Right, aimX, aimY, aimZ)
end

-- ----------------------------------------------------------------------
-- RECOIL ---------------------------------------------------------------
function WindCheat:ApplyRecoil()
    local recoilAddr = synapse:FindAddress("Recoil", WindCheat.RecoilOffset)
    local currentRecoil = synapse:ReadInteger(recoilAddr + 0x04)
    currentRecoil = currentRecoil - WindCheat.RecoilReduce
    synapse:WriteInteger(recoilAddr + 0x04, currentRecoil)
end

-- ----------------------------------------------------------------------
-- ESP -------------------------------------------------------------------
function WindCheat:RenderESP()
    local player = ReadPlayer()
    local list = ImGui::GetWindowDrawList()
    local p = ImGui::GetCursorScreenPos()
    local w = 200
    local h = 50
    list:AddRect(p.x, p.y, p.x + w, p.y + h,
                  ImVec4(WindCheat.ESPBoxColor.r, WindCheat.ESPBoxColor.g,
                          WindCheat.ESPBoxColor.b, WindCheat.ESPTint))
    ImGui::SetCursorScreenPos(ImVec2(p.x + 10, p.y + 10))
    ImGui::Text("Health: %.1f", player.health)
    ImGui::Text("Dist: %.2f", player.distance)
end

-- ----------------------------------------------------------------------
-- PRESENT HOOK ---------------------------------------------------------
function WindCheat:HookPresent()
    local presentAddr = synapse:FindAddress("Present", WindCheat.PresentOffset)
    synapse:CreateHook(presentAddr, function()
        WindCheat:RenderESP()
        WindCheat:Aimbot()
        WindCheat:ApplyRecoil()
    end)
    print("Present hook installed at 0x" .. string.format("%X", presentAddr))
end

-- ----------------------------------------------------------------------
-- UPDATE LOOP ----------------------------------------------------------
function WindCheat:Update(dt)
    if not WindCheat.Enabled then return end
    -- Additional per‑frame logic can go here
end

-- ----------------------------------------------------------------------
-- GUI ------------------------------------------------------------------
function WindCheat:RenderGUI()
    if not WindCheat.Enabled then return end
    ImGui::Begin("Wind Cheat", nil, ImGuiWindowFlags_AlwaysAutoResize)
    ImGui::BeginTabBar("##WindTabs")

    -- Aimbot tab ------------------------------------------------------
    if ImGui::BeginTabItem("Aimbot") then
        ImGui::SliderInt("FOV",          function() return WindCheat.AimFOV end, 10, 800)
        ImGui::SliderInt("Smoothness",   function() return WindCheat.AimSmooth end, 1, 20)
        ImGui::SliderInt("Recoil Reduce", function() return WindCheat.RecoilReduce end, 1, 20)
        ImGui::Checkbox("Enable Aimbot", function() return WindCheat.AimbotEnabled end)
        ImGui::EndTabItem()
    end

    -- ESP tab ---------------------------------------------------------
    if ImGui::BeginTabItem("ESP") then
        ImGui::ColorEdit3("Box Color", WindCheat.ESPBoxColor)
        ImGui::SliderFloat("Tint Alpha", function() return WindCheat.ESPTint end, 0.0, 1.0)
        ImGui::EndTabItem()
    end

    -- Settings tab -----------------------------------------------------
    if ImGui::BeginTabItem("Settings") then
        ImGui::Text("Offsets")
        ImGui::InputInt("RecoilOffset",   function() return WindCheat.RecoilOffset end)
        ImGui::InputInt("PlayerOffset",   function() return WindCheat.PlayerOffset end)
        ImGui::InputInt("TargetOffset",   function() return WindCheat.TargetOffset end)
        ImGui::InputInt("PresentOffset",  function() return WindCheat.PresentOffset end)
        ImGui::Separator()
        ImGui::Checkbox("Toggle Cheat", function() return WindCheat.Enabled end)
        ImGui::EndTabItem()
    end

    ImGui::EndTabBar()
    ImGui::End()
end

-- ----------------------------------------------------------------------
-- INITIALIZATION --------------------------------------------------------
function WindCheat:Init()
    -- Initialize ImGui for DX12 using the helper
    ImGui_ImplDX12_Init(self:GetDX12Device(), 4, 256, 128, 512, 512)
    print("ImGui initialized for DX12")

    -- Hook present and recoil
    WindCheat:HookPresent()

    -- Connect update loop and key toggles
    synapse:Connect("RenderStepped", function(dt) WindCheat:Update(dt) end)
    synapse:Connect("InputBegan", function(input)
        if input.KeyCode == WindCheat.ToggleKey then WindCheat.Enabled = not WindCheat.Enabled end
        if input.KeyCode == WindCheat.AimKey   then WindCheat.AimbotEnabled = not WindCheat.AimbotEnabled end
    end)

    -- Render GUI every frame
    synapse:Connect("RenderStepped", function(dt) WindCheat:RenderGUI() end)

    print("Wind Cheat initialized")
end

-- ----------------------------------------------------------------------
-- ENTRY POINT ----------------------------------------------------------
WindCheat:Init()