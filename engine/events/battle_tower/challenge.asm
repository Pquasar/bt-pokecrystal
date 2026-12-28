; The Battle Tower is a challenge of NUM_BATTLETOWER_ROUNDS rounds, each one
; BATTLETOWER_STREAK_LENGTH battles long. sBTChallengeRound counts the rounds
; beaten so far. Losing any battle resets it.

LoadBattleTowerRound:
; special
; Set up the current round (see data/battle_tower/challenge.asm).
; - wBTChoiceOfLvlGroup: enemy tier, with its name in wStringBuffer4
; - wScriptVar: rental tier, with its name in wStringBuffer5
; - wStringBuffer3: round number, starting from 1
	call GetBattleTowerRound
	ld c, a
	inc a
	ld [wStringBuffer3], a

	ld b, 0
	ld hl, BattleTowerChallengeRounds
	add hl, bc
	add hl, bc
	ld a, [hli]
	ld b, a
	ld a, [hl]
	ld [wScriptVar], a
	ld de, wStringBuffer5
	push bc
	call .CopyTierName
	pop bc

	ldh a, [rWBK]
	push af
	ld a, BANK(wBTChoiceOfLvlGroup)
	ldh [rWBK], a
	ld a, b
	ld [wBTChoiceOfLvlGroup], a
	pop af
	ldh [rWBK], a

	ld a, b
	ld de, wStringBuffer4
	; fallthrough

.CopyTierName:
	dec a
	ld hl, BattleTowerTierNames
	ld bc, BATTLETOWER_TIER_NAME_LENGTH
	call AddNTimes
	ld bc, BATTLETOWER_TIER_NAME_LENGTH
	jp CopyBytes

GetBattleTowerRound:
; Return the current round in a, starting from 0.
; Before the first save, SRAM still belongs to the old save file
	ld a, [wSavedAtLeastOnce]
	and a
	ret z
	ld a, BANK(sBTChallengeRound)
	call OpenSRAM
	ld a, [sBTChallengeRound]
	call CloseSRAM
; Older save files may have garbage here
	cp NUM_BATTLETOWER_ROUNDS
	ret c
	xor a
	ret

BattleTowerChallengeWon:
; Called after winning a battle. Put the number of the next one in
; wStringBuffer3, or move to the next round if that was the last battle in it.
	call GetBattleTowerRound
	ld b, a
	ld a, [wNrOfBeatenBattleTowerTrainers]
	cp BATTLETOWER_STREAK_LENGTH
	jr nc, .next_round

	push af
	ld a, b
	ld hl, 0
	ld bc, BATTLETOWER_STREAK_LENGTH
	call AddNTimes
	pop af
	add l
	inc a
	ld [wStringBuffer3], a
	ret

.next_round
	ld a, b
	inc a
	cp NUM_BATTLETOWER_ROUNDS
	jr c, SetBattleTowerRound
; That was the last round, so start over
	; fallthrough

BattleTowerChallengeLost:
	xor a
	; fallthrough

SetBattleTowerRound:
	push af
	ld a, BANK(sBTChallengeRound)
	call OpenSRAM
	pop af
	ld [sBTChallengeRound], a
	jp CloseSRAM

INCLUDE "data/battle_tower/challenge.asm"
