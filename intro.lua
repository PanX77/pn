-- Levian Hub Intro v2
local TweenService = game:GetService("TweenService")
local TextService = game:GetService("TextService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")

local function tween(obj, t, props, style, dir)
	local tw = TweenService:Create(obj, TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end

-- Jeda sebelum intro mulai (detik), supaya PC lambat sempat selesai memuat. Ubah ke 0 untuk tanpa jeda.
local START_DELAY = 0
task.wait(START_DELAY)

local RunService = game:GetService("RunService")
local IS_STUDIO = RunService:IsStudio()

-- Tempat GUI: gethui -> CoreGui -> PlayerGui. Di Studio, CoreGui menolak LocalScript,
-- jadi setiap kandidat dicoba dengan benar-benar memasang parent-nya.
local function guiRoots()
	local roots = {}
	for _, get in ipairs({
		function() return gethui() end,
		function() return game:GetService("CoreGui") end,
		function() return Players.LocalPlayer:WaitForChild("PlayerGui") end,
	}) do
		local ok, root = pcall(get)
		if ok and root then table.insert(roots, root) end
	end
	return roots
end

-- hapus intro lama supaya tidak dobel
for _, root in ipairs(guiRoots()) do
	pcall(function()
		local old = root:FindFirstChild("LevianIntro")
		if old then old:Destroy() end
	end)
end

local gui = Instance.new("ScreenGui")
gui.Name = "LevianIntro"
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.DisplayOrder = 999999
pcall(function() gui.ScreenInsets = Enum.ScreenInsets.None end)
for _, root in ipairs(guiRoots()) do
	if pcall(function() gui.Parent = root end) then break end
end

-- jaring pengaman: apa pun yang terjadi, layar intro hilang setelah 15 detik
task.delay(15, function() pcall(function() gui:Destroy() end) end)

local STOP = "LevianIntroStop"
local function wait_(t)
	task.wait(t)
	if not gui.Parent then error(STOP, 0) end -- diganti intro baru / kena batas 15 detik
end


local function play()

local C_LIGHT = Color3.fromRGB(205, 160, 255)
local C_DARK = Color3.fromRGB(135, 65, 245)
local function colorAt(t)
	return C_LIGHT:Lerp(C_DARK, math.clamp(t, 0, 1))
end

-- 1
local bg = Instance.new("Frame")
bg.Size = UDim2.fromScale(1, 1)
bg.BackgroundColor3 = Color3.new(0, 0, 0)
bg.BackgroundTransparency = 1
bg.BorderSizePixel = 0
bg.Active = true
bg.Parent = gui

local edgeVp = bg.AbsoluteSize
if edgeVp.X < 100 or edgeVp.Y < 100 then
	local cam = workspace.CurrentCamera
	edgeVp = (cam and cam.ViewportSize) or Vector2.new(1280, 720)
end
local EDGE = math.floor(math.min(edgeVp.X, edgeVp.Y) * 0.1) -- tebal glow
local EDGE_COLOR = Color3.fromRGB(70, 130, 255)
local edges = {}
local function edge(pos, size, rot)
	local f = Instance.new("Frame")
	f.Position = pos
	f.Size = size
	f.BorderSizePixel = 0
	f.BackgroundColor3 = EDGE_COLOR
	f.BackgroundTransparency = 1
	f.ZIndex = 2
	f.Active = false
	f.Parent = gui
	local g = Instance.new("UIGradient")
	g.Rotation = rot
	g.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.6), -- tepi layar: samar
		NumberSequenceKeypoint.new(1, 1),   -- ke tengah: hilang
	})
	g.Parent = f
	table.insert(edges, f)
end
edge(UDim2.fromOffset(0, 0), UDim2.new(1, 0, 0, EDGE), 90)                       -- atas
edge(UDim2.new(0, 0, 1, -EDGE), UDim2.new(1, 0, 0, EDGE), -90)                   -- bawah
edge(UDim2.fromOffset(0, 0), UDim2.new(0, EDGE, 1, 0), 0)                        -- kiri
edge(UDim2.new(1, -EDGE, 0, 0), UDim2.new(0, EDGE, 1, 0), 180)                   -- kanan

for _, e in ipairs(edges) do
	tween(e, 0.8, {BackgroundTransparency = 0}, Enum.EasingStyle.Sine)
end
tween(bg, 0.8, {BackgroundTransparency = 0})
wait_(0.8)

-- Ukuran layar
local vp = bg.AbsoluteSize
if vp.X < 100 or vp.Y < 100 then
	local cam = workspace.CurrentCamera
	vp = (cam and cam.ViewportSize) or Vector2.new(1280, 720)
end
local center = vp / 2

local SOFT = Enum.EasingStyle.Sine
local INOUT = Enum.EasingDirection.InOut
local FONT = Enum.Font.GothamBold
local LEFT, RIGHT, SUB = "Levian", "Hub", "Free Version"

-- Ukuran logo dan tulisan, dikecilkan bersama kalau layar sempit
local U = math.clamp(math.min(vp.X, vp.Y) / 720, 0.5, 1.5)
local S = 0.85 * U
local textSize = math.min(100, math.floor(66 * U))
local function textWidth(str, size, font)
	return TextService:GetTextSize(str, size, font, Vector2.new(2000, 1000)).X + 4
end
local function totalWidth()
	-- lebar tulisan kiri dan kanan disamakan supaya logo tetap di tengah
	local side = math.max(textWidth(LEFT, textSize, FONT), textWidth(RIGHT, textSize, FONT))
	return 204 * S + 2 * (28 * S + side)
end
local fit = math.min(1, vp.X * 0.92 / totalWidth())
S = S * fit
textSize = math.max(14, math.floor(textSize * fit))

local GSIZE = 640 * S

local group = Instance.new("Frame")
group.BackgroundTransparency = 1
group.AnchorPoint = Vector2.new(0.5, 0.5)
group.Position = UDim2.fromOffset(center.X, center.Y)
group.Size = UDim2.fromOffset(GSIZE, GSIZE)
group.ZIndex = 1
group.Parent = bg

local gscale = Instance.new("UIScale")
gscale.Scale = 1
gscale.Parent = group

local circle = Instance.new("Frame")
circle.AnchorPoint = Vector2.new(0.5, 0.5)
circle.Position = UDim2.fromOffset(GSIZE / 2 - 5 * S, GSIZE / 2 - 10 * S)
circle.Size = UDim2.fromOffset(560 * S, 560 * S)
circle.BackgroundColor3 = Color3.fromRGB(16, 10, 27)
circle.BackgroundTransparency = 1
circle.BorderSizePixel = 0
circle.Parent = group
do
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.5, 0)
	c.Parent = circle
end

local logo = Instance.new("Frame")
logo.BackgroundTransparency = 1
logo.AnchorPoint = Vector2.new(0.5, 0.5)
logo.Position = UDim2.fromOffset(GSIZE / 2, GSIZE / 2)
logo.Size = UDim2.fromOffset(204 * S, 275 * S)
logo.Parent = group

local glowHolder = Instance.new("Frame")
glowHolder.BackgroundTransparency = 1
glowHolder.Size = UDim2.fromScale(1, 1)
glowHolder.Parent = logo

local barHolder = Instance.new("Frame")
barHolder.BackgroundTransparency = 1
barHolder.Size = UDim2.fromScale(1, 1)
barHolder.Parent = logo

local bars, glows = {}, {}
local function bar(cx, cy, w, h, rot)
	local glow = Instance.new("Frame")
	glow.AnchorPoint = Vector2.new(0.5, 0.5)
	glow.Position = UDim2.fromOffset(cx * S, cy * S)
	glow.Size = UDim2.fromOffset((w + 18) * S, (h + 18) * S)
	glow.Rotation = rot or 0
	glow.BorderSizePixel = 0
	glow.BackgroundColor3 = Color3.fromRGB(160, 90, 255)
	glow.BackgroundTransparency = 1
	glow.Parent = glowHolder
	local gc = Instance.new("UICorner")
	gc.CornerRadius = UDim.new(0.5, 0)
	gc.Parent = glow
	table.insert(glows, glow)

	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromOffset(cx * S, cy * S)
	f.Size = UDim2.fromOffset(w * S, h * S)
	f.Rotation = rot or 0
	f.BorderSizePixel = 0
	f.BackgroundColor3 = Color3.new(1, 1, 1)
	f.BackgroundTransparency = 1

	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.5, 0)
	c.Parent = f

	local g = Instance.new("UIGradient")
	g.Rotation = 65
	g.Color = ColorSequence.new(C_LIGHT, C_DARK)
	g.Parent = f

	local st = Instance.new("UIStroke")
	st.Color = Color3.fromRGB(170, 100, 255)
	st.Thickness = math.max(2, 4 * S)
	st.Transparency = 1
	st.Parent = f

	f.Parent = barHolder
	table.insert(bars, {frame = f, stroke = st})
end

bar(13, 92, 26, 185)           -- L: garis tegak kiri
bar(102, 166.5, 204, 26, -2.9) -- garis horizontal
bar(96.5, 162.5, 26, 197)      -- H: tegak tengah
bar(179.5, 186, 26, 178)       -- H: tegak kanan
bar(96.5, 167, 17, 17, 0)      -- titik tengah

local function label(str, size, font, anchor, x, y, c1, c2)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Text = str
	l.Font = font
	l.TextSize = size
	l.TextColor3 = Color3.new(1, 1, 1)
	l.TextTransparency = 1
	l.TextWrapped = false
	l.TextXAlignment = Enum.TextXAlignment.Center
	l.AnchorPoint = Vector2.new(anchor, 0.5)
	l.Size = UDim2.fromOffset(textWidth(str, size, font), math.floor(size * 1.3))
	l.Position = UDim2.fromOffset(x, y)
	l.ZIndex = 3
	l.Parent = bg
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(c1, c2)
	g.Parent = l
	return l
end

local gap = 102 * S + 28 * S -- setengah lebar logo + jarak
local slide = 40 * S
-- mulai sedikit lebih dekat ke logo, lalu bergeser keluar
local left = label(LEFT, textSize, FONT, 1, center.X - gap + slide, center.Y, C_LIGHT, colorAt(0.5))
local right = label(RIGHT, textSize, FONT, 0, center.X + gap - slide, center.Y, colorAt(0.5), C_DARK)
local subSize = math.max(12, math.floor(textSize * 0.36))
local subY = center.Y + 137.5 * S + subSize * 1.2
local sub = label(SUB, subSize, Enum.Font.GothamMedium, 0.5, center.X, subY + 14 * S, Color3.fromRGB(255, 204, 0), Color3.fromRGB(255, 236, 110)) -- kuning cerah

-- 1. logo LH tergambar: tiap batang tumbuh dari ujungnya
local function grow(i, delayTime, dur)
	local f = bars[i].frame
	local pos, size = f.Position, f.Size
	local vertical = size.Y.Offset > size.X.Offset
	if i == 5 then
		f.Size = UDim2.fromOffset(0, 0)
	elseif vertical then -- tumbuh dari atas ke bawah
		f.Size = UDim2.fromOffset(size.X.Offset, size.X.Offset)
		f.Position = UDim2.fromOffset(pos.X.Offset, pos.Y.Offset - (size.Y.Offset - size.X.Offset) / 2)
	else -- garis horizontal: dari kiri ke kanan
		f.Size = UDim2.fromOffset(size.Y.Offset, size.Y.Offset)
		f.Position = UDim2.fromOffset(pos.X.Offset - (size.X.Offset - size.Y.Offset) / 2, pos.Y.Offset)
	end
	task.delay(delayTime, function()
		tween(f, dur, {Position = pos, Size = size}, Enum.EasingStyle.Cubic, INOUT)
		tween(f, 0.3, {BackgroundTransparency = 0}, SOFT, INOUT)
		tween(bars[i].stroke, dur, {Transparency = 0.7}, SOFT, INOUT)
	end)
end
grow(1, 0.0, 0.7)  -- L turun
grow(2, 0.35, 0.7) -- garis mengalir ke kanan
grow(3, 0.6, 0.7)  -- H tengah
grow(4, 0.75, 0.7) -- H kanan
grow(5, 1.25, 0.35) -- titik
wait_(1.4)
for _, g in ipairs(glows) do
	tween(g, 0.8, {BackgroundTransparency = 0.88}, SOFT, INOUT)
end

-- 2. tulisan di kiri, kanan, dan bawah
tween(left, 0.7, {TextTransparency = 0, Position = UDim2.fromOffset(center.X - gap, center.Y)}, Enum.EasingStyle.Cubic)
tween(right, 0.7, {TextTransparency = 0, Position = UDim2.fromOffset(center.X + gap, center.Y)}, Enum.EasingStyle.Cubic)
wait_(0.4)
tween(sub, 0.6, {TextTransparency = 0, Position = UDim2.fromOffset(center.X, subY)}, Enum.EasingStyle.Cubic)
wait_(2)

-- 3. tulisan memudar
for _, l in ipairs({left, right, sub}) do
	tween(l, 0.6, {TextTransparency = 1}, SOFT, INOUT)
end
wait_(0.65)

-- 4. logo pindah ke posisi tombol UI
-- 5
-- Hanya di Studio: tombol tiruan supaya titik pendaratan logo terlihat (game asli tidak terpengaruh)
if IS_STUDIO then
	local pg = Players.LocalPlayer:WaitForChild("PlayerGui")
	if not pg:FindFirstChild("LevianUI Toggle") then
		local t = Instance.new("ScreenGui")
		t.Name = "LevianUI Toggle"
		t.ResetOnSpawn = false
		local b = Instance.new("TextButton")
		b.Size = UDim2.new(0, 40, 0, 40)
		b.Position = UDim2.new(0, 10, 0.4, 0)
		b.BackgroundColor3 = Color3.fromRGB(255, 204, 0) -- warna tombol asli LevianUI
		b.TextColor3 = Color3.new(0, 0, 0)
		b.Font = Enum.Font.GothamBold
		b.Text = "X"
		b.TextSize = 20
		b.Parent = t
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0.5, 0)
		c.Parent = b
		t.Parent = pg
		task.delay(8, function() t:Destroy() end)
	end
end

-- Cari tombol "LevianUI Toggle" yang sebenarnya lalu mendarat tepat di situ
local function findFab()
	for _, root in ipairs(guiRoots()) do
		local ok, btn = pcall(function()
			local g = root:FindFirstChild("LevianUI Toggle")
			return g and g:FindFirstChildWhichIsA("GuiButton")
		end)
		if ok and btn and btn.AbsoluteSize.X > 0 then return btn end
	end
	return nil
end
local t0 = os.clock()
local fab = findFab()
while not fab and os.clock() - t0 < 1.5 do
	wait_(0.1)
	fab = findFab()
end

local fabCenter, fabSize = nil, 40
if fab then
	fabSize = fab.AbsoluteSize.X
	-- dikurangi posisi bg supaya selisih inset / notch ikut terhitung
	fabCenter = fab.AbsolutePosition + fab.AbsoluteSize / 2 - bg.AbsolutePosition
else
	local inset = Vector2.new(0, 36)
	pcall(function() inset = GuiService:GetGuiInset() end)
	fabCenter = Vector2.new(10 + 20, inset.Y + 0.4 * (vp.Y - inset.Y) + 20)
end
local endScale = fabSize / (560 * S) -- lingkaran logo jadi seukuran tombol

local fly = TweenInfo.new(1.0, Enum.EasingStyle.Quart, Enum.EasingDirection.InOut)
TweenService:Create(group, fly, {Position = UDim2.fromOffset(fabCenter.X, fabCenter.Y)}):Play()
TweenService:Create(gscale, fly, {Scale = endScale}):Play()

tween(circle, 0.6, {BackgroundTransparency = 0}, SOFT, Enum.EasingDirection.InOut)
-- latar memudar saat logo terbang, game mulai terlihat
bg.Active = false
tween(bg, 0.9, {BackgroundTransparency = 1}, SOFT, Enum.EasingDirection.InOut)
for _, e in ipairs(edges) do
	tween(e, 0.9, {BackgroundTransparency = 1}, SOFT, Enum.EasingDirection.InOut)
end
for _, g in ipairs(glows) do
	tween(g, 0.4, {BackgroundTransparency = 1}, SOFT)
end
for _, b in ipairs(bars) do
	tween(b.stroke, 0.4, {Transparency = 1}, SOFT)
end

wait_(1.05)

-- 7
local LOGO_FADE_T = 0.45
tween(circle, LOGO_FADE_T, {BackgroundTransparency = 1}, SOFT, Enum.EasingDirection.Out)
for _, b in ipairs(bars) do
	tween(b.frame, LOGO_FADE_T, {BackgroundTransparency = 1}, SOFT, Enum.EasingDirection.Out)
end
wait_(LOGO_FADE_T + 0.05)

end -- play

local ok, err = pcall(play)
pcall(function() gui:Destroy() end)
if not ok and err ~= STOP then
	warn("[LevianIntro] " .. tostring(err))
end
