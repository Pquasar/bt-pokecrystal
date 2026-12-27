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

; Copy name (10 bytes) and class (1 byte) of trainer
	ld hl, BattleTowerTrainers
	ld bc, NAME_LENGTH
	call AddNTimes
	ld bc, NAME_LENGTH
	call CopyBytes

	call LoadRandomBattleTowerMon

	pop af
	ldh [rWBK], a

	ret

LoadRandomBattleTowerMon:
; Copy BATTLETOWER_PARTY_LENGTH random sets to de.
	ld a, BANK(sBTMonOfTrainers)
	call OpenSRAM
	ld c, BATTLETOWER_PARTY_LENGTH
.loop
	push bc
.FindARandomBattleTowerMon:
	ld a, [wBTChoiceOfLvlGroup]
	call GetRandomBattleTowerSet

	; Check if the species was already loaded before,
	; in the current team and the 2 previous teams
	ld b, [hl]
	push hl
	ld hl, wBT_OTMon1
	ld c, BATTLETOWER_PARTY_LENGTH
.check_team
	ld a, [hl]
	cp b
	jr z, .duplicate
	ld a, l
	add BATTLETOWER_MON_STRUCT_LENGTH
	ld l, a
	adc h
	sub l
	ld h, a
	dec c
	jr nz, .check_team

	ld hl, sBTMonOfTrainers
	ld c, BATTLETOWER_PARTY_LENGTH * 2
.check_previous_teams
	ld a, [hli]
	cp b
	jr z, .duplicate
	dec c
	jr nz, .check_previous_teams
	pop hl

	ld bc, BATTLETOWER_MON_STRUCT_LENGTH
	call CopyBytes
	; de now points to the next mon
	pop bc
	dec c
	jr nz, .loop

	; Remember this team and the previous one
	push de
	ld hl, sBTMonPrevTrainer1
	ld de, sBTMonPrevPrevTrainer1
	ld bc, BATTLETOWER_PARTY_LENGTH
	call CopyBytes
	ld hl, wBT_OTMon1
	ld de, sBTMonPrevTrainer1
	ld a, BATTLETOWER_PARTY_LENGTH
.save_species
	push af
	ld a, [hl]
	ld [de], a
	inc de
	ld bc, BATTLETOWER_MON_STRUCT_LENGTH
	add hl, bc
	pop af
	dec a
	jr nz, .save_species
	pop de
	call CloseSRAM
	ret

.duplicate
	pop hl
	jr .FindARandomBattleTowerMon

LoadBattleTowerOTParty:
; Expand the sets in wBT_OTTemp into the enemy party.
	ld hl, wOTPartyMon1
	ld bc, PARTYMON_STRUCT_LENGTH * BATTLETOWER_PARTY_LENGTH
	xor a
	call ByteFill
	ld a, BATTLETOWER_PARTY_LENGTH
	ld [wOTPartyCount], a
	ld a, -1
	ld [wOTPartySpecies + BATTLETOWER_PARTY_LENGTH], a

	ld hl, wBT_OTTempMon1
	ld de, wOTPartyMon1
	xor a
.loop
	ld [wCurPartyMon], a
	push hl
	call ExpandBattleTowerSet

	; Species list
	ld a, [wCurPartyMon]
	ld c, a
	ld b, 0
	ld hl, wOTPartySpecies
	add hl, bc
	ld a, [de]
	ld [hl], a

	push de
	ld b, d
	ld c, e
	call InitBattleTowerMon
	pop de
	push de

	; The nickname is the species name
	ld a, [de]
	ld [wNamedObjectIndex], a
	call GetPokemonName
	ld hl, wOTPartyMonNicknames
	ld a, [wCurPartyMon]
	call SkipNames
	ld d, h
	ld e, l
	ld hl, wStringBuffer1
	ld bc, MON_NAME_LENGTH
	call CopyBytes

	; Next mon
	pop hl
	ld bc, PARTYMON_STRUCT_LENGTH
	add hl, bc
	ld d, h
	ld e, l
	pop hl
	ld bc, BATTLETOWER_MON_STRUCT_LENGTH
	add hl, bc
	ld a, [wCurPartyMon]
	inc a
	cp BATTLETOWER_PARTY_LENGTH
	jr c, .loop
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
; InitBattleTowerMon derives the rest of the fields.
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

InitBattleTowerMon:
; Fill in the PP, stat exp, happiness, stats and HP of the party struct at bc.
; Its species, moves, DVs and level must already be set.
; PP
	ld hl, MON_PP
	add hl, bc
	ld d, h
	ld e, l
	ld hl, MON_MOVES
	add hl, bc
	push bc
	predef FillPP
	pop bc

; Max stat exp
	push bc
	ld hl, MON_STAT_EXP
	add hl, bc
	ld a, $ff
	ld bc, NUM_EXP_STATS * 2
	call ByteFill
	pop bc

; Max happiness
	ld hl, MON_HAPPINESS
	add hl, bc
	ld [hl], $ff

; Stats
	ld a, [bc]
	ld [wCurSpecies], a
	call GetBaseData
	ld hl, MON_LEVEL
	add hl, bc
	ld a, [hl]
	ld [wCurPartyLevel], a
	ld hl, MON_MAXHP
	add hl, bc
	ld d, h
	ld e, l
	ld hl, MON_STAT_EXP - 1
	add hl, bc
	push bc
	ld b, TRUE
	predef CalcMonStats
	pop bc

; Start at full HP
	ld hl, MON_MAXHP
	add hl, bc
	ld a, [hli]
	ld e, [hl]
	ld hl, MON_HP
	add hl, bc
	ld [hli], a
	ld [hl], e
	ret

SetBattleTowerMonExp:
; Set the exp of the party struct at de to match BATTLETOWER_LEVEL.
; The base data of its species must already be loaded. Preserves de.
	push de
	ld d, BATTLETOWER_LEVEL
	farcall CalcExpAtLevel
	pop de
	ld hl, MON_EXP
	add hl, de
	ldh a, [hProduct + 1]
	ld [hli], a
	ldh a, [hProduct + 2]
	ld [hli], a
	ldh a, [hProduct + 3]
	ld [hl], a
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
	call InitBattleTowerMon

	; Exp must match the level, or it would change when using the PC
	; InitBattleTowerMon already loaded the base data
	pop de
	push de
	call SetBattleTowerMonExp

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
