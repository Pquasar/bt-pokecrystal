BattleTowerMons:
	table_width BATTLETOWER_MON_STRUCT_LENGTH

BattleTowerMonsPU:
INCLUDE "data/battle_tower/tiers/pu.asm"
	assert_table_length NUM_PU_MONS

BattleTowerMonsNU:
INCLUDE "data/battle_tower/tiers/nu.asm"
	assert_table_length NUM_PU_MONS + NUM_NU_MONS