@tool
extends EditorScript
## Abrir este archivo en el editor de scripts y Archivo > Ejecutar (Ctrl+Shift+X)
## para volver a generar res://Animaciones/*.res despues de tocar los numeros.

func _run() -> void:
	ProceduralAnimations.generate_all()
	EditorInterface.get_resource_filesystem().scan()
