LoadOpponentTrainerAndPokemon:
	ldh a, [rWBK]
	push af
	ld a, BANK(wBT_OTTrainer)
	ldh [rWBK], a

	; Fill wBT_OTTrainer with zeros
	xor a
	ld hl, wBT_OTTrainer
	ld bc, BATTLE_TOWER_STRUCT_LENGTH
	call ByteFill

	; Set wBT_OTTrainer as start address to write the following data to
	ld de, wBT_OTTrainer

	ldh a, [hRandomAdd]
	ld b, a
.resample ; loop to find a random trainer
	call Random
	ldh a, [hRandomAdd]
	add b
	ld b, a ; b contains the nr of the trainer
	maskbits BATTLETOWER_NUM_UNIQUE_TRAINERS
	cp BATTLETOWER_NUM_UNIQUE_TRAINERS
	jr nc, .resample
	ld b, a

	ld a, BANK(sBTTrainers)
	call OpenSRAM

	ld c, BATTLETOWER_STREAK_LENGTH
	ld hl, sBTTrainers
.next_trainer
	ld a, [hli]
	cp b
	jr z, .resample
	dec c
	jr nz, .next_trainer ; c <= 7  initialise all 7 trainers?

	ld hl, sBTTrainers
	ld a, [sNrOfBeatenBattleTowerTrainers]
	ld c, a
	ld a, b
	ld b, 0
	add hl, bc
	ld [hl], a

	call CloseSRAM

	push af
; Copy name (10 bytes) and class (1 byte) of trainer
	ld hl, BattleTowerTrainers
	ld bc, NAME_LENGTH
	call AddNTimes
	ld bc, NAME_LENGTH
	call CopyBytes

	call LoadRandomBattleTowerMon
	pop af

	ld hl, BattleTowerTrainerData
	ld bc, BATTLETOWER_TRAINERDATALENGTH
	call AddNTimes
	ld bc, BATTLETOWER_TRAINERDATALENGTH
.copy_bt_trainer_data_loop
	ld a, BANK(BattleTowerTrainerData)
	call GetFarByte
	ld [de], a
	inc hl
	inc de
	dec bc
	ld a, b
	or c
	jr nz, .copy_bt_trainer_data_loop

	pop af
	ldh [rWBK], a

	ret

LoadRandomBattleTowerMon:
	ld c, BATTLETOWER_PARTY_LENGTH
.loop
	push bc
	ld a, BANK(sBTMonOfTrainers)
	call OpenSRAM

.FindARandomBattleTowerMon:
	ld a, [wBTChoiceOfLvlGroup]
	call GetRandomBattleTowerSet

	; Check if the species was already loaded before,
	; in the current team and the 2 previous teams
	ld b, [hl]
	ld a, [wBT_OTMon1]
	cp b
	jr z, .FindARandomBattleTowerMon
	ld a, [wBT_OTMon2]
	cp b
	jr z, .FindARandomBattleTowerMon
	ld a, [wBT_OTMon3]
	cp b
	jr z, .FindARandomBattleTowerMon
	ld a, [sBTMonPrevTrainer1]
	cp b
	jr z, .FindARandomBattleTowerMon
	ld a, [sBTMonPrevTrainer2]
	cp b
	jr z, .FindARandomBattleTowerMon
	ld a, [sBTMonPrevTrainer3]
	cp b
	jr z, .FindARandomBattleTowerMon
	ld a, [sBTMonPrevPrevTrainer1]
	cp b
	jr z, .FindARandomBattleTowerMon
	ld a, [sBTMonPrevPrevTrainer2]
	cp b
	jr z, .FindARandomBattleTowerMon
	ld a, [sBTMonPrevPrevTrainer3]
	cp b
	jr z, .FindARandomBattleTowerMon

	call ExpandBattleTowerSet
	ld h, d
	ld l, e

	; the nickname is the species name
	; preserve whatever is in wNamedObjectIndex
	ld a, [wNamedObjectIndex]
	push af
	ld a, [hl]
	ld [wNamedObjectIndex], a
	ld bc, PARTYMON_STRUCT_LENGTH
	add hl, bc
	push hl
	call GetPokemonName
	ld h, d
	ld l, e
	pop de
	ld bc, MON_NAME_LENGTH
	call CopyBytes
	; de now points to the next mon
	pop af
	ld [wNamedObjectIndex], a

	pop bc
	dec c
	jp nz, .loop

	ld a, [sBTMonPrevTrainer1]
	ld [sBTMonPrevPrevTrainer1], a
	ld a, [sBTMonPrevTrainer2]
	ld [sBTMonPrevPrevTrainer2], a
	ld a, [sBTMonPrevTrainer3]
	ld [sBTMonPrevPrevTrainer3], a
	ld a, [wBT_OTMon1]
	ld [sBTMonPrevTrainer1], a
	ld a, [wBT_OTMon2]
	ld [sBTMonPrevTrainer2], a
	ld a, [wBT_OTMon3]
	ld [sBTMonPrevTrainer3], a
	call CloseSRAM
	ret

GetRandomBattleTowerSet:
; Return a pointer in hl to a random set from tier a (BATTLETOWER_TIER_*).
; Preserves de.
	; c = number of sets in the tier, hl = its first set
	dec a
	ld hl, BattleTowerTiers
	ld bc, 3
	call AddNTimes
	ld a, [hli]
	ld c, a
	ld a, [hli]
	ld h, [hl]
	ld l, a

	ldh a, [hRandomAdd]
	ld b, a
.resample
	call Random
	ldh a, [hRandomAdd]
	add b
	ld b, a
	cp c
	jr nc, .resample

	ld bc, BATTLETOWER_MON_STRUCT_LENGTH
	jp AddNTimes

ExpandBattleTowerSet:
; Expand the custom struct at hl into the party struct at de. Preserves de.
; Only the fields that vary are set here. The rest are derived in
; InitBattleTowerMon, since GetBaseData and wCurPartyLevel can't be used
; while the WRAM bank of wBT_OTTrainer is loaded.
	push de
	; species, item and moves are contiguous in both structs
	ld bc, MON_MOVES + NUM_MOVES
	call CopyBytes
	ld b, h
	ld c, l
	ld hl, MON_DVS - (MON_MOVES + NUM_MOVES)
	add hl, de
	ld a, [bc]
	ld [hli], a
	inc bc
	ld a, [bc]
	ld [hl], a
	pop de

	ld hl, MON_LEVEL
	add hl, de
	ld [hl], BATTLETOWER_LEVEL
	ret

GiveRentalTeam:
; Replace the player's party with random sets from tier [wScriptVar].
	; Clear the whole party first, so nothing is left over from the old one
	ld hl, wPartyCount
	ld bc, wPartyMonNicknamesEnd - wPartyCount
	xor a
	call ByteFill
	ld a, BATTLETOWER_PARTY_LENGTH
	ld [wPartyCount], a
	ld a, -1
	ld [wPartySpecies + BATTLETOWER_PARTY_LENGTH], a

	ld de, wPartyMon1
	xor a
.loop
	ld [wCurPartyMon], a
.reroll
	ld a, [wScriptVar]
	call GetRandomBattleTowerSet
	; Every species in the team must be different
	ld a, [hl]
	ld b, a
	push hl
	ld hl, wPartySpecies
	ld c, BATTLETOWER_PARTY_LENGTH
.check_species
	ld a, [hli]
	cp b
	jr z, .duplicate
	dec c
	jr nz, .check_species
	pop hl
	call ExpandBattleTowerSet

	; Species list
	ld a, [wCurPartyMon]
	ld c, a
	ld b, 0
	ld hl, wPartySpecies
	add hl, bc
	ld a, [de]
	ld [hl], a

	; OT ID
	ld hl, MON_OT_ID
	add hl, de
	ld a, [wPlayerID]
	ld [hli], a
	ld a, [wPlayerID + 1]
	ld [hl], a

	; PP, stat exp, happiness, stats and HP
	push de
	ld b, d
	ld c, e
	farcall InitBattleTowerMon

	; Exp must match the level, or it would change when using the PC
	; InitBattleTowerMon already loaded the base data
	ld d, BATTLETOWER_LEVEL
	farcall CalcExpAtLevel
	pop de
	push de
	ld hl, MON_EXP
	add hl, de
	ldh a, [hProduct + 1]
	ld [hli], a
	ldh a, [hProduct + 2]
	ld [hli], a
	ldh a, [hProduct + 3]
	ld [hl], a

	; OT name
	ld a, [de]
	ld [wNamedObjectIndex], a
	ld hl, wPartyMonOTs
	ld a, [wCurPartyMon]
	call SkipNames
	ld d, h
	ld e, l
	ld hl, wPlayerName
	ld bc, NAME_LENGTH
	call CopyBytes

	; Nickname
	call GetPokemonName
	ld hl, wPartyMonNicknames
	ld a, [wCurPartyMon]
	call SkipNames
	ld d, h
	ld e, l
	ld hl, wStringBuffer1
	ld bc, MON_NAME_LENGTH
	call CopyBytes

	pop hl
	ld bc, PARTYMON_STRUCT_LENGTH
	add hl, bc
	ld d, h
	ld e, l
	ld a, [wCurPartyMon]
	inc a
	cp BATTLETOWER_PARTY_LENGTH
	jp c, .loop
	ret

.duplicate
	pop hl
	jp .reroll

INCLUDE "data/battle_tower/classes.asm"

INCLUDE "data/battle_tower/parties.asm"
