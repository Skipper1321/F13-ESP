--[[
  F13 ESP + Quick Actions, v6 (Matcha)

  Shows items, drawers, objectives, traps and Jason's distance. Players are
  handled by Matcha's native ESP. It also speeds up repairs and drawers, and
  breaks you free when you are grabbed or stunned.

  START     join a match and run:
            loadstring(game:HttpGet("https://raw.githubusercontent.com/Skipper1321/F13-ESP/refs/heads/main/F13_ESP.lua"))()
            It loads itself again in every match
  SETTINGS  Matcha menu (Insert), F13 tab
  KEYS      RShift players, RCtrl items, K knives, O objectives, T traps,
            J radar, I quick actions, U break free, G stamina drain
  STOP      _G.F13_ESP.stop()

  No data collection. The only thing it downloads is itself, from the link
  above. It only writes its settings and its auto-load files
  (F13_ESP_config.txt, F13_ESP_auto.txt, F13_carga.luau).
]]

local Players    = game:GetService("Players")
local RunService = game:GetService("RunService")
local lp         = Players.LocalPlayer
local MI_NOMBRE  = lp.Name

local floor, sqrt, tan, rad, min, max, abs = math.floor, math.sqrt, math.tan, math.rad, math.min, math.max, math.abs
local clock, vec2, rgb = os.clock, Vector2.new, Color3.fromRGB

local BUDGET       = 0.0015
local ITEMS_DT     = 0.5
local REVISAR_DT   = 0.03
local PLAYERS_DT   = 0.4
local OBJ_DT       = 5
local MAPA_DT      = 10
local TECLAS_DT    = 1/30
local MAX_TEXTOS   = 400

local ARCH_CFG = "F13_ESP_config.txt"
local DE_FABRICA = {
	players=true, nativo=true, radar=true, avisoJason=25,
	item=true, repuesto=true, arma=true, util=true, otro=true, knife=true, trap=true, obj=true,
	instant=true, marcas=true, legit=false, holdArreglo=0.5, holdCajon=0.1,
	zafar=true, stunJason=true, sinCaidas=true, stam=false, gasto=0,
	panel=true, teclas=true, tamItem=10, tamGrande=13,
}
local LIMITES = {
	avisoJason={10,100}, holdArreglo={0.1,15}, holdCajon={0.1,1}, gasto={0,100}, tamItem={8,20}, tamGrande={8,24},
}

local C = {
	jason=rgb(255,45,45), couns=rgb(70,200,255), cerca=rgb(255,25,25), lejos=rgb(255,85,85),
	arma=rgb(210,210,210), piro=rgb(255,150,40), bateria=rgb(255,225,60), gas=rgb(255,90,40),
	llaves=rgb(120,255,180), helice=rgb(90,255,90), fusible=rgb(200,120,255), policia=rgb(255,70,70),
	tommy=rgb(160,255,90), trap=rgb(255,40,40), botiquin=rgb(255,120,170), sueter=rgb(255,205,150),
	otro=rgb(235,235,235), on=rgb(70,180,90), off=rgb(70,70,82), blanco=rgb(255,255,255),
}
local LLAVES = "CarKeys_C"
local ITEMS = {
	CounselorMachete_C={"Machete",C.arma,"arma"}, CounselorTwoHandedAxe_C={"Axe",C.arma,"arma"},
	BaseballBat_C={"Bat",C.arma,"arma"}, Wrench_C={"Wrench",C.arma,"arma"}, Pipe_C={"Pipe",C.arma,"arma"},
	Poker_C={"Poker",C.arma,"arma"}, FryingPan_C={"Frying pan",C.arma,"arma"}, CookingPot_C={"Pot",C.arma,"arma"},
	Shotgun_C={"Shotgun",C.arma,"arma"}, GruntRifle_C={"Rifle",C.arma,"arma"}, Branch_C={"Branch",C.arma,"arma"},
	["2x4_C"]={"Plank",C.arma,"arma"},
	BP_CarBattery_C={"BATTERY",C.bateria,"repuesto"}, CarGasCan_C={"GAS",C.gas,"repuesto"},
	[LLAVES]={"KEYS",C.llaves,"repuesto",true},
	BoatPropeller_C={"PROPELLER",C.helice,"repuesto"}, PhoneBoxFuse_C={"FUSE",C.fusible,"repuesto"},
	BP_FirstAid_C={"MEDKIT",C.botiquin,"util"}, PamelasSweater_C={"PAMELA SWEATER",C.sueter,"util"},
	BP_PocketKnife_C={"Pocket knife",C.arma,"util"}, FlareGun_C={"Flare gun",C.piro,"util"}, BP_Firecracker_C={"Firecrackers",C.piro,"util"},
	Map_C={"Map",C.otro,"otro"}, WalkieTalkie_C={"Walkie",C.otro,"otro"}, JFrost_MaskPickup_C={"Mask",C.otro,"otro"},
	ThrowingKnifePickup_C={"Throwing knives",C.arma,"knife"}, BearTrap_C={"TRAP",C.trap,"trap"},
}
local GRUPOS_ITEM = { "repuesto", "arma", "util", "otro" }
local OBJECTIVES = {
	PolicePhone_BP_C={"POLICE PHONE",C.policia}, PhoneJunctionBox_BP_C={"PHONE BOX",C.policia},
	HunterCBRadio_C={"TOMMY RADIO",C.tommy},
}
local ATTR_JASON = { "KillerKills", "KillerWeapon", "MaskOn" }
local ES_PARTE   = { Part=true, MeshPart=true, UnionOperation=true, WedgePart=true, CornerWedgePart=true, TrussPart=true }
local ES_GRUPO   = { Model=true, Folder=true }

if _G.F13_ESP and _G.F13_ESP.andando then
	local ok, si = pcall(_G.F13_ESP.andando)
	if ok and si then
		pcall(notify, "Already running, no need to load it again", "F13", 4)
		print("[F13 ESP v6] already running, not loaded again")
		return
	end
end
if _G.F13_ESP and _G.F13_ESP.stop then pcall(_G.F13_ESP.stop) end

local running, lastErr = true, nil
local cfg, ver = {}, {}
local pedido = {}
local fN, fT0, dSum, dMax, fondoMax = 0, clock(), 0, 0, 0

local function pedir(donde, f, ...)
	local ok, v = pcall(f, ...)
	if ok then return v end 
	lastErr = donde..": "..tostring(v)
	return nil
end

local function recalcular()
	for _, g in ipairs(GRUPOS_ITEM) do ver[g] = cfg.item and cfg[g] end
	ver.knife, ver.trap, ver.obj = cfg.knife, cfg.trap, cfg.obj
end
local function cargarCfg()
	for k, v in pairs(DE_FABRICA) do cfg[k] = v end
	for linea in (isfile(ARCH_CFG) and readfile(ARCH_CFG) or ""):gmatch("[^\r\n]+") do
		local k, v = linea:match("^(%w+)=(.+)$")
		local tipo, n, lim = type(k and cfg[k]), tonumber(v), LIMITES[k or ""]
		if tipo == "boolean" then cfg[k] = v == "true"
		elseif tipo == "number" and n and lim then cfg[k] = max(lim[1], min(lim[2], n)) end
	end
end
local function guardarCfg()
	local l = {}
	for k, v in pairs(cfg) do l[#l+1] = k.."="..tostring(v) end
	table.sort(l)
	writefile(ARCH_CFG, table.concat(l, "\n"))
end
pedir("ajustes", cargarCfg)
recalcular()

local PIDE = {
	tamItem="tam", tamGrande="tam", instant="mapa", holdArreglo="mapa", holdCajon="mapa", marcas="mapa", legit="mapa", players="nativo", nativo="nativo",
}
local MENU = type(UI) == "table" and UI or nil
local function cambiar(k, v, desdeMenu)
	if cfg[k] == v then return end
	cfg[k] = v
	recalcular()
	pedido.guardar, pedido.panel = true, true
	if PIDE[k] then pedido[PIDE[k]] = true end
	if MENU and not desdeMenu then pedir("menu", MENU.SetValue, "f13_"..k, v) end
end

local Replicado = game:GetService("ReplicatedStorage")
local MI_SERVER, MI_LUGAR = game.JobId, workspace.Address
local enPartida, cerrado = true, false
local function mismoServer() return game.JobId == MI_SERVER and workspace.Address == MI_LUGAR end
local function sigueVivo()
	local cam = workspace.CurrentCamera
	return workspace.Parent ~= nil and cam ~= nil and cam.Parent ~= nil and lp.Parent ~= nil
end
local function sePuede(o)
	if cerrado then return false end
	local ok, si = pcall(mismoServer)
	if not ok or not si then cerrado = true; return false end
	local ok2, vivo = pcall(sigueVivo)
	return ok2 and vivo and (o == nil or o.Parent ~= nil)
end

local function nuevoRitmo()
	local r = { t = clock() }
	function r.arrancar() r.t = clock() end
	function r.cortar()
		local d = clock() - r.t
		if d >= BUDGET then
			if d > fondoMax then fondoMax = d end
			task.wait()
			r.t = clock()
		end
	end
	return r
end

local function hijos(o) return o:GetChildren() end
local function hijo(o, nombre) return o:FindFirstChild(nombre) end

local function partePrincipal(o)
	if ES_PARTE[o.ClassName] then return o end
	local pp = o.PrimaryPart
	if pp then return pp end
	for _, d in ipairs(o:GetDescendants()) do if ES_PARTE[d.ClassName] then return d end end
	return nil
end
local function parteReparacion(o)
	for _, d in ipairs(o:GetDescendants()) do
		if ES_PARTE[d.ClassName] and d.Name:find("Repair", 1, true) then return d end
	end
	return partePrincipal(o)
end
local function buscarMapa()
	for _, c in ipairs(workspace:GetChildren()) do
		if c:FindFirstChild("Repairables") then return c end
	end
	return nil
end
local function esJason(ch, cual)
	if cual then return ch:GetAttribute(ATTR_JASON[cual]) ~= nil end
	for i = 1, #ATTR_JASON do
		if ch:GetAttribute(ATTR_JASON[i]) ~= nil then return true end
	end
	return false
end
local function defDe(ic)
	local d = ITEMS[ic]
	if not d then
		local nombre = tostring(ic):gsub("^BP_", ""):gsub("_C$", "")
		d = { nombre, C.otro, "otro" }
		ITEMS[ic] = d
	end
	return d
end

local todos, libres = {}, {}
local function vestirTexto(t, grande, label, color)
	t.grande = grande
	t.d.Size = grande and cfg.tamGrande or cfg.tamItem
	t.d.Text = label; t.d.Color = color
end
local function aplicarTam()
	for _, t in ipairs(todos) do t.d.Size = t.grande and cfg.tamGrande or cfg.tamItem end
end
local function tomarTexto(grande, label, color)
	if not running then return nil end
	local t = table.remove(libres)
	if not t then
		if #todos >= MAX_TEXTOS then return nil end
		local d = Drawing.new("Text")
		d.Center = true; d.Outline = true; d.Visible = false
		t = { d=d, vis=false, x=-1, y=-1 }
		todos[#todos+1] = t
	end
	vestirTexto(t, grande, label, color)
	return t
end
local function ocultar(t)
	if t.vis then t.vis = false; t.d.Visible = false end
end
local function soltarTexto(t)
	if t then ocultar(t); libres[#libres+1] = t end
end
local function ponerEn(t, x, y)
	if abs(x - t.x) > 0.5 or abs(y - t.y) > 0.5 then
		t.x, t.y = x, y
		t.d.Position = vec2(x, y)
	end
	if not t.vis then t.vis = true; t.d.Visible = true end
end

local arr = {}
local gente, listaGente, jason = {}, {}, nil
local yo, turno = {}, 0

local function vestir(g)
	if cfg.nativo then
		g.label = g.jason and "JASON" or g.llaves and "KEYS" or ""
	else
		g.label = (g.jason and "JASON  " or "")..g.name..(g.llaves and "  [KEYS]" or "")
	end
	local color = g.jason and C.jason or cfg.nativo and C.llaves or C.couns
	if g.txt then vestirTexto(g.txt, true, g.label, color)
	else g.txt = tomarTexto(true, g.label, color) end
end

local renombradas = 0
local function cabeza(ch)
	local h = ch:FindFirstChild("Head")
	if h then
		if h.ClassName == "Part" then renombradas = renombradas + 1 end
		return h
	end
	h = ch:FindFirstChild("CapsuleTop")
	if h and cfg.nativo and cfg.players and enPartida and sePuede(h) then
		h.Name = "Head"
		renombradas = renombradas + 1
	end
	return h
end
local function devolverCabeza(ch)
	if ch:FindFirstChild("CapsuleTop") then return end
	for _, o in ipairs(ch:GetChildren()) do
		if o.Name == "Head" and o.ClassName == "Part" then
			if sePuede(o) then o.Name = "CapsuleTop" end
			return
		end
	end
end
local function devolverCabezas()
	if renombradas == 0 then return end
	for _, g in ipairs(listaGente) do pcall(devolverCabeza, g.inst) end
	renombradas = 0
end

local function leerJugador(p, vistos)
	local nombre, ch = p.Name, p.Character
	local vivo = ch ~= nil and ch.Parent ~= nil
	if nombre == MI_NOMBRE then
		local id = vivo and ch.Address or nil
		if id ~= yo.char then yo = id and { char=id, inst=ch, jason=esJason(ch) } or {}
		elseif id then yo.inst = ch end
		return
	end
	local root = vivo and ch:FindFirstChild("HumanoidRootPart") or nil
	if not root then return end
	local uid, id = p.UserId, ch.Address
	vistos[uid] = true
	local g = gente[uid]
	if not g or g.char ~= id then
		local nuevo = { char=id, inst=ch, name=nombre, root=root, head=cabeza(ch), jason=esJason(ch),
			muerto=false, llaves=false, txt=g and g.txt or nil }
		vestir(nuevo)
		gente[uid] = nuevo
	elseif not g.head then
		g.head = cabeza(ch)
	end
end

local function mirarJason(g, cual)
	if g.jason or not esJason(g.inst, cual) then return end
	g.jason = true
	if g ~= yo then vestir(g) end
end
local function mirarMuerto(g)
	if g ~= yo then g.muerto = g.inst:GetAttribute("Dead") == true end
end
local function mirarLlaves(g)
	if g == yo then return end
	local s = g.inst:GetAttribute("SmallItemClasses")
	local tiene = type(s) == "string" and s:find(LLAVES, 1, true) ~= nil
	if tiene ~= g.llaves then g.llaves = tiene; vestir(g) end
end
local MIRADAS = { mirarJason, mirarMuerto, mirarLlaves }

local function mirarAlguien(r)
	local n = #listaGente + 1
	turno = turno + 1
	local g    = listaGente[turno % n + 1] or yo
	local cual = floor(turno / n) % #ATTR_JASON + 1
	if not g.inst then return end
	for i = 1, #MIRADAS do
		pedir("jugadores", MIRADAS[i], g, cual)
		r.cortar()
		if not running then return end
	end
end

local function actualizarGente(r)
	local ps = pedir("jugadores", function() return Players:GetPlayers() end)
	if not ps then return end
	local vistos = {}
	for i = 1, #ps do
		pedir("jugadores", leerJugador, ps[i], vistos)
		r.cortar()
		if not running then return end
	end
	local lista, j = {}, nil
	for uid, g in pairs(gente) do
		if vistos[uid] then
			lista[#lista+1] = g
			if g.jason then j = g end
		else
			soltarTexto(g.txt)
			gente[uid] = nil
		end
	end
	listaGente, jason = lista, j
	if renombradas > 0 and not (cfg.nativo and cfg.players) then devolverCabezas() end
	mirarAlguien(r)
end

local function aplicarNativo()
	if cfg.nativo and cfg.players then
		for _, g in ipairs(listaGente) do g.head = pedir("nativo", cabeza, g.inst) or g.head end
	else
		devolverCabezas()
	end
	for _, g in ipairs(listaGente) do pedir("nativo", vestir, g) end
end

local items, listaItems, iRev = {}, {}, 0

function arr.mirarMano(it)
	it.held, it.lleva = false, false
	local uid = it.inst:GetAttribute("HeldBy")
	if uid == nil then return end
	local mio  = uid == lp.UserId
	local g    = mio and yo or gente[uid]
	local ch   = g and g.inst
	if not ch or ch:GetAttribute("EquippedItem") ~= it.class then return end
	local root = g.root or ch:FindFirstChild("HumanoidRootPart")
	local a, b = root and root.Position, it.part.Position
	if not a or not b or abs(a.X-b.X) + abs(a.Y-b.Y) + abs(a.Z-b.Z) > 12 then return end
	it.held, it.lleva = true, not mio and it.kind == "repuesto"
end

local function leerItem(o, vistos)
	local id = o.Address
	if not id then return end
	vistos[id] = true
	local it = items[id]
	if not it then
		local ic   = o:GetAttribute("ItemClass")
		local part = ic and partePrincipal(o) or nil
		local p    = part and part.Position or nil
		if not p then return end
		local def = defDe(ic)
		it = { inst=o, part=part, class=ic, kind=def[3], x=p.X, y=p.Y, z=p.Z,
			held=false, lleva=false, txt=tomarTexto(def[4], def[1], def[2]) }
		items[id] = it
		listaItems[#listaItems+1] = it
		arr.mirarMano(it)
		return
	end
	local p = it.part.Position
	local movio = p ~= nil and abs(p.X-it.x) + abs(p.Y-it.y) + abs(p.Z-it.z) > 0.5
	if movio then it.x, it.y, it.z = p.X, p.Y, p.Z end
	if movio or it.held then arr.mirarMano(it) end
end

local function actualizarItems(r)
	local di = pedir("items", hijo, workspace, "DroppedItems")
	local kids = di and pedir("items", hijos, di) or nil
	if di and not kids then return end
	kids = kids or {}
	local vistos = {}
	for i = 1, #kids do
		pedir("items", leerItem, kids[i], vistos)
		r.cortar()
		if not running then return end
	end
	local borrados = false
	for id, it in pairs(items) do
		if not vistos[id] then
			soltarTexto(it.txt)
			items[id] = nil
			borrados = true
		end
	end
	if borrados then
		local l = {}
		for _, it in pairs(items) do l[#l+1] = it end
		listaItems = l
	end
end

local function revisarUno()
	local n = #listaItems
	if n == 0 then return end
	iRev = iRev % n + 1
	local it = listaItems[iRev]
	local ic = it.inst:GetAttribute("ItemClass")
	if ic ~= nil and ic ~= it.class then
		local def = defDe(ic)
		it.class, it.kind = ic, def[3]
		it.part = partePrincipal(it.inst) or it.part
		if it.txt then vestirTexto(it.txt, def[4], def[1], def[2]) end
	end
	arr.mirarMano(it)
end

local objs, listaObj = {}, {}

local function leerObjetivo(o, vistos)
	local id = o.Address
	if not id then return end
	vistos[id] = true
	if objs[id] ~= nil then return end
	local rc = o:GetAttribute("RepairActorClass")
	if rc == nil then return end
	local def = OBJECTIVES[rc]
	if not def then objs[id] = false; return end
	local part = parteReparacion(o)
	local p = part and part.Position or nil
	if not p then return end
	objs[id] = { kind="obj", x=p.X, y=p.Y, z=p.Z, txt=tomarTexto(true, def[1], def[2]) }
end

local function actualizarObjetivos(r)
	local map  = pedir("objetivos", buscarMapa)
	local rep  = map and pedir("objetivos", hijo, map, "Repairables") or nil
	local kids = rep and pedir("objetivos", hijos, rep) or {}
	local vistos = {}
	for i = 1, #kids do
		pedir("objetivos", leerObjetivo, kids[i], vistos)
		r.cortar()
		if not running then return end
	end
	local l = {}
	for id, ob in pairs(objs) do
		if not vistos[id] then
			if ob then soltarTexto(ob.txt) end
			objs[id] = nil
		elseif ob then
			l[#l+1] = ob
		end
	end
	listaObj = l
end

local holds = {}

local function casi(a, b) return abs(a - b) < 1e-4 end
local function tocarHold(o, cuanto, parte)
	if not enPartida then return end
	local h = o:GetAttribute("HoldTimeLimit")
	if type(h) ~= "number" then return end
	local id = o.Address
	local x  = holds[id]
	local orig   = x and casi(h, x.puesto) and x.orig or h
	local quiero = min(orig, parte and orig * parte or cuanto)
	if casi(h, quiero) or not sePuede(o) then return end
	holds[id] = { inst=o, orig=orig, puesto=quiero }
	o:SetAttribute("HoldTimeLimit", quiero)
end
local function devolverUno(x)
	if x.inst.Parent == nil then return end
	local h = x.inst:GetAttribute("HoldTimeLimit")
	if type(h) == "number" and casi(h, x.puesto) and sePuede(x.inst) then x.inst:SetAttribute("HoldTimeLimit", x.orig) end
end
local function devolverHolds()
	for _, x in pairs(holds) do pcall(devolverUno, x) end
	holds = {}
end
arr = {
	mirarMano = arr.mirarMano,
	sinMarcas=false,
	minijuego=false,
	bien=0, raras=false,
	hilo=0, latido=clock(), relanzos=0,
	partes={},
}
function arr.apurable(o) return arr.sinMarcas or o.Name == "Repair_StartVehicleComponent" end
function arr.parte(o)
	if not cfg.legit then return nil end
	if o:GetAttribute("RepairKind") ~= "repair" then return 1 end
	local id = o.Address
	arr.partes[id] = arr.partes[id] or 0.35 + math.random() * 0.07
	return arr.partes[id]
end
function arr.apurar(o) tocarHold(o, cfg.holdArreglo, arr.parte(o)) end
function arr.devolver()
	for id, x in pairs(holds) do
		local ok, nm = pcall(function() return x.inst.Name end)
		if ok and nm:find("^Repair_") and nm ~= "Repair_StartVehicleComponent" then
			pcall(devolverUno, x)
			holds[id] = nil
		end
	end
end

local cajones, listaCajones = {}, {}
local piezas = {}

local function anotarCajon(o, vistos)
	local id = o.Address
	vistos[id] = true
	if cajones[id] then return end
	local ci, ancla = o:FindFirstChild("ContainedItem"), o:FindFirstChild("InteractAnchor")
	local p = ci and ancla and ancla.Position or nil
	if not p then return end
	cajones[id] = { inst=o, ci=ci, mueble=o.Parent.Address, x=p.X, y=p.Y, z=p.Z }
end
local function anotarCartel(o, vistos)
	local id = o.Address
	vistos[id] = true
	if cajones[id] then return end
	local part = partePrincipal(o)
	local p = part and part.Position or nil
	if not p then return end
	local def = defDe("Map_C")
	cajones[id] = { kind=def[3], x=p.X, y=p.Y, z=p.Z, txt=tomarTexto(false, def[1], def[2]) }
end

local function mirarNodo(o, vistos)
	local nm = o.Name
	if ES_GRUPO[o.ClassName] then
		if nm:find("^Drawer") then anotarCajon(o, vistos); return false end
		if nm:find("^MapKiosk") then anotarCartel(o, vistos); return false end
		return nm ~= "Item"
	end
	if nm:find("^Repair_") then
		local id = o.Address
		vistos[id] = true
		piezas[id] = piezas[id] or o
	end
	return false
end

local function recorrerMapa(r)
	local map = pedir("mapa", buscarMapa)
	local vistos, cola, fallo = {}, {}, false
	for _, n in ipairs({ "Repairables", "Spawned" }) do
		local c = map and pedir("mapa", hijo, map, n) or nil
		if c then cola[#cola+1] = c end
	end
	while #cola > 0 do
		local kids = pedir("mapa", hijos, table.remove(cola))
		if not kids then fallo = true; kids = {} end
		for i = 1, #kids do
			local sigue = pedir("mapa", mirarNodo, kids[i], vistos)
			if sigue == nil then fallo = true elseif sigue then cola[#cola+1] = kids[i] end
			r.cortar()
			if not running then return true end
		end
	end
	if not fallo then
		for id, c in pairs(cajones) do
			if not vistos[id] then
				c.fuera = true
				soltarTexto(c.txt)
				cajones[id] = nil
			end
		end
		for id in pairs(piezas) do
			if not vistos[id] then piezas[id] = nil end
		end
	end
	local l = {}
	for _, c in pairs(cajones) do l[#l+1] = c end
	listaCajones = l
	return map ~= nil
end

local function leerCajon(c)
	local it = c.ci.Value
	local padre = it and it.Parent or nil
	local id = padre and padre.Address == c.mueble and it.Address or nil
	if id == c.item then return end
	soltarTexto(c.txt)
	c.txt, c.item = nil, nil
	local ic = id and it:GetAttribute("ItemClass") or nil
	if not ic then return end
	local def = defDe(ic)
	c.item, c.kind = id, def[3]
	c.txt = tomarTexto(def[4], def[1].." (drawer)", def[2])
	if cfg.instant then tocarHold(c.inst, cfg.holdCajon) end
end
local function actualizarCajones(r)
	local lista = listaCajones
	for i = 1, #lista do
		local c = lista[i]
		if c.ci and not c.fuera then
			pedir("cajones", leerCajon, c)
			r.cortar()
			if not running then return end
		end
	end
end

local function ponerHolds(r)
	for _, o in pairs(piezas) do
		if not arr.minijuego and pedir("instant", arr.apurable, o) then pedir("instant", arr.apurar, o) end
		r.cortar()
		if not running or not cfg.instant then return end
	end
	for _, c in ipairs(listaCajones) do
		if c.item then
			pedir("instant", tocarHold, c.inst, cfg.holdCajon)
			r.cortar()
			if not running or not cfg.instant then return end
		end
	end
end

local NUM, BOOL   = 3, 1
local LECTURA     = { [NUM]="double", [BOOL]="int" }
local GASTO       = 3.5
local MARGEN      = 1.06
local MIEDO_FIJO  = 4
local FRENO       = 8
local REPUESTO    = 15
local VACIADO     = 20
local GOLPE       = 1e6
local ESCANEO_MIN = 30
local CLAVES = {
	depleteRate=true, forceStumble=true, refillRate=true, fearRefill=true, statMod=true,
	sprinting=true, running=true, walking=true, crouching=true, idle=true, minThreshold=true,
}
local MARCAS = {
	minPipCount={ 5, -100 }, maxPipCount={ 10, -100 }, randomizePips={ 0, 1 },
}
local mem = { v=9, tablas={}, marcas={}, barras={}, listos={}, intentos=0, ultimo=-math.huge, estado="waiting for character" }
do
	local m = _G.F13_MEM
	if m and m.job == game.JobId and m.mem.v == mem.v then mem = m.mem end
end

local function leerNum(tipo, dir)
	local v = memory_read(tipo, dir)
	return type(v) == "number" and v or nil
end
local function mismaCasilla(s)
	return leerNum("int", s.addr + 12) == s.tt and leerNum("uintptr_t", s.addr + 16) == s.key
end
local function casilla(addr, tt)
	local s = { addr=addr, tt=tt, key=leerNum("uintptr_t", addr + 16), orig=leerNum(LECTURA[tt], addr) }
	if s.key and s.key ~= 0 and s.orig and mismaCasilla(s) then return s end
	return nil
end
local function leerCasilla(s)
	return mismaCasilla(s) and leerNum(LECTURA[s.tt], s.addr) or nil
end
local function ponerValor(s, quiero)
	local ok, v = pcall(leerCasilla, s)
	if not ok or not v then return false end
	if v ~= quiero and (v == s.orig or v == s.puesto) and sePuede() then
		memory_write(LECTURA[s.tt], s.addr, quiero)
		s.puesto = quiero
		v = leerCasilla(s)
	end
	return v == quiero
end
local function esDeFabrica(s, normal, igual)
	if s and not igual then s.puesto, s.orig = s.orig, normal end
end

local function nombreClave(addr)
	local p = leerNum("uintptr_t", addr + 16)
	if not p or p < 65536 or p > 2^47 then return nil end
	local s = {}
	for i = 0, 4 do
		local v = leerNum("int", p + 24 + i*4)
		if not v then return nil end
		v = v % 4294967296
		for _ = 1, 4 do
			local b = v % 256
			if b < 32 or b > 126 then return table.concat(s) end
			s[#s+1] = string.char(b)
			v = floor(v / 256)
		end
	end
	return table.concat(s)
end
local function tablaDe(addr)
	local t = {}
	for d = 0, 15 do
		for lado = 1, d == 0 and 1 or 2 do
			local a = addr + (lado == 1 and d or -d) * 32
			local ok, tt = pcall(leerNum, "int", a + 12)
			if ok and tt and LECTURA[tt] then
				local ok2, n = pcall(nombreClave, a)
				if ok2 and n and CLAVES[n] and not t[n] then t[n] = casilla(a, tt) end
			end
		end
	end
	return t
end

local function vecina(addr, nombre, lejos)
	for d = 1, lejos do
		for lado = -1, 1, 2 do
			local a = addr + lado * d * 32
			local ok, n = pcall(nombreClave, a)
			if ok and n == nombre and leerNum("int", a + 12) == NUM then return casilla(a, NUM) end
		end
	end
	return nil
end

local cuenta = { v=50, t=0, barras={}, cansado=false, freno=0, meta=REPUESTO, sorda=0 }

local function ponerStamina(prendida)
	local f   = prendida and cfg.stam and not cuenta.cansado and cfg.gasto / 100 or 1
	local sin = prendida and cfg.sinCaidas
	if sin and f >= 1 then f = MARGEN end
	local bien = 0
	for _, t in ipairs(mem.tablas) do
		local a = ponerValor(t.depleteRate, t.depleteRate.orig * f)
		local b = not t.forceStumble or ponerValor(t.forceStumble, sin and 0 or t.forceStumble.orig)
		if a and b then bien = bien + 1 end
	end
	return bien
end
local function ponerMarcas(sacadas)
	local bien = 0
	for _, m in ipairs(mem.marcas) do
		if ponerValor(m.s, sacadas and m.nuevo or m.s.orig) then bien = bien + 1 end
	end
	return bien
end

function arr.repasar()
	local quiero = cfg.instant and cfg.marcas and not arr.raras
	if not quiero and arr.sinMarcas then arr.sinMarcas = false; arr.devolver() end
	arr.bien = pedir("marcas", ponerMarcas, quiero) or 0
	local tipos = {}
	for _, m in ipairs(mem.marcas) do tipos[m.clave] = true end
	local listo = quiero and arr.bien == #mem.marcas and tipos.minPipCount and tipos.maxPipCount and tipos.randomizePips or false
	if listo == arr.sinMarcas then return end
	arr.sinMarcas = listo
	if listo then pedido.mapa = true else arr.devolver() end
end
function arr.mirar()
	local pg = lp:FindFirstChild("PlayerGui")
	return pg ~= nil and pg:FindFirstChild("InteractMinigame") ~= nil
end
function arr.vigilar()
	local hay = pedir("marcas", arr.mirar) == true
	if hay == arr.minijuego then return end
	arr.minijuego = hay
	if hay and arr.sinMarcas then
		arr.raras = true
		arr.repasar()
	elseif not hay then pedido.mapa = true end
end

local function miPersonaje()
	return yo.inst:GetAttribute("CharacterId")
end
local function anotarValor(m, tablas, marcas)
	if m.key == "depleteRate" and m.type == "number" then
		local t = tablaDe(m.addr)
		local d = t.depleteRate
		if not d then return end
		esDeFabrica(d, GASTO, abs(d.orig - GASTO) < 0.5 and d.orig ~= GASTO * MARGEN)
		esDeFabrica(t.forceStumble, 1, t.forceStumble and t.forceStumble.orig == 1)
		esDeFabrica(t.minThreshold, 15, t.minThreshold and t.minThreshold.orig == 15)
		tablas[#tablas+1] = t
		return
	end
	if m.key == "staminaMax" then
		local b = m.type == "number" and vecina(m.addr, "stamina", 24) or nil
		if b and b.orig >= 0 and b.orig <= 100 then mem.barras[#mem.barras+1] = b end
		return
	end
	local def = MARCAS[m.key]
	local s = def and (m.type == "number" or m.type == "boolean") and casilla(m.addr, m.type == "number" and NUM or BOOL) or nil
	if not s then return end
	if s.tt == NUM then esDeFabrica(s, def[1], s.orig >= 0 and s.orig <= 50) end
	marcas[#marcas+1] = { s=s, nuevo=def[2], clave=m.key }
end
local function buscarValores(id)
	mem.ultimo   = clock()
	mem.intentos = mem.intentos + 1
	mem.estado   = "searching"
	pcall(notify, "Loading stamina and repairs: freezes for about 8 seconds", "F13", 4)
	task.wait(0.3)
	local res = pedir("memoria", getgc, { "depleteRate", "staminaMax", "minPipCount", "maxPipCount", "randomizePips" })
	if not running then return end
	local tablas, marcas = {}, {}
	mem.barras, mem.miaDe, cuenta.barras = {}, nil, {}
	for _, m in ipairs(res or {}) do pedir("memoria", anotarValor, m, tablas, marcas) end
	mem.tablas, mem.marcas = tablas, marcas
	if #tablas > 0 or mem.intentos >= 2 then mem.listos[id] = true end
	mem.estado = #tablas > 0 and "found" or "values not detected"
	_G.F13_MEM = { job=game.JobId, mem=mem }
end

local function miTabla()
	if mem.mia and mem.miaDe == yo.char then return mem.mia end
	local peor
	for _, t in ipairs(mem.tablas) do
		if t.statMod and t.refillRate and t.fearRefill then
			local ok, v = pcall(leerCasilla, t.fearRefill)
			v = ok and v or nil
			local es
			if mem.mia then es = v and t.miedo and v ~= t.miedo else es = v and v ~= MIEDO_FIJO end
			t.miedo = v or t.miedo
			if es then
				mem.mia, mem.miaDe = t, yo.char
				return t
			end
			if not peor or t.statMod.orig > peor.statMod.orig then peor = t end
		end
	end
	return peor
end
local function cambioPorSegundo(T, n, ch, corre, mueve, agachado, paso)
	local gasta = T.depleteRate.orig
	if corre then return -gasta * n("sprinting") end
	if not mueve then return n("refillRate") * n("fearRefill") * n(agachado and "crouching" or "idle") end
	if agachado then return gasta * n("crouching") end
	if paso == "run" or paso == "slowRun" then return -gasta * n("running") end
	return -gasta * n("walking") * (ch:GetAttribute("CombatStance") == true and 1 or n("fearRefill"))
end
local function frenar()
	for _, t in ipairs(mem.tablas) do ponerValor(t.depleteRate, GOLPE) end
	task.wait(0.1)
	ponerStamina(running)
end
local function dejarCorrer()
	for _, t in ipairs(mem.tablas) do if t.minThreshold then ponerValor(t.minThreshold, 0.01) end end
	task.wait(0.15)
	for _, t in ipairs(mem.tablas) do if t.minThreshold then ponerValor(t.minThreshold, t.minThreshold.orig) end end
end
local function golpeEnBarra(t)
	local baja, vacia, visto = 0, false, false
	for i, b in ipairs(mem.barras) do
		local ok, v = pcall(leerCasilla, b)
		v = ok and v or nil
		if v and (v ~= v or v < 0 or v > 100) then v = nil end
		local antes = cuenta.barras[i]
		if v and antes and t >= cuenta.sorda and antes - v > baja then baja, vacia = antes - v, v <= 0 end
		cuenta.barras[i] = v
		visto = visto or v ~= nil
	end
	return baja, vacia, visto
end
local function barraMinima()
	local m
	for _, v in pairs(cuenta.barras) do if not m or v < m then m = v end end
	return m
end
local function seguirCuenta()
	local T = miTabla()
	if not T then return end
	local t, ch = clock(), yo.inst
	local function n(k) return T[k] and leerCasilla(T[k]) or 0 end
	local mueve, paso, agachado = ch:GetAttribute("MoveInput") == true, ch:GetAttribute("Gait"), ch:GetAttribute("Crouched") == true
	local corre = mueve and not agachado and paso == "sprint"
	local dt    = t - cuenta.t
	if cuenta.t == 0 then
		cuenta.barras = {}
		golpeEnBarra(t)
		cuenta.v, cuenta.cansado = barraMinima() or min(cuenta.v, 50), false
	else
		local baja, vacia = golpeEnBarra(t)
		cuenta.v = cuenta.v + cambioPorSegundo(T, n, ch, corre or dt > 2, mueve, agachado, paso) * n("statMod") * dt
		if vacia and baja > 1.5 then
			cuenta.v, cuenta.cansado, cuenta.meta = 0, true, VACIADO
			ponerStamina(true)
		elseif vacia and not cuenta.cansado then
			cuenta.cansado, cuenta.meta = true, REPUESTO
			ponerStamina(true)
		elseif baja > 3 then
			cuenta.v = cuenta.v - baja
		end
	end
	cuenta.v = max(0, min(100, cuenta.v))
	cuenta.t = t
	if cuenta.cansado and cuenta.v >= cuenta.meta then
		cuenta.cansado = false
		ponerStamina(true)
		dejarCorrer()
	end
	if corre and cuenta.v < FRENO and t >= cuenta.freno then
		if not cuenta.cansado then cuenta.meta = REPUESTO end
		cuenta.cansado, cuenta.freno = true, t + 0.6
		frenar()
		cuenta.barras, cuenta.sorda = {}, clock() + 0.3
	end
end

local cam = workspace.CurrentCamera
local W, H, cx, cy, K = 0, 0, 0, 0, 0
local px, py, pz, rx, ry, rz, ux, uy, uz, lx, ly, lz = 0,0,0, 0,0,0, 0,0,0, 0,0,0

local function leerPantalla()
	cam = workspace.CurrentCamera
	local vp = cam.ViewportSize
	W, H = vp.X, vp.Y
	cx, cy = W*0.5, H*0.5
end
local function leerCamara()
	local cf, fov = cam.CFrame, cam.FieldOfView
	if not cf or not fov or fov <= 0 or H <= 0 then return false end
	local p, r, u, l = cf.Position, cf.RightVector, cf.UpVector, cf.LookVector
	px, py, pz = p.X, p.Y, p.Z
	rx, ry, rz = r.X, r.Y, r.Z
	ux, uy, uz = u.X, u.Y, u.Z
	lx, ly, lz = l.X, l.Y, l.Z
	K = cy / tan(rad(fov) * 0.5)
	return true
end
local function project(wx, wy, wz)
	local dx, dy, dz = wx-px, wy-py, wz-pz
	local z = dx*lx + dy*ly + dz*lz
	if z <= 0.25 then return nil end
	local inv = K / z
	local x = cx + (dx*rx + dy*ry + dz*rz) * inv
	if x < 0 or x > W then return nil end
	local y = cy - (dx*ux + dy*uy + dz*uz) * inv
	if y < 0 or y > H then return nil end
	return x, y
end

local radar = { linea=Drawing.new("Line"), tri=Drawing.new("Triangle"), txt=Drawing.new("Text"), modo=0, col=nil, label="" }
radar.linea.Thickness = 1.5; radar.linea.Visible = false
radar.tri.Filled = true;     radar.tri.Visible = false
radar.txt.Size = 15; radar.txt.Center = true; radar.txt.Outline = true; radar.txt.Visible = false

local function modoRadar(m)
	if radar.modo == m then return end
	radar.modo = m
	radar.linea.Visible = m == 1
	radar.tri.Visible   = m == 2
	radar.txt.Visible   = m ~= 0
end

local function dibujarRadar(j)
	local dx, dy, dz = j.x-px, j.y-py, j.z-pz
	local dist  = floor(sqrt(dx*dx + dy*dy + dz*dz))
	local cerca = dist < cfg.avisoJason
	local col   = cerca and C.cerca or C.lejos
	if radar.col ~= col then
		radar.col = col
		radar.linea.Color = col; radar.tri.Color = col; radar.txt.Color = col
	end
	local label = (cerca and "! JASON " or "JASON ")..dist.."m"
	if radar.label ~= label then radar.label = label; radar.txt.Text = label end

	local x, y = project(j.x, j.y + 1, j.z)
	if x then
		radar.linea.From = vec2(cx, H)
		radar.linea.To = vec2(x, y)
		radar.txt.Position = vec2(x, y + 16)
		modoRadar(1)
		return
	end
	local largo = sqrt(lx*lx + lz*lz)
	local der   = dx*rx + dz*rz
	local ade   = largo > 1e-3 and (dx*lx + dz*lz) / largo or 0
	local m     = sqrt(der*der + ade*ade)
	local vx, vy = 0, 1
	if m > 1e-3 then vx, vy = der/m, -ade/m end
	local radio  = min(W, H) * 0.36
	local ox, oy = cx + vx*radio, cy + vy*radio
	radar.tri.PointA = vec2(ox + vx*17, oy + vy*17)
	radar.tri.PointB = vec2(ox - vx*11 - vy*10, oy - vy*11 + vx*10)
	radar.tri.PointC = vec2(ox - vx*11 + vy*10, oy - vy*11 - vx*10)
	radar.txt.Position = vec2(ox - vx*36, oy - vy*32 - 7)
	modoRadar(2)
end

arr.deJason = { knife=true, trap=true }
local function dibujarLista(lista, soyJason)
	for i = 1, #lista do
		local e = lista[i]
		local t = e.txt
		if t then
			local x, y
			if (not e.held or e.lleva) and ver[e.kind] and (not soyJason or arr.deJason[e.kind]) then
				if e.lleva then
					local p = e.part.Position
					if p then e.x, e.y, e.z = p.X, p.Y, p.Z end
				end
				x, y = project(e.x, e.y, e.z)
			end
			if x then ponerEn(t, x, y) else ocultar(t) end
		end
	end
end

local function dibujar()
	local sube = cfg.nativo and 28 or 14
	for i = 1, #listaGente do
		local g = listaGente[i]
		local x, y
		if not g.muerto and (cfg.players or (cfg.radar and g == jason)) then
			local p = (g.head or g.root).Position
			if p then
				g.x, g.y, g.z = p.X, p.Y, p.Z
				if cfg.players and g.label ~= "" then x, y = project(g.x, g.y + 2.5, g.z) end
			end
		end
		if g.txt then
			if x then ponerEn(g.txt, x, y - sube) else ocultar(g.txt) end
		end
	end
	dibujarLista(listaItems, yo.jason)
	dibujarLista(listaCajones, yo.jason)
	dibujarLista(listaObj, yo.jason)
	if cfg.radar and jason and jason.x and not jason.muerto then dibujarRadar(jason) else modoRadar(0) end
end

local function ocultarTodo()
	for i = 1, #todos do ocultar(todos[i]) end
	modoRadar(0)
end

local FILAS = {
	{ "Players [RShift]", "players", 161 }, { "Items [RCtrl]", "item", 163 }, { "Knives [K]", "knife", 75 },
	{ "Objectives [O]", "obj", 79 }, { "Traps [T]", "trap", 84 }, { "Jason radar [J]", "radar", 74 },
	{ "Quick [I]", "instant", 73 }, { "Stamina [G]", "stam", 71 },
	{ "Break free [U]", "zafar", 85 },
}
local panel = {}
for i, f in ipairs(FILAS) do
	local y = 135 + (i-1)*23
	local bg = Drawing.new("Square")
	bg.Filled = true; bg.Thickness = 1; bg.Size = vec2(170, 19); bg.Position = vec2(12, y); bg.Visible = false
	local tx = Drawing.new("Text")
	tx.Size = 13; tx.Center = true; tx.Outline = true; tx.Position = vec2(97, y+2); tx.Color = C.blanco; tx.Visible = false
	panel[i] = { bg=bg, tx=tx, nombre=f[1], clave=f[2], vk=f[3] }
end
local function pintarPanel()
	for _, b in ipairs(panel) do
		local on, dice = cfg[b.clave], nil
		if b.clave ~= "stam" then dice = on and "ON" or "OFF"
		elseif not on then dice = "normal"
		else dice = string.format("%d%% (real %d)", cfg.gasto, floor(cuenta.v + 0.5)) end
		b.bg.Color = on and C.on or C.off
		b.tx.Text = b.nombre..": "..dice
		b.bg.Visible = cfg.panel; b.tx.Visible = cfg.panel
	end
end
pintarPanel()

local function leerTeclas()
	if not cfg.teclas or not isrbxactive() then return end
	for _, b in ipairs(panel) do
		local abajo = iskeypressed(b.vk) and true or false
		if abajo and not b.antes then cambiar(b.clave, not cfg[b.clave]) end
		b.antes = abajo
	end
end

local PESTANA = "F13"
local menuListo = false

local function tilde(sec, k, texto)
	sec:Toggle("f13_"..k, texto, cfg[k], function(v) cambiar(k, v == true, true) end)
end
local function barra(sec, k, texto)
	local l = LIMITES[k]
	sec:SliderInt("f13_"..k, texto, l[1], l[2], cfg[k], function(v) cambiar(k, floor(v + 0.5), true) end)
end
local function barraFina(sec, k, texto)
	local l = LIMITES[k]
	sec:SliderFloat("f13_"..k, texto, l[1], l[2], cfg[k], "%.1f", function(v) cambiar(k, floor(v*10 + 0.5) / 10, true) end)
end
local function deFabrica()
	for k, v in pairs(DE_FABRICA) do cambiar(k, v) end
end
local function menu(tab)
	local s = tab:Section("Players", "Left")
	tilde(s, "players", "Players [RShift]")
	tilde(s, "nativo", "Use native ESP (for aim and silent)")
	tilde(s, "radar", "Jason radar [J]")
	barra(s, "avisoJason", "Warn if Jason is closer than (m)")

	s = tab:Section("Items", "Left")
	tilde(s, "item", "Items [RCtrl]")
	tilde(s, "repuesto", "Keys, battery, gas, propeller, fuse")
	tilde(s, "arma", "Weapons")
	tilde(s, "util", "Medkits, pocket knives, firecrackers, flares")
	tilde(s, "otro", "Maps and walkies")
	tilde(s, "knife", "Jason's knives [K]")
	tilde(s, "trap", "Traps [T]")
	tilde(s, "obj", "Objectives [O]")

	s = tab:Section("Quick actions", "Right")
	tilde(s, "instant", "Quick actions [I]")
	tilde(s, "legit", "Legit timing (like a perfect player)")
	barraFina(s, "holdArreglo", "Without legit: repair and start (seconds)")
	barraFina(s, "holdCajon", "Take from a drawer (seconds)")
	tilde(s, "marcas", "No repair minigame")
	tilde(s, "zafar", "Auto break free when grabbed [U]")
	tilde(s, "stunJason", "As Jason: auto recover when stunned")

	s = tab:Section("Stamina", "Right")
	tilde(s, "sinCaidas", "Don't fall when out of stamina")
	tilde(s, "stam", "Change stamina drain [G]")
	barra(s, "gasto", "Drain (100 = normal)")
	s:Text("The server keeps its own count: it still")
	s:Text("cuts you off after 20-25 s of running.")

	s = tab:Section("Display", "Right")
	tilde(s, "panel", "Panel on the left")
	tilde(s, "teclas", "Use hotkeys")
	barra(s, "tamItem", "Item text size")
	barra(s, "tamGrande", "Player and objective text size")
	s:Button("Reset to defaults", deFabrica)

	if not menuListo then
		menuListo = true
		for k, v in pairs(cfg) do MENU.SetValue("f13_"..k, v) end
	end
end
if MENU then
	pedir("menu", MENU.AddTab, PESTANA, function(tab)
		if running then pedir("menu", menu, tab) end
	end)
end

local function mirarPartida()
	local s  = Replicado:GetAttribute("MatchState")
	local si = s == nil or s == "InProgress"
	if si == enPartida then return end
	enPartida = si
	if si then pedido.nativo, pedido.mapa = true, true else devolverCabezas() end
end
pedir("pantalla", leerPantalla)

task.spawn(function()
	local r = nuevoRitmo()
	local pPant, pGente, pItems, pObj, pPanel, pGuardar = 0, 0, 0, 0, 0, 0
	while running do
		r.arrancar()
		local t = clock()
		if pedido.tam then pedido.tam = false; pedir("ajustes", aplicarTam) end
		if pedido.nativo then pedido.nativo = false; aplicarNativo() end
		if pedido.panel or (cfg.stam and cfg.panel and t >= pPanel) then
			pedido.panel = false; pPanel = t + 0.5
			pedir("ajustes", pintarPanel)
		end
		if pedido.guardar and t >= pGuardar then
			pedido.guardar = false; pGuardar = t + 1
			pedir("ajustes", guardarCfg)
		end
		if t >= pPant then pPant = t + 1; pedir("pantalla", leerPantalla); pedir("partida", mirarPartida) end
		if t >= pGente then pGente = t + PLAYERS_DT; actualizarGente(r) end
		if running and t >= pItems then
			pItems = t + ITEMS_DT
			actualizarItems(r)
			if running then actualizarCajones(r) end
		end
		if running and t >= pObj then pObj = t + OBJ_DT; actualizarObjetivos(r) end
		if running then pedir("items", revisarUno) end
		task.wait(REVISAR_DT)
	end
end)

task.spawn(function()
	local r = nuevoRitmo()
	while running do
		pedido.mapa = false
		r.arrancar()
		local hayMapa = recorrerMapa(r)
		if running and cfg.instant then ponerHolds(r) end
		if not cfg.instant then devolverHolds() end
		local hasta = clock() + (hayMapa and MAPA_DT or 3)
		while running and not pedido.mapa and clock() < hasta do task.wait(0.25) end
	end
end)

local function repasarMemoria(mio)
	if yo.inst and not yo.jason then
		local id = pedir("stamina", miPersonaje)
		if id and not mem.listos[id] and clock() - mem.ultimo >= ESCANEO_MIN then
			task.wait(2)
			if running and mio == arr.hilo and yo.inst then buscarValores(id) end
		end
	end
	if not running or mio ~= arr.hilo then return end
	if #mem.tablas > 0 then
		local n = pedir("stamina", ponerStamina, true) or 0
		mem.estado = string.format("%s%s %d/%d", cfg.stam and "drain "..cfg.gasto.."%" or "normal", cfg.sinCaidas and " no falls" or "", n, #mem.tablas)
	end
	arr.repasar()
end
function arr.seguir()
	arr.hilo = arr.hilo + 1
	local mio, pRepaso = arr.hilo, 0
	while running and mio == arr.hilo do
		arr.latido = clock()
		arr.vigilar()
		if clock() >= pRepaso then
			local ok, e = pcall(repasarMemoria, mio)
			if not ok then lastErr = "memory: "..tostring(e) end
			pRepaso = clock() + 1
		end
		if mio ~= arr.hilo then return end
		if running and cfg.stam and cfg.gasto < 100 and yo.inst and not yo.jason then pedir("stamina", seguirCuenta)
		else cuenta.t = 0 end
		task.wait(0.1)
	end
end
task.spawn(arr.seguir)
task.spawn(function()
	while running do
		task.wait(5)
		if running and clock() - arr.latido > 25 then
			arr.relanzos, arr.latido = arr.relanzos + 1, clock()
			task.spawn(arr.seguir)
		end
	end
end)

function arr.zafarse()
	local E = 0x45
	local function hayBarra()
		local g = lp:FindFirstChild("PlayerGui")
		return g ~= nil and g:FindFirstChild("WiggleMinigame") ~= nil
	end
	local function atributo(k) return yo.inst ~= nil and yo.inst:GetAttribute(k) == true end
	local f, abajo, prox = nil, nil, 0
	function arr.soltar()
		local que = abajo
		abajo = nil
		if que == 2 then mouse1release() elseif que then keyrelease(E) end
	end
	local function apretar()
		if not f.conto and f.toques % 3 == 2 then f.conto = atributo("Struggling") end
		if not f.conto and f.toques >= 16 then f.clic = true end
		f.toques = f.toques + 1
		abajo = f.clic and 2 or 1
		if f.clic then mouse1press() else keypress(E) end
	end
	function arr.pasoZafar(t)
		if t < prox then return end
		prox = t + 0.025
		if abajo then arr.soltar(); return end
		local hay = hayBarra()
		if hay and not f then f = { t=t, toques=0, deJason=yo.jason == true }
		elseif f and not hay then
			f = nil
		end
		local quiero = cfg.zafar
		if yo.jason then quiero = cfg.stunJason end
		if hay and quiero and isrbxactive() then apretar() elseif not hay then prox = t + 0.05 end
	end
end
arr.zafarse()

local pTeclas = 0
local conn = RunService.RenderStepped:Connect(function()
	if not running then return end
	local t = clock()
	if t >= pTeclas then pTeclas = t + TECLAS_DT; pedir("teclas", leerTeclas) end
	pedir("zafar", arr.pasoZafar, t)
	if pedir("camara", leerCamara) then pedir("dibujo", dibujar) else ocultarTodo() end
	local d = (clock() - t) * 1000
	fN = fN + 1; dSum = dSum + d
	if d > dMax then dMax = d end
end)

_G.F13_ESP = {
	info = function()
		local enPantalla, agarrados, sinTexto, conItem, conHold, arreglos = 0, 0, 0, 0, 0, 0
		for _, t in ipairs(todos) do if t.vis then enPantalla = enPantalla + 1 end end
		for _, it in ipairs(listaItems) do
			if it.held then agarrados = agarrados + 1 end
			if not it.txt then sinTexto = sinTexto + 1 end
		end
		for _, c in ipairs(listaCajones) do if c.item then conItem = conItem + 1 end end
		for _ in pairs(holds) do conHold = conHold + 1 end
		for _ in pairs(piezas) do arreglos = arreglos + 1 end
		local s = string.format(
			"v6 players=%d native=%s(%d) items=%d (held=%d no text=%d) drawers=%d (with item=%d) objectives=%d on screen=%d | repairs=%d shortened=%d marks=%d/%d fast repair=%s%s restarts=%d | stamina=%s count=%.0f | menu=%s | fps=%.0f draw avg=%.3fms max=%.2fms background max=%.2fms | jason=%s me jason=%s | error=%s",
			#listaGente, tostring(cfg.nativo and cfg.players), renombradas, #listaItems, agarrados, sinTexto, #listaCajones, conItem, #listaObj, enPantalla,
			arreglos, conHold, arr.bien, #mem.marcas, arr.raras and "no (odd marks)" or arr.sinMarcas and "yes" or "no", cfg.legit and " (legit)" or "", arr.relanzos,
			mem.estado, cuenta.v, menuListo and "opened" or "not opened",
			fN / max(clock() - fT0, 0.001), dSum / max(fN, 1), dMax, fondoMax * 1000,
			jason and jason.name or "no", tostring(yo.jason == true), tostring(lastErr))
		fN, fT0, dSum, dMax, fondoMax = 0, clock(), 0, 0, 0
		return s
	end,
	andando = function() return running and sePuede() end,
	cambiar = cambiar,
	piezas = piezas,
	stop = function()
		running = false
		conn:Disconnect()
		if arr.soltar then pcall(arr.soltar) end
		pcall(writefile, "F13_ESP_auto.txt", "0")
		if MENU then pcall(MENU.RemoveTab, PESTANA) end
		pcall(ponerStamina, false)
		devolverHolds()
		pcall(ponerMarcas, false)
		devolverCabezas()
		for _, t in ipairs(todos) do pcall(function() t.d:Remove() end) end
		for _, b in ipairs(panel) do pcall(function() b.bg:Remove(); b.tx:Remove() end) end
		pcall(function() radar.linea:Remove(); radar.tri:Remove(); radar.txt:Remove() end)
		_G.F13_ESP = nil
	end,
}

local EN_COLA = 'loadstring(readfile("F13_carga.luau"))()'
pedir("recarga", writefile, "F13_carga.luau", [[
_G.F13_VECES = (_G.F13_VECES or 0) + 1
if _G.F13_COLA == "v6" then return end
_G.F13_COLA = "v6"
local function hayPartida()
	if game.GameId ~= 10790659080 or not game:GetService("Players").LocalPlayer or not workspace.CurrentCamera then return false end
	for _, c in ipairs(workspace:GetChildren()) do
		if c:FindFirstChild("Repairables") then return true end
	end
	return false
end
task.spawn(function()
	task.wait(1.5)
	local ok, e = pcall(queue_on_teleport, 'loadstring(readfile("F13_carga.luau"))()')
	if not isfile("F13_ESP_auto.txt") or readfile("F13_ESP_auto.txt") ~= "1" then return end
	while not _G.F13_ESP do
		local ok2, hay = pcall(hayPartida)
		if ok2 and hay then
			local ok3, codigo = pcall(function() return game:HttpGet("https://raw.githubusercontent.com/Skipper1321/F13-ESP/refs/heads/main/F13_ESP.lua") end)
			if ok3 and type(codigo) == "string" and #codigo > 1000 then
				local ok4, e4 = pcall(function() loadstring(codigo)() end)
				return
			end
			task.wait(4)
		end
		task.wait(1)
	end
end)
]])
if _G.F13_COLA ~= "v6" then
	_G.F13_COLA = "v6"
	pedir("recarga", queue_on_teleport, EN_COLA)
end
pedir("recarga", writefile, "F13_ESP_auto.txt", "1")

print("[F13 ESP v6] running. Settings: Matcha menu (Insert), F13 tab. Keys: RShift/RCtrl/K/O/T/J/I/U/G")
