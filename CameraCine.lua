-- CÁMARA DE CINE · PARTE 1A (LocalScript en StarterPlayerScripts)
local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local jugador = Players.LocalPlayer
local controles
pcall(function()
	controles = require(jugador:WaitForChild("PlayerScripts", 5):WaitForChild("PlayerModule", 5)):GetControls()
end)

local NEGRO, CREMA = Color3.fromRGB(9, 9, 9), Color3.fromRGB(226, 216, 190)
local BOTON, BORDE = Color3.fromRGB(28, 27, 25), Color3.fromRGB(150, 142, 122)
local CAFE_OSC = Color3.fromRGB(58, 46, 36)

local Cine = {
	activa = false, objetivo = nil, toma = nil, alCuadro = {},
	ajustes = { velocidad = 30, giro = 0.006, suave = true, filtro = true, distancia = 9 },
	colores = { negro = NEGRO, crema = CREMA, boton = BOTON, borde = BORDE },
}

---------------- QUIÉN TIENE FORMA HUMANA ----------------
local personas = {}
local CUERPO = { Torso = true, UpperTorso = true, LowerTorso = true, HumanoidRootPart = true,
	["Left Arm"] = true, ["Right Arm"] = true, LeftUpperArm = true, LeftUpperLeg = true, ["Left Leg"] = true }
local function esPersona(m)
	if not m:IsA("Model") or m.Name == "CamaraCine" then return false end
	if m:FindFirstChildOfClass("Humanoid") or m:FindFirstChildOfClass("AnimationController") then return true end
	if m:FindFirstChild("Head") then
		for _, x in ipairs(m:GetChildren()) do
			if CUERPO[x.Name] then return true end
		end
	end
	return false
end
local function anotar(x)
	local m
	if x:IsA("Humanoid") or x:IsA("AnimationController") then
		m = x.Parent
	elseif x:IsA("Bone") then
		local n = x.Name:lower()
		if n:find("head") or n:find("spine") then m = x:FindFirstAncestorOfClass("Model") end
		if m then personas[m] = true end
		return
	elseif x:IsA("BasePart") and (x.Name == "Head" or CUERPO[x.Name]) then
		m = x.Parent
	end
	if m and m ~= workspace and esPersona(m) then personas[m] = true end
end
for _, x in ipairs(workspace:GetDescendants()) do anotar(x) end
workspace.DescendantAdded:Connect(anotar)

local function centroDe(m)
	local p = m:FindFirstChild("UpperTorso") or m:FindFirstChild("Torso") or m:FindFirstChild("HumanoidRootPart")
		or m:FindFirstChild("Head")
	return p and p:IsA("BasePart") and p.Position or m:GetPivot().Position
end
function Cine.personas()
	local t = {}
	for m in pairs(personas) do
		if not m:IsDescendantOf(workspace) then
			personas[m] = nil
		elseif m ~= jugador.Character then
			local h = m:FindFirstChildOfClass("Humanoid")
			if not h or h.Health > 0 then table.insert(t, m) end
		end
	end
	return t
end
Cine.centroDe = centroDe

---------------- INTERFAZ ----------------
local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn, gui.IgnoreGuiInset, gui.DisplayOrder = "CineGui", false, true, 1000
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = jugador:WaitForChild("PlayerGui")

local function nuevo(clase, padre, pos, tam, texto)
	local o = Instance.new(clase)
	o.Position, o.Size, o.BorderSizePixel, o.BackgroundColor3 = pos, tam, 0, NEGRO
	if texto then
		o.Text, o.TextColor3, o.TextSize, o.Font, o.TextWrapped = texto, CREMA, 15, Enum.Font.SpecialElite, true
	end
	o.Parent = padre
	return o
end
local function boton(padre, pos, tam, texto, alTocar)
	local b = nuevo("TextButton", padre, pos, tam, texto)
	b.BackgroundColor3 = BOTON
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 10)
	local s = Instance.new("UIStroke", b)
	s.Color, s.Thickness, s.ApplyStrokeMode = BORDE, 1.5, Enum.ApplyStrokeMode.Border
	if alTocar then b.Activated:Connect(function() alTocar(b) end) end
	return b
end
local function marcar(b, si)
	b.BackgroundColor3, b.TextColor3 = si and CREMA or BOTON, si and NEGRO or CREMA
end
Cine.gui, Cine.nuevo, Cine.boton, Cine.marcar = gui, nuevo, boton, marcar

local fondo = nuevo("Frame", gui, UDim2.new(), UDim2.fromScale(1, 1))
fondo.Visible, fondo.Active, fondo.ZIndex = false, true, 20
for _, x in ipairs({ 0, 1 }) do
	for n = 0, 40 do
		nuevo("Frame", fondo, UDim2.new(x, x == 0 and 2 or -8, 0, n * 26 + 6), UDim2.fromOffset(6, 12)).BackgroundColor3 = BORDE
	end
end
local titulo = nuevo("TextLabel", fondo, UDim2.fromOffset(16, 52), UDim2.new(1, -96, 0, 42), "Cámara de Cine")
titulo.BackgroundTransparency, titulo.TextSize, titulo.Font = 1, 28, Enum.Font.Antique
titulo.TextXAlignment = Enum.TextXAlignment.Left
local bX = boton(fondo, UDim2.new(1, -64, 0, 52), UDim2.fromOffset(48, 42), "✕")
local abrir = boton(gui, UDim2.new(0, 12, 0.3, 0), UDim2.fromOffset(48, 48), "🎬")

---------------- PESTAÑAS ----------------
local NOMBRES = { "Cámara", "Tomas", "Monitores", "Almacén", "Ajustes", "Satélite", "Robots" }
local paginas, tabs, avisos = {}, {}, {}
local function abrirPestana(nombre)
	for n, p in pairs(paginas) do
		p.Visible = n == nombre
		marcar(tabs[n], n == nombre)
	end
end
for i, nombre in ipairs(NOMBRES) do
	local p = nuevo("ScrollingFrame", fondo, UDim2.fromOffset(12, 148), UDim2.new(1, -24, 1, -156))
	p.BackgroundTransparency, p.Visible, p.ScrollBarThickness = 1, false, 8
	p.AutomaticCanvasSize, p.CanvasSize = Enum.AutomaticSize.Y, UDim2.new()
	local l = Instance.new("UIListLayout", p)
	l.Padding, l.SortOrder = UDim.new(0, 8), Enum.SortOrder.LayoutOrder
	paginas[nombre] = p
	tabs[nombre] = boton(fondo, UDim2.new((i - 1) / #NOMBRES, 2, 0, 100), UDim2.new(1 / #NOMBRES, -4, 0, 40), nombre,
		function() abrirPestana(nombre) end)
	tabs[nombre].TextSize = 11
	if i > 1 then
		avisos[nombre] = nuevo("TextLabel", p, UDim2.new(), UDim2.new(1, -10, 0, 60), "Esta pestaña se conecta con su parte.")
	end
end
function Cine.pestana(nombre)
	if avisos[nombre] then avisos[nombre]:Destroy() avisos[nombre] = nil end
	return paginas[nombre]
end
local orden = 0
function Cine.seccion(pagina, texto)
	orden += 1
	local t = nuevo("TextLabel", pagina, UDim2.new(), UDim2.new(1, -10, 0, 26), texto)
	t.BackgroundTransparency, t.Font, t.TextXAlignment, t.LayoutOrder = 1, Enum.Font.Antique, Enum.TextXAlignment.Left, orden
	return t
end
function Cine.fila(pagina, lista)
	orden += 1
	local f = nuevo("Frame", pagina, UDim2.new(), UDim2.new(1, -10, 0, 52))
	f.BackgroundTransparency, f.LayoutOrder = 1, orden
	local res = {}
	for i, d in ipairs(lista) do
		res[i] = boton(f, UDim2.new((i - 1) / #lista, 3, 0, 0), UDim2.new(1 / #lista, -6, 1, 0), d[1], d[2])
	end
	return res
end
bX.Activated:Connect(function() fondo.Visible = false end)

---------------- CONTROLES EN PANTALLA ----------------
local marco = nuevo("Frame", gui, UDim2.new(), UDim2.fromScale(1, 1))
marco.BackgroundTransparency, marco.Visible = 1, false
nuevo("Frame", marco, UDim2.new(), UDim2.fromScale(1, 0.09))
nuevo("Frame", marco, UDim2.fromScale(0, 0.91), UDim2.fromScale(1, 0.09))
local rec = nuevo("TextLabel", marco, UDim2.fromScale(0.45, 0.11), UDim2.fromOffset(90, 22), "● REC")
rec.BackgroundTransparency, rec.TextColor3 = 1, Color3.fromRGB(255, 60, 60)
local mandos = nuevo("Frame", gui, UDim2.new(), UDim2.fromScale(1, 1))
mandos.BackgroundTransparency, mandos.Visible = 1, false
Cine.mandos = mandos

local subir, bajar, zoomDir = 0, 0, 0
local joyVec, joyTouch, joyActivo = Vector3.zero, nil, false
local modoJoy = "AUTO"
local toqueIzqTiempo = 0
local joyCentro, joyRadio = Vector2.zero, 52

local function esToque(i)
	return i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1
end
local function mantener(x, y, texto, poner)
	local b = boton(mandos, UDim2.new(1, x, 1, y), UDim2.fromOffset(55, 55), texto)
	b.InputBegan:Connect(function(i) if esToque(i) then poner(1) end end)
	b.InputEnded:Connect(function(i) if esToque(i) then poner(0) end end)
end
mantener(-80, -170, "▲", function(v) subir = v end)
mantener(-80, -105, "▼", function(v) bajar = v end)
mantener(-145, -170, "Zoom +", function(v) zoomDir = v end)
mantener(-145, -105, "Zoom −", function(v) zoomDir = -v end)

local joyBase = Instance.new("Frame")
joyBase.Size = UDim2.fromOffset(116, 116)
joyBase.Position = UDim2.new(0, 32, 1, -156)
joyBase.BackgroundColor3 = CAFE_OSC
joyBase.BackgroundTransparency = 0.38
joyBase.Visible = false
joyBase.Parent = mandos
Instance.new("UICorner", joyBase).CornerRadius = UDim.new(1, 0)
local joyStroke = Instance.new("UIStroke", joyBase)
joyStroke.Color, joyStroke.Transparency, joyStroke.Thickness = BORDE, 0.25, 1.5

local joyPerilla = Instance.new("Frame")
joyPerilla.Size = UDim2.fromOffset(46, 46)
joyPerilla.Position = UDim2.new(0.5, -23, 0.5, -23)
joyPerilla.BackgroundColor3 = CREMA
joyPerilla.BackgroundTransparency = 0.18
joyPerilla.Parent = joyBase
Instance.new("UICorner", joyPerilla).CornerRadius = UDim.new(1, 0)

local function resetJoy(ocultar)
	joyTouch, joyVec = nil, Vector3.zero
	joyPerilla.Position = UDim2.new(0.5, -23, 0.5, -23)
	if ocultar then joyBase.Visible = false end
end
local function actualizarJoy(pos)
	local d = pos - joyCentro
	if d.Magnitude > joyRadio then d = d.Unit * joyRadio end
	joyPerilla.Position = UDim2.new(0.5, d.X - 23, 0.5, d.Y - 23)
	joyVec = Vector3.new(math.clamp(d.X / joyRadio, -1, 1), 0, math.clamp(d.Y / joyRadio, -1, 1))
end
local bJoy, bAimHud
local function aplicarModoJoy(b)
	if modoJoy == "PROPIO" then
		joyActivo, joyBase.Visible = true, Cine.activa
	elseif modoJoy == "ROBLOX" then
		joyActivo = false
		resetJoy(true)
	else
		joyActivo = not controles
		joyBase.Visible = Cine.activa and joyActivo
	end
	if b then
		local activoAuto = modoJoy == "AUTO" and joyActivo
		b.Text = activoAuto and "JOY: AUTO*" or ("JOY: " .. modoJoy)
	end
end
bJoy = boton(mandos, UDim2.new(1, -145, 1, -242), UDim2.fromOffset(120, 30), "JOY: AUTO", function(b)
	modoJoy = modoJoy == "AUTO" and "PROPIO" or (modoJoy == "PROPIO" and "ROBLOX" or "AUTO")
	toqueIzqTiempo = 0
	aplicarModoJoy(b)
end)
bJoy.TextSize = 11
bAimHud = boton(mandos, UDim2.new(1, -145, 1, -206), UDim2.fromOffset(120, 30), "AIM: OFF")
bAimHud.TextSize = 11
Cine._1A = {
	controles = controles, Cine = Cine, gui = gui, nuevo = nuevo, boton = boton, marcar = marcar,
	fondo = fondo, abrir = abrir, abrirPestana = abrirPestana, paginas = paginas, marco = marco,
	rec = rec, mandos = mandos, subir = function(v) subir = v end, bajar = function(v) bajar = v end,
	zoomDir = function(v) zoomDir = v end, getMov = function() return subir, bajar, zoomDir end,
	joyBase = joyBase, joyPerilla = joyPerilla, resetJoy = resetJoy, actualizarJoy = actualizarJoy,
	aplicarModoJoy = aplicarModoJoy, bJoy = bJoy, bAimHud = bAimHud, esToque = esToque,
	getJoy = function() return joyVec, joyTouch, joyActivo, modoJoy, toqueIzqTiempo, joyCentro, joyRadio end,
	setJoyState = function(t, act, mod, tiq, c)
		if t ~= nil then joyTouch = t end
		if act ~= nil then joyActivo = act end
		if mod ~= nil then modoJoy = mod end
		if tiq ~= nil then toqueIzqTiempo = tiq end
		if c ~= nil then joyCentro = c end
	end,
	BOTON = BOTON, CREMA = CREMA, NEGRO = NEGRO, BORDE = BORDE,
}
-- CÁMARA DE CINE · PARTE 1B (pegar debajo de 1A en el mismo LocalScript)
local S = Cine._1A
local controles, gui, boton, marcar = S.controles, S.gui, S.boton, S.marcar
local fondo, abrir, abrirPestana, paginas = S.fondo, S.abrir, S.abrirPestana, S.paginas
local marco, rec, mandos, esToque = S.marco, S.rec, S.mandos, S.esToque
local joyBase, resetJoy, actualizarJoy = S.joyBase, S.resetJoy, S.actualizarJoy
local aplicarModoJoy, bJoy, bAimHud = S.aplicarModoJoy, S.bJoy, S.bAimHud
local BOTON, CREMA, BORDE = S.BOTON, S.CREMA, S.BORDE
local centroDe = Cine.centroDe

---------------- CÁMARA ANTIGUA ----------------
local modelo, piezas = nil, {}
local function crearModelo()
	modelo, piezas = Instance.new("Model"), {}
	modelo.Name = "CamaraCine"
	local function pz(tam, off, color, cilindro, gira)
		local p = Instance.new("Part")
		if cilindro then p.Shape = Enum.PartType.Cylinder end
		p.Size, p.Color, p.Material = tam, color, Enum.Material.SmoothPlastic
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
		p.Parent = modelo
		table.insert(piezas, { p = p, off = off, gira = gira })
	end
	local METAL, MADERA = Color3.fromRGB(150, 140, 120), Color3.fromRGB(90, 55, 30)
	local lente = CFrame.Angles(0, math.rad(90), 0)
	pz(Vector3.new(0.9, 1.2, 1.8), CFrame.new(), BOTON)
	pz(Vector3.new(0.95, 0.2, 1.85), CFrame.new(0, -0.4, 0), MADERA)
	pz(Vector3.new(0.8, 0.6, 0.6), CFrame.new(0, 0, -1.25) * lente, METAL, true)
	pz(Vector3.new(0.3, 0.9, 0.9), CFrame.new(0, 0, -1.75) * lente, BOTON, true)
	for _, z in ipairs({ -0.6, 0.7 }) do
		local eje = CFrame.new(0, 1.25, z)
		pz(Vector3.new(0.3, 1.3, 1.3), eje, BOTON, true, true)
		pz(Vector3.new(0.34, 1, 0.16), eje, METAL, false, true)
		pz(Vector3.new(0.34, 0.16, 1), eje, METAL, false, true)
	end
	modelo.Parent = workspace
end

---------------- ENCENDER Y APAGAR ----------------
local posicion, yaw, pitch, zoom = Vector3.zero, 0, 0, 70
local tercera, aim, fijado = true, false, nil
local raiz, anclado, fovAntes, tipoAntes
local sepia = Instance.new("ColorCorrectionEffect")
sepia.TintColor, sepia.Saturation, sepia.Contrast = Color3.fromRGB(250, 244, 230), -1, 0.25
sepia.Enabled, sepia.Parent = false, Lighting
local bActiva, bAimTab, marca
local miradas = {}

local function limpiarMiradas()
	for k in pairs(miradas) do miradas[k] = nil end
end
local function sincronizarAim()
	local txt = aim and "AIM: ON" or "AIM: OFF"
	if bAimTab then bAimTab.Text, marcar(bAimTab, aim) end
	if bAimHud then bAimHud.Text, marcar(bAimHud, aim) end
end
local function apuntado()
	local cam = workspace.CurrentCamera
	local mejor, cerca = nil, math.rad(22)
	for _, m in ipairs(Cine.personas()) do
		local v = centroDe(m) - cam.CFrame.Position
		if v.Magnitude < 500 then
			local angulo = math.acos(math.clamp(v.Unit:Dot(cam.CFrame.LookVector), -1, 1))
			if angulo < cerca then mejor, cerca = m, angulo end
		end
	end
	return mejor
end

local function apagar()
	if not Cine.activa then return end
	Cine.activa = false
	RunService:UnbindFromRenderStep("CineCam")
	if modelo then modelo:Destroy() modelo = nil end
	if raiz and raiz.Parent then raiz.Anchored = anclado end
	local cam = workspace.CurrentCamera
	cam.CameraType, cam.FieldOfView = tipoAntes, fovAntes
	mandos.Visible, marco.Visible, sepia.Enabled = false, false, false
	S.subir(0) S.bajar(0) S.zoomDir(0)
	fijado = nil
	S.setJoyState(nil, nil, nil, 0, nil)
	limpiarMiradas()
	resetJoy(true)
	bActiva.Text = "Cámara: OFF"
	marcar(bActiva, false)
end

local function encender()
	local char = jugador.Character
	raiz = char and char:FindFirstChild("HumanoidRootPart")
	if not raiz or Cine.activa then return end
	Cine.activa = true
	anclado = raiz.Anchored
	raiz.Anchored = true
	local cam = workspace.CurrentCamera
	tipoAntes, fovAntes, zoom = cam.CameraType, cam.FieldOfView, cam.FieldOfView
	pitch, yaw = cam.CFrame:ToEulerAnglesYXZ()
	posicion = (raiz.CFrame * CFrame.new(3, 2, -5)).Position
	crearModelo()
	local actualPos, actualRot, giro = posicion, CFrame.fromEulerAnglesYXZ(pitch, yaw, 0), 0
	mandos.Visible, marco.Visible, fondo.Visible = true, true, false
	S.setJoyState(nil, nil, nil, 0, nil)
	resetJoy(false)
	aplicarModoJoy(bJoy)
	sincronizarAim()
	bActiva.Text = "Cámara: ON"
	marcar(bActiva, true)
	RunService:BindToRenderStep("CineCam", Enum.RenderPriority.Camera.Value + 1, function(dt)
		local A = Cine.ajustes
		sepia.Enabled = A.filtro
		cam.CameraType = Enum.CameraType.Scriptable
		local nativo = controles and controles:GetMoveVector() or Vector3.zero
		local joyVec, _, joyActivo, modoJoy, toqueIzqTiempo = S.getJoy()
		if modoJoy == "AUTO" and not joyActivo then
			local hayToqueIzq = false
			for t, v in pairs(miradas) do
				if v == "izqAuto" and typeof(t) == "InputObject"
					and t.UserInputType == Enum.UserInputType.Touch
					and t.Position.X <= cam.ViewportSize.X * 0.4 then
					hayToqueIzq = true
					break
				end
			end
			if hayToqueIzq and nativo.Magnitude < 0.05 then
				toqueIzqTiempo += dt
				S.setJoyState(nil, nil, nil, toqueIzqTiempo, nil)
				if toqueIzqTiempo >= 1.2 then
					joyBase.Visible = true
					S.setJoyState(nil, true, nil, toqueIzqTiempo, nil)
					aplicarModoJoy(bJoy)
				end
			else
				toqueIzqTiempo = math.max(0, toqueIzqTiempo - dt * 2)
				S.setJoyState(nil, nil, nil, toqueIzqTiempo, nil)
			end
		end
		local subir, bajar, zoomDir = S.getMov()
		local palanca = joyActivo and joyVec or nativo
		local rot = CFrame.fromEulerAnglesYXZ(pitch, yaw, 0)
		local enToma = false
		if Cine.toma then
			local pos, mira, fov = Cine.toma(dt)
			if pos then
				posicion, zoom, enToma = pos, fov or 70, true
				pitch, yaw = CFrame.lookAt(pos, mira):ToEulerAnglesYXZ()
			end
		end
		if not enToma then
			posicion += (rot:VectorToWorldSpace(palanca) + Vector3.yAxis * (subir - bajar)) * A.velocidad * dt
			zoom = math.clamp(zoom - zoomDir * 35 * dt, 15, 100)
		end
		local t = A.suave and 1 - math.exp(-6 * dt) or 1
		actualPos = actualPos:Lerp(posicion, t)
		if aim then
			if not fijado or not fijado:IsDescendantOf(workspace) then fijado = apuntado() end
			if fijado then pitch, yaw = CFrame.lookAt(actualPos, centroDe(fijado)):ToEulerAnglesYXZ() end
		end
		local meta = CFrame.fromEulerAnglesYXZ(pitch, yaw, 0)
		actualRot = (aim and fijado) and meta or actualRot:Lerp(meta, t)
		local cine = CFrame.new(actualPos) * actualRot
		giro += dt * 4
		for _, d in ipairs(piezas) do
			d.p.CFrame = cine * d.off * (d.gira and CFrame.Angles(giro, 0, 0) or CFrame.identity)
			d.p.LocalTransparencyModifier = tercera and 0 or 1
		end
		cam.CFrame = tercera and cine * CFrame.new(0, 0, A.distancia) or cine * CFrame.new(0, 0, -2)
		cam.FieldOfView = zoom
		rec.Visible = os.clock() % 1 < 0.6
	end)
end
bAimHud.Activated:Connect(function()
	aim, fijado = not aim, nil
	if aim then encender() end
	sincronizarAim()
end)
Cine.encender, Cine.apagar = encender, apagar
function Cine.camara() return piezas[1] and Cine.activa and piezas[1].p.CFrame or workspace.CurrentCamera.CFrame end

---------------- VISIONES ----------------
local noche = Instance.new("ColorCorrectionEffect")
noche.Enabled, noche.Parent = false, Lighting
local modo = { x = false, noche = false, calor = false }
local luces, ambienteAntes, botones = {}, nil, {}
local function aplicarFiltro()
	noche.Enabled = modo.noche or modo.calor
	if modo.calor then
		noche.TintColor, noche.Saturation, noche.Brightness, noche.Contrast = Color3.fromRGB(90, 90, 210), -0.8, -0.05, 0.25
	else
		noche.TintColor, noche.Saturation, noche.Brightness, noche.Contrast = Color3.fromRGB(150, 255, 150), -0.5, 0.15, 0.2
	end
	if modo.noche and not ambienteAntes then
		ambienteAntes = { Lighting.Ambient, Lighting.OutdoorAmbient }
		Lighting.Ambient, Lighting.OutdoorAmbient = Color3.fromRGB(190, 190, 190), Color3.fromRGB(190, 190, 190)
	elseif not modo.noche and ambienteAntes then
		Lighting.Ambient, Lighting.OutdoorAmbient = ambienteAntes[1], ambienteAntes[2]
		ambienteAntes = nil
	end
end
local reloj = 0
RunService.Heartbeat:Connect(function(dt)
	for _, f in ipairs(Cine.alCuadro) do task.spawn(f, dt) end
	reloj += dt
	if reloj < 0.4 then return end
	reloj = 0
	local quiero = {}
	if modo.x or modo.calor then
		local ojo = workspace.CurrentCamera.CFrame.Position
		local lista = Cine.personas()
		table.sort(lista, function(a, b) return (centroDe(a) - ojo).Magnitude < (centroDe(b) - ojo).Magnitude end)
		for i = 1, math.min(#lista, 30) do quiero[lista[i]] = true end
		if botones.calor and modo.calor then botones.calor.Text = "Infrarrojos: " .. #lista end
	end
	for m, h in pairs(luces) do
		if not quiero[m] then h:Destroy() luces[m] = nil end
	end
	for m in pairs(quiero) do
		local h = luces[m]
		if not h then
			h = Instance.new("Highlight")
			h.Adornee, h.Parent = m, gui
			luces[m] = h
		end
		h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		h.FillColor = modo.calor and Color3.fromRGB(255, 120, 20) or Color3.fromRGB(150, 220, 255)
		h.OutlineColor = modo.calor and Color3.fromRGB(255, 240, 80) or Color3.new(1, 1, 1)
		h.FillTransparency = modo.calor and 0.15 or 0.85
	end
end)
local function cambiar(clave, b, nombre)
	modo[clave] = not modo[clave]
	b.Text = nombre
	marcar(b, modo[clave])
	aplicarFiltro()
end

---------------- MARCAR OBJETIVO ----------------
local marcando, bMarcar = false, nil
local function ponerObjetivo(m)
	Cine.objetivo = m
	if marca then marca:Destroy() marca = nil end
	if m then
		marca = Instance.new("BillboardGui")
		marca.Size, marca.AlwaysOnTop, marca.ResetOnSpawn = UDim2.fromOffset(130, 22), true, false
		marca.StudsOffsetWorldSpace, marca.Adornee = Vector3.new(0, 4, 0), m:FindFirstChild("Head") or m
		Cine.nuevo("TextLabel", marca, UDim2.new(), UDim2.fromScale(1, 1), m.Name).BackgroundTransparency = 0.4
		marca.Parent = jugador.PlayerGui
	end
	bMarcar.Text = m and "Objetivo: " .. m.Name or "Marcar objetivo"
end
UIS.TouchTapInWorld:Connect(function(punto, enInterfaz)
	if not marcando or enInterfaz then return end
	local cam, mejor, cerca = workspace.CurrentCamera, nil, 150
	for _, m in ipairs(Cine.personas()) do
		local p, visible = cam:WorldToViewportPoint(centroDe(m))
		local d = (Vector2.new(p.X, p.Y) - punto).Magnitude
		if visible and d < cerca then mejor, cerca = m, d end
	end
	if mejor then marcando = false ponerObjetivo(mejor) else bMarcar.Text = "Toca más cerca" end
end)

---------------- PESTAÑA CÁMARA ----------------
local pagina = paginas["Cámara"]
Cine.seccion(pagina, "Control de cámara")
local f1 = Cine.fila(pagina, {
	{ "Cámara: OFF", function() if Cine.activa then apagar() else encender() end end },
	{ "Vista: 3ra", function(b) tercera = not tercera b.Text = tercera and "Vista: 3ra" or "Vista: 1ra" end },
	{ "Aim: OFF", function()
		aim, fijado = not aim, nil
		if aim then encender() end
		sincronizarAim()
	end },
})
bActiva, bAimTab = f1[1], f1[3]
Cine.seccion(pagina, "Objetivo")
bMarcar = Cine.fila(pagina, { { "Marcar objetivo", function()
	if Cine.objetivo or marcando then marcando = false ponerObjetivo(nil)
	else marcando, fondo.Visible = true, false bMarcar.Text = "Toca al objetivo..." end
end } })[1]
Cine.seccion(pagina, "Visiones")
local f2 = Cine.fila(pagina, {
	{ "Rayos X", function(b) cambiar("x", b, "Rayos X") end },
	{ "Visión nocturna", function(b) cambiar("noche", b, "Visión nocturna") end },
	{ "Infrarrojos", function(b) cambiar("calor", b, "Infrarrojos") end },
})
botones.calor = f2[3]

---------------- DEDO, BOTÓN MOVIBLE Y LIMPIEZA ----------------
local arrastre, origen, inicio, movido
abrir.InputBegan:Connect(function(i)
	if esToque(i) then arrastre, origen, inicio, movido = i, i.Position, abrir.Position, false end
end)
abrir.Activated:Connect(function()
	if movido then return end
	fondo.Visible = true
	abrirPestana("Cámara")
end)
UIS.InputBegan:Connect(function(i, enInterfaz)
	if not Cine.activa or enInterfaz then return end
	if i.UserInputType == Enum.UserInputType.Touch then
		local _, joyTouch, joyActivo, modoJoy, _, _, joyRadio = S.getJoy()
		local p = Vector2.new(i.Position.X, i.Position.Y)
		local c = joyBase.AbsolutePosition + joyBase.AbsoluteSize * 0.5
		if joyActivo and not joyTouch and (p - c).Magnitude <= joyRadio * 1.45 then
			S.setJoyState(i, nil, nil, nil, c)
			actualizarJoy(p)
			return
		end
		if i.Position.X > workspace.CurrentCamera.ViewportSize.X * 0.4 then
			miradas[i] = true
		elseif modoJoy == "AUTO" and not joyActivo then
			miradas[i] = "izqAuto"
		end
	elseif i.UserInputType == Enum.UserInputType.MouseButton2 then
		miradas.raton = true
	end
end)
UIS.InputChanged:Connect(function(i)
	if arrastre and (i == arrastre or i.UserInputType == Enum.UserInputType.MouseMovement) then
		local d = i.Position - origen
		movido = movido or d.Magnitude > 8
		if movido then abrir.Position = UDim2.new(inicio.X.Scale, inicio.X.Offset + d.X, inicio.Y.Scale, inicio.Y.Offset + d.Y) end
	end
	local _, joyTouch = S.getJoy()
	if Cine.activa and i == joyTouch then actualizarJoy(Vector2.new(i.Position.X, i.Position.Y)) return end
	if Cine.activa and (miradas[i] == true or (miradas.raton and i.UserInputType == Enum.UserInputType.MouseMovement)) then
		local g = Cine.ajustes.giro
		if math.abs(i.Delta.X) + math.abs(i.Delta.Y) > 6 then fijado = nil end
		yaw -= i.Delta.X * g
		pitch = math.clamp(pitch - i.Delta.Y * g, -1.4, 1.4)
	end
end)
local function soltar(i)
	local _, joyTouch = S.getJoy()
	if i == joyTouch then resetJoy(false) end
	miradas[i] = nil
	if i.UserInputType == Enum.UserInputType.MouseButton2 then miradas.raton = nil end
	if i == arrastre or i.UserInputType == Enum.UserInputType.MouseButton1 then arrastre = nil end
end
UIS.InputEnded:Connect(soltar)
UIS.InputCancel:Connect(soltar)
jugador.CharacterAdded:Connect(apagar)
abrirPestana("Cámara")
