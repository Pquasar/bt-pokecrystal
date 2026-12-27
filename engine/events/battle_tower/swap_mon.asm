BattleTowerSwapMon:
; special
; Let the player swap one of their party mons for one of the mons of the
; trainer they just defeated.
; Returns TRUE in wScriptVar if a swap was made (and the name of the new mon
; in wStringBuffer4), or FALSE if the player backed out.
	xor a ; FALSE
	ld [wScriptVar], a
	call LoadDefeatedBattleTowerParty
	call DisableSpriteUpdates
	ld a, 1
	ld [wPartyMenuCursor], a

.choose_theirs
; The party menu and stats screen only know about the player's party,
; so put the trainer's party there while the player is looking at it.
	call ExchangePartyWithOTParty
	ld a, PARTYMENUACTION_BT_TAKE
	call SelectBattleTowerSwapMon
	push af
	call ExchangePartyWithOTParty
	pop af
	jr c, .done

	ld a, [wCurPartyMon]
	push af ; which mon to take
	ld a, 1
	ld [wPartyMenuCursor], a
.choose_ours
	ld a, PARTYMENUACTION_BT_REPLACE
	call SelectBattleTowerSwapMon
	jr c, .back
	pop bc
	push bc ; b = their mon
	ld a, [wCurPartyMon]
	ld c, a ; c = our mon
	call CheckBattleTowerSwapSpecies
	jr nc, .swap
	ld hl, .SameSpeciesText
	call PrintText
	jr .choose_ours

.back
; Return to the trainer's party, with the cursor where it was
	pop af
	inc a
	ld [wPartyMenuCursor], a
	jr .choose_theirs

.swap
	pop af
	call TakeBattleTowerMon
; RunBattleTowerTrainer reloads the party from the save file after every
; battle, so the new party has to be written there too.
	farcall SaveAfterLinkTrade
	ld a, TRUE
	ld [wScriptVar], a

.done
	jp ReturnToMapWithSpeechTextbox

.SameSpeciesText:
	text_far _BattleTowerSwapSameSpeciesText
	text_end

LoadDefeatedBattleTowerParty:
; Rebuild the enemy party from the trainer's original sets, because the
; battle may have used up items, changed moves, etc.
	ldh a, [rWBK]
	push af
	ld a, BANK(wBT_OTTrainer)
	ldh [rWBK], a
	ld hl, wBT_OTTrainer
	ld de, wBT_OTTemp
	ld bc, BATTLE_TOWER_STRUCT_LENGTH
	call CopyBytes
	pop af
	ldh [rWBK], a

	call LoadBattleTowerOTParty

; The enemy party has no OT names or exp, but the stats screen shows them
	xor a
.loop
	ld [wCurPartyMon], a
	ld hl, wOTPartyMonOTs
	call SkipNames
	ld d, h
	ld e, l
	ld hl, wBT_OTTempName
	ld bc, NAME_LENGTH - 1
	call CopyBytes
	ld a, '@'
	ld [de], a

	ld a, [wCurPartyMon]
	ld hl, wOTPartyMon1
	call GetPartyLocation
	ld a, [hl]
	ld [wCurSpecies], a
	ld d, h
	ld e, l
	call GetBaseData
	call SetBattleTowerMonExp

	ld a, [wCurPartyMon]
	inc a
	cp BATTLETOWER_PARTY_LENGTH
	jr c, .loop
	ret

ExchangePartyWithOTParty:
; Exchange the player's whole party with the enemy party.
	assert wPartyMons - wPartyCount == wOTPartyMons - wOTPartyCount
	assert wPartyMonOTs - wPartyCount == wOTPartyMonOTs - wOTPartyCount
	assert wPartyMonNicknames - wPartyCount == wOTPartyMonNicknames - wOTPartyCount
	assert wPartyMonNicknamesEnd - wPartyCount == wOTPartyDataEnd - wOTPartyCount
	assert BANK(wPartyCount) == BANK(wOTPartyCount)
	ld hl, wPartyCount
	ld de, wOTPartyCount
	ld bc, wPartyMonNicknamesEnd - wPartyCount
.loop
	push bc
	ld a, [de]
	ld b, [hl]
	ld [hli], a
	ld a, b
	ld [de], a
	inc de
	pop bc
	dec bc
	ld a, b
	or c
	jr nz, .loop
	ret

SelectBattleTowerSwapMon:
; Show the party menu with prompt a (PARTYMENUACTION_*), then a
; SWITCH/STATS/CANCEL menu for the chosen mon.
; Return the choice in wCurPartyMon, or carry if the player backed out.
	ld [wPartyMenuActionText], a
.redraw
	call ClearBGPalettes
	farcall InitPartyMenuLayout
	call WaitBGMap
	ld b, SCGB_PARTY_MENU
	call GetSGBLayout
	call SetDefaultBGPAndOBP
	call DelayFrame
	farcall PartyMenuSelect
	ret c

	farcall FreezeMonIcons
	call LoadStandardMenuHeader
	farcall BattleMonMenu
	ld a, [wMenuCursorY]
	jr nc, .got_choice
	ld a, 3 ; B button is the same as CANCEL
.got_choice
	push af
	call ExitMenu
	pop af
	cp 1 ; SWITCH
	ret z ; no carry
	cp 2 ; STATS
	jr nz, .redraw

	call ClearSprites
	xor a ; PARTYMON
	ld [wMonType], a
	call LowVolume
	predef StatsScreenInit
	call MaxVolume
	jr .redraw

CheckBattleTowerSwapSpecies:
; Return carry if replacing party mon c with enemy mon b would leave
; the player with two mons of the same species.
	ld e, b
	ld d, 0
	ld hl, wOTPartySpecies
	add hl, de
	ld d, [hl]
	ld hl, wPartySpecies
	ld a, [wPartyCount]
	ld e, a
	ld b, 0
.loop
	ld a, [hli]
	cp d
	jr nz, .next
	ld a, b
	cp c
	jr nz, .duplicate ; the mon being replaced doesn't count
.next
	inc b
	dec e
	jr nz, .loop
	and a
	ret

.duplicate
	scf
	ret

TakeBattleTowerMon:
; Overwrite party mon [wCurPartyMon] with enemy mon a.
	ld b, a
	push bc
	ld hl, wOTPartyMon1
	call GetPartyLocation
	push hl
	ld a, [wCurPartyMon]
	ld hl, wPartyMon1
	call GetPartyLocation
	ld d, h
	ld e, l
	pop hl
	push de
	ld bc, PARTYMON_STRUCT_LENGTH
	call CopyBytes
	pop de

	; It belongs to the player now, like the rental mons
	ld hl, MON_OT_ID
	add hl, de
	ld a, [wPlayerID]
	ld [hli], a
	ld a, [wPlayerID + 1]
	ld [hl], a

	; Species list
	ld a, [wCurPartyMon]
	ld c, a
	ld b, 0
	ld hl, wPartySpecies
	add hl, bc
	ld a, [de]
	ld [hl], a

	; OT name
	ld a, [wCurPartyMon]
	ld hl, wPartyMonOTs
	call SkipNames
	ld d, h
	ld e, l
	ld hl, wPlayerName
	ld bc, NAME_LENGTH
	call CopyBytes

	; Nickname
	ld a, [wCurPartyMon]
	ld hl, wPartyMonNicknames
	call SkipNames
	ld d, h
	ld e, l
	pop bc
	ld a, b
	ld hl, wOTPartyMonNicknames
	call SkipNames
	push hl
	ld bc, MON_NAME_LENGTH
	call CopyBytes
	pop hl
	ld de, wStringBuffer4
	ld bc, MON_NAME_LENGTH
	jp CopyBytes
