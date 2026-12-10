# Auditoria de textos de Monkey Island (2026-12-10)

Herramienta: `TOOLS/auditoria_textos.py` (recorre todos los scripts y nombres de objeto; no mira textos construidos en ejecucion).

| Buffer | Limite | Peor caso del juego | Resultado |
|---|---|---|---|
| Capa de texto, print sin actor (ov_text_add) | 48 caracteres | 47 (script 127) | OK |
| Pagina de mensaje (PGBUF: print/talk con actor o ego) | 96 caracteres por pagina (entre dos FF 03) | 148 | **36 paginas se cortan** |
| Nombre de verbo / respuesta de dialogo (UIBUF 96, VNSZ 100) | 96 | 110 (sala 35) | **1 se corta** |
| Nombre de objeto (OBNA) y setObjectName | 96 | 41 / 32 | OK |
| Nombre de actor (actorOps) | - | 25 | OK |
| stringOps (monton STRMAX 992) | - | 100 por cadena (puntos de script 96) | OK por cadena; el monton ya estaba medido |

De 3.900 paginas de mensaje, 36 pasan de 96 caracteres (max 148). Se cuentan los codigos de variable como 1 caracter; 40 paginas llevan codigos.

## Paginas de mensaje > 96 caracteres (se cortan en el caracter 96)

| Caracteres | Origen | Texto |
|---|---|---|
| 148 | script-161 +250 | `Lemonhead knocked a rock onto it from the cliff above and nearly inju |
| 146 | room-30-obj-411 +59 | I, the good and honorable storekeeper do hereby take liability for the |
| 141 | script-118 +62 | Having just returned from Mle, LeChuck and his crew find their old h |
| 140 | script-56 +2783 | Sure! / No problemo! / After all, / I've got nothing better to do than |
| 139 | room-80-local-202 +390 | Naturally I don't think YOU had anything to do with it. / I'm sure it' |
| 136 | room-64-obj-724 +41 | The Legendary Lost Treasure of Mle Island / This carefully reproduc |
| 133 | script-149 +1846 | AaronúMuszalski, LizúNagy, EzraúPalmer-Persen, DaveúPopovich, Darrellú |
| 131 | room-20-local-203 +5 | `NOTICE OF PUBLIC MEETING` / `There will be a meeting Wednesday evenin |
| 126 | room-83-local-201 +1466 | And to avoid hurting their feelings, I've always told them that my fat |
| 122 | script-145 +732 | `Captain's log, April 3rd.` / `I don't know how we did it, but we've a |
| 121 | script-161 +847 | `To the Monkey Island Cannibals:` / `I don't mind you worshipping in  |
| 119 | script-58 +872 | Let's be honest: you're here to prove yourself to the Pirate Leaders,  |
| 119 | room-31-local-208 +262 | She's been abducted by the fearsome pirate LeChuck, and is being held  |
| 117 | room-35-local-216 +3312 | Why, there's a story around these parts that a bunch of rats  actually |
| 116 | room-69-local-202 +0 | These are much too heavy to move. / Besides, why would I be stupid eno |
| 115 | script-149 +1673 | Testers~BretúBarrett, JimúCurrent, DaveúDahle, CarlaúGreen, AriúHolla |
| 115 | script-135 +60 | You know, LeChuck was a deviant, obnoxious, slithery,  creepy-crawly s |
| 113 | script-105 +375 | Moments later the voodoo spell kicks in, turning the ship to an unknow |
| 112 | script-145 +1101 | `We are both excited at the prospect of being the first civilized peop |
| 111 | script-145 +443 | `Captain's log, March 23rd.` / `Toothrot is really starting to get on  |
| 110 | script-143 +87 | You know, I can't shake the feeling that Guybrush was somehow  respons |
| 107 | room-31-local-208 +113 | Well, actually, there is something^ / I'm looking for brave people to  |
| 106 | script-143 +203 | Yeah. / As soon as we find a way off this island we're going to  have  |
| 103 | script-119 +41 | Through the courageous leadership of Captain Freep -er- Threepwood, th |
| 102 | script-145 +1232 | `Captain's log, April 5th.` / `We had to turn around and return to the |
| 101 | script-119 +161 | Undaunted by their lack of navigational equipment or expertise, the cr |
| 100 | script-58 +2227 | It would hardly be ethical, sporting, or even interesting to fight som |
| 100 | script-58 +1146 | I can tell by the sarcastic expression on your face that you've been f |
| 100 | script-145 +13 | It says: / `Captain's log, March 10th.` / `First mate Toothrot and I h |
| 100 | room-58-obj-659 +199 | I don't think strolling through the forest picking flowers is very goo |
| 100 | room-28-local-220 +1195 | So, no pirates means no swag, and no swag means no grog,  and we're ge |
| 99 | room-80-local-202 +596 | Hi! / I'm not bothered a bit by the fact that you  waltzed right into  |
| 98 | script-60 +5622 | A monster that, just by coincidence, is identical to one that attacked |
| 98 | room-29-obj-382 +60 | I'd better not.  They're probably being saved for a pagan ritual, and  |
| 97 | script-145 +970 | `Captain's log, April 4th.` / `Toothrot and I and filled the rowboat w |
| 97 | room-35-local-216 +1678 | OUR maps are top quality, not like the birdcage liners you get from th |

## Respuesta de dialogo > 96 bytes

- room-35-local-216 +4975 (110 bytes): "How come you're on this street corner and not on a ship, / looting, pillaging, sacking, that sort of thing?"
