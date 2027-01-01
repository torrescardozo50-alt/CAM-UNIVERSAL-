
-- CÁMARA DE CINE v11 - CÓDIGO INTEGRADO (5 SECCIONES)
-- Adaptación de compatibilidad: inicialización tolerante y recuperación de cámara.
local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local jugador = Players.LocalPlayer
-- OPTIMIZACIÓN: en vez de revisar todo el mapa a cada rato, se anota quién tiene Humanoid
local opt = {}
do
	local humanos, partes = {}, setmetatable({}, { __mode = "k" })
	local function anotar(x) if x:IsA("Humanoid") then humanos[x] = true end end
	for _, x in ipairs(workspace:GetDescendants()) do anotar(x) end
	workspace.DescendantAdded:Connect(anotar)
	workspace.DescendantRemoving:Connect(function(x) humanos[x] = nil end)
	function opt.humanos()
		local t = {}
		for h in pairs(humanos) do table.insert(t, h) end
		return t
	end
	function opt.partes(m) -- lista de partes de un personaje, renovada cada segundo
		local c = partes[m]
		if not c or os.clock() - c.hora > 1 then
			c = { hora = os.clock(), lista = {} }
			for _, x in ipairs(m:GetDescendants()) do
				if x:IsA("BasePart") then table.insert(c.lista, x) end
			end
			partes[m] = c
		end
		return c.lista
	end
end
if not jugador then
	error("Cámara de Cine: debe ejecutarse desde el cliente (LocalScript).")
end

-- Adaptación: PlayerModule no existe en todos los clientes/juegos y no debe
-- bloquear la carga de toda la interfaz mientras se espera.
local function obtenerCamara()
	local cam = workspace.CurrentCamera
	while not cam do
		workspace:GetPropertyChangedSignal("CurrentCamera"):Wait()
		cam = workspace.CurrentCamera
	end
	return cam
end

local controles
 task.spawn(function()
	local ok, resultado = pcall(function()
		local scripts = jugador:WaitForChild("PlayerScripts", 8)
		if not scripts then return nil end
		local modulo = scripts:WaitForChild("PlayerModule", 8)
		if not modulo then return nil end
		return require(modulo):GetControls()
	end)
	if ok then controles = resultado end
end)

local activa, tercera, filtro = false, true, true
local velocidad, GIRO = 30, 0.006
local posicion, yaw, pitch = Vector3.zero, 0, 0
local subir, bajar = 0, 0
local miradas, raiz = {}, nil
local humano, velocidadAntes
local sitio, candado, giroAntes
local verYaw, verPitch, distancia = 0, 0, 9
local modoAngulo, suave = false, true
local zoom, inclinar, zoomDir, rollDir = 70, 0, 0, 0
local fovAntes = 70
local offA, offH, offD, offZ, offR = 0, 0, 1, 0, 0 -- tus ajustes sobre una toma
local objetivo, jugadorObjetivo, marcando, toma, tToma = nil, nil, false, 0, 0
local aim = false
local centro, frente -- punto y dirección suavizados del objetivo

---------------- CÁMARA ANTIGUA ----------------
local NEGRO, METAL, MADERA = Color3.fromRGB(25, 25, 25), Color3.fromRGB(150, 140, 120), Color3.fromRGB(90, 55, 30)
local modelo, piezas = nil, {}

local function pieza(tam, offset, color, cilindro, carrete)
	local p = Instance.new("Part")
	if cilindro then p.Shape = Enum.PartType.Cylinder end
	p.Size, p.Color, p.Material = tam, color, Enum.Material.SmoothPlastic
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.Parent = modelo
	table.insert(piezas, { p = p, offset = offset, carrete = carrete })
end

local function crearModelo()
	modelo, piezas = Instance.new("Model"), {}
	modelo.Name = "CamaraCine"
	local lente = CFrame.Angles(0, math.rad(90), 0)
	pieza(Vector3.new(0.9, 1.2, 1.8), CFrame.new(), NEGRO)
	pieza(Vector3.new(0.95, 0.2, 1.85), CFrame.new(0, -0.4, 0), MADERA)
	pieza(Vector3.new(0.8, 0.6, 0.6), CFrame.new(0, 0, -1.25) * lente, METAL, true)
	pieza(Vector3.new(0.3, 0.9, 0.9), CFrame.new(0, 0, -1.75) * lente, NEGRO, true)
	for _, z in ipairs({ -0.6, 0.7 }) do
		local eje = CFrame.new(0, 1.25, z)
		pieza(Vector3.new(0.3, 1.3, 1.3), eje, NEGRO, true, { eje, CFrame.new() })
		pieza(Vector3.new(0.34, 1, 0.16), eje, METAL, false, { eje, CFrame.new() })
		pieza(Vector3.new(0.34, 0.16, 1), eje, METAL, false, { eje, CFrame.new() })
	end
	pieza(Vector3.new(0.4, 0.4, 0.7), CFrame.new(-0.45, 0.25, 1.1), NEGRO)
	pieza(Vector3.new(0.6, 0.12, 0.12), CFrame.new(0.7, -0.1, 0.3), METAL)
	pieza(Vector3.new(0.12, 0.5, 0.12), CFrame.new(1, -0.3, 0.3), MADERA)
	modelo.Parent = workspace
end

---------------- INTERFAZ ----------------
local gui = Instance.new("ScreenGui")
gui.ResetOnSpawn, gui.IgnoreGuiInset = false, true
gui.Parent = jugador:WaitForChild("PlayerGui")

local function nuevo(clase, padre, pos, tam, texto)
	local o = Instance.new(clase)
	o.Position, o.Size, o.BorderSizePixel = pos, tam, 0
	o.BackgroundColor3 = Color3.new(0, 0, 0)
	if texto then o.Text, o.TextColor3, o.TextSize, o.Font = texto, Color3.new(1, 1, 1), 14, Enum.Font.SpecialElite end
	o.Parent = padre
	return o
end

local function redondo(o, r)
	Instance.new("UICorner", o).CornerRadius = r or UDim.new(0, 10)
	return o
end

local marco = nuevo("Frame", gui, UDim2.new(), UDim2.fromScale(1, 1))
marco.BackgroundTransparency, marco.Visible = 1, false
nuevo("Frame", marco, UDim2.new(), UDim2.fromScale(1, 0.09))
nuevo("Frame", marco, UDim2.fromScale(0, 0.91), UDim2.fromScale(1, 0.09))
local rec = nuevo("TextLabel", marco, UDim2.fromScale(0.45, 0.11), UDim2.fromOffset(90, 22), "● REC")
rec.BackgroundTransparency, rec.TextColor3 = 1, Color3.fromRGB(255, 60, 60)
local sepia = Instance.new("ColorCorrectionEffect")
sepia.TintColor, sepia.Saturation, sepia.Contrast = Color3.fromRGB(250, 244, 230), -1, 0.25
sepia.Enabled, sepia.Parent = false, Lighting

local mandos = nuevo("Frame", gui, UDim2.new(), UDim2.fromScale(1, 1))
mandos.BackgroundTransparency, mandos.Visible = 1, false
local bSubir = redondo(nuevo("TextButton", mandos, UDim2.new(1, -80, 1, -170), UDim2.fromOffset(55, 55), "▲"))
local bBajar = redondo(nuevo("TextButton", mandos, UDim2.new(1, -80, 1, -105), UDim2.fromOffset(55, 55), "▼"))

local abrir = redondo(nuevo("TextButton", gui, UDim2.new(0, 12, 0.3, 0), UDim2.fromOffset(48, 48), "🎬"), UDim.new(1, 0))
local menu = redondo(nuevo("Frame", gui, UDim2.new(0, 70, 0.22, 0), UDim2.fromOffset(470, 241)))
menu.BackgroundTransparency, menu.Visible = 0.2, false
local function opcion(n, texto)
	local col, fila = (n - 1) % 3, math.floor((n - 1) / 3)
	local b = redondo(nuevo("TextButton", menu, UDim2.fromOffset(8 + col * 154, 8 + fila * 45), UDim2.fromOffset(148, 39), texto))
	b.BackgroundColor3 = Color3.fromRGB(35, 35, 40)
	return b
end
local bActiva, bVista = opcion(1, "Cámara: OFF"), opcion(2, "Vista: 3ra")
local bFiltro, bSuave = opcion(3, "Filtro: ON"), opcion(4, "Suavizado: ON")
local bDist, bCentrar = opcion(5, "Distancia: 9"), opcion(6, "Centrar ángulo")
local bMarcar, bToma, bQuitar = opcion(7, "Marcar objetivo"), opcion(8, "Toma: Libre"), opcion(9, "QUITAR TODO")
bQuitar.BackgroundColor3 = Color3.fromRGB(150, 35, 35)
local bAim = opcion(10, "Aim: OFF")
bAim.Size = UDim2.fromOffset(456, 39)

local function barra(x, ancho, color, texto)
	local b = redondo(nuevo("Frame", menu, UDim2.fromOffset(x, 190), UDim2.fromOffset(224, 42)))
	b.BackgroundColor3, b.Active = Color3.fromRGB(35, 35, 40), true
	local r = redondo(nuevo("Frame", b, UDim2.new(), UDim2.fromScale(ancho, 1)))
	r.BackgroundColor3 = color
	local t = nuevo("TextLabel", b, UDim2.new(), UDim2.fromScale(1, 1), texto)
	t.BackgroundTransparency = 1
	return b, r, t
end
local barraVel, relleno, textoVel = barra(8, 0.13, Color3.fromRGB(190, 140, 40), "Velocidad: 30")
local barraSen, rellenoSen, textoSen = barra(238, 0.45, Color3.fromRGB(60, 120, 190), "Sensibilidad: 5")

local function boton(x, y, texto)
	local b = redondo(nuevo("TextButton", mandos, UDim2.new(1, x, 1, y), UDim2.fromOffset(55, 55), texto))
	b.BackgroundTransparency = 0.25
	return b
end
local bMas, bMenos = boton(-145, -170, "Zoom +"), boton(-145, -105, "Zoom −")
local bIzq, bDer = boton(-145, -235, "⟲"), boton(-80, -235, "⟳")
local bAim2 = boton(-210, -105, "AIM")
local bModo = redondo(nuevo("TextButton", mandos, UDim2.new(1, -145, 1, -285), UDim2.fromOffset(120, 40), "Dedo: LENTE"))
local datos = nuevo("TextLabel", marco, UDim2.new(0, 16, 0.11, 0), UDim2.fromOffset(230, 20), "")
datos.BackgroundTransparency, datos.Font = 1, Enum.Font.Code
for _, e in ipairs({ { 0.05, 0.14 }, { 0.95, 0.14 }, { 0.05, 0.86 }, { 0.95, 0.86 } }) do
	for _, t in ipairs({ UDim2.fromOffset(28, 2), UDim2.fromOffset(2, 28) }) do
		local l = nuevo("Frame", marco, UDim2.fromScale(e[1], e[2]), t)
		l.AnchorPoint, l.BackgroundColor3 = Vector2.new(e[1] > 0.5 and 1 or 0, e[2] > 0.5 and 1 or 0), Color3.new(1, 1, 1)
	end
end

local function esToque(i)
	return i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1
end
local function mismoDedo(a, i)
	return a and (i == a or (a.UserInputType == Enum.UserInputType.MouseButton1
		and i.UserInputType == Enum.UserInputType.MouseMovement))
end

-- botón movible: arrastrar lo mueve, toque corto abre el menú
local toqueBoton, origen, inicioBoton, movido
local menuMovido = false
abrir.InputBegan:Connect(function(i)
	if esToque(i) then toqueBoton, origen, inicioBoton, movido = i, i.Position, abrir.Position, false end
end)
UIS.InputChanged:Connect(function(i)
	if not mismoDedo(toqueBoton, i) then return end
	local d = i.Position - origen
	movido = movido or d.Magnitude > 8
	if movido then
		abrir.Position = UDim2.new(inicioBoton.X.Scale, inicioBoton.X.Offset + d.X,
			inicioBoton.Y.Scale, inicioBoton.Y.Offset + d.Y)
		menu.Visible = false
	end
end)
UIS.InputEnded:Connect(function(i)
	if not toqueBoton or i.UserInputType ~= toqueBoton.UserInputType then return end
	if i.UserInputType == Enum.UserInputType.Touch and i ~= toqueBoton then return end
	toqueBoton = nil
	if movido then return end
	menu.Visible = not menu.Visible
	if menu.Visible and not menuMovido then
		local v = obtenerCamara().ViewportSize
		local p = abrir.AbsolutePosition
		menu.Position = UDim2.fromOffset(math.clamp(p.X + 58, 4, math.max(4, v.X - 474)),
			math.clamp(p.Y + 58, 34, math.max(34, v.Y - 245)))
	end
end)

local asa = redondo(nuevo("TextButton", menu, UDim2.fromOffset(0, -30), UDim2.fromOffset(470, 26), "☰ arrastra para mover"))
local asaToque, asaOrigen, asaInicio
asa.InputBegan:Connect(function(i)
	if esToque(i) then asaToque, asaOrigen, asaInicio = i, i.Position, menu.Position end
end)
UIS.InputChanged:Connect(function(i)
	if not mismoDedo(asaToque, i) then return end
	local d = i.Position - asaOrigen
	menu.Position = UDim2.new(asaInicio.X.Scale, asaInicio.X.Offset + d.X,
		asaInicio.Y.Scale, asaInicio.Y.Offset + d.Y)
	menuMovido = true
end)
UIS.InputEnded:Connect(function(i)
	if asaToque and (i == asaToque or i.UserInputType == Enum.UserInputType.MouseButton1) then asaToque = nil end
end)

---------------- OBJETIVO ----------------
local ponerToma
local marca
local TOMAS = { "Órbita", "Seguimiento", "Frontal", "Travelling", "Heroico",
	"Cenital", "Grúa", "Primer plano", "Vértigo", "Holandés" }

-- solo partes del cuerpo: nunca se engancha a accesorios ni herramientas
local function raizDe(m)
	if not m or not m:IsDescendantOf(workspace) then return nil end
	for _, nombre in ipairs({ "UpperTorso", "Torso", "Head" }) do
		local p = m:FindFirstChild(nombre)
		if p and p:IsA("BasePart") and p.Transparency < 1 then return p end
	end
	local h = m:FindFirstChildOfClass("Humanoid")
	return (h and h.RootPart) or m:FindFirstChild("HumanoidRootPart") or m.PrimaryPart
		or m:FindFirstChildWhichIsA("BasePart", true)
end

UIS.TouchTapInWorld:Connect(function(punto, enInterfaz)
	if not marcando or enInterfaz then return end
	local camara, mejor, cerca = obtenerCamara(), nil, 150
	for _, h in ipairs(opt.humanos()) do
		local m = h.Parent
		local r = m and raizDe(m)
		if r and h.Health > 0 then
			for _, alto in ipairs({ -2, 0, 2 }) do
				local p, visible = camara:WorldToViewportPoint(r.Position + Vector3.new(0, alto, 0))
				local dist = (Vector2.new(p.X, p.Y) - punto).Magnitude
				if m == jugador.Character then dist += 60 end
				if visible and dist < cerca then mejor, cerca = m, dist end
			end
		end
	end
	-- lo que tocaste directamente, tenga o no Humanoid
	local rayo = camara:ViewportPointToRay(punto.X, punto.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { jugador.Character, modelo }
	local golpe = workspace:Raycast(rayo.Origin, rayo.Direction * 500, params)
	local m = golpe and golpe.Instance:FindFirstAncestorOfClass("Model")
	if m then
		if m:FindFirstChildOfClass("Humanoid") then
			mejor = m
		elseif cerca > 60 and m:GetExtentsSize().Magnitude < 25 then
			mejor = m
		end
	end
	if not mejor then
		bMarcar.Text = "Toca más cerca"
		return
	end
	objetivo, jugadorObjetivo, marcando = mejor, Players:GetPlayerFromCharacter(mejor), false
	centro, frente = nil, nil
	bMarcar.Text = "Objetivo: " .. mejor.Name
	if marca then marca:Destroy() end
	marca = Instance.new("BillboardGui")
	marca.Size, marca.AlwaysOnTop = UDim2.fromOffset(120, 22), true
	marca.StudsOffsetWorldSpace = Vector3.new(0, 4, 0)
	marca.Adornee = raizDe(mejor)
	local t = nuevo("TextLabel", marca, UDim2.new(), UDim2.fromScale(1, 1), mejor.Name)
	t.Visible = false -- la reemplaza la ficha antigua
	marca.ResetOnSpawn = false
	marca.Parent = jugador.PlayerGui
	tercera = false
	bVista.Text = "Vista: 1ra"
	ponerToma(1)
end)
---------------- 10 TOMAS CON MOVIMIENTO ----------------
local function calcularToma(n, c, f, t)
	local d = f:Cross(Vector3.yAxis)
	local arriba = Vector3.yAxis
	local function lado(a) return f * math.cos(a) + d * math.sin(a) end
	local pos, mira, fov, giro = nil, c, 70, 0
	if n == 1 then -- da vueltas subiendo y bajando
		pos = c + lado(t * 0.6) * 10 + arriba * (2 + math.sin(t * 0.5) * 2)
	elseif n == 2 then -- se acerca desde atrás
		pos = c - f * (9 + math.cos(t * 0.5) * 4) + d * (math.sin(t * 0.7) * 2) + arriba * (3 + math.sin(t))
	elseif n == 3 then -- de frente, va y viene
		pos = c + f * (9 + math.sin(t * 0.6) * 4) + d * (math.sin(t * 0.4) * 3) + arriba
	elseif n == 4 then -- pasa de un lado al otro
		pos = c + d * 9 + f * (math.sin(t * 0.6) * 10) + arriba
	elseif n == 5 then -- sube desde el suelo
		pos = c + f * 7 + d * (math.sin(t * 0.4) * 4) + arriba * (-2.5 + (1 - math.cos(t * 0.6)) * 2)
		mira, fov = c + arriba * 0.8, 80
	elseif n == 6 then -- baja girando desde arriba
		pos, fov = c + arriba * (12 + math.cos(t * 0.5) * 4) + lado(t * 0.4) * 3, 60
	elseif n == 7 then -- grúa
		pos = c + lado(math.pi + t * 0.3) * 11 + arriba * (1 + (1 - math.cos(t * 0.45)) * 5)
	elseif n == 8 then -- arco alrededor de la cara
		mira, fov = c + arriba * 0.8, 35
		pos = mira + lado(math.sin(t * 0.5) * 0.9) * (6 - math.sin(t * 0.3))
	elseif n == 9 then -- vértigo
		local lejos = 13 + math.sin(t * 0.6) * 7
		pos, fov = c + f * lejos, math.deg(2 * math.atan(6 / lejos))
	else -- holandés
		pos = c + lado(t * 0.35) * 8 - arriba * 0.5
		giro = math.sin(t * 0.8) * 0.35
	end
	pos = mira + CFrame.Angles(0, offA, 0):VectorToWorldSpace(pos - mira) * offD + arriba * offH
	return pos, mira, math.clamp(fov + offZ, 15, 100), giro + offR
end

-- que la cámara no atraviese paredes, techos ni suelo
local function sinParedes(mira, pos, personaje)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { personaje, jugador.Character, modelo }
	params.RespectCanCollide = true
	local v = pos - mira
	local golpe = workspace:Raycast(mira, v, params)
	if golpe then return mira + v.Unit * math.max(golpe.Distance - 0.5, 1.5) end
	return pos
end

---------------- LIMPIAR PANTALLA ----------------
local StarterGui = game:GetService("StarterGui")
local Prompts = game:GetService("ProximityPromptService")
local coreAntes, ocultos = {}, {}
local conexionNueva, promptsAntes = nil, true

-- esconde las interfaces del juego, menos la nuestra y el joystick
local function esconder(g)
	if g == gui or g.Name == "TouchGui" or ocultos[g] or not g:IsA("ScreenGui") then return end
	local info = { antes = g.Enabled }
	g.Enabled = false
	info.conexion = g:GetPropertyChangedSignal("Enabled"):Connect(function()
		if g.Enabled then info.antes = true g.Enabled = false end
	end)
	ocultos[g] = info
end

local function limpiarPantalla()
	for _, tipo in ipairs(Enum.CoreGuiType:GetEnumItems()) do
		if tipo ~= Enum.CoreGuiType.All then
			pcall(function()
				coreAntes[tipo] = StarterGui:GetCoreGuiEnabled(tipo)
				StarterGui:SetCoreGuiEnabled(tipo, false)
			end)
		end
	end
	pcall(function() StarterGui:SetCore("TopbarEnabled", false) end)
	promptsAntes = Prompts.Enabled
	Prompts.Enabled = false
	local pg = jugador.PlayerGui
	for _, g in ipairs(pg:GetChildren()) do esconder(g) end
	conexionNueva = pg.ChildAdded:Connect(function(g) task.defer(esconder, g) end)
end

local function devolverPantalla()
	if conexionNueva then conexionNueva:Disconnect() conexionNueva = nil end
	for g, info in pairs(ocultos) do
		info.conexion:Disconnect()
		if g.Parent then g.Enabled = info.antes end
	end
	ocultos = {}
	for tipo, estaba in pairs(coreAntes) do
		pcall(function() StarterGui:SetCoreGuiEnabled(tipo, estaba) end)
	end
	pcall(function() StarterGui:SetCore("TopbarEnabled", true) end)
	Prompts.Enabled = promptsAntes
end

---------------- JOYSTICK ----------------
-- usa el del juego; si no hay (o eliges PROPIO), muestra uno nuestro
local joy = {}
do
	local GuiService = game:GetService("GuiService")
	local forzar, dedo, tocado = false, nil, nil
	local vector = Vector3.zero

	local base = redondo(nuevo("Frame", mandos, UDim2.new(0, 45, 1, -175), UDim2.fromOffset(120, 120)), UDim.new(1, 0))
	base.BackgroundTransparency, base.Active, base.Visible = 0.55, true, false
	local bola = redondo(nuevo("Frame", base, UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(56, 56)), UDim.new(1, 0))
	bola.AnchorPoint = Vector2.new(0.5, 0.5)
	bola.BackgroundColor3, bola.BackgroundTransparency = Color3.new(1, 1, 1), 0.35

	local bJoy = redondo(nuevo("TextButton", mandos, UDim2.new(1, -145, 1, -330), UDim2.fromOffset(120, 40), "Joystick: AUTO"))
	bJoy.Visible = UIS.TouchEnabled
	bJoy.Activated:Connect(function()
		forzar = not forzar
		bJoy.Text = forzar and "Joystick: PROPIO" or "Joystick: AUTO"
	end)

	local function centrar()
		dedo, vector = nil, Vector3.zero
		bola.Position = UDim2.fromScale(0.5, 0.5)
	end
	local function mover(i)
		local centro = base.AbsolutePosition + base.AbsoluteSize / 2
		local d = Vector2.new(i.Position.X, i.Position.Y) - centro
		if d.Magnitude > 50 then d = d.Unit * 50 end
		bola.Position = UDim2.new(0.5, d.X, 0.5, d.Y)
		vector = Vector3.new(d.X / 50, 0, d.Y / 50)
	end
	base.InputBegan:Connect(function(i)
		if not dedo and esToque(i) then dedo = i mover(i) end
	end)
	UIS.InputChanged:Connect(function(i)
		if mismoDedo(dedo, i) then mover(i) end
	end)
	UIS.InputEnded:Connect(function(i)
		if dedo and (i == dedo or i.UserInputType == Enum.UserInputType.MouseButton1) then centrar() end
	end)

	local function devolverTactil()
		if tocado then tocado.Enabled = true tocado = nil end
	end

	local function hayDelJuego(tg)
		if not controles or not tg or not GuiService.TouchControlsEnabled then return false end
		if not tg.Enabled and tg ~= tocado then return false end
		local marcoTactil = tg:FindFirstChild("TouchControlFrame")
		local palanca = marcoTactil and (marcoTactil:FindFirstChild("DynamicThumbstickFrame")
			or marcoTactil:FindFirstChild("ThumbstickFrame"))
		return palanca ~= nil and palanca.Visible
	end

	function joy.leer()
		local tg = jugador.PlayerGui:FindFirstChild("TouchGui")
		local propio = UIS.TouchEnabled and (forzar or not hayDelJuego(tg))
		base.Visible = propio
		if propio then
			if tg and tg.Enabled then tg.Enabled, tocado = false, tg end
			return vector
		end
		devolverTactil()
		centrar()
		local v = Vector3.zero
		if controles then pcall(function() v = controles:GetMoveVector() end) end
		-- respaldo con teclado en PC
		if v.Magnitude == 0 and UIS.KeyboardEnabled and not UIS:GetFocusedTextBox() then
			local function t(k) return UIS:IsKeyDown(Enum.KeyCode[k]) and 1 or 0 end
			v = Vector3.new(t("D") - t("A"), 0, t("S") - t("W"))
		end
		return v
	end

	joy.base = base
	function joy.alternar()
		forzar = not forzar
		bJoy.Text = forzar and "Joystick: PROPIO" or "Joystick: AUTO"
		return forzar
	end

	function joy.soltar()
		centrar()
		devolverTactil()
	end
end

---------------- LÓGICA ----------------
local function verFiltro()
	marco.Visible, sepia.Enabled = activa and filtro, activa and filtro
end

local function apagar()
	if not activa then return end
	activa = false
	devolverPantalla()
	RunService:UnbindFromRenderStep("CineCam")
	if modelo then modelo:Destroy() end
	if raiz and raiz.Parent then raiz.Anchored = false end
	if candado then candado:Disconnect() candado = nil end
	if humano and humano.Parent then
		humano.WalkSpeed, humano.AutoRotate = velocidadAntes, giroAntes
	end
	obtenerCamara().CameraType = Enum.CameraType.Custom
	obtenerCamara().FieldOfView = fovAntes
	zoomDir, rollDir = 0, 0
	subir, bajar, miradas = 0, 0, {}
	mandos.Visible = false
	joy.soltar()
	bActiva.Text = "Cámara: OFF"
	verFiltro()
end

local function encender()
	local char = jugador.Character
	raiz = char and char:FindFirstChild("HumanoidRootPart")
	if not raiz then return end
	activa = true
	limpiarPantalla()
	humano = char:FindFirstChildOfClass("Humanoid")
	if humano then
		velocidadAntes, giroAntes = humano.WalkSpeed, humano.AutoRotate
		humano.WalkSpeed, humano.AutoRotate = 0, false
	end
	raiz.Anchored = true
	sitio = raiz.CFrame
	candado = RunService.Heartbeat:Connect(function()
		if not raiz.Parent then return end
		raiz.Anchored = true
		raiz.CFrame = sitio
		raiz.AssemblyLinearVelocity = Vector3.zero
	end)
	local camara = obtenerCamara()
	pitch, yaw = camara.CFrame:ToEulerAnglesYXZ()
	posicion = (raiz.CFrame * CFrame.new(3, 2, -5)).Position
	crearModelo()
	fovAntes = camara.FieldOfView
	zoom = fovAntes
	centro, frente = nil, nil
	local actualPos, actualRot, tiempo = posicion, CFrame.fromEulerAnglesYXZ(pitch, yaw, 0), 0
	mandos.Visible, menu.Visible = true, false
	bActiva.Text = "Cámara: ON"
	verFiltro()
	local giro = 0
	RunService:BindToRenderStep("CineCam", Enum.RenderPriority.Camera.Value + 1, function(dt)
		if not activa or not raiz or not raiz.Parent then
			apagar()
			return
		end
		camara = obtenerCamara()
		if humano and humano.Parent then pcall(function() humano:Move(Vector3.zero) end) end
		camara.CameraType = Enum.CameraType.Scriptable
		local palanca = joy.leer()
		if jugadorObjetivo and jugadorObjetivo.Character and not (objetivo and objetivo:IsDescendantOf(workspace)) then
			objetivo = jugadorObjetivo.Character
		end
		local blanco = raizDe(objetivo)
		local enToma = toma > 0 and blanco ~= nil

		-- centro y dirección suavizados: sin temblores ni saltos
		local antes = centro
		if blanco then
			local meta = blanco.Position + Vector3.new(0, 1, 0)
			local cuerpo = objetivo:FindFirstChild("HumanoidRootPart") or blanco
			local f = cuerpo.CFrame.LookVector * Vector3.new(1, 0, 1)
			f = f.Magnitude > 0.1 and f.Unit or frente or Vector3.zAxis
			if not centro or (meta - centro).Magnitude > 40 then
				centro, antes = meta, nil
			else
				centro = centro:Lerp(meta, 1 - math.exp(-10 * dt))
			end
			local nf = (frente or f):Lerp(f, 1 - math.exp(-2 * dt))
			frente = nf.Magnitude > 0.1 and nf.Unit or f
		end

		if enToma then
			offA += palanca.X * 1.5 * dt
			offD = math.clamp(offD + palanca.Z * dt, 0.5, 2)
			offH = math.clamp(offH + (subir - bajar) * 6 * dt, -3, 8)
			offZ = math.clamp(offZ - zoomDir * 35 * dt, -55, 60)
			offR = math.clamp(offR + rollDir * 0.8 * dt, -1.2, 1.2)
			tToma += dt * math.clamp(velocidad / 30, 0.3, 4)
			local pos, mira, fov, giroToma = calcularToma(toma, centro, frente, tToma)
			posicion, zoom, inclinar = sinParedes(mira, pos, objetivo), fov, giroToma
			pitch, yaw = CFrame.lookAt(posicion, mira):ToEulerAnglesYXZ()
		else
			local rot = CFrame.fromEulerAnglesYXZ(pitch, yaw, 0)
			posicion += (rot:VectorToWorldSpace(palanca)
				+ Vector3.yAxis * (subir - bajar)) * velocidad * dt
			zoom = math.clamp(zoom - zoomDir * 35 * dt, 15, 100)
			inclinar = math.clamp(inclinar + rollDir * 0.8 * dt, -1.2, 1.2)
			-- AIM: la cámara se queda mirando al objetivo
			if aim and blanco and (centro - posicion).Magnitude > 0.5 then
				pitch, yaw = CFrame.lookAt(posicion, centro):ToEulerAnglesYXZ()
			end
		end
		if marca then marca.Adornee, marca.Enabled = blanco, not (enToma or aim) end

		local t = suave and 1 - math.exp(-6 * dt) or 1
		local meta = CFrame.fromEulerAnglesYXZ(pitch, yaw, inclinar)
		if enToma and antes then
			-- se suaviza respecto al objetivo, así no se queda atrás
			actualPos = centro + (actualPos - antes):Lerp(posicion - centro, t)
		else
			actualPos = actualPos:Lerp(posicion, t)
		end
		actualRot = actualRot:Lerp(meta, t)
		-- AIM: apunta desde donde la cámara está de verdad, también con suavizado
		if aim and blanco and not enToma and (centro - actualPos).Magnitude > 0.5 then
			actualRot = CFrame.lookAt(actualPos, centro).Rotation * CFrame.Angles(0, 0, inclinar)
		end
		local cine = CFrame.new(actualPos) * actualRot
		giro += dt * 4
		for _, d in ipairs(piezas) do
			if d.carrete then
				d.p.CFrame = cine * d.carrete[1] * CFrame.Angles(giro, 0, 0)
			else
				d.p.CFrame = cine * d.offset
			end
			d.p.LocalTransparencyModifier = tercera and 0 or 1
		end
		if tercera then
			camara.CFrame = cine * CFrame.fromEulerAnglesYXZ(verPitch, verYaw, 0) * CFrame.new(0, 0, distancia)
		else
			camara.CFrame = cine * CFrame.new(0, 0, -2)
		end
		camara.FieldOfView = zoom
		tiempo += dt
		local info = ""
		if enToma then
			info = TOMAS[toma] .. "  a " .. math.floor((blanco.Position - raiz.Position).Magnitude) .. " studs  "
		elseif aim and blanco then
			info = "AIM  "
		end
		if os.clock() - (opt.texto or 0) > 0.2 then
			opt.texto = os.clock()
			datos.Text = info .. string.format("%02d:%02d  ZOOM %.1fx  VEL %d", math.floor(tiempo / 60), math.floor(tiempo % 60), 70 / zoom, velocidad)
		end
		rec.Visible = os.clock() % 1 < 0.6
	end)
end
bActiva.Activated:Connect(function() if activa then apagar() else encender() end end)
bVista.Activated:Connect(function()
	tercera = not tercera
	bVista.Text = tercera and "Vista: 3ra" or "Vista: 1ra"
end)
bFiltro.Activated:Connect(function()
	filtro = not filtro
	bFiltro.Text = filtro and "Filtro: ON" or "Filtro: OFF"
	verFiltro()
end)
bSuave.Activated:Connect(function()
	suave = not suave
	bSuave.Text = suave and "Suavizado: ON" or "Suavizado: OFF"
end)
bDist.Activated:Connect(function()
	distancia = distancia >= 25 and 5 or distancia + 4
	bDist.Text = "Distancia: " .. distancia
end)
bCentrar.Activated:Connect(function()
	verYaw, verPitch, inclinar = 0, 0, 0
	offA, offH, offD, offZ, offR = 0, 0, 1, 0, 0
end)
bModo.Activated:Connect(function()
	modoAngulo = not modoAngulo
	bModo.Text = modoAngulo and "Dedo: ÁNGULO" or "Dedo: LENTE"
end)

function ponerToma(n)
	toma, tToma = n, 0
	offA, offH, offD, offZ, offR = 0, 0, 1, 0, 0
	bToma.Text = "Toma: " .. (n == 0 and "Libre" or n .. " " .. TOMAS[n])
	if n == 0 then zoom, inclinar = 70, 0 end
end

local function ponerAim(v)
	aim = v
	bAim.Text = v and "Aim: ON" or "Aim: OFF"
	bAim2.Text = v and "AIM ✔" or "AIM"
end
local function cambiarAim()
	if aim then ponerAim(false) return end
	if not raizDe(objetivo) then bAim.Text = "Marca primero" return end
	if not activa then encender() end
	ponerToma(0) -- el aim funciona en modo libre
	ponerAim(true)
end
bAim.Activated:Connect(cambiarAim)
bAim2.Activated:Connect(cambiarAim)

bMarcar.Activated:Connect(function()
	if objetivo or marcando then
		objetivo, jugadorObjetivo, marcando = nil, nil, false
		centro, frente = nil, nil
		if marca then marca:Destroy() marca = nil end
		ponerToma(0)
		ponerAim(false)
		bMarcar.Text = "Marcar objetivo"
		return
	end
	if not activa then encender() end
	marcando = true
	menu.Visible = false
	bMarcar.Text = "Toca al objetivo..."
end)
bToma.Activated:Connect(function()
	if not raizDe(objetivo) then bToma.Text = "Marca primero" return end
	if not activa then encender() menu.Visible = true end
	ponerToma((toma + 1) % 11)
	if toma > 0 then
		ponerAim(false)
		tercera = false
		bVista.Text = "Vista: 1ra"
	end
end)

local function deslizar(barraUI, poner)
	local dedo
	local function mover(i)
		poner(math.clamp((i.Position.X - barraUI.AbsolutePosition.X) / barraUI.AbsoluteSize.X, 0, 1))
	end
	barraUI.InputBegan:Connect(function(i)
		if esToque(i) then dedo = i mover(i) end
	end)
	UIS.InputChanged:Connect(function(i)
		if mismoDedo(dedo, i) then mover(i) end
	end)
	UIS.InputEnded:Connect(function(i)
		if dedo and (i == dedo or i.UserInputType == Enum.UserInputType.MouseButton1) then dedo = nil end
	end)
end
deslizar(barraVel, function(t)
	velocidad = math.floor(5 + t * 195 + 0.5)
	relleno.Size = UDim2.fromScale(t, 1)
	textoVel.Text = "Velocidad: " .. velocidad
end)
deslizar(barraSen, function(t)
	local nivel = math.floor(1 + t * 9 + 0.5)
	GIRO = 0.0012 * nivel
	rellenoSen.Size = UDim2.fromScale(t, 1)
	textoSen.Text = "Sensibilidad: " .. nivel
end)

bQuitar.Activated:Connect(function()
	apagar()
	gui:Destroy()
	if marca then marca:Destroy() end
	sepia:Destroy()
	script:Destroy()
end)

local function mantener(b, poner)
	local toque
	b.InputBegan:Connect(function(i)
		if esToque(i) then toque = i poner(1) end
	end)
	-- se escucha en UIS: así también suelta si el dedo se sale del botón
	UIS.InputEnded:Connect(function(i)
		if toque and (i == toque or (toque.UserInputType == Enum.UserInputType.MouseButton1
			and i.UserInputType == Enum.UserInputType.MouseButton1)) then
			toque = nil
			poner(0)
		end
	end)
end
mantener(bSubir, function(v) subir = v end)
mantener(bBajar, function(v) bajar = v end)
mantener(bMas, function(v) zoomDir = v end)
mantener(bMenos, function(v) zoomDir = -v end)
mantener(bIzq, function(v) rollDir = v end)
mantener(bDer, function(v) rollDir = -v end)

UIS.InputBegan:Connect(function(i, enInterfaz)
	if activa and not enInterfaz
		and (i.UserInputType ~= Enum.UserInputType.Touch or i.Position.X > obtenerCamara().ViewportSize.X * 0.4)
		and (i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton2) then
		miradas[i.UserInputType == Enum.UserInputType.Touch and i or "raton"] = true
	end
end)
UIS.InputChanged:Connect(function(i)
	if not activa then return end
	if miradas[i] or (miradas.raton and i.UserInputType == Enum.UserInputType.MouseMovement) then
		if modoAngulo and tercera then
			verYaw -= i.Delta.X * GIRO
			verPitch = math.clamp(verPitch - i.Delta.Y * GIRO, -1.4, 1.4)
		elseif toma > 0 then
			offA -= i.Delta.X * GIRO
			offH = math.clamp(offH + i.Delta.Y * GIRO * 5, -3, 8)
		else
			yaw -= i.Delta.X * GIRO
			pitch = math.clamp(pitch - i.Delta.Y * GIRO, -1.4, 1.4)
		end
	end
end)
UIS.InputEnded:Connect(function(i)
	miradas[i] = nil
	if i.UserInputType == Enum.UserInputType.MouseButton2 then miradas.raton = nil end
end)
jugador.CharacterAdded:Connect(apagar)
---------------- PARTE 3 de 4: MENÚ EN PANTALLA COMPLETA (pegar debajo de la PARTE 2) ----------------
do
local GuiService = game:GetService("GuiService")
local FIJAS, TOTAL = 9, 10
local camaras, pantallas, personajes = {}, {}, {}
local enVivo, saliendo, guardado = nil, false, nil

gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.DisplayOrder = 1000

local fondo = nuevo("Frame", gui, UDim2.new(), UDim2.fromScale(1, 1))
fondo.BackgroundColor3, fondo.Active, fondo.Visible, fondo.ZIndex = Color3.fromRGB(15, 15, 18), true, false, 20
local scroll = nuevo("ScrollingFrame", fondo, UDim2.fromOffset(0, 100), UDim2.new(1, 0, 1, -100))
scroll.BackgroundTransparency, scroll.ScrollBarThickness = 1, 10
scroll.ScrollingDirection = Enum.ScrollingDirection.Y
local bX = redondo(nuevo("TextButton", fondo, UDim2.new(1, -64, 0, 52), UDim2.fromOffset(52, 42), "✕"))
bX.BackgroundColor3, bX.TextSize = Color3.fromRGB(180, 35, 35), 24
asa.Visible = false
menu.Parent, menu.BackgroundTransparency = scroll, 1

local function nuevoBoton(texto, color)
	local b = redondo(nuevo("TextButton", menu, UDim2.new(), UDim2.new(), texto))
	b.BackgroundColor3 = color
	return b
end
local VERDE, AZUL = Color3.fromRGB(35, 90, 70), Color3.fromRGB(40, 60, 110)
local bDejar, bRecoger = nuevoBoton("Dejar cámara 0/9", VERDE), nuevoBoton("Recoger todas", VERDE)
local bMonitor = nuevoBoton("📺 Ver cámaras ▼", VERDE)
local MODOS = { "Arriba", "Atrás", "Al frente", "Al lado" }
local bModos = {}
for i, nombre in ipairs(MODOS) do bModos[i] = nuevoBoton("Cam 10: " .. nombre, AZUL) end

local normales = { bActiva, bVista, bFiltro, bSuave, bDist, bCentrar, bMarcar, bToma, bAim, bDejar, bRecoger, bMonitor }
local inicioPantallas = 500

local function acomodar()
	local ancho = math.max(scroll.AbsoluteSize.X, 300)
	local cols = ancho >= 700 and 4 or 3
	local w = (ancho - 24) / cols
	local function poner(b, n, y, porFila, anchoCelda)
		b.Position = UDim2.fromOffset(12 + ((n - 1) % porFila) * anchoCelda, y + math.floor((n - 1) / porFila) * 62)
		b.Size = UDim2.fromOffset(anchoCelda - 8, 54)
		b.TextSize = 16
		b.TextWrapped = true
	end
	for n, b in ipairs(normales) do poner(b, n, 4, cols, w) end
	local y = 4 + math.ceil(#normales / cols) * 62
	for n, b in ipairs(bModos) do poner(b, n, y, 4, (ancho - 24) / 4) end
	y += 62
	local mitad = (ancho - 24) / 2
	barraVel.Position, barraVel.Size = UDim2.fromOffset(12, y), UDim2.fromOffset(mitad - 8, 48)
	barraSen.Position, barraSen.Size = UDim2.fromOffset(12 + mitad, y), UDim2.fromOffset(mitad - 8, 48)
	y += 62
	poner(bQuitar, 1, y, 1, ancho - 24)
	y += 70
	menu.Position, menu.Size = UDim2.new(), UDim2.fromOffset(ancho, y)
	inicioPantallas = y
	local h = math.floor((mitad - 8) * 9 / 16)
	for n, p in ipairs(pantallas) do
		p.marco.Position = UDim2.fromOffset(12 + ((n - 1) % 2) * mitad, y + math.floor((n - 1) / 2) * (h + 10))
		p.marco.Size = UDim2.fromOffset(mitad - 8, h)
	end
	scroll.CanvasSize = UDim2.fromOffset(0, y + math.ceil(TOTAL / 2) * (h + 10) + 20)
end

for _, b in ipairs({ barraVel, barraSen }) do
	b.InputBegan:Connect(function(i) if esToque(i) then scroll.ScrollingEnabled = false end end)
end
UIS.InputEnded:Connect(function(i) if esToque(i) then scroll.ScrollingEnabled = true end end)

local function ocultarRoblox()
	if guardado or saliendo then return end
	guardado = { tactil = GuiService.TouchControlsEnabled, core = {} }
	for _, tipo in ipairs(Enum.CoreGuiType:GetEnumItems()) do
		if tipo ~= Enum.CoreGuiType.All then
			pcall(function()
				guardado.core[tipo] = StarterGui:GetCoreGuiEnabled(tipo)
				StarterGui:SetCoreGuiEnabled(tipo, false)
			end)
		end
	end
	GuiService.TouchControlsEnabled = false
	pcall(function() StarterGui:SetCore("TopbarEnabled", false) end)
end
local function mostrarRoblox()
	if not guardado then return end
	for tipo, estaba in pairs(guardado.core) do
		pcall(function() StarterGui:SetCoreGuiEnabled(tipo, estaba) end)
	end
	GuiService.TouchControlsEnabled = guardado.tactil
	if not activa then pcall(function() StarterGui:SetCore("TopbarEnabled", true) end) end
	guardado = nil
end
bQuitar.MouseButton1Down:Connect(function()
	saliendo = true
	mostrarRoblox()
end)
local limpiarAntes, devolverAntes = limpiarPantalla, devolverPantalla
limpiarPantalla = function()
	mostrarRoblox()
	limpiarAntes()
end
devolverPantalla = function()
	devolverAntes()
	if menu.Visible or enVivo then ocultarRoblox() end
end

for n = 1, TOTAL do
	local m = redondo(nuevo("TextButton", scroll, UDim2.new(), UDim2.new(), ""))
	m.BackgroundColor3, m.AutoButtonColor = Color3.fromRGB(30, 30, 36), false
	local vista = nuevo("ViewportFrame", m, UDim2.new(), UDim2.fromScale(1, 1))
	vista.BackgroundColor3 = Color3.fromRGB(135, 190, 240)
	vista.Ambient, vista.LightColor = Color3.fromRGB(140, 140, 150), Color3.fromRGB(255, 245, 230)
	vista.LightDirection = Vector3.new(-0.5, -1, -0.3)
	vista.Visible = false
	local lente = Instance.new("Camera")
	lente.Parent, vista.CurrentCamera = vista, lente
	local nombre = nuevo("TextLabel", m, UDim2.new(), UDim2.fromOffset(150, 20), "CAM " .. n .. " vacía")
	nombre.BackgroundTransparency = 0.4
	pantallas[n] = { marco = m, vista = vista, lente = lente, nombre = nombre }
end

menu:GetPropertyChangedSignal("Visible"):Connect(function()
	task.defer(function()
		fondo.Visible = menu.Visible
		if menu.Visible then
			saliendo = false
			ocultarRoblox()
			acomodar()
		elseif not enVivo then
			mostrarRoblox()
		end
	end)
end)
bX.Activated:Connect(function() menu.Visible = false end)
bMonitor.Activated:Connect(function()
	scroll.CanvasPosition = Vector2.new(0, inicioPantallas - 6)
end)
---------------- PARTE 4 de 4: LAS 10 CÁMARAS (pegar debajo de la PARTE 3) ----------------
local RADIO, MAX_PIEZAS = 220, 350 -- más piezas = más detalle, pero más lag
local gente, actualizarBucle = {}, nil

local function contar()
	local c = 0
	for n = 1, FIJAS do if camaras[n] then c += 1 end end
	bDejar.Text = "Dejar cámara " .. c .. "/9"
end

local function colocar(lista, cf)
	for _, d in ipairs(lista) do
		d.p.CFrame = cf * (d.carrete and d.carrete[1] or d.offset)
	end
end

local function limpiar(copia)
	for _, x in ipairs(copia:GetDescendants()) do
		if x:IsA("LuaSourceContainer") or x:IsA("JointInstance") or x:IsA("WeldConstraint") or x:IsA("Sound") then
			x:Destroy()
		elseif x:IsA("BasePart") then
			x.Anchored = true
		elseif x:IsA("Humanoid") then
			x.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		end
	end
end

-- solo copia lo que la cámara ve, primero lo que más se nota
local function prepararMapa(c)
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = gente
	local pos, mira = c.cf.Position, c.cf.LookVector
	local lista = {}
	for _, p in ipairs(workspace:GetPartBoundsInRadius(pos, RADIO, params)) do
		if p.Transparency < 1 and not p:IsA("Terrain") then
			local d = p.Position - pos
			local dist, r = d.Magnitude, p.Size.Magnitude / 2
			if dist < r + 12 or d.Unit:Dot(mira) > 0.45 - r / dist then
				table.insert(lista, { p = p, peso = r / math.max(dist - r * 0.5, 1) })
			end
		end
	end
	table.sort(lista, function(a, b) return a.peso > b.peso end)
	if c.nuevo then c.nuevo:Destroy() end
	c.nuevo = Instance.new("Model")
	c.nuevo.Parent = c.mundo
	c.cola, c.i, c.total = lista, 1, 0
	c.copiado, c.copiadoEn, c.miraCopia = true, pos, mira
end
-- copia poco a poco para que no se trabe
local function avanzarMapa(c, cuantas)
	while cuantas > 0 and c.i <= #c.cola and c.total < MAX_PIEZAS do
		local p = c.cola[c.i].p
		c.i += 1
		cuantas -= 1
		if p.Parent then
			local antes = p.Archivable
			p.Archivable = true
			local copia = p:Clone()
			p.Archivable = antes
			if copia then
				for _, hijo in ipairs(copia:GetChildren()) do
					if not (hijo:IsA("DataModelMesh") or hijo:IsA("Decal") or hijo:IsA("SurfaceAppearance")) then hijo:Destroy() end
				end
				copia.Anchored = true
				copia.Parent = c.nuevo
				c.total += 1
			end
		end
	end
	if c.i > #c.cola or c.total >= MAX_PIEZAS then
		if c.mapa then c.mapa:Destroy() end
		c.mapa, c.nuevo, c.cola = c.nuevo, nil, nil
	end
end

local function borrarMapa(c)
	if c.mapa then c.mapa:Destroy() end
	if c.nuevo then c.nuevo:Destroy() end
	c.mapa, c.nuevo, c.cola, c.copiado = nil, nil, nil, false
end

---------------- VER EN VIVO (cámaras 1-9 se pueden mover) ----------------
local vivo = nuevo("Frame", gui, UDim2.new(), UDim2.fromScale(1, 1))
vivo.BackgroundTransparency, vivo.Visible, vivo.ZIndex = 1, false, 30
local bVolver = redondo(nuevo("TextButton", vivo, UDim2.new(1, -112, 0, 56), UDim2.fromOffset(100, 40), "✕ Volver"))
local bSacar = redondo(nuevo("TextButton", vivo, UDim2.fromOffset(12, 56), UDim2.fromOffset(130, 40), "Quitar esta"))
bVolver.BackgroundColor3, bSacar.BackgroundColor3 = Color3.fromRGB(180, 35, 35), Color3.fromRGB(90, 35, 35)
local titulo = nuevo("TextLabel", vivo, UDim2.new(0.5, -60, 0, 62), UDim2.fromOffset(120, 28), "")
titulo.BackgroundTransparency = 0.4
local fovGuardado = 70

-- mandos para mover la cámara mientras la ves (al salir vuelve como estaba)
local mover = nuevo("Frame", vivo, UDim2.new(), UDim2.fromScale(1, 1))
mover.BackgroundTransparency = 1
local pulsados, dedoMirar = {}, nil
local librePos, libreYaw, librePitch = Vector3.zero, 0, 0
local function flecha(x, y, escalaX, texto, dir)
	local b = redondo(nuevo("TextButton", mover, UDim2.new(escalaX, x, 1, y), UDim2.fromOffset(58, 58), texto))
	b.BackgroundTransparency = 0.3
	b.InputBegan:Connect(function(i) if esToque(i) then pulsados[i] = dir end end)
end
flecha(84, -190, 0, "▲", Vector3.new(0, 0, -1))
flecha(84, -64 - 62, 0, "▼", Vector3.new(0, 0, 1))
flecha(20, -126, 0, "◀", Vector3.new(-1, 0, 0))
flecha(148, -126, 0, "▶", Vector3.new(1, 0, 0))
flecha(-78, -190, 1, "Subir", Vector3.new(0, 1, 0))
flecha(-78, -126, 1, "Bajar", Vector3.new(0, -1, 0))

UIS.InputBegan:Connect(function(i, enInterfaz)
	if enVivo and enVivo <= FIJAS and not enInterfaz and esToque(i) then dedoMirar = i end
end)
UIS.InputChanged:Connect(function(i)
	if mismoDedo(dedoMirar, i) then
		libreYaw -= i.Delta.X * GIRO
		librePitch = math.clamp(librePitch - i.Delta.Y * GIRO, -1.4, 1.4)
	end
end)
UIS.InputEnded:Connect(function(i)
	pulsados[i] = nil
	if i == dedoMirar or i.UserInputType == Enum.UserInputType.MouseButton1 then
		dedoMirar = nil
		for k in pairs(pulsados) do
			if k.UserInputType == Enum.UserInputType.MouseButton1 then pulsados[k] = nil end
		end
	end
end)

local function cerrarVivo(alMenu)
	if not enVivo then return end
	enVivo, vivo.Visible, abrir.Visible = nil, false, true
	pulsados, dedoMirar = {}, nil
	RunService:UnbindFromRenderStep("CineVivo")
	local cam = obtenerCamara()
	cam.FieldOfView = fovGuardado
	cam.CameraType = Enum.CameraType.Custom
	if alMenu then menu.Visible = true else mostrarRoblox() end
	actualizarBucle()
end

local function verVivo(n)
	if not camaras[n] then return end
	apagar() -- la cámara de cine se apaga: menos procesos
	enVivo = n
	fovGuardado = obtenerCamara().FieldOfView
	menu.Visible, abrir.Visible, vivo.Visible = false, false, true
	bSacar.Visible, mover.Visible = n <= FIJAS, n <= FIJAS
	titulo.Text = "● CAM " .. n
	local inicio = camaras[n].cf
	librePos = inicio.Position
	librePitch, libreYaw = inicio:ToEulerAnglesYXZ()
	RunService:BindToRenderStep("CineVivo", Enum.RenderPriority.Camera.Value + 2, function(dt)
		local cam = obtenerCamara()
		local c = camaras[enVivo]
		if not c then cerrarVivo(true) return end
		local cf = c.cf
		mover.Visible = enVivo <= FIJAS and not c.persigue
		if enVivo <= FIJAS and not c.persigue then
			local rot = CFrame.fromEulerAnglesYXZ(librePitch, libreYaw, 0)
			for _, dir in pairs(pulsados) do librePos += rot:VectorToWorldSpace(dir) * 20 * dt end
			cf = CFrame.new(librePos) * rot
		end
		cam.CameraType = Enum.CameraType.Scriptable
		cam.CFrame = cf * CFrame.new(0, 0, -2.3)
		cam.FieldOfView = 70
	end)
	actualizarBucle()
end

---------------- CREAR Y QUITAR ----------------
local function quitar(n)
	local c = camaras[n]
	if not c then return end
	c.modelo:Destroy()
	c.mundo:Destroy()
	camaras[n], personajes[n] = nil, nil
	local p = pantallas[n]
	p.vista.Visible, p.nombre.Text = false, "CAM " .. n .. " vacía"
	contar()
end

local function crear(n, cf)
	local modeloAntes, piezasAntes = modelo, piezas
	crearModelo()
	local c = { modelo = modelo, piezas = piezas, cf = cf, copiadoEn = cf.Position }
	modelo, piezas = modeloAntes, piezasAntes
	colocar(c.piezas, cf)
	c.mundo = Instance.new("WorldModel")
	c.mundo.Parent = pantallas[n].vista
	camaras[n], personajes[n] = c, {}
	pantallas[n].lente.CFrame = cf * CFrame.new(0, 0, -2.3)
	pantallas[n].vista.Visible, pantallas[n].nombre.Text = true, "● CAM " .. n
	return c
end

bDejar.Activated:Connect(function()
	local libre
	for n = 1, FIJAS do
		if not camaras[n] then libre = n break end
	end
	local char = jugador.Character
	local cabeza = char and char:FindFirstChild("Head")
	if not libre or not cabeza then return end
	local cf = (activa and piezas[1]) and piezas[1].p.CFrame or cabeza.CFrame * CFrame.new(0, 0.5, -3)
	if activa then menu.Visible = false end -- sigues en la cámara
	crear(libre, cf)
	contar()
end)
bRecoger.Activated:Connect(function()
	for n = 1, FIJAS do quitar(n) end
end)
bVolver.Activated:Connect(function() cerrarVivo(true) end)
bSacar.Activated:Connect(function()
	local n = enVivo
	cerrarVivo(true)
	if n then quitar(n) end
end)
abrir.Activated:Connect(function() cerrarVivo(false) end)
for n, p in ipairs(pantallas) do
	p.marco.Activated:Connect(function() verVivo(n) end)
end

---------------- CÁMARA 10: PERSIGUE AL SELECCIONADO ----------------
local modo = 2
local function marcarModo(i)
	modo = i
	for n, b in ipairs(bModos) do
		b.BackgroundColor3 = n == i and Color3.fromRGB(60, 140, 230) or AZUL
	end
end
marcarModo(2)
for i, b in ipairs(bModos) do
	b.Activated:Connect(function()
		marcarModo(i)
		if not raizDe(objetivo) then b.Text = "Marca primero" return end
		b.Text = "Cam 10: " .. MODOS[i]
	end)
end

local centro10
local function perseguir(dt)
	if jugadorObjetivo and jugadorObjetivo.Character and not (objetivo and objetivo:IsDescendantOf(workspace)) then
		objetivo = jugadorObjetivo.Character
	end
	local blanco = raizDe(objetivo)
	if not blanco then
		if not objetivo and camaras[TOTAL] then quitar(TOTAL) centro10 = nil end
		return
	end
	local meta = blanco.Position + Vector3.new(0, 1, 0)
	local cuerpo = objetivo:FindFirstChild("HumanoidRootPart") or blanco
	local f = cuerpo.CFrame.LookVector * Vector3.new(1, 0, 1)
	f = f.Magnitude > 0.1 and f.Unit or Vector3.zAxis
	local arriba = Vector3.yAxis
	local desde = {
		arriba * 14 - f * 2,
		-f * 10 + arriba * 3,
		f * 10 + arriba * 1.5,
		f:Cross(arriba) * 10 + arriba * 1.5,
	}
	local salto = not centro10 or (meta - centro10).Magnitude > 40
	centro10 = salto and meta or centro10:Lerp(meta, 1 - math.exp(-10 * dt))
	local pos = sinParedes(centro10, centro10 + desde[modo], objetivo)
	local c = camaras[TOTAL]
	if not c then
		c = crear(TOTAL, CFrame.lookAt(pos, centro10))
	end
	local rel = c.cf.Position - (c.centro or centro10)
	local suavePos = salto and pos or centro10 + rel:Lerp(pos - centro10, 1 - math.exp(-5 * dt))
	c.cf, c.centro = CFrame.lookAt(suavePos, centro10), centro10
	colocar(c.piezas, c.cf)
	pantallas[TOTAL].lente.CFrame = c.cf * CFrame.new(0, 0, -2.3)
	pantallas[TOTAL].nombre.Text = "● CAM 10 → " .. objetivo.Name
end

---------------- JUGADORES EN LAS PANTALLAS ----------------
local function actualizarGente(n, c, lista)
	local vistos = {}
	for _, m in ipairs(lista) do
		local r = raizDe(m)
		if r and (r.Position - c.cf.Position).Magnitude < RADIO then
			local d = personajes[n][m]
			local originales = {}
			for _, x in ipairs(m:GetDescendants()) do
				if x:IsA("BasePart") then table.insert(originales, x) end
			end
			if not d or d.cuantas ~= #originales then
				if d then d.copia:Destroy() end
				d = nil
				local antes = m.Archivable
				m.Archivable = true
				local copia = m:Clone()
				m.Archivable = antes
				if copia then
					local pares, clonadas = {}, {}
					for _, x in ipairs(copia:GetDescendants()) do
						if x:IsA("BasePart") then table.insert(clonadas, x) end
					end
					if #clonadas == #originales then
						for i, x in ipairs(originales) do pares[x] = clonadas[i] end
					end
					limpiar(copia)
					copia.Parent = c.mundo
					d = { copia = copia, pares = pares, cuantas = #originales }
				end
				personajes[n][m] = d
			end
			if d then
				for original, clon in pairs(d.pares) do clon.CFrame = original.CFrame end
				vistos[m] = true
			end
		end
	end
	for m, d in pairs(personajes[n]) do
		if not vistos[m] then
			d.copia:Destroy()
			personajes[n][m] = nil
		end
	end
end

local bucle
local reloj, relojLista = 0, 3
local function paso(dt)
	perseguir(dt)
	if not menu.Visible then return end
	local ocupado = false
	for _, c in pairs(camaras) do
		if c.cola then
			avanzarMapa(c, 15)
			ocupado = true
			break
		end
	end
	reloj += dt
	relojLista += dt
	if relojLista >= 3 then
		relojLista = 0
		table.clear(gente)
		for _, h in ipairs(opt.humanos()) do
			if h.Parent then table.insert(gente, h.Parent) end
		end
	end
	if reloj < 0.2 then return end
	reloj = 0
	local arriba = scroll.AbsolutePosition.Y
	local abajo = arriba + scroll.AbsoluteSize.Y
	for n, c in pairs(camaras) do -- solo trabajan las que se ven
		local m = pantallas[n].marco
		local seVe = m.Visible and m.AbsolutePosition.Y < abajo and m.AbsolutePosition.Y + m.AbsoluteSize.Y > arriba
		local vista = pantallas[n].vista
		vista.Visible = seVe
		if seVe then
			local cambio = c.copiado and ((c.cf.Position - c.copiadoEn).Magnitude > 50 or c.cf.LookVector:Dot(c.miraCopia) < 0.7)
			if not ocupado and (not c.copiado or cambio) then
				ocupado = true
				vista.Ambient = Lighting.OutdoorAmbient:Lerp(Color3.new(1, 1, 1), 0.5)
				vista.LightColor = Color3.new(1, 1, 1)
				vista.LightDirection = -Lighting:GetSunDirection()
				prepararMapa(c)
			end
			actualizarGente(n, c, gente)
		elseif c.copiado then
			borrarMapa(c)
		end
	end
end

-- con el menú cerrado no corre nada
function actualizarBucle()
	local hace_falta = menu.Visible or enVivo == TOTAL
	if hace_falta and not bucle then
		reloj, relojLista, centro10 = 0, 3, nil
		if camaras[TOTAL] then camaras[TOTAL].modelo.Parent = workspace end
		bucle = RunService.Heartbeat:Connect(paso)
	elseif not hace_falta and bucle then
		bucle:Disconnect()
		bucle = nil
		for n, copias in pairs(personajes) do
			for _, d in pairs(copias) do d.copia:Destroy() end
			personajes[n] = {}
		end
		if camaras[TOTAL] then camaras[TOTAL].modelo.Parent = nil end
		for _, c in pairs(camaras) do borrarMapa(c) end
		table.clear(gente)
	end
end
menu:GetPropertyChangedSignal("Visible"):Connect(function() task.defer(actualizarBucle) end)

gui.Destroying:Connect(function()
	mostrarRoblox()
	if bucle then bucle:Disconnect() end
	RunService:UnbindFromRenderStep("CineVivo")
	if enVivo then obtenerCamara().CameraType = Enum.CameraType.Custom end
	for _, c in pairs(camaras) do c.modelo:Destroy() end
end)
---------------- PARTE 5: PESTAÑAS, GRABACIÓN Y ALMACÉN (pegar debajo de la PARTE 4) ----------------
;(function()
local MAX_SEG, PASO, REP = 60, 1 / 15, 99
local fotos, videos = {}, {}
local grabando, conexion, viendo = nil, nil, nil
local pestana, siguienteId = 1, 0
local ROJO, GRIS = Color3.fromRGB(180, 35, 35), Color3.fromRGB(35, 35, 42)
local MORADO = Color3.fromRGB(90, 55, 140)

local function btn(padre, pos, tam, texto, color)
	local b = redondo(nuevo("TextButton", padre, pos, tam, texto))
	b.BackgroundColor3, b.TextWrapped = color or GRIS, true
	return b
end

---------------- ESTILO FORMAL ----------------
local BLANCO, CLARO = Color3.fromRGB(12, 12, 12), Color3.fromRGB(28, 27, 25) -- BLANCO = letra sobre crema
local TEXTO, MARINO = Color3.fromRGB(236, 228, 206), Color3.fromRGB(226, 216, 190) -- MARINO = crema
local GRANATE = Color3.fromRGB(75, 72, 66)
local function estilo(b, fondoColor, letra)
	b.BackgroundColor3, b.TextColor3 = fondoColor or CLARO, letra or TEXTO
	b.TextWrapped, b.Font = true, Enum.Font.SpecialElite
	if not b:FindFirstChildOfClass("UIStroke") then
		local borde = Instance.new("UIStroke")
		borde.Color, borde.Thickness, borde.ApplyStrokeMode = Color3.fromRGB(150, 142, 122), 1.5, Enum.ApplyStrokeMode.Border
		borde.Parent = b
	end
end
fondo.BackgroundColor3, scroll.ScrollBarImageColor3 = Color3.fromRGB(9, 9, 9), MARINO
for _, x in ipairs({ 0, 1 }) do -- perforaciones de cinta de película
	for n = 0, 40 do
		local hueco = nuevo("Frame", fondo, UDim2.new(x, x == 0 and 2 or -8, 0, n * 26 + 6), UDim2.fromOffset(6, 12))
		hueco.BackgroundColor3 = Color3.fromRGB(190, 182, 160)
	end
end
estilo(bX, MARINO, BLANCO)
local marcaTitulo = nuevo("TextLabel", fondo, UDim2.fromOffset(16, 52), UDim2.new(1, -96, 0, 42), "Cámara de Cine")
marcaTitulo.BackgroundTransparency, marcaTitulo.TextColor3, marcaTitulo.TextSize = 1, MARINO, 28
marcaTitulo.Font, marcaTitulo.TextXAlignment = Enum.Font.Antique, Enum.TextXAlignment.Left
for _, b in ipairs({ bActiva, bVista, bFiltro, bSuave, bDist, bCentrar, bMarcar, bToma, bAim, bDejar, bRecoger }) do
	estilo(b)
end
estilo(bQuitar, GRANATE, BLANCO)
for _, par in ipairs({ { barraVel, relleno, textoVel }, { barraSen, rellenoSen, textoSen } }) do
	par[1].BackgroundColor3, par[2].BackgroundColor3 = CLARO, Color3.fromRGB(100, 94, 80)
	par[3].TextColor3 = TEXTO
end
marcarModo = function(i)
	modo = i
	for n, b in ipairs(bModos) do
		estilo(b, n == i and MARINO or CLARO, n == i and BLANCO or TEXTO)
	end
end
marcarModo(modo)

---------------- PESTAÑAS ----------------
local tabs = {}
for i, nombre in ipairs({ "Cámara", "Tomas", "Monitores", "Almacén", "Ajustes", "Satélite" }) do
	tabs[i] = btn(fondo, UDim2.new((i - 1) / 6, 2, 0, 100), UDim2.new(1 / 6, -4, 0, 40), nombre)
	tabs[i].TextSize = 13
end
scroll.Position, scroll.Size = UDim2.fromOffset(0, 148), UDim2.new(1, 0, 1, -148)

local bGrabar = btn(menu, UDim2.new(), UDim2.new(), "● Grabar todas")
local bFoto = btn(menu, UDim2.new(), UDim2.new(), "Foto de todas")
estilo(bGrabar, GRANATE, BLANCO)
estilo(bFoto, MARINO, BLANCO)

local titulos = {}
local function seccion(texto)
	local t = nuevo("TextLabel", menu, UDim2.new(), UDim2.new(), texto)
	t.BackgroundTransparency, t.TextColor3, t.Font = 1, MARINO, Enum.Font.Antique
	t.TextXAlignment, t.TextSize, t.TextWrapped = Enum.TextXAlignment.Left, 16, true
	table.insert(titulos, t)
	return t
end
local sControl, sObjetivo = seccion("Control de cámara"), seccion("Objetivo")
local sTomas, sFijas = seccion("Elige una toma"), seccion("Cámaras fijas")
local sDiez, sGrabar = seccion("Cámara 10 (persigue)"), seccion("Grabación")
local info, sImagen = seccion(""), seccion("Imagen y movimiento")
local sSalir = seccion("Salir")

local sSat, sSolo = seccion("Satélite"), seccion("Grabar cada cámara")
local satBot, satCams = {}, {}
local bTomas = {}
for n = 0, #TOMAS do
	local b = btn(menu, UDim2.new(), UDim2.new(), n == 0 and "Libre" or n .. ". " .. TOMAS[n])
	estilo(b)
	bTomas[#bTomas + 1] = b
	b.Activated:Connect(function()
		if n > 0 and not raizDe(objetivo) then sTomas.Text = "Primero marca un objetivo" return end
		if not activa then encender() end
		if not activa then return end
		sTomas.Text = "Elige una toma"
		ponerAim(false)
		ponerToma(n)
		if n > 0 then
			tercera = false
			bVista.Text = "Vista: 1ra"
		end
		menu.Visible = false
	end)
end

local elementos = {}
bMonitor.Visible, bToma.Visible = false, false

acomodar = function()
	local ancho = math.max(scroll.AbsoluteSize.X, 300)
	local mitad = (ancho - 24) / 2
	local y = 4
	for _, x in ipairs(menu:GetChildren()) do
		if x:IsA("GuiObject") then x.Visible = false end
	end
	local function fila(lista, cols, alto)
		local w = (ancho - 24) / cols
		for n, b in ipairs(lista) do
			b.Visible = true
			b.Position = UDim2.fromOffset(12 + ((n - 1) % cols) * w, y + math.floor((n - 1) / cols) * (alto + 8))
			b.Size = UDim2.fromOffset(w - 8, alto)
		end
		y += math.ceil(#lista / cols) * (alto + 8)
	end
	local function titulo(t)
		y += 6
		fila({ t }, 1, 26)
	end
	if pestana == 1 then
		titulo(sControl)
		fila({ bActiva, bVista, bAim }, 3, 56)
		titulo(sObjetivo)
		fila({ bMarcar }, 1, 56)
	elseif pestana == 2 then
		titulo(sObjetivo)
		fila({ bMarcar }, 1, 48)
		titulo(sTomas)
		fila(bTomas, 3, 50)
	elseif pestana == 3 then
		titulo(sFijas)
		fila({ bDejar, bRecoger }, 2, 48)
		titulo(sDiez)
		fila(bModos, 4, 44)
		titulo(sGrabar)
		fila({ bGrabar, bFoto }, 2, 48)
		y += 8
	elseif pestana == 4 then
		titulo(info)
		fila(elementos, 3, 64)
	elseif pestana == 6 then
		titulo(sSat)
		fila({ bMarcar }, 1, 48)
		fila(satBot, 2, 48)
		titulo(sSolo)
		fila(satCams, 3, 50)
	else
		titulo(sImagen)
		fila({ bFiltro, bSuave, bDist, bCentrar }, 2, 50)
		fila({ barraVel, barraSen }, 2, 48)
		titulo(sSalir)
		fila({ bQuitar }, 1, 46)
	end
	local ancha = math.min(ancho - 24, 560)
	local h = math.floor(ancha * 9 / 16)
	for n, p in ipairs(pantallas) do -- fuera de la vista si no es su pestaña
		p.marco.Visible = pestana == 3
		p.marco.Position = pestana == 3
			and UDim2.fromOffset((ancho - ancha) / 2, y + (n - 1) * (h + 10))
			or UDim2.fromOffset(0, -5000)
		p.marco.Size = UDim2.fromOffset(ancha, h)
	end
	menu.Position, menu.Size = UDim2.new(), UDim2.fromOffset(ancho, y)
	scroll.CanvasSize = UDim2.fromOffset(0, y + (pestana == 3 and #pantallas * (h + 10) or 0) + 20)
	for i, t in ipairs(tabs) do
		estilo(t, i == pestana and MARINO or CLARO, i == pestana and BLANCO or TEXTO)
	end
end

---------------- GRABAR ----------------
local parar, ver

local extra = {} -- satélite, para grabarlo
local function personajes()
	local t = {}
	for _, h in ipairs(opt.humanos()) do
		if h.Parent and not h:FindFirstAncestor("Repeticion") then table.insert(t, h.Parent) end
	end
	return t
end

local function copiarActor(m)
	local cambiados, todo = {}, m:GetDescendants()
	table.insert(todo, m)
	for _, x in ipairs(todo) do
		if not x.Archivable then
			x.Archivable = true
			table.insert(cambiados, x)
		end
		if x:IsA("BasePart") and not x:GetAttribute("gid") then
			siguienteId += 1
			x:SetAttribute("gid", siguienteId)
		end
	end
	local c = m:Clone()
	for _, x in ipairs(cambiados) do x.Archivable = false end
	for _, x in ipairs(c:GetDescendants()) do
		if x:IsA("LuaSourceContainer") or x:IsA("JointInstance") or x:IsA("WeldConstraint")
			or x:IsA("Constraint") or x:IsA("Sound") then
			x:Destroy()
		elseif x:IsA("BasePart") then
			x.Anchored, x.CanCollide, x.CanTouch, x.CanQuery = true, false, false, false
			x.LocalTransparencyModifier = 0
		elseif x:IsA("Humanoid") then
			x.RequiresNeck, x.BreakJointsOnDeath, x.EvaluateStateMachine = false, false, false
			x.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		end
	end
	return c
end

local function cuadro(toma, solo)
	local f = { cams = {}, partes = {} }
	for n, c in pairs(camaras) do
		if not solo or n == solo then f.cams[n] = c.cf * CFrame.new(0, 0, -2.3) end
	end
	if enVivo and camaras[enVivo] and (not solo or enVivo == solo) then f.cams[enVivo] = obtenerCamara().CFrame end
	for _, m in ipairs(toma.gente) do
		local r = m.Parent and m:FindFirstChild("HumanoidRootPart")
		local cerca = false
		for _, cf in pairs(f.cams) do
			if r and (r.Position - cf.Position).Magnitude < 250 then cerca = true break end
		end
		if cerca then
			if not toma.actores[m] then toma.actores[m] = copiarActor(m) end
			for _, x in ipairs(opt.partes(m)) do
				local id = x:GetAttribute("gid")
				if id then f.partes[id] = x.CFrame end
			end
		end
	end
	-- dónde estaba cada cosa en este instante
	f.objs = {}
	for n, c in pairs(camaras) do f.objs[n] = c.cf end
	if enVivo and camaras[enVivo] then f.objs[enVivo] = obtenerCamara().CFrame * CFrame.new(0, 0, 2.3) end
	if activa and piezas[1] and piezas[1].p.Parent then f.objs[0] = piezas[1].p.CFrame end
	if extra.vivos then
		local sat, haz = extra.vivos()
		if sat then f.sat, f.satEsc = sat:GetPivot(), sat:GetScale() end
		if haz and haz.Transparency < 1 then f.haz, f.hazTam = haz.CFrame, haz.Size end
	end
	table.insert(toma.cuadros, f)
end

local function nuevaToma()
	if not next(camaras) then
		bGrabar.Text = "Deja una cámara primero"
		return nil
	end
	return { gente = personajes(), actores = {}, cuadros = {} }
end

local flotante = btn(gui, UDim2.new(0.5, -70, 0, 56), UDim2.fromOffset(140, 36), "■ Parar", ROJO)
flotante.Visible, flotante.ZIndex = false, 50

---------------- BOTONES AL VER UNA CÁMARA ----------------
local vGrabar = btn(vivo, UDim2.new(0.5, -105, 0, 104), UDim2.fromOffset(100, 36), "● Grabar", ROJO)
local vFoto = btn(vivo, UDim2.new(0.5, 5, 0, 104), UDim2.fromOffset(100, 36), "📷 Foto", MORADO)

parar = function()
	if conexion then conexion:Disconnect() conexion = nil end
	if grabando and #grabando.cuadros > 1 then
		table.insert(videos, grabando)
		if #videos > 12 then table.remove(videos, 1) end
	end
	grabando, flotante.Visible = nil, false
	bGrabar.Text, vGrabar.Text = "● Grabar todas", "● Grabar"
end

local function alternar()
	if grabando then parar() return end
	grabando = nuevaToma()
	if not grabando then return end
	flotante.Visible, vGrabar.Text, bGrabar.Text = true, "■ Parar", "■ Parar"
	local reloj = PASO
	conexion = RunService.Heartbeat:Connect(function(dt)
		if camaras[TOTAL] and not menu.Visible and enVivo ~= TOTAL then perseguir(dt) end
		reloj += dt
		if reloj < PASO then return end
		reloj = math.min(reloj - PASO, PASO)
		cuadro(grabando)
		local seg = #grabando.cuadros * PASO
		flotante.Text = string.format("■ Parar %.0f s", seg)
		if seg >= MAX_SEG then parar() end
	end)
end

local function tomarFoto(boton)
	local foto = nuevaToma()
	if not foto then return end
	cuadro(foto)
	local todo = foto.cuadros[1]
	for n = 1, TOTAL do -- una foto por cámara, para borrarlas de una en una
		if todo.cams[n] then
			table.insert(fotos, { gente = foto.gente, actores = foto.actores, camara = n,
				cuadros = { { cams = { [n] = todo.cams[n] }, partes = todo.partes } } })
		end
	end
	while #fotos > 40 do table.remove(fotos, 1) end
	local antes = boton.Text
	boton.Text = "✔ Guardada"
	task.delay(1, function() boton.Text = antes end)
end

---------------- VISOR CON FILTROS ----------------
local FILTROS = {
	{ "Cine 1928", Color3.fromRGB(250, 244, 230), -1, 0.35, 0 },
	{ "Normal", Color3.new(1, 1, 1), 0, 0, 0 },
	{ "Sepia", Color3.fromRGB(255, 232, 195), -0.6, 0.15, 0 },
	{ "Blanco y negro", Color3.new(1, 1, 1), -1, 0.2, 0 },
	{ "Noche", Color3.fromRGB(120, 150, 255), -0.3, 0.2, -0.2 },
	{ "Terror", Color3.fromRGB(255, 130, 130), -0.5, 0.4, -0.15 },
	{ "VHS", Color3.fromRGB(210, 255, 230), 0.4, -0.15, 0.05 },
}
local filtroActual = 1
local efecto = Instance.new("ColorCorrectionEffect")
efecto.Enabled, efecto.Parent = false, Lighting

local visor = nuevo("Frame", gui, UDim2.new(), UDim2.fromScale(1, 1))
visor.BackgroundTransparency, visor.Visible, visor.ZIndex = 1, false, 45
local bVolver2 = btn(visor, UDim2.new(1, -112, 0, 56), UDim2.fromOffset(100, 40), "✕ Volver", ROJO)
local bBorrar = btn(visor, UDim2.fromOffset(12, 56), UDim2.fromOffset(100, 40), "Borrar")
local bFil = btn(visor, UDim2.new(0.5, -165, 1, -60), UDim2.fromOffset(160, 44), "Filtro: Normal", MORADO)
local bLimpio = btn(visor, UDim2.new(0.5, 5, 1, -60), UDim2.fromOffset(160, 44), "👁 Visualizar", Color3.fromRGB(40, 90, 160))
local barraCams = nuevo("Frame", visor, UDim2.new(0, 8, 1, -108), UDim2.new(1, -16, 0, 40))
barraCams.BackgroundTransparency = 1
local orden = Instance.new("UIListLayout", barraCams)
orden.FillDirection, orden.Padding = Enum.FillDirection.Horizontal, UDim.new(0, 4)
orden.HorizontalAlignment, orden.SortOrder = Enum.HorizontalAlignment.Center, Enum.SortOrder.LayoutOrder
local tocar = btn(visor, UDim2.new(), UDim2.fromScale(1, 1), "")
tocar.BackgroundTransparency, tocar.Visible = 1, false

local function botones(si)
	for _, b in ipairs({ bVolver2, bBorrar, bFil, bLimpio, barraCams }) do b.Visible = si end
	tocar.Visible = not si
end

local function ponerFiltro(i)
	filtroActual = i
	local f = FILTROS[i]
	efecto.TintColor, efecto.Saturation, efecto.Contrast, efecto.Brightness = f[2], f[3], f[4], f[5]
	bFil.Text = "Filtro: " .. f[1]
end

local function cerrar()
	if not viendo then return end
	local v = viendo
	viendo = nil
	RunService:UnbindFromRenderStep("VerGrabacion")
	v.carpeta:Destroy()
	efecto.Enabled = false
	for x in pairs(v.ocultas) do
		if x.Parent then x.LocalTransparencyModifier = 0 end
	end
	for h, tipo in pairs(v.nombres) do
		if h.Parent then h.DisplayDistanceType = tipo end
	end
	for _, g in ipairs(v.guis) do g.Enabled = true end
	local cam = obtenerCamara()
	cam.CameraType, cam.FieldOfView = Enum.CameraType.Custom, v.fovAntes
	visor.Visible, abrir.Visible, enVivo = false, true, nil
	menu.Visible = true
end

ver = function(tabla, i)
	local toma = tabla[i]
	parar()
	apagar()
	local cam = obtenerCamara()
	local v = { tabla = tabla, i = i, ocultas = {}, nombres = {}, actores = {}, guis = {}, fovAntes = cam.FieldOfView }
	v.carpeta = Instance.new("Folder")
	v.carpeta.Name = "Repeticion"
	for _, plantilla in pairs(toma.actores) do
		local c, partes = plantilla:Clone(), {}
		for _, x in ipairs(c:GetDescendants()) do
			if x:IsA("BasePart") then partes[x] = x:GetAttribute("gid") end
		end
		table.insert(v.actores, { modelo = c, partes = partes })
	end
	v.objs = {}
	for _, f in ipairs(toma.cuadros) do
		for n in pairs(f.objs) do
			if not v.objs[n] then
				local antesM, antesP = modelo, piezas
				crearModelo()
				v.objs[n] = { modelo = modelo, piezas = piezas }
				modelo.Parent = v.carpeta
				modelo, piezas = antesM, antesP
			end
		end
		if f.sat and not v.sat then
			v.sat = extra.crearSatelite(CFrame.new(f.sat.Position), f.satEsc)
			v.sat:PivotTo(f.sat)
			v.sat.Parent = v.carpeta
		end
		if f.haz and not v.haz then
			local haz = Instance.new("Part")
			haz.Material, haz.Color, haz.Transparency = Enum.Material.Neon, Color3.new(1, 1, 1), 1
			haz.Anchored, haz.CanCollide, haz.CanTouch, haz.CanQuery, haz.CastShadow = true, false, false, false, false
			haz.Parent = v.carpeta
			v.haz = haz
		end
	end
	local function ocultar(x)
		if not x then return end
		if x:IsA("BasePart") then x.LocalTransparencyModifier = 1 v.ocultas[x] = true end
		for _, d in ipairs(x:GetDescendants()) do
			if d:IsA("BasePart") then d.LocalTransparencyModifier = 1 v.ocultas[d] = true end
		end
	end
	v.carpeta.Parent = workspace
	local reales = personajes()
	for _, m in ipairs(reales) do
		local h = m:FindFirstChildOfClass("Humanoid")
		if h then
			v.nombres[h] = h.DisplayDistanceType
			h.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		end
	end
	for _, g in ipairs(jugador.PlayerGui:GetChildren()) do
		if g:IsA("ScreenGui") and g ~= gui and g.Enabled then
			g.Enabled = false
			table.insert(v.guis, g)
		end
	end
	-- botones para cambiar de cámara
	for _, x in ipairs(barraCams:GetChildren()) do
		if x:IsA("TextButton") then x:Destroy() end
	end
	local elegida
	for n = 1, TOTAL do
		if toma.cuadros[1].cams[n] then
			elegida = elegida or n
			local b = btn(barraCams, UDim2.new(), UDim2.fromOffset(58, 40), "CAM " .. n)
			b.LayoutOrder = n
			b.Activated:Connect(function() elegida = n end)
		end
	end
	viendo, enVivo = v, REP
	menu.Visible, abrir.Visible, visor.Visible = false, false, true
	botones(true)
	ocultarRoblox()
	efecto.Enabled = true
	local reloj = 0
	RunService:BindToRenderStep("VerGrabacion", Enum.RenderPriority.Last.Value, function(dt)
		cam = obtenerCamara()
		local total = #toma.cuadros
		reloj = (reloj + dt) % (total * PASO)
		local k = math.clamp(math.floor(reloj / PASO) + 1, 1, total)
		local a, b = toma.cuadros[k], toma.cuadros[math.min(k + 1, total)]
		local t = math.clamp(reloj / PASO - (k - 1), 0, 1)
		local ca = a.cams[elegida]
		if ca then
			cam.CameraType = Enum.CameraType.Scriptable
			cam.CFrame, cam.FieldOfView = ca:Lerp(b.cams[elegida] or ca, t), 70
		end
		for _, actor in ipairs(v.actores) do
			local presente = false
			for parte, id in pairs(actor.partes) do
				local pa = a.partes[id]
				if pa then
					presente = true
					parte.CFrame = pa:Lerp(b.partes[id] or pa, t)
				end
			end
			actor.modelo.Parent = presente and v.carpeta or nil
		end
		for _, m in ipairs(reales) do
			for _, x in ipairs(opt.partes(m)) do
				x.LocalTransparencyModifier = 1
				v.ocultas[x] = true
			end
		end
		-- cámaras, satélite y rayo grabados; los de ahora se esconden
		for _, c in pairs(camaras) do ocultar(c.modelo) end
		if extra.vivos then
			local sat, haz = extra.vivos()
			ocultar(sat)
			ocultar(haz)
		end
		for n, o in pairs(v.objs) do
			local cf = a.objs[n]
			o.modelo.Parent = cf and v.carpeta or nil
			if cf then colocar(o.piezas, cf:Lerp(b.objs[n] or cf, t)) end
		end
		if v.sat then
			v.sat.Parent = a.sat and v.carpeta or nil
			if a.sat then v.sat:PivotTo(a.sat:Lerp(b.sat or a.sat, t)) end
		end
		if v.haz then
			v.haz.Transparency = a.haz and 0.2 or 1
			if a.haz then
				v.haz.CFrame = a.haz:Lerp(b.haz or a.haz, t)
				v.haz.Size = a.hazTam:Lerp(b.hazTam or a.hazTam, t)
			end
		end
		if marca then marca.Enabled = false end
	end)
end

---------------- ALMACÉN ----------------
local abrirDeNuevo
local function refrescar()
	for _, b in ipairs(elementos) do b:Destroy() end
	elementos = {}
	for i, t in ipairs(videos) do
		local b = btn(menu, UDim2.new(), UDim2.new(), string.format("▶ Video %d\n%.0f s", i, #t.cuadros * PASO), MARINO)
		b.TextColor3 = BLANCO
		b.Activated:Connect(function() ver(videos, i) end)
		table.insert(elementos, b)
	end
	for i, f in ipairs(fotos) do
		local b = btn(menu, UDim2.new(), UDim2.new(), "Foto " .. i .. (f.camara and " · CAM " .. f.camara or ""), CLARO)
		b.TextColor3 = TEXTO
		b.Activated:Connect(function() ver(fotos, i) end)
		table.insert(elementos, b)
	end
	if #videos + #fotos > 0 then
		local b = btn(menu, UDim2.new(), UDim2.new(), "Borrar todo", Color3.fromRGB(150, 35, 35))
		local seguro = false
		b.Activated:Connect(function()
			if not seguro then
				seguro, b.Text = true, "Toca otra vez"
				task.delay(3, function() seguro = false if b.Parent then b.Text = "Borrar todo" end end)
				return
			end
			table.clear(videos)
			table.clear(fotos)
			task.defer(function() abrirDeNuevo() end)
		end)
		table.insert(elementos, b)
	end
	if pestana == 4 then task.defer(acomodar) end
	info.Text = #elementos == 0 and "Todavía no grabaste nada" or ("Videos: " .. #videos .. "   Fotos: " .. #fotos)
end

abrirDeNuevo = function()
	refrescar()
	acomodar()
end

local function abrirPestana(i)
	pestana = i
	if i == 4 then refrescar() end
	scroll.CanvasPosition = Vector2.zero
	acomodar()
end
for i, t in ipairs(tabs) do t.Activated:Connect(function() abrirPestana(i) end) end
menu:GetPropertyChangedSignal("Visible"):Connect(function()
	if menu.Visible and pestana == 4 then refrescar() end
end)

bGrabar.Activated:Connect(function()
	alternar()
	if grabando then menu.Visible = false end -- se cierra para que actúes
end)
vGrabar.Activated:Connect(alternar)
flotante.Activated:Connect(parar)
bFoto.Activated:Connect(function() tomarFoto(bFoto) end)
vFoto.Activated:Connect(function() tomarFoto(vFoto) end)
bFil.Activated:Connect(function() ponerFiltro(filtroActual % #FILTROS + 1) end)
bLimpio.Activated:Connect(function() botones(false) end)
tocar.Activated:Connect(function() botones(true) end)
bVolver2.Activated:Connect(function()
	pestana = 4
	cerrar()
end)
bBorrar.Activated:Connect(function()
	if viendo then table.remove(viendo.tabla, viendo.i) end
	pestana = 4
	cerrar()
end)
---------------- SATÉLITE, ESCUADRÓN Y GRABAR SOLA ----------------
;(function()
local satelite, rayo, apuntar = nil, nil, false
local rastro, solos = {}, {}
local DURACIONES, iDur, reloj = { 10, 20, 30, 60 }, 4, 0

local function crearBoton(lista, texto)
	local b = btn(menu, UDim2.new(), UDim2.new(), texto)
	estilo(b)
	table.insert(lista, b)
	return b
end
local TAMANOS = {
	{ "Bajo pequeño", 8 }, { "Bajo mediano", 14 }, { "Bajo grande", 22 },
	{ "Mediano pequeño", 32 }, { "Mediano normal", 45 }, { "Mediano grande", 70 },
	{ "Grande bajo", 120 }, { "Grande mediano", 220 }, { "Grande extremo", 500 },
	{ "Monstruo", 2000 },
}
for _, t in ipairs(TAMANOS) do t[2] /= 46.6 end
local iTam, punto = 5, nil
local bSat = crearBoton(satBot, "Poner satélite")
local bApuntar = crearBoton(satBot, "Rayo: OFF")
local bEnviar = crearBoton(satBot, "Enviar 9 cámaras")
local bDur = crearBoton(satBot, "Duración: 60 s")
local bTams = {}
for i, t in ipairs(TAMANOS) do bTams[i] = crearBoton(satBot, t[1]) end

local function parte(padre, tam, color, material)
	local p = Instance.new("Part")
	p.Size, p.Color, p.Material = tam, color, material or Enum.Material.SmoothPlastic
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.Parent = padre
	return p
end

local TINTA, CREMA, PLOMO = Color3.fromRGB(18, 18, 18), Color3.fromRGB(230, 222, 200), Color3.fromRGB(110, 106, 96)

local function crearSatelite(cf, escala)
	local m = Instance.new("Model")
	m.Name = "Satelite"
	local function pz(tam, color, donde, forma, material)
		local p = parte(m, tam, color, material)
		if forma then p.Shape = forma end
		p.Size, p.CFrame = tam, donde
		return p
	end
	local CIL, BOLA, NEON = Enum.PartType.Cylinder, Enum.PartType.Ball, Enum.Material.Neon
	local de_pie = CFrame.Angles(0, 0, math.rad(90))
	local function en(x, y, z) return CFrame.new(x, y, z or 0) end
	m.PrimaryPart = pz(Vector3.new(0.2, 0.2, 0.2), TINTA, de_pie)
	m.PrimaryPart.Transparency = 1
	local METAL = Enum.Material.Metal
	local function aro(y, radio, alto, ancho, abierto)
		for i = 0, 15 do
			local a = i / 16 * math.pi * 2
			if not (abierto and math.sin(a) > 0.8) then
				local donde = en(math.cos(a) * radio, y, math.sin(a) * radio) * CFrame.Angles(0, -a, 0)
				pz(Vector3.new(ancho, alto, radio * 0.41), i % 2 == 0 and CREMA or TINTA, donde, nil, METAL)
			end
		end
	end
	aro(-3.5, 10.5, 1, 1.2)
	aro(4, 10.5, 1, 1.2)
	aro(5.2, 7, 0.6, 0.8)
	aro(-4.6, 6, 0.5, 0.8)
	for i = 0, 7 do -- columnas curvas; atrás queda libre para el cohete
		local a = (i + 0.5) / 8 * math.pi * 2
		if math.sin(a) < 0.8 then
			local x, z = math.cos(a) * 10.7, math.sin(a) * 10.7
			pz(Vector3.new(0.5, 7.5, 0.5), PLOMO, en(x, 0.25, z), nil, METAL)
			pz(Vector3.new(1, 1, 1), CREMA, en(x, 0.25, z), BOLA)
		end
	end
	for i = 0, 3 do -- radios de arriba y abajo
		local g = CFrame.Angles(0, i * math.pi / 4, 0)
		pz(Vector3.new(21, 0.4, 0.5), PLOMO, en(0, 4.1) * g, nil, METAL)
		pz(Vector3.new(21, 0.4, 0.5), PLOMO, en(0, -3.6) * g, nil, METAL)
	end
	pz(Vector3.new(3, 3, 3), CREMA, en(0, 5.6), BOLA)
	pz(Vector3.new(0.3, 4, 0.3), PLOMO, en(0, 8.5))
	pz(Vector3.new(1, 1, 1), CREMA, en(0, 11), BOLA, NEON)
	for _, x in ipairs({ -1, 1 }) do -- alas a la altura del aro de abajo
		pz(Vector3.new(2.5, 0.6, 0.6), PLOMO, en(x * 11.8, -3.5), nil, METAL)
		for _, px in ipairs({ 15.2, 20.2 }) do
			pz(Vector3.new(4.4, 0.25, 9), TINTA, en(x * px, -3.5), nil, METAL)
			for _, z in ipairs({ -2.25, 0, 2.25 }) do pz(Vector3.new(4.4, 0.35, 0.2), CREMA, en(x * px, -3.5, z)) end
		end
		for _, px in ipairs({ 12.9, 17.7, 22.6 }) do pz(Vector3.new(0.35, 0.5, 9.4), CREMA, en(x * px, -3.5)) end
		pz(Vector3.new(0.9, 0.9, 0.9), CREMA, en(x * 22.8, -3.5), BOLA, NEON)
		pz(Vector3.new(0.25, 4, 0.25), PLOMO, en(x * 4, 7))
	end
	pz(Vector3.new(0.6, 8, 8), TINTA, en(0, -4.9) * de_pie, CIL)
	pz(Vector3.new(0.8, 7.2, 7.2), CREMA, en(0, -5.5) * de_pie, CIL)
	pz(Vector3.new(3, 1.8, 1.8), PLOMO, en(0, -7.2) * de_pie, CIL)
	pz(Vector3.new(1.3, 1.3, 1.3), CREMA, en(0, -9, 0), BOLA, NEON)
	m:ScaleTo(escala or TAMANOS[iTam][2])
	m:PivotTo(cf * de_pie)
	m.Parent = workspace
	return m
end

local function quitarSatelite()
	if satelite then satelite:Destroy() end
	if rayo then rayo:Destroy() end
	satelite, rayo, apuntar = nil, nil, false
	bSat.Text, bApuntar.Text = "Poner satélite", "Rayo: OFF"
end

local function colocarSatelite() -- queda exactamente donde lo dejaste
	local escala = TAMANOS[iTam][2]
	satelite:ScaleTo(escala)
	satelite:PivotTo(CFrame.new(punto) * CFrame.Angles(0, 0, math.rad(90)))
end

local function ponerSatelite()
	if satelite then return true end -- ya está puesto: no se mueve
	local char = jugador.Character
	local cabeza = char and char:FindFirstChild("Head")
	if activa and piezas[1] then
		local frente = piezas[1].p.CFrame.LookVector * Vector3.new(1, 0, 1)
		frente = frente.Magnitude > 0.1 and frente.Unit or Vector3.zAxis
		punto = piezas[1].p.Position + frente * (12 + TAMANOS[iTam][2] * 30) -- a tu altura, delante
	elseif cabeza then
		punto = cabeza.Position + cabeza.CFrame.LookVector * (12 + TAMANOS[iTam][2] * 30)
	else
		return false
	end
	if not satelite then
		satelite = crearSatelite(CFrame.new(punto), TAMANOS[iTam][2])
	end
	colocarSatelite()
	bSat.Text = "Quitar satélite"
	if activa then menu.Visible = false end -- sigues en la cámara
	return true
end

local function marcarTam()
	for i, b in ipairs(bTams) do
		estilo(b, i == iTam and MARINO or CLARO, i == iTam and BLANCO or TEXTO)
	end
end
marcarTam()
for i, b in ipairs(bTams) do
	b.Activated:Connect(function()
		iTam = i
		marcarTam()
		if satelite then
			punto = satelite:GetPivot().Position -- cambia de tamaño sin moverse
			colocarSatelite()
		end
	end)
end

local function centroDe(blanco)
	return blanco.Position + Vector3.new(0, 1, 0)
end

local function libre(desde, hasta)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { objetivo, jugador.Character }
	params.RespectCanCollide = true
	return not workspace:Spherecast(desde, 0.4, hasta - desde, params)
end

local function puesto(n, centro)
	local a = (n - 1) * math.pi * 2 / FIJAS
	local lejos = Vector3.new(math.cos(a) * 9, 1 + (n % 3) * 2.5, math.sin(a) * 9)
	return sinParedes(centro, centro + lejos, objetivo)
end

local function mirar(n, c, pos, centro)
	c.cf = CFrame.lookAt(pos, centro)
	colocar(c.piezas, c.cf)
	pantallas[n].lente.CFrame = c.cf * CFrame.new(0, 0, -2.3)
end

local function textoSolo(n)
	local t = solos[n]
	satCams[n].Text = t and string.format("CAM %d  ■ %.0f s", n, #t.cuadros * PASO)
		or "CAM " .. n .. "  ● Grabar"
end

local function pararSolo(n)
	local t = solos[n]
	if not t then return end
	solos[n] = nil
	if #t.cuadros > 1 then
		table.insert(videos, t)
		if #videos > 12 then table.remove(videos, 1) end
		if pestana == 4 then refrescar() end
	end
	textoSolo(n)
end

for n = 1, FIJAS do
	crearBoton(satCams, "")
	textoSolo(n)
	satCams[n].Activated:Connect(function()
		if solos[n] then pararSolo(n) return end
		if not camaras[n] then satCams[n].Text = "CAM " .. n .. " vacía" return end
		solos[n] = nuevaToma()
		if solos[n] then solos[n].solo = true end
		textoSolo(n)
	end)
end

local bBorrarSolos = crearBoton(satCams, "Borrar las 9")
bBorrarSolos.Activated:Connect(function()
	table.clear(solos)
	for i = #videos, 1, -1 do
		if videos[i].solo then table.remove(videos, i) end
	end
	for n = 1, FIJAS do textoSolo(n) end
	if pestana == 4 then refrescar() end
	bBorrarSolos.Text = "Borradas"
	task.delay(1.5, function() bBorrarSolos.Text = "Borrar las 9" end)
end)

local function compuerta() -- se abre bajo el satélite y devuelve el punto de salida
	if not satelite then return nil end
	local e = satelite:GetScale()
	local w = math.max(e, 0.25)
	local boca = satelite:GetPivot().Position - Vector3.new(0, 10.5 * e, 0)
	local Tween = game:GetService("TweenService")
	local function plancha(tam, color, x)
		local p = Instance.new("Part")
		p.Size, p.Color, p.Material = tam, color, Enum.Material.SmoothPlastic
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
		p.CFrame, p.Parent = CFrame.new(boca + Vector3.new(x, 0, 0)), workspace
		return p
	end
	local hueco = plancha(Vector3.new(5.6, 0.1, 5.6) * w, Color3.fromRGB(255, 240, 180), 0)
	hueco.Material = Enum.Material.Neon
	hueco.CFrame = CFrame.new(boca + Vector3.new(0, 0.25 * w, 0))
	for _, x in ipairs({ -1, 1 }) do
		local puerta = plancha(Vector3.new(3, 0.3, 6) * w, TINTA, x * 1.5 * w)
		local cerrada = puerta.CFrame
		Tween:Create(puerta, TweenInfo.new(0.6), { CFrame = cerrada + Vector3.new(x * 3.2 * w, 0, 0) }):Play()
		task.delay(3.2, function()
			Tween:Create(puerta, TweenInfo.new(0.6), { CFrame = cerrada }):Play()
			task.wait(0.7)
			puerta:Destroy()
		end)
	end
	task.delay(3.8, function() hueco:Destroy() end)
	return boca
end
extra.compuerta = compuerta
extra.crearSatelite = crearSatelite
extra.vivos = function() return satelite, rayo end

bSat.Activated:Connect(function()
	if satelite then quitarSatelite() else ponerSatelite() end
end)
bApuntar.Activated:Connect(function()
	if not apuntar and not raizDe(objetivo) then bApuntar.Text = "Marca primero" return end
	apuntar = not apuntar and ponerSatelite()
	bApuntar.Text = apuntar and "Rayo: ON" or "Rayo: OFF"
end)
bDur.Activated:Connect(function()
	iDur = iDur % #DURACIONES + 1
	bDur.Text = "Duración: " .. DURACIONES[iDur] .. " s"
end)
local enviando = false
bEnviar.Activated:Connect(function()
	local blanco = raizDe(objetivo)
	if not blanco then bEnviar.Text = "Marca primero" return end
	if enviando then return end
	local puestas = 0
	for n = 1, FIJAS do
		if camaras[n] and camaras[n].persigue then puestas += 1 end
	end
	if puestas == FIJAS then
		bEnviar.Text = "Ya están desplegadas"
		task.delay(2, function() bEnviar.Text = "Enviar 9 cámaras" end)
		return
	end
	enviando = true
	bEnviar.Text = "Viene la nave..."
	local char = jugador.Character
	local centro = centroDe(blanco)
	rastro = { centro }
	menu.Visible = false
	task.spawn(function()
		local punto = sinParedes(centro, centro + Vector3.new(0, 20, 0), objetivo)
		local boca, irse = opt.api.lanzadera(compuerta(), punto, 2)
		blanco = raizDe(objetivo)
		if blanco and jugador.Character == char then
			centro = centroDe(blanco)
			for n = 1, FIJAS do
				quitar(n)
				local c = crear(n, CFrame.lookAt(boca, centro))
				c.persigue = true
				c.vuelo = { desde = boca, t = -(n * 0.18) } -- salen una por una
			end
			contar()
			task.wait(2.2)
		end
		irse()
		enviando = false
		bEnviar.Text = "Enviar 9 cámaras"
	end)
end)

local conexionSat = RunService.Heartbeat:Connect(function(dt)
	if jugadorObjetivo and jugadorObjetivo.Character and not (objetivo and objetivo:IsDescendantOf(workspace)) then
		objetivo = jugadorObjetivo.Character
	end
	local blanco = raizDe(objetivo)
	if blanco then
		for n = 1, FIJAS do
			local c = camaras[n]
			if c and c.vuelo then
				local v, centro = c.vuelo, centroDe(blanco)
				v.t += dt
				local a = math.clamp(v.t / 1.4, 0, 1)
				local pos = v.desde:Lerp(puesto(n, centro), a * a * (3 - 2 * a)) + Vector3.new(0, math.sin(a * math.pi) * 5, 0)
				mirar(n, c, pos, centro)
				if a >= 1 then c.vuelo = nil end
			end
		end
	end
	local persiguen = false
	for n = 1, FIJAS do
		if camaras[n] and camaras[n].persigue then persiguen = true break end
	end
	if not satelite and not rayo and not next(solos) and not persiguen then
		reloj = 0
		return
	end
	if rayo then rayo.Transparency = 1 end
	if blanco then
		local centro = centroDe(blanco)
		-- el rastro es el camino que ya recorrió: por ahí no hay paredes
		local ultimo = rastro[#rastro]
		if not ultimo or (centro - ultimo).Magnitude > 3 then
			table.insert(rastro, centro)
			if #rastro > 60 then table.remove(rastro, 1) end
		end
		if satelite then
			if apuntar then
				if not rayo then
					rayo = parte(workspace, Vector3.one, Color3.new(1, 1, 1), Enum.Material.Neon)
				end
				local escala = satelite:GetScale()
				local origen = satelite:GetPivot().Position - Vector3.new(0, 9 * escala, 0)
				rayo.Color = CREMA
				local grueso = math.clamp(0.35 * escala, 0.3, 12)
				rayo.Size = Vector3.new(grueso, grueso, math.min((centro - origen).Magnitude, 2048))
				rayo.CFrame = CFrame.lookAt((origen + centro) / 2, centro)
				rayo.Transparency = 0.2
			end
		end
		for n = 1, FIJAS do
			local c = camaras[n]
			if c and c.persigue and not c.vuelo then
				local pos = c.cf.Position
				-- 3 segundos sin ver al objetivo por una pared: se teletransporta
				c.ciega = libre(pos, centro) and 0 or (c.ciega or 0) + dt
				if c.ciega >= 3 then
					pos, c.ciega = puesto(n, centro), 0
					mirar(n, c, pos, centro)
				end
				local meta = puesto(n, centro)
				if not libre(pos, meta) then
					meta = nil
					for i = #rastro, 1, -1 do
						if (rastro[i] - pos).Magnitude > 1 and libre(pos, rastro[i]) then meta = rastro[i] break end
					end
				end
				if meta and (meta - pos).Magnitude > 0.1 then
					local d = meta - pos
					pos += d.Unit * math.min(d.Magnitude, 28 * dt)
				end
				if (centro - pos).Magnitude > 0.5 then mirar(n, c, pos, centro) end
			end
		end
	end

	reloj += dt
	if reloj < PASO then return end
	reloj = math.min(reloj - PASO, PASO)
	for n = 1, FIJAS do
		local t = solos[n]
		if t then
			if not camaras[n] then
				pararSolo(n)
			else
				cuadro(t, n)
				textoSolo(n)
				if #t.cuadros * PASO >= DURACIONES[iDur] then pararSolo(n) end
			end
		end
	end
end)

gui.Destroying:Connect(function()
	conexionSat:Disconnect()
	quitarSatelite()
end)
end)()

gui.Destroying:Connect(function()
	parar()
	RunService:UnbindFromRenderStep("VerGrabacion")
	if viendo then
		viendo.carpeta:Destroy()
		for _, g in ipairs(viendo.guis) do g.Enabled = true end
		obtenerCamara().CameraType = Enum.CameraType.Custom
	end
	efecto:Destroy()
end)
---------------- PARTE 7: ROBOTS FOTÓGRAFOS ----------------
-- Para agregar partes nuevas: se pegan AL FINAL del código y usan opt.api
;(function()
local UP = Vector3.yAxis
local NEG, CRE, GRI = Color3.fromRGB(20, 20, 20), Color3.fromRGB(225, 215, 190), Color3.fromRGB(105, 100, 92)

---------------- EXTENSIÓN: PESTAÑAS NUEVAS ----------------
opt.api = { gui = gui, menu = menu }
function opt.api.nuevaPestana(nombre, ordenar)
	local id = #tabs + 1
	tabs[id] = btn(fondo, UDim2.new(), UDim2.new(), nombre)
	local function repartir()
		for i, t in ipairs(tabs) do
			t.Position, t.Size, t.TextSize = UDim2.new((i - 1) / #tabs, 1, 0, 100), UDim2.new(1 / #tabs, -2, 0, 40), 11
		end
	end
	repartir()
	local anterior = acomodar
	acomodar = function()
		if pestana ~= id then
			for _, x in ipairs(menu:GetChildren()) do
				if x:IsA("GuiObject") then x.Visible = false end
			end
			anterior()
			menu.Position = UDim2.new()
			repartir()
			return
		end
		for _, x in ipairs(menu:GetChildren()) do
			if x:IsA("GuiObject") then x.Visible = false end
		end
		for _, p in ipairs(pantallas) do
			p.marco.Visible, p.marco.Position = false, UDim2.fromOffset(0, -5000)
		end
		local ancho = math.max(scroll.AbsoluteSize.X, 300)
		local alto = ordenar(ancho)
		menu.Position = UDim2.new() -- esto arregla la pestaña corrida hacia un lado
		menu.Size = UDim2.fromOffset(ancho, alto)
		scroll.CanvasSize = UDim2.fromOffset(0, alto + 20)
		for i, t in ipairs(tabs) do
			estilo(t, i == id and MARINO or CLARO, i == id and BLANCO or TEXTO)
		end
		repartir()
	end
	tabs[id].Activated:Connect(function()
		pestana = id
		scroll.CanvasPosition = Vector2.zero
		acomodar()
	end)
	return id
end

function opt.api.enSatelite(b) -- agrega un botón al final de la pestaña Satélite
	b.Parent, b.Visible = menu, false
	local anterior = acomodar
	acomodar = function()
		anterior()
		if pestana ~= 6 then b.Visible = false return end
		local alto, ancho = menu.Size.Y.Offset, menu.Size.X.Offset
		b.Visible, b.Position, b.Size = true, UDim2.fromOffset(12, alto + 4), UDim2.fromOffset(ancho - 24, 56)
		menu.Size = UDim2.fromOffset(ancho, alto + 64)
		scroll.CanvasSize = UDim2.fromOffset(0, alto + 84)
	end
end
opt.api.extra, opt.api.estilo, opt.api.camaras = extra, estilo, camaras
for _, b in ipairs(menu:GetChildren()) do
	if b:IsA("TextButton") and b.Text == "Enviar 9 cámaras" then
		b.Activated:Connect(function() -- el texto "Marca primero" ya no se queda pegado
			task.delay(1.5, function() b.Text = "Enviar 9 cámaras" end)
		end)
	end
end

---------------- ESTADO ----------------
local ya = {} -- a quién ya se le tomó foto
local TAM = { { "Mini", 2.5 }, { "Pequeño", 4 }, { "Persona", 5.3 }, { "Grande", 7.8 }, { "Gigante", 10.5 } }
local ALCANCES = { 2000, 1000, 500, 250, 100 }
local iTam, alcance = 4, 500
local robots, extras, fotos = {}, {}, {}
local carpeta, turno, estado = nil, 0, "libre"
local idRobots

local function yo()
	local char = jugador.Character
	return char and char:FindFirstChild("HumanoidRootPart")
end

---------------- INTERFAZ ----------------
local function boton(texto)
	local b = btn(menu, UDim2.new(), UDim2.new(), texto)
	estilo(b)
	b.Visible = false
	return b
end
local bLanzar, bRecoger7 = boton("Lanzar robots"), boton("Recoger robots")
local bAlc = {}
for i, a in ipairs(ALCANCES) do bAlc[i] = boton(a .. " studs") end
local bTam = boton("Tamaño: Grande")
local info = nuevo("TextLabel", menu, UDim2.new(), UDim2.new(), "Lanza los robots para fotografiar a los personajes.")
info.BackgroundTransparency, info.TextColor3, info.TextWrapped, info.Visible = 1, TEXTO, true, false

local visor = btn(gui, UDim2.fromScale(0.15, 0.15), UDim2.fromScale(0.7, 0.7), "")
visor.ZIndex, visor.Visible, visor.BackgroundColor3 = 60, false, CRE
local bTodas = boton("Borrar todas las fotos")
local bUna = btn(visor, UDim2.new(0.5, -70, 1, -52), UDim2.fromOffset(140, 40), "Borrar esta")
bUna.ZIndex, bUna.BackgroundColor3 = 70, Color3.fromRGB(150, 35, 35)
local enVisor
local function cerrarFoto()
	if enVisor then enVisor.vista.Parent = enVisor.carta end
	enVisor, visor.Visible = nil, false
end
visor.Activated:Connect(cerrarFoto)

idRobots = opt.api.nuevaPestana("Robots", function(ancho)
	local y = 8
	local function fila(lista, cols, alto)
		local w = (ancho - 24) / cols
		for n, b in ipairs(lista) do
			b.Visible = true
			b.Position = UDim2.fromOffset(12 + ((n - 1) % cols) * w, y + math.floor((n - 1) / cols) * (alto + 8))
			b.Size = UDim2.fromOffset(w - 6, alto)
		end
		y += math.ceil(#lista / cols) * (alto + 8)
	end
	fila({ bLanzar, bRecoger7 }, 2, 52)
	fila(bAlc, 5, 40)
	fila({ bTam }, 1, 44)
	fila({ bTodas }, 1, 40)
	fila({ info }, 1, 36)
	local cartas = {}
	for _, f in ipairs(fotos) do table.insert(cartas, f.carta) end
	fila(cartas, 3, 110)
	for i, b in ipairs(bAlc) do
		estilo(b, ALCANCES[i] == alcance and MARINO or CLARO, ALCANCES[i] == alcance and BLANCO or TEXTO)
	end
	return y
end)
local function refrescar()
	if menu.Visible and pestana == idRobots then acomodar() end
end
local function borrarFoto(f)
	if enVisor == f then cerrarFoto() end
	local i = table.find(fotos, f)
	if not i then return end
	table.remove(fotos, i)
	ya[f.m] = nil
	f.carta:Destroy()
	refrescar()
end
---------------- FOTOS ----------------
local function copiar(x)
	local antes = x.Archivable
	x.Archivable = true
	local c = x:Clone()
	x.Archivable = antes
	return c
end

local function tomarFoto(m, r)
	local c = copiar(m)
	if not c then return end
	for _, x in ipairs(c:GetDescendants()) do
		if x:IsA("LuaSourceContainer") or x:IsA("Sound") then
			x:Destroy()
		elseif x:IsA("BasePart") then
			x.Anchored = true
		end
	end
	local carta = btn(menu, UDim2.new(), UDim2.new(), "")
	carta.Visible, carta.BackgroundColor3 = false, CRE
	local v = nuevo("ViewportFrame", carta, UDim2.new(), UDim2.fromScale(1, 1))
	v.BackgroundTransparency, v.ZIndex = 1, 61
	v.Ambient, v.LightColor = Color3.fromRGB(190, 190, 190), Color3.new(1, 1, 1)
	local mundo = Instance.new("WorldModel", v)
	c.Parent = mundo
	local lente = Instance.new("Camera", v)
	v.CurrentCamera, lente.FieldOfView = lente, 40
	local centroM, tam = c:GetBoundingBox()
	local cara = c:FindFirstChild("Head")
	local frente = (cara and cara.CFrame or centroM).LookVector
	local lejos = math.max(tam.X, tam.Y, tam.Z) * 1.6
	lente.CFrame = CFrame.lookAt(centroM.Position + frente * lejos, centroM.Position)
	local nombre = nuevo("TextLabel", v, UDim2.new(0, 0, 1, -18), UDim2.new(1, 0, 0, 18), m.Name)
	nombre.BackgroundTransparency, nombre.TextSize, nombre.ZIndex = 0.3, 11, 62
	local f = { carta = carta, vista = v, m = m }
	ya[m] = true
	table.insert(fotos, f)
	if #fotos > 30 then
		borrarFoto(fotos[1])
	end
	carta.Activated:Connect(function()
		cerrarFoto()
		enVisor, visor.Visible = f, true
		v.Parent = visor
	end)
	if r and r.sg.Parent then -- la tele del robot muestra su última foto
		r.sg:ClearAllChildren()
		local copia = v:Clone()
		copia.CurrentCamera = copia:FindFirstChildOfClass("Camera")
		copia.BackgroundTransparency, copia.BackgroundColor3 = 0, CRE
		copia.Parent = r.sg
	end
	refrescar()
end
bUna.Activated:Connect(function() if enVisor then borrarFoto(enVisor) end end)
bTodas.Activated:Connect(function()
	for i = #fotos, 1, -1 do borrarFoto(fotos[i]) end
	info.Text = "Fotos borradas."
end)

---------------- CUERPO DEL ROBOT ----------------
local function parte7(tam, color, forma, material)
	local p = Instance.new("Part")
	if forma then p.Shape = forma end
	p.Size, p.Color, p.Material = tam, color, material or Enum.Material.SmoothPlastic
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.Parent = carpeta
	return p
end

local function pintar(r)
	local heroe = r.heroe > 0.5
	local e = math.max(r.esc * r.crece, 0.02)
	local base = CFrame.lookAt(r.pos, r.pos + r.mira)
	local cintura = CFrame.new(0, 1.5 * e, 0)
	local venia = cintura * CFrame.Angles(-r.venia, 0, 0) * cintura:Inverse()
	for i, d in ipairs(r.piezas) do
		local off = d.off
		if d.tipo == "puno" or d.tipo == "antebrazo" then
			local puno = base * CFrame.new(Vector3.new(1.25, 0.35, -1.25) * e)
			local parte = r.partes[i]
			parte.Transparency = heroe and 0 or 1
			if d.tipo == "puno" then
				r.cfs[i] = puno
				parte.Size = d.tam * e
			else
				local hombro = (base * venia * CFrame.new(Vector3.new(1, 3.05 - 0.9 * r.agacho, 0) * e)).Position
				r.cfs[i] = CFrame.lookAt((hombro + puno.Position) / 2, puno.Position)
				parte.Size = Vector3.new(0.35 * e, 0.35 * e, (puno.Position - hombro).Magnitude)
			end
			continue
		end
		if d.tipo == "brazoD" then r.partes[i].Transparency = heroe and 1 or 0 end
		-- la rueda izquierda se va atrás: queda la rodilla en el suelo
		if d.tipo == "rueda" and off.Position.X < 0 then off += Vector3.new(0, -0.3, 1.1) * r.heroe end
		if d.tipo == "puerta" then
			off = CFrame.new(0, 1.8, -0.76) * CFrame.Angles(-r.puerta * 1.9, 0, 0) * CFrame.new(0, 0.55, 0)
		end
		local brazo = d.tipo == "brazoD" or d.tipo == "brazoI"
		if brazo then -- giran desde el hombro
			local hombro = CFrame.new(d.tipo == "brazoD" and 1 or -1, 3.05, 0)
			local giro = d.tipo == "brazoD" and r.agacho * 0.5 + r.brazos * 2.8 or -r.agacho * 1.1 + r.brazos * 2.8
			off = hombro * CFrame.Angles(giro, 0, 0) * hombro:Inverse() * off
		end
		if d.tipo and d.tipo ~= "rueda" then off = CFrame.new(0, -0.9 * r.agacho, 0) * off end
		off = off.Rotation + off.Position * e
		if d.tipo == "rueda" then
			r.cfs[i] = base * off * CFrame.Angles(r.rueda, 0, 0)
		elseif d.tipo then
			r.cfs[i] = base * venia * off
		else
			r.cfs[i] = base * off
		end
		if r.ultimo ~= e then r.partes[i].Size = d.tam * e end
	end
	r.ultimo = e
	workspace:BulkMoveTo(r.partes, r.cfs, Enum.BulkMoveMode.FireCFrameChanged)
end

local function crearRobot(pos, mira, esc)
	local r = { piezas = {}, partes = {}, cfs = {}, pos = pos, mira = mira, esc = esc, crece = 0.05, rueda = 0, venia = 0, puerta = 0, agacho = 0, brazos = 0, heroe = 0 }
	local function pz(tam, color, off, forma, tipo)
		local p = parte7(tam, color, forma)
		table.insert(r.piezas, { off = off, tipo = tipo, tam = tam })
		table.insert(r.partes, p)
		return p
	end
	local CIL, BOLA = Enum.PartType.Cylinder, Enum.PartType.Ball
	local vert = CFrame.Angles(0, 0, math.rad(90))
	pz(Vector3.new(0.75, 0.65, 0.75), CRE, CFrame.new(), nil, "puno").Transparency = 1
	pz(Vector3.new(0.35, 0.35, 1.5), GRI, CFrame.new(), nil, "antebrazo").Transparency = 1
	for _, x in ipairs({ -1, 1 }) do -- ruedas gruesas con tapa
		pz(Vector3.new(0.6, 1.5, 1.5), NEG, CFrame.new(x, 0.75, 0), CIL, "rueda")
		pz(Vector3.new(0.66, 0.8, 0.8), CRE, CFrame.new(x, 0.75, 0), CIL, "rueda")
		pz(Vector3.new(0.7, 0.9, 0.15), GRI, CFrame.new(x, 0.75, 0), nil, "rueda")
	end
	pz(Vector3.new(1.6, 0.25, 0.25), GRI, CFrame.new(0, 0.75, 0), CIL)
	pz(Vector3.new(0.9, 0.9, 0.9), GRI, CFrame.new(0, 1.15, 0), BOLA)
	pz(Vector3.new(1.7, 1.6, 1.6), CRE, CFrame.new(0, 2.35, 0) * vert, CIL, "torso")
	pz(Vector3.new(0.18, 1.75, 1.75), NEG, CFrame.new(0, 1.6, 0) * vert, CIL, "torso")
	pz(Vector3.new(0.18, 1.75, 1.75), NEG, CFrame.new(0, 3.2, 0) * vert, CIL, "torso")
	pz(Vector3.new(0.6, 0.6, 0.6), GRI, CFrame.new(0, 3.45, 0), BOLA, "torso")
	pz(Vector3.new(1, 1, 0.05), NEG, CFrame.new(0, 2.35, -0.78), nil, "torso") -- hueco de la barriga
	pz(Vector3.new(1.1, 1.1, 0.1), GRI, CFrame.new(0, 2.35, -0.83), nil, "puerta")
	for _, x in ipairs({ -1, 1 }) do
		local brazo = x == 1 and "brazoD" or "brazoI"
		pz(Vector3.new(0.65, 0.65, 0.65), NEG, CFrame.new(x * 1, 3.05, 0), BOLA, brazo)
		pz(Vector3.new(0.22, 0.95, 0.22), GRI, CFrame.new(x * 1.2, 2.55, 0) * CFrame.Angles(0, 0, x * 0.3), nil, brazo)
		pz(Vector3.new(0.35, 0.35, 0.35), NEG, CFrame.new(x * 1.33, 2.1, 0), BOLA, brazo)
		pz(Vector3.new(0.2, 0.8, 0.2), GRI, CFrame.new(x * 1.33, 1.7, -0.12) * CFrame.Angles(0.3, 0, 0), nil, brazo)
		pz(Vector3.new(0.5, 0.18, 0.18), CRE, CFrame.new(x * 1.33, 1.25, -0.25), nil, brazo)
		pz(Vector3.new(0.14, 0.4, 0.18), CRE, CFrame.new(x * 1.55, 1.05, -0.25), nil, brazo)
		pz(Vector3.new(0.14, 0.3, 0.18), CRE, CFrame.new(x * 1.15, 1.1, -0.25), nil, brazo)
		pz(Vector3.new(1.5, 1.9, 1.9), NEG, CFrame.new(x * 0.65, 4.4, 0), CIL, "torso") -- lados redondos
		pz(Vector3.new(0.08, 0.8, 0.08), NEG, CFrame.new(x * 0.45, 5.65, 0) * CFrame.Angles(0, 0, -x * 0.5), nil, "torso")
		pz(Vector3.new(0.28, 0.28, 0.28), CRE, CFrame.new(x * 0.65, 6, 0), BOLA, "torso")
		pz(Vector3.new(0.45, 0.16, 0.08), Color3.fromRGB(255, 220, 90), CFrame.new(x * 0.5, 5.15, -0.82), nil, "torso").Material = Enum.Material.Neon
	end
	r.cabeza = pz(Vector3.new(1.6, 1.9, 1.5), NEG, CFrame.new(0, 4.4, 0), nil, "torso")
	pz(Vector3.new(2.4, 0.15, 0.4), CRE, CFrame.new(0, 5.35, -0.75), nil, "torso") -- visera
	local tv = pz(Vector3.new(2, 1.4, 0.05), GRI, CFrame.new(0, 4.3, -0.98), nil, "torso")
	local sg = Instance.new("SurfaceGui")
	sg.Name, sg.ResetOnSpawn, sg.Adornee, sg.Face = "TeleRobot", false, tv, Enum.NormalId.Front
	sg.SizingMode, sg.CanvasSize, sg.LightInfluence = Enum.SurfaceGuiSizingMode.FixedSize, Vector2.new(280, 200), 0
	sg.Parent = jugador.PlayerGui
	r.sg = sg
	table.insert(robots, r)
	pintar(r)
	return r
end

---------------- ANIMACIONES ----------------
local function animar(dur, mio, f)
	local t = 0
	while t < dur do
		local dt = RunService.Heartbeat:Wait()
		if mio ~= turno then return false end
		t += dt
		local a = math.min(t / dur, 1)
		f(a * a * (3 - 2 * a), a)
	end
	return mio == turno
end

local function suelo(p)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances, params.RespectCanCollide = { carpeta, jugador.Character }, true
	local g = workspace:Raycast(p + UP * 5, -UP * 80, params)
	return g and Vector3.new(p.X, g.Position.Y, p.Z) or p
end

local function plano(v, porDefecto)
	v *= Vector3.new(1, 0, 1)
	return v.Magnitude > 0.1 and v.Unit or porDefecto
end

local function rodar(r, meta, dur, mio, salto)
	local desde, antes = r.pos, r.pos
	r.mira = plano(meta - desde, r.mira)
	return animar(dur, mio, function(a)
		r.pos = desde:Lerp(meta, a) + UP * math.sin(a * math.pi) * (salto or 0)
		r.rueda -= (r.pos - antes).Magnitude / 0.7
		antes = r.pos
		pintar(r)
	end)
end

local function puerta(r, meta, mio)
	local desde = r.puerta
	return animar(0.4, mio, function(a)
		r.puerta = desde + (meta - desde) * a
		pintar(r)
	end)
end

local function barriga(r)
	return (CFrame.lookAt(r.pos, r.pos + r.mira) * CFrame.new(0, 1.6 * r.esc, -0.2 * r.esc)).Position
end

local function limpiar()
	for _, r in ipairs(robots) do r.sg:Destroy() end
	table.clear(robots)
	if carpeta then carpeta:Destroy() carpeta = nil end
	estado = "libre"
end

local function particulas(puntos, tam, colores, empuje, sube, dur, mio)
	local lista = {}
	for i, p in ipairs(puntos) do
		local c = parte7(Vector3.one * tam, colores[i % #colores + 1], Enum.PartType.Ball, i % 3 == 0 and Enum.Material.Neon or nil)
		c.Position = p
		local v = Vector3.new(math.random() - 0.5, math.random() * 0.4, math.random() - 0.5).Unit * empuje * (0.4 + math.random())
		lista[i] = { c = c, p = p, v = v }
	end
	animar(dur, mio, function(_, a)
		for _, x in ipairs(lista) do
			x.c.Position = x.p + x.v * (1 - (1 - a) ^ 2) + UP * sube * a * a
			x.c.Size, x.c.Transparency = Vector3.one * tam * (1 - 0.7 * a), a * a
		end
	end)
	for _, x in ipairs(lista) do x.c:Destroy() end
end

local function impacto(pos, e, mio)
	task.spawn(function()
		local onda = parte7(Vector3.new(0.3, 2, 2), Color3.fromRGB(255, 235, 170), Enum.PartType.Cylinder, Enum.Material.Neon)
		animar(0.6, mio, function(_, a)
			onda.Size = Vector3.new(0.3, 2 + 22 * a * e, 2 + 22 * a * e)
			onda.CFrame = CFrame.new(pos + UP * 0.2) * CFrame.Angles(0, 0, math.rad(90))
			onda.Transparency = 0.2 + 0.8 * a
		end)
		onda:Destroy()
	end)
	task.spawn(particulas, table.create(30, pos + UP * 0.3), 0.8 * e, { GRI, CRE }, 10 * e, 2 * e, 1, mio)
end

local function chispas(pos, tam)
	for _ = 1, 3 do
		local c = parte7(Vector3.one * tam, math.random() > 0.5 and Color3.fromRGB(255, 190, 70) or CRE, Enum.PartType.Ball, Enum.Material.Neon)
		c.Position = pos + Vector3.new(math.random() - 0.5, 0, math.random() - 0.5) * tam * 3
		game:GetService("TweenService"):Create(c, TweenInfo.new(0.45), { Position = c.Position - UP * tam * 5, Size = Vector3.one * 0.1, Transparency = 1 }):Play()
		task.delay(0.5, function() c:Destroy() end)
	end
end

local function cargar(r, dur, mio) -- tiembla y junta energía antes de moverse
	local base = r.pos
	local aro = parte7(Vector3.new(0.2, 1, 1), Color3.fromRGB(120, 210, 255), Enum.PartType.Cylinder, Enum.Material.Neon)
	local bien = animar(dur, mio, function(_, a)
		r.pos = base + Vector3.new(math.random() - 0.5, 0, math.random() - 0.5) * 0.25 * a * r.esc
		r.agacho = a
		pintar(r)
		local d = (9 - 7 * ((a * 3) % 1)) * r.esc
		aro.Size = Vector3.new(0.2, d, d)
		aro.CFrame = CFrame.new(base + UP * 0.3) * CFrame.Angles(0, 0, math.rad(90))
		aro.Transparency = 0.3 + 0.5 * ((a * 3) % 1)
	end)
	aro:Destroy()
	r.pos, r.agacho = base, 0
	return bien
end


local function grietas(pos, e)
	for i = 1, 9 do
		local largo = (3 + math.random() * 4) * e
		local g = parte7(Vector3.new(0.25 * e, 0.08, largo), NEG)
		g.CFrame = CFrame.new(pos + UP * 0.08) * CFrame.Angles(0, i / 9 * math.pi * 2 + math.random() * 0.4, 0) * CFrame.new(0, 0, -largo / 2)
		game:GetService("TweenService"):Create(g, TweenInfo.new(1, Enum.EasingStyle.Linear, Enum.EasingDirection.In, 0, false, 2), { Transparency = 1 }):Play()
		task.delay(3.1, function() g:Destroy() end)
	end
end

local function heroico(r, mio, espera)
	grietas(r.pos, r.esc)
	if not animar(0.15, mio, function(a)
		r.agacho, r.venia, r.heroe, r.brazos = a, 0.7 * a, a, 0
		pintar(r)
	end) then return false end
	if not animar(espera, mio, function() pintar(r) end) then return false end
	return animar(0.6, mio, function(a)
		r.agacho, r.venia, r.heroe = 1 - a, 0.7 * (1 - a), 1 - a
		pintar(r)
	end)
end

local function saltar(r, desde, meta, mio) -- cae desde lo alto y aterriza como héroe
	r.pos, r.crece = desde, 1
	r.mira = plano(yo() and (yo().Position - meta) or r.mira, r.mira)
	local frente, humo = r.mira, 0
	if not cargar(r, 0.8, mio) then return false end
	impacto(desde, r.esc * 0.6, mio)
	if not animar(math.clamp((desde - meta).Magnitude / 60, 1.4, 3), mio, function(_, a)
		-- sube, da una voltereta en el aire y cae de golpe
		r.pos = desde:Lerp(meta, a * a) + UP * math.sin(a * math.pi) * 14 * r.esc
		r.mira = CFrame.Angles(0, (1 - (1 - a) ^ 3) * math.pi * 4, 0):VectorToWorldSpace(frente)
		r.brazos, r.venia = math.sin(a * math.pi), -0.35 * math.sin(a * math.pi)
		pintar(r)
		humo += 1
		if humo % 3 == 0 and a < 0.9 then chispas(r.pos, 0.5 * r.esc) end
	end) then return false end
	r.mira, r.brazos, r.venia = frente, 0, 0
	impacto(meta, r.esc, mio)
	return heroico(r, mio, 1.4)
end

local function explotar(r, mio) -- se deshace en partículas
	local puntos = {}
	for _, p in ipairs(r.partes) do
		for _ = 1, 3 do
			table.insert(puntos, p.Position + Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * r.esc)
		end
	end
	r.sg.Enabled = false
	for _, p in ipairs(r.partes) do p.Transparency = 1 end
	particulas(puntos, 0.35 * r.esc, { CRE, GRI, Color3.fromRGB(255, 210, 60) }, 5 * r.esc, 9 * r.esc, 2.2, mio)
end

---------------- RECOGER: 4, 3, 2, 1 ----------------
local function recoger()
	if estado == "recogiendo" or #robots == 0 then return end
	turno += 1
	local mio = turno
	estado = "recogiendo"
	info.Text = "Recogiendo robots..."
	task.spawn(function()
		local letrero = Instance.new("BillboardGui")
		letrero.Size, letrero.AlwaysOnTop, letrero.ResetOnSpawn = UDim2.fromOffset(60, 60), true, false
		local numero = nuevo("TextLabel", letrero, UDim2.new(), UDim2.fromScale(1, 1), "")
		numero.BackgroundTransparency, numero.TextSize = 0.3, 40
		letrero.Parent = jugador.PlayerGui
		table.insert(extras, letrero)
		for _, r in ipairs(robots) do r.crece, r.venia, r.puerta = 1, 0, 0 pintar(r) end
		for i = #robots, 2, -1 do
			local hijo, padre = robots[i], robots[i - 1]
			numero.Text, letrero.Adornee = tostring(i), padre.cabeza
			letrero.StudsOffsetWorldSpace = UP * 3 * padre.esc
			padre.mira = plano(hijo.pos - padre.pos, padre.mira)
			if not puerta(padre, 1, mio) then return end
			local cadena = {}
			for n = 1, 12 do cadena[n] = parte7(Vector3.one * 0.35 * padre.esc, GRI, Enum.PartType.Ball, Enum.Material.Metal) end
			local desde, meta, crece = hijo.pos, barriga(padre), hijo.crece
			local bien = animar(math.clamp((meta - desde).Magnitude / 45, 0.8, 2), mio, function(a)
				hijo.pos = desde:Lerp(meta, a)
				hijo.crece = crece * (1 - 0.95 * a ^ 3)
				hijo.mira = plano(meta - desde, hijo.mira)
				pintar(hijo)
				local origen = barriga(padre)
				for n, c in ipairs(cadena) do c.Position = origen:Lerp(barriga(hijo), n / 13) end
			end)
			for _, c in ipairs(cadena) do c:Destroy() end
			if not bien then return end
			hijo.sg:Destroy()
			for _, p in ipairs(hijo.partes) do p:Destroy() end
			table.remove(robots, i)
			if not puerta(padre, 0, mio) then return end
		end
		local madre, raizYo = robots[1], yo()
		numero.Text, letrero.Adornee = "1", madre.cabeza
		if raizYo then
			local frente = plano(raizYo.CFrame.LookVector, Vector3.zAxis)
			local meta = suelo(raizYo.Position + frente * (5 + 3 * madre.esc))
			local lejos = (meta - madre.pos).Magnitude
			if not rodar(madre, meta, math.clamp(lejos / 60, 0.8, 2.5), mio, lejos > 100 and 30 or 0) then return end
			madre.mira = -frente
		end
		letrero.Enabled = false
		for _ = 1, 2 do -- la venia
			if not animar(0.6, mio, function(_, a)
				madre.venia = math.sin(a * math.pi) * 0.8
				pintar(madre)
			end) then return end
		end
		task.wait(0.4)
		if mio ~= turno then return end
		explotar(madre, mio)
		if mio ~= turno then return end
		letrero:Destroy()
		limpiar()
		info.Text = "Listo. Fotos guardadas: " .. #fotos
	end)
end

---------------- LANZAR Y FOTOGRAFIAR ----------------
local function escanear(centroE)
	local lista, visto = {}, {}
	local function anotar(m)
		if not m or not m:IsA("Model") or visto[m] or m == jugador.Character or m == workspace then return end
		if m:FindFirstAncestor("Repeticion") or m.Name == "Satelite" or m.Name == "CamaraCine" then return end
		visto[m] = true
		if ya[m] then return end
		local d = (m:GetPivot().Position - centroE).Magnitude
		if d <= alcance then table.insert(lista, { m = m, d = d }) end
	end
	for _, h in ipairs(opt.humanos()) do anotar(h.Parent) end
	for _, x in ipairs(workspace:GetDescendants()) do -- personajes sin Humanoid
		if x:IsA("AnimationController") then
			anotar(x.Parent)
		elseif x.Name == "Head" and x:IsA("BasePart") then
			anotar(x.Parent)
		end
	end
	table.sort(lista, function(a, b) return a.d < b.d end)
	return lista
end

local function lanzar()
	local raizYo = yo()
	if estado ~= "libre" or not raizYo then return end
	turno += 1
	local mio = turno
	estado = "trabajando"
	carpeta = Instance.new("Folder")
	carpeta.Name = "Repeticion"
	carpeta.Parent = workspace
	menu.Visible = false
	task.spawn(function()
		local frente = plano(raizYo.CFrame.LookVector, Vector3.zAxis)
		local esc = TAM[iTam][2] / 5.95
		local meta = suelo(raizYo.Position + frente * (8 + 4 * esc))
		local boca, irse = opt.api.lanzadera(extra.compuerta and extra.compuerta(), meta + UP * (22 + 8 * esc), math.clamp(esc * 1.6, 2, 7))
		if mio ~= turno then irse() return end
		local madre = crearRobot(boca, -frente, esc)
		if not animar(0.5, mio, function(a) madre.crece = a pintar(madre) end) then irse() return end
		task.delay(1.2, irse)
		if not saltar(madre, boca, meta, mio) then return end
		for i, f in ipairs({ 0.75, 0.58, 0.45 }) do -- cada uno sale de la barriga del anterior
			local padre = robots[i]
			if not cargar(padre, 0.45, mio) then return end
			if not puerta(padre, 1, mio) then return end
			local flash = parte7(Vector3.one, Color3.fromRGB(255, 240, 180), Enum.PartType.Ball, Enum.Material.Neon)
			flash.Position = barriga(padre)
			game:GetService("TweenService"):Create(flash, TweenInfo.new(0.4), { Size = Vector3.one * 4 * padre.esc, Transparency = 1 }):Play()
			task.delay(0.45, function() flash:Destroy() end)
			local hijo = crearRobot(barriga(padre), padre.mira, esc * f)
			local lado = CFrame.Angles(0, 0.6, 0):VectorToWorldSpace(padre.mira)
			local meta = suelo(padre.pos + lado * (3 + 2.5 * padre.esc))
			local desde = hijo.pos
			local mirada, paso = hijo.mira, 0
			if not animar(1.15, mio, function(a)
				hijo.pos = desde:Lerp(meta, a) + UP * math.sin(a * math.pi) * 6 * esc
				hijo.crece = 0.05 + 0.95 * a
				hijo.mira = CFrame.Angles(0, a * math.pi * 2, 0):VectorToWorldSpace(mirada)
				hijo.brazos = math.sin(a * math.pi)
				pintar(hijo)
				paso += 1
				if paso % 4 == 0 then chispas(hijo.pos, 0.35 * hijo.esc) end
			end) then return end
			hijo.mira = mirada
			impacto(meta, hijo.esc * 0.6, mio)
			if not heroico(hijo, mio, 0.5) then return end
			if not puerta(padre, 0, mio) then return end
		end
		local lista = escanear(raizYo.Position)
		if #lista > 30 then
			for n = #lista, 31, -1 do lista[n] = nil end
		end
		local total, hechas, siguiente, libres = #lista, 0, 0, 0
		info.Text = "Encontrados: " .. total
		for _, r in ipairs(robots) do
			task.spawn(function()
				while mio == turno do
					siguiente += 1
					local objetivoFoto = lista[siguiente]
					if not objetivoFoto then break end
					local m = objetivoFoto.m
					if m.Parent then
						local cf = m:GetPivot()
						local meta = suelo(cf.Position + plano(cf.LookVector, Vector3.zAxis) * (5 + 2 * r.esc))
						local lejos = (meta - r.pos).Magnitude
						if lejos > 150 then r.pos = meta + plano(r.pos - meta, Vector3.zAxis) * 20 end
						if not rodar(r, meta, math.clamp(lejos / 50, 0.4, 2.5), mio) then return end
						r.mira = plano(cf.Position - r.pos, r.mira)
						pintar(r)
						if m.Parent then
							local flash = parte7(Vector3.one * r.esc, Color3.new(1, 1, 1), Enum.PartType.Ball, Enum.Material.Neon)
							flash.Position = r.cabeza.Position + r.mira * 1.5 * r.esc
							if not animar(0.3, mio, function(a)
								flash.Size = Vector3.one * (0.5 + 3 * a) * r.esc
								flash.Transparency = a
							end) then return end
							flash:Destroy()
							if m.Parent then tomarFoto(m, r) end
						end
					end
					hechas += 1
					info.Text = "Fotografiados: " .. hechas .. " de " .. total
					if not animar(0.5, mio, function() end) then return end
				end
				libres += 1
				if libres == 4 and mio == turno then recoger() end
			end)
		end
	end)
end

local function apagarRobots()
	turno += 1
	for _, x in ipairs(extras) do x:Destroy() end
	table.clear(extras)
	limpiar()
end

bLanzar.Activated:Connect(lanzar)
bRecoger7.Activated:Connect(function()
	if estado == "trabajando" then menu.Visible = false end
	recoger()
end)
for i, b in ipairs(bAlc) do
	b.Activated:Connect(function()
		alcance = ALCANCES[i]
		acomodar()
	end)
end
bTam.Activated:Connect(function()
	iTam = iTam % #TAM + 1
	bTam.Text = "Tamaño: " .. TAM[iTam][1]
end)
jugador.CharacterAdded:Connect(apagarRobots)
gui.Destroying:Connect(apagarRobots)

---------------- EL CHAT SE QUEDA (solo se limpia al ver videos y fotos) ----------------
local ocultarTodo = ocultarRoblox
ocultarRoblox = function()
	if enVivo == 99 then ocultarTodo() return end
	mostrarRoblox()
	game:GetService("GuiService").TouchControlsEnabled = enVivo == nil
end
limpiarPantalla = function() mostrarRoblox() end
devolverPantalla = function()
	if enVivo == 99 then ocultarTodo() end
end

---------------- SI EL OBJETIVO SALE DEL JUEGO ----------------
local function soltarObjetivo()
	for n = 1, FIJAS do
		if camaras[n] and camaras[n].persigue then quitar(n) end
	end
	quitar(TOTAL)
	objetivo, jugadorObjetivo, marcando = nil, nil, false
	centro, frente = nil, nil
	if marca then marca:Destroy() marca = nil end
	ponerToma(0)
	ponerAim(false)
	bMarcar.Text = "Marcar objetivo"
end
local revisar = 0
local vigia = RunService.Heartbeat:Connect(function(dt)
	revisar += dt
	if revisar < 0.5 then return end
	revisar = 0
	if not objetivo then return end
	local seFue
	if jugadorObjetivo then
		seFue = jugadorObjetivo.Parent == nil
	else
		seFue = not objetivo:IsDescendantOf(workspace)
	end
	if seFue then soltarObjetivo() end
end)
gui.Destroying:Connect(function() vigia:Disconnect() end)

-- al morir: cerrar vistas, grabación y las cámaras que te seguían
function opt.api.normalidad()
	if viendo then cerrar() end
	if enVivo then cerrarVivo(false) end
	parar()
	marcando = false
	if jugadorObjetivo == jugador then
		soltarObjetivo()
	end
end

end)()
end)()
end
---------------- PARTE 8: CABINA DE MONITOREO DEL SATÉLITE ----------------
;(function()
local api = opt.api
local UP = Vector3.yAxis
local NEG, CRE, GRI = Color3.fromRGB(22, 22, 24), Color3.fromRGB(222, 212, 190), Color3.fromRGB(80, 78, 74)
local cuarto, cuerpo, humano, raizReal, anclado, conexion, sg, cohete
local mirando, aterrizando, ocupado = false, false, false
local partes, vistas, actores = {}, {}, {}

---------------- BOTONES ----------------
local panel = nuevo("Frame", gui, UDim2.new(), UDim2.fromScale(1, 1))
panel.BackgroundTransparency, panel.Visible = 1, false
local function boton(x, texto)
	local b = redondo(nuevo("TextButton", panel, UDim2.new(0.5, x, 0, 60), UDim2.fromOffset(100, 40), texto))
	b.BackgroundColor3 = NEG
	return b
end
local bSalir, bAmpliar = boton(-215, "Salir"), boton(-105, "Pantallas")
local bVer = boton(5, "Ver abajo")
panel.ZIndex = 40
local function boton2(x, texto)
	local b = boton(x, texto)
	b.Position = UDim2.new(0.5, x, 0, 140)
	return b
end
local bPiloto, bCohete = boton2(-215, "Modo piloto"), boton2(115, "Cohete")
local bLevantar = boton2(5, "Levantarse")
bLevantar.Visible = false
local sentado, animSentado = false, nil
local bJoyC = boton2(225, "Joy: AUTO")
local bArriba = redondo(nuevo("TextButton", panel, UDim2.new(1, -80, 1, -170), UDim2.fromOffset(55, 55), "▲"))
local bAbajo = redondo(nuevo("TextButton", panel, UDim2.new(1, -80, 1, -105), UDim2.fromOffset(55, 55), "▼"))
bArriba.Visible, bAbajo.Visible = false, false
local piloto, vuelo, camYaw, camPitch, dedoCam = false, 0, 0, -0.35, nil
local tapadas = {}
local puertas, garras = {}, {}
local satVuelo, centroVuelo, rotBase = nil, nil, nil
local incX, incZ, reloj2, chorros = 0, 0, 0, 0
local gamma = { on = false, listo = 0, reloj = 0, haz = nil, ocultas = {} }
local mensaje = nuevo("TextLabel", panel, UDim2.new(0.5, -170, 0, 106), UDim2.fromOffset(340, 28), "")
mensaje.BackgroundTransparency, mensaje.TextSize = 0.3, 13

local caja = nuevo("Frame", panel, UDim2.new(1, -208, 0, 100), UDim2.fromOffset(196, 190))
caja.BackgroundTransparency, caja.Visible = 1, false
local orden = Instance.new("UIGridLayout", caja)
orden.CellSize, orden.CellPadding = UDim2.fromOffset(95, 34), UDim2.fromOffset(5, 4)
orden.SortOrder = Enum.SortOrder.LayoutOrder
caja.AnchorPoint, caja.Position, caja.Size = Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -6), UDim2.fromOffset(395, 72)
local escalaCaja = Instance.new("UIScale", caja)
local function ajustar() escalaCaja.Scale = math.clamp(workspace.CurrentCamera.ViewportSize.X / 820, 0.6, 1.25) end
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(ajustar)
ajustar()
for i, b in ipairs({ bSalir, bPiloto, bCohete, bAmpliar, bVer, bJoyC, bLevantar }) do
	b.Parent, b.LayoutOrder = caja, i
	api.estilo(b)
	b.TextSize = 13
end
local bGamma = redondo(nuevo("TextButton", caja, UDim2.new(), UDim2.new(), "☢ Rayo gamma"))
api.estilo(bGamma)
bGamma.TextSize, bGamma.LayoutOrder, bGamma.Visible = 13, 3, false
do -- SECCIÓN PROPIA DEL RAYO GAMMA
	local sec = nuevo("Frame", panel, UDim2.new(0, 12, 0, 140), UDim2.fromOffset(150, 66))
	sec.BackgroundColor3, sec.BackgroundTransparency, sec.Visible = NEG, 0.25, false
	local t = nuevo("TextLabel", sec, UDim2.fromOffset(0, 2), UDim2.new(1, 0, 0, 20), "RAYO GAMMA")
	t.BackgroundTransparency, t.TextSize = 1, 12
	bGamma.Parent, bGamma.Position, bGamma.Size = sec, UDim2.fromOffset(6, 24), UDim2.new(1, -12, 0, 36)
	bGamma:GetPropertyChangedSignal("Visible"):Connect(function() sec.Visible = bGamma.Visible end)
end
local bCaja = redondo(nuevo("TextButton", panel, UDim2.new(1, -108, 0, 62), UDim2.fromOffset(96, 34), "☰ Cabina"))
api.estilo(bCaja)
bCaja.Activated:Connect(function() caja.Visible = not caja.Visible end)
mensaje.Position, mensaje.Size = UDim2.new(0.5, -150, 1, -34), UDim2.fromOffset(300, 24)

local rejilla = nuevo("Frame", gui, UDim2.new(), UDim2.fromScale(1, 1))
rejilla.Visible, rejilla.BackgroundColor3 = false, NEG
local grande = nuevo("Frame", gui, UDim2.fromScale(0.08, 0.18), UDim2.fromScale(0.84, 0.72))
grande.Visible, grande.BackgroundColor3 = false, NEG

local aviso = redondo(nuevo("TextButton", menu, UDim2.new(), UDim2.new(), "Cabina de monitoreo"))
api.estilo(aviso)
api.enSatelite(aviso)

---------------- CONSTRUCCIÓN ----------------
local function bloque(tam, cf, color, material, padre)
	local p = Instance.new("Part")
	p.Size, p.CFrame, p.Color, p.Material = tam, cf, color, material or Enum.Material.SmoothPlastic
	p.Anchored, p.CanTouch, p.CastShadow = true, false, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = padre or cuarto
	return p
end

local function cartel(p, cara, texto, color, alTocar)
	local s = Instance.new("SurfaceGui")
	s.Adornee, s.Face, s.ResetOnSpawn, s.LightInfluence = p, cara, false, 0
	s.SizingMode, s.CanvasSize = Enum.SurfaceGuiSizingMode.FixedSize, Vector2.new(200, 80)
	local t = nuevo(alTocar and "TextButton" or "TextLabel", s, UDim2.new(), UDim2.fromScale(1, 1), texto)
	if alTocar then t.Activated:Connect(alTocar) end
	t.BackgroundColor3, t.TextSize = color or NEG, 28
	t.TextWrapped = true
	s.Parent = jugador.PlayerGui
	table.insert(partes, s)
end

local function tocable(p, f)
	local c = Instance.new("ClickDetector")
	c.MaxActivationDistance, c.Parent = 40, p
	c.MouseClick:Connect(f)
end

local mover, aterrizar -- se definen abajo

local function levantar()
	if not sentado then return end
	sentado, bLevantar.Visible = false, false
	if animSentado then animSentado:Stop() end
	local raiz = cuerpo and cuerpo:FindFirstChild("HumanoidRootPart")
	if raiz then
		raiz.CFrame += Vector3.new(0, 1, 1.5)
		raiz.Anchored = false
	end
end

local function sentar(asiento)
	local raiz = cuerpo and cuerpo:FindFirstChild("HumanoidRootPart")
	if not raiz or sentado or piloto then return end
	sentado, bLevantar.Visible = true, true
	raiz.Anchored = true
	raiz.CFrame = CFrame.new(asiento.Position + Vector3.new(0, 1.7, 0))
	pcall(function()
		local anim = jugador.Character.Animate.sit:FindFirstChildOfClass("Animation")
		animSentado = humano:FindFirstChildOfClass("Animator"):LoadAnimation(anim)
		animSentado:Play()
	end)
end

local function construir(c)
	local function en(x, y, z) return CFrame.new(c + Vector3.new(x, y, z)) end
	bloque(Vector3.new(24, 1, 24), en(0, -5, 0), GRI, Enum.Material.DiamondPlate)
	bloque(Vector3.new(24, 1, 24), en(0, 7, 0), NEG)
	for x = -6, 6, 12 do bloque(Vector3.new(1, 0.2, 18), en(x, 6.4, 0), CRE, Enum.Material.Neon) end
	-- pared de pantallas (frente) y pared trasera
	bloque(Vector3.new(24, 11, 1), en(0, 1, -12), NEG)
	local TINTA, PLOMO = Color3.fromRGB(18, 18, 18), Color3.fromRGB(110, 106, 96)
	table.clear(puertas)
	table.clear(garras)
	for _, lado in ipairs({ -1, 1 }) do
		bloque(Vector3.new(8, 11, 1), en(lado * 8, 1, 12), CRE)
		local hoja = bloque(Vector3.new(4, 8, 0.6), en(lado * 2, -0.5, 12), PLOMO, Enum.Material.Metal)
		table.insert(puertas, { p = hoja, off = Vector3.new(lado * 4, 0, 0) })
		local franja = bloque(Vector3.new(0.3, 7.6, 0.7), en(lado * 0.3, -0.5, 12), CRE)
		table.insert(puertas, { p = franja, off = Vector3.new(lado * 4, 0, 0) })
		bloque(Vector3.new(1, 9, 7), en(lado * 5.5, -0.5, 16), TINTA, Enum.Material.Metal)
		-- garras: brazo, mordaza y dos uñas a dos alturas
		for _, y in ipairs({ -2.6, 0.8 }) do
			local piezasGarra = {
				bloque(Vector3.new(3, 0.4, 0.4), en(lado * 3.7, y, 15), PLOMO, Enum.Material.Metal),
				bloque(Vector3.new(0.5, 0.7, 2.4), en(lado * 1.95, y, 15), CRE, Enum.Material.Metal),
				bloque(Vector3.new(0.9, 0.5, 0.35), en(lado * 1.35, y, 13.9), TINTA, Enum.Material.Metal),
				bloque(Vector3.new(0.9, 0.5, 0.35), en(lado * 1.35, y, 16.1), TINTA, Enum.Material.Metal),
			}
			for _, p in ipairs(piezasGarra) do
				p.CanCollide = false
				table.insert(garras, { p = p, off = Vector3.new(lado * 2, 0, 0) })
			end
		end
	end
	bloque(Vector3.new(8, 3, 1), en(0, 5, 12), CRE)
	bloque(Vector3.new(12, 1, 7), en(0, -5, 16), GRI, Enum.Material.DiamondPlate)
	bloque(Vector3.new(12, 1, 7), en(0, 4.5, 16), TINTA, Enum.Material.Metal)
	bloque(Vector3.new(10, 9, 0.5), en(0, -0.5, 19.6), TINTA).Transparency = 1 -- para no caerte
	-- ventanas a los lados
	for _, x in ipairs({ -12, 12 }) do
		bloque(Vector3.new(1, 2.5, 24), en(x, -3.25, 0), CRE)
		bloque(Vector3.new(1, 2, 24), en(x, 5.5, 0), CRE)
		for _, z in ipairs({ -11.5, -4, 4, 11.5 }) do bloque(Vector3.new(1, 6.5, 1), en(x, 1.25, z), NEG) end
		local vidrio = bloque(Vector3.new(0.2, 6.5, 23), en(x, 1.25, 0), Color3.fromRGB(180, 220, 255), Enum.Material.Glass)
		vidrio.Transparency = 0.9
	end
	local pantalla = bloque(Vector3.new(15, 8.5, 0.2), CFrame.lookAt(c + Vector3.new(0, 1.4, -11.3), c + Vector3.new(0, 1.4, 0)), NEG)
	sg = Instance.new("SurfaceGui")
	sg.Adornee, sg.Face, sg.ResetOnSpawn, sg.LightInfluence = pantalla, Enum.NormalId.Front, false, 0
	sg.SizingMode, sg.CanvasSize = Enum.SurfaceGuiSizingMode.FixedSize, Vector2.new(750, 425)
	sg.Parent = jugador.PlayerGui
	table.insert(partes, sg)
	rejilla.Parent, rejilla.Visible = sg, true
	tocable(pantalla, function() bAmpliar.Text = "Cerrar"; rejilla.Parent = grande; grande.Visible = true end)

	-- mando de control con teclado: solo dos teclas funcionan
	bloque(Vector3.new(11, 2.6, 4), en(0, -3.2, -7), CRE)
	bloque(Vector3.new(11.4, 0.3, 4.4), en(0, -1.75, -7), NEG)
	for fx = -4, 4 do
		for fz = 0, 1 do bloque(Vector3.new(0.6, 0.2, 0.5), en(fx * 0.75, -1.5, -8.3 + fz * 0.7), GRI) end
	end
	local function flecha(x, z, texto, dx, dz)
		local tecla = bloque(Vector3.new(1.7, 0.6, 1.1), en(x, -1.35, z), CRE)
		cartel(tecla, Enum.NormalId.Top, texto, NEG, function() mover(dx, dz) end)
	end
	flecha(0, -6.6, "↑", 0, -1)
	flecha(0, -5.4, "↓", 0, 1)
	flecha(-1.9, -5.4, "←", -1, 0)
	flecha(1.9, -5.4, "→", 1, 0)

	-- botón de aterrizaje
	bloque(Vector3.new(2, 2.4, 2), en(8.5, -3.3, -7), NEG)
	local rojo = bloque(Vector3.new(1.6, 0.8, 1.6), en(8.5, -1.7, -7), Color3.fromRGB(220, 40, 40), Enum.Material.Neon)
	cartel(rojo, Enum.NormalId.Top, "ATERRIZAR", Color3.fromRGB(150, 25, 25), function() aterrizar() end)
	-- las dos sillas: tócalas para sentarte
	for _, x in ipairs({ -3, 3 }) do
		local asiento = bloque(Vector3.new(2, 0.5, 2), en(x, -3.2, -2), NEG)
		local respaldo = bloque(Vector3.new(2, 2.6, 0.5), en(x, -1.8, -0.9), CRE)
		bloque(Vector3.new(0.5, 1.3, 0.5), en(x, -4, -2), GRI)
		tocable(asiento, function() sentar(asiento) end)
		tocable(respaldo, function() sentar(asiento) end)
	end
end

---------------- QUE EL SATÉLITE NO ATRAVIESE LA CABINA ----------------
local function destapar()
	for p in pairs(tapadas) do p.LocalTransparencyModifier = 0 end
	table.clear(tapadas)
end

-- oculta (solo mientras estás dentro) las piezas que se meten en el cuarto
local function tapar(sat, centro)
	destapar()
	for _, p in ipairs(sat:GetDescendants()) do
		if p:IsA("BasePart") then
			local cf, t = p.CFrame, p.Size
			local mitad = (cf.RightVector:Abs() * t.X + cf.UpVector:Abs() * t.Y + cf.LookVector:Abs() * t.Z) / 2
			local d = (cf.Position - centro - Vector3.new(0, 1, 3.5)):Abs()
			if d.X < mitad.X + 12.5 and d.Y < mitad.Y + 6.5 and d.Z < mitad.Z + 16 then
				p.LocalTransparencyModifier = 1
				tapadas[p] = true
			end
		end
	end
end

local function ocultarCuarto(si)
	if not cuarto then return end
	for _, p in ipairs(cuarto:GetDescendants()) do
		if p:IsA("BasePart") then p.LocalTransparencyModifier = si and 1 or 0 end
	end
	for _, g in ipairs(partes) do g.Enabled = not si end
end

local function posarSatelite() -- el satélite vuelve a quedar derecho
	if satVuelo and satVuelo.Parent then satVuelo:PivotTo(CFrame.new(centroVuelo) * rotBase) end
	satVuelo = nil
end

---------------- RAYO GAMMA ----------------
local function chorro(pos, tam)
	local p = bloque(Vector3.one * tam, CFrame.new(pos), math.random() > 0.5 and Color3.fromRGB(255, 170, 60) or Color3.fromRGB(230, 222, 200), Enum.Material.Neon, workspace)
	p.Shape, p.CanCollide, p.CanQuery, p.Transparency = Enum.PartType.Ball, false, false, 0.2
	game:GetService("TweenService"):Create(p, TweenInfo.new(0.45), { Position = pos - UP * tam * 6, Transparency = 1, Size = Vector3.one * tam * 0.2 }):Play()
	task.delay(0.5, function() p:Destroy() end)
end

local function apagarGamma()
	gamma.on, gamma.listo = false, 0
	bGamma.Text = "☢ Rayo gamma"
	if gamma.haz then gamma.haz:Destroy() gamma.haz = nil end
	if gamma.nave then gamma.nave:Destroy() gamma.nave = nil end
	gamma.camino = {}
	for p in pairs(gamma.ocultas) do -- lo solo ocultado vuelve a verse
		if p.Parent then p.LocalTransparencyModifier = 0 end
	end
	table.clear(gamma.ocultas)
end

local function esPersonaje(p)
	local m = p:FindFirstAncestorOfClass("Model")
	while m do
		if m:FindFirstChildOfClass("Humanoid") then return true end
		m = m:FindFirstAncestorOfClass("Model")
	end
	return false
end

-- todo es local: nadie más lo ve ni le afecta
local function juegoPropio()
	if RunService:IsStudio() then return true end
	if game.CreatorType == Enum.CreatorType.User then return jugador.UserId == game.CreatorId end
	local ok, rango = pcall(jugador.GetRankInGroup, jugador, game.CreatorId)
	return ok and rango == 255
end

---------------- CORTE LIMPIO DEL RAYO (todo local) ----------------
local Geometria = game:GetService("GeometryService")
local cola, cortando = {}, false
local FONDO = 60 -- qué tan hondo corta cada pasada

local function cortador(tam, cf, redondo)
	local c = Instance.new("Part")
	c.Anchored, c.CanCollide, c.CanQuery = true, false, false
	if redondo then c.Shape = Enum.PartType.Cylinder end
	c.Size, c.CFrame = tam, cf
	return c
end

local function cortarPieza(p, cortadores, chico)
	if not p.Parent then return end
	local solido = (p:IsA("Part") or p:IsA("WedgePart") or p:IsA("CornerWedgePart") or p:IsA("PartOperation"))
		and not p:FindFirstChildWhichIsA("DataModelMesh")
	-- mallas y demás no admiten corte: solo se borran si quedan dentro del círculo
	if not solido then return end
	-- Roblox solo deja cortar piezas creadas aquí: se cambia la original por una propia
	if not p:GetAttribute("cortable") then
		local antes = p.Archivable
		p.Archivable = true
		local n = p:Clone()
		p.Archivable = antes
		if not n then p:Destroy() return end
		n:ClearAllChildren()
		n:SetAttribute("cortable", true)
		n.Anchored, n.Parent = true, p.Parent
		p:Destroy()
		p = n
	end
	local bien, trozos = pcall(function()
		return Geometria:SubtractAsync(p, cortadores, { SplitApart = true })
	end)
	if not bien then
		warn("Rayo, no se pudo cortar " .. p.Name .. ": " .. tostring(trozos))
		return
	end
	for _, n in ipairs(trozos) do
		n.Anchored = true
		n:SetAttribute("cortable", true)
		n.Parent = p.Parent
	end
	p:Destroy()
end

local function trabajar() -- un corte a la vez, sin amontonar procesos
	if cortando then return end
	cortando = true
	task.spawn(function()
		while #cola > 0 do
			local t = table.remove(cola, 1)
			if t.lazo then
				gamma.limpiar(t)
				continue
			end
			local params = OverlapParams.new()
			params.FilterType, params.FilterDescendantsInstances = Enum.RaycastFilterType.Exclude, t.fuera
			local tocadas = {}
			for _, c in ipairs(t.cortadores) do
				local tam = c.Size
				if c.Shape == Enum.PartType.Cylinder then tam = Vector3.new(tam.X, tam.Y, tam.Z) end
				for _, p in ipairs(workspace:GetPartBoundsInBox(c.CFrame, tam, params)) do
					if not p:IsA("Terrain") and not esPersonaje(p) then tocadas[p] = true end
				end
			end
			for p in pairs(tocadas) do
				local bien, fallo = pcall(cortarPieza, p, t.cortadores, 0)
				if not bien then warn("Rayo: " .. tostring(fallo)) end
			end
			for _, c in ipairs(t.cortadores) do c:Destroy() end
			task.wait()
		end
		cortando = false
	end)
end

---------------- DESTROY ORGANIZADO: corte fino y círculo completo ----------------
gamma.ANCHO = 0.3 -- grosor de la ranura

local function rellenar(puntos, fuera) -- destruye todo lo que queda dentro del trazo cerrado
	local x0, x1, z0, z1, y = math.huge, -math.huge, math.huge, -math.huge, 0
	for _, q in ipairs(puntos) do
		x0, x1 = math.min(x0, q.X), math.max(x1, q.X)
		z0, z1 = math.min(z0, q.Z), math.max(z1, q.Z)
		y += q.Y / #puntos
	end
	local function dentro(x, z)
		local si = false
		for i, a in ipairs(puntos) do
			local b = puntos[i % #puntos + 1]
			if (a.Z > z) ~= (b.Z > z) and x < a.X + (z - a.Z) / (b.Z - a.Z) * (b.X - a.X) then si = not si end
		end
		return si
	end
	table.insert(cola, { fuera = fuera, lazo = { x0 = x0, x1 = x1, z0 = z0, z1 = z1, y = y, dentro = dentro } })
	-- Terrain: Roblox lo guarda en vóxeles de 4 studs, su borde no puede ser fino
	for z = z0 + 1, z1, 2 do
		for x = x0 + 1, x1, 2 do
			if dentro(x, z) then
				workspace.Terrain:FillBlock(CFrame.new(x, y - FONDO / 2 + 5, z), Vector3.new(2, FONDO, 2), Enum.Material.Air)
			end
		end
	end
end

function gamma.limpiar(t) -- borra las piezas que quedaron enteras dentro del lazo
	local l, m = t.lazo, 0.6
	local params = OverlapParams.new()
	params.FilterType, params.FilterDescendantsInstances = Enum.RaycastFilterType.Exclude, t.fuera
	local centro = CFrame.new((l.x0 + l.x1) / 2, l.y - FONDO / 2 + 5, (l.z0 + l.z1) / 2)
	for _, p in ipairs(workspace:GetPartBoundsInBox(centro, Vector3.new(l.x1 - l.x0, FONDO, l.z1 - l.z0), params)) do
		if not p:IsA("Terrain") and not esPersonaje(p) then
			local c, s = p.CFrame, p.Size / 2
			local r, u, v = c.RightVector * s.X, c.UpVector * s.Y, c.LookVector * s.Z
			local ex = math.abs(r.X) + math.abs(u.X) + math.abs(v.X)
			local ez = math.abs(r.Z) + math.abs(u.Z) + math.abs(v.Z)
			local q = p.Position
			if q.X - ex >= l.x0 - m and q.X + ex <= l.x1 + m and q.Z - ez >= l.z0 - m and q.Z + ez <= l.z1 + m
				and l.dentro(q.X, q.Z) then
				p:Destroy()
			end
		end
	end
end

local function cortarRayo(punto, _, fuera)
	gamma.camino = gamma.camino or {}
	local camino = gamma.camino
	local ultimo = camino[#camino]
	if ultimo then
		local largo = Vector3.new(punto.X - ultimo.X, 0, punto.Z - ultimo.Z)
		if largo.Magnitude < 1 then return end
		if largo.Magnitude < 40 then
			local medio = (ultimo + punto) / 2 - Vector3.new(0, FONDO / 2 - 5, 0)
			local c = cortador(Vector3.new(gamma.ANCHO, FONDO, largo.Magnitude + gamma.ANCHO), CFrame.lookAt(medio, medio + largo))
			table.insert(cola, { cortadores = { c }, fuera = fuera })
		else
			table.clear(camino)
		end
	end
	table.insert(camino, punto)
	-- ¿se cerró la figura?
	for i = #camino - 8, 1, -1 do
		if ((camino[i] - punto) * Vector3.new(1, 0, 1)).Magnitude <= 3 then
			local lazo = {}
			for n = i, #camino do table.insert(lazo, camino[n]) end
			local medio = (camino[i] + punto) / 2 - Vector3.new(0, FONDO / 2 - 5, 0)
			local v = (camino[i] - punto) * Vector3.new(1, 0, 1)
			if v.Magnitude > 0.05 then -- sella el hueco del cierre
				local c = cortador(Vector3.new(gamma.ANCHO, FONDO, v.Magnitude + 1), CFrame.lookAt(medio, medio + v))
				table.insert(cola, { cortadores = { c }, fuera = fuera })
			end
			rellenar(lazo, fuera)
			gamma.camino = {}
			break
		end
	end
	if #gamma.camino > 600 then table.remove(gamma.camino, 1) end
	trabajar()
end

---------------- NAVE CAPULLO ROBÓTICA ----------------
function gamma.capullo(pos, esc)
	local m = Instance.new("Model")
	local TINTA, PLOMO = Color3.fromRGB(18, 18, 18), Color3.fromRGB(110, 106, 96)
	local function pz(tam, off, color, material, ovalo)
		local p = bloque(tam * esc, CFrame.new(pos) * CFrame.new(off.Position * esc) * off.Rotation, color, material, m)
		p.CanCollide, p.CanQuery = false, false
		if ovalo then Instance.new("SpecialMesh", p).MeshType = Enum.MeshType.Sphere end
		return p
	end
	m.PrimaryPart = pz(Vector3.new(3.6, 6, 3.6), CFrame.new(), CRE, nil, true)
	for i = 0, 5 do -- pétalos blindados
		local g = CFrame.Angles(0, i * math.pi / 3, 0)
		pz(Vector3.new(1.5, 5, 0.5), g * CFrame.new(0, -0.3, -1.75), i % 2 == 0 and TINTA or PLOMO, Enum.Material.Metal, true)
	end
	pz(Vector3.new(1, 1, 1), CFrame.new(0, 0.6, -1.9), Color3.fromRGB(120, 255, 90), Enum.Material.Neon, true) -- ojo
	pz(Vector3.new(2, 0.7, 2), CFrame.new(0, 3, 0), TINTA, Enum.Material.Metal, true)
	pz(Vector3.new(1.2, 1.2, 1.2), CFrame.new(0, -3.2, 0), PLOMO, Enum.Material.Metal, true) -- emisor
	m.Parent = workspace
	return m
end

local function disparar(sat, escala, dt)
	local salida = centroVuelo - UP * 9 * escala
	local meta = centroVuelo - UP * 20 * escala
	if not gamma.nave then
		gamma.nave = gamma.capullo(salida, escala)
		gamma.sale = 0
	end
	gamma.sale = math.min(gamma.sale + dt / 1.2, 1) -- el satélite lanza la nave
	local aqui = salida:Lerp(meta, 1 - (1 - gamma.sale) ^ 3)
	gamma.nave:PivotTo(CFrame.new(aqui) * CFrame.Angles(0, os.clock() * 0.8, 0))
	if gamma.sale < 1 then return end
	local origen = aqui - UP * 3.8 * escala
	local propio = true
	local fuera = { sat, cuarto, jugador.Character, gamma.nave }
	if gamma.haz then table.insert(fuera, gamma.haz) end
	for p in pairs(gamma.ocultas) do table.insert(fuera, p) end
	local params = RaycastParams.new()
	params.FilterType, params.FilterDescendantsInstances = Enum.RaycastFilterType.Exclude, fuera
	local golpe = workspace:Raycast(origen, -UP * 5000, params)
	local punto = golpe and golpe.Position or origen - UP * 1000
	local radio = math.clamp(3 * escala, 6, 30)
	if not gamma.haz then
		gamma.haz = bloque(Vector3.one, CFrame.new(origen), Color3.fromRGB(120, 255, 90), Enum.Material.Neon, workspace)
		gamma.haz.CanCollide, gamma.haz.CanQuery = false, false
	end
	local grueso = 0.25
	gamma.haz.Size = Vector3.new(grueso, grueso, (punto - origen).Magnitude)
	gamma.haz.CFrame = CFrame.lookAt((origen + punto) / 2, punto, Vector3.zAxis)
	gamma.haz.Transparency = 0.25
	gamma.reloj += dt
	if gamma.reloj < 0.05 or not golpe then return end
	gamma.reloj = 0
	chorro(punto, 0.5)
	if propio then
		mensaje.Text = "Rayo: destrucción real"
		cortarRayo(punto, radio, fuera)
		return
	end
	mensaje.Text = "Rayo solo visual: este juego no es tuyo"
	local zona = OverlapParams.new()
	zona.FilterType, zona.FilterDescendantsInstances = Enum.RaycastFilterType.Exclude, fuera
	for _, p in ipairs(workspace:GetPartBoundsInRadius(punto, radio, zona)) do
		if not p:IsA("Terrain") and not esPersonaje(p) and p.Size.Magnitude < 200 then
			p.LocalTransparencyModifier = 1
			gamma.ocultas[p] = true
		end
	end
end

---------------- LAS 9 PANTALLAS ----------------
local function copiar(x)
	local antes = x.Archivable
	x.Archivable = true
	local c = x:Clone()
	x.Archivable = antes
	return c
end

local function monitores() -- las 9 cámaras, puestas a mano o enviadas
	local t = {}
	for n = 1, 9 do
		local c = api.camaras[n]
		t[n] = { activa = c ~= nil, cf = c and c.cf * CFrame.new(0, 0, -2.3) }
	end
	return t
end

local ampliada, celdas = nil, {}
local function poner(n)
	ampliada = n
	for i, f in ipairs(celdas) do
		f.Visible = not n or i == n
		f.Position = i == n and UDim2.fromOffset(3, 3) or UDim2.new(((i - 1) % 3) / 3, 3, math.floor((i - 1) / 3) / 3, 3)
		f.Size = i == n and UDim2.new(1, -6, 1, -6) or UDim2.new(1 / 3, -6, 1 / 3, -6)
	end
end
local function ampliarCam(n)
	if rejilla.Parent ~= grande then
		rejilla.Parent, grande.Visible, bAmpliar.Text = grande, true, "Cerrar"
		poner(n)
	else
		poner(ampliada ~= n and n or nil)
	end
end
for n = 1, 9 do
	local f = nuevo("Frame", rejilla, UDim2.new(((n - 1) % 3) / 3, 3, math.floor((n - 1) / 3) / 3, 3), UDim2.new(1 / 3, -6, 1 / 3, -6))
	f.BackgroundColor3 = Color3.fromRGB(45, 55, 65)
	celdas[n] = f
	local v = nuevo("ViewportFrame", f, UDim2.new(), UDim2.fromScale(1, 1))
	v.BackgroundTransparency = 1
	v.Ambient, v.LightColor = Color3.fromRGB(180, 180, 180), Color3.new(1, 1, 1)
	local lente = Instance.new("Camera", v)
	v.CurrentCamera = lente
	local t = nuevo("TextLabel", f, UDim2.new(), UDim2.fromOffset(110, 18), "CAM " .. n .. " vacía")
	t.BackgroundTransparency, t.TextSize = 0.4, 11
	vistas[n] = { mundo = Instance.new("WorldModel", v), lente = lente, titulo = t }
	local tocar = nuevo("TextButton", f, UDim2.new(), UDim2.fromScale(1, 1), "")
	tocar.BackgroundTransparency, tocar.ZIndex = 1, 5
	tocar.Activated:Connect(function() ampliarCam(n) end)
end

local function filmar(n, origen, gente)
	local d = vistas[n]
	d.titulo.Text = "CAM " .. n .. (origen.activa and " en vivo" or " vacía")
	if not origen.activa then
		if d.centro then d.mundo:ClearAllChildren() d.centro = nil actores[n] = {} end
		return
	end
	local cf = origen.cf
	d.lente.CFrame = cf
	if not d.centro or (cf.Position - d.centro).Magnitude > 30 then
		d.centro = cf.Position
		d.mundo:ClearAllChildren()
		actores[n] = {}
		local params = OverlapParams.new()
		params.FilterType, params.FilterDescendantsInstances = Enum.RaycastFilterType.Exclude, { cuarto, table.unpack(gente) }
		local cerca = workspace:GetPartBoundsInRadius(cf.Position + cf.LookVector * 25, 35, params)
		table.sort(cerca, function(a, b) return a.Size.Magnitude > b.Size.Magnitude end)
		for i = 1, math.min(#cerca, 60) do
			local c = cerca[i].Transparency < 1 and not cerca[i]:IsA("Terrain") and copiar(cerca[i])
			if c then
				for _, h in ipairs(c:GetChildren()) do
					if not (h:IsA("DataModelMesh") or h:IsA("Decal")) then h:Destroy() end
				end
				c.Anchored, c.Parent = true, d.mundo
			end
		end
	end
	local puestos = 0
	for _, m in ipairs(gente) do
		local r = m:FindFirstChild("HumanoidRootPart")
		if puestos < 2 and r and (r.Position - cf.Position).Magnitude < 60 then
			puestos += 1
			local a = actores[n][m]
			if not a then
				local c = copiar(m)
				if c then
					a = { pares = {} }
					local copias = {}
					for _, x in ipairs(c:GetDescendants()) do
						if x:IsA("BasePart") then x.Anchored = true table.insert(copias, x)
						elseif x:IsA("LuaSourceContainer") or x:IsA("JointInstance") or x:IsA("WeldConstraint") then x:Destroy() end
					end
					local i = 0
					for _, x in ipairs(m:GetDescendants()) do
						if x:IsA("BasePart") and x.Archivable then i += 1 a.pares[x] = copias[i] end
					end
					c.Parent = d.mundo
					actores[n][m] = a
				end
			end
			if a then
				for original, c in pairs(a.pares) do c.CFrame = original.CFrame end
			end
		end
	end
end

---------------- SALIR ----------------
local function cerrarGrande()
	grande.Visible, bAmpliar.Text = false, "Pantallas"
	poner(nil)
	if sg and sg.Parent then rejilla.Parent = sg end
end

local function salir()
	if not cuarto then return end
	sentado, bLevantar.Visible, animSentado = false, false, nil
	if conexion then conexion:Disconnect() conexion = nil end
	cerrarGrande()
	rejilla.Visible, rejilla.Parent = false, gui
	for _, v in ipairs(vistas) do v.mundo:ClearAllChildren() v.centro = nil end
	table.clear(actores)
	for _, s in ipairs(partes) do s:Destroy() end
	table.clear(partes)
	cuarto:Destroy()
	if cohete then cohete:Destroy() cohete = nil end
	posarSatelite()
	destapar()
	apagarGamma()
	bGamma.Visible = false
	caja.Visible, bCaja.Visible = false, true
	joy.soltar()
	joy.base.Parent, joy.base.Visible = mandos, false
	piloto, vuelo, dedoCam = false, 0, nil
	bPiloto.Text = "Modo piloto"
	for _, b in ipairs({ bVer, bAmpliar, bCohete }) do b.Visible = true end
	bArriba.Visible, bAbajo.Visible = false, false
	cuarto, cuerpo, humano, sg = nil, nil, nil, nil
	mirando, aterrizando, ocupado, panel.Visible = false, false, false, false
	bVer.Text = "Ver abajo"
	local camara = workspace.CurrentCamera
	local char = jugador.Character
	camara.CameraType, camara.FieldOfView = Enum.CameraType.Custom, 70
	camara.CameraSubject = char and char:FindFirstChildOfClass("Humanoid")
	if raizReal and raizReal.Parent then raizReal.Anchored = anclado end
end

---------------- MOVER EL SATÉLITE ----------------
local function desplazar(sat, delta)
	sat:PivotTo(sat:GetPivot() + delta)
	for _, p in ipairs(cuarto:GetChildren()) do
		if p:IsA("BasePart") then p.CFrame += delta end
	end
	if cuerpo and cuerpo.Parent then cuerpo:PivotTo(cuerpo:GetPivot() + delta) end
	if cohete then cohete:PivotTo(cohete:GetPivot() + delta) end
end

mover = function(dx, dz)
	local sat = api.extra.vivos()
	if not sat or ocupado or aterrizando and not cohete or not cuarto or piloto then return end
	ocupado = true
	local distancia, frente = 30, Vector3.new(dx, 0, dz)
	mensaje.Text = "Moviendo el satélite..."
	task.spawn(function()
		local hecho = 0
		while hecho < distancia and cuarto and sat.Parent do
			local paso = math.min(RunService.Heartbeat:Wait() * 25, distancia - hecho)
			if not cuarto then break end
			hecho += paso
			desplazar(sat, frente * paso)
		end
		ocupado = false
	end)
end

---------------- ATERRIZAR EN EL COHETE ----------------
local function hacerCohete(pos)
	local m = Instance.new("Model")
	local function pz(tam, off, color, forma, material)
		local p = bloque(tam, CFrame.new(pos) * off, color, material, m)
		if forma then p.Shape = forma p.Size = tam end
		p.CanCollide = false
		return p
	end
	local pie = CFrame.Angles(0, 0, math.rad(90))
	local CIL = Enum.PartType.Cylinder
	local TINTA, PLOMO = Color3.fromRGB(18, 18, 18), Color3.fromRGB(110, 106, 96)
	m.PrimaryPart = pz(Vector3.new(5, 2.6, 2.6), pie, CRE, CIL)
	for _, y in ipairs({ -2.2, 0, 2.2 }) do pz(Vector3.new(0.35, 2.8, 2.8), CFrame.new(0, y, 0) * pie, TINTA, CIL) end
	for i, d in ipairs({ 2.3, 1.8, 1.3, 0.8 }) do
		pz(Vector3.new(0.45, d, d), CFrame.new(0, 2.3 + i * 0.42, 0) * pie, i % 2 == 0 and CRE or TINTA, CIL)
	end
	pz(Vector3.new(0.5, 0.5, 0.5), CFrame.new(0, 4.4, 0), CRE, Enum.PartType.Ball, Enum.Material.Neon)
	-- la misma cabina del satélite: ventana redonda, aro y alitas
	pz(Vector3.new(0.3, 1.8, 1.8), CFrame.new(0, 1.1, -1.25) * CFrame.Angles(0, math.pi / 2, 0), TINTA, CIL)
	pz(Vector3.new(0.35, 1.3, 1.3), CFrame.new(0, 1.1, -1.3) * CFrame.Angles(0, math.pi / 2, 0), Color3.fromRGB(180, 220, 255), CIL, Enum.Material.Neon)
	for i = 0, 11 do
		local a = i / 12 * math.pi * 2
		pz(Vector3.new(0.3, 0.3, 1.1), CFrame.new(math.cos(a) * 2, -0.9, math.sin(a) * 2) * CFrame.Angles(0, -a, 0), i % 2 == 0 and CRE or TINTA)
	end
	for _, x in ipairs({ -1, 1 }) do
		pz(Vector3.new(2, 0.15, 1.6), CFrame.new(x * 3, -0.9, 0), TINTA)
		pz(Vector3.new(2, 0.2, 0.15), CFrame.new(x * 3, -0.9, 0), CRE)
	end
	for i = 0, 3 do
		local g = CFrame.Angles(0, i * math.pi / 2, 0)
		pz(Vector3.new(0.2, 1.8, 1.1), g * CFrame.new(0, -2.1, 1.75), PLOMO)
		pz(Vector3.new(0.25, 1.8, 0.2), g * CFrame.new(0, -2.1, 2.35), CRE)
	end
	pz(Vector3.new(0.8, 1.7, 1.7), CFrame.new(0, -2.9, 0) * pie, PLOMO, CIL)
	pz(Vector3.new(0.4, 2.1, 2.1), CFrame.new(0, -3.4, 0) * pie, TINTA, CIL)
	m.Parent = workspace
	return m
end

local function fuego(pos, fuerza)
	local p = bloque(Vector3.one * (0.6 + math.random() * fuerza), CFrame.new(pos + Vector3.new(math.random() - 0.5, 0, math.random() - 0.5) * 2),
		math.random() > 0.5 and Color3.fromRGB(255, 150, 40) or Color3.fromRGB(255, 225, 90), Enum.Material.Neon, workspace)
	p.Shape, p.CanCollide = Enum.PartType.Ball, false
	local t = game:GetService("TweenService"):Create(p, TweenInfo.new(0.5), { Position = p.Position - UP * 5, Transparency = 1, Size = Vector3.one * 0.2 })
	t:Play()
	task.delay(0.55, function() p:Destroy() end)
end

local function deslizarPiezas(lista, dur)
	local hecho, sala = 0, cuarto
	while hecho < 1 and cuarto == sala do
		local a = math.min(hecho + RunService.Heartbeat:Wait() / dur, 1)
		for _, x in ipairs(lista) do x.p.CFrame += x.off * (a - hecho) end
		hecho = a
	end
end

local function descender()
	if not cohete or not raizReal then return end
	local mio = cohete
	ocupado = true
	caja.Visible, bCaja.Visible = false, false
	cerrarGrande()
	if cuerpo then cuerpo:Destroy() cuerpo = nil end
	joy.soltar()
	local camara = workspace.CurrentCamera
	camara.CameraType = Enum.CameraType.Scriptable
	local desde = mio:GetPivot().Position
	local pie = CFrame.Angles(0, 0, math.rad(90))
	camara.CFrame = CFrame.lookAt(desde + Vector3.new(3, 2, -11), desde)
	mensaje.Text = "Soltando garras..."
	deslizarPiezas(garras, 1.2)
	for n = 3, 1, -1 do
		if cohete ~= mio then return end
		mensaje.Text = "Lanzamiento en " .. n
		for _ = 1, 6 do fuego(desde - UP * 3.8, 0.8) task.wait(0.14) end
	end
	if cohete ~= mio then return end
	mensaje.Text = "¡Despegue!"

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances, params.RespectCanCollide = { cuarto, mio, jugador.Character }, true
	local lado = raizReal.Position + raizReal.CFrame.RightVector * 7
	local golpe = workspace:Raycast(lado + UP * 5, -UP * 500, params)
	local meta = Vector3.new(lado.X, (golpe and golpe.Position.Y or raizReal.Position.Y - 3) + 3.6, lado.Z)

	-- sale por detrás del muelle, hace una curva y baja derecho
	local fuera = desde + Vector3.new(0, 0, 45)
	local encima = meta + UP * 45
	local dur, t, chispa = math.clamp((desde - meta).Magnitude / 55, 5, 9), 0, 0
	local function curva(a)
		local b = 1 - a
		return desde * b ^ 3 + fuera * 3 * b * b * a + encima * 3 * b * a * a + meta * a ^ 3
	end
	while t < dur and cohete == mio do
		local dt = RunService.RenderStepped:Wait()
		if cohete ~= mio then return end
		t += dt
		chispa += dt
		local a = math.min(t / dur, 1)
		local e = a * a * (3 - 2 * a)
		local pos = curva(e)
		local rumbo = curva(math.min(e + 0.01, 1)) - pos
		-- se inclina hacia donde vuela y se endereza para aterrizar
		local arriba = UP
		if rumbo.Magnitude > 0.01 then arriba = (UP + rumbo.Unit * math.sin(a * math.pi) * 0.9).Unit end
		local eje = UP:Cross(arriba)
		local inclina = eje.Magnitude > 0.001 and CFrame.fromAxisAngle(eje.Unit, math.acos(math.clamp(UP:Dot(arriba), -1, 1))) or CFrame.identity
		local temblor = Vector3.new(math.random() - 0.5, 0, math.random() - 0.5) * 0.12
		mio:PivotTo(CFrame.new(pos + temblor) * inclina * pie)
		camara.CFrame = camara.CFrame:Lerp(CFrame.lookAt(pos + Vector3.new(14, 6, 14), pos), 1 - math.exp(-4 * dt))
		if chispa > 0.04 then chispa = 0 fuego(pos - arriba * 4, 1.2) end
		mensaje.Text = a > 0.8 and "Aterrizando..." or "En vuelo"
	end
	if cohete ~= mio then return end
	for i = 1, 16 do
		local ang = i / 16 * math.pi * 2
		fuego(meta - UP * 2.5 + Vector3.new(math.cos(ang), 0, math.sin(ang)) * 4, 1.5)
	end
	task.wait(1)
	if cohete ~= mio then return end
	cohete = nil
	salir() -- vuelves a tu cuerpo
	task.delay(4, function() mio:Destroy() end)
end

aterrizar = function()
	if aterrizando or ocupado or piloto or not cuarto then return end
	local sat = api.extra.vivos()
	if not sat then return end
	aterrizando, ocupado = true, true
	cohete = hacerCohete(sat:GetPivot().Position + Vector3.new(0, -1, 15))
	mensaje.Text = "Abriendo el portón..."
	task.spawn(function()
		local sala = cuarto
		deslizarPiezas(puertas, 1.5)
		if cuarto ~= sala then return end
		ocupado = false
		mensaje.Text = "Camina hasta el cohete"
	end)
end

---------------- NAVE QUE LANZA CÁMARAS Y ROBOTS ----------------
-- baja hasta "destino", suelta la carga y se va
function opt.api.lanzadera(desde, destino, escala)
	desde = desde or destino + UP * 160
	local nave = hacerCohete(desde)
	nave:ScaleTo(escala)
	local giro = nave:GetPivot().Rotation
	local t, chispa = 0, 0
	while t < 2.6 and nave.Parent do
		local dt = RunService.Heartbeat:Wait()
		t += dt
		chispa += dt
		local a = 1 - (1 - math.min(t / 2.6, 1)) ^ 3
		local pos = desde:Lerp(destino, a) + Vector3.new(math.sin(a * math.pi) * 25, 0, 0)
		nave:PivotTo(CFrame.new(pos) * giro)
		if chispa > 0.05 then chispa = 0 fuego(pos - UP * 4 * escala, 0.6 * escala) end
	end
	for _ = 1, 6 do fuego(destino - UP * 4 * escala, escala) task.wait(0.08) end
	local function irse()
		task.spawn(function()
			local x, base = 0, nave:GetPivot()
			while x < 2 and nave.Parent do
				x += RunService.Heartbeat:Wait()
				nave:PivotTo(base + UP * 60 * x * x)
				fuego(nave:GetPivot().Position - UP * 4 * escala, 0.5 * escala)
			end
			nave:Destroy()
		end)
	end
	return destino - UP * 4.5 * escala, irse
end

---------------- MODO PILOTO ----------------
local function ponerPiloto(si)
	local sat = api.extra.vivos()
	if not cuarto or not sat or not cuerpo or ocupado or aterrizando then return end
	if si == piloto then return end
	levantar()
	piloto, mirando, vuelo, dedoCam = si, false, 0, nil
	bVer.Text = "Ver abajo"
	bPiloto.Text = si and "A la cabina" or "Modo piloto"
	for _, b in ipairs({ bVer, bAmpliar, bCohete }) do b.Visible = not si end
	bArriba.Visible, bAbajo.Visible = si, si
	apagarGamma()
	bGamma.Visible = si
	local raizCuerpo = cuerpo:FindFirstChild("HumanoidRootPart")
	if raizCuerpo then raizCuerpo.Anchored = si end
	if si then
		cerrarGrande()
		destapar() -- desde fuera el satélite se ve completo
		ocultarCuarto(true)
		satVuelo, centroVuelo = sat, sat:GetPivot().Position
		rotBase = sat:GetPivot().Rotation
		incX, incZ, reloj2 = 0, 0, 0
		camYaw, camPitch = opt.rumbo or 0, -0.35
		mensaje.Text = "Joystick: volar. ▲▼: altura. Desliza: girar vista"
	else
		posarSatelite()
		ocultarCuarto(false)
		local camara = workspace.CurrentCamera
		camara.CameraType, camara.FieldOfView, camara.CameraSubject = Enum.CameraType.Custom, 70, humano
		mensaje.Text = "Toca las teclas, la pantalla o el botón rojo"
	end
end

local function volar(sat, dt)
	if sat ~= satVuelo then return end
	humano:Move(Vector3.zero)
	local v = joy.leer()
	local giro = CFrame.Angles(0, camYaw, 0)
	local delta = giro:VectorToWorldSpace(v) + UP * vuelo
	if delta.Magnitude > 0.05 then
		delta *= 60 * dt
		centroVuelo += delta
		for _, p in ipairs(cuarto:GetChildren()) do
			if p:IsA("BasePart") then p.CFrame += delta end
		end
		if cuerpo then cuerpo:PivotTo(cuerpo:GetPivot() + delta) end
	end
	-- se inclina al acelerar y flota un poco al estar quieto
	local k = 1 - math.exp(-4 * dt)
	incX += (v.Z * 0.28 - incX) * k
	incZ += (-v.X * 0.35 - incZ) * k
	reloj2 += dt
	local escala = sat:GetScale()
	local flota = UP * math.sin(reloj2 * 1.8) * 0.5 * escala
	local lado = math.sin(reloj2 * 1.1) * 0.025
	sat:PivotTo(CFrame.new(centroVuelo + flota) * giro * CFrame.Angles(incX, 0, incZ + lado) * giro:Inverse() * rotBase)
	chorros += dt
	local fuerte = v.Magnitude > 0.1 or vuelo ~= 0
	if chorros > (fuerte and 0.07 or 0.2) then
		chorros = 0
		for _, x in ipairs({ -3.5, 3.5 }) do
			chorro(centroVuelo + flota + giro:VectorToWorldSpace(Vector3.new(x, -9, 0)) * escala, (fuerte and 1.6 or 0.8) * escala)
		end
	end
	local mira = giro * CFrame.Angles(camPitch, 0, 0)
	local camara = workspace.CurrentCamera
	camara.CameraType, camara.FieldOfView = Enum.CameraType.Scriptable, fuerte and 76 or 70
	camara.CFrame = CFrame.lookAt(centroVuelo - mira.LookVector * 60 * escala, centroVuelo)
	if gamma.on then disparar(sat, escala, dt) end
end
UIS.InputBegan:Connect(function(i, enInterfaz)
	if piloto and not enInterfaz and esToque(i) and i.Position.X > obtenerCamara().ViewportSize.X * 0.4 then dedoCam = i end
end)
UIS.InputChanged:Connect(function(i)
	if piloto and mismoDedo(dedoCam, i) then
		camYaw -= i.Delta.X * GIRO
		camPitch = math.clamp(camPitch - i.Delta.Y * GIRO, -1.3, 0.6)
	end
end)
UIS.InputEnded:Connect(function(i)
	if dedoCam and (i == dedoCam or i.UserInputType == Enum.UserInputType.MouseButton1) then dedoCam = nil end
	if esToque(i) then vuelo = 0 end
end)
bArriba.InputBegan:Connect(function(i) if esToque(i) then vuelo = 1 end end)
bAbajo.InputBegan:Connect(function(i) if esToque(i) then vuelo = -1 end end)

---------------- ENTRAR ----------------
local function entrar()
	local sat = api.extra.vivos and api.extra.vivos()
	if not sat then aviso.Text = "Pon el satélite primero" return false end
	local ancho = sat:GetScale() * 46.6
	if ancho < 110 or ancho > 600 then aviso.Text = "Solo en tamaños Grande" return false end
	apagar()
	local char = jugador.Character
	raizReal = char and char:FindFirstChild("HumanoidRootPart")
	if not raizReal then return false end
	local centro = sat:GetPivot().Position
	cuarto = Instance.new("Folder")
	cuarto.Name, cuarto.Parent = "Repeticion", workspace
	construir(centro)
	joy.base.Parent = panel
	cuerpo = copiar(char)
	for _, x in ipairs(cuerpo:GetDescendants()) do
		if x:IsA("LuaSourceContainer") or x:IsA("Sound") then
			x:Destroy()
		elseif x:IsA("BasePart") then
			x.Anchored = false
		end
	end
	anclado = raizReal.Anchored
	raizReal.Anchored = true
	cuerpo:PivotTo(CFrame.new(centro + Vector3.new(0, -1, 5)))
	cuerpo.Parent = cuarto
	humano = cuerpo:FindFirstChildOfClass("Humanoid")
	if not humano then salir() return false end
	humano.WalkSpeed, humano.DisplayDistanceType = 12, Enum.HumanoidDisplayDistanceType.None
	local caminar
	pcall(function()
		local anim = char.Animate.walk:FindFirstChildOfClass("Animation")
		caminar = humano:FindFirstChildOfClass("Animator"):LoadAnimation(anim)
		caminar.Looped = true
	end)
	local camara = workspace.CurrentCamera
	camara.CameraType, camara.CameraSubject = Enum.CameraType.Custom, humano
	panel.Visible, menu.Visible = true, false
	mensaje.Text = "Toca las teclas, la pantalla o el botón rojo"
	opt.rumbo = 0
	local reloj, turno = 0, 0
	conexion = RunService.Heartbeat:Connect(function(dt)
		local satelite = api.extra.vivos()
		if activa or not satelite or (cuerpo and (not cuerpo.Parent or humano.Health <= 0)) then salir() return end
		if not cuerpo then return end
		if piloto then volar(satelite, dt) end
		local mando = piloto and Vector3.zero or joy.leer()
		local _, giro = camara.CFrame:ToEulerAnglesYXZ()
		if sentado then mando = Vector3.zero end
		humano:Move(CFrame.Angles(0, giro, 0):VectorToWorldSpace(mando), false)
		if caminar then
			local anda = mando.Magnitude > 0.1
			if anda and not caminar.IsPlaying then caminar:Play() elseif not anda and caminar.IsPlaying then caminar:Stop() end
		end
		if mirando and not piloto then
			local ojo = satelite:GetPivot().Position - Vector3.new(0, 12 * satelite:GetScale(), 0)
			camara.CameraType = Enum.CameraType.Scriptable
			camara.CFrame = CFrame.lookAt(ojo, raizReal.Position + Vector3.new(0.1, 0, 0))
			camara.FieldOfView = math.clamp(2000 / math.max((ojo - raizReal.Position).Magnitude, 1), 8, 70)
		end
		if not piloto and cohete and (cuerpo:GetPivot().Position - cohete:GetPivot().Position).Magnitude < 5 then
			task.spawn(descender)
			return
		end
		reloj += dt
		if reloj < 0.12 then return end -- una pantalla por turno: poco lag
		reloj = 0
		turno = turno % 9 + 1
		local origen = monitores()[turno]
		if origen then
			local gente = {}
			for _, h in ipairs(opt.humanos()) do
				if h.Parent and not h:FindFirstAncestor("Repeticion") then table.insert(gente, h.Parent) end
			end
			local bien, fallo = pcall(filmar, turno, origen, gente)
			if not bien then warn("Cabina: " .. tostring(fallo)) end
		end
	end)
	return true
end

aviso.Activated:Connect(function()
	if cuarto then salir() return end
	if not entrar() then
		task.delay(2, function() aviso.Text = "Cabina de monitoreo" end)
	end
end)
bSalir.Activated:Connect(salir)
bGamma.Activated:Connect(function()
	if not piloto then return end
	if gamma.on then apagarGamma() return end
	if os.clock() > gamma.listo then -- dos toques, para no destruir sin querer
		gamma.listo = os.clock() + 3
		bGamma.Text = "¿Seguro? Toca otra vez"
		return
	end
	gamma.on = true
	bGamma.Text = "■ Parar rayo"
	mensaje.Text = "Rayo gamma activado"
end)
bPiloto.Activated:Connect(function() ponerPiloto(not piloto) end)
bCohete.Activated:Connect(function() aterrizar() end)
bJoyC.Activated:Connect(function() bJoyC.Text = joy.alternar() and "Joy: PROPIO" or "Joy: AUTO" end)
bLevantar.Activated:Connect(function() levantar() end)
bAmpliar.Activated:Connect(function()
	if grande.Visible then cerrarGrande() return end
	bAmpliar.Text = "Cerrar"
	rejilla.Parent, grande.Visible = grande, true
end)
bVer.Activated:Connect(function()
	mirando = not mirando
	bVer.Text = mirando and "Volver" or "Ver abajo"
	if not mirando and humano then
		local camara = workspace.CurrentCamera
		camara.CameraType, camara.FieldOfView, camara.CameraSubject = Enum.CameraType.Custom, 70, humano
	end
end)
jugador.CharacterAdded:Connect(salir)
gui.Destroying:Connect(salir)

---------------- AL MORIR O REINICIAR: TODO VUELVE A LO NORMAL ----------------
local function normalidad()
	salir()
	if opt.api.normalidad then opt.api.normalidad() end
	apagar()
	menu.Visible, abrir.Visible = false, true
	game:GetService("GuiService").TouchControlsEnabled = true
end

local muerte
local function vigilar(char)
	if muerte then muerte:Disconnect() muerte = nil end
	local h = char:WaitForChild("Humanoid", 8)
	if not h then return end
	muerte = h.Died:Connect(normalidad)
	local camara = workspace.CurrentCamera
	camara.CameraType, camara.FieldOfView, camara.CameraSubject = Enum.CameraType.Custom, 70, h
end
jugador.CharacterAdded:Connect(function(char)
	normalidad()
	vigilar(char)
end)
if jugador.Character then task.spawn(vigilar, jugador.Character) end
end)()
