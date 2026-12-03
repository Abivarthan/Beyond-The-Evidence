extends StaticBody3D
## Placeholder interactable object for Phase 1 raycast testing.

@export var prompt_text: String = "Press E / Tap to inspect"
@export var inspect_message: String = "Clue inspected: Suspicious mud marks on the box!"


func interact() -> String:
	print("[InteractableBox] ", inspect_message)
	return inspect_message
