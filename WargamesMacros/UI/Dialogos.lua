--[[ Wargames Macros - UI/Dialogos.lua
     · Compartir: casillas para elegir los macros, nombre del personaje y «Compartir» (o grupo, banda, hermandad
       o exportar como texto).
     · Revisar: lo que llega de otro jugador (o de un texto importado) se revisa antes: casillas, vista del texto
       editable y aviso si ejecuta código. Nada se instala solo.
     · Importar, Exportar y Ajustes.
     Creado por Don Arequipa - Líder de la Comunidad Wargames. ]]
local _, ns = ...
local A = ns.A
local T = A.Tema

-- (1.0.3) letra de todas las ventanas (UI/Letra.lua): WargamesMacrosDB.letra = { font, letra }
A.Letra = ns.Letra
A.Letra.escalaPropia = { leer = function() return A.db and A.db.escala or 1 end, poner = function(v) A.db.escala = v; if WargamesMacrosFrame then WargamesMacrosFrame:SetScale(v) end end }
A.Letra:Init(function()
	if not A.db then return nil end
	A.db.letra = A.db.letra or {}
	return A.db.letra
end)
for _, n in ipairs({ "WargamesMacrosAcercaDe", "WargamesMacrosAjustes", "WargamesMacrosCompartir", "WargamesMacrosExportar", "WargamesMacrosFrame", "WargamesMacrosIconos", "WargamesMacrosImportar", "WargamesMacrosMenu", "WargamesMacrosRevisar" }) do A.Letra:Add(n) end

local function Ventanita(nombre, w, h, titulo)
	local f = CreateFrame("Frame", nombre, UIParent)
	f:SetWidth(w); f:SetHeight(h); f:SetPoint("CENTER")
	f:SetFrameStrata("DIALOG"); f:SetToplevel(true); f:SetClampedToScreen(true)
	f:EnableMouse(true); f:SetMovable(true); f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
	T:Panel(f, "fondo", "borde", 0.98)
	f.titulo = T:Texto(f, 17, "oro", "Fonts\\MORPHEUS.TTF"); f.titulo:SetPoint("TOPLEFT", 14, -12); f.titulo:SetText(titulo)
	local x = T:Boton(f, "X", 22, 22); x:SetPoint("TOPRIGHT", -10, -10); x:SetScript("OnClick", function() f:Hide() end)
	f.cerrar = x
	tinsert(UISpecialFrames, nombre)
	f:Hide()
	return f
end

-- Lista con casillas y desplazamiento. filas = { { cab = "título" } | { m = macro } }
local function ListaCasillas(padre, nFilas, alto)
	local L = CreateFrame("Frame", nil, padre)
	T:Panel(L, "panel", "bordeSuave", 0.9)
	L.filas, L.datos, L.marcados, L.desde = {}, {}, {}, 0
	for k = 1, nFilas do
		local b = CreateFrame("Button", nil, L)
		b:SetHeight(alto); b:SetPoint("TOPLEFT", 4, -4 - (k - 1) * alto); b:SetPoint("RIGHT", -4, 0)
		local hl = b:CreateTexture(nil, "HIGHLIGHT"); hl:SetTexture(T.WHITE); hl:SetAllPoints(); hl:SetVertexColor(1, 0.85, 0.4, 0.08)
		b.sel = b:CreateTexture(nil, "BACKGROUND"); b.sel:SetTexture(T.WHITE); b.sel:SetAllPoints(); b.sel:SetVertexColor(0.83, 0.63, 0.09, 0.2); b.sel:Hide()
		b.cas = T:Casilla(b, 20); b.cas:SetPoint("LEFT", 2, 0)
		b.ico = b:CreateTexture(nil, "ARTWORK"); b.ico:SetWidth(alto - 6); b.ico:SetHeight(alto - 6); b.ico:SetPoint("LEFT", b.cas, "RIGHT", 2, 0)
		b.ico:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		b.txt = T:Texto(b, 12); b.txt:SetPoint("LEFT", b.ico, "RIGHT", 6, 0); b.txt:SetPoint("RIGHT", -4, 0)
		b.cab = T:Texto(b, 13, "oro", "Fonts\\MORPHEUS.TTF"); b.cab:SetPoint("LEFT", 6, 0)
		b.cas:SetScript("OnClick", function(s)
			local d = b.d
			if d and d.m then L.marcados[d.m] = s:GetChecked() and true or nil end
			if L.alCambiar then L.alCambiar() end
		end)
		b:SetScript("OnClick", function()
			local d = b.d
			if not d then return end
			if d.cab then
				-- clic en el título: marca o desmarca todo su grupo
				local todos = true
				for _, x in ipairs(L.datos) do if x.grupo == d.grupo and x.m and not L.marcados[x.m] then todos = false end end
				for _, x in ipairs(L.datos) do if x.grupo == d.grupo and x.m then L.marcados[x.m] = (not todos) or nil end end
				L:Pintar()
				if L.alCambiar then L.alCambiar() end
			else
				L.actual = d.m
				L:Pintar()
				if L.alElegir then L.alElegir(d.m) end
			end
		end)
		L.filas[k] = b
	end
	function L:Pintar()
		for k, b in ipairs(self.filas) do
			local d = self.datos[self.desde + k]
			b.d = d
			if not d then b:Hide()
			elseif d.cab then
				b.cab:SetText(d.cab); b.cab:Show()
				b.cas:Hide(); b.ico:Hide(); b.txt:Hide(); b.sel:Hide(); b:Show()
			else
				local m = d.m
				b.cab:Hide(); b.cas:Show(); b.ico:Show(); b.txt:Show()
				b.cas:SetChecked(self.marcados[m] and true or false)
				b.ico:SetTexture(m.i or "Interface\\Icons\\INV_Misc_QuestionMark")
				local extra = #(m.t or "") > A.MAX_CUERPO and "  |cffd4a017largo|r" or ""
				if #A.Riesgos(m.t) > 0 then extra = extra .. "  |cffff5040código|r" end
				b.txt:SetText((m.n ~= "" and m.n or "(sin nombre)") .. extra)
				if self.actual == m then b.sel:Show() else b.sel:Hide() end
				b:Show()
			end
		end
	end
	function L:Elegidos()
		local t = {}
		for _, d in ipairs(self.datos) do if d.m and self.marcados[d.m] then t[#t + 1] = d.m end end
		return t
	end
	L:EnableMouseWheel(true)
	L:SetScript("OnMouseWheel", function(s, d)
		s.desde = math.min(math.max(0, #s.datos - nFilas), math.max(0, s.desde - d * 3)); s:Pintar()
	end)
	return L
end

-- ---------------------------------------------------------------- compartir

local comp
local function CrearCompartir()
	comp = Ventanita("WargamesMacrosCompartir", 560, 520, "Compartir macros")
	local ayuda = T:Texto(comp, 11, "tenue"); ayuda:SetPoint("TOPLEFT", 14, -36); ayuda:SetPoint("RIGHT", -14, 0)
	ayuda:SetText("1. Marca los macros que quieres compartir (clic en un título marca todo su grupo).   2. Escribe el nombre del personaje.   3. Pulsa Compartir.")
	local lista = ListaCasillas(comp, 14, 26)
	lista:SetPoint("TOPLEFT", 12, -66); lista:SetWidth(300); lista:SetHeight(14 * 26 + 8)
	comp.lista = lista

	local der = CreateFrame("Frame", nil, comp)
	der:SetPoint("TOPLEFT", lista, "TOPRIGHT", 10, 0); der:SetPoint("BOTTOMRIGHT", -12, 44)
	comp.cuantos = T:Texto(der, 13, "oro"); comp.cuantos:SetPoint("TOPLEFT", 0, 0)
	local todo = T:Boton(der, "Todos", 70, 20); todo:SetPoint("TOPLEFT", comp.cuantos, "BOTTOMLEFT", 0, -6)
	local nada = T:Boton(der, "Ninguno", 70, 20); nada:SetPoint("LEFT", todo, "RIGHT", 6, 0)
	todo:SetScript("OnClick", function() for _, d in ipairs(lista.datos) do if d.m then lista.marcados[d.m] = true end end; lista:Pintar(); comp.Cuenta() end)
	nada:SetScript("OnClick", function() wipe(lista.marcados); lista:Pintar(); comp.Cuenta() end)

	local lPara = T:Texto(der, 12, "oro"); lPara:SetPoint("TOPLEFT", todo, "BOTTOMLEFT", 0, -16); lPara:SetText("Nombre del personaje")
	comp.para = T:Caja(der, 200, 26); comp.para:SetPoint("TOPLEFT", lPara, "BOTTOMLEFT", 0, -4)
	comp.para:SetScript("OnEnterPressed", function(s) s:ClearFocus(); comp.Enviar("WHISPER") end)
	local enviar = T:Boton(der, "Compartir", 200, 30, "rojo"); enviar:SetPoint("TOPLEFT", comp.para, "BOTTOMLEFT", 0, -8)
	enviar:SetScript("OnClick", function() comp.Enviar("WHISPER") end)
	T:Ayuda(enviar, "Compartir", "Se lo manda a ese personaje. Necesita tener Wargames Macros; le saldrá una ventana para revisarlos y aceptarlos.")

	local lConoc = T:Texto(der, 11, "tenue"); lConoc:SetPoint("TOPLEFT", enviar, "BOTTOMLEFT", 0, -12); lConoc:SetText("Con el addon (clic para elegir):")
	comp.conoc = {}
	for k = 1, 6 do
		local b = CreateFrame("Button", nil, der)
		b:SetHeight(18); b:SetWidth(200); b:SetPoint("TOPLEFT", lConoc, "BOTTOMLEFT", 0, -2 - (k - 1) * 18)
		b.txt = T:Texto(b, 12, "texto"); b.txt:SetPoint("LEFT", 6, 0)
		local hl = b:CreateTexture(nil, "HIGHLIGHT"); hl:SetTexture(T.WHITE); hl:SetAllPoints(); hl:SetVertexColor(1, 0.85, 0.4, 0.1)
		b:SetScript("OnClick", function(s) comp.para:SetText(s.nombre) end)
		comp.conoc[k] = b
	end
	local buscar = T:Boton(der, "Buscar", 70, 20); buscar:SetPoint("TOPLEFT", lConoc, "BOTTOMLEFT", 0, -2 - 6 * 18 - 4)
	buscar:SetScript("OnClick", function() A.Compartir:Buscar(false); A:Despues(3, function() comp.Conocidos() end) end)
	T:Ayuda(buscar, "Buscar", "Pregunta en tu hermandad, grupo o banda quién tiene Wargames Macros.")

	-- pie: otros destinos
	local lOtros = T:Texto(comp, 11, "tenue"); lOtros:SetPoint("BOTTOMLEFT", 14, 18); lOtros:SetText("También a:")
	local x = 0
	for _, d in ipairs({ { "Grupo", "PARTY" }, { "Banda", "RAID" }, { "Hermandad", "GUILD" } }) do
		local b = T:Boton(comp, d[1], 86, 24); b:SetPoint("LEFT", lOtros, "RIGHT", 8 + x, 0); x = x + 92
		b:SetScript("OnClick", function() comp.Enviar(d[2]) end)
	end
	local exp = T:Boton(comp, "Exportar como texto", 150, 24); exp:SetPoint("BOTTOMRIGHT", -12, 12)
	exp:SetScript("OnClick", function() A:Exportar(lista:Elegidos()) end)
	T:Ayuda(exp, "Exportar como texto", "Para quien no tiene el addon (o para guardarlo fuera del juego): copia el texto y que lo pegue en Importar.")

	function comp.Cuenta()
		local n = #lista:Elegidos()
		comp.cuantos:SetText(n .. " macro" .. (n == 1 and "" or "s") .. " elegido" .. (n == 1 and "" or "s"))
	end
	lista.alCambiar = comp.Cuenta
	function comp.Conocidos()
		local n = A.Compartir:Conocidos()
		for k, b in ipairs(comp.conoc) do
			if n[k] then b.nombre = n[k]; b.txt:SetText(n[k]); b:Show() else b:Hide() end
		end
		if #n == 0 then comp.conoc[1].nombre = ""; comp.conoc[1].txt:SetText("|cff9d9d9d(nadie a la vista)|r"); comp.conoc[1]:Show() end
	end
	function comp.Enviar(canal)
		local elegidos = lista:Elegidos()
		local copia = {}
		for _, m in ipairs(elegidos) do copia[#copia + 1] = { n = m.n, i = m.i, t = m.t } end
		A.Compartir:Enviar(copia, canal, comp.para:GetText())
	end
end

function A:AbrirCompartir(pre)
	if not comp then CrearCompartir() end
	local lista = comp.lista
	wipe(lista.datos); wipe(lista.marcados); lista.desde = 0; lista.actual = nil
	for g, grupo in ipairs(A:TodoCompartible()) do
		lista.datos[#lista.datos + 1] = { cab = grupo.titulo, grupo = g }
		for _, m in ipairs(grupo.lista) do
			lista.datos[#lista.datos + 1] = { m = m, grupo = g }
			if pre then
				for _, p in ipairs(pre) do if p.n == m.n and p.t == m.t then lista.marcados[m] = true end end
			end
		end
	end
	if comp.para:GetText() == "" and UnitIsPlayer("target") and not UnitIsUnit("target", "player") then
		comp.para:SetText(UnitName("target"))
	end
	lista:Pintar(); comp.Cuenta(); comp.Conocidos()
	comp:Show()
	comp.para:SetFocus()
end

-- ---------------------------------------------------------------- revisar lo recibido

local rev
local colaRev = {}

local function CrearRevisar()
	rev = Ventanita("WargamesMacrosRevisar", 640, 470, "Macros recibidos")
	rev.cerrar:SetScript("OnClick", function() rev.Responder(false) end)
	rev.de = T:Texto(rev, 12); rev.de:SetPoint("TOPLEFT", 14, -36); rev.de:SetPoint("RIGHT", -14, 0)
	local lista = ListaCasillas(rev, 12, 26)
	lista:SetPoint("TOPLEFT", 12, -60); lista:SetWidth(230); lista:SetHeight(12 * 26 + 8)
	rev.lista = lista
	local marco, edit = T:Editor(rev)
	marco:SetPoint("TOPLEFT", lista, "TOPRIGHT", 10, 0); marco:SetPoint("BOTTOMRIGHT", -12, 84)
	rev.edit = edit
	rev.aviso = T:Texto(rev, 11); rev.aviso:SetPoint("TOPLEFT", marco, "BOTTOMLEFT", 0, -6); rev.aviso:SetPoint("RIGHT", -12, 0)
	local nota = T:Texto(rev, 10, "tenue"); nota:SetPoint("TOPLEFT", lista, "BOTTOMLEFT", 0, -6); nota:SetPoint("RIGHT", lista, "RIGHT")
	nota:SetText("Clic en un macro para leerlo (puedes cambiarlo antes de aceptarlo).")
	marco.alCambiar = function(_, user) if user and lista.actual then lista.actual.t = edit:GetText() end end
	lista.alElegir = function(m)
		edit:SetText(m.t or "")
		local r = A.Riesgos(m.t)
		rev.aviso:SetText(#r > 0 and ("|cffff5040Ojo:|r ejecuta código: " .. table.concat(r, " · "):sub(1, 160)) or "|cff5ad95aNo ejecuta código: solo órdenes normales.|r")
	end
	local acep = T:Boton(rev, "Aceptar los marcados", 170, 28, "rojo"); acep:SetPoint("BOTTOMRIGHT", -12, 12)
	acep:SetScript("OnClick", function() rev.Responder(true) end)
	local rech = T:Boton(rev, "Rechazar", 100, 28); rech:SetPoint("RIGHT", acep, "LEFT", -8, 0)
	rech:SetScript("OnClick", function() rev.Responder(false) end)
	local info = T:Texto(rev, 10, "tenue"); info:SetPoint("BOTTOMLEFT", 14, 20); info:SetPoint("RIGHT", rech, "LEFT", -10, 0)
	info:SetText("Se guardan en «Recibidos». Desde allí los copias a tus macros.")

	function rev.Responder(ok)
		local actual = rev.actual
		if not actual then rev:Hide(); return end
		local elegidos = ok and lista:Elegidos() or {}
		for _, m in ipairs(elegidos) do
			table.insert(A.db.recibidos, 1, { n = m.n, i = m.i, t = m.t, de = actual.de, cuando = time() })
		end
		while #A.db.recibidos > 200 do table.remove(A.db.recibidos) end
		if actual.id then A.Compartir:Responder(actual.de, actual.id, ok and #elegidos > 0, #elegidos) end
		if ok and #elegidos > 0 then
			A:Print(("guardados %d macro(s) de %s en «Recibidos»."):format(#elegidos, actual.de))
			rev.actual = nil
			rev:Hide()
			A:VerRecibido(elegidos[1].n)
		else
			rev.actual = nil
			rev:Hide()
		end
		local sig = table.remove(colaRev, 1)
		if sig then A:Despues(0.3, function() A:Revisar(sig.lista, sig.de, sig.id) end) end
	end
end

function A:Revisar(lista, de, id)
	if not rev then CrearRevisar() end
	if rev.actual then colaRev[#colaRev + 1] = { lista = lista, de = de, id = id }; return end
	rev.actual = { lista = lista, de = de, id = id }
	local L = rev.lista
	wipe(L.datos); wipe(L.marcados); L.desde = 0
	L.datos[1] = { cab = de == "Importado" and "Texto importado" or ("De " .. de), grupo = 1 }
	for _, m in ipairs(lista) do
		L.datos[#L.datos + 1] = { m = m, grupo = 1 }
		L.marcados[m] = true
	end
	rev.de:SetText(de == "Importado" and ("Has pegado " .. #lista .. " macro(s). Revísalos y marca los que quieres guardar.")
		or ("|cffd4a017" .. de .. "|r quiere compartir " .. #lista .. " macro(s) contigo. Nada se instala hasta que lo aceptes."))
	L.actual = lista[1]
	L:Pintar()
	L.alElegir(lista[1])
	rev:Show()
	PlaySound("TellMessage")
end

-- ---------------------------------------------------------------- exportar e importar

local expo
function A:Exportar(lista)
	if not lista or #lista == 0 then A:Print("elige al menos un macro."); return end
	if not expo then
		expo = Ventanita("WargamesMacrosExportar", 520, 300, "Exportar macros")
		local ay = T:Texto(expo, 11, "tenue"); ay:SetPoint("TOPLEFT", 14, -36)
		ay:SetText("Ctrl+C para copiar. Quien lo reciba lo pega en Wargames Macros > Importar.")
		local marco, edit = T:Editor(expo)
		marco:SetPoint("TOPLEFT", 12, -56); marco:SetPoint("BOTTOMRIGHT", -12, 14)
		expo.edit = edit
		edit:SetScript("OnEscapePressed", function() expo:Hide() end)
	end
	local copia = {}
	for _, m in ipairs(lista) do copia[#copia + 1] = { n = m.n, i = m.i, t = m.t } end
	local texto = A.Compartir.Empaquetar(copia)
	expo.texto = texto
	expo.edit:SetText(texto)
	-- que no se pueda estropear: si se escribe, vuelve el texto
	expo.edit:GetParent():GetParent().alCambiar = function(s, user) if user then s:SetText(expo.texto); s:HighlightText() end end
	expo:Show()
	expo.edit:SetFocus(); expo.edit:HighlightText()
end

local impo
function A:AbrirImportar()
	if not impo then
		impo = Ventanita("WargamesMacrosImportar", 520, 300, "Importar macros")
		local ay = T:Texto(impo, 11, "tenue"); ay:SetPoint("TOPLEFT", 14, -36)
		ay:SetText("Pega aquí (Ctrl+V) el texto WGM1^... que te pasaron.")
		local marco, edit = T:Editor(impo)
		marco:SetPoint("TOPLEFT", 12, -56); marco:SetPoint("BOTTOMRIGHT", -12, 48)
		impo.edit = edit
		local b = T:Boton(impo, "Revisar e importar", 160, 26, "rojo"); b:SetPoint("BOTTOMRIGHT", -12, 12)
		b:SetScript("OnClick", function()
			local lista, err = A.Compartir.Desempaquetar(edit:GetText())
			if not lista then A:Print(err); return end
			impo:Hide()
			A:Revisar(lista, "Importado")
		end)
	end
	impo.edit:SetText("")
	impo:Show()
	impo.edit:SetFocus()
end

-- ---------------------------------------------------------------- ajustes

local aj
function A:AbrirAjustes()
	if not aj then
		aj = Ventanita("WargamesMacrosAjustes", 420, 370, "Ajustes")
		local c1 = T:Casilla(aj, 24); c1:SetPoint("TOPLEFT", 14, -44)
		local t1 = T:Texto(aj, 12); t1:SetPoint("LEFT", c1, "RIGHT", 4, 0); t1:SetText("Abrir este editor con /macro y el menú del juego")
		c1:SetScript("OnClick", function(s) A.db.usarMacro = s:GetChecked() and true or false end)
		aj.c1 = c1
		local t2 = T:Texto(aj, 12, "oro"); t2:SetPoint("TOPLEFT", c1, "BOTTOMLEFT", 4, -14); t2:SetText("Recibir macros de:")
		aj.radios = {}
		local opciones = { { "todos", "Cualquiera (siempre te pregunta)" }, { "conocidos", "Solo amigos, hermandad y grupo" }, { "nadie", "Nadie" } }
		for k, o in ipairs(opciones) do
			local r = T:Casilla(aj, 22); r:SetPoint("TOPLEFT", t2, "BOTTOMLEFT", -4, -4 - (k - 1) * 24)
			local tt = T:Texto(aj, 12); tt:SetPoint("LEFT", r, "RIGHT", 4, 0); tt:SetText(o[2])
			r:SetScript("OnClick", function()
				A.db.aceptar = o[1]
				for _, x in ipairs(aj.radios) do x:SetChecked(x.valor == o[1]) end
			end)
			r.valor = o[1]
			aj.radios[k] = r
		end
		local t3 = T:Texto(aj, 12, "oro"); t3:SetPoint("TOPLEFT", t2, "BOTTOMLEFT", 0, -84); t3:SetText("Tamaño de la ventana")
		aj.escala = T:Texto(aj, 12); aj.escala:SetPoint("LEFT", t3, "RIGHT", 10, 0)
		local menos = T:Boton(aj, "-", 26, 22); menos:SetPoint("LEFT", aj.escala, "RIGHT", 10, 0)
		local mas = T:Boton(aj, "+", 26, 22); mas:SetPoint("LEFT", menos, "RIGHT", 4, 0)
		local function Escala(d)
			A.db.escala = math.max(0.6, math.min(1.4, (A.db.escala or 1) + d))
			aj.escala:SetText(math.floor(A.db.escala * 100 + 0.5) .. "%")
			if WargamesMacrosFrame then WargamesMacrosFrame:SetScale(A.db.escala) end
		end
		menos:SetScript("OnClick", function() Escala(-0.05) end)
		mas:SetScript("OnClick", function() Escala(0.05) end)
		aj.Escala = Escala
		-- (1.0.3) fuente y tamaño de letra de todas las ventanas (UI/Letra.lua)

		local t4 = T:Texto(aj, 12, "oro"); t4:SetPoint("TOPLEFT", t3, "BOTTOMLEFT", 0, -16); t4:SetText("Fuente")
		aj.fuente = T:Texto(aj, 12); aj.fuente:SetPoint("LEFT", t4, "RIGHT", 10, 0); aj.fuente:SetWidth(150); aj.fuente:SetJustifyH("LEFT")
		local fm = T:Boton(aj, "<", 26, 22); fm:SetPoint("LEFT", aj.fuente, "RIGHT", 6, 0)
		local fp = T:Boton(aj, ">", 26, 22); fp:SetPoint("LEFT", fm, "RIGHT", 4, 0)
		local function Fuente(dir)
			local list, cur, idx = A.Letra.FontList(), A.Letra.DB().font, 1
			for i, f in ipairs(list) do if f[1] == cur then idx = i end end
			if dir ~= 0 then idx = (idx - 1 + dir) % #list + 1; A.Letra:Set("font", list[idx][1]) end
			aj.fuente:SetText(list[idx][2])
		end
		fm:SetScript("OnClick", function() Fuente(-1) end); fp:SetScript("OnClick", function() Fuente(1) end)
		local t5 = T:Texto(aj, 12, "oro"); t5:SetPoint("TOPLEFT", t4, "BOTTOMLEFT", 0, -16); t5:SetText("Tamaño de letra")
		aj.letra = T:Texto(aj, 12); aj.letra:SetPoint("LEFT", t5, "RIGHT", 10, 0)
		local lm = T:Boton(aj, "-", 26, 22); lm:SetPoint("LEFT", aj.letra, "RIGHT", 10, 0)
		local lp = T:Boton(aj, "+", 26, 22); lp:SetPoint("LEFT", lm, "RIGHT", 4, 0)
		local function Letra(d)
			local v = math.max(0.8, math.min(1.6, (A.Letra.DB().letra or 1) + d))
			if d ~= 0 then A.Letra:Set("letra", v) end
			aj.letra:SetText(math.floor(v * 100 + 0.5) .. "%")
		end
		lm:SetScript("OnClick", function() Letra(-0.05) end); lp:SetScript("OnClick", function() Letra(0.05) end)
		aj.Fuente, aj.Letra = Fuente, Letra
		local quien = T:Boton(aj, "¿Quién tiene el addon?", 170, 24); quien:SetPoint("TOPLEFT", t5, "BOTTOMLEFT", -2, -16)
		quien:SetScript("OnClick", function() A.Compartir:Buscar(true) end)
		local pie = T:Texto(aj, 10, "tenue"); pie:SetPoint("BOTTOMLEFT", 14, 12); pie:SetText(A.DEDICATORIA)
	end
	aj.c1:SetChecked(A.db.usarMacro)
	for _, r in ipairs(aj.radios) do r:SetChecked(r.valor == A.db.aceptar) end
	aj.Escala(0); aj.Fuente(0); aj.Letra(0)
	aj:Show()
end

-- ---------------------------------------------------------------- ¿Qué es?

local DESCRIPCION = {
	{ "¿Para qué sirve?", "Wargames Macros es un editor de macros completo que sustituye la ventana de macros del juego. Sirve para escribir macros sin el límite de 255 caracteres, pasarlos a otros jugadores y tener a mano los macros de todos tus personajes." },
	{ "Macros sin límite", "Escribe macros tan largos como quieras. El addon guarda el texto completo y en tu barra queda un macro corto que lo ejecuta, con su icono y su tooltip. Cada línea sigue teniendo como máximo 255 caracteres." },
	{ "Compartir macros", "Pulsa «Compartir macros», marca los que quieras, escribe el nombre del personaje y pulsa Compartir. También puedes publicarlos en el chat (hermandad, grupo, banda o decir) o pasarlos como texto con Exportar e Importar. Antes de aceptar un macro puedes revisarlo, y el addon te avisa si contiene /run o /script." },
	{ "Tus otros personajes", "En la columna de la izquierda ves los macros de tus otros personajes. Puedes copiarlos al personaje con el que juegas, y los cambios que hagas para otro personaje se aplican cuando entres con él." },
	{ "Cómo abrirlo", "/wgm, /macros o /macro, el botón Macros del menú del juego o el botón «Wargames Macros» del editor clásico. /wgm ayuda vuelve a mostrar esta ventana." },
}

local acerca
function A:AbrirAcercaDe()
	if not acerca then
		acerca = Ventanita("WargamesMacrosAcercaDe", 520, 440, "¿Qué es Wargames Macros?")
		local ancla, primero = acerca.titulo, true
		for _, d in ipairs(DESCRIPCION) do
			local cab = T:Texto(acerca, 13, "oro")
			cab:SetPoint("TOPLEFT", ancla, "BOTTOMLEFT", 0, primero and -14 or -10)
			cab:SetText(d[1])
			local txt = T:Texto(acerca, 11)
			txt:SetPoint("TOPLEFT", cab, "BOTTOMLEFT", 0, -4); txt:SetWidth(490)
			txt:SetText(d[2])
			ancla, primero = txt, false
		end
		local pie = T:Texto(acerca, 10, "tenue"); pie:SetPoint("BOTTOMLEFT", 14, 12)
		pie:SetText(A.DEDICATORIA .. "   " .. A.VERSION)
		local ok = T:Boton(acerca, "Entendido", 100, 24, "rojo"); ok:SetPoint("BOTTOMRIGHT", -12, 10)
		ok:SetScript("OnClick", function() acerca:Hide() end)
	end
	A.db.vistoAcercaDe = true
	acerca:Show()
end
