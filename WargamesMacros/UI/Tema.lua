--[[ Wargames Macros - UI/Tema.lua: colores, letras y piezas de la interfaz.
     Estilo Forever de la comunidad (bronce y dorado sobre oscuro). Si Centinela Forever está cargado,
     los botones usan el botón común FUI.CenSkin y el fondo de roca.
     Creado por Don Arequipa - Líder de la Comunidad Wargames. ]]
local _, ns = ...
local A = ns.A
local T = {}
A.Tema = T

T.WHITE = "Interface\\Buttons\\WHITE8X8"
T.ROCA = "Interface\\AddOns\\Centinela_Forever\\Textures\\UI\\ui-background-rock"
T.c = {
	fondo = { 0.055, 0.047, 0.040 }, panel = { 0.095, 0.080, 0.064 }, panel2 = { 0.13, 0.11, 0.085 },
	borde = { 0.42, 0.32, 0.17 }, bordeSuave = { 0.24, 0.19, 0.12 },
	texto = { 0.93, 0.89, 0.80 }, tenue = { 0.62, 0.57, 0.48 }, oro = { 1, 0.82, 0 },
	rojo = { 0.78, 0.16, 0.10 }, verde = { 0.35, 0.85, 0.35 }, aviso = { 1, 0.35, 0.25 },
	sel = { 0.83, 0.63, 0.09 },
}
function T:C(k) local c = self.c[k] or self.c.texto; return c[1], c[2], c[3] end

function T:Kit()
	local a = _G.Centinela_Forever
	return a and a.ForeverUI and a.ForeverUI.CenSkin and a.ForeverUI or nil
end

function T:Texto(padre, tam, color, fuente)
	local fs = padre:CreateFontString(nil, "OVERLAY")
	fs:SetFont(fuente or "Fonts\\FRIZQT__.TTF", tam or 12)
	fs:SetTextColor(self:C(color or "texto"))
	fs:SetShadowOffset(1, -1)
	fs:SetJustifyH("LEFT")
	return fs
end

function T:Panel(f, fondo, borde, alfa)
	f:SetBackdrop({ bgFile = self.WHITE, edgeFile = self.WHITE, edgeSize = 1, insets = { left = 1, right = 1, top = 1, bottom = 1 } })
	local r, g, b = self:C(fondo or "panel")
	f:SetBackdropColor(r, g, b, alfa or 0.96)
	f:SetBackdropBorderColor(self:C(borde or "bordeSuave"))
end

-- Botón: "rojo" (acción principal) u "oscuro"
function T:Boton(padre, texto, w, h, estilo)
	local b = CreateFrame("Button", nil, padre)
	b:SetWidth(w or 100); b:SetHeight(h or 22)
	local fs = self:Texto(b, 12, "oro")
	fs:SetPoint("CENTER", 0, 0); fs:SetJustifyH("CENTER")
	fs:SetText(texto)
	b:SetFontString(fs)
	b.texto = fs
	local kit = self:Kit()
	if kit then
		kit.CenSkin(b, estilo == "rojo" and "red" or "dark", fs)
		return b
	end
	self:Panel(b, estilo == "rojo" and "rojo" or "panel2", "borde", estilo == "rojo" and 0.85 or 0.95)
	local hl = b:CreateTexture(nil, "HIGHLIGHT")
	hl:SetTexture(self.WHITE); hl:SetAllPoints(); hl:SetVertexColor(1, 0.85, 0.4, 0.12)
	b:SetScript("OnDisable", function(s) s.texto:SetTextColor(0.45, 0.45, 0.45) end)
	b:SetScript("OnEnable", function(s) s.texto:SetTextColor(T:C("oro")) end)
	b:SetScript("OnMouseDown", function(s) if s:IsEnabled() == 1 then s.texto:SetPoint("CENTER", 1, -1) end end)
	b:SetScript("OnMouseUp", function(s) s.texto:SetPoint("CENTER", 0, 0) end)
	return b
end

function T:Ayuda(f, titulo, texto)
	f:HookScript("OnEnter", function(s)
		GameTooltip:SetOwner(s, "ANCHOR_TOP")
		GameTooltip:AddLine(titulo, 1, 0.82, 0)
		if texto then GameTooltip:AddLine(texto, 1, 1, 1, true) end
		GameTooltip:Show()
	end)
	f:HookScript("OnLeave", function() GameTooltip:Hide() end)
end

function T:Caja(padre, w, h)
	local e = CreateFrame("EditBox", nil, padre)
	e:SetWidth(w); e:SetHeight(h or 22)
	e:SetAutoFocus(false)
	e:SetFontObject(ChatFontNormal)
	e:SetTextInsets(6, 6, 0, 0)
	self:Panel(e, "fondo", "borde")
	e:SetScript("OnEscapePressed", e.ClearFocus)
	e:SetScript("OnEnterPressed", e.ClearFocus)
	return e
end

function T:Casilla(padre, tam)
	local c = CreateFrame("CheckButton", nil, padre, "UICheckButtonTemplate")
	c:SetWidth(tam or 20); c:SetHeight(tam or 20)
	return c
end

-- Editor de varias líneas con barra de desplazamiento
local nEditores = 0
function T:Editor(padre)
	nEditores = nEditores + 1
	local marco = CreateFrame("Frame", nil, padre)
	self:Panel(marco, "fondo", "borde")
	local sf = CreateFrame("ScrollFrame", "WargamesMacrosEditor" .. nEditores, marco, "UIPanelScrollFrameTemplate")
	sf:SetPoint("TOPLEFT", 6, -6); sf:SetPoint("BOTTOMRIGHT", -26, 6)
	local e = CreateFrame("EditBox", nil, sf)
	e:SetMultiLine(true); e:SetAutoFocus(false); e:SetMaxLetters(0)
	e:SetFont("Fonts\\ARIALN.TTF", 14)
	e:SetTextColor(self:C("texto"))
	e:SetWidth(300); e:SetHeight(200)
	sf:SetScrollChild(e)
	sf:SetScript("OnSizeChanged", function(s, w) e:SetWidth(w) end)
	e:SetScript("OnCursorChanged", ScrollingEdit_OnCursorChanged)
	e:SetScript("OnUpdate", function(s, el) ScrollingEdit_OnUpdate(s, el, sf) end)
	e:SetScript("OnEscapePressed", e.ClearFocus)
	e:SetScript("OnTextChanged", function(s, user)
		ScrollingEdit_OnTextChanged(s, sf)
		if marco.alCambiar then marco.alCambiar(s, user) end
	end)
	-- pulsar en cualquier sitio del marco pone el cursor en el texto
	local clic = CreateFrame("Button", nil, marco)
	clic:SetAllPoints(sf); clic:SetFrameLevel(sf:GetFrameLevel() - 1 > 0 and sf:GetFrameLevel() - 1 or 0)
	clic:SetScript("OnClick", function() e:SetFocus(); e:SetCursorPosition(#(e:GetText() or "")) end)
	marco.edit, marco.scroll = e, sf
	return marco, e
end
