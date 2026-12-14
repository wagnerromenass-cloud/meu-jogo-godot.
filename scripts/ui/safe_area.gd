class_name SafeArea
extends RefCounted
## Converte a área segura da tela (sem notch/barras, em pixels físicos) para
## coordenadas do viewport (que usa stretch "canvas_items").


## Área segura atual em coordenadas do viewport.
static func get_viewport_safe_rect(viewport: Viewport) -> Rect2:
	var visible := viewport.get_visible_rect()
	if DisplayServer.get_name() == "headless":
		return visible
	return to_viewport_rect(
		DisplayServer.get_display_safe_area(), DisplayServer.window_get_size(), visible.size
	)


## Função pura: converte `safe_rect` (pixels da janela) para o espaço do viewport.
## Se os tamanhos forem inválidos, devolve o viewport inteiro.
static func to_viewport_rect(
	safe_rect: Rect2i, window_size: Vector2i, viewport_size: Vector2
) -> Rect2:
	var full := Rect2(Vector2.ZERO, viewport_size)
	if window_size.x <= 0 or window_size.y <= 0 or safe_rect.size.x <= 0 or safe_rect.size.y <= 0:
		return full
	var scale := viewport_size / Vector2(window_size)
	var rect := Rect2(Vector2(safe_rect.position) * scale, Vector2(safe_rect.size) * scale)
	return rect.intersection(full)
