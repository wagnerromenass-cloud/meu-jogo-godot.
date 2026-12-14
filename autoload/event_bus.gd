extends Node
## Autoload "EventBus": sinais globais que desacoplam sistemas distantes.
## Regra: só entram aqui eventos que mais de um sistema não relacionado precisa ouvir.
## Sinais de tempo ficam no WorldClock; de qualidade, no Settings.

@warning_ignore_start("unused_signal")
## Um item entrou no inventário do jogador (coleta, fabricação, bolsa).
signal item_collected(item_id: StringName, amount: int)
## Pedido de mensagem curta na HUD ("Inventário cheio", "Está escuro…").
signal notification_requested(text: String)
signal player_died
signal player_respawned
signal structure_built(buildable_id: StringName, position: Vector3)
signal game_saved
signal game_loaded
@warning_ignore_restore("unused_signal")
