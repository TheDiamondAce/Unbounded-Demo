extends Node

signal	 player_hp_changed(current_hp: int, max_hp: int)
signal boss_hp_changed(current_hp: int, max_hp: int)
signal boss_state_changed(new_state: String)

signal fight_ended(player_won: bool)
