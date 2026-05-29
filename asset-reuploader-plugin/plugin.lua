-- Asset Reuploader Plugin for Roblox Studio
-- Handles mesh, animation, and sound asset reuploading

local toolbar = plugin:CreateToolbar("Asset Tools")
local window = nil
local assetData = {}
local authToken = nil
local userId = nil

-- Create plugin button
local button = toolbar:CreateButton("Asset Reuploader", "Reupload assets to Roblox", "rbxasset://textures/Cursor.png")

local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")

-- Initialize configuration
local CONFIG = {
    API_BASE = "https://api.roblox.com",
    ASSET_API = "https://apis.roblox.com/asset-upload-service/v1/assets",
    MAX_RETRIES = 3,
    RETRY_DELAY = 2,
    SUPPORTED_TYPES = {
        Mesh = true,
        Animation = true,
        Sound = true,
        Decal = true,
        Texture = true
    }
}

-- Create main GUI window
local function createMainWindow()
    if window then
        window:Destroy()
    end
    
    window = Instance.new("ScreenGui")
    window.Name = "AssetReuploader"
    window.ResetOnSpawn = false
    window.Parent = RunService:IsEdit() and plugin:FindWidget("DockWidget") or game.Players.LocalPlayer:WaitForChild("PlayerGui")
    
    -- Main frame with modern styling
    local mainFrame = Instance.new("Frame")
    mainFrame.Name = "MainFrame"
    mainFrame.Size = UDim2.new(0, 500, 0, 700)
    mainFrame.Position = UDim2.new(0.5, -250, 0.5, -350)
    mainFrame.BackgroundColor3 = Color3.fromRGB(25, 25, 35)
    mainFrame.BorderSizePixel = 0
    mainFrame.Parent = window
    
    -- Add shadow effect
    local shadow = Instance.new("UICorner")
    shadow.CornerRadius = UDim.new(0, 12)
    shadow.Parent = mainFrame
    
    -- Title
    local title = Instance.new("TextLabel")
    title.Name = "Title"
    title.Size = UDim2.new(1, 0, 0, 50)
    title.BackgroundColor3 = Color3.fromRGB(35, 35, 50)
    title.BorderSizePixel = 0
    title.Text = "🎨 Asset Reuploader"
    title.TextColor3 = Color3.fromRGB(255, 255, 255)
    title.TextSize = 24
    title.Font = Enum.Font.GothamBold
    title.Parent = mainFrame
    
    local titleCorner = Instance.new("UICorner")
    titleCorner.CornerRadius = UDim.new(0, 12)
    titleCorner.Parent = title
    
    -- Auth Section
    local authLabel = Instance.new("TextLabel")
    authLabel.Name = "AuthLabel"
    authLabel.Size = UDim2.new(1, -20, 0, 30)
    authLabel.Position = UDim2.new(0, 10, 0, 70)
    authLabel.BackgroundTransparency = 1
    authLabel.Text = "🔐 Authentication"
    authLabel.TextColor3 = Color3.fromRGB(200, 200, 220)
    authLabel.TextSize = 16
    authLabel.Font = Enum.Font.GothamBold
    authLabel.TextXAlignment = Enum.TextXAlignment.Left
    authLabel.Parent = mainFrame
    
    -- Cookie input
    local cookieInput = Instance.new("TextBox")
    cookieInput.Name = "CookieInput"
    cookieInput.Size = UDim2.new(1, -20, 0, 40)
    cookieInput.Position = UDim2.new(0, 10, 0, 105)
    cookieInput.BackgroundColor3 = Color3.fromRGB(45, 45, 65)
    cookieInput.BorderColor3 = Color3.fromRGB(100, 100, 150)
    cookieInput.BorderSizePixel = 1
    cookieInput.Text = "Paste .ROBLOSECURITY cookie here"
    cookieInput.TextColor3 = Color3.fromRGB(180, 180, 200)
    cookieInput.TextSize = 12
    cookieInput.Font = Enum.Font.Gotham
    cookieInput.ClearTextOnFocus = true
    cookieInput.Parent = mainFrame
    
    local cookieCorner = Instance.new("UICorner")
    cookieCorner.CornerRadius = UDim.new(0, 6)
    cookieCorner.Parent = cookieInput
    
    -- Authenticate button
    local authButton = Instance.new("TextButton")
    authButton.Name = "AuthButton"
    authButton.Size = UDim2.new(1, -20, 0, 40)
    authButton.Position = UDim2.new(0, 10, 0, 150)
    authButton.BackgroundColor3 = Color3.fromRGB(0, 150, 200)
    authButton.BorderSizePixel = 0
    authButton.Text = "✓ Authenticate"
    authButton.TextColor3 = Color3.fromRGB(255, 255, 255)
    authButton.TextSize = 14
    authButton.Font = Enum.Font.GothamBold
    authButton.Parent = mainFrame
    
    local authButtonCorner = Instance.new("UICorner")
    authButtonCorner.CornerRadius = UDim.new(0, 6)
    authButtonCorner.Parent = authButton
    
    -- Status label
    local statusLabel = Instance.new("TextLabel")
    statusLabel.Name = "StatusLabel"
    statusLabel.Size = UDim2.new(1, -20, 0, 100)
    statusLabel.Position = UDim2.new(0, 10, 0, 485)
    statusLabel.BackgroundColor3 = Color3.fromRGB(45, 45, 65)
    statusLabel.BorderSizePixel = 0
    statusLabel.Text = "Ready"
    statusLabel.TextColor3 = Color3.fromRGB(100, 200, 100)
    statusLabel.TextSize = 12
    statusLabel.Font = Enum.Font.Gotham
    statusLabel.TextWrapped = true
    statusLabel.TextXAlignment = Enum.TextXAlignment.Left
    statusLabel.TextYAlignment = Enum.TextYAlignment.Top
    statusLabel.Padding = UDim.new(0, 8)
    statusLabel.Parent = mainFrame
    
    local statusCorner = Instance.new("UICorner")
    statusCorner.CornerRadius = UDim.new(0, 6)
    statusCorner.Parent = statusLabel
    
    -- Connect buttons
    authButton.MouseButton1Click:Connect(function()
        local cookie = cookieInput.Text
        if cookie and cookie ~= "" and cookie ~= "Paste .ROBLOSECURITY cookie here" then
            statusLabel.Text = "⏳ Authenticating..."
            authenticateUser(cookie, statusLabel)
        else
            statusLabel.Text = "❌ Please paste a valid cookie"
        end
    end)
    
    return window
end

-- Authenticate with Roblox API
function authenticateUser(cookie, statusLabel)
    local success, result = pcall(function()
        local headers = {
            ["Cookie"] = ".ROBLOSECURITY=" .. cookie,
            ["Content-Type"] = "application/json"
        }
        
        local response = HttpService:RequestAsync({
            Url = CONFIG.API_BASE .. "/user",
            Method = "GET",
            Headers = headers
        })
        
        if response.Success then
            local data = HttpService:JSONDecode(response.Body)
            authToken = cookie
            userId = data.id
            statusLabel.Text = "✓ Authenticated as " .. data.username .. " (ID: " .. userId .. ")"
            return true
        else
            statusLabel.Text = "❌ Authentication failed: " .. response.StatusCode
            return false
        end
    end)
    
    if not success then
        statusLabel.Text = "❌ Error: " .. tostring(result)
    end
end

-- Button click handler
button.Click:Connect(function()
    createMainWindow()
end)

print("Asset Reuploader Plugin loaded successfully!")