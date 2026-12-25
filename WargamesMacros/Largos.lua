--[[ Wargames Macros - Largos.lua (WoW 3.3.5a)
     Macros sin límite de caracteres.
     El juego solo guarda 255 caracteres por macro. El texto completo vive en WargamesMacrosDB.largos y
     el macro del juego se queda con un «puente» corto:
         #showtooltip <lo del primer /cast>
         /click WGML_7
     WGML_7 es un botón seguro (type = macro) con el primer trozo; cada trozo acaba con /click al siguiente.
     Así funciona en combate, con /stopmacro y con condiciones. Los botones se crean fuera de combate.
     Creado por Don Arequipa - Líder de la Comunidad Wargames. ]]
local _, ns = ...
local A = ns.A
local L = {}
A.Largos = L

local TROZO = 255           -- largo máximo de cada trozo (lo mismo que el juego acepta en un macro)
local PREFIJO = "WGML_"
local botones = {}          -- [nombre] = botón
local pendientes = {}       -- ids a construir al salir de combate

function L:IdDe(cuerpo)
	if not cuerpo then return end
	local id = cuerpo:match("/click%s+" .. PREFIJO .. "(%d+)%s*$")
	return id and tonumber(id)
end

function L:Entrada(id) return id and A.db.largos[id] end

function L:NuevoId()
	local id = A.db.sigId or 1
	while A.db.largos[id] do id = id + 1 end
	A.db.sigId = id + 1
	return id
end

-- ---------------------------------------------------------------- puente

local LANZAR = { cast = true, use = true, lanzar = true, usar = true, castrandom = true }

-- Saca el #showtooltip del texto completo; si va sin nada, lo toma del primer /cast o /use
local function Tooltip(texto)
	local muestra, primero
	for linea in (texto .. "\n"):gmatch("(.-)\n") do
		local l = A.Trim(linea)
		local cab, resto = l:match("^#(show%a*)%s*(.*)$")
		if cab and not muestra then
			cab = cab:lower()
			if cab == "showtooltip" or cab == "show" then muestra = { cab, resto } end
		end
		if not primero then
			local orden, args = l:match("^/(%a+)%s+(.+)$")
			if orden and LANZAR[orden:lower()] then primero = args end
		end
	end
	if not muestra then return end
	local args = muestra[2] ~= "" and muestra[2] or primero
	local linea = "#" .. muestra[1] .. (args and (" " .. args) or "")
	if #linea > 200 then linea = "#" .. muestra[1] end
	return linea
end

function L:Puente(id, texto)
	local tt = Tooltip(texto)
	local click = "/click " .. PREFIJO .. id
	return tt and (tt .. "\n" .. click) or click
end

-- Guarda el texto completo y devuelve el cuerpo corto para el macro del juego
function L:Guardar(id, nombre, texto)
	A.db.largos[id] = { t = texto, n = nombre, cambiado = time() }
	return self:Puente(id, texto)
end

function L:Soltar(id)
	A.db.largos[id] = nil
	-- los botones quedan vacíos hasta recargar: no se pueden destruir
	local i = 1
	while botones[PREFIJO .. id .. (i == 1 and "" or ("_" .. i))] do
		local b = botones[PREFIJO .. id .. (i == 1 and "" or ("_" .. i))]
		if not InCombatLockdown() then b:SetAttribute("macrotext", nil) end
		i = i + 1
	end
end

-- ---------------------------------------------------------------- trozos y botones

-- Parte el texto en trozos de líneas enteras, dejando sitio para el /click del siguiente
function L:Trozos(id, texto)
	local lineas = {}
	for linea in (texto .. "\n"):gmatch("(.-)\n") do
		local l = A.Trim(linea)
		-- las líneas # (showtooltip, show, comentarios) no hacen nada dentro del botón
		if l ~= "" and not l:find("^#") then lineas[#lineas + 1] = l end
	end
	local trozos, actual = {}, {}
	local function Cierra() if #actual > 0 then trozos[#trozos + 1] = actual; actual = {} end end
	local largo = 0
	for _, l in ipairs(lineas) do
		local reserva = #("\n/click " .. PREFIJO .. id .. "_" .. (#trozos + 2))
		if #actual > 0 and largo + 1 + #l + reserva > TROZO then Cierra(); largo = 0 end
		actual[#actual + 1] = l
		largo = largo + (#actual > 1 and 1 or 0) + #l
	end
	Cierra()
	local salida = {}
	for i, t in ipairs(trozos) do
		local s = table.concat(t, "\n")
		if trozos[i + 1] then s = s .. "\n/click " .. PREFIJO .. id .. "_" .. (i + 1) end
		salida[i] = s
	end
	return salida
end

local function Boton(nombre)
	local b = botones[nombre]
	if not b then
		b = CreateFrame("Button", nombre, UIParent, "SecureActionButtonTemplate")
		b:Hide()
		b:SetAttribute("type", "macro")
		botones[nombre] = b
	end
	return b
end

function L:Construir(id)
	local e = A.db.largos[id]
	if not e then return end
	if InCombatLockdown() then pendientes[id] = true; return end
	local trozos = self:Trozos(id, e.t)
	for i, s in ipairs(trozos) do
		Boton(PREFIJO .. id .. (i == 1 and "" or ("_" .. i))):SetAttribute("macrotext", s)
	end
	-- trozos sobrantes de una versión más larga
	local i = #trozos + 1
	while botones[PREFIJO .. id .. "_" .. i] do
		botones[PREFIJO .. id .. "_" .. i]:SetAttribute("macrotext", nil)
		i = i + 1
	end
	e.trozos = #trozos
end

-- Construye los botones de todos los macros largos que usa este personaje (generales y propios)
function L:ConstruirTodos()
	local nGen, nPj = GetNumMacros()
	local function Mira(i)
		local _, _, cuerpo = GetMacroInfo(i)
		local id = self:IdDe(cuerpo)
		if id then self:Construir(id) end
	end
	for i = 1, nGen do Mira(i) end
	for i = A.MAX_GENERALES + 1, A.MAX_GENERALES + nPj do Mira(i) end
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_REGEN_ENABLED")
f:SetScript("OnEvent", function()
	for id in pairs(pendientes) do pendientes[id] = nil; L:Construir(id) end
end)
