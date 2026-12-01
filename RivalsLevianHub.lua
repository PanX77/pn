--========================================================--
--  Levian Hub - template (5 tab, isi toggle)
--  Ganti isi callback `function(state) ... end` sesuai kebutuhan
local UI
do
	local ok, res = pcall(function()
		return loadstring(game:HttpGet("https://levianstore.my.id/LevianUI.lua"))()
	end)
	if ok and res then
		UI = res
	else
		UI = loadstring(readfile("LevianUI.lua"))()
	end
end
if game.GameId ~= 6035872082 then
    return
end

if not game:IsLoaded() then
    game.Loaded:Wait()
end

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local LP = Players.LocalPlay
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local CoreGui = game:GetService("CoreGui")
local SoundService = game:GetService("SoundService")
local TeleportService = game:GetService("TeleportService")
local VirtualInputManager = pcall(function() return game:GetService("VirtualInputManager") end) and game:GetService("VirtualInputManager") or nil

local LocalPlayer = Players.LocalPlayer
if not LocalPlayer then
    Players:GetPropertyChangedSignal("LocalPlayer"):Wait()
    LocalPlayer = Players.LocalPlayer
end

local IsMobile = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
--========================================================--

-- Cara memuat library (pilih salah satu, hapus yang tidak dipakai)
local Library = loadstring(readfile("LevianUI.lua"))()
-- local Library = loadstring(game:HttpGet("https://URL-LevianUI-KAMU/LevianUI.lua"))()

--------------------------------------------------------------
-- Window utama
--------------------------------------------------------------
local Main = Library.CreateMain({
	Title = "Levian Hub",
	Desc = "", -- contoh: " | v1.0"
})

--------------------------------------------------------------
-- Penyimpanan state (supaya mudah dibaca dari fungsi lain)
--------------------------------------------------------------
local State = {}

-- Helper: bikin toggle + simpan nilainya ke State[key]
local function addToggle(section, key, title, desc, default, onChange)
	return section.CreateToggle({
		Title = title,
		Desc = desc, -- boleh nil
		Default = default or false,
	}, function(v)
		State[key] = v
		if onChange then
			onChange(v)
		end
	end)
end

--------------------------------------------------------------
-- TAB 1 : Utama
--------------------------------------------------------------
local Tab1 = Main.CreatePage({ Title = "Utama" })
local S1 = Tab1.CreateSection({ Title = "Fitur Utama" })

addToggle(S1, "utama1", "Fitur Utama 1", "Deskripsi singkat", false, function(v)
	-- TODO: isi fungsi di sini
	print("Fitur Utama 1:", v)
end)
addToggle(S1, "utama2", "Fitur Utama 2", nil, false, function(v)
	-- TODO
	print("Fitur Utama 2:", v)
end)
addToggle(S1, "utama3", "Fitur Utama 3", nil, false, function(v)
	-- TODO
	print("Fitur Utama 3:", v)
end)
addToggle(S1, "utama4", "Fitur Utama 4", nil, false, function(v)
	-- TODO
	print("Fitur Utama 4:", v)
end)

--------------------------------------------------------------
-- TAB 2 : Player
--------------------------------------------------------------
local Tab2 = Main.CreatePage({ Title = "Player" })
local S2 = Tab2.CreateSection({ Title = "Pengaturan Player" })

addToggle(S2, "player1", "Opsi Player 1", "Deskripsi singkat", false, function(v)
	-- TODO
	print("Opsi Player 1:", v)
end)
addToggle(S2, "player2", "Opsi Player 2", nil, false, function(v)
	-- TODO
	print("Opsi Player 2:", v)
end)
addToggle(S2, "player3", "Opsi Player 3", nil, false, function(v)
	-- TODO
	print("Opsi Player 3:", v)
end)
addToggle(S2, "player4", "Opsi Player 4", nil, false, function(v)
	-- TODO
	print("Opsi Player 4:", v)
end)

--------------------------------------------------------------
-- TAB 3 : Visual
--------------------------------------------------------------
local Tab3 = Main.CreatePage({ Title = "Visual" })
local S3 = Tab3.CreateSection({ Title = "Tampilan" })

addToggle(S3, "visual1", "Opsi Visual 1", "Deskripsi singkat", false, function(v)
	-- TODO
	print("Opsi Visual 1:", v)
end)
addToggle(S3, "visual2", "Opsi Visual 2", nil, false, function(v)
	-- TODO
	print("Opsi Visual 2:", v)
end)
addToggle(S3, "visual3", "Opsi Visual 3", nil, false, function(v)
	-- TODO
	print("Opsi Visual 3:", v)
end)
addToggle(S3, "visual4", "Opsi Visual 4", nil, false, function(v)
	-- TODO
	print("Opsi Visual 4:", v)
end)

--------------------------------------------------------------
-- TAB 4 : Misc
--------------------------------------------------------------
local Tab4 = Main.CreatePage({ Title = "Misc" })
local S4 = Tab4.CreateSection({ Title = "Lain-lain" })

addToggle(S4, "misc1", "Opsi Misc 1", "Deskripsi singkat", false, function(v)
	-- TODO
	print("Opsi Misc 1:", v)
end)
addToggle(S4, "misc2", "Opsi Misc 2", nil, false, function(v)
	-- TODO
	print("Opsi Misc 2:", v)
end)
addToggle(S4, "misc3", "Opsi Misc 3", nil, false, function(v)
	-- TODO
	print("Opsi Misc 3:", v)
end)
addToggle(S4, "misc4", "Opsi Misc 4", nil, false, function(v)
	-- TODO
	print("Opsi Misc 4:", v)
end)

--------------------------------------------------------------
-- TAB 5 : Pengaturan
--------------------------------------------------------------
local Tab5 = Main.CreatePage({ Title = "Pengaturan" })
local S5 = Tab5.CreateSection({ Title = "Pengaturan" })

addToggle(S5, "set1", "Pengaturan 1", "Deskripsi singkat", false, function(v)
	-- TODO
	print("Pengaturan 1:", v)
end)
addToggle(S5, "set2", "Pengaturan 2", nil, false, function(v)
	-- TODO
	print("Pengaturan 2:", v)
end)
addToggle(S5, "set3", "Pengaturan 3", nil, false, function(v)
	-- TODO
	print("Pengaturan 3:", v)
end)
addToggle(S5, "set4", "Pengaturan 4", nil, false, function(v)
	-- TODO
	print("Pengaturan 4:", v)
end)

--------------------------------------------------------------
-- Notifikasi saat script selesai dimuat
--------------------------------------------------------------
Library.CreateNoti({
	Title = "Levian Hub",
	Desc = "Script berhasil dimuat.",
	ShowTime = 4,
})
