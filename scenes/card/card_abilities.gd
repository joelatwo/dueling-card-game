extends Node
class_name CardAbility

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pass # Replace with function body.

func execute(user, target, game_state):
	push_error("Ability.execute() not implemented")

func increaseMyPower(card: CardUI, amount = 1):
	card.power += amount
	card.power_label.text = str(card.power)

# Discard Target Card
# Remove tokens from target card
# Decrease Target Card Power
# Increase Target Card Power
# This Encounter is a tie
# Win all ties
# Target Player Mills
# Target Player plays first
# Target Player Discards
# Target Player Draws
# Turn Wins into losses
# Target Combat wins an extra skirmish
# Copy the activated ability of the target card
# Double Card Rewards
# Prevent Next ability from being activated
# Clone an existing card
# Win the previous Encounter
# Win the next Encounter
# Mill All Cards in Target Player's Hand 
# Draw Cards
# Lords


# Past
# If you won the last Encounter, you win the battle

# Present
# Win the battle

# Future
# If you win the next Encounter, you win the battle