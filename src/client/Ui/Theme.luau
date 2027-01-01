--!strict
-- Interface colours, fonts and sizes. Panels are toy porcelain on navy rubber, like the models.

local function rgb(hex: number): Color3
	return Color3.fromRGB(math.floor(hex / 65536) % 256, math.floor(hex / 256) % 256, hex % 256)
end

local Theme = {}

Theme.Ink = rgb(0x17283B)
Theme.InkSoft = rgb(0x24394F)
Theme.Slate = rgb(0x36516A)
Theme.Line = rgb(0x4A6883)
Theme.Paper = rgb(0xE6F1E8)
Theme.PaperDim = rgb(0xCFE0D6)
Theme.White = rgb(0xFFFFFF)
Theme.Mint = rgb(0x86D8C2)
Theme.MintDeep = rgb(0x1F7F6C)
Theme.Orange = rgb(0xFF983B)
Theme.OrangeDeep = rgb(0xB85A0C)
Theme.Brass = rgb(0xFFD36A)
Theme.Cyan = rgb(0x68E9FF)
Theme.Violet = rgb(0xBA91FF)
Theme.Danger = rgb(0xFF566F)
Theme.DangerDeep = rgb(0xA92640)
Theme.Muted = rgb(0xA9BCCB)
Theme.Text = rgb(0xF3FAF6)
Theme.TextDark = rgb(0x17283B)

Theme.Bold = Enum.Font.BuilderSansExtraBold
Theme.Medium = Enum.Font.BuilderSansBold
Theme.Body = Enum.Font.BuilderSansMedium

-- Every touch target is at least this large in interface units.
Theme.Touch = 48
Theme.Corner = 12

export type ButtonStyle = { face: Color3, lip: Color3, text: Color3 }
Theme.Buttons = {
	primary = { face = Theme.Orange, lip = Theme.OrangeDeep, text = Theme.TextDark },
	good = { face = Theme.Mint, lip = Theme.MintDeep, text = Theme.TextDark },
	plain = { face = Theme.Slate, lip = Theme.Ink, text = Theme.Text },
	paper = { face = Theme.Paper, lip = rgb(0x9DB6A8), text = Theme.TextDark },
	danger = { face = Theme.Danger, lip = Theme.DangerDeep, text = Theme.TextDark },
	off = { face = rgb(0x3B5064), lip = rgb(0x22374B), text = rgb(0xA9BCCB) },
} :: { [string]: ButtonStyle }

function Theme.list(values: { number }): Color3
	return Color3.fromRGB(values[1], values[2], values[3])
end

return Theme
