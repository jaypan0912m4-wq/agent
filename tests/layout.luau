--!nocheck
-- Works out where every HUD element lands on a screen, the way Roblox does for the few classes the HUD uses.
-- Text is measured roughly: a Chinese character is as wide as it is tall, a Latin one about 0.62 of that.
return function(world, gui)
	local items = {}
	local function textWidth(text, size)
		text = string.gsub(text, "<[^>]+>", "")
		local widest = 0
		for _, line in string.split(text, "\n") do
			local width = 0
			for _, code in utf8.codes(line) do
				width += if code > 0x2E80 then size elseif code == 32 then size * 0.28 else size * 0.62
			end
			widest = math.max(widest, width)
		end
		return widest
	end
	local function kid(item, class) return item:FindFirstChildOfClass(class) end
	local function visit(item, px, py, pw, ph, scale, order, seen)
		if not item:IsA("GuiObject") then return end
		seen = seen and item.Visible
		local ui = kid(item, "UIScale")
		local own = scale * (if ui then ui.Scale else 1)
		local w = item.Size.X.Scale * pw * (own / scale) + item.Size.X.Offset * own
		local h = item.Size.Y.Scale * ph * (own / scale) + item.Size.Y.Offset * own
		local pad = kid(item, "UIPadding")
		local function side(name) return if pad and pad.props[name] then pad.props[name].Offset * own else 0 end
		local l, r, t, b = side("PaddingLeft"), side("PaddingRight"), side("PaddingTop"), side("PaddingBottom")
		local list = kid(item, "UIListLayout")
		local auto = item.props.AutomaticSize and item.props.AutomaticSize.Name
		local text = item.props.Text
		local size = if text then item.TextSize * own else 0
		if auto == "X" then w = textWidth(text, size) + l + r end
		if auto == "Y" then
			h = t + b
			for _, c in item:GetChildren() do if c:IsA("GuiObject") and c.Visible then h += c.Size.Y.Offset * own end end
		end
		local x, y = px + item.Position.X.Scale * pw + item.Position.X.Offset * scale - item.AnchorPoint.X * w, py + item.Position.Y.Scale * ph + item.Position.Y.Offset * scale - item.AnchorPoint.Y * h
		local entry = { item = item, x = x, y = y, w = w, h = h, scale = own, seen = seen, order = order }
		if text and text ~= "" then -- where the letters are, not the box around them
			local fits = item.props.TextWrapped or item.props.TextTruncate
			local tw, th = if fits then math.min(textWidth(text, size), w) else textWidth(text, size), math.min(size * 1.2 * #string.split(text, "\n"), h)
			local align = item.props.TextXAlignment and item.props.TextXAlignment.Name
			entry.tx = if align == "Left" then x + l elseif align == "Right" then x + w - r - tw else x + (w - tw) / 2
			entry.ty, entry.tw, entry.th = y + (h - th) / 2, tw, th
		end
		table.insert(items, entry)
		local at = 0
		for i, c in item:GetChildren() do
			if not c:IsA("GuiObject") then continue end
			if list then
				if not c.Visible then continue end
				visit(c, x + l, y + t + at, w - l - r, h - t - b, own, order .. string.format(".%03d", i), seen)
				local last = items[#items]
				for k = #items, 1, -1 do if items[k].item == c then last = items[k] break end end
				if list.props.HorizontalAlignment and list.props.HorizontalAlignment.Name == "Right" then
					local shift = x + w - r - last.w - last.x
					for k = #items, 1, -1 do
						items[k].x += shift
						if items[k].tx then items[k].tx += shift end
						if items[k].item == c then break end
					end
				end
				at += last.h + (if list.props.Padding then list.props.Padding.Offset * own else 0)
			else
				visit(c, x + l, y + t, w - l - r, h - t - b, own, order .. string.format(".%03d", i), seen)
			end
		end
	end
	local size = gui.AbsoluteSize
	local left = if world.notch and size.X < world.viewport.X then world.notch.left else 0
	for i, c in gui:GetChildren() do visit(c, left, 0, size.X, size.Y, 1, string.format("%03d", i), true) end
	return items
end
