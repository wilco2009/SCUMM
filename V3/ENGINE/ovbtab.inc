; GENERADO por SCUMM/V3/TOOLS/gen_vmtables3.py: no editar a mano. Una version por juego: Monkey (--equ V4=1), Loom (--equ LOOM=1) e Indy3
                IF DEFINED V4
; GENERADO por SCUMM/V3/TOOLS/gen_vmtables3.py (OVB_HANDLERS): no editar a mano
                defs (256 - ($ & 255)) & 255
ovb_lo:
        defb 0 & 255   ; 00 stopObjectCode
        defb b_putActor & 255   ; 01 putActor
        defb b_startMusic & 255   ; 02 startMusic
        defb b_getActorRoom & 255   ; 03 getActorRoom
        defb 0 & 255   ; 04 isGreaterEqual
        defb 0 & 255   ; 05 drawObject
        defb b_getActorElevation & 255   ; 06 getActorElevation
        defb b_setState & 255   ; 07 setState
        defb 0 & 255   ; 08 isNotEqual
        defb b_faceActor & 255   ; 09 faceActor
        defb 0 & 255   ; 0A startScript
        defb 0 & 255   ; 0B getVerbEntrypoint
        defb 0 & 255   ; 0C resourceRoutines
        defb 0 & 255   ; 0D walkActorToActor
        defb b_putActorAtObject & 255   ; 0E putActorAtObject
        defb b_ifState & 255   ; 0F ifState
        defb b_getObjectOwner & 255   ; 10 getObjectOwner
        defb b_animateActor & 255   ; 11 animateActor
        defb b_panCameraTo & 255   ; 12 panCameraTo
        defb b_actorOps & 255   ; 13 actorOps
        defb b_print & 255   ; 14 print
        defb b_actorFromPos & 255   ; 15 actorFromPos
        defb 0 & 255   ; 16 getRandomNr
        defb 0 & 255   ; 17 and
        defb 0 & 255   ; 18 jumpRelative
        defb 0 & 255   ; 19 doSentence
        defb 0 & 255   ; 1A move
        defb 0 & 255   ; 1B multiply
        defb b_startSound & 255   ; 1C startSound
        defb b_ifClassOfIs & 255   ; 1D ifClassOfIs
        defb 0 & 255   ; 1E walkActorTo
        defb 0 & 255   ; 1F isActorInBox
        defb b_stopMusic & 255   ; 20 stopMusic
        defb b_putActor & 255   ; 21 putActor
        defb 0 & 255   ; 22 saveLoadGame
        defb b_getActorY & 255   ; 23 getActorY
        defb 0 & 255   ; 24 loadRoomWithEgo
        defb 0 & 255   ; 25 drawObject
        defb 0 & 255   ; 26 setVarRange
        defb b_stringOps & 255   ; 27 stringOps
        defb 0 & 255   ; 28 equalZero
        defb b_setOwnerOf & 255   ; 29 setOwnerOf
        defb 0 & 255   ; 2A startScript
        defb 0 & 255   ; 2B delayVariable
        defb b_cursorCommand & 255   ; 2C cursorCommand
        defb b_putActorInRoom & 255   ; 2D putActorInRoom
        defb 0 & 255   ; 2E delay
        defb b_ifNotState & 255   ; 2F ifNotState
        defb 0 & 255   ; 30 matrixOps
        defb b_getInventoryCount & 255   ; 31 getInventoryCount
        defb b_setCameraAt & 255   ; 32 setCameraAt
        defb 0 & 255   ; 33 roomOps
        defb b_getDist & 255   ; 34 getDist
        defb 0 & 255   ; 35 findObject
        defb 0 & 255   ; 36 walkActorToObject
        defb 0 & 255   ; 37 startObject
        defb 0 & 255   ; 38 isLessEqual
        defb 0 & 255   ; 39 doSentence
        defb 0 & 255   ; 3A subtract
        defb 0 & 255   ; 3B invalid
        defb b_stopSound & 255   ; 3C stopSound
        defb b_findInventory & 255   ; 3D findInventory
        defb 0 & 255   ; 3E walkActorTo
        defb 0 & 255   ; 3F drawBox
        defb 0 & 255   ; 40 cutscene
        defb b_putActor & 255   ; 41 putActor
        defb 0 & 255   ; 42 chainScript
        defb b_getActorX & 255   ; 43 getActorX
        defb 0 & 255   ; 44 isLess
        defb 0 & 255   ; 45 drawObject
        defb 0 & 255   ; 46 increment
        defb b_setState & 255   ; 47 setState
        defb 0 & 255   ; 48 isEqual
        defb b_faceActor & 255   ; 49 faceActor
        defb 0 & 255   ; 4A startScript
        defb 0 & 255   ; 4B getVerbEntrypoint
        defb 0 & 255   ; 4C invalid
        defb 0 & 255   ; 4D walkActorToActor
        defb b_putActorAtObject & 255   ; 4E putActorAtObject
        defb b_ifState & 255   ; 4F ifState
        defb 0 & 255   ; 50 pickupObject
        defb b_animateActor & 255   ; 51 animateActor
        defb b_actorFollowCamera & 255   ; 52 actorFollowCamera
        defb b_actorOps & 255   ; 53 actorOps
        defb b_setObjectName & 255   ; 54 setObjectName
        defb b_actorFromPos & 255   ; 55 actorFromPos
        defb b_getActorMoving & 255   ; 56 getActorMoving
        defb 0 & 255   ; 57 or
        defb 0 & 255   ; 58 beginOverride
        defb 0 & 255   ; 59 doSentence
        defb 0 & 255   ; 5A add
        defb 0 & 255   ; 5B divide
        defb 0 & 255   ; 5C oldRoomEffect
        defb b_setClass & 255   ; 5D setClass
        defb 0 & 255   ; 5E walkActorTo
        defb 0 & 255   ; 5F isActorInBox
        defb 0 & 255   ; 60 freezeScripts
        defb b_putActor & 255   ; 61 putActor
        defb 0 & 255   ; 62 stopScript
        defb b_getActorFacing & 255   ; 63 getActorFacing
        defb 0 & 255   ; 64 loadRoomWithEgo
        defb 0 & 255   ; 65 drawObject
        defb b_getClosestObjActor & 255   ; 66 getClosestObjActor
        defb b_getStringWidth & 255   ; 67 getStringWidth
        defb 0 & 255   ; 68 isScriptRunning
        defb b_setOwnerOf & 255   ; 69 setOwnerOf
        defb 0 & 255   ; 6A startScript
        defb 0 & 255   ; 6B debug
        defb b_getActorWidth & 255   ; 6C getActorWidth
        defb b_putActorInRoom & 255   ; 6D putActorInRoom
        defb 0 & 255   ; 6E stopObjectScript
        defb b_ifNotState & 255   ; 6F ifNotState
        defb 0 & 255   ; 70 lights
        defb b_getActorCostume & 255   ; 71 getActorCostume
        defb 0 & 255   ; 72 loadRoom
        defb 0 & 255   ; 73 roomOps
        defb b_getDist & 255   ; 74 getDist
        defb 0 & 255   ; 75 findObject
        defb 0 & 255   ; 76 walkActorToObject
        defb 0 & 255   ; 77 startObject
        defb 0 & 255   ; 78 isGreater
        defb 0 & 255   ; 79 doSentence
        defb b_verbOps & 255   ; 7A verbOps
        defb b_getActorWalkBox & 255   ; 7B getActorWalkBox
        defb b_isSoundRunning & 255   ; 7C isSoundRunning
        defb b_findInventory & 255   ; 7D findInventory
        defb 0 & 255   ; 7E walkActorTo
        defb 0 & 255   ; 7F drawBox
        defb 0 & 255   ; 80 breakHere
        defb b_putActor & 255   ; 81 putActor
        defb b_startMusic & 255   ; 82 startMusic
        defb b_getActorRoom & 255   ; 83 getActorRoom
        defb 0 & 255   ; 84 isGreaterEqual
        defb 0 & 255   ; 85 drawObject
        defb b_getActorElevation & 255   ; 86 getActorElevation
        defb b_setState & 255   ; 87 setState
        defb 0 & 255   ; 88 isNotEqual
        defb b_faceActor & 255   ; 89 faceActor
        defb 0 & 255   ; 8A startScript
        defb 0 & 255   ; 8B getVerbEntrypoint
        defb 0 & 255   ; 8C resourceRoutines
        defb 0 & 255   ; 8D walkActorToActor
        defb b_putActorAtObject & 255   ; 8E putActorAtObject
        defb b_ifState & 255   ; 8F ifState
        defb b_getObjectOwner & 255   ; 90 getObjectOwner
        defb b_animateActor & 255   ; 91 animateActor
        defb b_panCameraTo & 255   ; 92 panCameraTo
        defb b_actorOps & 255   ; 93 actorOps
        defb b_print & 255   ; 94 print
        defb b_actorFromPos & 255   ; 95 actorFromPos
        defb 0 & 255   ; 96 getRandomNr
        defb 0 & 255   ; 97 and
        defb 0 & 255   ; 98 systemOps
        defb 0 & 255   ; 99 doSentence
        defb 0 & 255   ; 9A move
        defb 0 & 255   ; 9B multiply
        defb b_startSound & 255   ; 9C startSound
        defb b_ifClassOfIs & 255   ; 9D ifClassOfIs
        defb 0 & 255   ; 9E walkActorTo
        defb 0 & 255   ; 9F isActorInBox
        defb 0 & 255   ; A0 stopObjectCode
        defb b_putActor & 255   ; A1 putActor
        defb 0 & 255   ; A2 saveLoadGame
        defb b_getActorY & 255   ; A3 getActorY
        defb 0 & 255   ; A4 loadRoomWithEgo
        defb 0 & 255   ; A5 drawObject
        defb 0 & 255   ; A6 setVarRange
        defb b_saveLoadVars & 255   ; A7 saveLoadVars
        defb 0 & 255   ; A8 notEqualZero
        defb b_setOwnerOf & 255   ; A9 setOwnerOf
        defb 0 & 255   ; AA startScript
        defb b_saveRestoreVerbs & 255   ; AB saveRestoreVerbs
        defb 0 & 255   ; AC expression
        defb b_putActorInRoom & 255   ; AD putActorInRoom
        defb 0 & 255   ; AE wait
        defb b_ifNotState & 255   ; AF ifNotState
        defb 0 & 255   ; B0 matrixOps
        defb b_getInventoryCount & 255   ; B1 getInventoryCount
        defb b_setCameraAt & 255   ; B2 setCameraAt
        defb 0 & 255   ; B3 roomOps
        defb b_getDist & 255   ; B4 getDist
        defb 0 & 255   ; B5 findObject
        defb 0 & 255   ; B6 walkActorToObject
        defb 0 & 255   ; B7 startObject
        defb 0 & 255   ; B8 isLessEqual
        defb 0 & 255   ; B9 doSentence
        defb 0 & 255   ; BA subtract
        defb 0 & 255   ; BB invalid
        defb b_stopSound & 255   ; BC stopSound
        defb b_findInventory & 255   ; BD findInventory
        defb 0 & 255   ; BE walkActorTo
        defb 0 & 255   ; BF drawBox
        defb 0 & 255   ; C0 endCutscene
        defb b_putActor & 255   ; C1 putActor
        defb 0 & 255   ; C2 chainScript
        defb b_getActorX & 255   ; C3 getActorX
        defb 0 & 255   ; C4 isLess
        defb 0 & 255   ; C5 drawObject
        defb 0 & 255   ; C6 decrement
        defb b_setState & 255   ; C7 setState
        defb 0 & 255   ; C8 isEqual
        defb b_faceActor & 255   ; C9 faceActor
        defb 0 & 255   ; CA startScript
        defb 0 & 255   ; CB getVerbEntrypoint
        defb 0 & 255   ; CC pseudoRoom
        defb 0 & 255   ; CD walkActorToActor
        defb b_putActorAtObject & 255   ; CE putActorAtObject
        defb b_ifState & 255   ; CF ifState
        defb 0 & 255   ; D0 pickupObject
        defb b_animateActor & 255   ; D1 animateActor
        defb b_actorFollowCamera & 255   ; D2 actorFollowCamera
        defb b_actorOps & 255   ; D3 actorOps
        defb b_setObjectName & 255   ; D4 setObjectName
        defb b_actorFromPos & 255   ; D5 actorFromPos
        defb b_getActorMoving & 255   ; D6 getActorMoving
        defb 0 & 255   ; D7 or
        defb b_printEgo & 255   ; D8 printEgo
        defb 0 & 255   ; D9 doSentence
        defb 0 & 255   ; DA add
        defb 0 & 255   ; DB divide
        defb 0 & 255   ; DC oldRoomEffect
        defb b_setClass & 255   ; DD setClass
        defb 0 & 255   ; DE walkActorTo
        defb 0 & 255   ; DF isActorInBox
        defb 0 & 255   ; E0 freezeScripts
        defb b_putActor & 255   ; E1 putActor
        defb 0 & 255   ; E2 stopScript
        defb b_getActorFacing & 255   ; E3 getActorFacing
        defb 0 & 255   ; E4 loadRoomWithEgo
        defb 0 & 255   ; E5 drawObject
        defb b_getClosestObjActor & 255   ; E6 getClosestObjActor
        defb b_getStringWidth & 255   ; E7 getStringWidth
        defb 0 & 255   ; E8 isScriptRunning
        defb b_setOwnerOf & 255   ; E9 setOwnerOf
        defb 0 & 255   ; EA startScript
        defb 0 & 255   ; EB debug
        defb b_getActorWidth & 255   ; EC getActorWidth
        defb b_putActorInRoom & 255   ; ED putActorInRoom
        defb 0 & 255   ; EE stopObjectScript
        defb b_ifNotState & 255   ; EF ifNotState
        defb 0 & 255   ; F0 lights
        defb b_getActorCostume & 255   ; F1 getActorCostume
        defb 0 & 255   ; F2 loadRoom
        defb 0 & 255   ; F3 roomOps
        defb b_getDist & 255   ; F4 getDist
        defb 0 & 255   ; F5 findObject
        defb 0 & 255   ; F6 walkActorToObject
        defb 0 & 255   ; F7 startObject
        defb 0 & 255   ; F8 isGreater
        defb 0 & 255   ; F9 doSentence
        defb b_verbOps & 255   ; FA verbOps
        defb b_getActorWalkBox & 255   ; FB getActorWalkBox
        defb b_isSoundRunning & 255   ; FC isSoundRunning
        defb b_findInventory & 255   ; FD findInventory
        defb 0 & 255   ; FE walkActorTo
        defb 0 & 255   ; FF drawBox
ovb_hi:
        defb 0 / 256
        defb b_putActor / 256
        defb b_startMusic / 256
        defb b_getActorRoom / 256
        defb 0 / 256
        defb 0 / 256
        defb b_getActorElevation / 256
        defb b_setState / 256
        defb 0 / 256
        defb b_faceActor / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb b_putActorAtObject / 256
        defb b_ifState / 256
        defb b_getObjectOwner / 256
        defb b_animateActor / 256
        defb b_panCameraTo / 256
        defb b_actorOps / 256
        defb b_print / 256
        defb b_actorFromPos / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb b_startSound / 256
        defb b_ifClassOfIs / 256
        defb 0 / 256
        defb 0 / 256
        defb b_stopMusic / 256
        defb b_putActor / 256
        defb 0 / 256
        defb b_getActorY / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb b_stringOps / 256
        defb 0 / 256
        defb b_setOwnerOf / 256
        defb 0 / 256
        defb 0 / 256
        defb b_cursorCommand / 256
        defb b_putActorInRoom / 256
        defb 0 / 256
        defb b_ifNotState / 256
        defb 0 / 256
        defb b_getInventoryCount / 256
        defb b_setCameraAt / 256
        defb 0 / 256
        defb b_getDist / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb b_stopSound / 256
        defb b_findInventory / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb b_putActor / 256
        defb 0 / 256
        defb b_getActorX / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb b_setState / 256
        defb 0 / 256
        defb b_faceActor / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb b_putActorAtObject / 256
        defb b_ifState / 256
        defb 0 / 256
        defb b_animateActor / 256
        defb b_actorFollowCamera / 256
        defb b_actorOps / 256
        defb b_setObjectName / 256
        defb b_actorFromPos / 256
        defb b_getActorMoving / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb b_setClass / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb b_putActor / 256
        defb 0 / 256
        defb b_getActorFacing / 256
        defb 0 / 256
        defb 0 / 256
        defb b_getClosestObjActor / 256
        defb b_getStringWidth / 256
        defb 0 / 256
        defb b_setOwnerOf / 256
        defb 0 / 256
        defb 0 / 256
        defb b_getActorWidth / 256
        defb b_putActorInRoom / 256
        defb 0 / 256
        defb b_ifNotState / 256
        defb 0 / 256
        defb b_getActorCostume / 256
        defb 0 / 256
        defb 0 / 256
        defb b_getDist / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb b_verbOps / 256
        defb b_getActorWalkBox / 256
        defb b_isSoundRunning / 256
        defb b_findInventory / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb b_putActor / 256
        defb b_startMusic / 256
        defb b_getActorRoom / 256
        defb 0 / 256
        defb 0 / 256
        defb b_getActorElevation / 256
        defb b_setState / 256
        defb 0 / 256
        defb b_faceActor / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb b_putActorAtObject / 256
        defb b_ifState / 256
        defb b_getObjectOwner / 256
        defb b_animateActor / 256
        defb b_panCameraTo / 256
        defb b_actorOps / 256
        defb b_print / 256
        defb b_actorFromPos / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb b_startSound / 256
        defb b_ifClassOfIs / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb b_putActor / 256
        defb 0 / 256
        defb b_getActorY / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb b_saveLoadVars / 256
        defb 0 / 256
        defb b_setOwnerOf / 256
        defb 0 / 256
        defb b_saveRestoreVerbs / 256
        defb 0 / 256
        defb b_putActorInRoom / 256
        defb 0 / 256
        defb b_ifNotState / 256
        defb 0 / 256
        defb b_getInventoryCount / 256
        defb b_setCameraAt / 256
        defb 0 / 256
        defb b_getDist / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb b_stopSound / 256
        defb b_findInventory / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb b_putActor / 256
        defb 0 / 256
        defb b_getActorX / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb b_setState / 256
        defb 0 / 256
        defb b_faceActor / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb b_putActorAtObject / 256
        defb b_ifState / 256
        defb 0 / 256
        defb b_animateActor / 256
        defb b_actorFollowCamera / 256
        defb b_actorOps / 256
        defb b_setObjectName / 256
        defb b_actorFromPos / 256
        defb b_getActorMoving / 256
        defb 0 / 256
        defb b_printEgo / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb b_setClass / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb b_putActor / 256
        defb 0 / 256
        defb b_getActorFacing / 256
        defb 0 / 256
        defb 0 / 256
        defb b_getClosestObjActor / 256
        defb b_getStringWidth / 256
        defb 0 / 256
        defb b_setOwnerOf / 256
        defb 0 / 256
        defb 0 / 256
        defb b_getActorWidth / 256
        defb b_putActorInRoom / 256
        defb 0 / 256
        defb b_ifNotState / 256
        defb 0 / 256
        defb b_getActorCostume / 256
        defb 0 / 256
        defb 0 / 256
        defb b_getDist / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb b_verbOps / 256
        defb b_getActorWalkBox / 256
        defb b_isSoundRunning / 256
        defb b_findInventory / 256
        defb 0 / 256
        defb 0 / 256
                ELSE
; GENERADO por SCUMM/V3/TOOLS/gen_vmtables3.py (OVB_HANDLERS): no editar a mano
                defs (256 - ($ & 255)) & 255
ovb_lo:
        defb 0 & 255   ; 00 stopObjectCode
        defb b_putActor & 255   ; 01 putActor
        defb b_startMusic & 255   ; 02 startMusic
        defb b_getActorRoom & 255   ; 03 getActorRoom
        defb 0 & 255   ; 04 isGreaterEqual
        defb 0 & 255   ; 05 drawObject
        defb b_getActorElevation & 255   ; 06 getActorElevation
        defb b_setState & 255   ; 07 setState
        defb 0 & 255   ; 08 isNotEqual
        defb b_faceActor & 255   ; 09 faceActor
        defb 0 & 255   ; 0A startScript
        defb 0 & 255   ; 0B getVerbEntrypoint
        defb 0 & 255   ; 0C resourceRoutines
        defb 0 & 255   ; 0D walkActorToActor
        defb b_putActorAtObject & 255   ; 0E putActorAtObject
        defb b_ifState & 255   ; 0F ifState
        defb b_getObjectOwner & 255   ; 10 getObjectOwner
        defb b_animateActor & 255   ; 11 animateActor
        defb b_panCameraTo & 255   ; 12 panCameraTo
        defb b_actorOps & 255   ; 13 actorOps
        defb b_print & 255   ; 14 print
        defb b_actorFromPos & 255   ; 15 actorFromPos
        defb 0 & 255   ; 16 getRandomNr
        defb 0 & 255   ; 17 and
        defb 0 & 255   ; 18 jumpRelative
        defb 0 & 255   ; 19 doSentence
        defb 0 & 255   ; 1A move
        defb 0 & 255   ; 1B multiply
        defb b_startSound & 255   ; 1C startSound
        defb b_ifClassOfIs & 255   ; 1D ifClassOfIs
        defb 0 & 255   ; 1E walkActorTo
        defb 0 & 255   ; 1F isActorInBox
        defb b_stopMusic & 255   ; 20 stopMusic
        defb b_putActor & 255   ; 21 putActor
        defb 0 & 255   ; 22 saveLoadGame
        defb b_getActorY & 255   ; 23 getActorY
        defb 0 & 255   ; 24 loadRoomWithEgo
        defb 0 & 255   ; 25 drawObject
        defb 0 & 255   ; 26 setVarRange
        defb b_stringOps & 255   ; 27 stringOps
        defb 0 & 255   ; 28 equalZero
        defb b_setOwnerOf & 255   ; 29 setOwnerOf
        defb 0 & 255   ; 2A startScript
        defb 0 & 255   ; 2B delayVariable
        defb b_cursorCommand & 255   ; 2C cursorCommand
        defb b_putActorInRoom & 255   ; 2D putActorInRoom
        defb 0 & 255   ; 2E delay
        defb b_ifNotState & 255   ; 2F ifNotState
        defb 0 & 255   ; 30 setBoxFlags
        defb b_getInventoryCount & 255   ; 31 getInventoryCount
        defb b_setCameraAt & 255   ; 32 setCameraAt
        defb 0 & 255   ; 33 roomOps
        defb b_getDist & 255   ; 34 getDist
        defb 0 & 255   ; 35 findObject
        defb 0 & 255   ; 36 walkActorToObject
        defb 0 & 255   ; 37 startObject
        defb 0 & 255   ; 38 isLessEqual
        defb 0 & 255   ; 39 doSentence
        defb 0 & 255   ; 3A subtract
        defb 0 & 255   ; 3B waitForActor
        defb b_stopSound & 255   ; 3C stopSound
        defb b_findInventory & 255   ; 3D findInventory
        defb 0 & 255   ; 3E walkActorTo
        defb 0 & 255   ; 3F drawBox
        defb 0 & 255   ; 40 cutscene
        defb b_putActor & 255   ; 41 putActor
        defb 0 & 255   ; 42 chainScript
        defb b_getActorX & 255   ; 43 getActorX
        defb 0 & 255   ; 44 isLess
        defb 0 & 255   ; 45 drawObject
        defb 0 & 255   ; 46 increment
        defb b_setState & 255   ; 47 setState
        defb 0 & 255   ; 48 isEqual
        defb b_faceActor & 255   ; 49 faceActor
        defb 0 & 255   ; 4A startScript
        defb 0 & 255   ; 4B getVerbEntrypoint
        defb 0 & 255   ; 4C waitForSentence
        defb 0 & 255   ; 4D walkActorToActor
        defb b_putActorAtObject & 255   ; 4E putActorAtObject
        defb b_ifState & 255   ; 4F ifState
        defb 0 & 255   ; 50 pickupObject
        defb b_animateActor & 255   ; 51 animateActor
        defb b_actorFollowCamera & 255   ; 52 actorFollowCamera
        defb b_actorOps & 255   ; 53 actorOps
        defb b_setObjectName & 255   ; 54 setObjectName
        defb b_actorFromPos & 255   ; 55 actorFromPos
        defb b_getActorMoving & 255   ; 56 getActorMoving
        defb 0 & 255   ; 57 or
        defb 0 & 255   ; 58 beginOverride
        defb 0 & 255   ; 59 doSentence
        defb 0 & 255   ; 5A add
        defb 0 & 255   ; 5B divide
        defb 0 & 255   ; 5C oldRoomEffect
        defb b_setClass & 255   ; 5D setClass
        defb 0 & 255   ; 5E walkActorTo
        defb 0 & 255   ; 5F isActorInBox
        defb 0 & 255   ; 60 freezeScripts
        defb b_putActor & 255   ; 61 putActor
        defb 0 & 255   ; 62 stopScript
        defb b_getActorFacing & 255   ; 63 getActorFacing
        defb 0 & 255   ; 64 loadRoomWithEgo
        defb 0 & 255   ; 65 drawObject
        defb b_getClosestObjActor & 255   ; 66 getClosestObjActor
        defb b_getStringWidth & 255   ; 67 getStringWidth
        defb 0 & 255   ; 68 isScriptRunning
        defb b_setOwnerOf & 255   ; 69 setOwnerOf
        defb 0 & 255   ; 6A startScript
        defb 0 & 255   ; 6B debug
        defb b_getActorWidth & 255   ; 6C getActorWidth
        defb b_putActorInRoom & 255   ; 6D putActorInRoom
        defb 0 & 255   ; 6E stopObjectScript
        defb b_ifNotState & 255   ; 6F ifNotState
        defb 0 & 255   ; 70 lights
        defb b_getActorCostume & 255   ; 71 getActorCostume
        defb 0 & 255   ; 72 loadRoom
        defb 0 & 255   ; 73 roomOps
        defb b_getDist & 255   ; 74 getDist
        defb 0 & 255   ; 75 findObject
        defb 0 & 255   ; 76 walkActorToObject
        defb 0 & 255   ; 77 startObject
        defb 0 & 255   ; 78 isGreater
        defb 0 & 255   ; 79 doSentence
        defb b_verbOps & 255   ; 7A verbOps
        defb b_getActorWalkBox & 255   ; 7B getActorWalkBox
        defb b_isSoundRunning & 255   ; 7C isSoundRunning
        defb b_findInventory & 255   ; 7D findInventory
        defb 0 & 255   ; 7E walkActorTo
        defb 0 & 255   ; 7F drawBox
        defb 0 & 255   ; 80 breakHere
        defb b_putActor & 255   ; 81 putActor
        defb b_startMusic & 255   ; 82 startMusic
        defb b_getActorRoom & 255   ; 83 getActorRoom
        defb 0 & 255   ; 84 isGreaterEqual
        defb 0 & 255   ; 85 drawObject
        defb b_getActorElevation & 255   ; 86 getActorElevation
        defb b_setState & 255   ; 87 setState
        defb 0 & 255   ; 88 isNotEqual
        defb b_faceActor & 255   ; 89 faceActor
        defb 0 & 255   ; 8A startScript
        defb 0 & 255   ; 8B getVerbEntrypoint
        defb 0 & 255   ; 8C resourceRoutines
        defb 0 & 255   ; 8D walkActorToActor
        defb b_putActorAtObject & 255   ; 8E putActorAtObject
        defb b_ifState & 255   ; 8F ifState
        defb b_getObjectOwner & 255   ; 90 getObjectOwner
        defb b_animateActor & 255   ; 91 animateActor
        defb b_panCameraTo & 255   ; 92 panCameraTo
        defb b_actorOps & 255   ; 93 actorOps
        defb b_print & 255   ; 94 print
        defb b_actorFromPos & 255   ; 95 actorFromPos
        defb 0 & 255   ; 96 getRandomNr
        defb 0 & 255   ; 97 and
        defb 0 & 255   ; 98 systemOps
        defb 0 & 255   ; 99 doSentence
        defb 0 & 255   ; 9A move
        defb 0 & 255   ; 9B multiply
        defb b_startSound & 255   ; 9C startSound
        defb b_ifClassOfIs & 255   ; 9D ifClassOfIs
        defb 0 & 255   ; 9E walkActorTo
        defb 0 & 255   ; 9F isActorInBox
        defb 0 & 255   ; A0 stopObjectCode
        defb b_putActor & 255   ; A1 putActor
        defb 0 & 255   ; A2 saveLoadGame
        defb b_getActorY & 255   ; A3 getActorY
        defb 0 & 255   ; A4 loadRoomWithEgo
        defb 0 & 255   ; A5 drawObject
        defb 0 & 255   ; A6 setVarRange
        defb b_saveLoadVars & 255   ; A7 saveLoadVars
        defb 0 & 255   ; A8 notEqualZero
        defb b_setOwnerOf & 255   ; A9 setOwnerOf
        defb 0 & 255   ; AA startScript
        defb b_saveRestoreVerbs & 255   ; AB saveRestoreVerbs
        defb 0 & 255   ; AC expression
        defb b_putActorInRoom & 255   ; AD putActorInRoom
        defb 0 & 255   ; AE wait
        defb b_ifNotState & 255   ; AF ifNotState
        defb 0 & 255   ; B0 setBoxFlags
        defb b_getInventoryCount & 255   ; B1 getInventoryCount
        defb b_setCameraAt & 255   ; B2 setCameraAt
        defb 0 & 255   ; B3 roomOps
        defb b_getDist & 255   ; B4 getDist
        defb 0 & 255   ; B5 findObject
        defb 0 & 255   ; B6 walkActorToObject
        defb 0 & 255   ; B7 startObject
        defb 0 & 255   ; B8 isLessEqual
        defb 0 & 255   ; B9 doSentence
        defb 0 & 255   ; BA subtract
        defb 0 & 255   ; BB waitForActor
        defb b_stopSound & 255   ; BC stopSound
        defb b_findInventory & 255   ; BD findInventory
        defb 0 & 255   ; BE walkActorTo
        defb 0 & 255   ; BF drawBox
        defb 0 & 255   ; C0 endCutscene
        defb b_putActor & 255   ; C1 putActor
        defb 0 & 255   ; C2 chainScript
        defb b_getActorX & 255   ; C3 getActorX
        defb 0 & 255   ; C4 isLess
        defb 0 & 255   ; C5 drawObject
        defb 0 & 255   ; C6 decrement
        defb b_setState & 255   ; C7 setState
        defb 0 & 255   ; C8 isEqual
        defb b_faceActor & 255   ; C9 faceActor
        defb 0 & 255   ; CA startScript
        defb 0 & 255   ; CB getVerbEntrypoint
        defb 0 & 255   ; CC pseudoRoom
        defb 0 & 255   ; CD walkActorToActor
        defb b_putActorAtObject & 255   ; CE putActorAtObject
        defb b_ifState & 255   ; CF ifState
        defb 0 & 255   ; D0 pickupObject
        defb b_animateActor & 255   ; D1 animateActor
        defb b_actorFollowCamera & 255   ; D2 actorFollowCamera
        defb b_actorOps & 255   ; D3 actorOps
        defb b_setObjectName & 255   ; D4 setObjectName
        defb b_actorFromPos & 255   ; D5 actorFromPos
        defb b_getActorMoving & 255   ; D6 getActorMoving
        defb 0 & 255   ; D7 or
        defb b_printEgo & 255   ; D8 printEgo
        defb 0 & 255   ; D9 doSentence
        defb 0 & 255   ; DA add
        defb 0 & 255   ; DB divide
        defb 0 & 255   ; DC oldRoomEffect
        defb b_setClass & 255   ; DD setClass
        defb 0 & 255   ; DE walkActorTo
        defb 0 & 255   ; DF isActorInBox
        defb 0 & 255   ; E0 freezeScripts
        defb b_putActor & 255   ; E1 putActor
        defb 0 & 255   ; E2 stopScript
        defb b_getActorFacing & 255   ; E3 getActorFacing
        defb 0 & 255   ; E4 loadRoomWithEgo
        defb 0 & 255   ; E5 drawObject
        defb b_getClosestObjActor & 255   ; E6 getClosestObjActor
        defb b_getStringWidth & 255   ; E7 getStringWidth
        defb 0 & 255   ; E8 isScriptRunning
        defb b_setOwnerOf & 255   ; E9 setOwnerOf
        defb 0 & 255   ; EA startScript
        defb 0 & 255   ; EB debug
        defb b_getActorWidth & 255   ; EC getActorWidth
        defb b_putActorInRoom & 255   ; ED putActorInRoom
        defb 0 & 255   ; EE stopObjectScript
        defb b_ifNotState & 255   ; EF ifNotState
        defb 0 & 255   ; F0 lights
        defb b_getActorCostume & 255   ; F1 getActorCostume
        defb 0 & 255   ; F2 loadRoom
        defb 0 & 255   ; F3 roomOps
        defb b_getDist & 255   ; F4 getDist
        defb 0 & 255   ; F5 findObject
        defb 0 & 255   ; F6 walkActorToObject
        defb 0 & 255   ; F7 startObject
        defb 0 & 255   ; F8 isGreater
        defb 0 & 255   ; F9 doSentence
        defb b_verbOps & 255   ; FA verbOps
        defb b_getActorWalkBox & 255   ; FB getActorWalkBox
        defb b_isSoundRunning & 255   ; FC isSoundRunning
        defb b_findInventory & 255   ; FD findInventory
        defb 0 & 255   ; FE walkActorTo
        defb 0 & 255   ; FF drawBox
ovb_hi:
        defb 0 / 256
        defb b_putActor / 256
        defb b_startMusic / 256
        defb b_getActorRoom / 256
        defb 0 / 256
        defb 0 / 256
        defb b_getActorElevation / 256
        defb b_setState / 256
        defb 0 / 256
        defb b_faceActor / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb b_putActorAtObject / 256
        defb b_ifState / 256
        defb b_getObjectOwner / 256
        defb b_animateActor / 256
        defb b_panCameraTo / 256
        defb b_actorOps / 256
        defb b_print / 256
        defb b_actorFromPos / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb b_startSound / 256
        defb b_ifClassOfIs / 256
        defb 0 / 256
        defb 0 / 256
        defb b_stopMusic / 256
        defb b_putActor / 256
        defb 0 / 256
        defb b_getActorY / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb b_stringOps / 256
        defb 0 / 256
        defb b_setOwnerOf / 256
        defb 0 / 256
        defb 0 / 256
        defb b_cursorCommand / 256
        defb b_putActorInRoom / 256
        defb 0 / 256
        defb b_ifNotState / 256
        defb 0 / 256
        defb b_getInventoryCount / 256
        defb b_setCameraAt / 256
        defb 0 / 256
        defb b_getDist / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb b_stopSound / 256
        defb b_findInventory / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb b_putActor / 256
        defb 0 / 256
        defb b_getActorX / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb b_setState / 256
        defb 0 / 256
        defb b_faceActor / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb b_putActorAtObject / 256
        defb b_ifState / 256
        defb 0 / 256
        defb b_animateActor / 256
        defb b_actorFollowCamera / 256
        defb b_actorOps / 256
        defb b_setObjectName / 256
        defb b_actorFromPos / 256
        defb b_getActorMoving / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb b_setClass / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb b_putActor / 256
        defb 0 / 256
        defb b_getActorFacing / 256
        defb 0 / 256
        defb 0 / 256
        defb b_getClosestObjActor / 256
        defb b_getStringWidth / 256
        defb 0 / 256
        defb b_setOwnerOf / 256
        defb 0 / 256
        defb 0 / 256
        defb b_getActorWidth / 256
        defb b_putActorInRoom / 256
        defb 0 / 256
        defb b_ifNotState / 256
        defb 0 / 256
        defb b_getActorCostume / 256
        defb 0 / 256
        defb 0 / 256
        defb b_getDist / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb b_verbOps / 256
        defb b_getActorWalkBox / 256
        defb b_isSoundRunning / 256
        defb b_findInventory / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb b_putActor / 256
        defb b_startMusic / 256
        defb b_getActorRoom / 256
        defb 0 / 256
        defb 0 / 256
        defb b_getActorElevation / 256
        defb b_setState / 256
        defb 0 / 256
        defb b_faceActor / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb b_putActorAtObject / 256
        defb b_ifState / 256
        defb b_getObjectOwner / 256
        defb b_animateActor / 256
        defb b_panCameraTo / 256
        defb b_actorOps / 256
        defb b_print / 256
        defb b_actorFromPos / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb b_startSound / 256
        defb b_ifClassOfIs / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb b_putActor / 256
        defb 0 / 256
        defb b_getActorY / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb b_saveLoadVars / 256
        defb 0 / 256
        defb b_setOwnerOf / 256
        defb 0 / 256
        defb b_saveRestoreVerbs / 256
        defb 0 / 256
        defb b_putActorInRoom / 256
        defb 0 / 256
        defb b_ifNotState / 256
        defb 0 / 256
        defb b_getInventoryCount / 256
        defb b_setCameraAt / 256
        defb 0 / 256
        defb b_getDist / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb b_stopSound / 256
        defb b_findInventory / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb b_putActor / 256
        defb 0 / 256
        defb b_getActorX / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb b_setState / 256
        defb 0 / 256
        defb b_faceActor / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb b_putActorAtObject / 256
        defb b_ifState / 256
        defb 0 / 256
        defb b_animateActor / 256
        defb b_actorFollowCamera / 256
        defb b_actorOps / 256
        defb b_setObjectName / 256
        defb b_actorFromPos / 256
        defb b_getActorMoving / 256
        defb 0 / 256
        defb b_printEgo / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb b_setClass / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb b_putActor / 256
        defb 0 / 256
        defb b_getActorFacing / 256
        defb 0 / 256
        defb 0 / 256
        defb b_getClosestObjActor / 256
        defb b_getStringWidth / 256
        defb 0 / 256
        defb b_setOwnerOf / 256
        defb 0 / 256
        defb 0 / 256
        defb b_getActorWidth / 256
        defb b_putActorInRoom / 256
        defb 0 / 256
        defb b_ifNotState / 256
        defb 0 / 256
        defb b_getActorCostume / 256
        defb 0 / 256
        defb 0 / 256
        defb b_getDist / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb 0 / 256
        defb b_verbOps / 256
        defb b_getActorWalkBox / 256
        defb b_isSoundRunning / 256
        defb b_findInventory / 256
        defb 0 / 256
        defb 0 / 256
                ENDIF
