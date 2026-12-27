; Decide when the AI should switch, and which benched mon it should send in,
; using real damage calcs.

DEF AI_SWITCH_SAFE_POINTS EQU 8 ; must be more than all other points combined

; Lowest score (see AIScoreSwitchCandidate) worth switching to
DEF AI_SWITCH_MIN_FORCED EQU 1 ; anyone
DEF AI_SWITCH_MIN_DANGER EQU AI_SWITCH_SAFE_POINTS ; gets to attack
DEF AI_SWITCH_MIN_LOSING EQU AI_SWITCH_SAFE_POINTS + 6 ; wins the matchup

; How much better the matchup must be if the active mon isn't in trouble
DEF AI_SWITCH_MIN_GAIN EQU 3

; Times that the AI may choose to switch the same mon out in a battle
DEF AI_SWITCH_LIMIT EQU 2

; A predicted move may do this much of a mon's max HP as it switches in
; (1 = half, 2 = a quarter, 3 = an eighth)
DEF AI_SWITCH_MAX_HIT EQU 2

DEF AI_SWITCH_TOXIC_COUNT EQU 3 ; higher would rarely pass the HP check

AICheckSwitch:
; Decide whether the AI wants to switch this turn, and to which mon.
; Return the urgency and party index in wEnemySwitchMonParam, or 0 to stay in.
	ld hl, wEnemyMoveStruct
	ld de, wAISwitchBackupMoves
	ld bc, MOVE_LENGTH * 2
	call CopyBytes
	xor a
	ld [wEnemySwitchMonParam], a
	ld [wAICalculationFlags], a
	ld [wAIPredictedMove], a

	call AIGetSwitchReason
	jr nc, .done

	ld hl, wAICalculationFlags
	ld a, [wAIPredictedMove]
	and a
	jr z, .no_prediction
; First look for a mon that can come in on the predicted move
	set AI_PREDICTED_HIT_F, [hl]
	push de
	call AIFindBestSwitch
	pop de
	ld a, c
	cp d
	jr nc, .found
	ld hl, wAICalculationFlags
	bit AI_PIVOT_ONLY_F, [hl]
	jr nz, .done
; Else, be ready for anything
.no_prediction
	ld [hl], 1 << AI_FREE_HIT_F
	push de
	call AIFindBestSwitch
	pop de
	ld a, c
	cp d
	jr c, .done
.found
	ld a, e
	or b
	ld [wEnemySwitchMonParam], a

.done
	ld hl, wAISwitchBackupMoves
	ld de, wEnemyMoveStruct
	ld bc, MOVE_LENGTH * 2
	jp CopyBytes

AIGetSwitchReason:
; Return carry if the active mon wants out, with
; the urgency in e and the lowest acceptable score * 8 in d.
	ld hl, wAISwitchCooldown
	ld b, [hl]
	ld [hl], FALSE

; Will it faint to Perish Song this turn?
	ld a, [wEnemySubStatus1]
	bit SUBSTATUS_PERISH, a
	jr z, .no_perish
	ld a, [wEnemyPerishCount]
	dec a
	lb de, AI_SWITCH_MIN_FORCED * 8, AI_SWITCH_FORCED
	jr z, .yes
.no_perish

; Don't switch twice in a row
	ld a, b
	and a
	ret nz
; If the player isn't attacking, there's time to act first
	ld a, [wPlayerIsSwitching]
	and a
	ret nz
	ld a, [wPlayerSubStatus4]
	and 1 << SUBSTATUS_RECHARGE
	ret nz
	ld a, [wBattleMonStatus]
	and 1 << FRZ | SLP_MASK
	ret nz
	ld a, [wEnemySubStatus4]
	and 1 << SUBSTATUS_SUBSTITUTE
	ret nz
; Don't keep pulling the same mon out
	call AIGetSwitchCount
	ld a, [hl]
	cp AI_SWITCH_LIMIT
	ret nc

	call AIPredictPlayerMove
; Not worth saving at low HP, unless another mon can come in unharmed.
; If it faints, the next mon comes in for free.
	call AICheckEnemyHalfHP
	jr c, .enough_hp
	ld a, [wAIPredictedMove]
	and a
	ret z
	ld hl, wAICalculationFlags
	set AI_IMMUNE_ONLY_F, [hl]
	set AI_PIVOT_ONLY_F, [hl]
.enough_hp
	call .CheckTrouble
	ld hl, wAICalculationFlags
	jr c, .check_predicted_ko

; It's doing fine, so only move to a better matchup if it's likely to be safe
	ld a, [wAIPredictedMove]
	and a
	ret z
; Being asleep is fine if it has Sleep Talk
	ld a, [wEnemyMonStatus]
	and 1 << FRZ | SLP_MASK
	jr z, .awake
	ld a, c ; FALSE if it can act
	and a
	ret z
.awake
; Don't throw away good stat boosts
	ld hl, wEnemyStatLevels
	ld b, NUM_LEVEL_STATS - 1
.boost_loop
	ld a, [hli]
	cp BASE_STAT_LEVEL + 2
	jr nc, .boosted
	dec b
	jr nz, .boost_loop
	call AIScoreSwitchCandidate ; score the active mon
	and -1 << 3
	cp AI_SWITCH_MIN_LOSING * 8
	ret nc
	ld hl, wAICalculationFlags
	set AI_PIVOT_ONLY_F, [hl]
	lb de, AI_SWITCH_MIN_LOSING * 8, AI_SWITCH_LOSING
	add AI_SWITCH_MIN_GAIN * 8
	cp d
	jr c, .check_predicted_ko
	ld d, a
.check_predicted_ko
	bit AI_PREDICTED_KO_F, [hl]
	jr z, .yes
	ld e, AI_SWITCH_DANGER
.yes
	scf
	ret

.boosted
	and a
	ret

.CheckTrouble:
; Can it act at all?
	ld c, FALSE
	ld a, [wEnemyMonStatus]
	and 1 << FRZ | SLP_MASK
	jr z, .can_act
	ld b, EFFECT_SLEEP_TALK
	push bc
	call AIHasMoveEffect
	pop bc
	jr c, .can_act
	inc c
.can_act

; Can the player even 2HKO it?
	call CanPlayerTHKO
	jr nc, .check_toxic
; Would it faint before it can attack?
	call CanPlayerOHKO
	jr nc, .check_losing
	lb de, AI_SWITCH_MIN_DANGER * 8, AI_SWITCH_DANGER
	ld a, c
	and a
	jr nz, .yes
	call AICompareSpeed
	jr c, .check_losing
	ld hl, wAICalculationFlags
	set AI_PRIORITY_ONLY_F, [hl]
	call CanAIOHKO
	res AI_PRIORITY_ONLY_F, [hl]
	jr nc, .yes
; Take the KO
	xor a
	ld [wAIPredictedMove], a
	ret

.check_losing
; It can be 2HKO'd. Can it do the same?
	lb de, AI_SWITCH_MIN_LOSING * 8, AI_SWITCH_LOSING
	ld a, c
	and a
	jr nz, .yes
	call CanAITHKO
	jr nc, .yes

.check_toxic
; Is Toxic about to wear it down?
	lb de, AI_SWITCH_MIN_LOSING * 8, AI_SWITCH_LOSING
	ld a, [wEnemySubStatus5]
	and 1 << SUBSTATUS_TOXIC ; clears carry
	ret z
	ld a, [wEnemyToxicCount]
	cp AI_SWITCH_TOXIC_COUNT
	ccf
	ret

AIGetSwitchCount:
; Return the active mon's entry in wAISwitchCounts in hl.
	ld a, [wCurOTMon]
	ld hl, wAISwitchCounts
	ld c, a
	ld b, 0
	add hl, bc
	ret

AIPredictPlayerMove:
; Guess the player's next move from the ones that the active mon has shown, and
; put it in wAIPredictedMove. Set AI_PREDICTED_KO_F if it would KO the enemy.
; - If any would KO, expect the last move used if it's one of them, or the first.
; - Else, expect the last move used, unless another one does more damage.
	ld de, wPlayerUsedMoves
	lb bc, NUM_MOVES, 0 ; c = most damaging move
	ld hl, 0 ; its damage
.loop
	ld a, [de]
	and a
	jr z, .done
	push de
	push bc
	push hl
	call AIPlayerMoveDamage
	pop hl
	pop bc
	ld a, d
	cp h
	jr nz, .compared
	ld a, e
	cp l
.compared
	jr c, .worse
	jr nz, .better
; Same damage, or both would KO
	pop de
	push de
	ld a, [de]
	push hl
	ld hl, wLastPlayerMove
	cp [hl]
	pop hl
	jr nz, .worse
	ld d, h
	ld e, l
.better
	ld h, d
	ld l, e
	pop de
	ld a, [de]
	ld c, a
	jr .next
.worse
	pop de
.next
	inc de
	dec b
	jr nz, .loop
.done

	ld a, h
	or l
	ret z
	ld a, [wEnemyMonHP]
	cp h
	jr nz, .no_ko
	ld a, [wEnemyMonHP + 1]
	cp l
	jr nz, .no_ko
	ld hl, wAICalculationFlags
	set AI_PREDICTED_KO_F, [hl]
	jr .predict
.no_ko
	ld a, [wLastPlayerMove]
	cp c
	ret nz
.predict
	ld a, c
	ld [wAIPredictedMove], a
	ret

AIPlayerMoveDamage:
; Return in de the damage of the player's move a to the
; mon in wEnemyMon, up to its current HP.
	call AIGetPlayerMove
	ld a, [wPlayerMoveStruct + MOVE_POWER]
	and a
	jr z, .none
	ld a, [wPlayerMoveStruct + MOVE_EFFECT]
	ld hl, ExcludeOHKOTHKO
	ld de, 1
	call IsInArray
	jr c, .none
	xor a
	ldh [hBattleTurn], a
	call AIDamageCalcForTurn
	ld a, 1
	ldh [hBattleTurn], a
	ld hl, wCurDamage
	ld a, [hli]
	ld d, a
	ld e, [hl]
	ld hl, wEnemyMonHP + 1
	ld a, [hld]
	sub e
	ld a, [hl]
	sbc d
	ret nc
	ld a, [hli]
	ld d, a
	ld e, [hl]
	ret

.none
	ld de, 0
	ret

AITakePredictedHit:
; Take wAIPredictedMove's damage from the switch candidate in wEnemyMon.
; Set its HP to 0 to rule it out if that's too much.
	ld a, [wAIPredictedMove]
	call AIPlayerMoveDamage
	ld a, [wAICalculationFlags]
	bit AI_IMMUNE_ONLY_F, a
	jr z, .take_hit
	ld a, d
	or e
	jr nz, .rule_out
.take_hit
	ld hl, wEnemyMonHP + 1
	ld a, [hl]
	sub e
	ld [hld], a
	ld a, [hl]
	sbc d
	ld [hl], a
rept AI_SWITCH_MAX_HIT
	sla e
	rl d
endr
	ld hl, wEnemyMonMaxHP + 1
	ld a, [hld]
	sub e
	ld a, [hl]
	sbc d
	ret nc
.rule_out
	xor a
	ld hl, wEnemyMonHP
	ld [hli], a
	ld [hl], a
	ret

AIFindBestSwitch:
; Score every healthy benched mon against the player's active mon.
; Each one is loaded into wEnemyMon in turn, so that the usual AI helpers
; (CanPlayerOHKO, CanAITHKO, AICompareSpeed...) work on it unchanged.
;
; Input: wAICalculationFlags (see constants/battle_constants.asm)
; - AI_FREE_HIT_F: the player gets a hit in on the mon before it can act
; - AI_PREDICTED_HIT_F: the mon takes wAIPredictedMove as it switches in,
;   and must be immune to it if AI_IMMUNE_ONLY_F is set
; - AI_KEEP_STAT_LEVELS_F: the mon inherits wEnemyStatLevels (Baton Pass)
; Output:
; - b: party index (0-5) of the best mon
; - c: its score * 8, plus a random tiebreaker. 0 if there are no other mons.
; - carry if that mon should get to attack before it faints
	ld a, [wCurPartyMon]
	push af
	ld a, [wTempEnemyMonSpecies]
	push af
	ld a, [wCurOTMon]
	push af

	ld hl, wEnemyMon
	ld de, wAISwitchBackupMon
	ld bc, wEnemyMonStructEnd - wEnemyMon
	call CopyBytes
	ld hl, wEnemyStats
	ld bc, NUM_BATTLE_STATS * 2
	call CopyBytes ; to wAISwitchBackupStats

	pop af
	push af
	ld e, a ; mon to skip
	ld d, 0 ; mon being scored
	ld bc, 0 ; best mon, best score
.loop
	ld a, d
	cp e
	jr z, .next
	ld [wCurPartyMon], a
	push de
	push bc
	ld hl, wOTPartyMon1HP
	call GetPartyLocation
	ld a, [hli]
	or [hl]
	jr z, .scored ; fainted
	callfar LoadAISwitchCandidate
	ld a, [wAICalculationFlags]
	bit AI_PREDICTED_HIT_F, a
	call nz, AITakePredictedHit
	call AIScoreSwitchCandidate
.scored
	pop bc
	pop de
	cp c
	jr c, .next
	jr z, .next
	ld c, a
	ld b, d
.next
	inc d
	ld a, [wOTPartyCount]
	cp d
	jr nz, .loop

; Put the active mon back
	push bc
	ld hl, wAISwitchBackupMon
	ld de, wEnemyMon
	ld bc, wEnemyMonStructEnd - wEnemyMon
	call CopyBytes
	ld de, wEnemyStats
	ld bc, NUM_BATTLE_STATS * 2
	call CopyBytes
	pop bc

	pop af
	ld [wCurOTMon], a
	pop af
	ld [wTempEnemyMonSpecies], a
	pop af
	ld [wCurPartyMon], a

	ld a, c
	cp AI_SWITCH_SAFE_POINTS * 8
	ccf
	ret

AIScoreSwitchCandidate:
; Score the mon in wEnemyMon. Return the score * 8 + a random tiebreaker in a.
;  +8 if it should get to attack before it faints
;  +3 if it can OHKO the player, or +2 if it can 2HKO
;  +3 if the player can't 2HKO it, or if it moves first and OHKOs
;  +1 if it's faster
	ld b, 0 ; score

; Fainting to Spikes, or coming in asleep or frozen, is a last resort
	ld hl, wEnemyMonHP
	ld a, [hli]
	or [hl]
	jr z, .done
	ld a, [wEnemyMonStatus]
	and 1 << FRZ | SLP_MASK
	jr nz, .done

	ld c, 0 ; 1 if faster, 2 if faster and can OHKO
	call AICompareSpeed
	jr nc, .slower
	inc b
	inc c
.slower

; Damage calcs are slow, so rule out a 2HKO before looking for an OHKO
	call CanAITHKO
	jr nc, .check_player
	inc b
	inc b
	call CanAIOHKO
	jr nc, .check_player
	inc b
	ld a, c
	and a
	jr z, .check_player
	inc c

.check_player
	ld hl, wAICalculationFlags
	call CanPlayerTHKO
	jr nc, .bulky
	call CanPlayerOHKO
	jr nc, .survives_a_hit
; Any free hit would KO it
	bit AI_FREE_HIT_F, [hl]
	jr nz, .done
	jr .must_be_faster

.survives_a_hit
; It can take one hit, but it may have to spend that on switching in
	bit AI_FREE_HIT_F, [hl]
	jr z, .safe
.must_be_faster
	ld a, c
	and a
	jr z, .done
.safe
	ld a, c
	cp 2
	jr nz, .add_safe
.bulky
	inc b
	inc b
	inc b
.add_safe
	ld a, b
	add AI_SWITCH_SAFE_POINTS
	ld b, a

.done
	inc b ; any healthy mon beats none
	call Random
	and %111
	ld c, a
	ld a, b
	add a
	add a
	add a
	or c
	ret
