--[[ Wargames Macros - Compartir.lua (WoW 3.3.5a)
     Paquetes de macros: se mandan a otro jugador con el addon (por su nombre, al grupo, a la banda o a la
     hermandad), se exportan como texto para copiar y pegar, y se publican en el chat como enlace.
     Nada se instala ni se ejecuta solo: quien recibe revisa y elige qué macros acepta.

     Paquete (una sola línea, sin saltos ni barras):  WGM1^<cuántos>^<nombre>^<icono>^<texto>^...
     Mensajes de addon (prefijo WGMAC, campos separados por tabulador):
       H id partes cuántos versión   cabecera de un paquete
       D id n trozo                  trozo n del paquete
       K id 1|0 cuántos              aceptado o rechazado
       R nombre                      pide un macro publicado en el chat
       P / Y versión                 quién tiene el addon / respuesta
     Creado por Don Arequipa - Líder de la Comunidad Wargames. ]]
local _, ns = ...
local A = ns.A
local C = {}
A.Compartir = C

local PREFIJO = "WGMAC"
local TROZO = 200
C.conocidos = {}   -- [nombre] = { version, visto }

-- ---------------------------------------------------------------- paquetes

local ESC = { ["~"] = "~~", ["\n"] = "~n", ["\t"] = "~a", ["|"] = "~p", ["^"] = "~c", ["\r"] = "" }
local DES = { ["~"] = "~", n = "\n", a = "\t", p = "|", c = "^" }
local function Esc(s) return (tostring(s or ""):gsub("[~\n\t|%^\r]", ESC)) end
local function Des(s) return (s:gsub("~(.)", DES)) end

function C.Empaquetar(lista)
	local partes = { "WGM1", tostring(#lista) }
	for _, m in ipairs(lista) do
		partes[#partes + 1] = Esc(m.n)
		partes[#partes + 1] = Esc(m.i)
		partes[#partes + 1] = Esc(m.t)
	end
	return table.concat(partes, "^")
end

function C.Desempaquetar(s)
	s = A.Trim(s or ""):gsub("[\r\n%s]+$", "")
	local campos, desde = {}, 1
	while true do
		local p = s:find("^", desde, true)
		if not p then campos[#campos + 1] = s:sub(desde); break end
		campos[#campos + 1] = s:sub(desde, p - 1)
		desde = p + 1
	end
	if campos[1] ~= "WGM1" then return nil, "no es un texto de Wargames Macros" end
	local n = tonumber(campos[2])
	if not n or #campos < 2 + n * 3 then return nil, "el texto está incompleto" end
	local lista = {}
	for k = 0, n - 1 do
		local base = 3 + k * 3
		local m = { n = Des(campos[base]):sub(1, 16), i = Des(campos[base + 1]), t = Des(campos[base + 2]) }
		if m.i == "" then m.i = nil end
		lista[#lista + 1] = m
	end
	return lista
end

-- ---------------------------------------------------------------- envío con freno

local cola = {}
local envio = CreateFrame("Frame")
local espera = 0
envio:Hide()
envio:SetScript("OnUpdate", function(self, e)
	espera = espera - e
	if espera > 0 then return end
	local m = table.remove(cola, 1)
	if not m then self:Hide(); return end
	SendAddonMessage(PREFIJO, m[1], m[2], m[3])
	espera = 0.12
end)
local function Mandar(msg, canal, destino)
	cola[#cola + 1] = { msg, canal, destino }
	envio:Show()
end

local function NuevoId()
	local t = {}
	for i = 1, 5 do t[i] = string.char(math.random(97, 122)) end
	return table.concat(t)
end

-- canal: "WHISPER" (con destino), "PARTY", "RAID", "GUILD"
function C:Enviar(lista, canal, destino)
	if #lista == 0 then A:Print("elige al menos un macro."); return end
	if canal == "WHISPER" then
		destino = A.Trim(destino)
		if destino == "" then A:Print("escribe el nombre del personaje."); return end
		destino = destino:sub(1, 1):upper() .. destino:sub(2)
		if destino == UnitName("player") then A:Print("no puedes compartir contigo mismo."); return end
	elseif canal == "GUILD" and not IsInGuild() then A:Print("no estás en una hermandad."); return
	elseif canal == "RAID" and GetNumRaidMembers() == 0 then A:Print("no estás en banda."); return
	elseif canal == "PARTY" and GetNumPartyMembers() == 0 then A:Print("no estás en grupo."); return end
	local datos = C.Empaquetar(lista)
	local id = NuevoId()
	local partes = math.ceil(#datos / TROZO)
	Mandar(table.concat({ "H", id, partes, #lista, A.VERSION }, "\t"), canal, destino)
	for i = 1, partes do
		Mandar(table.concat({ "D", id, i, datos:sub((i - 1) * TROZO + 1, i * TROZO) }, "\t"), canal, destino)
	end
	local a = canal == "WHISPER" and destino or ({ PARTY = "el grupo", RAID = "la banda", GUILD = "la hermandad" })[canal]
	A:Print(("enviando %d macro%s a %s..."):format(#lista, #lista == 1 and "" or "s", a))
	if canal == "WHISPER" and not C.conocidos[destino] then
		A:Despues(4, function()
			if not C.conocidos[destino] then
				A:Print(destino .. " aún no ha respondido. Si no tiene Wargames Macros, usa «Exportar» y pásale el texto.")
			end
		end)
	end
end

-- ---------------------------------------------------------------- quién tiene el addon

function C:Buscar(avisar)
	if IsInGuild() then SendAddonMessage(PREFIJO, "P", "GUILD") end
	if GetNumRaidMembers() > 0 then SendAddonMessage(PREFIJO, "P", "RAID")
	elseif GetNumPartyMembers() > 0 then SendAddonMessage(PREFIJO, "P", "PARTY") end
	if avisar then
		A:Despues(3, function()
			local n = {}
			for nombre in pairs(C.conocidos) do n[#n + 1] = nombre end
			table.sort(n)
			A:Print(#n > 0 and ("con el addon: " .. table.concat(n, ", ")) or "nadie más con el addon en tu hermandad o grupo.")
		end)
	end
end

function C:Conocidos()
	local n = {}
	for nombre in pairs(C.conocidos) do n[#n + 1] = nombre end
	table.sort(n)
	return n
end

-- ---------------------------------------------------------------- recepción

local buffers = {}

local function EsConocido(nombre)
	for i = 1, GetNumFriends() do if GetFriendInfo(i) == nombre then return true end end
	if IsInGuild() then
		for i = 1, GetNumGuildMembers(true) do if GetGuildRosterInfo(i) == nombre then return true end end
	end
	for i = 1, GetNumRaidMembers() do if UnitName("raid" .. i) == nombre then return true end end
	for i = 1, GetNumPartyMembers() do if UnitName("party" .. i) == nombre then return true end end
end

local function Admite(de)
	local modo = A.db.aceptar
	if modo == "nadie" then return false end
	if modo == "conocidos" then return EsConocido(de) end
	return true
end

function C:Responder(de, id, ok, n)
	SendAddonMessage(PREFIJO, table.concat({ "K", id, ok and 1 or 0, n or 0 }, "\t"), "WHISPER", de)
end

local function Completo(de, b)
	local lista = C.Desempaquetar(table.concat(b.trozos))
	if not lista then return end
	A:Revisar(lista, de, b.id)
end

local function AlRecibir(msg, canal, de)
	if de == UnitName("player") then return end
	local tipo, a, b2, c, d = strsplit("\t", msg, 5)
	if tipo == "P" then
		C.conocidos[de] = C.conocidos[de] or { visto = time() }
		SendAddonMessage(PREFIJO, "Y\t" .. A.VERSION, "WHISPER", de)
	elseif tipo == "Y" then
		C.conocidos[de] = { version = a, visto = time() }
	elseif tipo == "H" then
		C.conocidos[de] = C.conocidos[de] or { version = d, visto = time() }
		if not Admite(de) then return end
		buffers[de .. a] = { id = a, partes = tonumber(b2) or 0, trozos = {}, llegados = 0, desde = GetTime() }
	elseif tipo == "D" then
		local buf = buffers[de .. a]
		local n = tonumber(b2)
		if not buf or not n or buf.trozos[n] then return end
		buf.trozos[n] = c or ""
		buf.llegados = buf.llegados + 1
		if buf.llegados >= buf.partes then
			buffers[de .. a] = nil
			Completo(de, buf)
		end
	elseif tipo == "K" then
		if b2 == "1" then A:Print(("%s aceptó %s macro(s)."):format(de, c or "?"))
		else A:Print(de .. " rechazó los macros.") end
	elseif tipo == "R" then
		local p = A.db.publicados[a or ""]
		if p then C:Enviar({ p }, "WHISPER", de)
		else SendAddonMessage(PREFIJO, "X\t" .. (a or ""), "WHISPER", de) end
	elseif tipo == "X" then
		A:Print(de .. " ya no comparte el macro «" .. (a or "?") .. "».")
	end
end

-- limpia paquetes que se quedaron a medias
local limpia = CreateFrame("Frame")
local tLimpia = 0
limpia:SetScript("OnUpdate", function(_, e)
	tLimpia = tLimpia + e
	if tLimpia < 30 then return end
	tLimpia = 0
	local ahora = GetTime()
	for k, b in pairs(buffers) do if ahora - b.desde > 120 then buffers[k] = nil end end
end)

-- ---------------------------------------------------------------- enlaces en el chat

-- Se escribe en el chat «[Macro WGM: Nombre]»; quien tiene el addon lo ve como enlace y al pulsarlo lo pide
local MARCA = "%[Macro WGM: ([^%]]+)%]"

function C:Publicar(m, canal)
	A.db.publicados[m.n] = { n = m.n, i = m.i, t = m.t }
	local texto = "[Macro WGM: " .. m.n .. "]"
	if canal == "GUILD" and not IsInGuild() then A:Print("no estás en una hermandad."); return end
	SendChatMessage(texto, canal)
end

local function Filtro(self, event, msg, autor, ...)
	if not msg:find("[Macro WGM:", 1, true) then return false end
	local nuevo = msg:gsub(MARCA, function(nombre)
		return "|cffd4a017|Hwgm:" .. autor .. ":" .. nombre .. "|h[Macro: " .. nombre .. "]|h|r"
	end)
	return false, nuevo, autor, ...
end

function C:Iniciar()
	local f = CreateFrame("Frame")
	f:RegisterEvent("CHAT_MSG_ADDON")
	f:SetScript("OnEvent", function(_, _, prefijo, msg, canal, de)
		if prefijo == PREFIJO and msg and de then AlRecibir(msg, canal, de) end
	end)
	A.db.publicados = A.db.publicados or {}
	for _, ev in ipairs({ "CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_GUILD", "CHAT_MSG_OFFICER", "CHAT_MSG_PARTY",
		"CHAT_MSG_PARTY_LEADER", "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER", "CHAT_MSG_WHISPER", "CHAT_MSG_WHISPER_INFORM",
		"CHAT_MSG_CHANNEL" }) do
		ChatFrame_AddMessageEventFilter(ev, Filtro)
	end
	local orig = SetItemRef
	SetItemRef = function(link, texto, boton, ...)
		local autor, nombre = (link or ""):match("^wgm:([^:]+):(.+)$")
		if autor then
			if autor == UnitName("player") then A:Print("es tu propio macro.")
			else
				SendAddonMessage(PREFIJO, "R\t" .. nombre, "WHISPER", autor)
				A:Print(("pidiendo «%s» a %s..."):format(nombre, autor))
			end
			return
		end
		return orig(link, texto, boton, ...)
	end
	A:Despues(8, function() C:Buscar(false) end)
end
