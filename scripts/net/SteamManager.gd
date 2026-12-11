extends Node

## Steamworks 초기화 autoload 스텁.
## 실제 GodotSteam GDExtension이 없어도 프로젝트가 뜨도록 최소 인터페이스만 제공한다.

func ensure_initialized() -> bool:
	return false


func is_initialized() -> bool:
	return false
