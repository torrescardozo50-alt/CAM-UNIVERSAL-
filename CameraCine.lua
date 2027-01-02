-- CÁMARA DE CINE · PARTE 1 COMPLETA (LocalScript en StarterPlayerScripts)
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
local NOMBRES = { "Cámara", "Monitores", "Tomas", "Almacén", "Ajustes", "Satélite", "Robots" }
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

---------------- DISEÑO DE LA CÁMARA (compartido) ----------------
function Cine.construir(pz)
	local M, P = Enum.Material.Metal, Enum.Material.SmoothPlastic
	local NEG, CUERO = Color3.fromRGB(22, 21, 20), Color3.fromRGB(45, 32, 24)
	local LATON, ACERO = Color3.fromRGB(196, 158, 82), Color3.fromRGB(165, 165, 170)
	local MADERA, ROJO = Color3.fromRGB(105, 62, 32), Color3.fromRGB(255, 40, 40)
	local lente = CFrame.Angles(0, math.rad(90), 0)
	local function caja(x, y, z, cf, color, mat, trans) pz(Vector3.new(x, y, z), cf, color, mat or P, false, false, trans) end
	local function tubo(largo, d, cf, color, mat, gira, trans) pz(Vector3.new(largo, d, d), cf, color, mat or M, true, gira, trans) end
	-- cuerpo (la primera pieza es el centro)
	caja(0.9, 1.2, 1.8, CFrame.new(), NEG)
	for _, x in ipairs({ -0.47, 0.47 }) do
		caja(0.05, 0.8, 1.45, CFrame.new(x, 0, 0), CUERO, Enum.Material.Fabric)
		for _, y in ipairs({ -0.48, 0.48 }) do
			caja(0.07, 0.07, 1.7, CFrame.new(x, y, 0), LATON, M)
			for _, z in ipairs({ -0.75, 0.75 }) do tubo(0.1, 0.12, CFrame.new(x, y, z), ACERO) end
		end
	end
	caja(1, 0.16, 1.9, CFrame.new(0, -0.68, 0), MADERA, Enum.Material.Wood)
	caja(0.6, 0.18, 0.8, CFrame.new(0, -0.85, 0), NEG, M)
	-- objetivo escalonado con anillos de latón
	local frente = CFrame.new(0, 0, -1) * lente
	tubo(0.22, 0.85, frente, ACERO)
	tubo(0.5, 0.65, CFrame.new(0, 0, -1.3) * lente, NEG)
	for _, z in ipairs({ -1.15, -1.45 }) do tubo(0.07, 0.74, CFrame.new(0, 0, z) * lente, LATON) end
	tubo(0.25, 0.82, CFrame.new(0, 0, -1.65) * lente, NEG)
	tubo(0.04, 0.62, CFrame.new(0, 0, -1.79) * lente, Color3.fromRGB(90, 150, 220), Enum.Material.Glass, false, 0.25)
	-- parasol
	for _, s in ipairs({ -1, 1 }) do
		caja(1.1, 0.06, 0.25, CFrame.new(0, s * 0.5, -1.85), NEG)
		caja(0.06, 0.95, 0.25, CFrame.new(s * 0.53, 0, -1.85), NEG)
	end
	-- bobinas con radios que giran
	for _, z in ipairs({ -0.55, 0.75 }) do
		local eje = CFrame.new(0, 1.35, z)
		caja(0.2, 0.5, 0.2, CFrame.new(0, 0.75, z), ACERO, M)
		tubo(0.24, 1.3, eje, NEG, M, true)
		tubo(0.28, 1.12, eje, Color3.fromRGB(70, 66, 60), M, true)
		for a = 0, 2 do
			pz(Vector3.new(0.32, 1.05, 0.12), eje * CFrame.Angles(a * math.pi / 3, 0, 0), ACERO, M, false, true)
		end
		tubo(0.38, 0.28, eje, LATON, M, true)
	end
	-- visor lateral, manivela, asa y piloto rojo
	tubo(1.2, 0.26, CFrame.new(-0.65, 0.3, 0.1) * lente, LATON)
	tubo(0.25, 0.38, CFrame.new(-0.65, 0.3, 0.75) * lente, NEG, P)
	tubo(0.3, 0.2, CFrame.new(0.6, -0.1, 0.3), ACERO)
	caja(0.08, 0.6, 0.1, CFrame.new(0.76, -0.35, 0.3), ACERO, M)
	tubo(0.3, 0.16, CFrame.new(0.9, -0.62, 0.3), MADERA, Enum.Material.Wood)
	for _, z in ipairs({ -0.15, 0.4 }) do caja(0.1, 0.22, 0.1, CFrame.new(0.3, 0.68, z), LATON, M) end
	caja(0.14, 0.12, 0.7, CFrame.new(0.3, 0.82, 0.12), CUERO)
	pz(Vector3.new(0.18, 0.18, 0.18), CFrame.new(-0.3, 0.68, -0.8), ROJO, Enum.Material.Neon, false, false)
end

---------------- CÁMARA EN LA MANO ----------------
local modelo, piezas = nil, {}
local function crearModelo()
	modelo, piezas = Instance.new("Model"), {}
	modelo.Name = "CamaraCine"
	Cine.construir(function(tam, off, color, mat, cilindro, gira, trans)
		local p = Instance.new("Part")
		if cilindro then p.Shape = Enum.PartType.Cylinder end
		p.Size, p.Color, p.Material, p.Transparency = tam, color, mat, trans or 0
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
		p.Parent = modelo
		table.insert(piezas, { p = p, off = off, gira = gira })
	end)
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

local function sincronizarAim()
	local txt = aim and "AIM: ON" or "AIM: OFF"
	if bAimTab then
		bAimTab.Text = txt
		marcar(bAimTab, aim)
	end
	if bAimHud then
		bAimHud.Text = txt
		marcar(bAimHud, aim)
	end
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
	subir, bajar, zoomDir, fijado = 0, 0, 0, nil
	toqueIzqTiempo = 0
	table.clear(miradas)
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
	toqueIzqTiempo = 0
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
		if modoJoy == "AUTO" and not joyActivo then
			local hayToqueIzq = false
			for t, v in pairs(miradas) do
				if v == "izqAuto" and typeof(t) == "Instance"
					and t.UserInputType == Enum.UserInputType.Touch
					and t.Position.X <= cam.ViewportSize.X * 0.4 then
					hayToqueIzq = true
					break
				end
			end
			if hayToqueIzq and nativo.Magnitude < 0.05 then
				toqueIzqTiempo += dt
				if toqueIzqTiempo >= 1.2 then
					joyActivo, joyBase.Visible = true, true
					aplicarModoJoy(bJoy)
				end
			else
				toqueIzqTiempo = math.max(0, toqueIzqTiempo - dt * 2)
			end
		end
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
		nuevo("TextLabel", marca, UDim2.new(), UDim2.fromScale(1, 1), m.Name).BackgroundTransparency = 0.4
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
		local p = Vector2.new(i.Position.X, i.Position.Y)
		local c = joyBase.AbsolutePosition + joyBase.AbsoluteSize * 0.5
		if joyActivo and not joyTouch and (p - c).Magnitude <= joyRadio * 1.45 then
			joyTouch, joyCentro = i, c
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
	if Cine.activa and i == joyTouch then actualizarJoy(Vector2.new(i.Position.X, i.Position.Y)) return end
	if Cine.activa and (miradas[i] == true or (miradas.raton and i.UserInputType == Enum.UserInputType.MouseMovement)) then
		local g = Cine.ajustes.giro
		if math.abs(i.Delta.X) + math.abs(i.Delta.Y) > 6 then fijado = nil end
		yaw -= i.Delta.X * g
		pitch = math.clamp(pitch - i.Delta.Y * g, -1.4, 1.4)
	end
end)
local function soltar(i)
	if i == joyTouch then resetJoy(false) end
	miradas[i] = nil
	if i.UserInputType == Enum.UserInputType.MouseButton2 then miradas.raton = nil end
	if i == arrastre or i.UserInputType == Enum.UserInputType.MouseButton1 then arrastre = nil end
end
UIS.InputEnded:Connect(soltar)
jugador.CharacterAdded:Connect(apagar)
abrirPestana("Cámara")

---------------- PARTE 2: MONITORES (pegar debajo de la PARTE 1) ----------------
;(function()
local StarterGui = game:GetService("StarterGui")
local FIJAS, TOTAL, RADIO, PIEZAS, PASO = 9, 10, 150, 350, 1 / 15
local gui, nuevo, boton, marcar = Cine.gui, Cine.nuevo, Cine.boton, Cine.marcar
local NEGRO, CREMA = Cine.colores.negro, Cine.colores.crema
local camaras, pantallas = {}, {}
local viendo, grabando, carpeta, siguienteId = nil, nil, nil, 0
Cine.camaras, Cine.fotos, Cine.videos = camaras, Cine.fotos or {}, Cine.videos or {}

local pagina = Cine.pestana("Monitores")
local fondo = pagina.Parent

local function copiar(x)
	local cambiados = {}
	local todo = x:GetDescendants()
	table.insert(todo, x)
	for _, d in ipairs(todo) do
		if not d.Archivable then d.Archivable = true table.insert(cambiados, d) end
	end
	local c = x:Clone()
	for _, d in ipairs(cambiados) do d.Archivable = false end
	return c
end

local function gente()
	local t = Cine.personas()
	if jugador.Character then table.insert(t, jugador.Character) end
	return t
end

-- copia de un personaje, con cada parte marcada para moverla igual que el original
local duenos = {}
local function copiarActor(m)
	for _, x in ipairs(m:GetDescendants()) do
		if x:IsA("BasePart") then
			local id = x:GetAttribute("cgid")
			if not id or duenos[id] ~= x then
				siguienteId += 1
				x:SetAttribute("cgid", siguienteId)
				duenos[siguienteId] = x
			end
		end
	end
	local c = copiar(m)
	local partes = {}
	for _, x in ipairs(c:GetDescendants()) do
		if x:IsA("BasePart") then
			x.Anchored, x.CanCollide, x.CanQuery = true, false, false
			local id = x:GetAttribute("cgid")
			if id then partes[id] = x end
		elseif x:IsA("LuaSourceContainer") or x:IsA("Sound") or x:IsA("JointInstance") or x:IsA("WeldConstraint") then
			x:Destroy()
		elseif x:IsA("Humanoid") then
			x.RequiresNeck, x.BreakJointsOnDeath, x.EvaluateStateMachine = false, false, false
			x.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		end
	end
	return c, partes
end

---------------- CÁMARAS EN EL MAPA ----------------
local function modeloCamara()
	if not carpeta or not carpeta.Parent then
		carpeta = Instance.new("Folder")
		carpeta.Name, carpeta.Parent = "CamarasCine", workspace
	end
	local m = Instance.new("Model")
	m.Name = "CamaraCine"
	Cine.construir(function(tam, off, color, mat, cilindro, gira, trans)
		local p = Instance.new("Part")
		if cilindro then p.Shape = Enum.PartType.Cylinder end
		p.Size, p.CFrame, p.Color, p.Material, p.Transparency = tam, off, color, mat, trans or 0
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
		p.Parent = m
		if not m.PrimaryPart then m.PrimaryPart = p end
	end)
	m.Parent = carpeta
	return m
end

local function ojo(c) return c.cf * CFrame.new(0, 0, -2.3) end

local function crear(n, cf)
	local c = { cf = cf, modelo = modeloCamara(), actores = {} }
	c.modelo:PivotTo(cf)
	if n == TOTAL then -- la 10 es invisible
		for _, x in ipairs(c.modelo:GetDescendants()) do
			if x:IsA("BasePart") then x.Transparency = 1 end
		end
	end
	local p = pantallas[n]
	c.mundo = Instance.new("WorldModel", p.vista)
	p.lente.CFrame = ojo(c)
	p.vista.Visible, p.nombre.Text = true, n == TOTAL and "● CAM 10 (objetivo)" or "● CAM " .. n
	camaras[n] = c
end

local bDejar, bFotoTab, bGrabarTab, hacerFoto, alternarGrabar
local ultima = nil
local function contar()
	local n = 0
	for i = 1, FIJAS do if camaras[i] then n += 1 end end
	bDejar.Text = "Dejar cámara " .. n .. "/9"
end

local function quitar(n)
	local c = camaras[n]
	if not c then return end
	c.modelo:Destroy()
	c.mundo:Destroy()
	camaras[n] = nil
	pantallas[n].vista.Visible = false
	pantallas[n].nombre.Text = n == TOTAL and "CAM 10: marca un objetivo" or "CAM " .. n .. " vacía"
	contar()
end

---------------- MINIATURAS ----------------
local function copiarMapa(c)
	c.copiado = c.cf.Position
	c.mundo:ClearAllChildren()
	c.actores = {}
	local fuera = gente()
	if carpeta then table.insert(fuera, carpeta) end
	local params = OverlapParams.new()
	params.FilterType, params.FilterDescendantsInstances = Enum.RaycastFilterType.Exclude, fuera
	local centro = c.cf.Position
	local lista = workspace:GetPartBoundsInRadius(centro, RADIO, params)
	local peso = {}
	for _, p in ipairs(lista) do peso[p] = (p.Position - centro).Magnitude - p.Size.Magnitude / 2 end
	table.sort(lista, function(a, b) return peso[a] < peso[b] end)
	local total = 0
	for _, p in ipairs(lista) do
		if total >= PIEZAS then break end
		if p.Transparency < 1 and not p:IsA("Terrain") then
			local k = copiar(p)
			if k then
				for _, h in ipairs(k:GetChildren()) do
					if not (h:IsA("DataModelMesh") or h:IsA("Decal") or h:IsA("SurfaceAppearance")) then h:Destroy() end
				end
				k.Anchored, k.Parent = true, c.mundo
				total += 1
			end
		end
	end
end

local function actualizarGente(c, lista)
	local vistos = {}
	for _, m in ipairs(lista) do
		if (Cine.centroDe(m) - c.cf.Position).Magnitude < RADIO then
			local a = c.actores[m]
			if not a then
				local modelo, partes = copiarActor(m)
				modelo.Parent = c.mundo
				a = { modelo = modelo, partes = partes }
				c.actores[m] = a
			end
			for _, x in ipairs(m:GetDescendants()) do
				local id = x:IsA("BasePart") and x:GetAttribute("cgid")
				if id and a.partes[id] then a.partes[id].CFrame = x.CFrame end
			end
			vistos[m] = true
		end
	end
	for m, a in pairs(c.actores) do
		if not vistos[m] then a.modelo:Destroy() c.actores[m] = nil end
	end
end

---------------- PESTAÑA ----------------
Cine.seccion(pagina, "Cámaras (máximo 9, la 10 filma al objetivo)")
local fila = Cine.fila(pagina, {
	{ "Quitar todas", function() for n = 1, FIJAS do quitar(n) end end },
	{ "📷 Foto", function() hacerFoto() end },
	{ "● Grabar", function() alternarGrabar() end },
})
bFotoTab, bGrabarTab = fila[2], fila[3]
bDejar = boton(Cine.mandos, UDim2.new(1, -145, 1, -278), UDim2.fromOffset(120, 30), "Dejar cámara 0/9")
bDejar.TextSize = 11
local bRecoger = boton(Cine.mandos, UDim2.new(1, -145, 1, -314), UDim2.fromOffset(120, 30), "Recoger todas", function()
	for n = 1, FIJAS do quitar(n) end
end)
bRecoger.TextSize = 11
bDejar.Activated:Connect(function()
		local libre
		for n = 1, FIJAS do if not camaras[n] then libre = n break end end
		local char = jugador.Character
		local cabeza = char and char:FindFirstChild("Head")
		if not libre or not cabeza then return end
		crear(libre, Cine.activa and Cine.camara() or cabeza.CFrame * CFrame.new(0, 0.5, -3))
		contar()
	end)
for _, b in ipairs(fila) do b.TextSize = 13 end
local function elegida()
	if viendo then return viendo end
	if ultima and camaras[ultima] then return ultima end
	for n = 1, TOTAL do if camaras[n] then return n end end
end

local rejilla = nuevo("Frame", pagina, UDim2.new(), UDim2.new(1, -10, 0, 600))
rejilla.BackgroundTransparency, rejilla.LayoutOrder = 1, 1000
local cuadricula = Instance.new("UIGridLayout", rejilla)
cuadricula.CellPadding, cuadricula.SortOrder = UDim2.fromOffset(6, 6), Enum.SortOrder.LayoutOrder
local function medir()
	local w = math.floor((rejilla.AbsoluteSize.X - 6) / 2)
	if w < 10 then return end
	local h = math.floor(w * 9 / 16)
	cuadricula.CellSize = UDim2.fromOffset(w, h)
	rejilla.Size = UDim2.new(1, -10, 0, 5 * (h + 6))
end
rejilla:GetPropertyChangedSignal("AbsoluteSize"):Connect(medir)

---------------- VER EN GRANDE (calidad real del juego) ----------------
local visor = nuevo("Frame", gui, UDim2.new(), UDim2.fromScale(1, 1))
visor.BackgroundTransparency, visor.Visible, visor.ZIndex = 1, false, 40
local bVolver = boton(visor, UDim2.new(1, -112, 0, 56), UDim2.fromOffset(100, 40), "✕ Volver")
local bQuitar = boton(visor, UDim2.fromOffset(12, 56), UDim2.fromOffset(100, 40), "Quitar")
local bVisual = boton(visor, UDim2.new(0, 12, 1, -60), UDim2.fromOffset(120, 44), "👁 Visual")
local bEfecto = boton(visor, UDim2.new(0, 140, 1, -60), UDim2.fromOffset(170, 44), "Efecto: Normal")
local bFoto = boton(visor, UDim2.new(1, -236, 1, -60), UDim2.fromOffset(100, 44), "📷 Foto")
local bGrabar = boton(visor, UDim2.new(1, -128, 1, -60), UDim2.fromOffset(116, 44), "● Grabar")
local tocar = nuevo("TextButton", visor, UDim2.new(), UDim2.fromScale(1, 1), "")
tocar.BackgroundTransparency, tocar.Visible = 1, false
local controlesVisor = { bVolver, bQuitar, bVisual, bEfecto, bFoto, bGrabar }

local EFECTOS = {
	{ "Normal", Color3.new(1, 1, 1), 0, 0, 0 },
	{ "Cine 1928", Color3.fromRGB(250, 244, 230), -1, 0.35, 0 },
	{ "Sepia", Color3.fromRGB(255, 232, 195), -0.6, 0.15, 0 },
	{ "Noche", Color3.fromRGB(120, 150, 255), -0.3, 0.2, -0.15 },
	{ "Terror", Color3.fromRGB(255, 130, 130), -0.5, 0.4, -0.12 },
	{ "VHS", Color3.fromRGB(210, 255, 230), 0.4, -0.15, 0.05 },
}
local efecto = Instance.new("ColorCorrectionEffect")
efecto.Enabled, efecto.Parent = false, Lighting
local iEfecto = 1

local ocultos = nil
local function limpiar(si) -- Visual: fuera todos los botones, del juego y de Roblox
	if si == (ocultos ~= nil) then return end
	if si then
		ocultos = { guis = {}, core = {} }
		for _, g in ipairs(jugador.PlayerGui:GetChildren()) do
			if g:IsA("ScreenGui") and g ~= gui and g.Enabled then g.Enabled = false table.insert(ocultos.guis, g) end
		end
		for _, t in ipairs(Enum.CoreGuiType:GetEnumItems()) do
			if t ~= Enum.CoreGuiType.All then
				pcall(function()
					ocultos.core[t] = StarterGui:GetCoreGuiEnabled(t)
					StarterGui:SetCoreGuiEnabled(t, false)
				end)
			end
		end
		pcall(function() StarterGui:SetCore("TopbarEnabled", false) end)
	else
		for _, g in ipairs(ocultos.guis) do g.Enabled = true end
		for t, v in pairs(ocultos.core) do pcall(function() StarterGui:SetCoreGuiEnabled(t, v) end) end
		pcall(function() StarterGui:SetCore("TopbarEnabled", true) end)
		ocultos = nil
	end
	for _, b in ipairs(controlesVisor) do b.Visible = not si end
	tocar.Visible = si
end

---------------- FOTO Y VIDEO (se guardan para el Almacén) ----------------
local function cuadro(toma, cf)
	local f = { cf = cf, partes = {} }
	for _, m in ipairs(toma.gente) do
		if m.Parent and (Cine.centroDe(m) - cf.Position).Magnitude < 250 then
			if not toma.actores[m] then toma.actores[m] = copiarActor(m) end
			for _, x in ipairs(m:GetDescendants()) do
				local id = x:IsA("BasePart") and x:GetAttribute("cgid")
				if id then f.partes[id] = x.CFrame end
			end
		end
	end
	table.insert(toma.cuadros, f)
end

local function pararGrabacion()
	if not grabando then return end
	if #grabando.cuadros > 1 then
		table.insert(Cine.videos, grabando)
		if #Cine.videos > 5 then table.remove(Cine.videos, 1) end
	end
	grabando = nil
	bGrabar.Text, bGrabarTab.Text = "● Grabar", "● Grabar"
end

hacerFoto = function()
	local n = elegida()
	local c = n and camaras[n]
	if not c then return end
	local toma = { camara = n, gente = gente(), actores = {}, cuadros = {} }
	cuadro(toma, ojo(c))
	table.insert(Cine.fotos, toma)
	if #Cine.fotos > 30 then table.remove(Cine.fotos, 1) end
	bFoto.Text, bFotoTab.Text = "✔ CAM " .. n, "✔ CAM " .. n
	task.delay(1, function() bFoto.Text, bFotoTab.Text = "📷 Foto", "📷 Foto" end)
end
alternarGrabar = function()
	if grabando then pararGrabacion() return end
	local n = elegida()
	if n then grabando = { camara = n, gente = gente(), actores = {}, cuadros = {}, reloj = PASO } end
end
bFoto.Activated:Connect(hacerFoto)
bGrabar.Activated:Connect(alternarGrabar)

local function cerrar()
	if not viendo then return end
	pararGrabacion()
	limpiar(false)
	viendo = nil
	RunService:UnbindFromRenderStep("CineMonitor")
	local cam = workspace.CurrentCamera
	cam.CameraType, cam.FieldOfView = Enum.CameraType.Custom, 70
	visor.Visible, efecto.Enabled = false, false
	for _, g in ipairs(gui:GetChildren()) do
		if g:GetAttribute("antes") ~= nil then
			g.Visible = g:GetAttribute("antes")
			g:SetAttribute("antes", nil)
		end
	end
	fondo.Visible = true
end

local function ver(n)
	if not camaras[n] or viendo then return end
	Cine.apagar()
	viendo, ultima = n, n
	for _, g in ipairs(gui:GetChildren()) do
		if g:IsA("GuiObject") and g ~= visor then
			g:SetAttribute("antes", g.Visible)
			g.Visible = false
		end
	end
	visor.Visible, efecto.Enabled, bQuitar.Visible = true, true, n <= FIJAS
	RunService:BindToRenderStep("CineMonitor", Enum.RenderPriority.Camera.Value + 2, function()
		local c = camaras[viendo]
		if not c then cerrar() return end
		local cam = workspace.CurrentCamera
		cam.CameraType, cam.CFrame, cam.FieldOfView = Enum.CameraType.Scriptable, ojo(c), 70
	end)
end

bVolver.Activated:Connect(cerrar)
bVisual.Activated:Connect(function() limpiar(true) end)
bQuitar.Activated:Connect(function()
	local n = viendo
	cerrar()
	if n then quitar(n) end
end)
tocar.Activated:Connect(function() limpiar(false) end)
bEfecto.Activated:Connect(function()
	iEfecto = iEfecto % #EFECTOS + 1
	local e = EFECTOS[iEfecto]
	efecto.TintColor, efecto.Saturation, efecto.Contrast, efecto.Brightness = e[2], e[3], e[4], e[5]
	bEfecto.Text = "Efecto: " .. e[1]
end)

for n = 1, TOTAL do
	local m = nuevo("TextButton", rejilla, UDim2.new(), UDim2.new(), "")
	m.BackgroundColor3, m.LayoutOrder = Cine.colores.boton, n
	local vista = nuevo("ViewportFrame", m, UDim2.new(), UDim2.fromScale(1, 1))
	vista.BackgroundColor3, vista.Visible = Color3.fromRGB(135, 190, 240), false
	vista.Ambient, vista.LightColor = Color3.fromRGB(160, 160, 165), Color3.fromRGB(255, 245, 230)
	vista.LightDirection = Vector3.new(-0.5, -1, -0.3)
	local lente = Instance.new("Camera", vista)
	vista.CurrentCamera = lente
	local nombre = nuevo("TextLabel", m, UDim2.new(), UDim2.new(0.8, 0, 0, 18),
		n == TOTAL and "CAM 10: marca un objetivo" or "CAM " .. n .. " vacía")
	nombre.BackgroundTransparency, nombre.TextSize = 0.4, 11
	pantallas[n] = { marco = m, vista = vista, lente = lente, nombre = nombre }
	m.Activated:Connect(function() ver(n) end)
end

---------------- BUCLE: solo trabaja lo que se ve ----------------
local reloj, centro10 = 0, nil
table.insert(Cine.alCuadro, function(dt)
	local verMenu = fondo.Visible and pagina.Visible
	local m = Cine.objetivo
	if not m or not m:IsDescendantOf(workspace) then
		quitar(TOTAL)
		centro10 = nil
	else -- la 10 sigue siempre al objetivo
		local meta = Cine.centroDe(m) + Vector3.new(0, 1, 0)
		local f = m:GetPivot().LookVector * Vector3.new(1, 0, 1)
		f = f.Magnitude > 0.1 and f.Unit or Vector3.zAxis
		local salto = not centro10 or (meta - centro10).Magnitude > 40
		centro10 = salto and meta or centro10:Lerp(meta, 1 - math.exp(-7 * dt))
		local deseada = centro10 - f * 10 + Vector3.new(0, 3.5, 0)
		local params = RaycastParams.new()
		params.FilterType, params.FilterDescendantsInstances = Enum.RaycastFilterType.Exclude, { m, jugador.Character, carpeta }
		params.RespectCanCollide = true
		local golpe = workspace:Raycast(centro10, deseada - centro10, params)
		if golpe then deseada = golpe.Position + (centro10 - deseada).Unit * 0.6 end
		if not camaras[TOTAL] then crear(TOTAL, CFrame.lookAt(deseada, centro10)) end
		local c = camaras[TOTAL]
		local pos = salto and deseada or c.cf.Position:Lerp(deseada, 1 - math.exp(-4 * dt))
		c.cf = CFrame.lookAt(pos, centro10)
		c.modelo:PivotTo(c.cf)
		pantallas[TOTAL].lente.CFrame = ojo(c)
	end

	if grabando then
		grabando.reloj += dt
		local c = camaras[grabando.camara]
		if not c or #grabando.cuadros * PASO >= 60 then
			pararGrabacion()
		elseif grabando.reloj >= PASO then
			grabando.reloj = 0
			cuadro(grabando, ojo(c))
			bGrabar.Text = string.format("■ Parar %.0f", #grabando.cuadros * PASO)
			bGrabarTab.Text = bGrabar.Text
		end
	end

	if not verMenu then return end
	reloj += dt
	if reloj < 0.12 then return end
	reloj = 0
	medir()
	local arriba, abajo = pagina.AbsolutePosition.Y, pagina.AbsolutePosition.Y + pagina.AbsoluteSize.Y
	local lista, copio = gente(), false
	for n, c in pairs(camaras) do
		local p = pantallas[n]
		local y = p.marco.AbsolutePosition.Y
		local seVe = y < abajo and y + p.marco.AbsoluteSize.Y > arriba
		p.vista.Visible = seVe
		if seVe then
			if (not c.copiado or (c.copiado - c.cf.Position).Magnitude > 60) and not copio then
				copio = true -- un mapa por vuelta, sin tirones
				copiarMapa(c)
			end
			actualizarGente(c, lista)
		end
	end
end)
jugador.CharacterAdded:Connect(cerrar)
end)()
---------------- FIN PARTE 2 · pega la siguiente parte debajo ----------------
---------------- PARTE 3: 20 TOMAS ----------------
;(function()
local UP = Vector3.yAxis
local pagina = Cine.pestana("Tomas")
local fondo = pagina.Parent
local actual, tiempo, centro, frente, inclinacion = 0, 0, nil, nil, 0
local offA, offH, vel = 0, 0, 1
local botones, estado = {}, nil

local function suave(x) return x * x * (3 - 2 * x) end

-- cada toma recibe: centro (c), frente (f), derecha (d), tiempo (t), cabeza (h)
-- y devuelve: posición, a dónde mira, zoom e inclinación
local function lado(f, d, a) return f * math.cos(a) + d * math.sin(a) end
local TOMAS = {
	{ "Órbita", function(c, f, d, t) return c + lado(f, d, t * 0.6) * 10 + UP * (2 + math.sin(t * 0.5) * 2), c end },
	{ "Seguimiento", function(c, f, d, t)
		return c - f * (9 + math.cos(t * 0.5) * 3) + d * (math.sin(t * 0.7) * 2) + UP * (3 + math.sin(t)), c end },
	{ "Frontal", function(c, f, d, t) return c + f * (9 + math.sin(t * 0.6) * 4) + d * (math.sin(t * 0.4) * 3) + UP, c end },
	{ "Travelling", function(c, f, d, t) return c + d * 9 + f * (math.sin(t * 0.6) * 10) + UP, c end },
	{ "Heroico", function(c, f, d, t)
		return c + f * 7 + d * (math.sin(t * 0.4) * 4) + UP * (-2.5 + (1 - math.cos(t * 0.6)) * 2), c + UP, 80 end },
	{ "Cenital", function(c, f, d, t)
		return c + UP * (14 + math.cos(t * 0.5) * 4) + lado(f, d, t * 0.4) * 3, c, 60 end },
	{ "Grúa", function(c, f, d, t)
		return c + lado(f, d, math.pi + t * 0.3) * 11 + UP * (1 + (1 - math.cos(t * 0.45)) * 5), c end },
	{ "Primer plano", function(c, f, d, t, h)
		return h + lado(f, d, math.sin(t * 0.5) * 0.9) * (6 - math.sin(t * 0.3)), h, 35 end },
	{ "Vértigo", function(c, f, d, t)
		local lejos = 13 + math.sin(t * 0.6) * 7
		return c + f * lejos, c, math.deg(2 * math.atan(6 / lejos)) end },
	{ "Holandés", function(c, f, d, t)
		return c + lado(f, d, t * 0.35) * 8 - UP * 0.5, c, 70, math.sin(t * 0.8) * 0.35 end },
	{ "Picada de dron", function(c, f, d, t)
		local e = suave((t % 6) / 6)
		return c + f * (18 - 13 * e) + d * (6 - 6 * e) + UP * (24 - 22 * e), c end },
	{ "Espiral", function(c, f, d, t)
		local s = t % 12
		return c + lado(f, d, s * 0.9) * (6 + s * 0.7) + UP * (s - 1), c end },
	{ "Sobre el hombro", function(c, f, d, t)
		return c - f * 4.5 + d * 2 + UP * (2.2 + math.sin(t) * 0.15), c + f * 9 + UP, 65 end },
	{ "Ras de suelo", function(c, f, d, t)
		return c + lado(f, d, math.sin(t * 0.4) * 1.3) * 7 - UP * 2.4, c + UP * 0.8, 78 end },
	{ "Cámara en mano", function(c, f, d, t)
		local x, y = math.noise(t * 1.6, 0), math.noise(0, t * 1.9)
		return c + f * 8 + d * (2 + x) + UP * (1 + y), c + d * x * 0.5 + UP * y * 0.5, 60 end },
	{ "Giro 360", function(c, f, d, t) return c + lado(f, d, t * 2.2) * 8 + UP * 1.5, c, 75 end },
	{ "Épico", function(c, f, d, t)
		local e = suave((t % 12) / 12)
		return c + lado(f, d, 0.5 + e) * (5 + 38 * e) + UP * (1 + 18 * e), c end },
	{ "Zoom a los ojos", function(c, f, d, t, h)
		return h + f * 7, h, 48 - 36 * suave(math.min((t % 7) / 5, 1)) end },
	{ "Lateral", function(c, f, d, t) return c + d * 8.5 + f * (math.sin(t * 0.3) * 1.5) + UP * 0.5, c, 60 end },
	{ "Pies a cabeza", function(c, f, d, t)
		local y = -2.5 + 5 * suave((t % 7) / 7)
		return c + f * 6.5 + UP * y, c + UP * y, 45 end },
}

local function detener()
	actual, Cine.toma, centro, inclinacion = 0, nil, nil, 0
	RunService:UnbindFromRenderStep("CineTomas")
	for i, b in pairs(botones) do Cine.marcar(b, i == 0) end
end

local function calcular(dt)
	local m = Cine.objetivo
	if not m or not m:IsDescendantOf(workspace) then return nil end
	local torso = Cine.centroDe(m)
	local cuerpo = m:FindFirstChild("HumanoidRootPart")
	local f = (cuerpo and cuerpo.CFrame or m:GetPivot()).LookVector * Vector3.new(1, 0, 1)
	f = f.Magnitude > 0.1 and f.Unit or frente or Vector3.zAxis
	local meta = torso + UP * 0.5
	if not centro or (meta - centro).Magnitude > 40 then
		centro, frente = meta, f
	else -- movimiento natural: de lado responde rápido y en los saltos amortigua
		local h = centro:Lerp(meta, 1 - math.exp(-9 * dt))
		local v = centro.Y + (meta.Y - centro.Y) * (1 - math.exp(-5 * dt))
		centro = Vector3.new(h.X, v, h.Z)
		local nf = frente:Lerp(f, 1 - math.exp(-2 * dt))
		frente = nf.Magnitude > 0.1 and nf.Unit or f
	end
	tiempo += dt * vel
	local cabeza = m:FindFirstChild("Head")
	local h = centro + UP * (cabeza and math.clamp(cabeza.Position.Y - torso.Y, 0.5, 4) or 1.5)
	local pos, mira, fov, giro = TOMAS[actual][2](centro, frente, frente:Cross(UP), tiempo, h)
	-- tus ajustes con el dedo: rodear y subir
	pos = mira + CFrame.Angles(0, offA, 0):VectorToWorldSpace(pos - mira) + UP * offH
	local params = RaycastParams.new()
	params.FilterType, params.RespectCanCollide = Enum.RaycastFilterType.Exclude, true
	params.FilterDescendantsInstances = { m, jugador.Character }
	local golpe = workspace:Raycast(mira, pos - mira, params)
	if golpe then pos = golpe.Position + (mira - pos).Unit * 0.6 end
	inclinacion = giro or 0
	return pos, mira, fov or 70
end

local function elegir(n)
	if n == 0 then detener() return end
	if not Cine.objetivo then
		estado.Text = "Primero marca un objetivo en la pestaña Cámara"
		return
	end
	Cine.encender()
	if not Cine.activa then return end
	actual, tiempo, centro, offA, offH = n, 0, nil, 0, 0
	Cine.toma = calcular
	for i, b in pairs(botones) do Cine.marcar(b, i == n) end
	fondo.Visible = false
	RunService:UnbindFromRenderStep("CineTomas")
	RunService:BindToRenderStep("CineTomas", Enum.RenderPriority.Camera.Value + 3, function()
		if not Cine.activa then detener() return end
		if centro then -- las tomas se ven por el lente
			local cam = workspace.CurrentCamera
			cam.CFrame = Cine.camara() * CFrame.new(0, 0, -2) * CFrame.Angles(0, 0, inclinacion)
		end
	end)
end

---------------- PESTAÑA ----------------
estado = Cine.seccion(pagina, "Marca un objetivo en Cámara y elige una toma")
estado.Size = UDim2.new(1, -10, 0, 40)
local control = Cine.fila(pagina, {
	{ "Libre", function() elegir(0) end },
	{ "Velocidad: 1x", function(b)
		vel = vel >= 2 and 0.5 or vel + 0.5
		b.Text = "Velocidad: " .. vel .. "x"
	end },
})
botones[0] = control[1]
Cine.marcar(control[1], true)
for i = 1, #TOMAS, 3 do
	local lista = {}
	for n = i, math.min(i + 2, #TOMAS) do
		table.insert(lista, { n .. ". " .. TOMAS[n][1], function()
			estado.Text = "Marca un objetivo en Cámara y elige una toma"
			elegir(n)
		end })
	end
	for k, b in ipairs(Cine.fila(pagina, lista)) do botones[i + k - 1] = b end
end

UIS.InputChanged:Connect(function(i, enInterfaz)
	if actual == 0 or enInterfaz or i.UserInputType ~= Enum.UserInputType.Touch then return end
	if i.Position.X < workspace.CurrentCamera.ViewportSize.X * 0.4 then return end
	offA -= i.Delta.X * 0.006
	offH = math.clamp(offH + i.Delta.Y * 0.03, -3, 10)
end)
end)()
---------------- PARTE 4: ALMACÉN (pegar debajo de la PARTE 3) ----------------
;(function()
local StarterGui = game:GetService("StarterGui")
local MAX_FOTOS, MAX_VIDEOS, PASO = 100, 30, 1 / 15
local ESPACIO = 200 * 1024 ^ 2 -- espacio máximo del almacén: 200 MB
local gui, nuevo, boton = Cine.gui, Cine.nuevo, Cine.boton
local CREMA, BOTON, BORDE = Cine.colores.crema, Cine.colores.boton, Cine.colores.borde
local fotos, videos, plantillas = {}, {}, {}
local viendo, cambio = nil, true
Cine.fotos, Cine.videos = Cine.fotos or {}, Cine.videos or {}

local pagina = Cine.pestana("Almacén")
local fondo = pagina.Parent

---------------- TAMAÑOS (estimados a partir de los datos guardados) ----------------
local pesos = setmetatable({}, { __mode = "k" })
local function pesoModelo(p)
	if not pesos[p] then pesos[p] = (#p:GetDescendants() + 1) * 500 end
	return pesos[p]
end
local function pesoCuadros(t)
	if not pesos[t] then
		local b = 0
		for _, f in ipairs(t.cuadros) do
			b += 100
			for _ in pairs(f.partes) do b += 80 end
		end
		pesos[t] = b
	end
	return pesos[t]
end
local function pesoToma(t)
	local b = pesoCuadros(t)
	for _, p in pairs(t.actores) do b += pesoModelo(p) end
	return b
end
local function texto(b)
	if b >= 1024 ^ 3 then return string.format("%.2f GB", b / 1024 ^ 3) end
	if b >= 1024 ^ 2 then return string.format("%.1f MB", b / 1024 ^ 2) end
	return string.format("%.0f KB", b / 1024)
end

---------------- BARRA Y NUBE (nube a la derecha) ----------------
local cabecera = nuevo("Frame", pagina, UDim2.new(), UDim2.new(1, -10, 0, 44))
cabecera.BackgroundTransparency, cabecera.LayoutOrder = 1, 0
local nube = nuevo("TextLabel", cabecera, UDim2.new(1, -46, 0, 0), UDim2.fromOffset(46, 44), "☁")
nube.BackgroundTransparency, nube.TextSize = 1, 40
local barra = nuevo("Frame", cabecera, UDim2.fromOffset(2, 9), UDim2.new(1, -56, 0, 26))
barra.BackgroundColor3 = BOTON
Instance.new("UICorner", barra).CornerRadius = UDim.new(1, 0)
local borde = Instance.new("UIStroke", barra)
borde.Color, borde.Thickness = BORDE, 2
local relleno = nuevo("Frame", barra, UDim2.new(), UDim2.fromScale(0, 1))
relleno.BackgroundColor3 = BORDE
Instance.new("UICorner", relleno).CornerRadius = UDim.new(1, 0)
local cuanto = nuevo("TextLabel", barra, UDim2.new(), UDim2.fromScale(1, 1), "0 KB de 200 MB")
cuanto.BackgroundTransparency, cuanto.ZIndex, cuanto.TextSize = 1, 3, 12
cuanto.TextStrokeTransparency = 0

local refrescar
Cine.fila(pagina, { { "Borrar todo", function(b)
	if b:GetAttribute("seguro") then
		table.clear(fotos)
		table.clear(videos)
		for _, p in pairs(plantillas) do p:Destroy() end
		table.clear(plantillas)
		b:SetAttribute("seguro", nil)
		b.Text = "Borrar todo"
		cambio = true
	else
		b:SetAttribute("seguro", true)
		b.Text = "Toca otra vez para borrar"
		task.delay(3, function() b:SetAttribute("seguro", nil) b.Text = "Borrar todo" end)
	end
end } })

local rejilla = nuevo("Frame", pagina, UDim2.new(), UDim2.new(1, -10, 0, 0))
rejilla.BackgroundTransparency, rejilla.LayoutOrder, rejilla.AutomaticSize = 1, 100000, Enum.AutomaticSize.Y
local celdas = Instance.new("UIGridLayout", rejilla)
celdas.CellSize, celdas.CellPadding = UDim2.new(0.333, -6, 0, 78), UDim2.fromOffset(6, 6)
celdas.SortOrder = Enum.SortOrder.LayoutOrder

---------------- VISOR ----------------
local visor = nuevo("Frame", gui, UDim2.new(), UDim2.fromScale(1, 1))
visor.BackgroundTransparency, visor.Visible, visor.ZIndex = 1, false, 40
local bVolver = boton(visor, UDim2.new(1, -112, 0, 56), UDim2.fromOffset(100, 40), "✕ Volver")
local bBorrar = boton(visor, UDim2.fromOffset(12, 56), UDim2.fromOffset(100, 40), "Borrar")
local bVisual = boton(visor, UDim2.new(0, 12, 1, -60), UDim2.fromOffset(130, 44), "👁 Visual")
local bEfecto = boton(visor, UDim2.new(0, 150, 1, -60), UDim2.fromOffset(180, 44), "Efecto: Normal")
local tocar = nuevo("TextButton", visor, UDim2.new(), UDim2.fromScale(1, 1), "")
tocar.BackgroundTransparency, tocar.Visible = 1, false

local EFECTOS = {
	{ "Normal", Color3.new(1, 1, 1), 0, 0, 0 },
	{ "Cine 1928", Color3.fromRGB(250, 244, 230), -1, 0.35, 0 },
	{ "Sepia", Color3.fromRGB(255, 232, 195), -0.6, 0.15, 0 },
	{ "Noche", Color3.fromRGB(120, 150, 255), -0.3, 0.2, -0.15 },
	{ "Terror", Color3.fromRGB(255, 130, 130), -0.5, 0.4, -0.12 },
	{ "VHS", Color3.fromRGB(210, 255, 230), 0.4, -0.15, 0.05 },
}
local efecto = Instance.new("ColorCorrectionEffect")
efecto.Enabled, efecto.Parent = false, Lighting
local iEfecto, ocultos = 1, nil

local function limpiar(si)
	if si == (ocultos ~= nil) then return end
	if si then
		ocultos = { guis = {}, core = {} }
		for _, g in ipairs(jugador.PlayerGui:GetChildren()) do
			if g:IsA("ScreenGui") and g ~= gui and g.Enabled then g.Enabled = false table.insert(ocultos.guis, g) end
		end
		for _, t in ipairs(Enum.CoreGuiType:GetEnumItems()) do
			if t ~= Enum.CoreGuiType.All then
				pcall(function()
					ocultos.core[t] = StarterGui:GetCoreGuiEnabled(t)
					StarterGui:SetCoreGuiEnabled(t, false)
				end)
			end
		end
		pcall(function() StarterGui:SetCore("TopbarEnabled", false) end)
	else
		for _, g in ipairs(ocultos.guis) do g.Enabled = true end
		for t, v in pairs(ocultos.core) do pcall(function() StarterGui:SetCoreGuiEnabled(t, v) end) end
		pcall(function() StarterGui:SetCore("TopbarEnabled", true) end)
		ocultos = nil
	end
	for _, b in ipairs({ bVolver, bBorrar, bVisual, bEfecto }) do b.Visible = not si end
	tocar.Visible = si
end

local function cerrar()
	if not viendo then return end
	local v = viendo
	viendo = nil
	RunService:UnbindFromRenderStep("CineAlmacen")
	limpiar(false)
	v.carpeta:Destroy()
	for x in pairs(v.tapadas) do
		if x.Parent then x.LocalTransparencyModifier = 0 end
	end
	local cam = workspace.CurrentCamera
	cam.CameraType, cam.FieldOfView = Enum.CameraType.Custom, 70
	visor.Visible, efecto.Enabled = false, false
	for _, g in ipairs(gui:GetChildren()) do
		if g:GetAttribute("antes4") ~= nil then
			g.Visible = g:GetAttribute("antes4")
			g:SetAttribute("antes4", nil)
		end
	end
	fondo.Visible = true
end

local function ver(lista, toma)
	if viendo then return end
	Cine.apagar()
	local v = { lista = lista, toma = toma, actores = {}, tapadas = {}, reales = {}, reloj = 0 }
	for _, m in ipairs(Cine.personas()) do table.insert(v.reales, m) end
	if jugador.Character then table.insert(v.reales, jugador.Character) end
	v.carpeta = Instance.new("Folder")
	v.carpeta.Name = "Repeticion"
	for m, plantilla in pairs(toma.actores) do
		local c, partes = plantilla:Clone(), {}
		for _, x in ipairs(c:GetDescendants()) do
			local id = x:IsA("BasePart") and x:GetAttribute("cgid")
			if id then partes[x] = id end
		end
		v.actores[m] = { modelo = c, partes = partes }
	end
	v.carpeta.Parent = workspace
	viendo = v
	for _, g in ipairs(gui:GetChildren()) do
		if g:IsA("GuiObject") and g ~= visor then
			g:SetAttribute("antes4", g.Visible)
			g.Visible = false
		end
	end
	visor.Visible, efecto.Enabled = true, true
	RunService:BindToRenderStep("CineAlmacen", Enum.RenderPriority.Last.Value, function(dt)
		local cuadros = toma.cuadros
		v.reloj = (v.reloj + dt) % (#cuadros * PASO)
		local k = math.clamp(math.floor(v.reloj / PASO) + 1, 1, #cuadros)
		local a, b = cuadros[k], cuadros[math.min(k + 1, #cuadros)]
		local t = math.clamp(v.reloj / PASO - (k - 1), 0, 1)
		local cam = workspace.CurrentCamera
		cam.CameraType, cam.CFrame, cam.FieldOfView = Enum.CameraType.Scriptable, a.cf:Lerp(b.cf, t), 70
		for _, actor in pairs(v.actores) do
			local presente = false
			for parte, id in pairs(actor.partes) do
				local p = a.partes[id]
				if p then
					presente = true
					parte.CFrame = p:Lerp(b.partes[id] or p, t)
				end
			end
			actor.modelo.Parent = presente and v.carpeta or nil
		end
		for _, m in ipairs(v.reales) do -- los de ahora no salen en lo grabado
			for _, x in ipairs(m:GetDescendants()) do
				if x:IsA("BasePart") then x.LocalTransparencyModifier = 1 v.tapadas[x] = true end
			end
		end
	end)
end

bVolver.Activated:Connect(cerrar)
bBorrar.Activated:Connect(function()
	if not viendo then return end
	local i = table.find(viendo.lista, viendo.toma)
	if i then table.remove(viendo.lista, i) end
	cambio = true
	cerrar()
end)
bVisual.Activated:Connect(function() limpiar(true) end)
tocar.Activated:Connect(function() limpiar(false) end)
bEfecto.Activated:Connect(function()
	iEfecto = iEfecto % #EFECTOS + 1
	local e = EFECTOS[iEfecto]
	efecto.TintColor, efecto.Saturation, efecto.Contrast, efecto.Brightness = e[2], e[3], e[4], e[5]
	bEfecto.Text = "Efecto: " .. e[1]
end)

---------------- LISTA ----------------
refrescar = function()
	cambio = false
	for _, x in ipairs(rejilla:GetChildren()) do
		if x:IsA("GuiButton") then x:Destroy() end
	end
	local orden, total, contados = 0, 0, {}
	local function carta(nombre, lista, toma)
		orden += 1
		local b = boton(rejilla, UDim2.new(), UDim2.new(), nombre .. "\n" .. texto(pesoToma(toma)),
			function() ver(lista, toma) end)
		b.LayoutOrder, b.TextSize = orden, 13
		total += pesoCuadros(toma)
		for _, p in pairs(toma.actores) do -- un muñeco compartido se cuenta una sola vez
			if not contados[p] then
				contados[p] = true
				total += pesoModelo(p)
			end
		end
	end
	for i = #videos, 1, -1 do
		local t = videos[i]
		carta(string.format("▶ Video %d\nCAM %d · %.0f s", i, t.camara, #t.cuadros * PASO), videos, t)
	end
	for i = #fotos, 1, -1 do
		carta(string.format("📷 Foto %d\nCAM %d", i, fotos[i].camara), fotos, fotos[i])
	end
	cuanto.Text = texto(total) .. " de " .. texto(ESPACIO) .. " · libre " .. texto(math.max(0, ESPACIO - total))
	local usado = math.clamp(total / ESPACIO, 0, 1)
	relleno.Size = UDim2.fromScale(usado > 0 and math.max(usado, 0.03) or 0, 1)
	relleno.Visible = usado > 0
end

-- guarda aquí todo lo que se toma en Monitores
local function recoger(entrada, destino, maximo)
	while #entrada > 0 do
		local toma = table.remove(entrada, 1)
		for m, p in pairs(toma.actores) do -- un solo muñeco por personaje: gasta menos memoria
			if plantillas[m] and plantillas[m] ~= p then
				p:Destroy()
				toma.actores[m] = plantillas[m]
			else
				plantillas[m] = p
			end
		end
		toma.gente = nil
		local ocupado, vistos = pesoCuadros(toma), {}
		local function sumar(t)
			for _, p in pairs(t.actores) do
				if not vistos[p] then vistos[p] = true ocupado += pesoModelo(p) end
			end
		end
		sumar(toma)
		for _, lista in ipairs({ fotos, videos }) do
			for _, t in ipairs(lista) do ocupado += pesoCuadros(t) sumar(t) end
		end
		if ocupado > ESPACIO then continue end -- almacén lleno: borra algo para guardar más
		table.insert(destino, toma)
		if #destino > maximo then table.remove(destino, 1) end
		cambio = true
	end
end
table.insert(Cine.alCuadro, function()
	recoger(Cine.fotos, fotos, MAX_FOTOS)
	recoger(Cine.videos, videos, MAX_VIDEOS)
	if cambio and fondo.Visible and pagina.Visible then refrescar() end
end)
jugador.CharacterAdded:Connect(cerrar)
end)()
---------------- FIN PARTE 4 · pega la siguiente parte debajo ----------------
