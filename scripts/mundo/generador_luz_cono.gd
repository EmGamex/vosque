@tool
class_name GeneradorLuzCono
extends RefCounted

## Utilidad procedural para generar texturas de haz de luz cónico 2D con atenuación radial cuadrática y bordes suaves.

static func generar_textura_cono(
	_alcance_px: float = 700.0,
	apertura_grados: float = 60.0,
	suavizado_borde: float = 0.25,
	resolucion: int = 512
) -> ImageTexture:
	resolucion = maxi(resolucion, 2)
	apertura_grados = clampf(apertura_grados, 0.1, 179.0)

	var data: PackedByteArray = PackedByteArray()
	data.resize(resolucion * resolucion * 4)

	var mitad_res: float = float(resolucion) * 0.5
	var mitad_int: int = (resolucion + 1) >> 1
	var angulo_max_rad: float = deg_to_rad(apertura_grados * 0.5)
	var angulo_inner_rad: float = angulo_max_rad * (1.0 - clampf(suavizado_borde, 0.0, 0.99))
	var rango_ang: float = angulo_max_rad - angulo_inner_rad
	var inv_rango_ang: float = 1.0 / rango_ang if rango_ang > 0.0 else 0.0

	var tan_max: float = tan(angulo_max_rad)
	var inv_tan_max: float = 1.0 / tan_max if tan_max > 0.0001 else 1e6
	var inv_escala_radio: float = 1.0 / float(resolucion)
	var radio_sq: float = float(resolucion * resolucion)

	# El ápice se ubica en el centro del borde izquierdo (x = 0, y = mitad_res) apuntando hacia +X.
	# Aprovechamos la simetría vertical exacta con centros de píxel (y + 0.5).
	for y in range(mitad_int):
		var dy: float = (float(y) + 0.5) - mitad_res
		var abs_dy: float = absf(dy)
		var dy_sq: float = dy * dy
		if dy_sq >= radio_sq:
			continue

		var x_min: int = maxi(0, int(floor(abs_dy * inv_tan_max)))
		var x_max: int = mini(resolucion - 1, int(floor(sqrt(radio_sq - dy_sq))))
		if x_min > x_max:
			continue

		var fila_offset: int = y * resolucion * 4
		var y_espejo: int = resolucion - 1 - y
		var tiene_espejo: bool = y_espejo != y
		var fila_espejo_offset: int = y_espejo * resolucion * 4

		for x in range(x_min, x_max + 1):
			var dx: float = float(x) + 0.5
			var dist_sq: float = dx * dx + dy_sq
			if dist_sq > radio_sq:
				continue

			var phi: float = absf(atan2(dy, dx))
			if phi > angulo_max_rad:
				continue

			var r: float = sqrt(dist_sq) * inv_escala_radio
			# Atenuación radial cuadrática (1.0 - r)^2
			var factor_radial: float = (1.0 - r) * (1.0 - r)

			# Atenuación angular difuminada en bordes con smoothstep
			var factor_angular: float = 1.0
			if phi > angulo_inner_rad:
				var t_ang: float = (phi - angulo_inner_rad) * inv_rango_ang
				factor_angular = 1.0 - (t_ang * t_ang * (3.0 - 2.0 * t_ang))

			var alpha_byte: int = int(clampf(factor_radial * factor_angular, 0.0, 1.0) * 255.0 + 0.5)
			if alpha_byte == 0:
				continue

			var idx: int = fila_offset + x * 4
			data[idx] = 255
			data[idx + 1] = 255
			data[idx + 2] = 255
			data[idx + 3] = alpha_byte

			if tiene_espejo:
				var idx_esp: int = fila_espejo_offset + x * 4
				data[idx_esp] = 255
				data[idx_esp + 1] = 255
				data[idx_esp + 2] = 255
				data[idx_esp + 3] = alpha_byte

	var img: Image = Image.create_from_data(resolucion, resolucion, false, Image.FORMAT_RGBA8, data)
	return ImageTexture.create_from_image(img)
