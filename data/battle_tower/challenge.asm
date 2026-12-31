MACRO challenge_round
; enemy tier, rental tier
	assert (\1) >= 1 && (\1) <= NUM_BATTLETOWER_TIERS
	assert (\2) >= 1 && (\2) <= NUM_BATTLETOWER_TIERS
	db \1, \2
ENDM

BattleTowerChallengeRounds:
; Each round is BATTLETOWER_STREAK_LENGTH battles long.
	table_width 2
	challenge_round BATTLETOWER_TIER_PU,   BATTLETOWER_TIER_PU   ; battles 1-10
	challenge_round BATTLETOWER_TIER_NU,   BATTLETOWER_TIER_NU   ; battles 11-20
	challenge_round BATTLETOWER_TIER_UU,   BATTLETOWER_TIER_UU   ; battles 21-30
	challenge_round BATTLETOWER_TIER_OU,   BATTLETOWER_TIER_OU   ; battles 31-40
	challenge_round BATTLETOWER_TIER_UBER, BATTLETOWER_TIER_UBER ; battles 41-50
; Free play (TODO: rentals get weaker as enemies get stronger)
	assert_table_length NUM_BATTLETOWER_MAIN_ROUNDS
rept NUM_BATTLETOWER_ROUNDS - NUM_BATTLETOWER_MAIN_ROUNDS
	challenge_round BATTLETOWER_TIER_NU, BATTLETOWER_TIER_NU
endr
	assert_table_length NUM_BATTLETOWER_ROUNDS

BattleTowerTierNames:
; entries correspond to BATTLETOWER_TIER_* constants
	table_width BATTLETOWER_TIER_NAME_LENGTH
	dname "PU",   BATTLETOWER_TIER_NAME_LENGTH
	dname "NU",   BATTLETOWER_TIER_NAME_LENGTH
	dname "UU",   BATTLETOWER_TIER_NAME_LENGTH
	dname "OU",   BATTLETOWER_TIER_NAME_LENGTH
	dname "UBER", BATTLETOWER_TIER_NAME_LENGTH
	assert_table_length NUM_BATTLETOWER_TIERS
