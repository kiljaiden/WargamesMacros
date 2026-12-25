--[[ Wargames Macros - UI/Ventana.lua: ventana principal.
     Tres columnas: secciones (generales, este personaje, recibidos, otros personajes), lista de macros con
     buscador, y editor sin límite de caracteres con contador, avisos y acciones.
     Creado por Don Arequipa - Líder de la Comunidad Wargames. ]]
local _, ns = ...
local A = ns.A
local T = A.Tema

local ANCHO, ALTO = 980, 580
local FILA_SEC, FILA_MAC = 26, 34
local NSEC, NMAC = 17, 13

local V = {}           -- piezas de la ventana
local secciones = {}   -- lista de la columna izquierda
local macros = {}      -- lista de la columna del medio (ya filtrada)
local sec0, mac0 = 0, 0
local secSel = { tipo = "pj" }
local sel              -- macro elegido
local nuevo            -- creando uno nuevo
local iconoEd          -- icono del editor (ruta)
local sucio

local function Mostrar(f, v) if v then f:Show() else f:Hide() end end

local function ColorClase(clase)
	local c = clase and RAID_CLASS_COLORS and RAID_CLASS_COLORS[clase]
	return c and ("|cff%02x%02x%02x"):format(c.r * 255, c.g * 255, c.b * 255) or "|cffffffff"
end

local function MismaSec(a, b) return a and b and a.tipo == b.tipo and a.clave == b.clave end

-- ---------------------------------------------------------------- datos

local function ConstruirSecciones()
	wipe(secciones)
	local nGen, nPj = GetNumMacros()
	local _, clase = UnitClass("player")
	secciones[#secciones + 1] = { tipo = "gen", texto = "Generales de la cuenta", extra = nGen .. "/" .. A.MAX_GENERALES }
	secciones[#secciones + 1] = { tipo = "pj", texto = ColorClase(clase) .. UnitName("player") .. "|r", extra = nPj .. "/" .. A.MAX_PERSONAJE }
	secciones[#secciones + 1] = { tipo = "rec", texto = "Recibidos", extra = tostring(#A.db.recibidos) }
	local otros = A:OtrosPersonajes()
	secciones[#secciones + 1] = { tipo = "cab", texto = "Otros personajes" }
	if #otros == 0 then secciones[#secciones + 1] = { tipo = "nada", texto = "Entra con tus otros personajes una vez" } end
	local reino
	for _, o in ipairs(otros) do
		if o.p.reino ~= reino then
			reino = o.p.reino
			secciones[#secciones + 1] = { tipo = "reino", texto = reino or "?" }
		end
		local pend = A:NumPendientes(o.clave)
		secciones[#secciones + 1] = { tipo = "otro", clave = o.clave, texto = ColorClase(o.p.clase) .. (o.p.nombre or o.clave) .. "|r",
			extra = (pend > 0 and ("|cffffa020" .. pend .. "*|r ") or "") .. #(o.p.macros or {}) }
	end
end

local function Fuente(s)
	if s.tipo == "gen" or s.tipo == "pj" then return A:Macros(s.tipo) end
	local lista = {}
	if s.tipo == "rec" then
		for k, m in ipairs(A.db.recibidos) do lista[#lista + 1] = { n = m.n, i = m.i, t = m.t, de = m.de, cuando = m.cuando, rec = k } end
	elseif s.tipo == "otro" then
		local p = A.db.personajes[s.clave]
		for _, m in ipairs(p and p.macros or {}) do lista[#lista + 1] = { n = m.n, i = m.i, t = m.t, clave = s.clave, pendiente = m.pendiente } end
	end
	return lista
end

local function ConstruirMacros()
	wipe(macros)
	local filtro = V.busca and A.Trim(V.busca:GetText()):lower() or ""
	for _, m in ipairs(Fuente(secSel)) do
		if filtro == "" or (m.n or ""):lower():find(filtro, 1, true) or (m.t or ""):lower():find(filtro, 1, true) then
			macros[#macros + 1] = m
		end
	end
	table.sort(macros, function(a, b) return (a.n or ""):lower() < (b.n or ""):lower() end)
end

-- ---------------------------------------------------------------- pintado

local function PintarSecciones()
	for k, b in ipairs(V.filasSec) do
		local s = secciones[sec0 + k]
		if s then
			b.s = s
			b.txt:SetText(s.texto)
			b.extra:SetText(s.extra or "")
			local titulo = s.tipo == "cab"
			local sub = s.tipo == "reino" or s.tipo == "nada"
			b.txt:SetFont(titulo and "Fonts\\MORPHEUS.TTF" or "Fonts\\FRIZQT__.TTF", titulo and 14 or (sub and 10 or 12))
			b.txt:SetTextColor(T:C(titulo and "oro" or (sub and "tenue" or "texto")))
			b.txt:SetPoint("LEFT", (s.tipo == "otro") and 16 or 8, 0)
			Mostrar(b.fondoSel, MismaSec(s, secSel))
			b:EnableMouse(s.tipo == "gen" or s.tipo == "pj" or s.tipo == "rec" or s.tipo == "otro")
			b:Show()
		else b:Hide() end
	end
end

local function PintarMacros()
	for k, b in ipairs(V.filasMac) do
		local m = macros[mac0 + k]
		if m then
			b.m = m
			b.ico:SetTexture(m.i or "Interface\\Icons\\INV_Misc_QuestionMark")
			b.txt:SetText(m.n ~= "" and m.n or "(sin nombre)")
			local marcas = {}
			if #(m.t or "") > A.MAX_CUERPO then marcas[#marcas + 1] = "|cffd4a017largo|r" end
			if m.pendiente then marcas[#marcas + 1] = "|cffffa020al entrar|r" end
			if m.roto then marcas[#marcas + 1] = "|cffff5040sin texto|r" end
			if m.de then marcas[#marcas + 1] = "|cff9d9d9dde " .. m.de .. "|r" end
			b.sub:SetText(#marcas > 0 and table.concat(marcas, " · ") or ("|cff9d9d9d" .. #(m.t or "") .. " caracteres|r"))
			Mostrar(b.fondoSel, sel and not nuevo and sel.n == m.n and sel.indice == m.indice and sel.rec == m.rec)
			b:Show()
		else b:Hide() end
	end
	local vacio = #macros == 0
	V.vacio:SetText(vacio and (secSel.tipo == "rec" and "Aún no has aceptado macros de nadie." or "No hay macros aquí.") or "")
end

-- ---------------------------------------------------------------- editor

local function Contador()
	local t = V.edit:GetText() or ""
	local lineas = select(2, t:gsub("\n", "\n")) + 1
	local partes = {}
	local color = "|cff9d9d9d"
	local largo = #t > A.MAX_CUERPO
	partes[1] = #t .. " caracteres · " .. lineas .. " línea" .. (lineas == 1 and "" or "s")
	if largo then
		local n = #A.Largos:Trozos(0, t)
		partes[2] = "|cffd4a017macro largo: " .. n .. " botón" .. (n == 1 and "" or "es") .. " encadenado" .. (n == 1 and "" or "s") .. "|r"
	else
		partes[2] = color .. (A.MAX_CUERPO - #t) .. " para el límite del juego (sin problema si lo pasas)|r"
	end
	local malas = A.LineasLargas(t)
	if #malas > 0 then partes[#partes + 1] = "|cffff5040línea " .. table.concat(malas, ", ") .. " con más de 255: pártela|r" end
	V.contador:SetText(table.concat(partes, "   "))
	local riesgos = A.Riesgos(t)
	if #riesgos > 0 and (secSel.tipo == "rec" or secSel.tipo == "otro") then
		V.aviso:SetText("|cffff5040Ojo:|r este macro ejecuta código (" .. riesgos[1]:sub(1, 40) .. (#riesgos > 1 and ", ..." or "") .. "). Léelo antes de usarlo.")
	else V.aviso:SetText("") end
end

local function Ambito()
	if secSel.tipo == "gen" then return "Macro general (toda la cuenta)" end
	if secSel.tipo == "pj" then return "Macro de " .. UnitName("player") end
	if secSel.tipo == "rec" then return sel and sel.de and ("Recibido de " .. sel.de .. (sel.cuando and date(" el %d/%m %H:%M", sel.cuando) or "")) or "Recibido" end
	if secSel.tipo == "otro" then
		local p = A.db.personajes[secSel.clave]
		return "Macro de " .. (p and p.nombre or "?") .. (p and p.visto and date(" · visto el %d/%m", p.visto) or "") .. " · los cambios se aplican cuando entre"
	end
	return ""
end

local function Botones()
	local t = secSel.tipo
	local propio = t == "gen" or t == "pj"
	local hay = sel ~= nil or nuevo
	for _, b in pairs(V.acc) do b:Hide() end
	local orden
	if nuevo then orden = { "crear", "cancelar" }
	elseif propio then orden = { "guardar", "borrar", "barra", "mover", "compartir", "publicar" }
	elseif t == "otro" then orden = { "guardar", "borrar", "copiarGen", "copiarPj", "compartir" }
	elseif t == "rec" then orden = { "copiarGen", "copiarPj", "compartir", "quitar" } end
	V.acc.guardar.texto:SetText(t == "otro" and "Guardar al entrar" or "Guardar")
	V.acc.borrar.texto:SetText(t == "otro" and "Borrar al entrar" or "Borrar")
	V.acc.mover.texto:SetText(t == "gen" and "A personaje" or "A generales")
	-- los botones caben siempre en el panel: ancho según su texto y, si no caben, se encogen todos a la vez
	local HUECO = 6
	local disponible = (V.der:GetWidth() or 400) - 20
	local lista, total = {}, 0
	for _, k in ipairs(orden or {}) do
		local b = V.acc[k]
		b.texto:SetFont(b.texto:GetFont(), 12)
		local w = math.max(56, math.ceil(b.texto:GetStringWidth()) + 18)
		lista[#lista + 1] = { b = b, w = w }
		total = total + w
	end
	local huecos = HUECO * math.max(0, #lista - 1)
	local factor = (total + huecos > disponible and total > 0) and ((disponible - huecos) / total) or 1
	local x = 0
	for _, e in ipairs(lista) do
		local b = e.b
		if factor < 1 then b.texto:SetFont(b.texto:GetFont(), factor < 0.85 and 10 or 11) end
		local w = math.floor(e.w * factor)
		b:SetWidth(w)
		b:ClearAllPoints(); b:SetPoint("BOTTOMLEFT", V.der, "BOTTOMLEFT", 10 + x, 10)
		x = x + w + HUECO
		b:Show()
		if hay then b:Enable() else b:Disable() end
	end
	-- SetEnabled no existe en 3.3.5
	if t == "rec" then V.nuevo:Disable() else V.nuevo:Enable() end
end

local function CargarEditor(m)
	sel, nuevo = m, false
	V.nombre:SetText(m and m.n or "")
	V.edit:SetText(m and m.t or "")
	iconoEd = m and m.i
	V.icono.tex:SetTexture(iconoEd or "Interface\\Icons\\INV_Misc_QuestionMark")
	V.ambito:SetText(m and Ambito() or "Elige un macro de la lista")
	V.nombre:EnableMouse(m ~= nil); V.edit:EnableMouse(m ~= nil)
	sucio = false; V.sucio:SetText("")
	Contador()
	Botones()
	PintarMacros()
end

local function EmpezarNuevo()
	if secSel.tipo == "rec" then return end
	sel, nuevo = nil, true
	V.nombre:SetText(""); V.edit:SetText("")
	iconoEd = nil
	V.icono.tex:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
	V.ambito:SetText(secSel.tipo == "otro" and ("Nuevo macro para " .. (A.db.personajes[secSel.clave].nombre or "?") .. " (se crea cuando entre)")
		or ("Nuevo " .. (secSel.tipo == "gen" and "macro general" or "macro de personaje")))
	V.nombre:EnableMouse(true); V.edit:EnableMouse(true)
	V.nombre:SetFocus()
	sucio = false; V.sucio:SetText("")
	Contador(); Botones(); PintarMacros()
end

local function ElegirSeccion(s)
	secSel = s
	mac0 = 0
	ConstruirMacros()
	PintarSecciones()
	CargarEditor(nil)
end

-- tras guardar o borrar, volver a elegir el macro por nombre
local function Reelegir(nombre)
	ConstruirSecciones(); ConstruirMacros(); PintarSecciones()
	for _, m in ipairs(macros) do if m.n == nombre then CargarEditor(m); return end end
	CargarEditor(nil)
end

-- ---------------------------------------------------------------- acciones

local Acc = {}

function Acc.guardar()
	local n, t = V.nombre:GetText(), V.edit:GetText()
	if secSel.tipo == "otro" then
		if not sel then return end
		A:Pendiente(secSel.clave, { op = "editar", viejo = sel.n, n = A.Trim(n), i = iconoEd, t = t })
		A:Print("cambio apuntado: se aplicará cuando " .. (A.db.personajes[secSel.clave].nombre or "?") .. " entre.")
		Reelegir(A.Trim(n)); return
	end
	if A:Guardar(sel, n, iconoEd, t) then
		A:Print("«" .. A.Trim(n) .. "» guardado" .. (#t > A.MAX_CUERPO and " como macro largo." or "."))
		Reelegir(A.Trim(n):sub(1, 16))
	end
end

function Acc.crear()
	local n, t = V.nombre:GetText(), V.edit:GetText()
	if secSel.tipo == "otro" then
		if A.Trim(n) == "" then A:Print("el macro necesita un nombre."); return end
		A:Pendiente(secSel.clave, { op = "crear", n = A.Trim(n), i = iconoEd, t = t })
		Reelegir(A.Trim(n)); return
	end
	if A:Guardar(nil, n, iconoEd, t, secSel.tipo) then Reelegir(A.Trim(n):sub(1, 16)) end
end

function Acc.cancelar() CargarEditor(nil) end

function Acc.borrar()
	if not sel then return end
	local m, sec = sel, secSel
	StaticPopupDialogs["WARGAMESMACROS_BORRAR"] = {
		text = "¿Borrar el macro «%s»?", button1 = YES, button2 = NO, timeout = 0, whileDead = 1, hideOnEscape = 1,
		OnAccept = function()
			if sec.tipo == "otro" then A:Pendiente(sec.clave, { op = "borrar", viejo = m.n })
			else A:Borrar(m) end
			Reelegir(nil)
		end,
	}
	StaticPopup_Show("WARGAMESMACROS_BORRAR", m.n)
end

function Acc.barra()
	if sel and sel.indice and not InCombatLockdown() then PickupMacro(sel.indice) end
end

function Acc.mover()
	if not sel or not sel.indice then return end
	local destino = secSel.tipo == "gen" and "pj" or "gen"
	if A:Libres(destino) <= 0 then A:Print("no quedan huecos en el otro lado."); return end
	if InCombatLockdown() then A:Print("no se pueden mover macros en combate."); return end
	local m = sel
	local origen = secSel.tipo
	local copia = { n = m.n, i = m.i, t = m.t }
	-- primero se crea la copia (con su propio macro largo); luego se comprueba que quedó en el lado bueno
	local function Cuenta(amb) local n = 0; for _, x in ipairs(A:Macros(amb)) do if x.n == m.n then n = n + 1 end end; return n end
	local enDestino, enOrigen = Cuenta(destino), Cuenta(origen)
	if not A:Copiar(copia, destino) then A:Print("no se pudo crear la copia: el original no se ha tocado."); return end
	if Cuenta(destino) <= enDestino then
		-- el juego la dejó en el otro lado: se quita la copia para no duplicarla
		if Cuenta(origen) > enOrigen then
			local extra
			for _, x in ipairs(A:Macros(origen)) do if x.n == m.n and x.cuerpo ~= m.cuerpo then extra = x end end
			if not extra then for _, x in ipairs(A:Macros(origen)) do if x.n == m.n then extra = x end end end
			if extra then DeleteMacro(extra.indice) end
		end
		A:Print("el juego no dejó crear la copia en " .. (destino == "gen" and "generales" or "este personaje") .. ": el original no se ha tocado.")
		Reelegir(m.n); return
	end
	-- crear un macro reordena los índices: el original se busca otra vez por nombre y texto antes de borrarlo
	local orig = A:BuscarEn(origen, m.n, m.cuerpo)
	if not orig then A:Print("copia creada, pero no encontré el original para borrarlo: bórralo a mano."); Reelegir(m.n); return end
	orig.largo = m.largo
	if A:Borrar(orig) then
		A:Print("«" .. m.n .. "» movido a " .. (destino == "gen" and "generales." or "este personaje."))
		ElegirSeccion(secciones[destino == "gen" and 1 or 2])
		Reelegir(m.n)
	end
end

function Acc.copiarGen() if sel and A:Copiar(sel, "gen") then A:Print("«" .. sel.n .. "» copiado a generales."); ConstruirSecciones(); PintarSecciones() end end
function Acc.copiarPj() if sel and A:Copiar(sel, "pj") then A:Print("«" .. sel.n .. "» copiado a " .. UnitName("player") .. "."); ConstruirSecciones(); PintarSecciones() end end

function Acc.compartir() A:AbrirCompartir(sel and { sel } or nil) end

function Acc.publicar(boton)
	if not sel then return end
	local m = { n = sel.n, i = sel.i, t = sel.t }
	local menu = {
		{ text = "Publicar «" .. m.n .. "» en...", isTitle = true, notCheckable = true },
		{ text = "Hermandad", notCheckable = true, func = function() A.Compartir:Publicar(m, "GUILD") end },
		{ text = "Grupo", notCheckable = true, func = function() A.Compartir:Publicar(m, "PARTY") end },
		{ text = "Banda", notCheckable = true, func = function() A.Compartir:Publicar(m, "RAID") end },
		{ text = "Decir", notCheckable = true, func = function() A.Compartir:Publicar(m, "SAY") end },
		{ text = "Cancelar", notCheckable = true },
	}
	if not V.menu then V.menu = CreateFrame("Frame", "WargamesMacrosMenu", UIParent, "UIDropDownMenuTemplate") end
	EasyMenu(menu, V.menu, boton, 0, 0, "MENU")
end

function Acc.quitar()
	if sel and sel.rec then
		table.remove(A.db.recibidos, sel.rec)
		Reelegir(nil)
	end
end

-- ---------------------------------------------------------------- construcción

local function Columna(padre, x, w)
	local c = CreateFrame("Frame", nil, padre)
	c:SetPoint("TOPLEFT", x, -58); c:SetPoint("BOTTOMLEFT", x, 34)
	c:SetWidth(w)
	T:Panel(c, "panel", "bordeSuave", 0.9)
	return c
end

local function FilaSel(b)
	local s = b:CreateTexture(nil, "BACKGROUND")
	s:SetTexture(T.WHITE); s:SetAllPoints(); s:SetVertexColor(0.83, 0.63, 0.09, 0.22)
	s:Hide()
	local hl = b:CreateTexture(nil, "HIGHLIGHT")
	hl:SetTexture(T.WHITE); hl:SetAllPoints(); hl:SetVertexColor(1, 0.85, 0.4, 0.08)
	return s
end

local function Crear()
	local f = CreateFrame("Frame", "WargamesMacrosFrame", UIParent)
	f:SetWidth(ANCHO); f:SetHeight(ALTO)
	f:SetFrameStrata("HIGH"); f:SetToplevel(true); f:SetClampedToScreen(true)
	f:EnableMouse(true); f:SetMovable(true); f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", function(s)
		s:StopMovingOrSizing()
		local p, _, rp, x, y = s:GetPoint()
		A.db.pos = { p, rp, x, y }
	end)
	T:Panel(f, "fondo", "borde", 0.97)
	if T:Kit() then
		local roca = f:CreateTexture(nil, "BACKGROUND", nil, 1)
		roca:SetTexture(T.ROCA); roca:SetPoint("TOPLEFT", 1, -1); roca:SetPoint("BOTTOMRIGHT", -1, 1); roca:SetAlpha(0.35)
	end
	f:SetScale(A.db.escala or 1)
	tinsert(UISpecialFrames, "WargamesMacrosFrame")

	-- cabecera
	local logo = f:CreateTexture(nil, "ARTWORK")
	logo:SetTexture("Interface\\AddOns\\WargamesMacros\\Media\\Logo"); logo:SetWidth(34); logo:SetHeight(34); logo:SetPoint("TOPLEFT", 12, -12)
	logo:SetTexCoord(0, 1, 0, 1)
	local tit = T:Texto(f, 22, "oro", "Fonts\\MORPHEUS.TTF"); tit:SetPoint("TOPLEFT", logo, "TOPRIGHT", 10, 2); tit:SetText("Wargames Macros")
	local sub = T:Texto(f, 10, "tenue"); sub:SetPoint("TOPLEFT", tit, "BOTTOMLEFT", 0, -2)
	sub:SetText("Sin límite de caracteres · compartir · macros de tus personajes   " .. A.VERSION)

	local x = T:Boton(f, "X", 24, 24); x:SetPoint("TOPRIGHT", -12, -14); x:SetScript("OnClick", function() f:Hide() end)
	local que = T:Boton(f, "¿Qué es?", 80, 24); que:SetPoint("RIGHT", x, "LEFT", -6, 0)
	que:SetScript("OnClick", function() A:AbrirAcercaDe() end)
	T:Ayuda(que, "¿Qué es Wargames Macros?", "Qué hace el addon y para qué sirve.")
	local ajustes = T:Boton(f, "Ajustes", 80, 24); ajustes:SetPoint("RIGHT", que, "LEFT", -6, 0)
	ajustes:SetScript("OnClick", function() A:AbrirAjustes() end)
	local clasico = T:Boton(f, "Editor clásico", 110, 24); clasico:SetPoint("RIGHT", ajustes, "LEFT", -6, 0)
	clasico:SetScript("OnClick", function() A:EditorClasico() end)
	T:Ayuda(clasico, "Editor clásico", "Abre la ventana de macros de Blizzard. Los macros largos se ven allí como «/click WGML_...»: no los toques desde ella.")
	local importar = T:Boton(f, "Importar", 90, 24); importar:SetPoint("RIGHT", clasico, "LEFT", -6, 0)
	importar:SetScript("OnClick", function() A:AbrirImportar() end)
	T:Ayuda(importar, "Importar", "Pega un texto WGM1^... que te pasó otro jugador.")
	local comp = T:Boton(f, "Compartir macros", 140, 24, "rojo"); comp:SetPoint("RIGHT", importar, "LEFT", -6, 0)
	comp:SetScript("OnClick", function() A:AbrirCompartir() end)
	T:Ayuda(comp, "Compartir macros", "Elige varios macros, escribe el nombre del personaje y pulsa Compartir.")

	-- columna 1: secciones
	local izq = Columna(f, 12, 200)
	V.filasSec = {}
	for k = 1, NSEC do
		local b = CreateFrame("Button", nil, izq)
		b:SetHeight(FILA_SEC); b:SetPoint("TOPLEFT", 4, -4 - (k - 1) * FILA_SEC); b:SetPoint("RIGHT", -4, 0)
		b.fondoSel = FilaSel(b)
		b.txt = T:Texto(b, 12); b.txt:SetPoint("LEFT", 8, 0); b.txt:SetPoint("RIGHT", -40, 0)
		b.extra = T:Texto(b, 11, "tenue"); b.extra:SetPoint("RIGHT", -6, 0); b.extra:SetJustifyH("RIGHT")
		b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		b:SetScript("OnClick", function(s, boton)
			if boton == "RightButton" and s.s.tipo == "otro" then
				local clave = s.s.clave
				StaticPopupDialogs["WARGAMESMACROS_OLVIDAR"] = {
					text = "¿Olvidar la foto de %s? (sus macros en el juego no se tocan)", button1 = YES, button2 = NO,
					timeout = 0, whileDead = 1, hideOnEscape = 1,
					OnAccept = function() A:OlvidarPersonaje(clave); ElegirSeccion(secciones[2]) end,
				}
				StaticPopup_Show("WARGAMESMACROS_OLVIDAR", clave)
				return
			end
			ElegirSeccion(s.s)
		end)
		V.filasSec[k] = b
	end
	izq:EnableMouseWheel(true)
	izq:SetScript("OnMouseWheel", function(_, d)
		sec0 = math.min(math.max(0, #secciones - NSEC), math.max(0, sec0 - d * 3)); PintarSecciones()
	end)
	local pista = T:Texto(izq, 9, "tenue"); pista:SetPoint("BOTTOMLEFT", 8, 6); pista:SetPoint("RIGHT", -6, 0)
	pista:SetText("Clic derecho en un personaje: olvidarlo")

	-- columna 2: macros
	local med = Columna(f, 220, 250)
	V.busca = T:Caja(med, 160, 22); V.busca:SetPoint("TOPLEFT", 6, -6)
	V.busca:SetScript("OnTextChanged", function() mac0 = 0; ConstruirMacros(); PintarMacros() end)
	local lupa = T:Texto(med, 10, "tenue"); lupa:SetPoint("LEFT", V.busca, "LEFT", 8, 0); lupa:SetText("Buscar...")
	V.busca:SetScript("OnEditFocusGained", function() lupa:Hide() end)
	V.busca:SetScript("OnEditFocusLost", function(s) Mostrar(lupa, s:GetText() == "") end)
	V.nuevo = T:Boton(med, "Nuevo", 70, 22, "rojo"); V.nuevo:SetPoint("TOPRIGHT", -6, -6)
	V.nuevo:SetScript("OnClick", EmpezarNuevo)
	V.filasMac = {}
	for k = 1, NMAC do
		local b = CreateFrame("Button", nil, med)
		b:SetHeight(FILA_MAC); b:SetPoint("TOPLEFT", 4, -34 - (k - 1) * FILA_MAC); b:SetPoint("RIGHT", -4, 0)
		b.fondoSel = FilaSel(b)
		b.ico = b:CreateTexture(nil, "ARTWORK"); b.ico:SetWidth(28); b.ico:SetHeight(28); b.ico:SetPoint("LEFT", 3, 0)
		b.ico:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		b.txt = T:Texto(b, 12); b.txt:SetPoint("TOPLEFT", b.ico, "TOPRIGHT", 7, -1); b.txt:SetPoint("RIGHT", -4, 0)
		b.sub = T:Texto(b, 10, "tenue"); b.sub:SetPoint("BOTTOMLEFT", b.ico, "BOTTOMRIGHT", 7, 1); b.sub:SetPoint("RIGHT", -4, 0)
		b:RegisterForDrag("LeftButton")
		b:SetScript("OnDragStart", function(s) if s.m and s.m.indice and not InCombatLockdown() then PickupMacro(s.m.indice) end end)
		b:SetScript("OnClick", function(s) CargarEditor(s.m) end)
		b:SetScript("OnEnter", function(s)
			if not s.m then return end
			GameTooltip:SetOwner(s, "ANCHOR_RIGHT")
			GameTooltip:AddLine(s.m.n, 1, 0.82, 0)
			GameTooltip:AddLine((s.m.t or ""):sub(1, 400), 1, 1, 1, true)
			if s.m.indice then GameTooltip:AddLine("Arrastra a tu barra de acción", 0.6, 0.6, 0.6) end
			GameTooltip:Show()
		end)
		b:SetScript("OnLeave", function() GameTooltip:Hide() end)
		V.filasMac[k] = b
	end
	med:EnableMouseWheel(true)
	med:SetScript("OnMouseWheel", function(_, d)
		mac0 = math.min(math.max(0, #macros - NMAC), math.max(0, mac0 - d * 3)); PintarMacros()
	end)
	V.vacio = T:Texto(med, 11, "tenue"); V.vacio:SetPoint("TOP", 0, -60)

	-- columna 3: editor
	local der = CreateFrame("Frame", nil, f)
	der:SetPoint("TOPLEFT", 480, -58); der:SetPoint("BOTTOMRIGHT", -12, 34)
	T:Panel(der, "panel", "bordeSuave", 0.9)
	V.der = der
	V.icono = CreateFrame("Button", nil, der)
	V.icono:SetWidth(44); V.icono:SetHeight(44); V.icono:SetPoint("TOPLEFT", 10, -10)
	V.icono.tex = V.icono:CreateTexture(nil, "ARTWORK"); V.icono.tex:SetAllPoints(); V.icono.tex:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	V.icono:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	V.icono:SetScript("OnClick", function(s)
		if not (sel or nuevo) then return end
		A.Iconos:Abrir(f, iconoEd, function(ruta)
			iconoEd = ruta; V.icono.tex:SetTexture(ruta); sucio = true; V.sucio:SetText("|cffffa020sin guardar|r")
		end)
	end)
	T:Ayuda(V.icono, "Icono", "Pulsa para elegir el icono. Con #showtooltip el juego pone el del hechizo.")
	local lNombre = T:Texto(der, 10, "tenue"); lNombre:SetPoint("TOPLEFT", V.icono, "TOPRIGHT", 10, 0); lNombre:SetText("Nombre")
	V.nombre = T:Caja(der, 200, 22); V.nombre:SetPoint("TOPLEFT", lNombre, "BOTTOMLEFT", -2, -3); V.nombre:SetMaxLetters(16)
	V.nombre:SetScript("OnTextChanged", function(_, user) if user then sucio = true; V.sucio:SetText("|cffffa020sin guardar|r") end end)
	V.sucio = T:Texto(der, 11); V.sucio:SetPoint("LEFT", V.nombre, "RIGHT", 10, 0)
	V.ambito = T:Texto(der, 10, "tenue"); V.ambito:SetPoint("TOPLEFT", V.icono, "BOTTOMLEFT", 0, -8); V.ambito:SetPoint("RIGHT", -10, 0)
	local marco, edit = T:Editor(der)
	marco:SetPoint("TOPLEFT", V.ambito, "BOTTOMLEFT", 0, -6); marco:SetPoint("BOTTOMRIGHT", -10, 82)
	V.edit = edit
	marco.alCambiar = function(_, user)
		if user then sucio = true; V.sucio:SetText("|cffffa020sin guardar|r") end
		Contador()
	end
	V.contador = T:Texto(der, 10); V.contador:SetPoint("TOPLEFT", marco, "BOTTOMLEFT", 2, -6); V.contador:SetPoint("RIGHT", -10, 0)
	V.aviso = T:Texto(der, 10); V.aviso:SetPoint("TOPLEFT", V.contador, "BOTTOMLEFT", 0, -4); V.aviso:SetPoint("RIGHT", -10, 0)
	local pista2 = T:Texto(der, 9, "tenue"); pista2:SetPoint("TOPLEFT", V.aviso, "BOTTOMLEFT", 0, -2)
	pista2:SetText("Mayús+clic en un hechizo u objeto lo escribe aquí.")

	V.acc = {}
	local defs = {
		{ "guardar", "Guardar", 92, "rojo" }, { "crear", "Crear", 92, "rojo" }, { "cancelar", "Cancelar", 80 },
		{ "borrar", "Borrar", 70 }, { "barra", "A la barra", 80 }, { "mover", "A generales", 92 },
		{ "compartir", "Compartir", 80 }, { "publicar", "Al chat", 66 },
		{ "copiarGen", "Copiar a generales", 128 }, { "copiarPj", "Copiar a " .. UnitName("player"), 120 },
		{ "quitar", "Quitar", 66 },
	}
	for _, d in ipairs(defs) do
		local b = T:Boton(der, d[2], d[3], 24, d[4])
		b:SetScript("OnClick", function(s) Acc[d[1]](s) end)
		V.acc[d[1]] = b
	end
	T:Ayuda(V.acc.barra, "A la barra", "Coge el macro con el ratón para soltarlo en tu barra (también puedes arrastrarlo desde la lista).")
	T:Ayuda(V.acc.publicar, "Al chat", "Escribe [Macro WGM: nombre] en el chat. Quien tenga el addon lo pulsa y lo recibe.")

	-- pie
	local pie = T:Texto(f, 10, "tenue"); pie:SetPoint("BOTTOMLEFT", 14, 12); pie:SetText(A.DEDICATORIA)
	V.pie = T:Texto(f, 10, "tenue"); V.pie:SetPoint("BOTTOMRIGHT", -14, 12); V.pie:SetJustifyH("RIGHT")

	f:SetScript("OnShow", function()
		ConstruirSecciones(); ConstruirMacros(); PintarSecciones(); PintarMacros()
		local n = #A.Compartir:Conocidos()
		V.pie:SetText(n > 0 and (n .. " jugador" .. (n == 1 and "" or "es") .. " con el addon a la vista") or "")
	end)
	f:SetScript("OnHide", function() if A.Iconos.f then A.Iconos.f:Hide() end end)
	V.f = f
	f:Hide()
end

-- Mayús+clic en hechizos y objetos: escribe su nombre en el editor
local function EngancharEnlaces()
	local orig = ChatEdit_InsertLink
	ChatEdit_InsertLink = function(texto, ...)
		if texto and V.edit and V.f:IsShown() and (V.edit:HasFocus() or V.nombre:HasFocus()) then
			local nombre = texto:match("|h%[(.-)%]|h") or texto
			local caja = V.nombre:HasFocus() and V.nombre or V.edit
			if caja == V.edit and texto:find("|Hitem:") and (V.edit:GetText() or "") == "" then nombre = "/use " .. nombre end
			caja:Insert(nombre)
			return true
		end
		return orig(texto, ...)
	end
end

-- ---------------------------------------------------------------- API

function A:Abrir(seccion)
	if not V.f then Crear(); EngancharEnlaces() end
	local f = V.f
	f:ClearAllPoints()
	if A.db.pos then f:SetPoint(A.db.pos[1], UIParent, A.db.pos[2], A.db.pos[3], A.db.pos[4]) else f:SetPoint("CENTER") end
	f:Show()
	if not A.db.vistoAcercaDe then A:AbrirAcercaDe() end
	ConstruirSecciones()
	local objetivo = seccion or secSel
	for _, s in ipairs(secciones) do if MismaSec(s, objetivo) then ElegirSeccion(s); return end end
	ElegirSeccion(secciones[2])
end

function A:Cerrar() if V.f then V.f:Hide() end end

function A:Refrescar()
	if not (V.f and V.f:IsShown()) then return end
	ConstruirSecciones()
	-- la sección elegida puede haber desaparecido (personaje olvidado)
	local esta
	for _, s in ipairs(secciones) do if MismaSec(s, secSel) then esta = s end end
	if not esta then ElegirSeccion(secciones[2]); return end
	secSel = esta
	ConstruirMacros(); PintarSecciones(); PintarMacros()
	if not sucio and sel and not nuevo then
		for _, m in ipairs(macros) do if m.n == sel.n then sel = m; return end end
	end
end

-- Abre la ventana en «Recibidos» con un macro elegido
function A:VerRecibido(nombre)
	A:Abrir({ tipo = "rec" })
	for _, m in ipairs(macros) do if m.n == nombre then CargarEditor(m); return end end
end

-- Lista de todo lo que se puede compartir, por secciones (para la ventana de compartir)
function A:TodoCompartible()
	local grupos = {
		{ titulo = "Generales de la cuenta", lista = A:Macros("gen") },
		{ titulo = UnitName("player"), lista = A:Macros("pj") },
	}
	if #A.db.recibidos > 0 then grupos[#grupos + 1] = { titulo = "Recibidos", lista = A.db.recibidos } end
	for _, o in ipairs(A:OtrosPersonajes()) do
		if o.p.macros and #o.p.macros > 0 then grupos[#grupos + 1] = { titulo = o.p.nombre or o.clave, lista = o.p.macros } end
	end
	return grupos
end
