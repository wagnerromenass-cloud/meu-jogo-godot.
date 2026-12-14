class_name JoystickMath
extends RefCounted
## Matemática do joystick virtual (pura, sem nós).

## Tolerância para a borda da zona morta (Vector2 usa float de 32 bits).
const EPSILON := 1e-6


## Converte o deslocamento do dedo em relação ao centro num vetor de saída.
## - Dentro da zona morta → Vector2.ZERO.
## - Fora dela, a magnitude é reescalada de [deadzone, 1] para [0, 1] (sem "salto" na borda).
## - Além do raio, a magnitude satura em 1.
static func compute_output(offset: Vector2, radius: float, deadzone: float) -> Vector2:
	if radius <= 0.0:
		return Vector2.ZERO
	var normalized := offset / radius
	var length := normalized.length()
	if length <= deadzone + EPSILON:
		return Vector2.ZERO
	var scaled := (minf(length, 1.0) - deadzone) / (1.0 - deadzone)
	return normalized / length * scaled


## Posição do pino (knob) limitada ao raio da base.
static func clamp_knob(offset: Vector2, radius: float) -> Vector2:
	return offset.limit_length(radius)
