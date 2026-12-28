MACRO battle_tower_tier
; number of sets, pointer to the sets
	assert (\1.End - \1) % BATTLETOWER_MON_STRUCT_LENGTH == 0, "\1 has an incomplete set"
	assert (\1.End - \1) / BATTLETOWER_MON_STRUCT_LENGTH <= 255, "\1 has more than 255 sets"
	db (\1.End - \1) / BATTLETOWER_MON_STRUCT_LENGTH
	dw \1
ENDM

BattleTowerTiers:
; entries correspond to BATTLETOWER_TIER_* constants
	table_width 3
	battle_tower_tier BattleTowerMonsPU
	battle_tower_tier BattleTowerMonsNU
	battle_tower_tier BattleTowerMonsUU
	battle_tower_tier BattleTowerMonsOU
	battle_tower_tier BattleTowerMonsUber
	assert_table_length NUM_BATTLETOWER_TIERS

BattleTowerMonsPU:
INCLUDE "data/battle_tower/tiers/pu.asm"
.End:

BattleTowerMonsNU:
INCLUDE "data/battle_tower/tiers/nu.asm"
.End:

BattleTowerMonsUU:
INCLUDE "data/battle_tower/tiers/uu.asm"
.End:

BattleTowerMonsOU:
INCLUDE "data/battle_tower/tiers/ou.asm"
.End:

BattleTowerMonsUber:
INCLUDE "data/battle_tower/tiers/uber.asm"
.End:
	