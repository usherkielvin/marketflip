class_name PesoLabel
extends Label
## Shows a money amount. All formatting goes through Money.format.


func set_amount(pesos: int) -> void:
	text = Money.format(pesos)
