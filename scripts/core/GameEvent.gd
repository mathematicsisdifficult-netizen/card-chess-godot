class_name GameEvent
extends RefCounted

## 엔진(GameEngine)이 상태 변경 후 연출 레이어(EventQueuePlayer)로 전달하는 단일 이벤트.
## 로직은 즉시 완료되고, 화면은 이 이벤트 배열을 순서대로 비동기(await) 재생한다.
##
## [절대 규칙]
## GameEvent를 만들어 화면에 보이는 효과를 내려면 아래 중 최소 1개는 반드시 payload에 넣어라:
##  - ATTACK -> attack_style
##  - DAMAGE -> damage_source
##  - SUMMON -> fx_tag
##  - train MOVE / track BUFF -> axis
## 없으면 generic VFX로 보이며, 그것은 버그다.

enum Type {
	GAME_START,
	TURN_START,
	PHASE_CHANGE,
	DRAW_CARD,
	SUMMON,
	MOVE,
	ATTACK,
	DAMAGE,
	HEAL,
	BUFF,
	GROW,
	PROMOTE,
	DESTROY,
	SPELL_CAST,
	CAPTURE_UPDATE,
	LOG,
	GAME_OVER,
}

var type: Type
var payload: Dictionary = {}
# payload의 원본 참조는 유지하고, 연출에는 해당 이벤트 발생 직후의 수치를 사용한다.
var display_card: CardData


func _init(p_type: Type, p_payload: Dictionary = {}) -> void:
	type = p_type
	payload = p_payload
	if type in [Type.SUMMON, Type.MOVE, Type.ATTACK, Type.DAMAGE, Type.HEAL, Type.BUFF, Type.GROW, Type.PROMOTE]:
		var card := payload.get("attacker" if type == Type.ATTACK else "card") as CardData
		if card != null:
			display_card = card.clone_runtime()


static func make(p_type: Type, p_payload: Dictionary = {}) -> GameEvent:
	return GameEvent.new(p_type, p_payload)


func _to_string() -> String:
	return "GameEvent(%s, %s)" % [Type.keys()[type], str(payload)]
