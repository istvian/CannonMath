extends Node2D

@export var v0:float = 100.0 # Mejor usar float
@export var alpha_grados:float = 20.0 # Renombrado para indicar que es en grados
@export var gravedad:float = 980.0 # Usar un valor más típico para pixeles/seg^2 (9.8 * 100)
@export var tiempo:float = 0.0
@export var Vx:float = 0.0
@export var Vy:float = 0.0

@export var esta_simulando = false # Usar snake_case para variables

@onready var fuerza_slider: HSlider = $"../Control/VBoxContainer/FuerzaSlider"
@onready var inclinacion_slider: HSlider = $"../Control/VBoxContainer/InclinacionSlider"
@onready var cañon: Node2D = $Cañon
@onready var pos_inicial: Node2D = $Cañon/PosInicial

@onready var bala: Node2D = $"../Bullet"
@onready var bullet_prediccion: Node2D = $"../BulletPrediccion"

@onready var fuerza_text: Label = $"../Control/VBoxContainer/FuerzaText"
@onready var inclinacion_text: Label = $"../Control/VBoxContainer/InclinacionText"
@onready var button: Button = $"../Control/VBoxContainer/Button"
@onready var stats: Label = $"../Control/VBoxContainer2/Stats"
@onready var stats_2: Label = $"../Control/VBoxContainer2/Stats2"

@onready var line_2d: Line2D = $Trayectoria

var extremo:float = 0
var distancia:float =0
var posInicialX:float= 0
var posFinalX:float= 0

func _ready() -> void:
	UpdateInfo()

func UpdateInfo():
	# --- 1. Preparación de variables de visualización ---
	var vx_display = floorf(Vx)
	var vy_display = floorf(-Vy) # Mostramos Vy positiva hacia arriba para la lógica humana
	
	var tiempo_display = tiempo
	var gravedad_display = gravedad # Gravedad positiva (magnitud)
	
	# Extremo ya lo calculas en _process
	var extremo_display = extremo 
	
	# Distancia ya la calculas en _process (es el desplazamiento horizontal)
	var desplazamiento_h_display = distancia 
	
	# Altura caída actual: Es la posición Y de la bala (siendo 0 el inicio). 
	# En Godot Y+ es abajo, así que esto indica cuánto ha bajado.
	var altura_caida_actual = bala.position.y

	# --- 2. Actualización del Texto ---
	stats.text = \
		"--- DATOS INICIALES ---\n" + \
		"Velocidad inicial Vx: %.0f\n" % vx_display + \
		"Velocidad inicial Vy: %.0f\n" % vy_display + \
		"Gravedad: %.0f\n" % -gravedad_display + \
		"Ecuación Y: %.0f * t + 0.5 * %.0f * t^2\n" % [vy_display, gravedad] + \
		"\n" + \
		"--- EN TIEMPO REAL ---\n" + \
		"Tiempo: %.2f s\n" % tiempo_display + \
		"Desplazamiento Horizontal: %.1f px\n" % desplazamiento_h_display  + \
		"Extremo (Altura Máx): %.1f px\n" % extremo_display
		

func calcular_posicion_proyectil(t: float) -> Vector2:
	# La aceleración en X es 0. La aceleración en Y es la gravedad POSITIVA (hacia abajo).
	# Usamos la ecuación de posición: s = v_i*t + 0.5*a*t^2
	var pos_x = Vx * t
	var pos_y = Vy * t + 0.5 * gravedad * pow(t, 2)
	
	return Vector2(pos_inicial.global_position.x+pos_x, pos_inicial.global_position.y+ pos_y)


func _process(delta: float) -> void:
	if not esta_simulando: return
	tiempo += delta * 10 # Aumentar la velocidad de la simulación para que sea más visible
	var posicion_calculada = calcular_posicion_proyectil(tiempo)
	
	# La posición de la bala debe ser relativa al origen del nodo principal
	bala.position = posicion_calculada 
	
	print(posicion_calculada)
	line_2d.add_point(bala.global_position)
	
	if  abs(bala.position.y) > extremo:
		extremo = abs(bala.position.y)
	posFinalX = posicion_calculada.x
	distancia = posFinalX-posInicialX
	
	UpdateInfo()

	# Condición de parada: La bala ha caído por debajo del punto de origen.
	# Godot 2D: El eje +Y es hacia abajo. Si Y es mayor que 0, ya está en el suelo.
	if bala.position.y >= 0 : # Añadir tiempo > 0.1 para evitar parar al inicio
		esta_simulando = false
		fuerza_slider.editable = true
		inclinacion_slider.editable=true
		button.disabled = false
		print("Simulación terminada. La bala tocó el 'suelo'.")
		
func PredecirImpacto():
	# 1. Obtener datos
	var v0_prediccion = fuerza_slider.value
	var alpha_grados_prediccion = inclinacion_slider.value
	var alpha_radianes = deg_to_rad(alpha_grados_prediccion)
	
	# 2. Desglosar velocidad (Vx, Vy)
	var v_x = v0_prediccion * cos(alpha_radianes)
	var v_y = -v0_prediccion * sin(alpha_radianes) # Negativo porque va hacia arriba
	
	if gravedad <= 0: return

	# 3. Calcular la altura 'h' (Distancia vertical hasta el suelo)
	# Asumimos que el suelo está donde y=0 (relativo al padre, como en tu _process)
	# Si el cañón está en y=-50, h = 0 - (-50) = 50 pixeles de caída.
	# Usamos global_position para mayor seguridad si el nodo padre se mueve.
	
	var suelo_y_global = 0
	
	# Distancia desde la boca del cañón hasta el suelo (positiva hacia abajo)
	var h = suelo_y_global - pos_inicial.global_position.y
	
	# 4. Calcular Tiempo usando la Fórmula General
	# t = (-Vy + sqrt(Vy^2 + 2*g*h)) / g
	var discriminante = (v_y * v_y) + (2 * gravedad * h)
	
	if discriminante < 0:
		print("El proyectil nunca tocará el suelo (quizás h es negativo y velocidad insuficiente)")
		return

	var t_vuelo = (-v_y + sqrt(discriminante)) / gravedad
	
	# 5. Calcular desplazamiento final en X
	var desplazamiento_x = v_x * t_vuelo
	
	# 6. Posicionar la predicción
	# La X es relativa al inicio + desplazamiento. La Y es la del suelo.
	bullet_prediccion.global_position = Vector2(
		pos_inicial.global_position.x + desplazamiento_x,
		suelo_y_global
	)
	# 1. Calcular la altura relativa (cuánto sube desde la boca del cañón)
	# Fórmula física: h = (Vy^2) / (2 * g)
	# Nota: Elevamos v_y al cuadrado, así que el signo negativo se pierde (lo cual está bien aquí).
	var altura_relativa = (v_y * v_y) / (2 * gravedad)
	
	# 2. Calcular la coordenada Y global del punto más alto
	# Como en Godot "subir" es restar en Y:
	var y_maxima_global = pos_inicial.global_position.y - altura_relativa
	
	# 3. Calcular la coordenada X donde ocurre esa altura máxima (opcional)
	# El tiempo para llegar a la altura máxima es: t = -Vy / g
	# (Usamos -v_y para volverlo positivo, ya que v_y inicial es negativa)
	var t_altura_max = -v_y / gravedad
	var x_altura_max = pos_inicial.global_position.x + (v_x * t_altura_max)
	
	var punto_altura_maxima = Vector2(x_altura_max, y_maxima_global)

	print("El punto más alto será: ", punto_altura_maxima)
	
	stats_2.text = \
		"\n--- PREDICCIÓN ---\n" + \
		"Tiempo estimado: %.2f s\n" % t_vuelo + \
		"Distancia X est.: %.1f\n" % desplazamiento_x + \
		"Extremo: %.1f \n" % -punto_altura_maxima.y +\
		"------------------\n" + \
		"Velocidad V0: %.0f\n" % v0_prediccion + \
		"Ángulo: %.1f°" % alpha_grados_prediccion
	
func calcular_altura_max():
	var v0_prediccion = fuerza_slider.value
	var alpha_grados_prediccion = inclinacion_slider.value
	var alpha_radianes = deg_to_rad(alpha_grados_prediccion)
	# ... (después de calcular v_y y antes o después de calcular el impacto) ...
	var v_x = v0_prediccion * cos(alpha_radianes)
	var v_y = -v0_prediccion * sin(alpha_radianes) # Negativo porque va hacia arriba
	

func _on_button_pressed() -> void:
	if esta_simulando: return
	
	# Reiniciar variables para el nuevo lanzamiento
	tiempo = 0.0
	bala.position = pos_inicial.global_position # Asegura que la bala empiece en el origen
	
	# Asignar velocidad inicial y ángulo
	v0 = fuerza_slider.value
	alpha_grados = inclinacion_slider.value
	var alpha_radianes = deg_to_rad(alpha_grados)
	
	# Calcular componentes de velocidad inicial (Vx, Vy)
	# Vx y Vy se deben calcular *antes* de empezar la simulación.
	Vx = v0 * cos(alpha_radianes)
	# El eje Y en Godot 2D es positivo hacia abajo.
	# Para disparar HACIA ARRIBA, la componente Vy debe ser NEGATIVA.
	Vy = -v0 * sin(alpha_radianes) 
	
	# Asigna la posición inicial
	posInicialX = pos_inicial.global_position.x
	# Resetea el extremo a 0
	extremo=0

	esta_simulando = true
	fuerza_slider.editable = false
	inclinacion_slider.editable=false
	button.disabled = true
	line_2d.clear_points()
	
	print("Lanzamiento iniciado. V0: %s, Alpha: %s" % [v0, alpha_grados])


func _on_inclinacion_slider_value_changed(value: float) -> void:
	inclinacion_text.text = "Inclinación: "+str(value)
	cañon.global_rotation_degrees= -value
	alpha_grados = inclinacion_slider.value
	UpdateInfo()
	



func _on_fuerza_slider_value_changed(value: float) -> void:
	fuerza_text.text = "Fuerza: "+str(value)
	v0 = fuerza_slider.value
	UpdateInfo()
	


func _on_btn_predecir_pressed() -> void:
	PredecirImpacto()
