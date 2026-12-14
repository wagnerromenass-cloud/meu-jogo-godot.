class_name QualityPreset
extends Resource
## Parâmetros de qualidade gráfica aplicados pelo autoload Settings.
## Campos de mundo (distância de visão, densidade, sombras) são lidos
## pelos sistemas das fases 2 e 5.

@export var id: StringName = &"medium"
@export var display_name: String = "Médio"

@export_group("Desempenho")
@export_range(15, 120, 1) var max_fps: int = 60
@export_range(0.5, 1.0, 0.05) var scaling_3d_scale: float = 0.75
@export var msaa_3d: Viewport.MSAA = Viewport.MSAA_DISABLED

@export_group("Mundo")
@export var shadows_enabled: bool = true
@export_range(10.0, 80.0, 1.0) var shadow_distance: float = 35.0
@export_range(40.0, 160.0, 1.0) var view_distance: float = 90.0
@export_range(0.25, 1.0, 0.05) var vegetation_density: float = 1.0
