class_name TerrainConfig
extends Resource
## Parâmetros do relevo: colinas, montanhas em volta da área jogável e a bacia do lago.
## Lido por TerrainGenerator (puro, determinístico). Distâncias em metros.

@export var seed: int = 1337

@export_group("Área")
## Lado da área jogável (quadrado centrado na origem).
@export var playable_size: float = 128.0
## Espaçamento da grade da malha/colisão da área jogável.
@export var spacing: float = 1.0
## Lado do cenário de fundo (montanhas distantes, sem colisão).
@export var backdrop_size: float = 900.0
@export var backdrop_spacing: float = 12.0

@export_group("Relevo")
@export var hill_amplitude: float = 5.0
@export var hill_frequency: float = 0.012
@export var detail_amplitude: float = 0.5
@export var detail_frequency: float = 0.09
## Altura mínima da terra firme acima da água (fora da bacia do lago).
@export var min_land_height: float = 0.9

@export_group("Montanhas")
## Distância do centro em que o terreno começa a subir.
@export var mountain_start: float = 58.0
## Faixa de subida até a altura máxima.
@export var mountain_width: float = 220.0
@export var mountain_height: float = 70.0
@export var mountain_frequency: float = 0.008

@export_group("Lago")
@export var lake_center: Vector2 = Vector2(22.0, -20.0)
@export var lake_radius: float = 17.0
@export var lake_depth: float = 3.0
@export var water_level: float = -0.4

@export_group("Clareira inicial")
## Área plana em volta do ponto de nascimento.
@export var clearing_center: Vector2 = Vector2(0.0, 8.0)
@export var clearing_radius: float = 9.0
