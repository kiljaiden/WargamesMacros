--[[ Wargames Macros - Core.lua (WoW 3.3.5a)
     Base de datos, acceso a los macros del juego, foto de los macros de cada personaje y órdenes.
     Creado por Don Arequipa - Líder de la Comunidad Wargames. ]]
local ADDON, ns = ...
local A = {}
ns.A = A
_G.WargamesMacros = A

A.VERSION = GetAddOnMetadata(ADDON, "Version") or "1.0.0"
A.COLOR = "|cffd4a017"
A.DEDICATORIA = "Creado por Don Arequipa - Líder de la Comunidad Wargames"

A.MAX_GENERALES = MAX_ACCOUNT_MACROS or 36
A.MAX_PERSONAJE = MAX_CHARACTER_MACROS or 18
A.MAX_CUERPO = 255   -- límite del juego para el texto de un macro y para cada línea

local DEFAULTS = {
	usarMacro = true,        -- /macro y el menú del juego abren este editor
	aceptar = "todos",       -- todos | conocidos | nadie
	escala = 1,
	sigId = 1,               -- siguiente número para macros largos
	largos = {},             -- [id] = { t = texto completo, n = nombre }
	personajes = {},         -- ["Nombre - Reino"] = { nombre, reino, clase, faccion, visto, macros = {...} }
	recibidos = {},          -- { { n, i, t, de, cuando } }
	publicados = {},         -- [nombre] = macro publicado en el chat (se manda a quien pulse el enlace)
	pendientes = {},         -- ["Nombre - Reino"] = { { op = crear|editar|borrar, viejo, n, i, t } }
	pos = nil,
}

-- ---------------------------------------------------------------- utilidades

function A:Print(msg)
	DEFAULT_CHAT_FRAME:AddMessage(A.COLOR .. "Wargames Macros|r: " .. tostring(msg))
end

local timers = CreateFrame("Frame")
local pend = {}
timers:SetScript("OnUpdate", function(_, e)
	if #pend == 0 then return end
	local now = GetTime()
	for i = #pend, 1, -1 do
		local t = pend[i]
		if now >= t.at then table.remove(pend, i); t.fn() end
	end
end)
function A:Despues(seg, fn) pend[#pend + 1] = { at = GetTime() + seg, fn = fn } end

function A.Trim(s) return (s or ""):gsub("^%s+", ""):gsub("%s+$", "") end

function A.ClavePJ()
	return (UnitName("player") or "?") .. " - " .. (GetRealmName() or "?")
end

-- Líneas demasiado largas (el juego no ejecuta una línea de más de 255 caracteres)
function A.LineasLargas(texto)
	local malas, n = {}, 0
	for linea in ((texto or "") .. "\n"):gmatch("(.-)\n") do
		n = n + 1
		if #linea > A.MAX_CUERPO then malas[#malas + 1] = n end
	end
	return malas
end

-- Órdenes que pueden ejecutar código: se avisa al recibir o copiar un macro
local PELIGROSAS = { "^/run", "^/script", "^/console", "^/dump", "runscript", "^/click" }
function A.Riesgos(texto)
	local hay = {}
	for linea in ((texto or "") .. "\n"):gmatch("(.-)\n") do
		local l = A.Trim(linea):lower()
		for _, p in ipairs(PELIGROSAS) do
			if l:find(p) then hay[#hay + 1] = A.Trim(linea); break end
		end
	end
	return hay
end

-- ---------------------------------------------------------------- iconos

local iconos -- [ruta en minúsculas] = índice
function A.IndiceIcono(ruta)
	if not ruta then return 1 end
	if not iconos then
		iconos = {}
		for i = 1, GetNumMacroIcons() do
			local t = GetMacroIconInfo(i)
			if t then iconos[t:lower()] = i end
		end
	end
	local r = ruta:lower()
	if not r:find("\\") then r = "interface\\icons\\" .. r end
	return iconos[r] or 1
end

-- ---------------------------------------------------------------- macros del juego

-- Lista de macros de un ámbito ("gen" = generales de la cuenta, "pj" = de este personaje)
function A:Macros(ambito)
	local nGen, nPj = GetNumMacros()
	local desde, hasta
	if ambito == "gen" then desde, hasta = 1, nGen
	else desde, hasta = A.MAX_GENERALES + 1, A.MAX_GENERALES + nPj end
	local lista = {}
	for i = desde, hasta do
		local nombre, icono, cuerpo = GetMacroInfo(i)
		if nombre then
			local id = A.Largos:IdDe(cuerpo)
			local entrada = A.Largos:Entrada(id)
			lista[#lista + 1] = {
				indice = i, ambito = ambito, n = nombre, i = icono,
				t = entrada and entrada.t or cuerpo, cuerpo = cuerpo,
				largo = id, roto = id and not entrada or nil,
			}
		end
	end
	return lista
end

function A:Libres(ambito)
	local nGen, nPj = GetNumMacros()
	if ambito == "gen" then return A.MAX_GENERALES - nGen end
	return A.MAX_PERSONAJE - nPj
end

local function Bloqueado()
	if InCombatLockdown() then A:Print("no se pueden cambiar macros en combate."); return true end
end

-- Guarda un macro (nuevo si m.indice es nil). Devuelve el índice nuevo o nil.
function A:Guardar(m, nombre, icono, texto, ambito)
	if Bloqueado() then return end
	nombre = A.Trim(nombre)
	if nombre == "" then A:Print("el macro necesita un nombre."); return end
	if #nombre > 16 then nombre = nombre:sub(1, 16) end
	texto = (texto or ""):gsub("\r", "")
	local malas = A.LineasLargas(texto)
	if #malas > 0 then
		A:Print(("la línea %s tiene más de 255 caracteres: el juego no puede ejecutarla. Pártela en dos."):format(table.concat(malas, ", ")))
		return
	end
	local idLargo = m and m.largo
	local cuerpo = texto
	if #texto > A.MAX_CUERPO then
		idLargo = idLargo or A.Largos:NuevoId()
		cuerpo = A.Largos:Guardar(idLargo, nombre, texto)
	elseif idLargo then
		A.Largos:Soltar(idLargo)
		idLargo = nil
	end
	local iconIdx = type(icono) == "number" and icono or A.IndiceIcono(icono)
	local indice
	if m and m.indice then
		indice = EditMacro(m.indice, nombre, iconIdx, cuerpo)
	else
		ambito = ambito or "pj"
		if A:Libres(ambito) <= 0 then
			A:Print(ambito == "gen" and "no quedan huecos de macros generales (36)." or "no quedan huecos de macros de personaje (18).")
			return
		end
		-- en 3.3.5 el «de personaje» va en el 4.º argumento (algunos clientes lo leen en el 5.º): se pasa en los dos
		local pj = ambito == "pj" and 1 or nil
		indice = CreateMacro(nombre, iconIdx, cuerpo, pj, pj)
	end
	if idLargo then A.Largos:Construir(idLargo) end
	A:FotoPersonaje()
	return indice or A:BuscarIndice(nombre)
end

-- Busca un macro de un ámbito por nombre (y texto, si se da) con su índice actual
function A:BuscarEn(ambito, nombre, cuerpo)
	local primero
	for _, m in ipairs(A:Macros(ambito)) do
		if m.n == nombre then
			if not cuerpo or m.cuerpo == cuerpo then return m end
			primero = primero or m
		end
	end
	return primero
end

function A:BuscarIndice(nombre)
	for i = 1, A.MAX_GENERALES + A.MAX_PERSONAJE do
		if GetMacroInfo(i) == nombre then return i end
	end
end

function A:Borrar(m)
	if Bloqueado() or not (m and m.indice) then return end
	DeleteMacro(m.indice)
	if m.largo then A.Largos:Soltar(m.largo) end
	A:FotoPersonaje()
	return true
end

-- Copia un macro (de otro personaje o recibido) a los generales o a este personaje
function A:Copiar(m, ambito)
	return A:Guardar(nil, m.n, m.i, m.t, ambito)
end

-- ---------------------------------------------------------------- foto de los personajes

function A:FotoPersonaje()
	if not A.db or not A.listo then return end
	local clave = A.ClavePJ()
	local _, clase = UnitClass("player")
	local p = A.db.personajes[clave] or {}
	p.nombre, p.reino = UnitName("player"), GetRealmName()
	p.clase, p.faccion = clase, UnitFactionGroup("player")
	p.nivel = UnitLevel("player")
	p.visto = time()
	p.macros = {}
	for _, m in ipairs(A:Macros("pj")) do
		p.macros[#p.macros + 1] = { n = m.n, i = m.i, t = m.t }
	end
	-- los generales son de toda la cuenta: se guardan aparte con el reino, por si hay varias cuentas en el mismo PC
	p.generales = {}
	for _, m in ipairs(A:Macros("gen")) do
		p.generales[#p.generales + 1] = { n = m.n, i = m.i, t = m.t }
	end
	A.db.personajes[clave] = p
	if A.Refrescar then A:Refrescar() end
end

function A:OtrosPersonajes()
	local yo, lista = A.ClavePJ(), {}
	for clave, p in pairs(A.db.personajes) do
		if clave ~= yo then lista[#lista + 1] = { clave = clave, p = p } end
	end
	table.sort(lista, function(a, b)
		if a.p.reino ~= b.p.reino then return (a.p.reino or "") < (b.p.reino or "") end
		return (a.p.nombre or "") < (b.p.nombre or "")
	end)
	return lista
end

function A:OlvidarPersonaje(clave)
	A.db.personajes[clave] = nil
	if A.Refrescar then A:Refrescar() end
end

-- ---------------------------------------------------------------- cambios para otros personajes
-- El juego solo deja tocar los macros del personaje conectado: los cambios a otro personaje se apuntan
-- y se aplican cuando ese personaje entra. La foto se cambia ya, para verlo en la lista.

function A:Pendiente(clave, op)
	local lista = A.db.pendientes[clave] or {}
	op.cuando = time()
	lista[#lista + 1] = op
	A.db.pendientes[clave] = lista
	local p = A.db.personajes[clave]
	if p and p.macros then
		if op.op == "crear" then
			p.macros[#p.macros + 1] = { n = op.n, i = op.i, t = op.t, pendiente = true }
		else
			for k, m in ipairs(p.macros) do
				if m.n == op.viejo then
					if op.op == "borrar" then table.remove(p.macros, k)
					else p.macros[k] = { n = op.n, i = op.i, t = op.t, pendiente = true } end
					break
				end
			end
		end
	end
	if A.Refrescar then A:Refrescar() end
end

function A:NumPendientes(clave)
	return A.db.pendientes[clave] and #A.db.pendientes[clave] or 0
end

function A:AplicarPendientes()
	local clave = A.ClavePJ()
	local lista = A.db.pendientes[clave]
	if not lista or #lista == 0 then return end
	local hechos, fallos = 0, 0
	for _, op in ipairs(lista) do
		local m
		if op.viejo then
			for _, x in ipairs(A:Macros("pj")) do if x.n == op.viejo then m = x; break end end
		end
		local ok
		if op.op == "crear" then ok = A:Guardar(nil, op.n, op.i, op.t, "pj")
		elseif op.op == "editar" and m then ok = A:Guardar(m, op.n, op.i, op.t)
		elseif op.op == "borrar" and m then ok = A:Borrar(m) end
		if ok then hechos = hechos + 1 else fallos = fallos + 1 end
	end
	A.db.pendientes[clave] = nil
	A:Print(("aplicados %d cambio(s) que dejaste para este personaje%s."):format(hechos,
		fallos > 0 and (" (" .. fallos .. " no se pudieron: macro no encontrado o sin huecos)") or ""))
end

-- ---------------------------------------------------------------- eventos

local ev = CreateFrame("Frame")
ev:RegisterEvent("ADDON_LOADED")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("UPDATE_MACROS")
ev:RegisterEvent("PLAYER_LOGOUT")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
ev:SetScript("OnEvent", function(_, event, arg1)
	if event == "ADDON_LOADED" and arg1 == ADDON then
		WargamesMacrosDB = WargamesMacrosDB or {}
		for k, v in pairs(DEFAULTS) do
			if WargamesMacrosDB[k] == nil then WargamesMacrosDB[k] = type(v) == "table" and {} or v end
		end
		A.db = WargamesMacrosDB
	elseif event == "PLAYER_LOGIN" then
		A.Largos:ConstruirTodos()
		-- el juego puede tardar en cargar los macros: los cambios pendientes y la foto esperan un poco
		A:Despues(5, function()
			A.listo = true
			A.Largos:ConstruirTodos()
			if InCombatLockdown() then
				A.aplicarAlSalir = true
			else
				A:AplicarPendientes()
			end
			A:FotoPersonaje()
		end)
		A:Enganchar()
		A.Compartir:Iniciar()
		A:Print("/wgm para abrir el editor. " .. A.DEDICATORIA .. ".")
	elseif event == "UPDATE_MACROS" then
		if A.db then
			A:Despues(0.2, function()
				A.Largos:ConstruirTodos()
				A:FotoPersonaje()
			end)
		end
	elseif event == "PLAYER_REGEN_ENABLED" then
		if A.aplicarAlSalir then A.aplicarAlSalir = nil; A:AplicarPendientes() end
	elseif event == "PLAYER_LOGOUT" then
		A:FotoPersonaje()
	end
end)

-- ---------------------------------------------------------------- /macro y menú del juego

function A:Enganchar()
	if A.enganchado then return end
	A.enganchado = true
	A.ShowMacroFrameOriginal = ShowMacroFrame
	ShowMacroFrame = function(...)
		if A.db.usarMacro then A:Abrir() else return A.ShowMacroFrameOriginal(...) end
	end
	A.MacroSlashOriginal = SlashCmdList["MACRO"]
	SlashCmdList["MACRO"] = function(msg)
		if A.db.usarMacro then A:Abrir() elseif A.MacroSlashOriginal then A.MacroSlashOriginal(msg) end
	end
end

-- Botón «Wargames Macros» dentro de la ventana de macros de Blizzard, para volver al editor nuevo
local function BotonEnClasico()
	if A.botonClasico or not MacroFrame then return end
	local b = CreateFrame("Button", "WargamesMacrosVolverBoton", MacroFrame, "UIPanelButtonTemplate")
	b:SetWidth(120); b:SetHeight(22)
	b:SetText("Wargames Macros")
	b:SetPoint("TOPRIGHT", MacroFrame, "TOPRIGHT", -42, -44)
	b:SetFrameLevel(MacroFrame:GetFrameLevel() + 5)
	b:SetScript("OnClick", function()
		if InCombatLockdown() then A:Print("espera a salir de combate."); return end
		HideUIPanel(MacroFrame)
		A:Abrir()
	end)
	b:SetScript("OnEnter", function(s)
		GameTooltip:SetOwner(s, "ANCHOR_RIGHT")
		GameTooltip:AddLine("Wargames Macros", 1, 0.82, 0)
		GameTooltip:AddLine("Vuelve al editor sin límite de caracteres (/wgm).", 1, 1, 1, true)
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	A.botonClasico = b
end
local evClasico = CreateFrame("Frame")
evClasico:RegisterEvent("ADDON_LOADED")
evClasico:SetScript("OnEvent", function(self, _, nombre)
	if nombre == "Blizzard_MacroUI" or MacroFrame then
		BotonEnClasico()
		if A.botonClasico then self:UnregisterAllEvents() end
	end
end)

function A:EditorClasico()
	if A.Cerrar then A:Cerrar() end
	if A.ShowMacroFrameOriginal then A.ShowMacroFrameOriginal() end
	BotonEnClasico()
end

SLASH_WARGAMESMACROS1 = "/wgm"
SLASH_WARGAMESMACROS2 = "/wmacros"
SLASH_WARGAMESMACROS3 = "/macros"
SlashCmdList["WARGAMESMACROS"] = function(msg)
	msg = A.Trim(msg):lower()
	if msg == "clasico" or msg == "clásico" then A:EditorClasico()
	elseif msg == "quien" or msg == "quién" then A.Compartir:Buscar(true)
	elseif msg == "ayuda" then
		A:Print("/wgm abre el editor · /wgm clasico abre el de Blizzard · /wgm quien busca quién tiene el addon")
		A:AbrirAcercaDe()
	else A:Abrir() end
end
