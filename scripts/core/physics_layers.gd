class_name PhysicsLayers
extends RefCounted
## Bits das camadas de física 3D (nomes em project.godot → layer_names/3d_physics).

const WORLD := 1 << 0
const PLAYER := 1 << 1
const CREATURES := 1 << 2
const INTERACTABLES := 1 << 3
const STRUCTURES := 1 << 4
const CAMERA_BLOCKERS := 1 << 5
