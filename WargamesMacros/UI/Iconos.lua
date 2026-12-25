--[[ Wargames Macros - UI/Iconos.lua: selector de iconos con buscador.
     Creado por Don Arequipa - Líder de la Comunidad Wargames. ]]
local _, ns = ...
local A = ns.A
local T = A.Tema
local I = {}
A.Iconos = I

local COLS, FILAS, TAM = 10, 7, 36
local lista, fila0 = {}, 0

local function Filtrar(texto)
	wipe(lista)
	texto = A.Trim(texto or ""):lower()
	for i = 1, GetNumMacroIcons() do
		local t = GetMacroIconInfo(i)
		if t and (texto == "" or t:lower():find(texto, 1, true)) then lista[#lista + 1] = { i = i, t = t } end
	end
	fila0 = 0
end

function I:Pintar()
	local f = self.f
	for k, b in ipairs(f.botones) do
		local e = lista[fila0 * COLS + k]
		if e then
			b.tex:SetTexture(e.t); b.e = e; b:Show()
			if f.actual and e.t:lower() == f.actual:lower() then b.marca:Show() else b.marca:Hide() end
		else b:Hide() end
	end
	local total = math.max(1, math.ceil(#lista / COLS) - FILAS + 1)
	f.pag:SetText(("%d iconos · fila %d de %d"):format(#lista, fila0 + 1, total))
end

function I:Crear()
	local f = CreateFrame("Frame", "WargamesMacrosIconos", UIParent)
	f:SetWidth(COLS * (TAM + 4) + 24); f:SetHeight(FILAS * (TAM + 4) + 92)
	f:SetFrameStrata("DIALOG"); f:SetToplevel(true); f:EnableMouse(true); f:SetClampedToScreen(true)
	T:Panel(f, "fondo", "borde", 0.98)
	local tit = T:Texto(f, 14, "oro", "Fonts\\MORPHEUS.TTF"); tit:SetPoint("TOPLEFT", 12, -10); tit:SetText("Elige un icono")
	local x = T:Boton(f, "X", 22, 22); x:SetPoint("TOPRIGHT", -8, -8); x:SetScript("OnClick", function() f:Hide() end)
	local busca = T:Caja(f, 180, 20); busca:SetPoint("TOPLEFT", 12, -34)
	local lupa = T:Texto(f, 11, "tenue"); lupa:SetPoint("LEFT", busca, "RIGHT", 8, 0); lupa:SetText("buscar por nombre (ej. frost, sword)")
	busca:SetScript("OnTextChanged", function(s) Filtrar(s:GetText()); I:Pintar() end)
	f.busca = busca
	f.botones = {}
	for k = 1, COLS * FILAS do
		local b = CreateFrame("Button", nil, f)
		b:SetWidth(TAM); b:SetHeight(TAM)
		local fila, col = math.floor((k - 1) / COLS), (k - 1) % COLS
		b:SetPoint("TOPLEFT", 12 + col * (TAM + 4), -62 - fila * (TAM + 4))
		b.tex = b:CreateTexture(nil, "ARTWORK"); b.tex:SetAllPoints(); b.tex:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
		b.marca = b:CreateTexture(nil, "OVERLAY"); b.marca:SetTexture("Interface\\Buttons\\CheckButtonHilight")
		b.marca:SetAllPoints(); b.marca:SetBlendMode("ADD"); b.marca:Hide()
		b:SetScript("OnClick", function(s)
			if f.alElegir then f.alElegir(s.e.t, s.e.i) end
			f:Hide()
		end)
		f.botones[k] = b
	end
	f:EnableMouseWheel(true)
	f:SetScript("OnMouseWheel", function(_, d)
		local max = math.max(0, math.ceil(#lista / COLS) - FILAS)
		fila0 = math.min(max, math.max(0, fila0 - d * 2))
		I:Pintar()
	end)
	f.pag = T:Texto(f, 11, "tenue"); f.pag:SetPoint("BOTTOMLEFT", 12, 10)
	local hint = T:Texto(f, 11, "tenue"); hint:SetPoint("BOTTOMRIGHT", -12, 10); hint:SetText("rueda del ratón para bajar")
	tinsert(UISpecialFrames, "WargamesMacrosIconos")
	self.f = f
end

function I:Abrir(ancla, actual, alElegir)
	if not self.f then self:Crear() end
	local f = self.f
	f.actual, f.alElegir = actual, alElegir
	f:ClearAllPoints(); f:SetPoint("TOPLEFT", ancla, "TOPRIGHT", 6, 0)
	f.busca:SetText("")
	Filtrar("")
	self:Pintar()
	f:Show()
end
