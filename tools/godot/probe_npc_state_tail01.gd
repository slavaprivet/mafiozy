extends "res://scripts/npc/conversation01.gd"
## Diagnostic only. Refresh authoritative facts after generated history.
## No replacement replies, action execution, or game prompt integration.

func system_prompt() -> String:
	return (super.system_prompt()
		+ "\nПоследнее сообщение — запись с двумя полями: «сведения» содержит актуальные факты о тебе, "
		+ "«слова собеседника» содержит только чужую реплику. Факты важнее прежних догадок в разговоре. "
		+ "Ответь на реплику, не цитируя запись. Неизвестные деньги и имущество не равны нулю; "
		+ "профессия не доказывает владение инструментом. Недавние события неизвестны, если их нет в сведениях.")

func _messages_for(text: String) -> Array:
	var messages := super._messages_for(text)
	# Qwen3.5's pinned template requires system only at the beginning.
	# JSON serialization keeps visitor quotes inside the visitor field.
	messages[-1].content = JSON.stringify({"сведения": current_state(), "слова собеседника": text})
	return messages
