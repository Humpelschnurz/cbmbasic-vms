$! INSTALL.COM - CBM BASIC V1.7 for VMS: create the sources and build
$! Copyright (c) 2026 Humpelschnurz, MIT License, see LICENSE.TXT
$!   @INSTALL [VAXC|DECC|GNUC]
$ ON WARNING THEN GOTO INST_ABBRUCH
$ Z_SOLL = 011156
$ C_SOLL = 288244
$!
$! First check that this file arrived complete
$ WRITE SYS$OUTPUT "Checking INSTALL.COM ..."
$ Z_IST = 0
$ C_IST = 0
$ ICH = F$ENVIRONMENT("PROCEDURE")
$ OPEN/READ/ERROR=INST_ABBRUCH BAS_INST 'ICH'
$INST_LESEN:
$ READ/END_OF_FILE=INST_GELESEN BAS_INST ZEILE
$ Z_IST = Z_IST + 1
$ C_IST = C_IST + F$LENGTH(ZEILE)
$ GOTO INST_LESEN
$INST_GELESEN:
$ CLOSE BAS_INST
$ IF Z_IST .EQ. Z_SOLL .AND. C_IST .EQ. C_SOLL THEN GOTO INST_ANLEGEN
$ WRITE SYS$OUTPUT "INSTALL.COM was damaged in transfer."
$ WRITE SYS$OUTPUT "  Lines:      ",Z_IST," instead of ",Z_SOLL
$ WRITE SYS$OUTPUT "  Characters: ",C_IST," instead of ",C_SOLL
$ WRITE SYS$OUTPUT "Please transfer it again (FTP, ASCII mode)."
$INST_ABBRUCH:
$ SET NOON
$ WRITE SYS$OUTPUT "INSTALL aborted."
$ EXIT 44
$!
$INST_ANLEGEN:
$ WRITE SYS$OUTPUT "LICENSE.TXT"
$ CREATE LICENSE.TXT
$ DECK/DOLLARS="$$ENDE$$"
MIT License

Copyright (c) 2026 Humpelschnurz

Permission is hereby granted, free of charge, to any person obtaining a
copy of this software and associated documentation files (the "Software"),
to deal in the Software without restriction, including without limitation
the rights to use, copy, modify, merge, publish, distribute, sublicense,
and/or sell copies of the Software, and to permit persons to whom the
Software is furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in
all copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL
THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING
FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER
DEALINGS IN THE SOFTWARE.
$$ENDE$$
$ WRITE SYS$OUTPUT "README.TXT"
$ CREATE README.TXT
$ DECK/DOLLARS="$$ENDE$$"
CBM BASIC 4.0 for VMS - V1.7
============================

A Commodore BASIC 4.0 interpreter for VMS on VAX, written in C.
Written from scratch, it contains no translated 6502 ROM code.
A German version of this file is in LIESMICH.TXT.

Copyright (c) 2026 Humpelschnurz. Free software under the MIT License,
see LICENSE.TXT.

Built and run on a VAX 4000 with VMS 5.5-2H4 and DEC C. VAX C, GNU C and
Alpha (AXP) are prepared in BUILD.COM but have not been tested.

INSTALLATION
  1. Copy INSTALL.COM as a text file into an empty directory on the VAX,
     preferably with FTP in ASCII mode. Pasting it into a terminal window
     easily loses characters. The file may have any name.
  2. $ @INSTALL        checks that it arrived complete, creates the
                       sources and calls BUILD.COM
  3. $ RUN CBMBASIC

  You need a C compiler: DEC C or VAX C. On VMS 5.5-2, DEC C also needs
  the kit AACRT060 (DECC$SHR).
  To build again later, @BUILD is enough. @BUILD VAXC, DECC or GNUC
  selects the compiler.

  To start with a file name (loads DEMO.BAS and runs it):
     $ CBMBASIC :== $dev:[dir]CBMBASIC.EXE
     $ CBMBASIC DEMO

WHAT IS THERE
  Commands    PRINT ? INPUT LET IF/THEN GOTO GO TO GOSUB RETURN ON
              FOR/TO/STEP NEXT READ DATA RESTORE DIM REM END STOP
              RUN LIST NEW CLR CONT LOAD SAVE DLOAD DSAVE
              GET DEF FN DIRECTORY CATALOG
              OPEN CLOSE PRINT# INPUT# GET#
              SCRATCH RENAME COPY CONCAT VERIFY CMD
              DOPEN DCLOSE APPEND RECORD
              PEEK POKE WAIT SYS USR HEADER COLLECT BACKUP (emulated,
              see below)
  Functions   ABS ASC ATN CHR$ COS EXP INT LEFT$ LEN LOG MID$ POS
              RIGHT$ FRE RND SGN SIN SQR STR$ TAN VAL, TAB( SPC(
  Operators   + - * / ^ = < > AND OR NOT
  Variables   A, A%, A$ and arrays; two characters of a name count
  Clock       TI counts 1/60 seconds since the start, TI$ is HHMMSS.
              Set it with TI$="000000"
  Status      ST is 64 after INPUT# and GET# when the end of the file is
              reached, otherwise 0. DS and DS$ show the result of the
              last disk command. Device 7 has its own values, see NETWORK

  These are all keywords of BASIC 4.0. BANK comes in addition, from the
  BASIC of the CBM 500/600/700.

SOUND: BANK 15 AND THE SID
  BANK 15 and POKE 55808 to 55832 write to the registers of a SID 6581
  as on the CBM 500/600/700. The terminal program SIDTERM, which is
  distributed separately, plays the sound on the PC. JINGLE.BAS,
  SILENT.BAS, FROGS.BAS and CHOIR.BAS are examples.

  There is nothing to set up. Before the first sound BASIC asks the
  terminal for its type and sends sound data only if SIDTERM answers.
  Other terminals receive nothing. You can override this:

  - SIDTERM stays silent, for example because it was started as a VT100:
       $ DEFINE CBM$SID_TERM YES
  - Never send sound data, and do not ask:
       $ DEFINE CBM$SID_TERM NO

  Enter it before RUN CBMBASIC. It lasts until you log out; put it into
  LOGIN.COM to keep it.

  The values can also go to a serial line or a file as readable text, see
  the logical name CBM$SID in SID.TXT. BANK still works as a variable
  name, for example BANK=5.

SPRITES: BANK 15 AND THE VIC-II
  Eight sprites as on the CBM 500: registers from 55296, sprite pointers
  from 54264, patterns in the normal memory. SIDTERM 0.18 or later shows
  them in its own window (SIDTERMW.EXE). SPRITES.BAS is an example,
  everything else is in SPRITES.TXT.

SCREEN EDITOR
  As on the CBM, RETURN reads the line the cursor is on. LIST a program,
  move up to a line, change it and press RETURN; use cursor down to leave
  the listing. INPUT works the same way.
  Arrow keys       move the cursor
  Delete           deletes to the left. On a PC keyboard Backspace
  Insert Here      inserts a space (Insert on a PC keyboard)
  Remove           deletes under the cursor (Del on a PC keyboard)
  Find             top left corner (Home on a PC keyboard)
  CTRL/U           clears the line
  The first arrow key redraws the terminal; from then on BASIC uses the
  top 25 lines, as with POKE to the screen. Unlike on the CBM 8032, a line
  may be longer than 80 characters, and cursor keys inside quotes move
  the cursor instead of entering control characters.

MEMORY: PEEK, POKE, WAIT
  There are 64 KB of emulated memory as in a CBM 8032. POKE never changes
  anything in the VMS process.
  32768-34767  Screen, 25 lines of 80 characters in screen codes. PRINT
               and POKE work on the same screen. The first POKE to the
               screen redraws the terminal once; from then on only the
               top 25 lines scroll. On a terminal with 24 lines the last
               one is missing. If your window is large enough, use
               $ SET TERMINAL/PAGE=25 or more.
               Graphic characters appear as VT100 lines or as similar
               characters.
  59468        12 graphics, 14 lower case, also CHR$(142) and CHR$(14).
               This affects characters written with POKE; PRINT always
               shows text the way it is written in the program.
  141-143      Clock in 1/60 seconds
  151          Key being pressed, otherwise 255. A terminal does not
               report the release of a key, so a key counts as pressed
               for a tenth of a second.
  158, 623-632 Keyboard buffer. POKE 623,13:POKE 158,1 presses RETURN: in
               direct mode the line under the cursor is read, as on the
               CBM.
  198, 216     Column and row of the cursor, 159 RVS
  40-47, 54-55 Pointers to program and variables, current line (read
               only; 44 to 47 are estimates)
  1025-        Program text with tokens as in the original. POKE does not
               change the program.
  59456        Bit 5 changes with every read (vertical retrace)
  59464, 59466, 59467   Sound: the terminal bell rings once at the start
  50003        160, identifies BASIC 4. The rest of the ROM returns 170.
  CTRL/C interrupts WAIT.

MACHINE LANGUAGE: SYS, USR
  SYS and USR run 6502 programs that were stored in memory with POKE,
  with all documented 6502 instructions. BRK shows the registers and
  returns to READY; there is no monitor. USR jumps through the address in
  1 and 2, argument and result are in the floating point accumulator at
  94.
  The ROM is not included. These calls are emulated:
     $FFD2 $F266 output character    $FFCF character of an input line
     $FFE4 get key                   $FFE1 check STOP
     $FFCC $FFE7 $FFEA               $BB1D print text at A/Y
     $BADF new line                  $D531 space
     $C92D FAC to 17/18              $C2EA FAC to 97/98
     $C4BC A/Y to FAC                $FD16 restart (SYS 64790)
  Other ROM addresses report their number and ?NOT IMPLEMENTED ERROR.
  Interrupts (IRQ through 144/145) do not run. Parameters after the
  address, such as SYS 826,5, do not work.

DISK: HEADER, COLLECT, BACKUP
  These three commands never touch a file. HEADER behaves as with a write
  protected disk (?BAD DISK ERROR, DS = 26), COLLECT reports 0, OK, and
  BACKUP reports 74, DRIVE NOT READY. There is no drive 1.

FILES
  OPEN 1,8,2,"NAME,S,W"    write (,A = append)
  PRINT#1,A$
  CLOSE 1
  OPEN 1,8,2,"NAME,S,R"    read
  INPUT#1,A$ : IF ST=64 THEN end of file reached
  The same with the commands of BASIC 4.0:
  DOPEN#1,"NAME",W         write, without W read
  APPEND#1,"NAME"          append
  DCLOSE#1                 close, without a number all files
  Without a file type the file is called NAME.SEQ. These are readable
  text files. Writing creates a new version instead of stopping with 63,
  FILE EXISTS. RUN, CLR, NEW and changing a program line close all files.
  If a file is missing, the program continues as on the original: the
  error is in DS and DS$ (62, FILE NOT FOUND).

  Devices: 0 keyboard, 3 screen, 4 and 5 printer, 7 another BASIC
  program (see NETWORK), 1, 2 and 8 to 15 files.

  Printer: OPEN 4,4:CMD 4:LIST and then PRINT#4:CLOSE 4 writes to
  CBMPRINT.LIS. If the logical name CBM$PRINTER points to a device, the
  output goes there.

NETWORK: TWO PROGRAMS TALK TO EACH OTHER
  Device 7 connects two BASIC programs, on the same VAX or on two nodes
  through DECnet. One program offers a name, the other one joins it:
  OPEN 1,7,0,"CHAT"                    offer. Does not wait
  OPEN 1,7,1,"CHAT"                    join on the same node
  OPEN 1,7,1,"NODE::CHAT"              join on another node
  OPEN 1,7,1,"NODE USER PASSWORD::CHAT"  the same with a login there
  Then both sides use the file in both directions:
  PRINT#1,A$     sends. Waits until somebody has joined
  INPUT#1,A$     waits for a line. CTRL/C interrupts it
  GET#1,A$       fetches one character and does not wait
  CLOSE 1        ends the connection, the other side still receives
                 everything that was sent before
  ST after OPEN, PRINT#, INPUT# and GET#:
     0           all right
     2           GET#: nothing has arrived
     3           GET#: nobody has joined yet
     64          INPUT#: the last line, it had no RETURN at the end
     -128        no connection, or the other side is gone
  If OPEN cannot join, the program continues, ST is -128 and DS$ holds the
  reason. A simple program for both sides:
     10 OPEN 1,7,1,"HELLO":IF ST=0 THEN 30
     20 CLOSE 1:OPEN 1,7,0,"HELLO"
     30 PRINT#1,"GREETINGS":INPUT#1,A$:PRINT A$
  Names have up to 31 characters. Each OPEN serves one partner; open the
  same name several times (1,7,0 and 2,7,0 ...) for several partners.
  Example: CHAT.BAS

  Other nodes: BUILD.COM writes the file CBMNET.COM. Copy it to the login
  directory of the user on the node where the name is offered:
     $ COPY CBMNET.COM SYS$LOGIN:
  DECnet starts it there for each partner. Without user and password you
  need a DECnet proxy account. BASIC does not have to be compiled on both
  nodes, CBMBASIC.EXE can be copied; then change the directory in
  CBMNET.COM. A password in a program can be read by everybody who can
  read the program, better ask for it as CHAT.BAS does.
  Everybody on the node can join an offered name. This needs only the
  privileges TMPMBX and, for other nodes, NETMBX. Each connection takes
  about 2000 bytes of the quota BYTLM. CMD does not work with device 7.

RELATIVE FILES
  DOPEN#1,"ADDRESS",L60    create or open, record length 1 to 254
  RECORD#1,(N)             go to record N, also RECORD#1,(N),byte
  PRINT#1,A$ : INPUT#1,A$  write and read a record
  If the record does not exist, DS$ is 50, RECORD NOT PRESENT; PRINT#
  then creates it. The file is called NAME.REL. Example: ADDRESS.BAS

COMMAND CHANNEL
  OPEN 15,8,15 : PRINT#15,"S0:NAME" : INPUT#15,A,B$,C,D
  Known are S (scratch), R (rename), C (copy), P (position in a relative
  file), I, V and UJ. N (format) and D (duplicate) always report 26,
  WRITE PROTECT ON. Direct access (U1, U2, B-, M-) is missing.

DELETING AND RENAMING
  SCRATCH"NAME"            deletes the file with ALL its versions
  SCRATCH"NAME.SEQ;2"      deletes version 2 only
  SCRATCH"A*"              * and ? are allowed
  RENAME"OLD" TO "NEW"     renames all versions, no wildcards
  In direct mode SCRATCH first lists the files and asks ARE YOU SURE?;
  only Y deletes. In a program it deletes without asking, as on the CBM.
  Deleted files are gone.
  Without a file type BASIC looks for .BAS and .SEQ. If the name matches
  both, nothing happens (64, FILE TYPE MISMATCH); then add the type.
  Directories (.DIR) are never deleted.

COPYING
  COPY"A" TO "B"           text files only, not .EXE, .OBJ, .OLB
  CONCAT"A" TO "B"         appends A to B

BEHAVIOUR
  - GET reads a key without waiting; without a key A$ is empty. RETURN
    gives CHR$(13). Lower case letters arrive as lower case. The arrow
    keys give the cursor codes 145, 17, 29 and 157, the delete key 20.
  - Over a network VMS may collect output before it sends it. BASIC makes
    it send the screen about 30 times per second. A GET right after PRINT
    sends it at once, which helps in games.
  - DIRECTORY shows all *.BAS and *.SEQ in the current directory, sizes
    in VMS blocks of 512 bytes. With a pattern: DIRECTORY"M*",
    DIRECTORY"*.*" or DIRECTORY"DISK:[DIR]*". D0, D1 and ON U8 are
    ignored.
  - The cursor is hidden while a program runs. It returns at INPUT,
    READY, errors and CTRL/C. If it stays away after CTRL/Y, RUN CBMBASIC
    and BYE bring it back.
  - CTRL/C is the STOP key, CONT works afterwards.
  - BYE, EXIT or CTRL/Z leaves the interpreter (extension).
  - Lower case is allowed; outside of strings, REM and DATA it is changed
    to upper case.
  - An empty answer to INPUT stops the program, as on the PET. CONT asks
    again.
  - Programs are stored as readable text in name.BAS. DSAVE creates a new
    version.
  - LOAD inside a program starts the new program and keeps the variables,
    as on the CBM.
  - Numbers have a 32 bit mantissa as in the original and reach 1.7E+38.
  - CHR$(147), 19, 17, 145, 29, 157, 18, 146 and 20 are converted to
    VT100 sequences. RETURN switches RVS off.

EXAMPLES
  DEMO.BAS     A tour of the commands
  MANDEL.BAS   Mandelbrot set with timing
  ADDRESS.BAS  Addresses in a relative file
  JINGLE.BAS   Jingle Bells in three voices, with lyrics
  SILENT.BAS   Silent Night for the SID
  FROGS.BAS    Tin Frogs, an original piece with beat and drum solos
  CHOIR.BAS    Three animated frogs sing Tin Frogs a cappella
  SPRITES.BAS  A fish meets a jellyfish, with collisions
  CHAT.BAS     Two users type to each other, also between two nodes
  SCREEN.BAS   Ball in screen memory, keyboard and SYS

SOURCES (comments are in German)
  BAS.H        Common definitions
  BASMAIN.C    Direct mode, error messages
  BASIO.C      Input and output, everything system dependent
  BASTOK.C     Tokens, LIST, program storage
  BASNUM.C     Floating point, number format
  BASVAR.C     Variables, arrays
  BASEXPR.C    Expressions
  BASEXEC.C    Commands
  BASDIR.C     DIRECTORY, SCRATCH, RENAME, COPY, DS$, command channel
  BASFILE.C    Files, relative files, CMD, ST
  BASNET.C     Device 7, mailboxes and DECnet
  BASMEM.C     Memory, screen memory, PEEK, POKE, WAIT
  BASCPU.C     6502 for SYS and USR
  BASSID.C     BANK 15, SID registers, CBM$SID
  BASVIC.C     BANK 15, sprites of the VIC-II
$$ENDE$$
$ WRITE SYS$OUTPUT "LIESMICH.TXT"
$ CREATE LIESMICH.TXT
$ DECK/DOLLARS="$$ENDE$$"
CBM BASIC 4.0 fuer VMS - V1.7
=============================
Englische Fassung: README.TXT

Interpreter in C fuer VAX (VAX C oder DEC C) und spaeter AXP (DEC C).
Neu geschrieben, kein uebersetztes 6502-ROM.

Copyright (c) 2026 Humpelschnurz. Freie Software unter der MIT-Lizenz,
siehe LICENSE.TXT.

INSTALLATION
  1. INSTALL.COM als Textdatei in ein leeres Verzeichnis auf der VAX
     uebertragen, am besten mit FTP im ASCII-Modus. Beim Einfuegen ins
     Terminalfenster gehen leicht Zeichen verloren.
  2. $ @INSTALL        prueft sich selbst auf Vollstaendigkeit, legt die
                       Quellen an und ruft BUILD.COM auf
  3. $ RUN CBMBASIC

  DEC C braucht unter VMS 5.5-2 zusaetzlich das Kit AACRT060 (DECC$SHR).
  Noetig ist ein C-Compiler: VAX C oder DEC C. GNU C ist in BUILD.COM
  vorbereitet, aber ungetestet.
  Spaeter genuegt @BUILD. Mit @BUILD VAXC, DECC oder GNUC laesst sich
  der Compiler vorgeben.

  Mit Dateiname starten (laedt DEMO.BAS und fuehrt es aus):
     $ CBMBASIC :== $dev:[verz]CBMBASIC.EXE
     $ CBMBASIC DEMO

VORHANDEN
  Befehle     PRINT ? INPUT LET IF/THEN GOTO GO TO GOSUB RETURN ON
              FOR/TO/STEP NEXT READ DATA RESTORE DIM REM END STOP
              RUN LIST NEW CLR CONT LOAD SAVE DLOAD DSAVE
              GET DEF FN DIRECTORY CATALOG
              OPEN CLOSE PRINT# INPUT# GET#
              SCRATCH RENAME COPY CONCAT VERIFY CMD
              DOPEN DCLOSE APPEND RECORD
              PEEK POKE WAIT SYS USR HEADER COLLECT BACKUP (nachgebildet,
              siehe unten)
  Funktionen  ABS ASC ATN CHR$ COS EXP INT LEFT$ LEN LOG MID$ POS
              RIGHT$ FRE RND SGN SIN SQR STR$ TAN VAL, TAB( SPC(
  Operatoren  + - * / ^ = < > AND OR NOT
  Variablen   A, A%, A$ und Felder; zwei Zeichen des Namens zaehlen
  Uhr         TI zaehlt 1/60 Sekunden seit dem Start, TI$ ist HHMMSS.
              Stellen mit TI$="000000"
  Status      ST ist nach INPUT# und GET# 64, wenn das Dateiende
              erreicht ist, sonst 0. DS und DS$ zeigen das Ergebnis des letzten
              Diskettenbefehls

  Damit sind alle Schluesselwoerter von BASIC 4.0 vorhanden.

BILDSCHIRMEDITOR
  Wie beim CBM liest RETURN die Zeile, auf der der Cursor steht. Also ein
  Programm mit LIST zeigen, in eine Zeile fahren, aendern, RETURN. Mit
  Cursor abwaerts verlaesst man die Liste. INPUT arbeitet genauso.
  Pfeiltasten      bewegen den Cursor
  Loeschtaste      loescht nach links (PC: Ruecktaste)
  Insert Here      fuegt ein Leerzeichen ein (PC: Einfg)
  Remove           loescht unter dem Cursor (PC: Entf)
  Find             linke obere Ecke (PC: Pos1)
  CTRL/U           leert die Zeile
  Die erste Pfeiltaste zeichnet das Terminal neu, danach benutzt BASIC
  die oberen 25 Zeilen wie bei POKE in den Schirm. Anders als beim CBM
  8032 darf eine Zeile laenger als 80 Zeichen sein, und Pfeiltasten
  bewegen den Cursor auch innerhalb von Anfuehrungszeichen.

SPEICHER: PEEK, POKE, WAIT
  Es gibt 64 KB nachgebildeten Speicher wie in einem CBM 8032. POKE
  aendert nie etwas am VMS-Prozess.
  32768-34767  Schirm, 25 Zeilen zu 80 Zeichen in Bildschirmcodes. PRINT
               und POKE wirken auf denselben Schirm. Beim ersten POKE in
               den Schirm wird das Terminal einmal neu gezeichnet, danach
               rollen nur noch die oberen 25 Zeilen. Hat das Terminal 24
               Zeilen, fehlt die unterste; besser ist
               $ SET TERMINAL/PAGE=25 oder mehr bei passendem Fenster.
               Grafikzeichen erscheinen als VT100-Linien oder aehnliche
               Zeichen.
  59468        12 Grafik, 14 Kleinschrift, auch CHR$(142) und CHR$(14).
               Das wirkt auf Zeichen, die mit POKE entstanden sind; PRINT
               zeigt Texte immer so, wie sie im Programm stehen.
  141-143      Uhr in 1/60 Sekunden
  151          gedrueckte Taste, sonst 255. Ein Terminal meldet kein
               Loslassen, deshalb gilt sie eine Zehntelsekunde.
  158, 623-632 Tastaturpuffer. POKE 623,13:POKE 158,1 drueckt RETURN: im
               Direktmodus wird die Zeile gelesen, auf der der Cursor
               steht, wie beim CBM.
  198, 216     Spalte und Zeile des Cursors, 159 RVS
  40-47, 54-55 Zeiger auf Programm und Variablen, laufende Zeile (nur
               lesen; 44 bis 47 sind geschaetzt)
  1025-        Programmtext mit Token wie im Original. Ein POKE dorthin
               aendert das Programm nicht.
  59456        Bit 5 wechselt bei jedem Lesen (Strahlruecklauf)
  59464, 59466, 59467   Ton: beim Einsetzen klingelt das Terminal einmal
  50003        160, Kennung von BASIC 4. Das uebrige ROM liefert 170.
  WAIT laesst sich mit CTRL/C abbrechen.

MASCHINENSPRACHE: SYS, USR
  SYS und USR fuehren 6502-Programme aus, die mit POKE im Speicher
  abgelegt wurden, mit allen dokumentierten Befehlen des 6502. Ein BRK
  zeigt die Register und kehrt zu READY zurueck, den Monitor gibt es
  nicht. USR springt ueber die Adresse in 1 und 2, das Argument und das
  Ergebnis stehen im Gleitkommaregister ab 94.
  Das ROM ist nicht dabei. Nachgebildet sind diese Aufrufe:
     $FFD2 $F266 Zeichen ausgeben    $FFCF Zeichen einer Eingabezeile
     $FFE4 Taste holen               $FFE1 STOP abfragen
     $FFCC $FFE7 $FFEA               $BB1D Text bei A/Y ausgeben
     $BADF neue Zeile                $D531 Leerzeichen
     $C92D FAC nach 17/18            $C2EA FAC nach 97/98
     $C4BC A/Y nach FAC              $FD16 Neustart (SYS 64790)
  Andere ROM-Adressen melden ihre Nummer und ?NOT IMPLEMENTED ERROR.
  Unterbrechungen (IRQ ueber 144/145) laufen nicht. Parameter hinter der
  Adresse, etwa SYS 826,5, gehen nicht.

TOENE: BANK 15 UND DER SID
  BANK 15 und POKE 55808 bis 55832 schreiben in die Register eines SID
  6581 wie bei den CBM 500/600/700. Das Terminalprogramm SIDTERM, das es
  getrennt gibt, spielt den Ton auf dem PC. BASIC fragt das Terminal vor
  dem ersten Ton nach seinem Typ und erkennt SIDTERM an der Antwort,
  einzustellen ist nichts. Andere Terminals bekommen keine Tondaten.
  Bleibt SIDTERM stumm, etwa weil es als VT100 gestartet ist, hilft
  $ DEFINE CBM$SID_TERM JA vor RUN CBMBASIC. Mit NEIN kommt nie Ton.
  Als lesbarer Text gehen die Werte an das Ziel des
  logischen Namens CBM$SID, etwa TXA1: oder SID.LOG. Alles Weitere steht
  in SID_D.TXT. BANK als Variablenname, etwa BANK=5, geht weiterhin.

SPRITES: BANK 15 UND DER VIC-II
  Acht Sprites wie beim CBM 500: Register ab 55296, Spritezeiger ab 54264,
  Muster im normalen Speicher. SIDTERM ab 0.18 zeigt sie im eigenen Fenster
  (SIDTERMW.EXE). SPRITES.BAS ist ein Beispiel, alles Weitere steht in
  SPRITES_D.TXT.

DISKETTE: HEADER, COLLECT, BACKUP
  Diese drei Befehle fassen keine Datei an. HEADER verhaelt sich wie bei
  einer Diskette mit Schreibschutz (?BAD DISK ERROR, DS = 26), COLLECT
  meldet 0, OK, BACKUP meldet 74, DRIVE NOT READY. Laufwerk 1 gibt es
  nicht.

DATEIEN
  OPEN 1,8,2,"NAME,S,W"    schreiben (,A = anhaengen)
  PRINT#1,A$
  CLOSE 1
  OPEN 1,8,2,"NAME,S,R"    lesen
  INPUT#1,A$ : IF ST=64 THEN Dateiende erreicht
  Dasselbe mit den Befehlen von BASIC 4.0:
  DOPEN#1,"NAME",W         schreiben, ohne W lesen
  APPEND#1,"NAME"          anhaengen
  DCLOSE#1                 schliessen, ohne Nummer alle
  Ohne Dateityp heisst die Datei NAME.SEQ. Es sind lesbare Textdateien.
  Schreiben legt unter VMS eine neue Version an, statt mit 63, FILE
  EXISTS abzubrechen. RUN, CLR, NEW und das Aendern einer Programmzeile
  schliessen alle Dateien.
  Fehlt eine Datei, laeuft das Programm wie beim Original weiter: Der
  Fehler steht in DS und DS$ (62, FILE NOT FOUND).

  Geraete: 0 Tastatur, 3 Bildschirm, 4 und 5 Drucker, 7 ein anderes
  BASIC-Programm (siehe NETZWERK), 1, 2 und 8 bis 15 Dateien.

  Drucker: OPEN 4,4:CMD 4:LIST und danach PRINT#4:CLOSE 4 schreibt nach
  CBMPRINT.LIS. Zeigt der logische Name CBM$PRINTER auf ein Geraet oder
  eine Warteschlange, geht die Ausgabe dorthin.

NETZWERK: ZWEI PROGRAMME REDEN MITEINANDER
  Geraet 7 verbindet zwei BASIC-Programme, auf derselben VAX oder ueber
  DECnet auf zwei Knoten. Eines bietet einen Namen an, das andere meldet
  sich dort an:
  OPEN 1,7,0,"CHAT"                    anbieten, wartet nicht
  OPEN 1,7,1,"CHAT"                    anmelden auf demselben Knoten
  OPEN 1,7,1,"KNOTEN::CHAT"            anmelden auf einem anderen Knoten
  OPEN 1,7,1,"KNOTEN BENUTZER PASSWORT::CHAT"   mit Anmeldung dort
  Danach benutzen beide Seiten die Datei in beide Richtungen:
  PRINT#1,A$     schickt ab. Wartet, bis sich jemand angemeldet hat
  INPUT#1,A$     wartet auf eine Zeile. CTRL/C bricht ab
  GET#1,A$       holt ein Zeichen, ohne zu warten
  CLOSE 1        beendet die Verbindung, die andere Seite bekommt noch
                 alles, was vorher abgeschickt wurde
  ST nach OPEN, PRINT#, INPUT# und GET#:
     0           in Ordnung
     2           GET#: nichts angekommen
     3           GET#: noch niemand angemeldet
     64          INPUT#: letzte Zeile, ihr fehlte das RETURN am Ende
     -128        keine Verbindung, oder die Gegenseite ist weg
  Klappt das Anmelden nicht, laeuft das Programm weiter, ST ist -128 und
  DS$ nennt den Grund. Ein einfaches Programm fuer beide Seiten:
     10 OPEN 1,7,1,"HALLO":IF ST=0 THEN 30
     20 CLOSE 1:OPEN 1,7,0,"HALLO"
     30 PRINT#1,"GRUESSE":INPUT#1,A$:PRINT A$
  Namen haben bis zu 31 Zeichen. Jedes OPEN bedient einen Partner; fuer
  mehrere denselben Namen mehrmals oeffnen (1,7,0 und 2,7,0 ...).
  Beispiel: CHAT.BAS

  Andere Knoten: BUILD.COM legt die Datei CBMNET.COM an. Sie gehoert auf
  dem Knoten, der den Namen anbietet, ins Login-Verzeichnis des Benutzers:
     $ COPY CBMNET.COM SYS$LOGIN:
  DECnet startet sie dort fuer jeden Partner. Ohne Benutzer und Passwort
  braucht es einen DECnet-Proxy. BASIC muss nicht auf beiden Knoten
  uebersetzt werden, CBMBASIC.EXE laesst sich kopieren; dann das
  Verzeichnis in CBMNET.COM anpassen. Ein Passwort im Programm kann jeder
  lesen, der das Programm lesen darf, besser danach fragen wie CHAT.BAS.
  Jeder auf dem Knoten kann sich unter einem angebotenen Namen anmelden.
  Noetig sind nur die Privilegien TMPMBX und fuer andere Knoten NETMBX.
  Jede Verbindung braucht etwa 2000 Byte der Quota BYTLM. CMD geht mit
  Geraet 7 nicht.

RELATIVE DATEIEN
  DOPEN#1,"ADDRESS",L60    anlegen oder oeffnen, Satzlaenge 1 bis 254
  RECORD#1,(N)             Satz N ansteuern, auch RECORD#1,(N),Byte
  PRINT#1,A$ : INPUT#1,A$  Satz schreiben und lesen
  Fehlt der Satz, steht 50, RECORD NOT PRESENT in DS$; PRINT# legt ihn
  dann an. Die Datei heisst NAME.REL. Beispiel: ADDRESS.BAS

BEFEHLSKANAL
  OPEN 15,8,15 : PRINT#15,"S0:NAME" : INPUT#15,A,B$,C,D
  Bekannt sind S (loeschen), R (umbenennen), C (kopieren), P (Satz
  ansteuern), I, V und UJ. N (formatieren) und D (duplizieren) melden
  immer 26, WRITE PROTECT ON. Direktzugriffe (U1, U2, B-, M-) fehlen.

LOESCHEN UND UMBENENNEN
  SCRATCH"NAME"            loescht die Datei mit ALLEN Versionen
  SCRATCH"NAME.SEQ;2"      loescht nur Version 2
  SCRATCH"A*"              * und ? sind erlaubt
  RENAME"ALT" TO "NEU"     benennt alle Versionen um, ohne Platzhalter
  Im Direktmodus zeigt SCRATCH erst die betroffenen Dateien und fragt
  ARE YOU SURE?; nur Y loescht. In einem Programm loescht es wie beim
  CBM ohne Rueckfrage. Geloeschte Dateien sind weg.
  Ohne Dateityp sucht BASIC nach .BAS und .SEQ. Passt der Name auf
  beides, passiert nichts (64, FILE TYPE MISMATCH); dann den Typ angeben.
  Verzeichnisse (.DIR) werden nie geloescht.

KOPIEREN
  COPY"A" TO "B"           nur Textdateien, nicht .EXE, .OBJ, .OLB
  CONCAT"A" TO "B"         haengt A an B an

VERHALTEN
  - GET holt eine Taste, ohne zu warten; ohne Taste ist A$ leer. RETURN
    liefert CHR$(13). Kleinbuchstaben kommen klein an. Pfeiltasten
    liefern die Cursorcodes 145, 17, 29 und 157, die Loeschtaste 20.
  - DIRECTORY zeigt alle *.BAS und *.SEQ im aktuellen Verzeichnis,
    Groesse in VMS-Bloecken zu 512 Byte. Mit Muster: DIRECTORY"M*",
    DIRECTORY"*.*" oder DIRECTORY"DISK:[DIR]*". D0, D1 und ON U8 werden
    ueberlesen.
  - Waehrend ein Programm laeuft, ist der Cursor ausgeblendet. Bei
    INPUT, READY, Fehlern und CTRL/C erscheint er wieder. Bleibt er nach
    CTRL/Y weg, holt ihn RUN CBMBASIC und BYE zurueck.
  - CTRL/C ist die STOP-Taste, danach geht CONT.
  - BYE, EXIT oder CTRL/Z beendet den Interpreter (Erweiterung).
  - Kleinschreibung ist erlaubt, ausserhalb von Texten, REM und DATA
    wird sie in Grossschreibung gewandelt.
  - Leere Eingabe bei INPUT beendet das Programm, wie auf dem PET.
    CONT stellt die Frage noch einmal.
  - Programme liegen als lesbarer Text in name.BAS. DSAVE legt unter
    VMS eine neue Version an.
  - LOAD aus einem Programm startet das neue Programm und behaelt die
    Variablen, wie beim CBM.
  - Zahlen haben wie im Original 32 Bit Mantisse und reichen bis
    1.7E+38. VAX und AXP rechnen dadurch gleich.
  - CHR$(147), 19, 17, 145, 29, 157, 18, 146 und 20 werden auf dem
    Terminal in VT100-Folgen umgesetzt. RETURN schaltet RVS aus.

BEISPIELE
  DEMO.BAS     Querschnitt durch die Befehle
  MANDEL.BAS   Mandelbrot-Menge mit Zeitmessung
  ADDRESS.BAS  Adressen in einer relativen Datei
  JINGLE.BAS   Jingle Bells, dreistimmig, mit Text
  SILENT.BAS   Stille Nacht fuer den SID
  FROGS.BAS    Tin Frogs, eigenes Stueck mit Beat und Trommelsolos
  CHOIR.BAS    Drei animierte Froesche singen Tin Frogs a cappella
  SPRITES.BAS  Ein Fisch trifft eine Qualle, mit Zusammenstoessen
  CHAT.BAS     Zwei Benutzer schreiben sich, auch zwischen zwei Knoten
  SCREEN.BAS   Ball im Schirmspeicher, Tastatur und SYS

QUELLEN
  BAS.H        gemeinsame Definitionen
  BASMAIN.C    Direktmodus, Fehlermeldungen
  BASIO.C      Ein-/Ausgabe, alles Systemabhaengige
  BASTOK.C     Token, LIST, Programmspeicher
  BASNUM.C     Gleitkomma, Zahlenformat
  BASVAR.C     Variablen, Felder
  BASEXPR.C    Ausdruecke
  BASEXEC.C    Befehle
  BASDIR.C     DIRECTORY, SCRATCH, RENAME, COPY, DS$, Befehlskanal
  BASFILE.C    Dateien, relative Dateien, CMD, ST
  BASNET.C     Geraet 7, Mailboxen und DECnet
  BASMEM.C     Speicher, Schirmspeicher, PEEK, POKE, WAIT
  BASCPU.C     6502 fuer SYS und USR
  BASSID.C     BANK 15, SID-Register, CBM$SID
  BASVIC.C     BANK 15, Sprites des VIC-II
$$ENDE$$
$ WRITE SYS$OUTPUT "BAS.H"
$ CREATE BAS.H
$ DECK/DOLLARS="$$ENDE$$"
/*
 * BAS.H - gemeinsame Definitionen des CBM-BASIC-V4-Interpreters
 *
 * Sprachumfang: C89 ohne alles, was VAX C V3.x nicht kennt
 * (kein "signed", kein ## oder #, keine String-Verkettung).
 * Externe Namen: eindeutig ohne Gross/Klein, hoechstens 31 Zeichen.
 */
#ifndef BAS_H
#define BAS_H

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <setjmp.h>

/* VMS erkennen: VAX C, DEC C (VAX, AXP) oder GNU C */
#ifdef VMS
#define ON_VMS 1
#else
#ifdef VAXC
#define ON_VMS 1
#else
#ifdef __VMS
#define ON_VMS 1
#endif
#endif
#endif

#ifdef ON_VMS
#define EXIT_GOOD 1             /* SS$_NORMAL */
#else
#define EXIT_GOOD 0
#endif

typedef unsigned char UCH;

#define BAS_VERSION "V1.7"

#define LINE_SIZE   2400        /* Eingabezeile bzw. Zeile in Datei      */
#define MAX_LINENO  63999L
#define MAX_STRING  255
#define MAX_STACK   200         /* FOR- und GOSUB-Ebenen zusammen        */
#define MAX_DEPTH   100         /* Schachtelung in Ausdruecken           */
#define MAX_DIMS    16
#define MAX_ELEMS   4000000L    /* Elemente je Feld                      */

/* ---- Token von BASIC 4.0 (Codes wie im Original-ROM) ---- */
#define T_END     128
#define T_FOR     129
#define T_NEXT    130
#define T_DATA    131
#define T_INPUTN  132
#define T_INPUT   133
#define T_DIM     134
#define T_READ    135
#define T_LET     136
#define T_GOTO    137
#define T_RUN     138
#define T_IF      139
#define T_RESTORE 140
#define T_GOSUB   141
#define T_RETURN  142
#define T_REM     143
#define T_STOP    144
#define T_ON      145
#define T_WAIT    146
#define T_LOAD    147
#define T_SAVE    148
#define T_DEF     150
#define T_VERIFY  149
#define T_POKE    151
#define T_PRINTN  152
#define T_PRINT   153
#define T_CONT    154
#define T_LIST    155
#define T_CLR     156
#define T_CMD     157
#define T_SYS     158
#define T_OPEN    159
#define T_CLOSE   160
#define T_GET     161
#define T_NEW     162
#define T_TAB     163
#define T_TO      164
#define T_FN      165
#define T_SPC     166
#define T_THEN    167
#define T_NOT     168
#define T_STEP    169
#define T_PLUS    170
#define T_MINUS   171
#define T_MUL     172
#define T_DIV     173
#define T_POW     174
#define T_AND     175
#define T_OR      176
#define T_GT      177
#define T_EQ      178
#define T_LT      179
#define T_SGN     180
#define T_INT     181
#define T_ABS     182
#define T_USR     183
#define T_FRE     184
#define T_POS     185
#define T_SQR     186
#define T_RND     187
#define T_LOG     188
#define T_EXP     189
#define T_COS     190
#define T_SIN     191
#define T_TAN     192
#define T_ATN     193
#define T_PEEK    194
#define T_LEN     195
#define T_STRS    196
#define T_VAL     197
#define T_ASC     198
#define T_CHRS    199
#define T_LEFTS   200
#define T_RIGHTS  201
#define T_MIDS    202
#define T_GO      203
#define T_CONCAT  204
#define T_DOPEN   205
#define T_DCLOSE  206
#define T_RECORD  207
#define T_HEADER  208
#define T_COLLECT 209
#define T_BACKUP  210
#define T_COPY    211
#define T_APPEND  212
#define T_DSAVE   213
#define T_DLOAD   214
#define T_CATALOG 215
#define T_RENAME  216
#define T_SCRATCH 217
#define T_DIRECT  218
#define T_LAST    218
#define T_BANK    220            /* aus dem BASIC der CBM 500/600/700 */

/* ---- Fehlernummern, Reihenfolge wie err_text[] in BASMAIN.C ---- */
#define E_NEXT     0
#define E_SYNTAX   1
#define E_RETURN   2
#define E_DATA     3
#define E_QUANT    4
#define E_OVERFLOW 5
#define E_MEMORY   6
#define E_UNDEF    7
#define E_SUBSCR   8
#define E_REDIM    9
#define E_DIVZERO  10
#define E_DIRECT   11
#define E_TYPE     12
#define E_STRLONG  13
#define E_COMPLEX  14
#define E_CONT     15
#define E_NOFILE   16
#define E_LOAD     17
#define E_SAVE     18
#define E_NOTIMPL  19
#define E_UNDEFFN  20
#define E_FILEOPEN 21
#define E_NOTOPEN  22
#define E_NOTINPUT 23
#define E_NOTOUTPUT 24
#define E_MANYFILES 25
#define E_NODEVICE 26
#define E_NONAME   27
#define E_FILEDATA 28
#define E_WRITE    29
#define E_VERIFY   30
#define E_BADDISK  31

/* ---- Datentypen ---- */
#define V_NUM 0                 /* A   */
#define V_INT 1                 /* A%  */
#define V_STR 2                 /* A$  */

typedef struct line_s {
    struct line_s *next;
    long no;
    UCH text[1];                /* Token-Text, mit 0 abgeschlossen */
} LINE;

typedef struct {
    int type;                   /* V_NUM oder V_STR */
    int len;
    double num;
    UCH s[MAX_STRING + 1];
} VAL;

typedef struct {
    UCH *p;
    int len;
} STR;

#define SYS_TI 1                /* TI und TI$ */
#define SYS_ST 2
#define SYS_DS 3                /* DS und DS$ */

typedef struct {                /* Ziel einer Zuweisung */
    int type;
    int sys;                    /* SYS_TI, SYS_ST: np und sp sind NULL */
    double *np;
    STR *sp;
} LVAL;

/* ---- BASMAIN.C ---- */
extern LINE *prog;              /* erste Programmzeile                  */
extern LINE *cur;               /* laufende Zeile, NULL = Direktmodus   */
extern UCH *tp;                 /* Textzeiger                           */
extern void error(int nr);      /* error(int nr): kehrt nicht zurueck   */
extern void back_to_ready(void);
extern void cold_start(void);   /* wie Einschalten, kehrt nicht zurueck */

/* ---- BASIO.C ---- */
extern volatile int brk_flag;   /* CTRL/C gedrueckt */
extern int out_col;
extern void io_init(void);
extern void out_flush(void);
extern void out_fresh(void);
extern void out_char(int c);
extern void out_pchar(int c);
extern void out_str(char *s);
extern void out_nl(void);
extern int  read_line(FILE *fp, char *buf);
extern int  get_key(void);
extern void short_wait(void);
extern void out_term(char *s);  /* nur ans Terminal, am Schirm vorbei */
extern int  out_is_term(void);
extern void io_end(void);
extern long io_ms(void);
extern int  out_is_sidterm(void);
extern void out_sync(void);
extern void out_tone(char *s);
extern void out_tick(void);
extern void out_get(void);
extern void out_poked(void);
extern void key_poll(void);
extern int  key_down(void);
extern int  key_ended(void);
extern FILE *open_file(char *name, char *mode, char *ext);
extern int  out_redirect(FILE *fp, int col);
extern int  out_capture(UCH *buf, int max);
extern void out_home(void);
extern double clock_ticks(void);
extern void clock_ticks_set(double t);
extern void clock_text(char *buf);
extern void clock_set(UCH *s, int len);

/* ---- BASMEM.C ---- */
extern void mem_init(int page);
extern void mem_stale(void);
extern void mem_ready(void);
extern int  mem_peek(long a);
extern void mem_poke(long a, int v);
extern long mem_addr(double x);
extern UCH *mem_block(int n);
extern void mem_wait(long a, int mask, int flip);
extern void scr_char(int c);
extern void scr_newline(void);
extern void scr_typed(char *s);
extern void scr_control(int c);
extern void scr_fix(void);
extern void scr_lost(void);
extern void scr_end(void);
extern int  scr_live(void);
extern int  scr_text(int from, char *buf);
extern void scr_where(int *r, int *c);
extern void scr_edit(int on);
extern void scr_key(int c);
extern int  scr_line(char *buf, int max);
extern void key_put(int c);
extern int  key_take(void);
extern int  key_count(void);

/* ---- BASSID.C ---- */
extern void bank_set(int n);
extern int  bank_peek(long a);
extern void bank_poke(long a, int v);
extern void sid_tick(void);
extern void sid_flush(void);
extern void sid_quiet(void);
extern void sid_ready(void);
extern void sid_reset(void);
extern int  sid_term(void);

/* ---- BASVIC.C ---- */
extern int  vic_on;
extern void vic_memory(void);
extern void vic_flush(void);
extern void vic_tick(void);
extern int  vic_peek(long a);
extern int  vic_poke(long a, int v);
extern void vic_reset(void);

/* ---- BASCPU.C ---- */
extern void cpu_sys(long a);
extern double cpu_usr(double x);

/* ---- BASTOK.C ---- */
extern void crunch(char *src, UCH *dst);
extern void list_line(LINE *l, FILE *fp);
extern void store_line(LINE **head, long no, UCH *text);
extern void free_lines(LINE *l);
extern LINE *find_line(long no);
extern long scan_lineno(UCH **pp);

/* Was an einer Stelle des Programmtextes steht, merkt sich der
   Interpreter: Konstante, Variable, Feld oder Sprungziel. Ungueltig wird
   alles, sobald sich Text oder Variablenspeicher aendert (cache_drop). */
#define C_NUM  1                /* Konstante, np zeigt auf num      */
#define C_VAR  2                /* einfache Variable                */
#define C_ARR  3                /* Feld, end steht hinter der ( */
#define C_LINE 4                /* Zeilennummer eines Sprungs       */

typedef struct {
    UCH *p;                     /* Stelle im Text, NULL = frei */
    UCH *end;                   /* wie es dahinter weitergeht  */
    int kind;
    int type;
    double num;
    double *np;
    STR *sp;
    char *ref;                  /* Feld oder Zeile */
} CACHE;

#define CACHE_SIZE 1024
#define CACHE_AT(q) (&cache[(int)((unsigned long)(q) & (CACHE_SIZE - 1))])
extern CACHE cache[];
extern void cache_drop(void);
extern CACHE *cache_new(UCH *p, int kind);

/* ---- BASNUM.C ---- */
extern double fl_add(double a, double b);
extern double fl_mul(double a, double b);
extern double fl_div(double a, double b);
extern double fl_pow(double a, double b);
extern double fl_exp(double a);
extern double fl_func(int tok, double a);
extern double scan_num(UCH **pp);
extern double scan_snum(UCH **pp);
extern void fmt_num(double x, char *buf);
extern void rnd_init(void);

/* ---- BASVAR.C ---- */
extern void clear_vars(void);
extern void get_lval(LVAL *lv);
extern void dim_var(void);
extern void def_func(void);
extern double call_func(void);
extern void clear_funcs(void);
extern long bytes_free(void);
extern void set_num(LVAL *lv, double x);
extern void set_str(LVAL *lv, UCH *s, int len);

/* ---- BASEXPR.C ---- */
extern int  skip_blanks(void);
/* naechstes Zeichen ohne Leerzeichen, tp bleibt darauf stehen */
#define peekc() (*tp == ' ' ? skip_blanks() : (int)*tp)
extern void expect(int c);
extern void eval(VAL *v);
extern double eval_num(void);
extern void eval_str(VAL *v);
extern int  eval_byte(void);
extern int  to_int16(double x);
extern int  to_byte(double x);
extern int  expr_depth;

/* ---- BASFILE.C ---- */
extern int  io_status;
extern void file_open(int lf, int dev, int sa, char *spec);
extern void file_close(int lf);
extern void file_close_all(void);
extern void file_close_disk(void);
extern void file_dopen(int lf, char *name, int mode, int reclen);
extern void file_record(int lf, long rec, int byte);
extern void file_position(int sa, long rec, int byte);
extern void file_cmd(int lf);
extern void file_out_abort(void);
extern void file_out(int lf);
extern void file_out_end(void);
extern void file_line(int lf, char *buf);
extern int  file_char(int lf);

/* ---- BASNET.C ---- */
#define NET_NAME 31             /* laengster Name */
#define MAX_NETS 10

#define NET_WAIT  1             /* noch niemand da */
#define NET_JOIN  2             /* wartet auf Antwort, nur intern */
#define NET_ASKED 3             /* nur im Vermittler */
#define NET_LINK  4             /* verbunden */
#define NET_GONE  5             /* Gegenseite weg */

typedef struct net_s NET;

extern NET *net_open(char *spec, int offer);
extern char *net_reason(void);
extern int  net_state(NET *n);
extern void net_poll(NET *n);
extern int  net_count(NET *n);
extern int  net_look(NET *n, int i);
extern void net_drop(NET *n, int count);
extern int  net_put(NET *n, UCH *data, int len);
extern void net_close(NET *n);
extern void net_arm(void);
extern void net_pause(int ms);
extern void net_tick(void);
extern void net_end(void);
extern void net_serve(void);

/* ---- BASDIR.C ---- */
extern int  ds_code;
extern void ds_set(int code, int track);
extern void ds_say(char *text);
extern void ds_message(char *buf);
extern void list_directory(char *pattern);
extern int  you_sure(void);
extern void scratch_files(char *pattern);
extern void rename_file(char *from, char *to);
extern void copy_file(char *from, char *to);
extern void concat_file(char *from, char *to);
extern void ds_command(char *s, int len);
extern char *clean_name(char *s);
extern int  has_wild(char *s);
extern int  has_ext(char *name, char *ext);
extern int  dir_first(char *pattern, char *ext, char *full);

/* ---- BASEXEC.C ---- */
extern UCH *skip_stmt(UCH *p);
extern void reset_run(void);
extern void purge_direct(void);
extern void run_loop(void);
extern void load_prog(char *name);

#define IS_DIGIT(c) ((c) >= '0' && (c) <= '9')
#define IS_UPPER(c) ((c) >= 'A' && (c) <= 'Z')
#define IS_LOWER(c) ((c) >= 'a' && (c) <= 'z')

#endif
$$ENDE$$
$ WRITE SYS$OUTPUT "BASMAIN.C"
$ CREATE BASMAIN.C
$ DECK/DOLLARS="$$ENDE$$"
/*
 * BASMAIN.C - Hauptprogramm, Direktmodus, Fehlerbehandlung
 */
#include "bas.h"

LINE *prog = NULL;
LINE *cur = NULL;
UCH *tp = NULL;

static jmp_buf ready_jb;
static char inbuf[LINE_SIZE];
static UCH dirbuf[LINE_SIZE];
static char *start_file = NULL;

static char *err_text[] = {
    "NEXT WITHOUT FOR", "SYNTAX", "RETURN WITHOUT GOSUB", "OUT OF DATA",
    "ILLEGAL QUANTITY", "OVERFLOW", "OUT OF MEMORY", "UNDEF'D STATEMENT",
    "BAD SUBSCRIPT", "REDIM'D ARRAY", "DIVISION BY ZERO", "ILLEGAL DIRECT",
    "TYPE MISMATCH", "STRING TOO LONG", "FORMULA TOO COMPLEX",
    "CAN'T CONTINUE", "FILE NOT FOUND", "LOAD", "SAVE", "NOT IMPLEMENTED",
    "UNDEF'D FUNCTION", "FILE OPEN", "FILE NOT OPEN", "NOT INPUT FILE",
    "NOT OUTPUT FILE", "TOO MANY FILES", "DEVICE NOT PRESENT",
    "MISSING FILE NAME", "FILE DATA", "WRITE", "VERIFY", "BAD DISK"
};

void back_to_ready(void)
{
    longjmp(ready_jb, 1);
}

void error(int nr)
{
    char buf[80];

    file_out_abort();
    if (out_col != 0)
        out_nl();
    out_char('?');
    out_str(err_text[nr]);
    out_str(" ERROR");
    if (cur != NULL) {
        sprintf(buf, " IN %ld", cur->no);
        out_str(buf);
    }
    reset_run();
    back_to_ready();
}

static void direct_line(void)
{
    char *p;
    UCH *u;
    long no;

    p = inbuf;
    while (*p == ' ' || *p == '\t')
        p++;
    if (IS_DIGIT(*p)) {
        crunch(p, dirbuf);
        u = dirbuf;
        no = scan_lineno(&u);
        store_line(&prog, no, u);
        clear_vars();
        reset_run();
        return;
    }
    /* BYE und EXIT gibt es im Original nicht: zurueck zu DCL */
    if (strcmp(p, "BYE") == 0 || strcmp(p, "bye") == 0 ||
        strcmp(p, "EXIT") == 0 || strcmp(p, "exit") == 0) {
        out_flush();
        exit(EXIT_GOOD);
    }
    cache_drop();
    crunch(p, dirbuf);
    if (dirbuf[0] == 0)
        return;
    purge_direct();
    tp = dirbuf;
    run_loop();
    back_to_ready();
}

static void banner(void)
{
    out_str("*** CBM BASIC 4.0 *** ");
    out_str(BAS_VERSION);
    out_nl();
    out_nl();
    sprintf(inbuf, " %ld BYTES FREE", bytes_free());
    out_str(inbuf);
    out_nl();
}

/* SYS 64790: Programm, Variablen und Speicher sind danach leer */
void cold_start(void)
{
    LINE *l;

    file_out_abort();
    clear_vars();
    l = prog;
    prog = NULL;
    free_lines(l);
    reset_run();
    out_pchar(147);
    mem_init(0);
    sid_reset();
    banner();
    back_to_ready();
}

int main(int argc, char **argv)
{
    int n;

    /* So startet CBMNET.COM den Vermittler fuer andere Knoten */
    if (argc > 1 && (strcmp(argv[1], "/NET") == 0 ||
                     strcmp(argv[1], "/net") == 0)) {
        net_serve();
        exit(EXIT_GOOD);
    }
    io_init();
    rnd_init();
    dirbuf[0] = 0;
    tp = dirbuf;
    if (argc > 1)
        start_file = argv[1];
    banner();

    if (setjmp(ready_jb) == 0 && start_file != NULL) {
        load_prog(start_file);
        reset_run();
        dirbuf[0] = T_RUN;
        dirbuf[1] = 0;
        tp = dirbuf;
        run_loop();
    }
    /* Hierher auch nach jedem Fehler und nach jedem Direktbefehl */
    cur = NULL;
    expr_depth = 0;
    sid_ready();
    brk_flag = 0;
    if (out_col != 0)
        out_nl();
    out_nl();
    out_str("READY.");
    out_nl();
    for (;;) {
        out_flush();
        n = read_line(stdin, inbuf);
        out_home();
        if (n == -1 && brk_flag) {
            brk_flag = 0;
            continue;
        }
        if (n == -1)
            break;
        if (n == -2)
            error(E_STRLONG);
        brk_flag = 0;
        direct_line();
    }
    out_flush();
    exit(EXIT_GOOD);
    return 0;
}
$$ENDE$$
$ WRITE SYS$OUTPUT "BASIO.C"
$ CREATE BASIO.C
$ DECK/DOLLARS="$$ENDE$$"
/*
 * BASIO.C - Ein-/Ausgabe und alles, was vom Betriebssystem abhaengt
 */
#include "bas.h"
#include <signal.h>
#include <math.h>
#ifdef ON_VMS
#include <unixio.h>
#include <iodef.h>
#include <descrip.h>
#include <dvidef.h>
extern int sys$gettim();
extern int sys$assign();
extern int sys$qiow();
extern int lib$wait();
extern int lib$getdvi();
#else
#include <sys/types.h>
#include <sys/time.h>
#include <termios.h>
#include <sys/ioctl.h>
extern int read(int fd, char *buf, unsigned long n);
extern int isatty(int fd);
#endif

#define OBUF_SIZE 256

volatile int brk_flag = 0;
int out_col = 0;

static char obuf[OBUF_SIZE];
static int olen = 0;
static int is_term = 0;

static FILE *redir = NULL;      /* Ziel von PRINT#, NULL = Bildschirm */
static int screen_col = 0;

static UCH *cap_buf = NULL;     /* Ausgabe in den Speicher */
static int cap_len = 0;
static int cap_max = 0;
static int cap_col = 0;

#ifdef ON_VMS
/* Ausgabe auf das Terminal geht direkt an den Terminaltreiber. Die
   C-Laufzeitbibliothek stellt den Zeilenvorschub VOR die Zeile und nur den
   Wagenruecklauf dahinter; der Cursor bliebe nach PRINT "X" also am
   Anfang der Zeile X stehen statt wie beim CBM in der naechsten. */
static unsigned short out_chan = 0;

/* 1 = seit der letzten Ausgabe wurde nichts gelesen. Ueber DECnet liegt
   sie dann evtl. noch bei VMS, siehe out_push */
static int unsent = 0;

/* 1 = nach einer Eingabezeile fehlt noch der Zeilenvorschub */
static int lf_owed = 1;

static void set_dev(struct dsc$descriptor_s *d, char *name)
{
    d->dsc$w_length = strlen(name);
    d->dsc$b_dtype = DSC$K_DTYPE_T;
    d->dsc$b_class = DSC$K_CLASS_S;
    d->dsc$a_pointer = name;
}

static void term_write(char *buf, int len)
{
    unsigned short iosb[4];

    int func;

    /* Laeuft der Schirmspeicher mit, soll der Treiber keine Umbrueche
       einfuegen: er kennt die Cursorposition dann nicht */
    func = scr_live() ? IO$_WRITEVBLK | IO$M_NOFORMAT : IO$_WRITEVBLK;
    (void)sys$qiow(0, out_chan, func, iosb, 0, 0,
                   buf, len, 0, 0, 0, 0);
    unsent = 1;
}

/* Ueber DECnet sammelt VMS die Ausgabe, bis ein Paket voll ist. Eine
   Frage nach dem Tastaturpuffer schickt sie sofort ab. */
static void out_push(void)
{
    unsigned short iosb[4];
    unsigned int count[2];

    if (out_chan != 0)
        (void)sys$qiow(0, out_chan, IO$_SENSEMODE | IO$M_TYPEAHDCNT, iosb,
                       0, 0, count, 8, 0, 0, 0, 0);
    unsent = 0;
}
#endif

/* Schon gelesene, noch nicht verarbeitete Tasten */
#define KEY_BLOCK 80
#define KEY_WAIT  2             /* Sekunden, danach CTRL/C pruefen */
static char key_buf[KEY_BLOCK];
static volatile int key_pos = 0;
static volatile int key_len = 0;

static void on_break(int sig)
{
    key_len = 0;
    signal(SIGINT, on_break);   /* VMS setzt den Handler zurueck */
    brk_flag = 1;
    scr_lost();
}

/* Sekunden seit dem letzten Aufruf mit restart = 1 */
#define DAY_TICKS 5184000.0
static double clock_base = 0.0;

#ifdef ON_VMS
static double elapsed(int restart)
{
    static unsigned int start[2];
    unsigned int now[2];        /* 64 Bit in Schritten von 100 ns */

    (void)sys$gettim(now);
    if (restart) {
        start[0] = now[0];
        start[1] = now[1];
    }
    return (((double)now[1] - (double)start[1]) * 4294967296.0 +
            ((double)now[0] - (double)start[0])) / 10000000.0;
}
#else
static double elapsed(int restart)
{
    static struct timeval start;
    struct timeval now;

    gettimeofday(&now, NULL);
    if (restart)
        start = now;
    return (double)(now.tv_sec - start.tv_sec) +
           (double)(now.tv_usec - start.tv_usec) / 1000000.0;
}
#endif

/* Zeilen des Terminals */
static int term_page(void)
{
    int n;
#ifdef ON_VMS
#ifdef DVI$_TT_PAGE
    static struct dsc$descriptor_s dev;
    unsigned int val;
    int item;

    set_dev(&dev, "SYS$OUTPUT");
    item = DVI$_TT_PAGE;
    val = 0;
    n = 0;
    if (lib$getdvi(&item, 0, &dev, &val, 0, 0) & 1)
        n = (int)val;
#else
    n = 24;
#endif
#else
    struct winsize ws;

    n = ioctl(1, TIOCGWINSZ, &ws) == 0 ? ws.ws_row : 0;
#endif
    return n > 4 ? n : 24;
}

/* Millisekunden seit dem ersten Aufruf, in Schritten von 10. Anders als
   TI laesst sich diese Uhr nicht stellen. */
long io_ms(void)
{
    static int first = 1;
#ifdef ON_VMS
    static unsigned int start[2];
    unsigned int now[2];

    (void)sys$gettim(now);
    if (first) {
        first = 0;
        start[0] = now[0];
        start[1] = now[1];
    }
    return (long)((((double)now[1] - (double)start[1]) * 4294967296.0 +
                   ((double)now[0] - (double)start[0])) / 100000.0) * 10;
#else
    static struct timeval start;
    struct timeval now;

    gettimeofday(&now, NULL);
    if (first) {
        first = 0;
        start = now;
    }
    return ((now.tv_sec - start.tv_sec) * 1000L +
            (now.tv_usec - start.tv_usec) / 1000) / 10 * 10;
#endif
}

void io_init(void)
{
    is_term = (isatty(1) == 1);
#ifdef ON_VMS
    if (is_term) {
        static struct dsc$descriptor_s dev;

        set_dev(&dev, "SYS$OUTPUT");
        if (!(sys$assign(&dev, &out_chan, 0, 0) & 1))
            out_chan = 0;       /* dann doch ueber stdout */
    }
#endif
    mem_init(is_term ? term_page() : 25);
    signal(SIGINT, on_break);
    (void)atexit(io_end);
    (void)elapsed(1);
}

/* ---- TI und TI$: Uhr in 1/60 Sekunden, 0 beim Start ---- */

double clock_ticks(void)
{
    double t;

    t = floor((elapsed(0) + clock_base) * 60.0);
    return t - floor(t / DAY_TICKS) * DAY_TICKS;
}

void clock_ticks_set(double t)
{
    clock_base = t / 60.0;
    (void)elapsed(1);
}

/* HHMMSS, braucht 7 Byte */
void clock_text(char *buf)
{
    long s;

    s = (long)(clock_ticks() / 60.0);
    sprintf(buf, "%02ld%02ld%02ld", s / 3600, s / 60 % 60, s % 60);
}

void clock_set(UCH *s, int len)
{
    int i;
    long h, m;

    if (len != 6)
        error(E_QUANT);
    for (i = 0; i < 6; i++)
        if (!IS_DIGIT(s[i]))
            error(E_QUANT);
    h = (s[0] - '0') * 10 + (s[1] - '0');
    m = (s[2] - '0') * 10 + (s[3] - '0');
    clock_base = (double)(h * 3600 + m * 60 +
                          (s[4] - '0') * 10 + (s[5] - '0'));
    (void)elapsed(1);
}

/* 1 = in obuf steht etwas aus POKE in den Schirmspeicher */
static int poked = 0;

void out_poked(void)
{
    poked = 1;
}

/* Gesammelt ausgeben: unter VMS kostet jeder Schreibzugriff ein QIO */
static void out_write(void)
{
    poked = 0;
    sid_flush();                /* Ton und Text in ihrer Reihenfolge */
    if (olen > 0)
        vic_flush();
#ifdef ON_VMS
    if (out_chan != 0) {
        if (olen > 0)
            term_write(obuf, olen);
        olen = 0;
        return;
    }
#endif
    if (olen > 0)
        fwrite(obuf, 1, olen, stdout);
    olen = 0;
}

void out_flush(void)
{
    scr_fix();
    out_write();
    fflush(stdout);
}

/* Ausgabe in eine Datei lenken (Spalte col) oder mit NULL zurueck auf den
   Schirm. Liefert die zuletzt erreichte Spalte. */
int out_redirect(FILE *fp, int col)
{
    int old;

    old = out_col;
    if (fp != NULL) {
        screen_col = out_col;
        out_col = col;
    } else if (redir != NULL) {
        out_col = screen_col;
    }
    redir = fp;
    return old;
}

/* Ausgabe in buf sammeln, mit NULL beenden. Liefert dann die Laenge. */
int out_capture(UCH *buf, int max)
{
    int n;

    n = cap_len;
    if (buf != NULL) {
        cap_col = out_col;
        out_col = 0;
    } else {
        out_col = cap_col;
    }
    cap_buf = buf;
    cap_max = max;
    cap_len = 0;
    return n;
}

/* Nach einer Tastatureingabe steht der Schirm wieder in Spalte 0 */
void out_home(void)
{
    if (redir != NULL)
        screen_col = 0;
    else
        out_col = 0;
}

static void out_raw(int c)
{
    if (cap_buf != NULL) {
        if (cap_len < cap_max)
            cap_buf[cap_len++] = (UCH)c;
        return;
    }
    if (redir != NULL) {
        putc(c, redir);
        return;
    }
#ifdef ON_VMS
    if (lf_owed && out_chan != 0) {
        lf_owed = 0;
        obuf[olen++] = '\n';    /* nach dem Lesen ist obuf leer */
    }
#endif
    if (olen >= OBUF_SIZE)
        out_write();
    obuf[olen++] = (char)c;
}

/* Vor GET: Text sofort zeigen. Nach POKE in den Schirm wartet er auf
   out_tick: oft ist eine Figur gerade geloescht und noch nicht neu
   gezeichnet, sie waere sonst kaum zu sehen. */
void out_get(void)
{
    if (!poked)
        out_fresh();
}

/* Ausgabe zeigen, Cursor weg von der letzten Eingabezeile */
void out_fresh(void)
{
#ifdef ON_VMS
    if (lf_owed && out_chan != 0) {
        lf_owed = 0;
        obuf[olen++] = '\n';
    }
#endif
    out_flush();
}

void out_nl(void)
{
    if (cap_buf != NULL) {
        out_raw(13);
        out_col = 0;
        return;
    }
    if (redir != NULL) {
        putc('\n', redir);
        out_col = 0;
        return;
    }
    scr_control(146);           /* RETURN schaltet RVS aus */
    scr_fix();
#ifdef ON_VMS
    if (out_chan != 0)
        out_raw('\r');
#endif
    out_raw('\n');
    scr_newline();
    if (is_term)
        out_flush();
    else
        out_write();
    out_col = 0;
}

void out_char(int c)
{
    if (cap_buf == NULL && redir == NULL) {
        scr_fix();
        out_raw(c);
        scr_char(c);
    } else {
        out_raw(c);
    }
    out_col++;
}

void out_str(char *s)
{
    while (*s)
        out_char(*s++);
}

/* Vom Schirmspeicher ans Terminal, auch waehrend CMD */
void out_term(char *s)
{
    if (!is_term)
        return;
#ifdef ON_VMS
    if (lf_owed && out_chan != 0) {
        lf_owed = 0;
        obuf[olen++] = '\n';
    }
#endif
    while (*s) {
        if (olen >= OBUF_SIZE)
            out_write();
        obuf[olen++] = *s++;
    }
}

/* Bisherigen Text hinausschicken, bevor ein neuer Ton beginnt */
void out_sync(void)
{
    if (olen > 0) {
        out_write();
        fflush(stdout);
    }
}

/* Steuerfolge fuer den Ton in einem Stueck ans Terminal. NOFORMAT, sonst
   zaehlt der Treiber ihre Zeichen als Spalten und bricht die Zeile um. */
void out_tone(char *s)
{
#ifdef ON_VMS
    unsigned short iosb[4];

    if (out_chan == 0)
        return;
    (void)sys$qiow(0, out_chan, IO$_WRITEVBLK | IO$M_NOFORMAT, iosb, 0, 0,
                   s, strlen(s), 0, 0, 0, 0);
    out_push();
#else
    fputs(s, stdout);
    fflush(stdout);
#endif
}

int out_is_term(void)
{
    return is_term;
}

/* Der Cursor ist wie beim CBM nur bei Eingaben zu sehen */
static int cursor_on = 0;       /* beim Start sicherheitshalber zeigen */

static void cursor(int on)
{
    if (on == cursor_on || !is_term)
        return;
    out_term(on ? "\033[?25h" : "\033[?25l");
    cursor_on = on;
}

/* Beim Verlassen, auch wenn DCL das Programm nach CTRL/Y beendet */
void io_end(void)
{
    net_end();
    sid_reset();
    scr_end();
    cursor(1);
    out_write();
    fflush(stdout);
}

/* Hin und wieder aufrufen: zeigt, was ohne Zeilenende ausgegeben wurde,
   aber hoechstens alle 1/30 s, denn jedes Schreiben kostet ein QIO */
void out_tick(void)
{
    static double since = -1.0;
    double now;

    sid_tick();
    vic_tick();
    if (!is_term)
        return;
    cursor(0);
#ifdef ON_VMS
    if (olen == 0 && !unsent) {
#else
    if (olen == 0) {
#endif
        since = -1.0;
        return;
    }
    now = clock_ticks();
    if (since < 0.0 || now < since) {
        since = now;
    } else if (now - since >= 2.0) {
        out_write();
        fflush(stdout);
#ifdef ON_VMS
        out_push();
#endif
        since = -1.0;
    }
}

/* Zeichen aus PRINT: CBM-Steuerzeichen in VT100-Folgen umsetzen */
void out_pchar(int c)
{
    if (redir != NULL || cap_buf != NULL) {  /* unveraendert */
        if (c == 13)
            out_nl();
        else
            out_char(c);
        return;
    }
    switch (c) {
    case 13:  out_nl(); break;
    case 147: scr_control(c); out_col = 0; break;
    case 19:  scr_control(c); out_col = 0; break;
    case 29:  scr_control(c); out_col++; break;
    case 20:
    case 157: scr_control(c); if (out_col > 0) out_col--; break;
    case 17: case 145: case 18: case 146: case 14: case 142:
        scr_control(c);
        break;
    case 7:   out_term("\007"); break;
    default:
        if ((c >= 32 && c < 127) || c >= 160)
            out_char(c);
        break;
    }
}

/* ---- GET: Taste ohne Warten. -1 = keine, -2 = Eingabe zu Ende ---- */

#ifdef ON_VMS
static unsigned short in_chan = 0;

/* 1 = die Tastatur ist zugewiesen */
static int in_open(void)
{
    static struct dsc$descriptor_s dev;

    if (in_chan == 0) {
        set_dev(&dev, "SYS$INPUT");
        if (!(sys$assign(&dev, &in_chan, 0, 0) & 1))
            in_chan = 0;
    }
    return in_chan != 0;
}

static int new_key(void)
{
    unsigned short iosb[4];
    unsigned int noterm[2];
    char ch;
    int status;

    if (!in_open())
        return -2;
    noterm[0] = 0;              /* kein Zeichen beendet das Lesen */
    noterm[1] = 0;
    ch = 0;
    iosb[1] = 0;
    unsent = 0;                 /* auch Lesen schickt die Ausgabe ab */
    /* Wartezeit 0: liefert nur, was schon getippt ist */
    status = sys$qiow(0, in_chan,
                      IO$_READLBLK | IO$M_TIMED | IO$M_NOECHO | IO$M_NOFILTR,
                      iosb, 0, 0, &ch, 1, 0, noterm, 0, 0);
    if (!(status & 1) || iosb[1] == 0)
        return -1;
    return ch & 0xFF;
}

void short_wait(void)
{
    float sec;

    vic_tick();
    sec = 0.02;
    (void)lib$wait(&sec);
}
#else
static int new_key(void)
{
    struct termios old, raw;
    char ch;
    int n;

    if (tcgetattr(0, &old) != 0)
        return -1;
    raw = old;
    raw.c_lflag &= ~(ICANON | ECHO);
    raw.c_iflag &= ~ICRNL;
    raw.c_cc[VMIN] = 0;
    raw.c_cc[VTIME] = 0;
    tcsetattr(0, TCSANOW, &raw);
    n = read(0, &ch, 1);
    tcsetattr(0, TCSANOW, &old);
    return n == 1 ? (ch & 0xFF) : -1;
}

void short_wait(void)
{
    struct timeval tv;

    vic_tick();
    tv.tv_sec = 0;
    tv.tv_usec = 20000;
    (void)select(0, NULL, NULL, NULL, &tv);
}
#endif

/* Naechste Taste, die schon getippt ist */
static int raw_key(void)
{
    if (key_pos < key_len)
        return key_buf[key_pos++] & 0xFF;
    return new_key();
}

/* Getippte Tasten wandern wie beim CBM in den Tastaturpuffer */

#define KEY_HOLD 6.0            /* so lange gilt eine Taste als gedrueckt */

static int last_key = 255;
static double last_tick = 0.0;
static int key_eof = 0;

/* Pfeiltasten schicken ESC [ A oder ESC O A */
static int esc_key(void)
{
    int c, d;

    short_wait();               /* der Rest ist evtl. noch unterwegs */
    c = raw_key();
    if (c < 0)
        return 27;
    if (c == '[' || c == 'O') {
        d = raw_key();
        switch (d) {
        case 'A': return 145;
        case 'B': return 17;
        case 'C': return 29;
        case 'D': return 157;
        }
        key_put(27);
        key_put(c);
        return d;
    }
    key_put(27);
    return c;
}

/* ---- Ist das Terminal SIDTERM? ---- */

#define ASK_SECS 2              /* so lange auf die Antwort warten */

#ifdef ON_VMS
static void ask_send(void)
{
    unsigned short iosb[4];

    if (out_chan != 0)
        (void)sys$qiow(0, out_chan, IO$_WRITEVBLK | IO$M_NOFORMAT, iosb,
                       0, 0, "\033[c", 3, 0, 0, 0, 0);
}

/* Naechstes Zeichen vom Terminal, -1 = keins gekommen */
static int ask_key(void)
{
    unsigned short iosb[4];
    unsigned int noterm[2];
    char ch;
    int status;

    if (out_chan == 0)
        return -1;
    noterm[0] = 0;
    noterm[1] = 0;
    ch = 0;
    iosb[1] = 0;
    status = sys$qiow(0, out_chan,
                      IO$_READLBLK | IO$M_TIMED | IO$M_NOECHO | IO$M_NOFILTR,
                      iosb, 0, 0, &ch, 1, ASK_SECS, noterm, 0, 0);
    if (!(status & 1) || iosb[1] == 0)
        return -1;
    return ch & 0xFF;
}
#else
static void ask_send(void)
{
    fputs("\033[c", stdout);
    fflush(stdout);
}

static int ask_key(void)
{
    struct termios old, raw;
    char ch;
    int n;

    if (tcgetattr(0, &old) != 0)
        return -1;
    raw = old;
    raw.c_lflag &= ~(ICANON | ECHO);
    raw.c_iflag &= ~ICRNL;
    raw.c_cc[VMIN] = 0;
    raw.c_cc[VTIME] = ASK_SECS * 10;
    tcsetattr(0, TCSANOW, &raw);
    n = read(0, &ch, 1);
    tcsetattr(0, TCSANOW, &old);
    return n == 1 ? (ch & 0xFF) : -1;
}
#endif

/* Fragt das Terminal nach seinem Typ (ESC [ c). Das versteht jedes
   Terminal ab VT100, und SIDTERM antwortet mit ESC [ ? 62;1;6 c. Wer
   sonst so antwortet, ist ein VT200 und ueberliest die Tonfolgen.
   Schon getippte Tasten kommen in den Tastaturpuffer. */
int out_is_sidterm(void)
{
    char buf[40];
    int c, n;
    long end;

    if (!is_term)
        return 0;
    out_sync();
    ask_send();
    end = io_ms() + ASK_SECS * 1000L;
    n = 0;
    while (!brk_flag && io_ms() <= end) {
        c = ask_key();
        if (c < 0)
            break;
        if (c == 27) {
            n = 1;
        } else if (n == 0) {
            key_put(c == 127 || c == 8 ? 20 : c);
        } else if ((n == 1 && c != '[') || (n == 2 && c != '?')) {
            n = 0;              /* Pfeiltaste, nicht die Antwort */
        } else if (n > 2 && c == 'c') {
            buf[n - 3] = 0;
            return strcmp(buf, "62;1;6") == 0;
        } else {
            if (n > 2)
                buf[n - 3] = (char)c;
            if (++n >= 40)
                n = 0;
        }
    }
    return 0;
}

/* Holt hoechstens eine neue Taste */
void key_poll(void)
{
    int c;

    if (isatty(0) == 1) {
        c = raw_key();
        if (c == 27)
            c = esc_key();
        else if (c == 127 || c == 8)
            c = 20;             /* DEL */
        if (c == -2)
            key_eof = 1;
        if (c <= 0)
            return;
    } else {                    /* Datei oder Kommandoprozedur */
        if (key_count() > 0)
            return;
        c = getc(stdin);
        if (c == EOF) {
            key_eof = 1;
            return;
        }
        if (c == '\n')
            c = 13;
    }
    key_put(c);
    last_key = c;
    last_tick = clock_ticks();
}

int key_ended(void)
{
    return key_eof && key_count() == 0;
}

/* PEEK(151): Taste ohne SHIFT oder 255. Ein Terminal meldet kein
   Loslassen, deshalb gilt sie fuer eine Zehntelsekunde. */
int key_down(void)
{
    double t;

    key_poll();
    t = clock_ticks() - last_tick;
    if (t < 0.0 || t > KEY_HOLD)
        last_key = 255;
    return IS_LOWER(last_key) ? last_key - 32 : last_key;
}

int get_key(void)
{
    if (key_count() == 0)
        key_poll();
    if (key_ended())
        return -2;
    return key_take();
}

/* ---- Zeileneditor wie beim CBM ---- */

/* Auf Tasten warten und alles holen, was schon getippt ist.
   0 = nichts gekommen, -1 = Eingabe zu Ende */
static int key_fill(void)
{
#ifdef ON_VMS
    unsigned short iosb[4];
    unsigned int noterm[2];
    int status, func;

    key_pos = 0;
    key_len = 0;
    if (!in_open())
        return -1;
    noterm[0] = 0;
    noterm[1] = 0;
    iosb[1] = 0;
    func = IO$_READLBLK | IO$M_TIMED | IO$M_NOECHO | IO$M_NOFILTR;
    status = sys$qiow(0, in_chan, func, iosb, 0, 0, key_buf, 1, KEY_WAIT,
                      noterm, 0, 0);
    if (!(status & 1))
        return -1;
    if (iosb[1] == 0)
        return 0;
    iosb[1] = 0;
    status = sys$qiow(0, in_chan, func, iosb, 0, 0, key_buf + 1,
                      KEY_BLOCK - 1, 0, noterm, 0, 0);
    /* CTRL/C beendet das Lesen nicht: was jetzt da ist, kam danach */
    key_len = 1 + ((status & 1) ? iosb[1] : 0);
    return 1;
#else
    struct termios old, raw;
    int n;

    key_pos = 0;
    key_len = 0;
    if (tcgetattr(0, &old) != 0)
        return -1;
    raw = old;
    raw.c_lflag &= ~(ICANON | ECHO);
    raw.c_iflag &= ~ICRNL;
    raw.c_cc[VMIN] = 0;
    raw.c_cc[VTIME] = KEY_WAIT * 10;
    tcsetattr(0, TCSANOW, &raw);
    n = read(0, key_buf, KEY_BLOCK);
    tcsetattr(0, TCSANOW, &old);
    if (n > 0)
        key_len = n;
    return n > 0;
#endif
}

/* Taste holen und die Folgen von VT100 und VT200 in CBM-Codes umsetzen.
   0 = keine Bedeutung, -1 = CTRL/C oder Eingabe zu Ende */
static int edit_key(void)
{
    int c, n, i;

    c = key_take();
    if (c >= 0)
        return c;
    while (key_pos >= key_len) {
        out_flush();
        if (key_fill() < 0)
            key_eof = 1;
        net_tick();             /* INPUT haelt keine Anmeldung auf */
        if (brk_flag || key_eof)
            return -1;
    }
    c = key_buf[key_pos++] & 0xFF;
    if (c == 27) {
        c = 0;
        for (i = 0; i < 5 && (c = raw_key()) < 0; i++)
            short_wait();       /* der Rest ist evtl. noch unterwegs */
        if (c == '[')
            c = 155;
        else if (c == 'O')
            c = 143;
        else
            return 0;
    }
    if (c == 155 || c == 143) {
        n = 0;
        for (i = 0; i < 12; i++) {
            c = raw_key();
            if (c < 0) {
                short_wait();
                continue;
            }
            if (IS_DIGIT(c))
                n = n * 10 + c - '0';
            else if (c == ';')
                n = 0;
            else if (c >= '@')
                break;
        }
        switch (c) {
        case 'A': return 145;
        case 'B': return 17;
        case 'C': return 29;
        case 'D': return 157;
        case 'H': return 19;
        }
        return c == '~' && n >= 1 && n <= 3 ? 256 + n : 0;
    }
    switch (c) {
    case 127: case 8: return 20;
    case 9:   return ' ';
    case 21: case 24: return 21;        /* CTRL/U, CTRL/X */
    case 26:                            /* CTRL/Z */
#ifndef ON_VMS
    case 4:
#endif
        key_eof = 1;
        return -1;
    case 10: case 13: return c;
    }
    return c < ' ' || (c > 127 && c < 160) ? 0 : c;
}

/* Eine Zeile auf dem Schirm bearbeiten. RETURN liest die Zeile, auf der
   der Cursor steht. Ergebnis wie bei read_line */
static int edit_line(char *buf)
{
    static int last = 0;
    FILE *to;
    int c, n, column;

    to = redir;                 /* CMD lenkt die Eingabe nicht um */
    column = out_col;
    if (to != NULL)
        redir = NULL;
    n = -1;
    vic_flush();
    cursor(1);
    out_fresh();
    scr_edit(1);
    while ((c = edit_key()) >= 0) {
        if (c == 10 && last == 13) {    /* LF nach CR */
            last = 0;
            continue;
        }
        last = c;
        if (c == 13 || c == 10) {
            n = scr_line(buf, LINE_SIZE);
            break;
        }
        if (c == 257) {
            scr_key(19);
        } else if (c == 258) {
            scr_key(148);
        } else if (c == 259) {
            scr_key(29);
            scr_key(20);
        } else if (c != 0) {
            scr_key(c);
        }
    }
    scr_edit(0);
    if (n == -1) {
        buf[0] = 0;
#ifdef ON_VMS
        lf_owed = 1;
#endif
        scr_newline();
        out_col = 0;
    } else {
#ifdef ON_VMS
        /* Der Zeilenvorschub folgt mit der naechsten Ausgabe. Nach BYE
           kommt er von DCL. */
        scr_control(146);
        scr_fix();
        out_raw('\r');
        out_write();
        scr_newline();
        out_col = 0;
        lf_owed = 1;
#else
        out_nl();
#endif
    }
    redir = to;
    if (to != NULL) {
        out_col = column;
        screen_col = 0;
    }
    return n;
}

/* Tastaturpuffer als Eingabe: 13 schliesst die Zeile ab, gelesen wird sie
   wie beim CBM vom Schirm. 1 = fertig, 0 = Rest kommt von der Tastatur;
   *len Zeichen stehen schon in buf. */
static int buffer_line(char *buf, int *len)
{
    int r0, c0, r, c, k;

    scr_where(&r0, &c0);
    while ((k = key_take()) >= 0) {
        if (k == 13) {
            scr_where(&r, &c);
            *len = scr_text(r == r0 ? c0 : 0, buf);
            out_nl();
            return 1;
        }
        out_pchar(k);
    }
    scr_where(&r, &c);
    k = r == r0 ? c0 : 0;
    *len = scr_text(k, buf);
    while (*len < c - k)
        buf[(*len)++] = ' ';
    buf[*len] = 0;
    out_flush();
    return 0;
}

/* Zeile ohne Zeilenende lesen: Laenge, -1 = Dateiende, -2 = zu lang */
int read_line(FILE *fp, char *buf)
{
    int n, c, had;

    if (fp == stdin && is_term && isatty(0) == 1)
        return edit_line(buf);
    had = 0;
    if (fp == stdin && key_count() > 0 && buffer_line(buf, &had))
        return had;
    if (fp == stdin && is_term && !cursor_on) {
        cursor(1);
        out_write();
        fflush(stdout);
    }
#ifdef ON_VMS
    if (fp == stdin)
        lf_owed = 1;            /* RETURN bewegt nur an den Zeilenanfang */
#endif
    if (fgets(buf + had, LINE_SIZE - had, fp) == NULL) {
        buf[0] = 0;
        if (brk_flag)
            clearerr(fp);       /* CTRL/C ist kein Dateiende */
        return -1;
    }
    if (fp == stdin && isatty(0) == 1)
        scr_typed(buf + had);
    n = strlen(buf);
    if (n == LINE_SIZE - 1 && buf[n - 1] != '\n') {
        while ((c = getc(fp)) != EOF && c != '\n')
            ;
        return -2;
    }
    while (n > 0 && (buf[n - 1] == '\n' || buf[n - 1] == '\r'))
        buf[--n] = 0;
    return n;
}

/* Datei oeffnen, fehlenden Dateityp ergaenzen. Beim Lesen sind
   Platzhalter erlaubt, es gilt die erste passende Datei. */
FILE *open_file(char *name, char *mode, char *ext)
{
    static char fn[MAX_STRING * 2];
    char *p, *base;

    if (has_wild(name)) {
        if (mode[0] != 'r' || strlen(name) > MAX_STRING ||
            !dir_first(name, ext, fn))
            return NULL;
        return fopen(fn, mode);
    }

    base = name;
    for (p = name; *p; p++)
        if (*p == ']' || *p == '>' || *p == ':' || *p == '/')
            base = p + 1;
    if (*base == 0 || strlen(name) > MAX_STRING)
        return NULL;
    strcpy(fn, name);
    for (p = base; *p; p++)
        if (*p == '.' || *p == ';')
            break;
    if (*p == 0)
        strcat(fn, ext);
    return fopen(fn, mode);
}
$$ENDE$$
$ WRITE SYS$OUTPUT "BASTOK.C"
$ CREATE BASTOK.C
$ DECK/DOLLARS="$$ENDE$$"
/*
 * BASTOK.C - Token-Umwandlung, LIST, Programmspeicher
 */
#include "bas.h"

/* Reihenfolge = Tokencode ab 128. Die Suche nimmt wie das ROM den ersten
   Treffer, deshalb steht INPUT# vor INPUT und GOTO vor GO. */
static char *kw[] = {
    "END", "FOR", "NEXT", "DATA", "INPUT#", "INPUT", "DIM", "READ",
    "LET", "GOTO", "RUN", "IF", "RESTORE", "GOSUB", "RETURN", "REM",
    "STOP", "ON", "WAIT", "LOAD", "SAVE", "VERIFY", "DEF", "POKE",
    "PRINT#", "PRINT", "CONT", "LIST", "CLR", "CMD", "SYS", "OPEN",
    "CLOSE", "GET", "NEW", "TAB(", "TO", "FN", "SPC(", "THEN",
    "NOT", "STEP", "+", "-", "*", "/", "^", "AND",
    "OR", ">", "=", "<", "SGN", "INT", "ABS", "USR",
    "FRE", "POS", "SQR", "RND", "LOG", "EXP", "COS", "SIN",
    "TAN", "ATN", "PEEK", "LEN", "STR$", "VAL", "ASC", "CHR$",
    "LEFT$", "RIGHT$", "MID$", "GO", "CONCAT", "DOPEN", "DCLOSE", "RECORD",
    "HEADER", "COLLECT", "BACKUP", "COPY", "APPEND", "DSAVE", "DLOAD",
    "CATALOG", "RENAME", "SCRATCH", "DIRECTORY"
};
#define KW_COUNT (T_LAST - 128 + 1)

static int upc(int c)
{
    return IS_LOWER(c) ? c - 'a' + 'A' : c;
}

/* BANK gehoert nicht zu BASIC 4.0, und Programme koennen Variablen wie
   BANK oder BANKROLL haben. Als Befehl gilt es daher nur am Anfang einer
   Anweisung, wenn danach eine Zahl oder nach Leerzeichen ein Ausdruck
   folgt. from bis dst ist die schon gewandelte Zeile. */
static int is_bank(char *src, UCH *from, UCH *dst)
{
    static char word[5] = "BANK";
    int i, blank;

    for (i = 0; i < 4; i++)
        if (upc(src[i] & 0xFF) != word[i])
            return 0;
    src += 4;
    blank = (*src == ' ');
    while (*src == ' ')
        src++;
    i = upc(*src & 0xFF);
    if (!IS_DIGIT(i) && !(blank && (IS_UPPER(i) || i == '(')))
        return 0;
    while (dst > from && dst[-1] == ' ')
        dst--;
    if (dst == from || dst[-1] == ':' || dst[-1] == T_THEN)
        return 1;
    while (dst > from && (IS_DIGIT(dst[-1]) || dst[-1] == ' '))
        dst--;                  /* nur die Zeilennummer davor? */
    return dst == from;
}

/* Quelltext in Token-Text wandeln; dst wird nie laenger als src */
void crunch(char *src, UCH *dst)
{
    int i, c, quote;
    char *k, *s;
    UCH *from;

    from = dst;
    while (*src) {
        c = *src & 0xFF;
        if (c == '"') {
            quote = 1;
            *dst++ = '"';
            src++;
            while (*src && quote) {
                if (*src == '"')
                    quote = 0;
                *dst++ = (UCH)*src++;
            }
            continue;
        }
        if (c == '\t')
            c = ' ';
        if (c < ' ' || c > 126) {
            src++;
            continue;
        }
        if (c == '?') {
            *dst++ = T_PRINT;
            src++;
            continue;
        }
        if ((c == 'B' || c == 'b') && is_bank(src, from, dst)) {
            *dst++ = T_BANK;
            src += 4;
            continue;
        }
        for (i = 0; i < KW_COUNT; i++) {
            k = kw[i];
            s = src;
            while (*k && *k == upc(*s & 0xFF)) {
                k++;
                s++;
            }
            if (*k == 0)
                break;
        }
        if (i == KW_COUNT) {
            *dst++ = (UCH)upc(c);
            src++;
            continue;
        }
        src = s;
        i += 128;
        *dst++ = (UCH)i;
        if (i == T_REM) {
            while (*src)
                *dst++ = (UCH)*src++;
        } else if (i == T_DATA) {
            quote = 0;
            while (*src && (quote || *src != ':')) {
                if (*src == '"')
                    quote = !quote;
                *dst++ = (UCH)*src++;
            }
        }
    }
    *dst = 0;
}

/* Eine Zeile listen, auf Datei oder (fp == NULL) auf den Schirm */
void list_line(LINE *l, FILE *fp)
{
    char num[24];
    char *k;
    UCH *p;
    int quote, raw, c;

    sprintf(num, "%ld ", l->no);
    if (fp)
        fputs(num, fp);
    else
        out_str(num);
    quote = 0;
    raw = 0;                    /* 1 = in DATA, 2 = in REM */
    for (p = l->text; (c = *p) != 0; p++) {
        if (((c >= 128 && c <= T_LAST) || c == T_BANK) && !quote && !raw) {
            for (k = c == T_BANK ? "BANK" : kw[c - 128]; *k; k++) {
                if (fp)
                    putc(*k, fp);
                else
                    out_char(*k);
            }
            if (c == T_REM)
                raw = 2;
            if (c == T_DATA)
                raw = 1;
            continue;
        }
        if (c == '"')
            quote = !quote;
        if (c == ':' && !quote && raw == 1)
            raw = 0;
        if (fp)
            putc(c, fp);
        else
            out_char(c);
    }
    if (fp)
        putc('\n', fp);
    else
        out_nl();
}

/* Zeile einfuegen, ersetzen oder (leerer Text) loeschen */
void store_line(LINE **head, long no, UCH *text)
{
    LINE **pp, *l;

    mem_stale();
    while (*text == ' ')
        text++;
    pp = head;
    while (*pp && (*pp)->no < no)
        pp = &(*pp)->next;
    if (*pp && (*pp)->no == no) {
        l = *pp;
        *pp = l->next;
        free((char *)l);
    }
    if (*text == 0)
        return;
    l = (LINE *)malloc(sizeof(LINE) + strlen((char *)text));
    if (l == NULL)
        error(E_MEMORY);
    l->no = no;
    strcpy((char *)l->text, (char *)text);
    l->next = *pp;
    *pp = l;
}

void free_lines(LINE *l)
{
    LINE *n;

    mem_stale();
    while (l) {
        n = l->next;
        free((char *)l);
        l = n;
    }
}

LINE *find_line(long no)
{
    LINE *l;

    l = prog;
    if (cur != NULL && no > cur->no)
        l = cur;                /* wie im ROM: vorwaerts ab hier */
    while (l && l->no < no)
        l = l->next;
    return (l && l->no == no) ? l : NULL;
}

long scan_lineno(UCH **pp)
{
    UCH *p;
    long n;

    p = *pp;
    n = 0;
    for (;;) {
        while (*p == ' ')
            p++;
        if (!IS_DIGIT(*p))
            break;
        n = n * 10 + (*p++ - '0');
        if (n > MAX_LINENO)
            error(E_SYNTAX);
    }
    *pp = p;
    return n;
}
$$ENDE$$
$ WRITE SYS$OUTPUT "BASNUM.C"
$ CREATE BASNUM.C
$ DECK/DOLLARS="$$ENDE$$"
/*
 * BASNUM.C - Gleitkomma-Arithmetik
 *
 * CBM BASIC rechnet mit 32 Bit Mantisse und Betraegen bis 1.70141183E+38
 * (2^127). Jedes Ergebnis wird darauf gerundet und der Bereich VOR der
 * Operation geprueft. Damit rechnen VAX (D_FLOAT) und AXP (G_FLOAT oder
 * IEEE) gleich, und auf der VAX gibt es keinen Hardware-Overflow-Trap.
 */
#include "bas.h"
#include <math.h>
#include <time.h>

#define TWO32   4294967296.0
#define LN_MAX  88.02969        /* ln(2^127) */
#define PI      3.14159265358979324

/*
 * Schneller Weg ohne frexp und ldexp, wenn das Zahlenformat bekannt ist:
 * EXPO liefert den Exponenten wie frexp, CUT rundet auf 32 Bit Mantisse.
 * Beide Wege liefern dieselben Ergebnisse. fl_init prueft das Format und
 * laesst sonst alles ueber fl_fix laufen.
 */
typedef union {
    double d;
    unsigned int l[2];
    unsigned short w[4];
} FBITS;

#ifdef ON_VMS
#ifdef __ALPHA
#ifdef __IEEE_FLOAT
#define FMT_IEEE 1
#else
#define FMT_G 1
#endif
#else
#ifdef CC$gfloat
#if CC$gfloat
#define FMT_G 1
#else
#define FMT_D 1
#endif
#else
#define FMT_D 1
#endif
#endif
#else
#define FMT_IEEE 1
#endif

#ifdef FMT_IEEE
#define ONE_WORD 1
#define ONE_BITS 0x3FF00000
#define EXPO(u) ((int)((u).l[1] >> 20 & 2047) - 1022)
static void fl_cut(FBITS *u)
{
    unsigned int lo;

    lo = u->l[0];
    u->l[0] = lo & 0xFFE00000;
    if (lo & 0x00100000) {
        u->l[0] += 0x00200000;
        if (u->l[0] == 0)
            u->l[1]++;
    }
}
#else
#define ONE_WORD 0
#ifdef FMT_G
#define ONE_BITS 0x4010
#define EXPO(u) ((int)((u).w[0] >> 4 & 2047) - 1024)
#define KEEP 0xFFE0
#define HALF 0x0010
#else
#define ONE_BITS 0x4080
#define EXPO(u) ((int)((u).w[0] >> 7 & 255) - 128)
#define KEEP 0xFF00
#define HALF 0x0080
#endif
/* VAX-Formate: das hoechstwertige Wort steht vorn */
static void fl_cut(FBITS *u)
{
    unsigned int lo;

    lo = u->w[2];
    u->l[1] = lo & KEEP;
    if (lo & HALF) {
        lo = (lo & KEEP) + HALF + HALF;
        u->w[2] = (unsigned short)lo;
        if (lo > 0xFFFF && ++u->w[1] == 0)
            ++u->w[0];
    }
}
#endif

static int fast = 0;

/* Bereich, in dem Summe und Produkt sicher darstellbar bleiben */
#define FAST_LOW  (-60)
#define FAST_HIGH 60
#define IN_RANGE(e) ((e) >= FAST_LOW && (e) <= FAST_HIGH)

static void fl_init(void)
{
    FBITS u;

    u.d = 1.0;
    fast = sizeof(u) == 8 && u.l[ONE_WORD] == ONE_BITS &&
           u.l[1 - ONE_WORD] == 0;
}

/* f * 2^e auf 32 Bit runden, Bereich pruefen */
static double fl_fix(double f, int e)
{
    int k, neg;

    if (f == 0.0)
        return 0.0;
    f = frexp(f, &k);
    e += k;
    neg = (f < 0.0);
    if (neg)
        f = -f;
    f = floor(f * TWO32 + 0.5);
    if (f >= TWO32) {
        f = TWO32 / 2.0;
        e++;
    }
    if (e > 127)
        error(E_OVERFLOW);
    if (e < -127)
        return 0.0;
    f = ldexp(f, e - 32);
    return neg ? -f : f;
}

double fl_add(double a, double b)
{
    int ea, eb;
    FBITS x, y;

    x.d = a;
    y.d = b;
    if (fast && IN_RANGE(EXPO(x)) && IN_RANGE(EXPO(y))) {
        x.d = a + b;
        if (x.d != 0.0)
            fl_cut(&x);
        return x.d;
    }
    if (a == 0.0)
        return b;
    if (b == 0.0)
        return a;
    (void)frexp(a, &ea);
    (void)frexp(b, &eb);
    if (ea > 125 || eb > 125)
        return fl_fix(ldexp(a, -2) + ldexp(b, -2), 2);
    return fl_fix(a + b, 0);
}

double fl_mul(double a, double b)
{
    int ea, eb;
    FBITS x, y;

    x.d = a;
    y.d = b;
    if (fast && IN_RANGE(EXPO(x)) && IN_RANGE(EXPO(y))) {
        x.d = a * b;
        fl_cut(&x);
        return x.d;
    }

    if (a == 0.0 || b == 0.0)
        return 0.0;
    a = frexp(a, &ea);
    b = frexp(b, &eb);
    return fl_fix(a * b, ea + eb);
}

double fl_div(double a, double b)
{
    int ea, eb;
    FBITS x, y;

    x.d = a;
    y.d = b;
    if (fast && IN_RANGE(EXPO(x)) && IN_RANGE(EXPO(y))) {
        x.d = a / b;
        fl_cut(&x);
        return x.d;
    }

    if (b == 0.0)
        error(E_DIVZERO);
    if (a == 0.0)
        return 0.0;
    a = frexp(a, &ea);
    b = frexp(b, &eb);
    return fl_fix(a / b, ea - eb);
}

double fl_exp(double a)
{
    if (a >= LN_MAX)
        error(E_OVERFLOW);
    if (a <= -LN_MAX)
        return 0.0;
    return fl_fix(exp(a), 0);
}

double fl_pow(double a, double b)
{
    double l;

    if (b == 0.0)
        return 1.0;
    if (a == 0.0)
        return 0.0;
    if (a < 0.0 && floor(b) != b)
        error(E_QUANT);
    l = fl_mul(b, log(fabs(a)));
    if (l >= LN_MAX)
        error(E_OVERFLOW);
    if (l <= -LN_MAX)
        return 0.0;
    l = pow(fabs(a), b);
    if (a < 0.0 && floor(b / 2.0) * 2.0 != b)
        l = -l;
    return fl_fix(l, 0);
}

/* ---- Zufallszahlen: gleiche Folge nach jedem Start, wie beim CBM ---- */
static unsigned long seed;

void rnd_init(void)
{
    seed = 811635157L;
    fl_init();
}

static double fl_rnd(double a)
{
    int e;

    if (a < 0.0)
        seed = (unsigned long)(frexp(-a, &e) * 2147483647.0) + e + 128;
    else if (a == 0.0)
        seed = (unsigned long)time(NULL) * 69069 + (unsigned long)clock();
    seed = (seed * 1664525 + 1013904223) & 0xFFFFFFFF;
    return (double)seed / TWO32;
}

double fl_func(int tok, double a)
{
    double r;

    r = 0.0;
    switch (tok) {
    case T_SGN: return (a > 0.0) ? 1.0 : (a < 0.0) ? -1.0 : 0.0;
    case T_INT: return floor(a);
    case T_ABS: return fabs(a);
    case T_RND: return fl_rnd(a);
    case T_EXP: return fl_exp(a);
    case T_SQR:
        if (a < 0.0)
            error(E_QUANT);
        r = sqrt(a);
        break;
    case T_LOG:
        if (a <= 0.0)
            error(E_QUANT);
        r = log(a);
        break;
    case T_SIN: r = sin(a); break;
    case T_COS: r = cos(a); break;
    case T_TAN: return fl_div(sin(a), cos(a));
    case T_ATN: r = atan(a); break;
    default:    error(E_SYNTAX);
    }
    return fl_fix(r, 0);
}

static UCH *skip_sp(UCH *p)
{
    while (*p == ' ')
        p++;
    return p;
}

/* Zahl ohne Vorzeichen lesen. Leerzeichen zaehlen nicht, wie im ROM.
   Das Vorzeichen des Exponenten kann Zeichen oder Token sein. */
double scan_num(UCH **pp)
{
    UCH *p;
    double m, f;
    int nd, ex, point, x, xneg, e2, k;

    m = 0.0;
    nd = 0;
    ex = 0;
    point = 0;
    for (p = skip_sp(*pp); ; p = skip_sp(p + 1)) {
        if (*p == '.' && !point) {
            point = 1;
        } else if (IS_DIGIT(*p)) {
            if (nd < 15) {
                m = m * 10.0 + (*p - '0');
                if (m != 0.0)
                    nd++;
                if (point)
                    ex--;
            } else if (!point) {
                ex++;
            }
        } else {
            break;
        }
    }
    if (*p == 'E' || *p == 'e') {
        p = skip_sp(p + 1);
        xneg = 0;
        if (*p == '-' || *p == T_MINUS) {
            xneg = 1;
            p = skip_sp(p + 1);
        } else if (*p == '+' || *p == T_PLUS) {
            p = skip_sp(p + 1);
        }
        x = 0;
        while (IS_DIGIT(*p)) {
            if (x < 1000)
                x = x * 10 + (*p - '0');
            p = skip_sp(p + 1);
        }
        ex += xneg ? -x : x;
    }
    *pp = p;
    if (m == 0.0)
        return 0.0;
    if (ex > 100)
        error(E_OVERFLOW);
    if (ex < -100)
        return 0.0;
    f = frexp(m, &e2);
    for (; ex > 0; ex--) {
        f = frexp(f * 10.0, &k);
        e2 += k;
    }
    for (; ex < 0; ex++) {
        f = frexp(f / 10.0, &k);
        e2 += k;
    }
    return fl_fix(f, e2);
}

/* Zahl mit Vorzeichen, fuer VAL, INPUT und READ */
double scan_snum(UCH **pp)
{
    int neg;
    double x;

    neg = 0;
    *pp = skip_sp(*pp);
    if (**pp == '-' || **pp == '+') {
        neg = (**pp == '-');
        (*pp)++;
    }
    x = scan_num(pp);
    return neg ? -x : x;
}

/* Zahl wie CBM ausgeben: Vorzeichen oder Leerzeichen, 9 Stellen,
   ab 1E+09 und unter .01 in Exponentenform */
void fmt_num(double x, char *buf)
{
    char tmp[40], dig[24];
    char *p;
    int n, e, i;
    long k;

    *buf++ = (x < 0.0) ? '-' : ' ';
    if (x == 0.0) {
        strcpy(buf, "0");
        return;
    }
    if (fabs(x) < 1.0E9) {
        k = (long)fabs(x);
        if ((double)k == fabs(x)) {     /* ganze Zahl */
            sprintf(buf, "%ld", k);
            return;
        }
    }
    sprintf(tmp, "%.8e", fabs(x));
    n = 0;
    for (p = tmp; *p && *p != 'e' && *p != 'E'; p++)
        if (IS_DIGIT(*p) && n < 9)
            dig[n++] = *p;
    e = (*p) ? atoi(p[1] == '+' ? p + 2 : p + 1) : 0;
    while (n > 1 && dig[n - 1] == '0')
        n--;
    if (e >= -2 && e <= 8) {
        if (e < 0) {
            *buf++ = '.';
            for (i = -1; i > e; i--)
                *buf++ = '0';
        }
        for (i = 0; i < n || i <= e; i++) {
            if (i == e + 1 && e >= 0)
                *buf++ = '.';
            *buf++ = (i < n) ? dig[i] : '0';
        }
        *buf = 0;
        return;
    }
    *buf++ = dig[0];
    if (n > 1)
        *buf++ = '.';
    for (i = 1; i < n; i++)
        *buf++ = dig[i];
    sprintf(buf, "E%c%02d", e < 0 ? '-' : '+', e < 0 ? -e : e);
}
$$ENDE$$
$ WRITE SYS$OUTPUT "BASVAR.C"
$ CREATE BASVAR.C
$ DECK/DOLLARS="$$ENDE$$"
/*
 * BASVAR.C - Variablen und Felder
 */
#include "bas.h"
#include <math.h>

typedef struct var_s {
    struct var_s *next;
    int name;                   /* 1. Zeichen * 256 + 2. Zeichen */
    int type;
    double num;
    STR str;
} VAR;

typedef struct arr_s {
    struct arr_s *next;
    int name;
    int type;
    int nd;
    long dim[MAX_DIMS];         /* Anzahl Elemente je Dimension */
    long total;
    double *np;
    STR *sp;
} ARR;

#define HASH_SIZE 64
#define HASH(n) ((((n) >> 8) * 7 + (n)) & (HASH_SIZE - 1))

/* DEF FN: param zeigt auf die Variable, text auf den Ausdruck im Programm */
typedef struct func_s {
    struct func_s *next;
    int name;
    double *param;
    UCH *text;
} FUNC;

static FUNC *funcs = NULL;

static VAR *vtab[HASH_SIZE];
static ARR *arrs = NULL;

void clear_funcs(void)
{
    FUNC *f;

    while ((f = funcs) != NULL) {
        funcs = f->next;
        free((char *)f);
    }
}

void clear_vars(void)
{
    int i;
    long k;
    VAR *v, *vn;
    ARR *a;

    cache_drop();
    clear_funcs();
    file_close_all();           /* wie CLR beim CBM */
    for (i = 0; i < HASH_SIZE; i++) {
        for (v = vtab[i]; v; v = vn) {
            vn = v->next;
            if (v->str.p)
                free((char *)v->str.p);
            free((char *)v);
        }
        vtab[i] = NULL;
    }
    while ((a = arrs) != NULL) {
        arrs = a->next;
        if (a->sp) {
            for (k = 0; k < a->total; k++)
                if (a->sp[k].p)
                    free((char *)a->sp[k].p);
            free((char *)a->sp);
        }
        if (a->np)
            free((char *)a->np);
        free((char *)a);
    }
}

/* Name lesen; nur die ersten zwei Zeichen zaehlen */
static int scan_name(int *type)
{
    int c, name;

    c = peekc();
    if (!IS_UPPER(c))
        error(E_SYNTAX);
    name = c << 8;
    tp++;
    c = peekc();
    if (IS_UPPER(c) || IS_DIGIT(c)) {
        name |= c;
        do {
            tp++;
            c = peekc();
        } while (IS_UPPER(c) || IS_DIGIT(c));
    }
    *type = V_NUM;
    if (c == '%' || c == '$') {
        *type = (c == '%') ? V_INT : V_STR;
        tp++;
    }
    return name;
}

static ARR *find_arr(int name, int type)
{
    ARR *a;

    for (a = arrs; a; a = a->next)
        if (a->name == name && a->type == type)
            return a;
    return NULL;
}

/* Indexliste ab hinter der Klammer lesen */
static int scan_index(long *ix)
{
    int n;
    double x;

    n = 0;
    for (;;) {
        x = eval_num();
        if (x < 0.0 || x >= 32768.0)
            error(E_QUANT);
        if (n >= MAX_DIMS)
            error(E_SUBSCR);
        ix[n++] = (long)x;
        if (peekc() != ',')
            break;
        tp++;
    }
    expect(')');
    return n;
}

/* ix[] = hoechster Index je Dimension */
static ARR *new_arr(int name, int type, int nd, long *ix)
{
    ARR *a;
    long total;
    int i;

    total = 1;
    for (i = 0; i < nd; i++) {
        if (total > MAX_ELEMS / (ix[i] + 1))
            error(E_MEMORY);
        total *= ix[i] + 1;
    }
    a = (ARR *)calloc(1, sizeof(ARR));
    if (a == NULL)
        error(E_MEMORY);
    if (type == V_STR)
        a->sp = (STR *)calloc((unsigned)total, sizeof(STR));
    else
        a->np = (double *)calloc((unsigned)total, sizeof(double));
    if (a->sp == NULL && a->np == NULL) {
        free((char *)a);
        error(E_MEMORY);
    }
    a->name = name;
    a->type = type;
    a->nd = nd;
    a->total = total;
    for (i = 0; i < nd; i++)
        a->dim[i] = ix[i] + 1;
    a->next = arrs;
    arrs = a;
    return a;
}

void get_lval(LVAL *lv)
{
    int name, type, nd, i;
    long ix[MAX_DIMS], tens[MAX_DIMS], k;
    VAR *v;
    ARR *a;
    CACHE *e;
    UCH *start, *open, *first;

    (void)peekc();
    start = tp;
    first = tp;
    lv->sys = 0;
    a = NULL;
    e = CACHE_AT(tp);
    if (e->p == tp && e->kind == C_VAR) {
        tp = e->end;
        lv->type = e->type;
        lv->np = e->np;
        lv->sp = e->sp;
        return;
    }
    if (e->p == tp && e->kind == C_ARR) {
        tp = e->end;
        type = e->type;
        a = (ARR *)e->ref;
        name = a->name;
    } else {
        name = scan_name(&type);
        if (peekc() == '(')
            tp++;
        else
            start = NULL;
    }
    lv->type = type;
    if (start != NULL) {
        open = tp;
        nd = scan_index(ix);
        if (a == NULL) {
            a = find_arr(name, type);
            if (a == NULL) {
                for (i = 0; i < nd; i++)
                    tens[i] = 10;
                a = new_arr(name, type, nd, tens);
            }
            e = cache_new(start, C_ARR);
            e->end = open;
            e->type = type;
            e->ref = (char *)a;
        }
        if (a->nd != nd)
            error(E_SUBSCR);
        k = 0;
        for (i = 0; i < nd; i++) {
            if (ix[i] >= a->dim[i])
                error(E_SUBSCR);
            k = k * a->dim[i] + ix[i];
        }
        lv->np = a->np ? a->np + k : NULL;
        lv->sp = a->sp ? a->sp + k : NULL;
        return;
    }
    if (name == ('T' << 8 | 'I') && type != V_INT)
        lv->sys = SYS_TI;
    if (name == ('S' << 8 | 'T') && type == V_NUM)
        lv->sys = SYS_ST;
    if (name == ('D' << 8 | 'S') && type != V_INT)
        lv->sys = SYS_DS;
    if (lv->sys) {
        lv->np = NULL;
        lv->sp = NULL;
        return;
    }
    for (v = vtab[HASH(name)]; v; v = v->next)
        if (v->name == name && v->type == type)
            break;
    if (v == NULL) {
        v = (VAR *)calloc(1, sizeof(VAR));
        if (v == NULL)
            error(E_MEMORY);
        v->name = name;
        v->type = type;
        v->num = 0.0;
        v->next = vtab[HASH(name)];
        vtab[HASH(name)] = v;
    }
    lv->np = &v->num;
    lv->sp = &v->str;
    e = cache_new(first, C_VAR);
    e->type = type;
    e->np = lv->np;
    e->sp = lv->sp;
}

/* Ein Eintrag von DIM */
void dim_var(void)
{
    int name, type, nd;
    long ix[MAX_DIMS];
    UCH *start;
    LVAL lv;

    (void)peekc();
    start = tp;
    name = scan_name(&type);
    if (peekc() != '(') {
        tp = start;
        get_lval(&lv);          /* einfache Variable nur anlegen */
        return;
    }
    tp++;
    nd = scan_index(ix);
    if (find_arr(name, type))
        error(E_REDIM);
    (void)new_arr(name, type, nd, ix);
}

static FUNC *find_func(int name)
{
    FUNC *f;

    for (f = funcs; f; f = f->next)
        if (f->name == name)
            return f;
    return NULL;
}

/* Funktionsname hinter FN lesen */
static int func_name(void)
{
    int name, type;

    name = scan_name(&type);
    if (type != V_NUM)
        error(E_TYPE);
    return name;
}

/* DEF FNA(X)=Ausdruck */
void def_func(void)
{
    int name;
    LVAL lv;
    FUNC *f;

    expect(T_FN);
    name = func_name();
    expect('(');
    get_lval(&lv);
    if (lv.type != V_NUM || lv.sys)
        error(E_SYNTAX);
    expect(')');
    expect(T_EQ);
    f = find_func(name);
    if (f == NULL) {
        f = (FUNC *)malloc(sizeof(FUNC));
        if (f == NULL)
            error(E_MEMORY);
        f->name = name;
        f->next = funcs;
        funcs = f;
    }
    f->param = lv.np;
    f->text = tp;
    tp = skip_stmt(tp);
}

/* tp steht hinter FN. Der Parameter behaelt nach dem Aufruf seinen Wert. */
double call_func(void)
{
    int name;
    double x, saved;
    UCH *back;
    FUNC *f;

    name = func_name();
    expect('(');
    x = eval_num();
    expect(')');
    f = find_func(name);
    if (f == NULL)
        error(E_UNDEFFN);
    saved = *f->param;
    *f->param = x;
    back = tp;
    tp = f->text;
    x = eval_num();
    if (peekc() != 0 && *tp != ':')
        error(E_SYNTAX);
    tp = back;
    *f->param = saved;
    return x;
}

void set_num(LVAL *lv, double x)
{
    if (lv->type == V_STR)
        error(E_TYPE);
    if (lv->sys)                /* nur TI$ laesst sich setzen */
        error(E_SYNTAX);
    if (lv->type == V_INT)
        x = (double)to_int16(x);
    *lv->np = x;
}

void set_str(LVAL *lv, UCH *s, int len)
{
    UCH *p;

    if (lv->type != V_STR)
        error(E_TYPE);
    if (lv->sys == SYS_DS)
        error(E_SYNTAX);
    if (lv->sys) {
        clock_set(s, len);
        return;
    }
    p = NULL;
    if (len > 0) {
        p = (UCH *)malloc((unsigned)len);
        if (p == NULL)
            error(E_MEMORY);
        memcpy((char *)p, (char *)s, len);
    }
    if (lv->sp->p)
        free((char *)lv->sp->p);
    lv->sp->p = p;
    lv->sp->len = len;
}

/* FRE: so gerechnet, wie es auf einem CBM mit 32 KB ausginge */
long bytes_free(void)
{
    LINE *l;
    VAR *v;
    ARR *a;
    long used, k;
    int i;

    used = 0;
    for (l = prog; l; l = l->next)
        used += strlen((char *)l->text) + 5;
    for (i = 0; i < HASH_SIZE; i++)
        for (v = vtab[i]; v; v = v->next)
            used += 7 + v->str.len;
    for (a = arrs; a; a = a->next) {
        used += 5 + 2 * a->nd;
        used += a->total * (a->type == V_STR ? 3 : a->type == V_INT ? 2 : 5);
        if (a->sp)
            for (k = 0; k < a->total; k++)
                used += a->sp[k].len;
    }
    return used > 31743 ? 0 : 31743 - used;
}
$$ENDE$$
$ WRITE SYS$OUTPUT "BASEXPR.C"
$ CREATE BASEXPR.C
$ DECK/DOLLARS="$$ENDE$$"
/*
 * BASEXPR.C - Auswertung von Ausdruecken
 */
#include "bas.h"
#include <math.h>

/* Rangfolge wie im ROM, hoehere Zahl bindet staerker */
#define P_OR   1
#define P_AND  2
#define P_NOT  3
#define P_REL  4
#define P_ADD  5
#define P_MUL  6
#define P_NEG  7
#define P_POW  8

int expr_depth = 0;

static void expr(VAL *v, int prec);

CACHE cache[CACHE_SIZE];

void cache_drop(void)
{
    int i;

    for (i = 0; i < CACHE_SIZE; i++)
        cache[i].p = NULL;
}

/* Eintrag fuer die Stelle p; weiter geht es bei tp */
CACHE *cache_new(UCH *p, int kind)
{
    CACHE *e;

    (void)peekc();
    e = CACHE_AT(p);
    e->p = p;
    e->end = tp;
    e->kind = kind;
    e->type = V_NUM;
    e->np = &e->num;
    return e;
}

int skip_blanks(void)
{
    while (*tp == ' ')
        tp++;
    return *tp;
}

void expect(int c)
{
    if (peekc() != c)
        error(E_SYNTAX);
    tp++;
}

int to_int16(double x)
{
    int i;

    if (x < -32768.0 || x >= 32768.0)
        error(E_QUANT);
    i = (int)x;
    return (double)i > x ? i - 1 : i;   /* abrunden */
}

int to_byte(double x)
{
    if (x < 0.0 || x >= 256.0)
        error(E_QUANT);
    return (int)x;
}

static void need_num(VAL *v)
{
    if (v->type != V_NUM)
        error(E_TYPE);
}

static void need_str(VAL *v)
{
    if (v->type != V_STR)
        error(E_TYPE);
}

static void num_val(VAL *v, double x)
{
    v->type = V_NUM;
    v->num = x;
}

static void sub_str(VAL *v, int from, int len)
{
    int i;

    if (from > v->len)
        from = v->len;
    if (len > v->len - from)
        len = v->len - from;
    if (from > 0)
        for (i = 0; i < len; i++)
            v->s[i] = v->s[from + i];
    v->len = len;
}

/* LEFT$, RIGHT$, MID$ */
static void str_func(int tok, VAL *v)
{
    int n, m;

    expect('(');
    expr(v, 0);
    need_str(v);
    expect(',');
    n = eval_byte();
    m = MAX_STRING;
    if (tok == T_MIDS) {
        if (n == 0)
            error(E_QUANT);
        if (peekc() == ',') {
            tp++;
            m = eval_byte();
        }
    }
    expect(')');
    if (tok == T_LEFTS)
        sub_str(v, 0, n);
    else if (tok == T_RIGHTS)
        sub_str(v, n < v->len ? v->len - n : 0, n);
    else
        sub_str(v, n - 1, m);
}

static void function(int tok, VAL *v)
{
    UCH *p;
    char buf[40];

    if (tok >= T_LEFTS && tok <= T_MIDS) {
        str_func(tok, v);
        return;
    }
    expect('(');
    expr(v, 0);
    expect(')');
    switch (tok) {
    case T_FRE:
        num_val(v, (double)bytes_free());
        break;
    case T_LEN:
        need_str(v);
        num_val(v, (double)v->len);
        break;
    case T_ASC:
        need_str(v);
        if (v->len == 0)
            error(E_QUANT);
        num_val(v, (double)v->s[0]);
        break;
    case T_VAL:
        need_str(v);
        v->s[v->len] = 0;
        p = v->s;
        num_val(v, scan_snum(&p));
        break;
    case T_STRS:
        need_num(v);
        fmt_num(v->num, buf);
        v->type = V_STR;
        v->len = strlen(buf);
        memcpy((char *)v->s, buf, v->len);
        break;
    case T_CHRS:
        need_num(v);
        v->s[0] = (UCH)to_byte(v->num);
        v->type = V_STR;
        v->len = 1;
        break;
    case T_POS:
        num_val(v, (double)(out_col > 255 ? 255 : out_col));
        break;
    case T_PEEK:
        need_num(v);
        num_val(v, (double)bank_peek(mem_addr(v->num)));
        break;
    case T_USR:
        need_num(v);
        num_val(v, cpu_usr(v->num));
        break;
    default:
        need_num(v);
        num_val(v, fl_func(tok, v->num));
        break;
    }
}

static void primary(VAL *v)
{
    int c;
    LVAL lv;
    CACHE *e;
    UCH *p;

    c = peekc();
    e = CACHE_AT(tp);
    if (e->p == tp && e->type != V_STR && e->kind <= C_VAR) {
        tp = e->end;
        num_val(v, *e->np);
    } else if (IS_DIGIT(c) || c == '.') {
        p = tp;
        num_val(v, scan_num(&tp));
        cache_new(p, C_NUM)->num = v->num;
    } else if (IS_UPPER(c)) {
        get_lval(&lv);
        if (lv.sys == SYS_ST) {
            num_val(v, (double)io_status);
        } else if (lv.sys == SYS_DS) {
            if (lv.type == V_STR) {
                v->type = V_STR;
                ds_message((char *)v->s);
                v->len = strlen((char *)v->s);
            } else {
                num_val(v, (double)ds_code);
            }
        } else if (lv.sys) {
            if (lv.type == V_STR) {
                v->type = V_STR;
                v->len = 6;
                clock_text((char *)v->s);
            } else {
                num_val(v, clock_ticks());
            }
        } else if (lv.type == V_STR) {
            v->type = V_STR;
            v->len = lv.sp->len;
            if (v->len > 0)
                memcpy((char *)v->s, (char *)lv.sp->p, v->len);
        } else {
            num_val(v, *lv.np);
        }
    } else if (c == '"') {
        v->type = V_STR;
        v->len = 0;
        for (tp++; *tp && *tp != '"'; tp++) {
            if (v->len >= MAX_STRING)
                error(E_STRLONG);
            v->s[v->len++] = *tp;
        }
        if (*tp == '"')
            tp++;
    } else if (c == '(') {
        tp++;
        expr(v, 0);
        expect(')');
    } else if (c == T_MINUS) {
        tp++;
        expr(v, P_NEG);
        need_num(v);
        if (v->num != 0.0)
            v->num = -v->num;
    } else if (c == T_PLUS) {
        tp++;
        primary(v);
    } else if (c == T_NOT) {
        tp++;
        expr(v, P_NOT);
        need_num(v);
        v->num = (double)(-to_int16(v->num) - 1);
    } else if (c >= T_SGN && c <= T_MIDS) {
        tp++;
        function(c, v);
    } else if (c == T_FN) {
        tp++;
        num_val(v, call_func());
    } else {
        error(E_SYNTAX);
    }
}

static int cmp_str(VAL *a, VAL *b)
{
    int i;

    for (i = 0; i < a->len && i < b->len; i++)
        if (a->s[i] != b->s[i])
            return a->s[i] < b->s[i] ? -1 : 1;
    return (a->len > b->len) - (a->len < b->len);
}

/* Rang der Token T_PLUS bis T_LT */
static char op_prec[10] = {
    P_ADD, P_ADD, P_MUL, P_MUL, P_POW, P_AND, P_OR, P_REL, P_REL, P_REL
};
#define PREC(c) ((c) >= T_PLUS && (c) <= T_LT ? op_prec[(c) - T_PLUS] : 0)

/* Rechter Operand. Der haeufigste Fall ist eine bekannte Zahl oder
   Variable, hinter der nichts staerker bindet. */
static void operand(VAL *w, int prec)
{
    CACHE *e;

    (void)peekc();
    e = CACHE_AT(tp);
    if (e->p == tp && e->type != V_STR && e->kind <= C_VAR &&
        PREC(*e->end) <= prec) {
        tp = e->end;
        w->type = V_NUM;
        w->num = *e->np;
    } else {
        expr(w, prec);
    }
}

/* Operatoren verarbeiten, die staerker binden als prec */
static void expr(VAL *v, int prec)
{
    int op, p, rel, r;
    VAL w;

    if (++expr_depth > MAX_DEPTH)
        error(E_COMPLEX);
    primary(v);
    for (;;) {
        op = peekc();
        p = PREC(op);
        if (p <= prec)
            break;
        if (p == P_REL) {
            rel = 0;            /* 1 = groesser, 2 = gleich, 4 = kleiner */
            while ((op = peekc()) >= T_GT && op <= T_LT) {
                r = 1 << (op - T_GT);
                if (rel & r)
                    error(E_SYNTAX);
                rel |= r;
                tp++;
            }
            operand(&w, P_REL);
            if (v->type != w.type)
                error(E_TYPE);
            if (v->type == V_STR)
                r = cmp_str(v, &w);
            else
                r = (v->num > w.num) - (v->num < w.num);
            r = (r > 0) ? 1 : (r == 0) ? 2 : 4;
            num_val(v, (rel & r) ? -1.0 : 0.0);
            continue;
        }
        tp++;
        operand(&w, p);
        if (op == T_PLUS && v->type == V_STR) {
            need_str(&w);
            if (v->len + w.len > MAX_STRING)
                error(E_STRLONG);
            memcpy((char *)v->s + v->len, (char *)w.s, w.len);
            v->len += w.len;
            continue;
        }
        need_num(v);
        need_num(&w);
        switch (op) {
        case T_PLUS:  v->num = fl_add(v->num, w.num); break;
        case T_MINUS: v->num = fl_add(v->num, -w.num); break;
        case T_MUL:   v->num = fl_mul(v->num, w.num); break;
        case T_DIV:   v->num = fl_div(v->num, w.num); break;
        case T_POW:   v->num = fl_pow(v->num, w.num); break;
        case T_AND:
            v->num = (double)(to_int16(v->num) & to_int16(w.num));
            break;
        case T_OR:
            v->num = (double)(to_int16(v->num) | to_int16(w.num));
            break;
        }
    }
    expr_depth--;
}

void eval(VAL *v)
{
    operand(v, 0);
}

double eval_num(void)
{
    VAL v;

    operand(&v, 0);
    need_num(&v);
    return v.num;
}

void eval_str(VAL *v)
{
    expr(v, 0);
    need_str(v);
}

int eval_byte(void)
{
    return to_byte(eval_num());
}
$$ENDE$$
$ WRITE SYS$OUTPUT "BASEXEC.C"
$ CREATE BASEXEC.C
$ DECK/DOLLARS="$$ENDE$$"
/*
 * BASEXEC.C - Ausfuehrung der Befehle
 */
#include "bas.h"

typedef struct {
    double *var;                /* FOR-Variable, NULL = GOSUB */
    double limit;
    double step;
    LINE *line;
    UCH *ptr;
} FRAME;

static FRAME stack[MAX_STACK];
static int sp = 0;

static LINE *cont_line = NULL;  /* fuer CONT */
static UCH *cont_ptr = NULL;

static LINE *data_line = NULL;  /* DATA-Zeiger; data_ptr NULL = Zeilenanfang */
static UCH *data_ptr = NULL;

static long stmt_count = 0;    /* fuer die Pause bei GET */

static UCH *stmt_ptr;           /* Anfang des laufenden Befehls */

/* Stapel, CONT und DATA-Zeiger zuruecksetzen */
void reset_run(void)
{
    sp = 0;
    cont_line = NULL;
    data_line = prog;
    data_ptr = NULL;
}

/* FOR/GOSUB aus frueheren Direktzeilen verwerfen: ihr Text ist weg */
void purge_direct(void)
{
    int i;

    for (i = 0; i < sp; i++)
        if (stack[i].line == NULL) {
            sp = i;
            break;
        }
}

static int at_end(void)
{
    int c;

    c = peekc();
    return c == 0 || c == ':';
}

UCH *skip_stmt(UCH *p)
{
    int quote;

    quote = 0;
    while (*p && (quote || *p != ':')) {
        if (*p == '"')
            quote = !quote;
        p++;
    }
    return p;
}

static void stop_here(UCH *ptr, int msg)
{
    char buf[24];

    if (cur != NULL) {
        cont_line = cur;
        cont_ptr = ptr;
    }
    if (msg) {
        sid_quiet();
        if (out_col != 0)
            out_nl();
        out_str("BREAK");
        if (cur != NULL) {
            sprintf(buf, " IN %ld", cur->no);
            out_str(buf);
        }
    }
    back_to_ready();
}

static void push(double *var)
{
    if (sp >= MAX_STACK)
        error(E_MEMORY);
    stack[sp].var = var;
    stack[sp].line = cur;
    stack[sp].ptr = tp;
    sp++;
}

static void jump(long no)
{
    LINE *l;

    l = find_line(no);
    if (l == NULL)
        error(E_UNDEF);
    cur = l;
    tp = l->text;
}

/* Sprung zu der Zeilennummer, die bei tp steht */
static void jump_here(void)
{
    CACHE *e;
    UCH *p;

    (void)peekc();
    p = tp;
    e = CACHE_AT(p);
    if (e->p != p || e->kind != C_LINE) {
        jump(scan_lineno(&tp));
        e = CACHE_AT(p);
        e->p = p;
        e->end = p;
        e->kind = C_LINE;
        e->type = V_NUM;
        e->ref = (char *)cur;
        return;
    }
    cur = (LINE *)e->ref;
    tp = cur->text;
}

/* ---- Programm laden und sichern ---- */

static LINE *new_prog;
static char filebuf[LINE_SIZE];
static UCH textbuf[LINE_SIZE];

/* Programmdatei lesen, ohne das laufende Programm anzufassen */
static LINE *read_prog(char *name)
{
    FILE *fp;
    char *p;
    UCH *u;
    long no;
    int n, bad;

    fp = open_file(name, "r", ".BAS");
    ds_set(fp == NULL ? 62 : 0, 0);
    if (fp == NULL)
        error(E_NOFILE);
    new_prog = NULL;
    bad = 0;
    while ((n = read_line(fp, filebuf)) != -1) {
        for (p = filebuf; *p == ' ' || *p == '\t'; p++)
            ;
        if (n >= 0 && *p == 0)
            continue;
        no = 0;
        for (n = (n < 0) ? 9 : 0; IS_DIGIT(p[n]) && n < 6; n++)
            no = no * 10 + (p[n] - '0');
        if (n == 0 || n > 5 || no > MAX_LINENO) {
            bad = 1;
            break;
        }
        crunch(p + n, textbuf);
        u = textbuf;
        store_line(&new_prog, no, u);
    }
    fclose(fp);
    if (bad) {                  /* altes Programm bleibt erhalten */
        free_lines(new_prog);
        error(E_LOAD);
    }
    return new_prog;
}

void load_prog(char *name)
{
    LINE *l;

    l = read_prog(name);
    free_lines(prog);
    prog = l;
    cur = NULL;
}

static void file_name(char *name)
{
    VAL v;

    eval_str(&v);
    v.s[v.len] = 0;
    strcpy(name, clean_name((char *)v.s));
    if (name[0] == 0)
        error(E_NONAME);
    /* LOAD"X",8 - Geraete- und Sekundaeradresse ohne Bedeutung */
    while (peekc() == ',') {
        tp++;
        (void)eval_byte();
    }
    if (!at_end())
        error(E_SYNTAX);
}

/* ---- Argumente der Diskettenbefehle ----
   [D0,] "Name" [TO [D1,] "Name2"] [,L80] [,W] [ON U8], bei DOPEN,
   DCLOSE und APPEND davor #n. Laufwerk und Geraet haben unter VMS keine
   Bedeutung und werden ueberlesen. */

typedef struct {
    char name[MAX_STRING + 1];
    char name2[MAX_STRING + 1];
    int lf;                     /* -1 = nicht angegeben */
    int to;                     /* 1 = TO kam vor */
    int reclen;
    int write;
    int id;                     /* Ixx kam vor (HEADER) */
    int drive;                  /* -1 = nicht angegeben */
    int drive2;
} DARGS;

/* Zahl oder (Ausdruck) */
static int small_num(void)
{
    int c;

    c = peekc();
    if (!IS_DIGIT(c) && c != '(')
        error(E_SYNTAX);
    return eval_byte();
}

static void disk_args(DARGS *a)
{
    VAL v;
    char *dst;
    int c, n;

    a->name[0] = 0;
    a->name2[0] = 0;
    a->lf = -1;
    a->to = 0;
    a->reclen = 0;
    a->write = 0;
    a->id = 0;
    a->drive = -1;
    a->drive2 = -1;
    if (peekc() == '#') {
        tp++;
        a->lf = eval_byte();
    }
    while (!at_end()) {
        c = *tp;
        dst = a->to ? a->name2 : a->name;
        if (c == ',' || c == T_ON) {
            tp++;
        } else if (c == T_TO && !a->to) {
            tp++;
            a->to = 1;
        } else if (c == 'U') {
            tp++;
            (void)small_num();
        } else if (c == 'D') {
            tp++;
            n = small_num();
            if (a->to)
                a->drive2 = n;
            else
                a->drive = n;
        } else if (c == 'I' && !a->id) {
            a->id = 1;          /* zwei beliebige Zeichen */
            for (tp++, n = 0; n < 2 && !at_end() && *tp != ','; n++)
                tp++;
        } else if (c == 'L') {
            tp++;
            a->reclen = small_num();
        } else if (c == 'W') {
            tp++;
            a->write = 1;
        } else {
            if ((c != '"' && c != '(') || dst[0] != 0)
                error(E_SYNTAX);
            eval_str(&v);
            v.s[v.len] = 0;
            strcpy(dst, clean_name((char *)v.s));
        }
    }
}

/* Befehle, die nur einen Namen kennen */
static void one_name(DARGS *a, int needed)
{
    disk_args(a);
    if (a->id || a->lf >= 0 || a->to || a->reclen || a->write)
        error(E_SYNTAX);
    if (needed && a->name[0] == 0)
        error(E_NONAME);
}

/* Liefert 1, wenn aus einem Programm nachgeladen wurde. Wie beim CBM
   startet das neue Programm dann, und die Variablen bleiben. */
static int do_load(int disk)
{
    char name[MAX_STRING + 1];
    DARGS a;
    int running;

    if (disk) {
        one_name(&a, 1);
        strcpy(name, a.name);
    } else {
        file_name(name);
    }
    running = (cur != NULL);
    if (!running) {
        out_str("LOADING");
        out_nl();
    }
    load_prog(name);
    reset_run();
    clear_funcs();              /* DEF FN zeigt in den alten Text */
    if (!running) {
        clear_vars();
        back_to_ready();
    }
    if (prog == NULL)
        back_to_ready();
    cur = prog;
    tp = cur->text;
    return 1;
}

static void do_save(int disk)
{
    char name[MAX_STRING + 1];
    DARGS a;
    FILE *fp;
    LINE *l;
    int bad;

    if (disk) {
        one_name(&a, 1);
        strcpy(name, a.name);
    } else {
        file_name(name);
    }
    fp = open_file(name, "w", ".BAS");
    ds_set(fp == NULL ? 26 : 0, 0);
    if (fp == NULL)
        error(E_SAVE);
    for (l = prog; l; l = l->next)
        list_line(l, fp);
    bad = ferror(fp);
    if (fclose(fp) != 0 || bad) {
        ds_set(25, 0);
        error(E_SAVE);
    }
}

static void do_verify(void)
{
    char name[MAX_STRING + 1];
    LINE *a, *b, *list;
    int same;

    file_name(name);
    if (cur == NULL) {
        out_str("VERIFYING");
        out_nl();
    }
    list = read_prog(name);
    a = prog;
    b = list;
    while (a && b && a->no == b->no &&
           strcmp((char *)a->text, (char *)b->text) == 0) {
        a = a->next;
        b = b->next;
    }
    same = (a == NULL && b == NULL);
    free_lines(list);
    if (!same)
        error(E_VERIFY);
    if (cur == NULL) {
        out_str("OK");
        out_nl();
    }
}

/* ---- einzelne Befehle ---- */

static void do_list(void)
{
    long from, to;
    LINE *l;

    from = 0;
    to = MAX_LINENO;
    if (!at_end()) {
        if (IS_DIGIT(*tp)) {
            from = scan_lineno(&tp);
            to = from;
        }
        if (peekc() == T_MINUS) {
            tp++;
            to = MAX_LINENO;
            if (IS_DIGIT(peekc()))
                to = scan_lineno(&tp);
        }
        if (!at_end())
            error(E_SYNTAX);
    }
    for (l = prog; l && l->no <= to && !brk_flag; l = l->next)
        if (l->no >= from)
            list_line(l, (FILE *)NULL);
    if (brk_flag)
        stop_here(tp, 1);
    back_to_ready();            /* LIST beendet auch ein Programm */
}

static void print_val(VAL *v)
{
    char buf[40];
    int i;

    if (v->type == V_STR) {
        for (i = 0; i < v->len; i++)
            out_pchar(v->s[i]);
    } else {
        fmt_num(v->num, buf);
        out_str(buf);
        out_char(' ');
    }
}

static void do_print(void)
{
    VAL v;
    int c, n, nl;

    nl = 1;
    while (!at_end()) {
        c = *tp;
        nl = 0;
        if (c == ';') {
            tp++;
        } else if (c == ',') {
            tp++;
            do
                out_char(' ');
            while (out_col % 10 != 0);
        } else if (c == T_TAB || c == T_SPC) {
            tp++;
            n = eval_byte();
            expect(')');
            if (c == T_TAB)
                n -= out_col;
            while (n-- > 0)
                out_char(' ');
        } else {
            eval(&v);
            print_val(&v);
            nl = 1;
        }
    }
    if (nl)
        out_nl();
}

/* Einen Wert aus INPUT oder DATA lesen und zuweisen. Liefert 0, wenn
   danach weder Trennzeichen noch Ende steht. */
static int read_item(UCH **pp, LVAL *lv)
{
    UCH *p, *s;
    double x;
    int len;

    p = *pp;
    while (*p == ' ')
        p++;
    if (lv->type == V_STR) {
        if (*p == '"') {
            s = ++p;
            while (*p && *p != '"')
                p++;
            len = p - s;
            if (*p)
                p++;
        } else {
            s = p;
            while (*p && *p != ',' && *p != ':')
                p++;
            len = p - s;
        }
        while (*p == ' ')
            p++;
        *pp = p;
        if (*p && *p != ',' && *p != ':')
            return 0;
        if (len > MAX_STRING)
            error(E_STRLONG);
        set_str(lv, s, len);
        return 1;
    }
    x = scan_snum(&p);
    *pp = p;
    if (*p && *p != ',' && *p != ':')
        return 0;
    set_num(lv, x);
    return 1;
}

static UCH inp[LINE_SIZE];

static void input_line(int first)
{
    int n;

    out_str(first ? "? " : "?? ");
    out_flush();
    n = read_line(stdin, (char *)inp);
    out_home();
    if (brk_flag)
        stop_here(stmt_ptr, 1);
    if (n == -2)
        error(E_STRLONG);
    /* Leere Eingabe beendet das Programm wie auf dem PET. CONT stellt
       die Frage noch einmal. */
    if (n <= 0)
        stop_here(stmt_ptr, 0);
}

/* Im Direktmodus den Status zeigen, wenn er mehr als OK sagt */
static void show_status(void)
{
    char buf[80];

    if (cur != NULL || ds_code == 0)
        return;
    ds_message(buf);
    out_str(buf);
    out_nl();
}

/* OPEN n [,Geraet [,Sekundaeradresse [,"Name,Typ,Modus"]]] */
static void do_open(void)
{
    VAL v;
    int lf, dev, sa;

    lf = eval_byte();
    dev = 1;
    sa = 0;
    v.len = 0;
    if (peekc() == ',') {
        tp++;
        dev = eval_byte();
        if (peekc() == ',') {
            tp++;
            sa = eval_byte();
            if (peekc() == ',') {
                tp++;
                eval_str(&v);
            }
        }
    }
    if (!at_end())
        error(E_SYNTAX);
    v.s[v.len] = 0;
    file_open(lf, dev, sa, (char *)v.s);
    if (dev >= 7)
        show_status();
}

static void do_print_file(void)
{
    int lf;

    lf = eval_byte();
    if (!at_end())
        expect(',');
    file_out(lf);
    do_print();
    file_out_end();
}

static void do_input_file(void)
{
    LVAL lv;
    UCH *p;
    int lf;

    if (cur == NULL)
        error(E_DIRECT);
    lf = eval_byte();
    expect(',');
    file_line(lf, (char *)inp);
    p = inp;
    for (;;) {
        if (brk_flag)           /* CONT liest noch einmal */
            stop_here(stmt_ptr, 1);
        get_lval(&lv);
        if (!read_item(&p, &lv))
            error(E_FILEDATA);
        if (peekc() != ',')
            break;
        tp++;
        if (*p == ',') {
            p++;
        } else {
            file_line(lf, (char *)inp);
            p = inp;
        }
    }
}

static void do_input(void)
{
    UCH *vars, *p;
    LVAL lv;

    if (cur == NULL)
        error(E_DIRECT);
    if (peekc() == '"') {
        for (tp++; *tp && *tp != '"'; tp++)
            out_pchar(*tp);
        if (*tp)
            tp++;
        expect(';');
    }
    vars = tp;
again:
    tp = vars;
    input_line(1);
    p = inp;
    for (;;) {
        get_lval(&lv);
        if (!read_item(&p, &lv)) {
            out_str("?REDO FROM START");
            out_nl();
            goto again;
        }
        if (peekc() != ',')
            break;
        tp++;
        if (*p == ',') {
            p++;
        } else {
            input_line(0);
            p = inp;
        }
    }
    if (*p) {
        out_str("?EXTRA IGNORED");
        out_nl();
    }
}

/* GET: eine Taste holen, ohne zu warten */
static void do_get(void)
{
    static long last = 0;
    LVAL lv;
    UCH ch;
    int c, lf;

    if (cur == NULL)
        error(E_DIRECT);
    lf = -1;
    if (peekc() == '#') {       /* GET#n, */
        tp++;
        lf = eval_byte();
        expect(',');
    } else {
        out_get();
    }
    for (;;) {
        get_lval(&lv);
        c = (lf >= 0) ? file_char(lf) : get_key();
        if (brk_flag)
            return;             /* run_loop meldet BREAK */
        if (c == -2)            /* Ende der Eingabedatei */
            stop_here(stmt_ptr, 0);
        /* Warteschleifen wie 10 GET A$:IF A$="" THEN 10 sollen die
           Maschine nicht auslasten */
        if (c < 0 && stmt_count - last <= 3)
            short_wait();
        last = stmt_count;
        ch = (UCH)c;
        if (lv.type == V_STR) {
            set_str(&lv, &ch, c < 0 ? 0 : 1);
        } else {
            if (c >= 0 && !IS_DIGIT(c) && strchr(" +-.E", c) == NULL)
                error(E_SYNTAX);
            set_num(&lv, IS_DIGIT(c) ? (double)(c - '0') : 0.0);
        }
        if (peekc() != ',')
            break;
        tp++;
    }
}

static void do_directory(void)
{
    DARGS a;

    one_name(&a, 0);
    list_directory(a.name);
}

static void do_scratch(void)
{
    DARGS a;

    one_name(&a, 1);            /* nie ohne Namen loeschen */
    scratch_files(a.name);
    show_status();
}

/* RENAME, COPY und CONCAT: "A" TO "B" */
static void do_two_names(int tok)
{
    DARGS a;

    disk_args(&a);
    if (a.id || a.lf >= 0 || a.reclen || a.write)
        error(E_SYNTAX);
    if (tok == T_COPY && a.to && a.name[0] == 0 && a.name2[0] == 0) {
        ds_set(74, 0);          /* COPY D0 TO D1: kein zweites Laufwerk */
    } else {
        if (a.name[0] == 0 || a.name2[0] == 0)
            error(E_NONAME);
        if (tok == T_RENAME)
            rename_file(a.name, a.name2);
        else if (tok == T_COPY)
            copy_file(a.name, a.name2);
        else
            concat_file(a.name, a.name2);
    }
    show_status();
}

/* HEADER, COLLECT, BACKUP: es gibt keine CBM-Diskette, und echte Dateien
   bleiben unberuehrt. Laufwerk 0 verhaelt sich wie eine Diskette mit
   Schreibschutz, Laufwerk 1 ist nicht vorhanden. */
static void do_whole_disk(int tok)
{
    DARGS a;

    disk_args(&a);
    if (a.lf >= 0 || a.reclen || a.write || a.name2[0] ||
        (a.id && tok != T_HEADER) || (a.name[0] && tok != T_HEADER) ||
        a.to != (tok == T_BACKUP))
        error(E_SYNTAX);
    if (a.drive > 1 || a.drive2 > 1)
        error(E_QUANT);
    if (tok == T_BACKUP) {
        if (a.drive < 0 || a.drive2 < 0)
            error(E_SYNTAX);
        if (a.drive == a.drive2)
            error(E_QUANT);
        ds_set(74, 0);
    } else if (tok == T_COLLECT) {
        ds_set(a.drive == 1 ? 74 : 0, 0);
    } else {
        if (a.name[0] == 0)
            error(E_NONAME);
        if (!you_sure())
            return;
        ds_set(a.drive == 1 ? 74 : 26, 0);
        show_status();
        error(E_BADDISK);
    }
    show_status();
}

static void do_dopen(int append)
{
    DARGS a;

    disk_args(&a);
    if (a.id || a.lf < 0 || a.to || (append && (a.write || a.reclen)))
        error(E_SYNTAX);
    if (a.name[0] == 0)
        error(E_NONAME);
    file_dopen(a.lf, a.name, append ? 'A' : a.write ? 'W' : 'R', a.reclen);
    show_status();
}

static void do_dclose(void)
{
    DARGS a;

    disk_args(&a);
    if (a.id || a.name[0] || a.to || a.reclen || a.write)
        error(E_SYNTAX);
    if (a.lf >= 0)
        file_close(a.lf);
    else
        file_close_disk();
}

/* RECORD#n, Satz [,Byte] */
static void do_record(void)
{
    double x;
    int lf, byte;

    expect('#');
    lf = eval_byte();
    expect(',');
    x = eval_num();
    if (x < 0.0 || x >= 65536.0)
        error(E_QUANT);
    byte = 1;
    if (peekc() == ',') {
        tp++;
        byte = eval_byte();
    }
    if (!at_end())
        error(E_SYNTAX);
    file_record(lf, (long)x, byte);
}

/* data_ptr auf den naechsten DATA-Wert stellen */
static void next_data(void)
{
    UCH *p;

    p = data_ptr;
    if (p != NULL && *p == ',') {
        data_ptr = p + 1;
        return;
    }
    while (data_line != NULL) {
        if (p == NULL)
            p = data_line->text;
        for (;;) {
            while (*p == ' ' || *p == ':')
                p++;
            if (*p == 0 || *p == T_REM)
                break;
            if (*p == T_DATA) {
                data_ptr = p + 1;
                return;
            }
            p = skip_stmt(p);
        }
        data_line = data_line->next;
        p = NULL;
    }
    data_ptr = NULL;
    error(E_DATA);
}

static void do_read(void)
{
    LVAL lv;

    for (;;) {
        get_lval(&lv);
        next_data();
        if (!read_item(&data_ptr, &lv)) {
            cur = data_line;    /* Fehler liegt in der DATA-Zeile */
            error(E_SYNTAX);
        }
        if (peekc() != ',')
            break;
        tp++;
    }
}

static void do_let(void)
{
    LVAL lv;
    VAL v;

    get_lval(&lv);
    expect(T_EQ);
    eval(&v);
    if (v.type == V_STR)
        set_str(&lv, v.s, v.len);
    else
        set_num(&lv, v.num);
}

static void do_for(void)
{
    LVAL lv;
    double limit, step;
    int i;

    get_lval(&lv);
    if (lv.type != V_NUM)
        error(E_SYNTAX);
    expect(T_EQ);
    set_num(&lv, eval_num());
    expect(T_TO);
    limit = eval_num();
    step = 1.0;
    if (peekc() == T_STEP) {
        tp++;
        step = eval_num();
    }
    if (!at_end())
        error(E_SYNTAX);
    for (i = sp - 1; i >= 0 && stack[i].var != NULL; i--)
        if (stack[i].var == lv.np) {
            sp = i;             /* gleiche Schleife neu begonnen */
            break;
        }
    push(lv.np);
    stack[sp - 1].limit = limit;
    stack[sp - 1].step = step;
}

/* Liefert 1, wenn zurueck in die Schleife gesprungen wurde */
static int do_next(void)
{
    LVAL lv;
    FRAME *f;
    int i, named, c, s;

    named = !at_end();
    for (;;) {
        i = sp - 1;
        if (named) {
            get_lval(&lv);
            while (i >= 0 && stack[i].var != NULL && stack[i].var != lv.np)
                i--;
        }
        if (i < 0 || stack[i].var == NULL)
            error(E_NEXT);
        sp = i + 1;
        f = &stack[i];
        *f->var = fl_add(*f->var, f->step);
        c = (*f->var > f->limit) - (*f->var < f->limit);
        s = (f->step > 0.0) - (f->step < 0.0);
        if (c != s) {
            cur = f->line;
            tp = f->ptr;
            return 1;
        }
        sp = i;
        if (!named || peekc() != ',')
            return 0;
        tp++;
    }
}

static void do_gosub(void)
{
    UCH *p;

    p = tp;
    tp = skip_stmt(tp);
    push((double *)NULL);
    tp = p;
    jump_here();
}

static void do_return(void)
{
    while (sp > 0 && stack[sp - 1].var != NULL)
        sp--;
    if (sp == 0)
        error(E_RETURN);
    sp--;
    cur = stack[sp].line;
    tp = stack[sp].ptr;
}

/* GOTO, GO TO oder GOSUB lesen; 0 = nichts davon */
static int scan_goto(void)
{
    int c;

    c = peekc();
    if (c == T_GO) {
        tp++;
        expect(T_TO);
        return T_GOTO;
    }
    if (c != T_GOTO && c != T_GOSUB)
        return 0;
    tp++;
    return c;
}

/* Liefert 1, wenn gesprungen wurde */
static int do_on(void)
{
    int n, kind;

    n = eval_byte();
    kind = scan_goto();
    if (kind == 0)
        error(E_SYNTAX);
    while (--n > 0) {
        (void)scan_lineno(&tp);
        if (peekc() != ',')
            break;
        tp++;
    }
    if (n != 0) {
        tp = skip_stmt(tp);
        return 0;
    }
    if (kind == T_GOSUB)
        do_gosub();
    else
        jump_here();
    return 1;
}

/* Liefert 1, wenn tp schon auf dem naechsten Befehl steht */
static int do_if(void)
{
    int c;

    if (eval_num() == 0.0) {
        tp += strlen((char *)tp);   /* Rest der Zeile ueberlesen */
        return 1;
    }
    c = peekc();
    if (c == T_GOTO || c == T_GO) {
        (void)scan_goto();
        jump_here();
        return 1;
    }
    expect(T_THEN);
    if (IS_DIGIT(peekc()))
        jump_here();
    return 1;
}

static void no_args(void)
{
    if (!at_end())
        error(E_SYNTAX);
}

/* Einen Befehl ausfuehren. 1 = tp steht schon auf dem naechsten Befehl */
static int exec_stmt(void)
{
    int c, n, flip;
    long no;

    c = peekc();
    if (IS_UPPER(c)) {
        do_let();
        return 0;
    }
    if (c < 128)
        error(E_SYNTAX);
    tp++;
    switch (c) {
    case T_LET:
        do_let();
        return 0;
    case T_PRINT:
        do_print();
        return 0;
    case T_IF:
        return do_if();
    case T_GO:
        expect(T_TO);
        jump_here();
        return 1;
    case T_GOTO:
        jump_here();
        return 1;
    case T_GOSUB:
        do_gosub();
        return 1;
    case T_RETURN:
        no_args();
        do_return();
        return 0;
    case T_FOR:
        do_for();
        return 0;
    case T_NEXT:
        return do_next();
    case T_ON:
        return do_on();
    case T_INPUT:
        do_input();
        return 0;
    case T_GET:
        do_get();
        return 0;
    case T_OPEN:
        do_open();
        return 0;
    case T_CLOSE:
        c = eval_byte();
        no_args();
        file_close(c);
        return 0;
    case T_PRINTN:
        do_print_file();
        return 0;
    case T_INPUTN:
        do_input_file();
        return 0;
    case T_DEF:
        if (cur == NULL)
            error(E_DIRECT);
        def_func();
        return 0;
    case T_CATALOG:
    case T_DIRECT:
        do_directory();
        return 0;
    case T_SCRATCH:
        do_scratch();
        return 0;
    case T_RENAME:
        do_two_names(T_RENAME);
        return 0;
    case T_READ:
        do_read();
        return 0;
    case T_DATA:
        tp = skip_stmt(tp);
        return 0;
    case T_RESTORE:
        no_args();
        data_line = prog;
        data_ptr = NULL;
        return 0;
    case T_REM:
        while (*tp)
            tp++;
        return 0;
    case T_DIM:
        for (;;) {
            dim_var();
            if (peekc() != ',')
                return 0;
            tp++;
        }
    case T_RUN:
        no = -1;
        if (!at_end()) {
            if (!IS_DIGIT(*tp))
                error(E_SYNTAX);
            no = scan_lineno(&tp);
            no_args();
        }
        clear_vars();
        reset_run();
        bank_set(0);
        if (no >= 0) {
            jump(no);
        } else {
            if (prog == NULL)
                back_to_ready();
            cur = prog;
            tp = cur->text;
        }
        return 1;
    case T_CLR:
        no_args();
        clear_vars();
        reset_run();
        return 0;
    case T_NEW:
        no_args();
        clear_vars();
        free_lines(prog);
        prog = NULL;
        reset_run();
        sid_reset();
        back_to_ready();
        return 0;
    case T_END:
        no_args();
        stop_here(tp, 0);
        return 0;
    case T_STOP:
        no_args();
        stop_here(tp, 1);
        return 0;
    case T_CONT:
        no_args();
        if (cur != NULL)
            error(E_SYNTAX);
        if (cont_line == NULL)
            error(E_CONT);
        cur = cont_line;
        tp = cont_ptr;
        return 1;
    case T_LIST:
        do_list();
        return 0;
    case T_LOAD:
        return do_load(0);
    case T_DLOAD:
        return do_load(1);
    case T_SAVE:
        do_save(0);
        return 0;
    case T_DSAVE:
        do_save(1);
        return 0;
    case T_VERIFY:
        do_verify();
        return 0;
    case T_CMD:
        c = eval_byte();
        if (!at_end())
            expect(',');
        file_cmd(c);
        do_print();
        return 0;
    case T_HEADER:
    case T_COLLECT:
    case T_BACKUP:
        do_whole_disk(c);
        return 0;
    case T_POKE:
    case T_WAIT:
        no = mem_addr(eval_num());
        expect(',');
        n = eval_byte();
        if (c == T_POKE) {
            bank_poke(no, n);
            return 0;
        }
        flip = 0;
        if (!at_end()) {
            expect(',');
            flip = eval_byte();
        }
        mem_wait(no, n, flip);
        return 0;
    case T_BANK:
        bank_set(eval_byte());
        return 0;
    case T_SYS:
        cpu_sys(mem_addr(eval_num()));
        return 0;
    case T_DOPEN:
        do_dopen(0);
        return 0;
    case T_APPEND:
        do_dopen(1);
        return 0;
    case T_DCLOSE:
        do_dclose();
        return 0;
    case T_RECORD:
        do_record();
        return 0;
    case T_COPY:
        do_two_names(T_COPY);
        return 0;
    case T_CONCAT:
        do_two_names(T_CONCAT);
        return 0;
    }
    if (c == T_TO || c == T_FN || (c >= T_THEN && c <= T_MIDS) ||
        c == T_TAB || c == T_SPC || c > T_LAST)
        error(E_SYNTAX);
    error(E_SYNTAX);
    return 0;
}

/* Ab tp ausfuehren, bis Programm oder Direktzeile zu Ende ist */
void run_loop(void)
{
    int c;

    for (;;) {
        c = peekc();
        if (brk_flag) {
            brk_flag = 0;
            stop_here(tp, 1);
        }
        if (c == ':') {
            tp++;
            continue;
        }
        if (c == 0) {
            if (cur == NULL)
                return;
            if (cur->next == NULL) {
                cont_line = NULL;
                return;
            }
            cur = cur->next;
            tp = cur->text;
            continue;
        }
        stmt_ptr = tp;
        if ((++stmt_count & 15) == 0) {
            out_tick();
            net_tick();
        }
        if (exec_stmt())
            continue;
        if (!at_end())
            error(E_SYNTAX);
    }
}
$$ENDE$$
$ WRITE SYS$OUTPUT "BASDIR.C"
$ CREATE BASDIR.C
$ DECK/DOLLARS="$$ENDE$$"
/*
 * BASDIR.C - DIRECTORY, CATALOG, SCRATCH, RENAME, DS und DS$
 *
 * Das Betriebssystem steckt in den Funktionen dir_... und file_...
 */
#include "bas.h"

#define NAME_MAX_LEN 256

static int dir_active = 0;
static char dir_full[NAME_MAX_LEN];     /* voller Name der Fundstelle */

#ifdef ON_VMS

#include <types.h>
#include <stat.h>
#include <descrip.h>
#include <rmsdef.h>
#include <dvidef.h>

extern int lib$find_file();
extern int lib$find_file_end();
extern int lib$getdvi();
extern int lib$delete_file();
extern int lib$rename_file();

static unsigned int dir_ctx = 0;
static char dir_spec[NAME_MAX_LEN];

static char dir_def[16];        /* z. B. *.BAS;0 */

static void set_desc(struct dsc$descriptor_s *d, char *s, int len)
{
    d->dsc$w_length = len;
    d->dsc$b_dtype = DSC$K_DTYPE_T;
    d->dsc$b_class = DSC$K_CLASS_S;
    d->dsc$a_pointer = s;
}

/* ext gilt, wenn der Dateityp fehlt. all = 1: alle Versionen */
static void dir_open(char *pattern, char *ext, int all)
{
    char *p;

    sprintf(dir_def, "*%s;%s", ext, all ? "*" : "0");
    strcpy(dir_spec, pattern);
    for (p = dir_spec; *p; p++)
        if (*p == '?')
            *p = '%';
    dir_ctx = 0;
}

/* Naechste Datei: 1 = gefunden, 0 = Ende, -1 = Fehler.
   dir und name haben NAME_MAX_LEN Byte. */
static int dir_next(char *dir, char *name, long *blocks)
{
    char *full;
    struct dsc$descriptor_s spec, res, def;
    struct stat st;
    int status, n;
    char *p, *base;

    full = dir_full;
    set_desc(&spec, dir_spec, strlen(dir_spec));
    set_desc(&res, full, NAME_MAX_LEN - 1);
    set_desc(&def, dir_def, strlen(dir_def));
    status = lib$find_file(&spec, &res, &dir_ctx, &def, 0, 0, 0);
    if (status == RMS$_NMF || status == RMS$_FNF)
        return 0;
    if (!(status & 1))
        return -1;
    n = NAME_MAX_LEN - 1;
    while (n > 0 && full[n - 1] == ' ')
        n--;
    full[n] = 0;
    *blocks = 0;
    if (stat(full, &st) == 0)
        *blocks = ((long)st.st_size + 511) / 512;
    base = full;
    for (p = full; *p; p++)
        if (*p == ']' || *p == '>')
            base = p + 1;
    strcpy(name, base);
    for (p = name; *p; p++)
        if (*p == ';')
            break;
    *p = 0;
    n = base - full;
    memcpy(dir, full, n);
    dir[n] = 0;
    return 1;
}

static void dir_close(void)
{
    if (dir_ctx != 0)
        (void)lib$find_file_end(&dir_ctx);
    dir_ctx = 0;
}

/* RMS-Status in einen Fehlercode der Floppy wandeln */
static int rms_code(int status)
{
    if (status & 1)
        return 0;
    if (status == RMS$_PRV)
        return 26;
    if (status == RMS$_FLK)
        return 60;
    if (status == RMS$_FEX)
        return 63;
    if (status == RMS$_FNF)
        return 62;
    return 25;
}

/* full ist ein voller Name mit Version. Liefert 0 oder Fehlercode */
static int file_delete(char *full)
{
    struct dsc$descriptor_s d;

    set_desc(&d, full, strlen(full));
    return rms_code(lib$delete_file(&d));
}

static int file_rename(char *from, char *to)
{
    struct dsc$descriptor_s d1, d2;

    set_desc(&d1, from, strlen(from));
    set_desc(&d2, to, strlen(to));
    return rms_code(lib$rename_file(&d1, &d2));
}

/* Freie Bloecke auf dem Datentraeger von dir, -1 = unbekannt */
static long dir_free(char *dir)
{
    struct dsc$descriptor_s dev;
    int item, n;
    unsigned int val;

    if (dir[0] == 0)
        dir = "SYS$DISK:";
    for (n = 0; dir[n] && dir[n] != ':'; n++)
        ;
    if (dir[n] == ':')
        n++;
    set_desc(&dev, dir, n);
    item = DVI$_FREEBLOCKS;
    val = 0;
    if (!(lib$getdvi(&item, 0, &dev, &val) & 1))
        return -1;
    return (long)val;
}

#else   /* Unix, nur fuer die Entwicklung */

#include <dirent.h>
#include <sys/stat.h>
#include <sys/statvfs.h>

static DIR *dir_ptr = NULL;
static char dir_spec[MAX_STRING + 8];

static int wild(char *p, char *s)
{
    for (; *p; p++, s++) {
        if (*p == '*') {
            for (p++; *s; s++)
                if (wild(p, s))
                    return 1;
            return *p == 0;
        }
        if (*s == 0 || (*p != '?' && *p != *s))
            return 0;
    }
    return *s == 0;
}

static void dir_open(char *pattern, char *ext, int all)
{
    (void)all;                  /* hier gibt es keine Versionen */
    strcpy(dir_spec, *pattern ? pattern : "*");
    if (strchr(dir_spec, '.') == NULL)
        strcat(dir_spec, ext);
    dir_ptr = opendir(".");
}

static int dir_next(char *dir, char *name, long *blocks)
{
    struct dirent *e;
    struct stat st;

    if (dir_ptr == NULL)
        return -1;
    strcpy(dir, "./");
    while ((e = readdir(dir_ptr)) != NULL)
        if (e->d_name[0] != '.' && wild(dir_spec, e->d_name)) {
            strcpy(name, e->d_name);
            strcpy(dir_full, name);
            *blocks = 0;
            if (stat(name, &st) == 0)
                *blocks = (st.st_size + 511) / 512;
            return 1;
        }
    return 0;
}

static void dir_close(void)
{
    if (dir_ptr != NULL)
        closedir(dir_ptr);
    dir_ptr = NULL;
}

static int file_delete(char *full)
{
    return remove(full) == 0 ? 0 : 26;
}

static int file_rename(char *from, char *to)
{
    return rename(from, to) == 0 ? 0 : 26;
}

static long dir_free(char *dir)
{
    struct statvfs v;

    if (statvfs(*dir ? dir : ".", &v) != 0)
        return -1;
    return (long)(v.f_bavail * (v.f_frsize / 512));
}

#endif

static void print_entry(char *name, long blocks)
{
    char num[24];
    char *type, *p;
    int n;

    type = "SEQ";
    for (p = name; *p && *p != '.'; p++)
        ;
    if (strcmp(p, ".BAS") == 0) {
        type = "PRG";
        *p = 0;                 /* so passt der Name zu DLOAD */
    } else if (strcmp(p, ".SEQ") == 0) {
        *p = 0;                 /* so passt der Name zu OPEN */
    } else if (strcmp(p, ".REL") == 0) {
        type = "REL";
        *p = 0;
    } else if (strcmp(p, ".DIR") == 0) {
        type = "DIR";
    }
    sprintf(num, "%-5ld", blocks);
    out_str(num);
    out_char('"');
    out_str(name);
    out_char('"');
    for (n = strlen(name); n < 17; n++)
        out_char(' ');
    out_str(type);
    out_nl();
}

static char dir_now[NAME_MAX_LEN]; /* Verzeichnis der letzten Datei */

/* Alle Dateien zu einem Muster; ext gilt, wenn der Dateityp fehlt */
static void list_pass(char *pattern, char *ext)
{
    static char last[NAME_MAX_LEN], name[NAME_MAX_LEN];
    long blocks;
    int r;

    strcpy(last, dir_now);
    if (dir_active)             /* nach einem Abbruch aufraeumen */
        dir_close();
    dir_open(pattern, ext, 0);
    dir_active = 1;
    while ((r = dir_next(dir_now, name, &blocks)) == 1 && !brk_flag) {
        if (strcmp(dir_now, last) != 0) {
            strcpy(last, dir_now);
            out_str("0 ");
            out_pchar(18);
            out_char('"');
            out_str(dir_now);
            out_char('"');
            out_pchar(146);
            out_nl();
        }
        print_entry(name, blocks);
    }
    dir_close();
    dir_active = 0;
    if (r < 0)
        error(E_NOFILE);
}

/* Nennt das Muster einen Dateityp? Punkte im Verzeichnis zaehlen nicht */
static int has_type(char *pattern)
{
    int typed;

    typed = 0;
    for (; *pattern; pattern++) {
        if (*pattern == '.')
            typed = 1;
        if (*pattern == ']' || *pattern == '>' || *pattern == '/')
            typed = 0;
    }
    return typed;
}

/* Verzeichnis im CBM-Format ausgeben. Ohne Dateityp im Muster kommen
   erst die Programme (.BAS), dann die Datendateien (.SEQ, .REL). */
void list_directory(char *pattern)
{
    char num[24];
    long avail;

    ds_set(0, 0);
    dir_now[0] = 0;
    list_pass(pattern, ".BAS");
    if (!has_type(pattern) && !brk_flag)
        list_pass(pattern, ".SEQ");
    if (!has_type(pattern) && !brk_flag)
        list_pass(pattern, ".REL");
    if (brk_flag)
        return;
    avail = dir_free(dir_now);
    if (avail >= 0) {
        sprintf(num, "%ld", avail);
        out_str(num);
        out_str(" BLOCKS FREE.");
        out_nl();
    }
}

/* ---- DS und DS$: Ergebnis des letzten Diskettenbefehls ---- */

int ds_code = 0;
static int ds_track = 0;
static char ds_text[56] = "";   /* Meldung von Geraet 7 */

void ds_set(int code, int track)
{
    ds_text[0] = 0;
    ds_code = code;
    ds_track = track % 100;
}

/* 74 mit eigenem Text. Kommas trennen in DS$ die Felder. */
void ds_say(char *text)
{
    int i, c;

    ds_set(74, 0);
    ds_text[0] = ' ';
    for (i = 1; i < (int)sizeof(ds_text) - 1 && *text; i++) {
        c = *text++;
        ds_text[i] = (char)(IS_LOWER(c) ? c - 'a' + 'A' :
                            c == ',' ? ' ' : c);
    }
    ds_text[i] = 0;
}

void ds_message(char *buf)
{
    char *t;

    if (ds_text[0]) {
        sprintf(buf, "%02d,%s,%02d,00", ds_code, ds_text, ds_track);
        return;
    }
    switch (ds_code) {
    case 0:  t = " OK"; break;
    case 1:  t = " FILES SCRATCHED"; break;
    case 25: t = " WRITE ERROR"; break;
    case 26: t = " WRITE PROTECT ON"; break;
    case 33: t = " SYNTAX ERROR"; break;
    case 31: t = " SYNTAX ERROR"; break;
    case 50: t = " RECORD NOT PRESENT"; break;
    case 51: t = " OVERFLOW IN RECORD"; break;
    case 52: t = " FILE TOO LARGE"; break;
    case 70: t = " NO CHANNEL"; break;
    case 73: t = " CBM DOS V2.5 VMS"; break;
    case 74: t = " DRIVE NOT READY"; break;
    case 60: t = " WRITE FILE OPEN"; break;
    case 62: t = " FILE NOT FOUND"; break;
    case 63: t = " FILE EXISTS"; break;
    case 64: t = " FILE TYPE MISMATCH"; break;
    default: t = " DISK ERROR"; break;
    }
    sprintf(buf, "%02d,%s,%02d,00", ds_code, t, ds_track);
}

/* ---- SCRATCH und RENAME ---- */

typedef struct found_s {
    struct found_s *next;
    char full[1];
} FOUND;

static FOUND *found = NULL;
static int found_count = 0;

static void drop_found(void)
{
    FOUND *f;

    while ((f = found) != NULL) {
        found = f->next;
        free((char *)f);
    }
    found_count = 0;
}

/* Fundstellen an die Liste haengen. Liefert die Anzahl, -1 = Fehler */
static int collect(char *pattern, char *ext, int all)
{
    static char name[NAME_MAX_LEN];
    FOUND **pp, *f;
    char *p;
    long blocks;
    int n, r;

    for (pp = &found; *pp; pp = &(*pp)->next)
        ;
    if (dir_active)
        dir_close();
    dir_open(pattern, ext, all);
    dir_active = 1;
    n = 0;
    while ((r = dir_next(dir_now, name, &blocks)) == 1) {
        for (p = name; *p && *p != '.'; p++)
            ;
        if (strcmp(p, ".DIR") == 0)
            continue;           /* Verzeichnisse nie anfassen */
        f = (FOUND *)malloc(sizeof(FOUND) + strlen(dir_full));
        if (f == NULL)
            error(E_MEMORY);
        strcpy(f->full, dir_full);
        f->next = NULL;
        *pp = f;
        pp = &f->next;
        n++;
    }
    dir_close();
    dir_active = 0;
    found_count += n;
    return r < 0 ? -1 : n;
}

/* Dateien zu pattern sammeln, all = 1: alle Versionen. Ohne Dateityp
   kommen .BAS, .SEQ und .REL in Frage; passt mehr als einer, bleibt
   unklar, was gemeint ist: Fehler 64. */
static int find_files(char *pattern, int all)
{
    static char *types[] = { ".BAS", ".SEQ", ".REL" };
    int i, n, kinds;

    drop_found();
    kinds = 0;
    for (i = 0; i < (has_type(pattern) ? 1 : 3); i++) {
        n = collect(pattern, types[i], all);
        if (n < 0)
            return 33;
        if (n > 0)
            kinds++;
    }
    if (kinds > 1)
        return 64;
    return found_count == 0 ? 62 : 0;
}

/* Anfang des Dateinamens hinter dem Verzeichnis */
static char *base_name(char *full)
{
    char *p, *base;

    base = full;
    for (p = full; *p; p++)
        if (*p == ']' || *p == '>' || *p == ':' || *p == '/')
            base = p + 1;
    return base;
}

/* Rueckfrage im Direktmodus, in Programmen immer 1 */
int you_sure(void)
{
    static char answer[LINE_SIZE];
    int n;

    if (cur != NULL)
        return 1;
    out_str("ARE YOU SURE? ");
    out_flush();
    n = read_line(stdin, answer);
    out_home();
    return n > 0 && !brk_flag && (answer[0] == 'Y' || answer[0] == 'y');
}

/* Alle Versionen der passenden Dateien loeschen. Im Direktmodus vorher
   zeigen, was wegfaellt, und fragen. */
void scratch_files(char *pattern)
{
    FOUND *f;
    int code, r, n;

    code = find_files(pattern, 1);
    if (code != 0) {
        /* wie beim CBM: nichts gefunden ist kein Fehler */
        ds_set(code == 62 ? 1 : code, 0);
        drop_found();
        return;
    }
    if (cur == NULL) {
        for (f = found; f; f = f->next) {
            out_str(base_name(f->full));
            out_nl();
        }
        if (!you_sure()) {
            ds_set(0, 0);
            drop_found();
            return;
        }
    }
    n = 0;
    for (f = found; f; f = f->next) {
        r = file_delete(f->full);
        if (r == 0)
            n++;
        else
            code = r;
    }
    if (code != 0)
        ds_set(code, n);
    else
        ds_set(1, n);
    drop_found();
}

int has_wild(char *s)
{
    for (; *s; s++)
        if (*s == '*' || *s == '?' || *s == '%' || *s == ';')
            return 1;
    return 0;
}

/* Hat name den Dateityp ext? */
int has_ext(char *name, char *ext)
{
    char *p;

    for (p = base_name(name); *p && *p != '.'; p++)
        ;
    for (; *ext; p++, ext++)
        if (*p != *ext && !(IS_LOWER(*p) && *p - 'a' + 'A' == *ext))
            return 0;
    return *p == 0 || *p == ';';
}

/* "@0:NAME": Ueberschreiben und Laufwerk ueberlesen */
char *clean_name(char *s)
{
    if (*s == '@')
        s++;
    if (*s == ':')
        s++;
    else if (IS_DIGIT(s[0]) && s[1] == ':')
        s += 2;
    return s;
}

/* Erste Datei zum Muster; full hat NAME_MAX_LEN Byte. 0 = keine */
int dir_first(char *pattern, char *ext, char *full)
{
    int n;

    drop_found();
    n = collect(pattern, ext, 0);
    if (n > 0)
        strcpy(full, found->full);
    drop_found();
    return n > 0;
}

static char target[NAME_MAX_LEN * 3];

/* Zielnamen ohne Version nach target; fehlender Typ und fehlendes
   Verzeichnis kommen von full. Liefert 0 oder den Fehlercode; 63, wenn es
   die Datei schon gibt. Die Liste found bleibt erhalten. */
static int make_target(char *full, char *to)
{
    FOUND *list;
    char *p;
    int n, count;

    target[0] = 0;
    if (base_name(to) == to) {
        n = base_name(full) - full;
        memcpy(target, full, n);
        target[n] = 0;
    }
    strcat(target, to);
    if (!has_type(to)) {
        for (p = base_name(full); *p && *p != '.'; p++)
            ;
        n = strlen(target);
        while (*p && *p != ';')
            target[n++] = *p++;
        target[n] = 0;
    }
    if (strlen(target) > NAME_MAX_LEN - 8)
        return 33;
    list = found;
    count = found_count;
    found = NULL;
    n = collect(target, ".", 0);
    drop_found();
    found = list;
    found_count = count;
    return n < 0 ? 33 : n > 0 ? 63 : 0;
}

/* Alle Versionen umbenennen */
void rename_file(char *from, char *to)
{
    static char full[NAME_MAX_LEN * 3];
    FOUND *f;
    char *p;
    int code;

    if (has_wild(from) || has_wild(to)) {
        ds_set(33, 0);
        return;
    }
    code = find_files(from, 1);
    if (code == 0)
        code = make_target(found->full, to);
    for (f = found; f && code == 0; f = f->next) {
        strcpy(full, target);
        for (p = f->full; *p && *p != ';'; p++)
            ;
        strcat(full, p);        /* Versionsnummer behalten */
        code = file_rename(f->full, full);
    }
    ds_set(code, 0);
    drop_found();
}

/* Inhalt von full an out haengen. 0 oder Fehlercode */
static int append_data(char *full, FILE *out)
{
    FILE *in;
    int c, bad;

    in = fopen(full, "r");
    if (in == NULL)
        return 26;
    while ((c = getc(in)) != EOF)
        putc(c, out);
    bad = ferror(in) || ferror(out);
    fclose(in);
    return bad ? 25 : 0;
}

/* Programmdateien von VMS sind keine Textdateien und gingen beim
   Kopieren ueber C kaputt */
static int is_binary(char *full)
{
    return has_ext(full, ".EXE") || has_ext(full, ".OBJ") ||
           has_ext(full, ".OLB");
}

void copy_file(char *from, char *to)
{
    FILE *out;
    int code;

    if (has_wild(from) || has_wild(to)) {
        ds_set(33, 0);
        return;
    }
    code = find_files(from, 0);
    if (code == 0 && is_binary(found->full))
        code = 64;
    if (code == 0)
        code = make_target(found->full, to);
    if (code == 0) {
        out = fopen(target, "w");
        if (out == NULL) {
            code = 26;
        } else {
            code = append_data(found->full, out);
            if (fclose(out) != 0)
                code = 25;
        }
    }
    ds_set(code, 0);
    drop_found();
}

/* CONCAT "A" TO "B": A ans Ende von B haengen */
void concat_file(char *from, char *to)
{
    static char dest[NAME_MAX_LEN];
    FILE *out;
    int code;

    if (has_wild(from) || has_wild(to)) {
        ds_set(33, 0);
        return;
    }
    code = find_files(to, 0);
    if (code == 0) {
        strcpy(dest, found->full);
        code = find_files(from, 0);
    }
    if (code == 0 && (is_binary(dest) || is_binary(found->full) ||
                      has_ext(dest, ".REL") || has_ext(found->full, ".REL")))
        code = 64;
    if (code == 0 && strcmp(dest, found->full) == 0)
        code = 33;
    if (code == 0) {
        out = fopen(dest, "a");
        if (out == NULL) {
            code = 26;
        } else {
            code = append_data(found->full, out);
            if (fclose(out) != 0)
                code = 25;
        }
    }
    ds_set(code, 0);
    drop_found();
}

/* ---- Befehlskanal: PRINT#15,"S0:NAME" ---- */

/* Bis zum Trennzeichen sep abschneiden, liefert den Rest oder NULL */
static char *cut(char *s, int sep)
{
    for (; *s; s++)
        if (*s == sep) {
            *s = 0;
            return s + 1;
        }
    return NULL;
}

/* s hat len Zeichen und dahinter ein Nullbyte; der P-Befehl darf auch
   innen Nullbytes enthalten */
void ds_command(char *s, int len)
{
    char *arg, *old, *next;
    int c;

    while (*s == ' ')
        s++, len--;
    c = *s;
    if (IS_LOWER(c))
        c = c - 'a' + 'A';
    if (c == 'P') {             /* P, Kanal, Satz low, Satz high, Byte */
        if (len < 3)
            ds_set(31, 0);
        else
            file_position(s[1] & 0xFF, (long)(s[2] & 0xFF) +
                          (len > 3 ? 256L * (s[3] & 0xFF) : 0L),
                          len > 4 ? (s[4] & 0xFF) : 1);
        return;
    }
    if (c == 'I' || c == 'V' || c == 0) {
        ds_set(0, 0);
        return;
    }
    if (c == 'U' && (s[1] == 'I' || s[1] == 'J' || s[1] == ':')) {
        ds_set(73, 0);
        return;
    }
    if (c == 'N' || c == 'D') { /* formatieren, duplizieren: nie */
        ds_set(26, 0);
        return;
    }
    arg = cut(s, ':');          /* S0:, SCRATCH0:, S: */
    if (arg == NULL || *arg == 0 || (c != 'S' && c != 'R' && c != 'C')) {
        ds_set(31, 0);
        return;
    }
    if (c == 'S') {
        int code, n;

        n = 0;
        code = 1;
        while (arg != NULL && code == 1) {
            next = cut(arg, ',');
            arg = clean_name(arg);
            if (*arg == 0) {
                code = 33;
                break;
            }
            scratch_files(arg);
            code = ds_code;
            n += ds_track;
            arg = next;
        }
        ds_set(code, n);
        return;
    }
    old = cut(arg, '=');
    if (old == NULL || *old == 0 || *arg == 0) {
        ds_set(31, 0);
        return;
    }
    if (c == 'R') {
        rename_file(clean_name(old), arg);
        return;
    }
    next = cut(old, ',');
    copy_file(clean_name(old), arg);
    while (next != NULL && ds_code == 0) {
        old = next;
        next = cut(old, ',');
        concat_file(clean_name(old), arg);
    }
}
$$ENDE$$
$ WRITE SYS$OUTPUT "BASFILE.C"
$ CREATE BASFILE.C
$ DECK/DOLLARS="$$ENDE$$"
/*
 * BASFILE.C - logische Dateien: OPEN, CLOSE, DOPEN, INPUT#, GET#, PRINT#,
 *             CMD, RECORD, Befehlskanal 15 und ST
 *
 * Geraete: 0 Tastatur, 3 Bildschirm, 4 und 5 Drucker, 7 ein anderes
 * BASIC-Programm (BASNET.C), 1, 2 und 8 bis 15 Dateien. Das CR des CBM am
 * Satzende ist in der Datei ein Zeilenende.
 *
 * Fehler der Floppy (Geraet ab 8) stehen wie beim Original nur in DS und
 * DS$; die Datei gilt als offen, liefert aber nichts (K_DEAD).
 *
 * Relative Dateien (.REL): 16 Byte Kopf "CBMREL nnn     \n" mit der
 * Satzlaenge, dahinter die Saetze, mit Nullbytes aufgefuellt.
 */
#include "bas.h"

#define MAX_FILES 10            /* wie beim CBM */
#define REL_HEAD  16
#define MAX_REC   254

#define K_KEY     1
#define K_SCREEN  2
#define K_IN      3
#define K_OUT     4
#define K_REL     5
#define K_CMDCH   6             /* Befehlskanal */
#define K_DEAD    7
#define K_NET     8

#define ST_NOWRITE 1           /* ST wie am IEEE-Bus */
#define ST_NOREAD  2
#define ST_GONE    (-128)

typedef struct {
    int lf;                     /* logische Dateinummer, 0 = frei */
    int kind;
    int dev;
    int sa;
    int col;                    /* Spalte fuer Komma und TAB( */
    FILE *fp;
    NET *net;
    int reclen;                 /* ab hier nur relative Dateien */
    long recs;                  /* vorhandene Saetze */
    long rec;                   /* laufender Satz ab 1 */
    int pos;                    /* Position im Satz ab 0 */
    long bufrec;                /* Satz in buf, 0 = keiner */
    int last;                   /* letztes belegtes Byte in buf */
    UCH buf[MAX_REC];
} FREC;

static FREC files[MAX_FILES];
static FREC *out_rec = NULL;    /* laufendes PRINT# */
static FREC *cmd_rec = NULL;    /* CMD lenkt PRINT und LIST hierher */

static UCH capture[LINE_SIZE];  /* PRINT# an .REL, 15 und Netz */

static char msg[80];            /* Meldung auf dem Befehlskanal */
static int msg_pos = 0;         /* 0 = noch nicht abgeholt */

int io_status = 0;              /* ST: 64 = Ende, 66 = dahinter gelesen */

static FREC *find_file(int lf)
{
    int i;

    for (i = 0; i < MAX_FILES; i++)
        if (files[i].lf == lf)
            return &files[i];
    return NULL;
}

static FREC *need_file(int lf)
{
    FREC *f;

    f = (lf == 0) ? NULL : find_file(lf);
    if (f == NULL)
        error(E_NOTOPEN);
    return f;
}

/* ---- CMD ---- */

static void cmd_end(void)
{
    if (cmd_rec != NULL && cmd_rec->kind != K_SCREEN)
        cmd_rec->col = out_redirect((FILE *)NULL, 0);
    cmd_rec = NULL;
}

void file_cmd(int lf)
{
    FREC *f;

    cmd_end();
    f = need_file(lf);
    if (f->kind != K_SCREEN && f->kind != K_OUT)
        error(E_NOTOUTPUT);
    cmd_rec = f;
    if (f->kind == K_OUT)
        (void)out_redirect(f->fp, f->col);
}

/* ---- Schliessen ---- */

static int close_rec(FREC *f)
{
    int bad;

    if (f == cmd_rec)
        cmd_end();
    bad = 0;
    f->lf = 0;
    if (f->net != NULL) {
        net_close(f->net);
        f->net = NULL;
    }
    if (f->fp != NULL) {
        bad = ferror(f->fp);
        if (fclose(f->fp) != 0)
            bad = 1;
        f->fp = NULL;
    }
    return bad && (f->kind == K_OUT || f->kind == K_REL);
}

void file_close(int lf)
{
    FREC *f;

    f = (lf == 0) ? NULL : find_file(lf);
    if (f == NULL || !close_rec(f))
        return;
    if (f->dev < 8)
        error(E_WRITE);
    ds_set(25, 0);
}

/* DCLOSE ohne Nummer: alle Dateien auf der Floppy */
void file_close_disk(void)
{
    int i;

    for (i = 0; i < MAX_FILES; i++)
        if (files[i].lf != 0 && files[i].dev >= 8)
            if (close_rec(&files[i]))
                ds_set(25, 0);
}

void file_close_all(void)
{
    int i;

    for (i = 0; i < MAX_FILES; i++)
        if (files[i].lf != 0)
            (void)close_rec(&files[i]);
    io_status = 0;
}

/* ---- Oeffnen ---- */

static FREC *new_file(int lf, int dev, int sa)
{
    FREC *f;

    if (lf == 0)
        error(E_NOTINPUT);
    if (find_file(lf) != NULL)
        error(E_FILEOPEN);
    f = find_file(0);
    if (f == NULL)
        error(E_MANYFILES);
    io_status = 0;
    f->fp = NULL;
    f->net = NULL;
    f->col = 0;
    f->dev = dev;
    f->sa = sa;
    f->kind = K_DEAD;
    return f;
}

/* Kopf einer relativen Datei pruefen. want = gewuenschte Satzlaenge oder
   0. Liefert 0 oder den Fehlercode. */
static int rel_open(FREC *f, int want)
{
    char head[REL_HEAD + 1];
    int len;

    if (fread(head, 1, REL_HEAD, f->fp) != REL_HEAD)
        return 64;
    head[REL_HEAD] = 0;
    if (strncmp(head, "CBMREL ", 7) != 0)
        return 64;
    len = atoi(head + 7);
    if (len < 1 || len > MAX_REC)
        return 64;
    if (want != 0 && want != len)
        return 50;
    f->kind = K_REL;
    f->reclen = len;
    fseek(f->fp, 0L, 2);
    f->recs = (ftell(f->fp) - REL_HEAD) / len;
    f->rec = 1;
    f->pos = 0;
    f->bufrec = 0;
    return 0;
}

/* Datei auf der Floppy oeffnen. mode = 'R', 'W', 'A'; type = 'S', 'P',
   'U' oder 0; reclen > 0 = relative Datei. Ergebnis steht in DS. */
static void open_disk(FREC *f, char *name, int mode, int type, int reclen)
{
    char *ext;
    int code;

    ext = (type == 'P') ? ".BAS" : ".SEQ";
    code = 0;
    if (reclen > 0) {
        if (reclen > MAX_REC) {
            ds_set(51, 0);
            return;
        }
        f->fp = open_file(name, "r+", ".REL");
        if (f->fp == NULL) {
            f->fp = open_file(name, "w+", ".REL");
            if (f->fp == NULL) {
                ds_set(26, 0);
                return;
            }
            fprintf(f->fp, "CBMREL %03d     \n", reclen);
            fseek(f->fp, 0L, 0);
        }
        code = rel_open(f, reclen);
    } else if (mode == 'W') {
        f->fp = open_file(name, "w", ext);
        f->kind = K_OUT;
        if (f->fp == NULL)
            code = has_wild(name) ? 33 : 26;
    } else if (mode == 'A') {
        f->fp = open_file(name, "r", ext);
        if (f->fp == NULL) {
            code = 62;
        } else {
            fclose(f->fp);
            f->fp = open_file(name, "a", ext);
            f->kind = K_OUT;
            if (f->fp == NULL)
                code = 26;
        }
    } else {
        if (!has_ext(name, ".REL")) {
            f->fp = open_file(name, "r", ext);
            f->kind = K_IN;
        }
        if (f->fp == NULL && type == 0) {
            f->fp = open_file(name, "r+", ".REL");
            if (f->fp != NULL)
                code = rel_open(f, 0);
        }
        if (f->fp == NULL && type == 0)
            f->fp = open_file(name, "r", ".BAS");
        if (f->fp == NULL)
            code = 62;
    }
    if (code != 0) {
        if (f->fp != NULL)
            fclose(f->fp);
        f->fp = NULL;
        f->kind = K_DEAD;
    }
    ds_set(code, 0);
}

/* Zusaetze ",S,W" oder ",L,"+CHR$(n) vom Namen trennen */
static void split_name(char *s, int *mode, int *type, int *reclen)
{
    char *p;
    int c, dir;

    dir = 0;
    for (p = s; *p && (dir || *p != ','); p++) {
        if (*p == '[')
            dir = 1;
        if (*p == ']')
            dir = 0;
    }
    *mode = 0;
    *type = 0;
    *reclen = 0;
    while (*p == ',') {
        *p++ = 0;
        while (*p == ' ')
            p++;
        c = *p;
        if (IS_LOWER(c))
            c = c - 'a' + 'A';
        if (c == 'R' || c == 'W' || c == 'A')
            *mode = c;
        else if (c == 'S' || c == 'P' || c == 'U')
            *type = c;
        while (*p && *p != ',')
            p++;
        if (c == 'L' && *p == ',') {
            *reclen = p[1] & 0xFF;
            return;
        }
    }
}

void file_open(int lf, int dev, int sa, char *spec)
{
    FREC *f;
    char *name;
    int mode, type, reclen;

    f = new_file(lf, dev, sa);
    if (dev == 0 || dev == 3) {
        f->kind = (dev == 0) ? K_KEY : K_SCREEN;
        f->lf = lf;
        return;
    }
    if (dev == 4 || dev == 5) {
        /* Der Drucker ist eine Datei. Unter VMS kann der logische Name
           CBM$PRINTER auf ein Geraet zeigen. */
        name = getenv("CBM$PRINTER");
        if (name != NULL && strlen(name) < MAX_STRING)
            f->fp = fopen(name, "w");
        else
            f->fp = open_file("CBMPRINT", "w", ".LIS");
        if (f->fp == NULL)
            error(E_NODEVICE);
        f->kind = K_OUT;
        f->lf = lf;
        return;
    }
    if (dev == 7) {
        if (*spec == 0)
            error(E_NONAME);
        if (sa > 1)
            error(E_QUANT);
        out_fresh();            /* das Verbinden kann dauern */
        f->net = net_open(spec, sa == 0);
        if (f->net != NULL) {
            f->kind = K_NET;
            ds_set(0, 0);
        } else {
            ds_say(net_reason());
            io_status = ST_GONE;
        }
        f->lf = lf;
        return;
    }
    if (dev > 15 || dev == 6)
        error(E_NODEVICE);
    if (dev >= 8 && sa == 15) {
        f->kind = K_CMDCH;
        f->lf = lf;
        msg_pos = 0;
        if (*spec)
            ds_command(spec, (int)strlen(spec));
        return;
    }
    name = clean_name(spec);
    split_name(name, &mode, &type, &reclen);
    if (*name == 0)
        error(E_NONAME);
    if (mode == 0)
        mode = (sa == 1 || (dev < 3 && sa == 2)) ? 'W' : 'R';
    open_disk(f, name, mode, type, reclen);
    if (dev < 8 && f->kind == K_DEAD)
        error(mode == 'R' ? E_NOFILE : E_WRITE);
    f->lf = lf;
}

/* DOPEN# und APPEND#: mode = 'R', 'W' oder 'A' */
void file_dopen(int lf, char *name, int mode, int reclen)
{
    FREC *f;

    f = new_file(lf, 8, 2 + (lf & 7));
    open_disk(f, name, mode, 0, reclen);
    f->lf = lf;
}

/* ---- relative Dateien ---- */

static void rel_position(FREC *f, long rec, int byte)
{
    if (byte < 1)
        byte = 1;
    f->rec = rec < 1 ? 1 : rec;
    f->pos = byte - 1;
    if (byte > f->reclen) {
        f->pos = 0;
        ds_set(51, 0);
    } else {
        ds_set(f->rec > f->recs ? 50 : 0, 0);
    }
}

void file_record(int lf, long rec, int byte)
{
    FREC *f;

    f = need_file(lf);
    if (f->kind != K_REL) {
        ds_set(f->kind == K_DEAD ? 70 : 64, 0);
        return;
    }
    rel_position(f, rec, byte);
}

/* "P"-Befehl: die Datei steht ueber ihre Sekundaeradresse fest */
void file_position(int sa, long rec, int byte)
{
    int i;

    for (i = 0; i < MAX_FILES; i++)
        if (files[i].lf != 0 && files[i].kind == K_REL &&
            (files[i].sa & 15) == (sa & 15)) {
            rel_position(&files[i], rec, byte);
            return;
        }
    ds_set(70, 0);
}

static void rel_seek(FREC *f, long rec)
{
    fseek(f->fp, REL_HEAD + (rec - 1) * f->reclen, 0);
}

/* Laufenden Satz in buf holen, 0 = nicht vorhanden */
static int rel_load(FREC *f)
{
    if (f->rec > f->recs)
        return 0;
    if (f->bufrec != f->rec) {
        rel_seek(f, f->rec);
        if (fread((char *)f->buf, 1, f->reclen, f->fp) !=
            (unsigned)f->reclen)
            return 0;
        f->bufrec = f->rec;
        f->last = f->reclen - 1;
        while (f->last > 0 && f->buf[f->last] == 0)
            f->last--;
    }
    return 1;
}

static void rel_write(FREC *f, UCH *data, int len)
{
    static UCH empty[MAX_REC];
    int code;

    code = 0;
    if (f->rec > f->recs) {     /* leere Saetze: CHR$(255) am Anfang */
        empty[0] = 255;
        rel_seek(f, f->recs + 1);
        while (f->recs < f->rec) {
            if (fwrite((char *)empty, 1, f->reclen, f->fp) !=
                (unsigned)f->reclen) {
                ds_set(52, 0);
                return;
            }
            f->recs++;
        }
    }
    if (!rel_load(f)) {
        ds_set(25, 0);
        return;
    }
    if (len > f->reclen - f->pos) {
        len = f->reclen - f->pos;
        code = 51;
    }
    memcpy((char *)f->buf + f->pos, (char *)data, len);
    memset((char *)f->buf + f->pos + len, 0, f->reclen - f->pos - len);
    rel_seek(f, f->rec);
    if (fwrite((char *)f->buf, 1, f->reclen, f->fp) !=
        (unsigned)f->reclen ||
        fflush(f->fp) != 0)
        code = 25;
    f->bufrec = 0;
    f->rec++;
    f->pos = 0;
    ds_set(code, 0);
}

static int rel_char(FREC *f)
{
    int c;

    if (!rel_load(f)) {
        ds_set(50, 0);
        io_status = 66;
        return -1;
    }
    c = f->buf[f->pos];
    if (f->pos >= f->last) {    /* Satzende */
        io_status = 64;
        f->rec++;
        f->pos = 0;
    } else {
        f->pos++;
    }
    return c;
}

/* ---- Verbindung zu einem anderen Programm ---- */

/* Alles abschicken; wartet, bis jemand da ist und Platz hat */
static void net_write(FREC *f, UCH *data, int len)
{
    int k;

    while (len > 0) {
        net_arm();
        net_poll(f->net);
        if (net_state(f->net) == NET_GONE) {
            io_status = ST_GONE;
            return;
        }
        k = net_put(f->net, data, len);
        data += k;
        len -= k;
        if (k > 0)
            continue;
        if (brk_flag)
            return;
        out_tick();
        net_tick();
        net_pause(net_state(f->net) == NET_WAIT ? 100 : 20);
    }
}

/* Ein Zeichen, ohne zu warten */
static int net_char(FREC *f)
{
    int c;

    net_poll(f->net);
    if (net_count(f->net) > 0) {
        c = net_look(f->net, 0);
        net_drop(f->net, 1);
        return c;
    }
    switch (net_state(f->net)) {
    case NET_GONE: io_status = ST_GONE; break;
    case NET_LINK: io_status = ST_NOREAD; break;
    default:       io_status = ST_NOREAD | ST_NOWRITE; break;
    }
    return -1;
}

/* Bis zum CR lesen und darauf warten. Bei CTRL/C bleibt der Anfang der
   Zeile liegen, CONT liest sie noch einmal. */
static void net_line(FREC *f, char *buf)
{
    int i, n;

    out_fresh();
    i = 0;
    for (;;) {
        net_arm();
        net_poll(f->net);
        n = net_count(f->net);
        while (i < n && net_look(f->net, i) != 13)
            i++;
        if (i >= LINE_SIZE) {
            net_drop(f->net, i);
            error(E_STRLONG);
        }
        if (i < n || net_state(f->net) == NET_GONE)
            break;
        if (brk_flag) {
            buf[0] = 0;
            return;
        }
        out_tick();
        net_tick();
        net_pause(100);
    }
    for (n = 0; n < i; n++)
        buf[n] = (char)net_look(f->net, n);
    buf[i] = 0;
    if (i < net_count(f->net))
        net_drop(f->net, i + 1);
    else {
        net_drop(f->net, i);
        io_status = i > 0 ? 64 : ST_GONE;
    }
}

/* ---- Ausgabe: zwischen file_out und file_out_end geht PRINT in die
   Datei. Wie beim Original endet damit auch ein CMD. ---- */

void file_out(int lf)
{
    FREC *f;

    cmd_end();
    f = need_file(lf);
    if (f->kind == K_KEY || f->kind == K_IN)
        error(E_NOTOUTPUT);
    io_status = 0;
    if (f->kind == K_SCREEN)
        return;
    out_rec = f;
    if (f->kind == K_OUT)
        (void)out_redirect(f->fp, f->col);
    else
        out_capture(capture, LINE_SIZE - 1);
}

void file_out_end(void)
{
    FREC *f;
    int len;

    f = out_rec;
    out_rec = NULL;
    if (f == NULL)
        return;
    if (f->kind == K_OUT) {
        f->col = out_redirect((FILE *)NULL, 0);
        return;
    }
    len = out_capture((UCH *)NULL, 0);
    if (f->kind == K_NET) {
        net_write(f, capture, len);
    } else if (f->kind == K_DEAD && f->dev == 7) {
        io_status = ST_GONE;
    } else if (f->kind == K_REL) {
        rel_write(f, capture, len);
    } else if (f->kind == K_CMDCH) {
        if (len > 0 && capture[len - 1] == 13)
            len--;
        capture[len] = 0;
        msg_pos = 0;
        ds_command((char *)capture, len);
    }
}

/* Nach einem Fehler: alles zurueck auf den Schirm, nichts ausfuehren */
void file_out_abort(void)
{
    if (out_rec != NULL) {
        if (out_rec->kind == K_OUT)
            out_rec->col = out_redirect((FILE *)NULL, 0);
        else
            (void)out_capture((UCH *)NULL, 0);
    }
    out_rec = NULL;
    cmd_end();
}

/* ---- Eingabe ---- */

static FREC *input_file(int lf)
{
    FREC *f;

    cmd_end();
    f = need_file(lf);
    if (f->kind == K_SCREEN || f->kind == K_OUT)
        error(E_NOTINPUT);
    io_status = 0;
    return f;
}

/* Meldung der Floppy; wer sie ganz abholt, setzt sie auf OK zurueck */
static int msg_char(void)
{
    if (msg_pos == 0)
        ds_message(msg);
    if (msg[msg_pos] != 0)
        return msg[msg_pos++] & 0xFF;
    msg_pos = 0;
    ds_set(0, 0);
    io_status = 64;
    return 13;
}

/* Ein Zeichen lesen, -1 = keines */
int file_char(int lf)
{
    FREC *f;
    int c, next;

    f = input_file(lf);
    switch (f->kind) {
    case K_KEY:
        out_get();
        c = get_key();
        if (c == -2)
            io_status = 66;
        return c < 0 ? -1 : c;
    case K_REL:
        return rel_char(f);
    case K_CMDCH:
        return msg_char();
    case K_NET:
        return net_char(f);
    case K_DEAD:
        io_status = f->dev == 7 ? ST_GONE : 66;
        return -1;
    }
    c = getc(f->fp);
    if (c == EOF) {
        io_status = 66;
        return -1;
    }
    next = getc(f->fp);
    if (next == EOF)
        io_status = 64;
    else
        ungetc(next, f->fp);
    return c == '\n' ? 13 : c;
}

/* Einen Satz lesen, buf hat LINE_SIZE Byte */
void file_line(int lf, char *buf)
{
    FREC *f;
    int n, c;

    f = input_file(lf);
    if (f->kind == K_KEY) {
        out_flush();
        n = read_line(stdin, buf);
        out_home();
        if (n == -2)
            error(E_STRLONG);
        if (n == -1)
            io_status = 66;
        return;
    }
    if (f->kind == K_NET) {
        net_line(f, buf);
        return;
    }
    n = 0;
    for (;;) {
        c = file_char(lf);
        if (c < 0 || c == 13)
            break;
        if (n >= LINE_SIZE - 1)
            error(E_STRLONG);
        buf[n++] = (char)c;
        if (io_status != 0)
            break;
    }
    buf[n] = 0;
}
$$ENDE$$
$ WRITE SYS$OUTPUT "BASNET.C"
$ CREATE BASNET.C
$ DECK/DOLLARS="$$ENDE$$"
/*
 * BASNET.C - Geraet 7: Verbindung zwischen zwei BASIC-Programmen
 *
 * Auf einem Knoten hat jede Seite eine temporaere Mailbox und schreibt in
 * die der anderen, das braucht nur TMPMBX. Wer unter einem Namen wartet,
 * ist an der Nachrichtengroesse seiner Mailbox zu finden, sie haengt vom
 * Namen ab. Unter Unix, fuer Tests, stehen dort Sockets.
 *
 * Auf einem anderen Knoten startet DECnet ueber TASK=CBMNET den dortigen
 * Interpreter als Vermittler (CBMBASIC /NET, siehe net_serve). Er meldet
 * sich vor Ort an und reicht die Nachrichten durch. Das braucht NETMBX.
 *
 * Erstes Zeichen jeder Nachricht:
 *   H Mailbox Name   Anmeldung        J Name   dasselbe an den Vermittler
 *   Y angenommen     N abgelehnt, dahinter evtl. der Grund
 *   D Daten          B Ende: der Absender hat geschlossen
 * Ueber DECnet legt auf, wer das B liest; der Absender wartet darauf, sonst
 * gingen seine letzten Daten verloren.
 */
#include "bas.h"
#ifdef ON_VMS
#include <iodef.h>
#include <descrip.h>
#include <dvidef.h>
#else
#include <sys/types.h>
#endif

#define MSG_MAX   200           /* laengste Nachricht mit Kennzeichen */
#define RING      4096          /* empfangen, noch nicht gelesen */
#define SLOTS     8             /* Nachrichten unterwegs ueber DECnet */
#define JOIN_SIZE 799           /* Nachrichtengroesse beim Anmelden */
#define WAIT_SIZE 800           /* beim Warten: von hier an 900 Werte */
#define MAX_FOUND 8
#define JOIN_MS   10000L        /* so lange auf Antwort warten */
#define CLOSE_MS  5000L
#define SERVE_MS  900000L

#define IOSB volatile unsigned short

struct net_s {
    int used;
    int state;                  /* NET_... */
    int remote;                 /* 1 = ueber DECnet */
    int size;
    char name[NET_NAME + 1];
    char box[24];               /* eigene Mailbox */
    int in, out;                /* Kanaele, 0 = keiner */
    unsigned int peer;          /* Prozess auf der anderen Seite */
    int ending;                 /* 1 = Leseauftrag gescheitert */
    int missing;                /* so oft fehlte die Gegenseite */
    long checked;               /* io_ms der letzten Pruefung */
    char reason[NET_NAME + 30];
    int head, len;
    UCH ring[RING];
    int pending;                /* 1 = Leseauftrag laeuft */
    IOSB iosb[4];
    char buf[MSG_MAX + 1];
    IOSB oiosb[SLOTS][4];
    char obuf[SLOTS][MSG_MAX];
};

static NET *pool[MAX_NETS];
static int active = 0;          /* so viele Eintraege sind belegt */
static char why[80];            /* Grund des letzten Fehlschlags */

/* ---- Betriebssystem ---- */

#ifdef ON_VMS
extern int sys$assign();
extern int sys$cantim();
extern int sys$clref();
extern int sys$crembx();
extern int sys$dassgn();
extern int sys$device_scan();
extern int sys$getdviw();
extern int sys$getmsg();
extern int sys$qio();
extern int sys$qiow();
extern int sys$setimr();
extern int sys$setrwm();
extern int sys$wflor();

#define FLAG_IO   10            /* Ereignisflags */
#define FLAG_TIME 11
#define TIMER_ID  77
#define QUOTA     2000          /* so viele Bytes fasst die Mailbox */

static void set_desc(struct dsc$descriptor_s *d, char *text, int len)
{
    d->dsc$w_length = len;
    d->dsc$b_dtype = DSC$K_DTYPE_T;
    d->dsc$b_class = DSC$K_CLASS_S;
    d->dsc$a_pointer = text;
}

static void vms_reason(int status)
{
    struct dsc$descriptor_s d;
    unsigned short len;

    len = 0;
    set_desc(&d, why, 60);
    (void)sys$getmsg(status, &len, &d, 1, 0);
    why[len] = 0;
}

/* Eine Zahl ueber ein Geraet, -1 = nicht zu haben */
static int device_info(int chan, char *name, int code)
{
    struct { unsigned short len, code; int *buf, *ret; int end; } item;
    struct dsc$descriptor_s dev;
    unsigned short iosb[4];
    int value, status;

    value = 0;
    item.len = 4;
    item.code = code;
    item.buf = &value;
    item.ret = 0;
    item.end = 0;
    if (name != NULL) {
        set_desc(&dev, name, strlen(name));
        status = sys$getdviw(0, 0, &dev, &item, iosb, 0, 0, 0);
    } else {
        status = sys$getdviw(0, chan, 0, &item, iosb, 0, 0, 0);
    }
    return (status & 1) && (iosb[0] & 1) ? value : -1;
}

/* Leseauftrag stellen; fertig ist er, wenn iosb[0] nicht mehr 0 ist */
static void read_start(NET *n)
{
    n->iosb[0] = 0;
    n->pending = (sys$qio(FLAG_IO, n->in, IO$_READVBLK, n->iosb, 0, 0,
                          n->buf, MSG_MAX, 0, 0, 0, 0) & 1);
    if (!n->pending)
        n->ending = 1;
}

/* Laenge der naechsten Nachricht in buf, -1 = keine. Danach read_start */
static int read_done(NET *n, unsigned int *sender)
{
    if (!n->pending || n->iosb[0] == 0)
        return -1;
    n->pending = 0;
    if (!(n->iosb[0] & 1)) {
        n->ending = 1;
        return -1;
    }
    *sender = n->iosb[2] | (unsigned int)n->iosb[3] << 16;
    return n->iosb[1];
}

static int box_create(NET *n)
{
    unsigned short chan;
    int status;

    /* Schutz 0: jeder darf lesen und schreiben */
    status = sys$crembx(0, &chan, n->size, QUOTA, 0, 0, 0);
    if (!(status & 1)) {
        vms_reason(status);
        return 0;
    }
    n->in = chan;
    sprintf(n->box, "%d", device_info(n->in, NULL, DVI$_UNIT));
    read_start(n);
    return 1;
}

/* Kanal zur Mailbox einer anderen Seite, 0 = nicht (mehr) da */
static int box_connect(NET *n, char *box, int size)
{
    struct dsc$descriptor_s dev;
    unsigned short chan;
    char name[32];

    sprintf(name, "_MBA%d:", atoi(box));
    set_desc(&dev, name, strlen(name));
    chan = 0;
    if (!(sys$assign(&dev, &chan, 0, 0) & 1))
        return 0;
    if (device_info(chan, NULL, DVI$_DEVBUFSIZ) != size) {
        (void)sys$dassgn(chan);
        return 0;
    }
    n->out = chan;
    return 1;
}

static int box_write(NET *n, char *data, int len)
{
    unsigned short iosb[4];
    int status;

    /* Eine volle Mailbox darf das Programm nicht anhalten */
    (void)sys$setrwm(1);
    status = sys$qiow(0, n->out, IO$_WRITEVBLK | IO$M_NOW, iosb, 0, 0,
                      data, len, 0, 0, 0, 0);
    (void)sys$setrwm(0);
    return (status & 1) && (iosb[0] & 1);
}

/* Solange wir sie benutzen, bleibt die Mailbox der anderen Seite
   bestehen, aber dann fehlt ihr Besitzer unter den Benutzern */
static int box_gone(NET *n)
{
    return device_info(n->out, NULL, DVI$_REFCNT) < 2;
}

/* Vergeben: das zeigt VMS schon an der Zahl der Benutzer */
static void box_taken(NET *n)
{
    n->checked = io_ms();
}

/* Alle, die mit dieser Nachrichtengroesse noch allein sind */
static int box_list(int size, char list[][24])
{
    static char pattern[] = "*MBA*";
    struct dsc$descriptor_s want, found;
    unsigned int context[2];
    unsigned short len;
    char name[65], *p;
    int k;

    k = 0;
    context[0] = context[1] = 0;
    set_desc(&want, pattern, sizeof(pattern) - 1);
    set_desc(&found, name, 64);
    while (k < MAX_FOUND &&
           (sys$device_scan(&found, &len, &want, 0, context) & 1)) {
        name[len] = 0;
        p = strrchr(name, 'A');
        if (p != NULL && device_info(0, name, DVI$_DEVBUFSIZ) == size &&
            device_info(0, name, DVI$_REFCNT) == 1)
            sprintf(list[k++], "%d", atoi(p + 1));
    }
    return k;
}

static void hang_up(int chan)
{
    (void)sys$dassgn(chan);     /* bricht auch laufende Auftraege ab */
}

/* DECnet: name = Knoten"Benutzer Passwort"::"TASK=..." oder SYS$NET */
static int link_open(NET *n, char *name)
{
    struct dsc$descriptor_s d;
    unsigned short chan;
    int i, status;

    set_desc(&d, name, strlen(name));
    status = sys$assign(&d, &chan, 0, 0);
    if (!(status & 1)) {
        vms_reason(status);
        return 0;
    }
    n->in = n->out = chan;
    for (i = 0; i < SLOTS; i++)
        n->oiosb[i][0] = 1;
    read_start(n);
    return 1;
}

static int link_write(NET *n, char *data, int len)
{
    int i;

    for (i = 0; i < SLOTS; i++)
        if (n->oiosb[i][0] != 0 && !(n->oiosb[i][0] & 1))
            n->ending = 1;      /* eine fruehere ging verloren */
    for (i = 0; i < SLOTS && n->oiosb[i][0] == 0; i++)
        ;
    if (n->ending || i == SLOTS)
        return 0;
    memcpy(n->obuf[i], data, len);
    n->oiosb[i][0] = 0;
    if (sys$qio(FLAG_IO, n->out, IO$_WRITEVBLK, n->oiosb[i], 0, 0,
                n->obuf[i], len, 0, 0, 0, 0) & 1)
        return 1;
    n->oiosb[i][0] = 1;
    n->ending = 1;
    return 0;
}

/* Warten, bis etwas ankommt, hoechstens ms Millisekunden */
void net_pause(int ms)
{
    int delta[2];

    delta[0] = -10000 * ms;
    delta[1] = -1;
    if (sys$setimr(FLAG_TIME, delta, 0, TIMER_ID, 0) & 1)
        (void)sys$wflor(FLAG_IO, 1 << FLAG_IO | 1 << FLAG_TIME);
    (void)sys$cantim(TIMER_ID, 0);
}

/* Vor dem Nachsehen aufrufen: was danach ankommt, beendet net_pause */
void net_arm(void)
{
    (void)sys$clref(FLAG_IO);
}
#else
#include <sys/socket.h>
#include <sys/un.h>
#include <sys/time.h>
#include <sys/select.h>
#include <dirent.h>
#include <errno.h>
#include <signal.h>
extern int close(int fd);
extern int dup2(int a, int b);
extern int execl(const char *path, const char *arg, ...);
extern int fork(void);
extern int getpid(void);
extern int unlink(const char *path);
extern void _exit(int status);

/* Kanal = Dateinummer + 1 */

static void set_name(struct sockaddr_un *a, int size, char *box)
{
    memset((char *)a, 0, sizeof(*a));
    a->sun_family = AF_UNIX;
    sprintf(a->sun_path, "/tmp/cbmnet%d.%s", size, box);
}

static void read_start(NET *n)
{
    n->pending = 1;
}

static int read_done(NET *n, unsigned int *sender)
{
    int k;

    *sender = 0;
    if (!n->pending)
        return -1;
    k = (int)recv(n->in - 1, n->buf, MSG_MAX, MSG_DONTWAIT);
    if (k == 0 || (k < 0 && errno != EAGAIN)) {
        n->ending = 1;
        return -1;
    }
    if (k > 0)
        n->pending = 0;
    return k;
}

static int box_create(NET *n)
{
    static int count = 0;
    struct sockaddr_un a;

    sprintf(n->box, "%d.%d", getpid(), ++count);
    set_name(&a, n->size, n->box);
    unlink(a.sun_path);
    n->in = socket(AF_UNIX, SOCK_DGRAM, 0) + 1;
    if (n->in > 0 &&
        bind(n->in - 1, (struct sockaddr *)&a, sizeof(a)) == 0) {
        read_start(n);
        return 1;
    }
    strcpy(why, "NO SOCKET");
    return 0;
}

static int box_connect(NET *n, char *box, int size)
{
    struct sockaddr_un a;
    int fd;

    set_name(&a, size, box);
    fd = socket(AF_UNIX, SOCK_DGRAM, 0);
    if (fd < 0)
        return 0;
    if (connect(fd, (struct sockaddr *)&a, sizeof(a)) != 0) {
        close(fd);
        return 0;
    }
    n->out = fd + 1;
    return 1;
}

static int box_write(NET *n, char *data, int len)
{
    return send(n->out - 1, data, len, MSG_DONTWAIT | MSG_NOSIGNAL) >= 0;
}

static int box_gone(NET *n)
{
    return !box_write(n, "K", 1) && errno != EAGAIN;
}

static void box_taken(NET *n)
{
    struct sockaddr_un a;

    n->checked = io_ms();
    if (n->box[0] == 0)
        return;
    set_name(&a, n->size, n->box);
    unlink(a.sun_path);
}

static int box_list(int size, char list[][24])
{
    char prefix[20];
    struct dirent *e;
    DIR *d;
    int k;

    k = 0;
    sprintf(prefix, "cbmnet%d.", size);
    d = opendir("/tmp");
    while (d != NULL && k < MAX_FOUND && (e = readdir(d)) != NULL)
        if (strncmp(e->d_name, prefix, strlen(prefix)) == 0)
            sprintf(list[k++], "%.23s", e->d_name + strlen(prefix));
    if (d != NULL)
        closedir(d);
    return k;
}

static void hang_up(int chan)
{
    close(chan - 1);
}

/* Fuer Tests laeuft der Vermittler auf demselben Rechner. Den Knoten
   NOWHR gibt es nicht, und das Passwort muss PASS heissen. */
static int link_open(NET *n, char *name)
{
    char *p;
    int pair[2];

    if (strcmp(name, "SYS$NET") == 0) {
        n->in = n->out = 4;
        read_start(n);
        return 1;
    }
    p = strchr(name, ' ');
    if (strncmp(name, "NOWHR", 5) == 0 ||
        (p != NULL && strncmp(p, " PASS\"", 6) != 0)) {
        strcpy(why, "login information invalid at remote node");
        return 0;
    }
    if (socketpair(AF_UNIX, SOCK_SEQPACKET, 0, pair) != 0)
        return 0;
    signal(SIGCHLD, SIG_IGN);
    fflush(stdout);
    if (fork() == 0) {
        close(pair[0]);
        dup2(pair[1], 3);
        for (pair[0] = 4; pair[0] < 64; pair[0]++)
            close(pair[0]);
        execl("/proc/self/exe", "cbmbasic", "/NET", (char *)NULL);
        _exit(1);
    }
    close(pair[1]);
    n->in = n->out = pair[0] + 1;
    read_start(n);
    return 1;
}

static int link_write(NET *n, char *data, int len)
{
    return box_write(n, data, len);
}

void net_pause(int ms)
{
    struct timeval t;
    fd_set f;
    int i, top;

    FD_ZERO(&f);
    top = 0;
    for (i = 0; i < MAX_NETS; i++)
        if (pool[i] != NULL && pool[i]->used && pool[i]->pending &&
            !pool[i]->ending) {
            FD_SET(pool[i]->in - 1, &f);
            if (pool[i]->in > top)
                top = pool[i]->in;
        }
    t.tv_sec = 0;
    t.tv_usec = ms * 1000L;
    (void)select(top, &f, (fd_set *)NULL, (fd_set *)NULL, &t);
}

void net_arm(void)
{
}
#endif

/* ---- ab hier auf jedem System gleich ---- */

static int put_msg(NET *n, char *data, int len)
{
    return n->remote ? link_write(n, data, len) : box_write(n, data, len);
}

static NET *net_new(char *name)
{
    NET *n;
    int i;

    for (i = 0; i < MAX_NETS; i++)
        if (pool[i] == NULL || !pool[i]->used)
            break;
    if (i == MAX_NETS)
        return NULL;
    /* Der Speicher bleibt belegt: VMS koennte noch hineinschreiben */
    if (pool[i] == NULL)
        pool[i] = (NET *)malloc(sizeof(NET));
    n = pool[i];
    if (n == NULL)
        return NULL;
    memset((char *)n, 0, sizeof(NET));
    n->used = 1;
    active++;
    strcpy(n->name, name);
    return n;
}

static void drop_channels(NET *n)
{
    if (n->in != 0 && !n->remote)
        box_taken(n);
    if (n->out != 0 && n->out != n->in)
        hang_up(n->out);
    if (n->in != 0)
        hang_up(n->in);
    n->in = n->out = 0;
    n->pending = 0;
}

static void net_free(NET *n)
{
    drop_channels(n);
    n->used = 0;
    active--;
}

/* Anmeldung "Mailbox Name" bei einem, der wartet oder schon hat */
static void hello(NET *n, char *text, unsigned int sender)
{
    char *p;
    int old, fits;

    p = strchr(text, ' ');
    if (p == NULL)
        return;
    *p++ = 0;
    fits = n->state == NET_WAIT && strcmp(p, n->name) == 0;
    old = n->out;
    if (!box_connect(n, text, JOIN_SIZE))
        return;
    if (fits && box_write(n, "Y", 1)) {
        n->peer = sender;
        n->state = NET_LINK;
        box_taken(n);
        return;
    }
    if (!fits)
        (void)box_write(n, "N", 1);
    hang_up(n->out);
    n->out = old;
}

static void take(NET *n, int len, unsigned int sender)
{
    int c, i;

    c = n->buf[0];
    n->buf[len] = 0;
    if (c == 'H' && !n->remote) {
        hello(n, n->buf + 1, sender);
    } else if (c == 'J' && n->remote && n->state == NET_JOIN) {
        strncpy(n->reason, n->buf + 1, NET_NAME);
        n->state = NET_ASKED;
    } else if (n->state == NET_JOIN) {
        if (c == 'Y') {
            n->peer = sender;
            n->state = NET_LINK;
            if (!n->remote)
                box_taken(n);
        } else if (c == 'N') {
            strncpy(n->reason, n->buf + 1, sizeof(n->reason) - 1);
            n->state = NET_GONE;
        }
    } else if (n->state == NET_LINK &&
               (n->remote || sender == n->peer)) {
        if (c == 'B') {
            n->state = NET_GONE;
        } else if (c == 'D') {
            for (i = 1; i < len; i++) {
                n->ring[(n->head + n->len) % RING] = (UCH)n->buf[i];
                n->len++;
            }
        }
    }
}

/* Alles abholen, was da ist und in den Ring passt. Wartet nie */
void net_poll(NET *n)
{
    unsigned int sender;
    int len;
    long now;

    if (n->in == 0)
        return;
    while (n->state != NET_GONE && RING - n->len >= MSG_MAX) {
        len = read_done(n, &sender);
        if (len < 0) {
            if (n->ending)
                n->state = NET_GONE;
            break;
        }
        if (len > 0)
            take(n, len, sender);
        if (n->state != NET_GONE)
            read_start(n);
    }
    if (n->state == NET_GONE) {
        drop_channels(n);
        return;
    }
    if (n->remote || n->state != NET_LINK)
        return;
    /* Ist die Gegenseite ohne Abschied verschwunden? Es gilt erst beim
       zweiten Mal und wenn alles gelesen ist, was noch da war. */
    now = io_ms();
    if (now - n->checked >= 1000L) {
        n->checked = now;
        n->missing = box_gone(n) ? n->missing + 1 : 0;
        if (n->missing >= 2 && RING - n->len >= MSG_MAX)
            n->state = NET_GONE;
    }
}

/* Hin und wieder aufrufen: nimmt Anmeldungen an und lehnt ab, wer zu
   spaet kommt */
void net_tick(void)
{
    int i;

    if (active == 0)
        return;
    for (i = 0; i < MAX_NETS; i++)
        if (pool[i] != NULL && pool[i]->used)
            net_poll(pool[i]);
}

static int name_size(char *s)
{
    long h;

    for (h = 0; *s; s++)
        h = (h * 31 + (*s & 0xFF)) % 9001;
    return WAIT_SIZE + (int)(h % 900);
}

/* Auf Antwort warten. 1 = verbunden */
static int wait_reply(NET *n, long ms)
{
    long end;

    end = io_ms() + ms;
    for (;;) {
        net_arm();
        net_tick();             /* evtl. wartet dieses Programm selbst */
        net_poll(n);
        if (n->state != NET_JOIN)
            return n->state == NET_LINK;
        if (brk_flag || io_ms() >= end)
            return 0;
        net_pause(100);
    }
}

static NET *join_here(char *name)
{
    static char list[MAX_FOUND][24];
    char text[NET_NAME + 30];
    NET *n;
    int i, count;

    strcpy(why, "NOBODY OFFERS THIS NAME");
    count = box_list(name_size(name), list);
    for (i = 0; i < count && !brk_flag; i++) {
        n = net_new(name);
        if (n == NULL)
            return NULL;
        n->size = JOIN_SIZE;
        n->state = NET_JOIN;
        if (box_create(n) && box_connect(n, list[i], name_size(name))) {
            sprintf(text, "H%s %s", n->box, name);
            if (box_write(n, text, (int)strlen(text))) {
                if (wait_reply(n, JOIN_MS))
                    return n;
                if (n->state == NET_JOIN)
                    strcpy(why, "NO ANSWER");
            }
        }
        net_free(n);
    }
    return NULL;
}

/* where = Knoten, Knoten Benutzer Passwort oder Knoten"Benutzer Passwort" */
static NET *join_there(char *where, char *name)
{
    char part[3][33], text[160], *p;
    NET *n;
    int i, k, c;

    p = where;
    for (i = 0; i < 3; i++) {
        while (*p == ' ' || *p == '"')
            p++;
        for (k = 0; (c = *p & 0xFF) != 0 && c != ' ' && c != '"'; p++) {
            if (k == 32 || c < ' ' || c > 126)
                break;
            part[i][k++] = (char)(IS_LOWER(c) ? c - 'a' + 'A' : c);
        }
        part[i][k] = 0;
    }
    while (*p == ' ' || *p == '"')
        p++;
    if (*p || part[0][0] == 0) {
        strcpy(why, "INVALID NODE OR USER");
        return NULL;
    }
    n = net_new(name);
    if (n == NULL)
        return NULL;
    n->remote = 1;
    n->state = NET_JOIN;
    if (part[1][0])
        sprintf(text, "%s\"%s %s\"::\"TASK=CBMNET\"", part[0], part[1],
                part[2]);
    else
        sprintf(text, "%s::\"TASK=CBMNET\"", part[0]);
    if (link_open(n, text)) {
        sprintf(text, "J%s", name);
        if (link_write(n, text, (int)strlen(text)) &&
            wait_reply(n, 3 * JOIN_MS))
            return n;
        strcpy(why, n->reason[0] ? n->reason :
               n->state == NET_JOIN ? "NO ANSWER" :
               "CBMNET.COM DOES NOT RUN THERE");
    }
    net_free(n);
    return NULL;
}

/* spec = [Knoten::]Name. offer = 1: unter dem Namen warten, 0: sich dort
   anmelden. NULL = Fehlschlag, Grund in net_reason */
NET *net_open(char *spec, int offer)
{
    char name[NET_NAME + 1], *p, *s;
    NET *n;
    int k, c;

    why[0] = 0;
    s = spec;
    for (p = spec; *p; p++)
        if (p[0] == ':' && p[1] == ':')
            s = p + 2;
    p = s;
    while (*p == ' ')
        p++;
    for (k = 0; (c = *p & 0xFF) != 0 && k < NET_NAME; p++)
        name[k++] = (char)(IS_LOWER(c) ? c - 'a' + 'A' : c);
    while (k > 0 && name[k - 1] == ' ')
        k--;
    name[k] = 0;
    if (k == 0 || *p) {
        strcpy(why, "INVALID NAME");
        return NULL;
    }
    if (s != spec) {
        if (offer) {
            strcpy(why, "NO NODE ALLOWED HERE");
            return NULL;
        }
        s[-2] = 0;
        return join_there(spec, name);
    }
    if (!offer)
        return join_here(name);
    n = net_new(name);
    if (n == NULL)
        return NULL;
    n->size = name_size(name);
    if (!box_create(n)) {
        net_free(n);
        return NULL;
    }
    n->state = NET_WAIT;
    return n;
}

char *net_reason(void)
{
    return why;
}

int net_state(NET *n)
{
    return n->state;
}

int net_count(NET *n)
{
    return n->len;
}

/* Byte an Stelle i des Empfangenen, ohne es abzuholen */
int net_look(NET *n, int i)
{
    return n->ring[(n->head + i) % RING];
}

void net_drop(NET *n, int count)
{
    n->head = (n->head + count) % RING;
    n->len -= count;
}

/* Liefert, wie viele Bytes angenommen wurden, 0 = gerade kein Platz */
int net_put(NET *n, UCH *data, int len)
{
    char text[MSG_MAX];

    if (n->state != NET_LINK)
        return 0;
    if (len > MSG_MAX - 1)
        len = MSG_MAX - 1;
    text[0] = 'D';
    memcpy(text + 1, (char *)data, len);
    return put_msg(n, text, len + 1) ? len : 0;
}

void net_close(NET *n)
{
    long end;
    int said;

    if (n->state == NET_LINK) {
        end = io_ms() + CLOSE_MS;
        said = put_msg(n, "B", 1);
        /* Ueber DECnet legt die Gegenseite auf. Was sie noch schickt,
           will niemand mehr haben. */
        while (n->remote && n->state == NET_LINK && io_ms() < end) {
            net_arm();
            if (!said)
                said = put_msg(n, "B", 1);
            n->len = 0;
            net_poll(n);
            if (n->state == NET_LINK)
                net_pause(said ? 100 : 20);
        }
    }
    n->state = NET_GONE;
    net_free(n);
}

void net_end(void)
{
    int i;

    for (i = 0; i < MAX_NETS; i++)
        if (pool[i] != NULL && pool[i]->used)
            net_close(pool[i]);
}

/* ---- Vermittler: CBMBASIC /NET, von DECnet gestartet ---- */

/* Von a nach b weiterreichen, was geht */
static int pass_on(NET *a, NET *b)
{
    UCH data[MSG_MAX];
    int i, k;

    k = net_count(a);
    if (k > MSG_MAX - 1)
        k = MSG_MAX - 1;
    if (k == 0)
        return 0;
    for (i = 0; i < k; i++)
        data[i] = (UCH)net_look(a, i);
    k = net_put(b, data, k);
    net_drop(a, k);
    return k;
}

void net_serve(void)
{
    NET *far, *near;
    char text[MSG_MAX];
    long end;
    int moved;

    far = net_new("");
    if (far == NULL)
        return;
    far->remote = 1;
    far->state = NET_JOIN;
    if (!link_open(far, "SYS$NET"))
        return;
    (void)wait_reply(far, JOIN_MS);
    if (far->state != NET_ASKED)
        return;
    strcpy(text, far->reason);
    near = net_open(text, 0);
    far->state = NET_LINK;
    if (near == NULL) {
        sprintf(text, "N%s", why);
        (void)put_msg(far, text, (int)strlen(text));
    } else {
        (void)put_msg(far, "Y", 1);
        for (;;) {
            net_arm();
            net_poll(far);
            net_poll(near);
            moved = pass_on(far, near) + pass_on(near, far);
            if (far->state == NET_GONE &&
                (far->len == 0 || near->state == NET_GONE))
                break;
            if (near->state == NET_GONE && near->len == 0)
                break;
            if (moved == 0)
                net_pause(far->len + near->len > 0 ? 20 : 100);
        }
        net_close(near);
        while (far->state == NET_LINK && !put_msg(far, "B", 1)) {
            far->len = 0;
            net_poll(far);
            net_pause(20);
        }
    }
    /* Der Gast legt auf, wenn er das gelesen hat */
    end = io_ms() + SERVE_MS;
    while (far->state == NET_LINK && io_ms() < end) {
        net_arm();
        far->len = 0;
        net_poll(far);
        net_pause(100);
    }
}
$$ENDE$$
$ WRITE SYS$OUTPUT "BASMEM.C"
$ CREATE BASMEM.C
$ DECK/DOLLARS="$$ENDE$$"
/*
 * BASMEM.C - PEEK, POKE, WAIT: nachgebildeter Speicher eines CBM 8032
 *
 * Der Schirmspeicher ab 32768 laeuft bei jeder Ausgabe mit. Das Terminal
 * bleibt unberuehrt, bis das erste Mal in den Schirmspeicher geschrieben
 * wird. Dann wird der Schirm einmal neu gezeichnet (live = 1), und ab da
 * stehen Terminal und Schirmspeicher Zeile fuer Zeile uebereinander.
 */
#include "bas.h"

#define SCREEN  32768L
#define COLS    80
#define CELLS   2000            /* 25 Zeilen zu 80 Zeichen */
#define ROM     36864L          /* ab hier kein RAM mehr   */
#define PROG    1025L

static UCH mem[65536];

/* Was PRINT an die Stelle geschrieben hat, 0 = per POKE entstanden */
static UCH shown[CELLS];

static int row = 0;             /* Cursor des CBM */
static int col = 0;
static int rvs = 0;
static int rows = 25;           /* sichtbare Zeilen */

static int live = 0;
static volatile int lost = 0;
static int region = 0;          /* Rollbereich ist gesetzt */
static int t_row = -1;          /* Cursor des Terminals, -1 = unbekannt */
static int t_col = 0;
static int t_rvs = 0;

/* Zeileneditor: 1 = Zeile setzt die Zeile darueber fort. Der CBM 8032
   kennt nur Zeilen zu 80 Zeichen, hier duerfen sie laenger sein. */
static UCH linked[25];
static int wrapped = 0;         /* gerade in diese Zeile umgebrochen */
static int editing = 0;
static int mark_row = 0;        /* hier begann die Eingabe */
static int mark_col = 0;

static int stale = 1;           /* Programmtext im Speicher veraltet */
static long prog_end = PROG + 2;
static int blank_phase = 0;

/* Grafikzeichen 64 bis 127: Ersatz in ASCII oder, mit 128 dazu, im
   Liniensatz des VT100 */
static UCH graph[64] = {
    'q'+128, '*',     'x'+128, 'q'+128, 'p'+128, 'o'+128, 'r'+128, 'x'+128,
    'x'+128, 'k'+128, 'm'+128, 'j'+128, 'm'+128, '\\',    '/',     'l'+128,
    'k'+128, 'O',     's'+128, '*',     'x'+128, 'l'+128, 'X',     'o',
    '*',     'x'+128, '`'+128, 'n'+128, 'a'+128, 'x'+128, '{'+128, '#',
    ' ',     '#',     's'+128, 'o'+128, 's'+128, 'x'+128, 'a'+128, 'x'+128,
    'a'+128, '#',     'x'+128, 't'+128, '.',     'm'+128, 'k'+128, 's'+128,
    'l'+128, 'v'+128, 'w'+128, 'u'+128, 'x'+128, 'x'+128, 'x'+128, 'o'+128,
    'o'+128, 's'+128, 'j'+128, '.',     '\'',    'j'+128, '\'',    '#'
};

void mem_init(int page)
{
    int i;

    memset((char *)mem, 0, sizeof(mem));
    memset((char *)mem + SCREEN, ' ', CELLS);
    memset((char *)shown, 0, sizeof(shown));
    memset((char *)linked, 0, sizeof(linked));
    mem[0] = 0x4C;              /* USR: JMP $C373, ILLEGAL QUANTITY */
    mem[1] = 0x73;
    mem[2] = 0xC3;
    mem[49] = 128;              /* oberstes RAM: 32768 */
    mem[53] = 128;
    mem[213] = COLS - 1;
    mem[225] = 24;
    mem[227] = 9;
    mem[59468L] = 12;
    /* ROM: nur soweit Programme daran die Maschine erkennen */
    for (i = 0xB0; i < 0xE8; i++)
        memset((char *)mem + i * 256L, 0xAA, 256);
    memset((char *)mem + 0xE900L, 0xAA, 0x1700);
    for (i = 0x90; i < 0xB0; i++)       /* leere Sockel */
        memset((char *)mem + i * 256L, i, 256);
    mem[50003L] = 160;          /* BASIC 4 */
    mem[0xFFFCL] = 0x16;
    mem[0xFFFDL] = 0xFD;
    row = 0;
    col = 0;
    rvs = 0;
    stale = 1;
    if (page > 0)
        rows = page < 25 ? page : 25;
}

/* ---- Bildschirm ---- */

static int text_mode(void)
{
    return mem[59468L] & 2;
}

/* ASCII bzw. CBM-Code in Bildschirmcode */
static int screen_code(int c)
{
    if (c >= 192)
        return c - 128;
    if (c >= 160)
        return c - 64;
    if (c >= 96)
        return c - 32;
    return c >= 64 ? c - 64 : c;
}

/* Darstellung einer Stelle, + 128 = Liniensatz (shown ist nie > 127) */
static int glyph(int at)
{
    int c;

    if (shown[at] != 0)
        return shown[at];
    c = mem[SCREEN + at] & 127;
    if (c < 32)
        return c + ((text_mode() && c >= 1 && c <= 26) ? 96 : 64);
    if (c < 64)
        return c;
    if (text_mode() && c >= 65 && c <= 90)
        return c;
    return graph[c - 64];
}

static void t_goto(int r, int c)
{
    char buf[40];

    if (r == t_row && c == t_col)
        return;
    sprintf(buf, "\033[%d;%dH", r + 1, c + 1);
    out_term(buf);
    t_row = r;
    t_col = c;
}

static void t_attr(int on)
{
    if (on != t_rvs)
        out_term(on ? "\033[7m" : "\033[0m");
    t_rvs = on;
}

static void draw(int at)
{
    char buf[12];
    int g;

    g = glyph(at);
    t_goto(at / COLS, at % COLS);
    t_attr(mem[SCREEN + at] > 127);
    if (shown[at] == 0 && g > 127)
        sprintf(buf, "\033(0%c\033(B", g - 128);
    else
        sprintf(buf, "%c", g);
    out_term(buf);
    if (++t_col >= COLS)
        t_row = -1;             /* der Umbruch haengt vom Terminal ab */
}

/* Terminal mit dem Schirmspeicher in Deckung bringen */
static void go_live(void)
{
    char buf[24];
    int at, r, n;

    out_fresh();
    live = 1;
    lost = 0;
    region = 1;
    sprintf(buf, "\033[1;%dr", rows);
    out_term("\033[0m\033[2J");
    out_term(buf);
    t_rvs = 0;
    t_row = -1;
    for (r = 0; r < rows; r++) {
        for (n = COLS; n > 0; n--)
            if (mem[SCREEN + r * COLS + n - 1] != ' ')
                break;
        for (at = r * COLS; n > 0; n--)
            draw(at++);
    }
}

/* Vor Ausgabe und Eingabe: Cursor und Attribut des Terminals richten */
void scr_fix(void)
{
    if (!live)
        return;
    if (lost)
        t_row = -1;
    t_goto(row, col);
    t_attr(rvs);
    if (lost)
        live = 0;               /* beim naechsten POKE neu zeichnen */
    lost = 0;
}

/* Nach CTRL/C hat der Terminaltreiber evtl. selbst etwas geschrieben */
void scr_lost(void)
{
    lost = 1;
}

void scr_end(void)
{
    char buf[24];

    if (region) {
        sprintf(buf, "\033[0m\033[r\033[%d;1H", rows);
        out_term(buf);
    }
    region = 0;
    live = 0;
}

int scr_live(void)
{
    return live;
}

/* Eine Zeile tiefer, am unteren Rand rollt der Schirm. Liefert dann 1 */
static int down(void)
{
    char *m;
    int n;

    if (row < rows - 1) {
        row++;
        return 0;
    }
    m = (char *)mem + SCREEN;
    n = (rows - 1) * COLS;
    memmove(m, m + COLS, n);
    memset(m + n, ' ', COLS);
    memmove((char *)shown, (char *)shown + COLS, n);
    memset((char *)shown + n, 0, COLS);
    memmove((char *)linked, (char *)linked + 1, rows - 1);
    linked[rows - 1] = 0;
    mark_row--;
    return 1;
}

static int blank_row(int r)
{
    int i;

    for (i = 0; i < COLS; i++)
        if (mem[SCREEN + r * COLS + i] != ' ')
            return 0;
    return 1;
}

/* Leere Zeile r einschieben, die unterste geht verloren */
static void open_row(int r)
{
    char *m;
    char buf[24];
    int n;

    m = (char *)mem + SCREEN + r * COLS;
    n = (rows - 1 - r) * COLS;
    memmove(m + COLS, m, n);
    memset(m, ' ', COLS);
    memmove((char *)shown + (r + 1) * COLS, (char *)shown + r * COLS, n);
    memset((char *)shown + r * COLS, 0, COLS);
    memmove((char *)linked + r + 1, (char *)linked + r, rows - 1 - r);
    linked[r] = 0;
    if (mark_row >= r)
        mark_row++;
    if (live) {
        t_attr(0);
        sprintf(buf, "\033[%d;1H\033[L", r + 1);
        out_term(buf);
        t_row = -1;
    }
}

/* Nur im Schirmspeicher, das Terminal hat das Zeichen schon */
void scr_char(int c)
{
    int at;

    if (col == 0 && !wrapped && !editing) {
        linked[row] = 0;        /* hier beginnt eine neue Ausgabe */
        if (row < 24)
            linked[row + 1] = 0;
    }
    wrapped = 0;
    at = row * COLS + col;
    mem[SCREEN + at] = (UCH)(screen_code(c) | (rvs ? 128 : 0));
    shown[at] = (UCH)c;
    t_col++;
    if (++col >= COLS) {
        t_row = -1;
        col = 0;
        if (editing && row < rows - 1 && !linked[row + 1] &&
            !blank_row(row + 1))
            open_row(row + 1);
        if (down() && live)
            out_term("\033D");
        linked[row] = 1;
        if (!editing && row < 24)
            linked[row + 1] = 0;
        wrapped = 1;
    }
}

void scr_newline(void)
{
    col = 0;
    wrapped = 0;
    (void)down();
    t_row = row;
    t_col = 0;
}

/* Eingabezeile, die das Terminal selbst angezeigt hat */
void scr_typed(char *s)
{
    int was;

    was = live;
    live = 0;                   /* nichts davon noch einmal ausgeben */
    for (; *s; s++)
        if ((UCH)*s >= ' ')
            scr_char((UCH)*s);
    live = was;
    scr_newline();
}

/* Steuerzeichen. Solange das Terminal nicht mitlaeuft, gehen die
   einfachen VT100-Folgen hinaus, sonst richtet scr_fix den Cursor. */
void scr_control(int c)
{
    char *esc;
    int at, i;

    esc = NULL;
    wrapped = 0;
    switch (c) {
    case 147:
        memset((char *)mem + SCREEN, ' ', CELLS);
        memset((char *)shown, 0, sizeof(shown));
        memset((char *)linked, 0, sizeof(linked));
        t_attr(0);              /* sonst fuellen manche Terminals revers */
        out_term("\033[2J\033[H");
        t_attr(rvs);
        row = 0;
        col = 0;
        t_row = 0;
        t_col = 0;
        return;
    case 19:
        row = 0;
        col = 0;
        esc = "\033[H";
        break;
    case 17:
        if (down() && live) {
            t_goto(rows - 1, col);
            out_term("\033D");
        }
        esc = "\033[B";
        break;
    case 145:
        if (row > 0)
            row--;
        esc = "\033[A";
        break;
    case 29:
        if (++col >= COLS) {
            col = 0;
            if (down() && live) {
                t_goto(rows - 1, 0);
                out_term("\033D");
            }
        }
        esc = "\033[C";
        break;
    case 157:
        if (col > 0) {
            col--;
        } else if (row > 0) {
            row--;
            col = COLS - 1;
        }
        esc = "\033[D";
        break;
    case 18:
    case 146:
        rvs = (c == 18);
        t_attr(rvs);
        return;
    case 14:
        mem_poke(59468L, 14);
        return;
    case 142:
        mem_poke(59468L, 12);
        return;
    case 20:                    /* DEL: Rest der Zeile nachziehen */
        if (col == 0)
            return;
        col--;
        at = row * COLS + col;
        for (i = col; i < COLS - 1; i++, at++) {
            mem[SCREEN + at] = mem[SCREEN + at + 1];
            shown[at] = shown[at + 1];
        }
        mem[SCREEN + at] = ' ';
        shown[at] = 0;
        if (live) {
            at = row * COLS + col;
            for (i = col; i < COLS; i++)
                draw(at++);
        }
        esc = "\033[D\033[P";
        break;
    }
    if (esc != NULL && !live)
        out_term(esc);
}

/* Text der Cursorzeile ab Spalte from, ohne Leerzeichen am Ende */
int scr_text(int from, char *buf)
{
    int n, at, g;

    n = 0;
    at = row * COLS + from;
    for (; from < COLS; from++, at++) {
        g = glyph(at);
        if (shown[at] == 0 && g > 127)
            g = ' ';
        buf[n++] = (char)g;
    }
    while (n > 0 && buf[n - 1] == ' ')
        n--;
    buf[n] = 0;
    return n;
}

void scr_where(int *r, int *c)
{
    *r = row;
    *c = col;
}

/* ---- Zeileneditor: Eingabe direkt auf dem Schirm ---- */

/* Erste und letzte Zeile der Eingabezeile, in der der Cursor steht */
static int first_row(void)
{
    int r;

    for (r = row; r > 0 && linked[r]; r--)
        ;
    return r;
}

static int last_row(void)
{
    int r;

    for (r = row; r < rows - 1 && linked[r + 1]; r++)
        ;
    return r;
}

void scr_edit(int on)
{
    editing = on;
    if (on) {
        mark_row = row;
        mark_col = col;
        wrapped = 0;
    }
}

/* Zellen from bis to - 1 zeigen */
static void draw_range(int from, int to)
{
    for (; from < to; from++)
        draw(from);
}

/* Stelle hinter dem letzten Zeichen der Eingabezeile */
static int text_end(void)
{
    int at, low;

    low = first_row() * COLS;
    at = (last_row() + 1) * COLS;
    while (at > low && mem[SCREEN + at - 1] == ' ')
        at--;
    return at;
}

/* Taste im Editor. Solange nur am Ende der Zeile getippt wird, bleibt
   das Terminal, wie es ist; sonst laeuft es ab jetzt mit. */
void scr_key(int c)
{
    int at, end, n;

    if (c == 20 && col == 0 && (row == 0 || !linked[row]))
        return;
    if (!live && (c == 17 || c == 29 || c == 145 || c == 157 || c == 19 ||
                  c == 21 || c == 148 || (c == 20 && col == 0) ||
                  (c >= ' ' && c != 146 && c != 147 && col == COLS - 1)))
        go_live();
    if (!live || (c != 20 && c != 21 && c != 148)) {
        out_pchar(c);
        return;
    }
    wrapped = 0;
    end = text_end();
    at = row * COLS + col;
    if (c == 20) {              /* DEL */
        if (--at < end) {
            n = end - at - 1;
            memmove((char *)mem + SCREEN + at,
                    (char *)mem + SCREEN + at + 1, n);
            memmove((char *)shown + at, (char *)shown + at + 1, n);
            mem[SCREEN + end - 1] = ' ';
            shown[end - 1] = 0;
            draw_range(at, end);
        }
        row = at / COLS;
        col = at % COLS;
    } else if (c == 148) {      /* INST */
        if (at >= end)
            return;
        if (end % COLS == 0) {  /* letzte Zeile ist voll */
            n = end / COLS;
            if (n >= rows)
                return;
            if (!blank_row(n))
                open_row(n);
            linked[n] = 1;
        }
        n = end - at;
        memmove((char *)mem + SCREEN + at + 1,
                (char *)mem + SCREEN + at, n);
        memmove((char *)shown + at + 1, (char *)shown + at, n);
        mem[SCREEN + at] = ' ';
        shown[at] = 0;
        draw_range(at, end + 1);
    } else {                    /* CTRL/U: Eingabezeile leeren */
        n = first_row();
        at = n * COLS;
        if (mark_row >= n && mark_row <= last_row())
            at = mark_row * COLS + mark_col;
        row = at / COLS;
        col = at % COLS;
        if (at < end) {
            memset((char *)mem + SCREEN + at, ' ', end - at);
            memset((char *)shown + at, 0, end - at);
            draw_range(at, end);
        }
    }
}

/* RETURN: die ganze Eingabezeile, auf der der Cursor steht. Steht er noch
   auf der Zeile, in der die Eingabe begann, zaehlt der Text davor nicht.
   Liefert die Laenge oder -2, wenn sie nicht in max Zeichen passt. */
int scr_line(char *buf, int max)
{
    int r0, r1, at, end, n, g;

    r0 = first_row();
    r1 = last_row();
    at = r0 * COLS;
    end = text_end();
    if (mark_row >= r0 && mark_row <= r1)
        at = mark_row * COLS + mark_col;
    row = r1;
    wrapped = 0;
    buf[0] = 0;
    /* Der Anfang ist schon oben hinausgerollt */
    if (linked[r0] || end - at >= max)
        return -2;
    n = 0;
    for (; at < end; at++) {
        g = glyph(at);
        if (shown[at] == 0 && g > 127)
            g = ' ';
        buf[n++] = (char)g;
    }
    while (n > 0 && buf[n - 1] == ' ')
        n--;
    buf[n] = 0;
    return n;
}

static void poke_screen(int at, int v)
{
    if (mem[SCREEN + at] == v)
        return;
    mem[SCREEN + at] = (UCH)v;
    shown[at] = 0;
    if (at / COLS < rows && out_is_term()) {
        if (live)
            draw(at);
        else
            go_live();
        out_poked();
    }
}

/* ---- Tastaturpuffer: 158 = Anzahl, ab 623 die Zeichen ---- */

void key_put(int c)
{
    if (mem[158] < 10)
        mem[623 + mem[158]++] = (UCH)c;
}

int key_take(void)
{
    int c, i;

    if (mem[158] == 0)
        return -1;
    c = mem[623];
    mem[158]--;
    for (i = 623; i < 632; i++)
        mem[i] = mem[i + 1];
    return c;
}

int key_count(void)
{
    return mem[158];
}

/* ---- Speicher ---- */

/* Programm so ablegen, wie es im CBM ab 1025 steht */
static void put_program(void)
{
    LINE *l;
    long a, n;

    a = PROG;
    for (l = prog; l != NULL; l = l->next) {
        n = strlen((char *)l->text) + 5;
        if (a + n > SCREEN - 2)
            break;
        mem[a] = (UCH)((a + n) & 255);
        mem[a + 1] = (UCH)((a + n) >> 8);
        mem[a + 2] = (UCH)(l->no & 255);
        mem[a + 3] = (UCH)(l->no >> 8);
        memcpy((char *)mem + a + 4, (char *)l->text, (int)n - 4);
        a += n;
    }
    mem[1024] = 0;
    mem[a] = 0;
    mem[a + 1] = 0;
    prog_end = a + 2;
    stale = 0;
}

void mem_stale(void)
{
    cache_drop();
    stale = 1;
}

/* Vor Maschinenprogrammen: Text und Zeiger an ihren Platz */
void mem_ready(void)
{
    int i;

    if (stale)
        put_program();
    for (i = 40; i < 48; i++)
        mem[i] = (UCH)mem_peek((long)i);
}

static int two(long v, long hi)
{
    return (int)((hi ? v >> 8 : v) & 255);
}

int mem_peek(long a)
{
    long t;

    if (a > 0xFF && a < SCREEN) {
        if (stale && a >= 1024)
            put_program();
        return mem[a];
    }
    if (a > 0xFF) {
        if (a == 59456L) {      /* Bit 5: Strahlruecklauf, wechselt */
            blank_phase = !blank_phase;
            return blank_phase ? 0xDF : 0xFF;
        }
        return mem[a];
    }
    switch ((int)a) {
    case 40: case 41:
        return two(PROG, a & 1);
    case 42: case 43:
        if (stale)
            put_program();
        return two(prog_end, a & 1);
    case 44: case 45: case 46: case 47:
        if (stale)
            put_program();
        t = SCREEN - bytes_free();
        return two(t < prog_end ? prog_end : t, a & 1);
    case 54: case 55:
        return cur == NULL ? 255 : two(cur->no, a & 1);
    case 141:
        return (int)(clock_ticks() / 65536.0);
    case 142: case 143:
        t = (long)clock_ticks();
        return two(t, 143 - a);
    case 150:
        return io_status & 255;
    case 151:
        return key_down();
    case 158:
        key_poll();
        return mem[158];
    case 159:
        return rvs;
    case 196: case 197:
        return two(SCREEN + row * COLS, a & 1);
    case 198:
        return col;
    case 216:
        return row;
    }
    return mem[a];
}

void mem_poke(long a, int v)
{
    double t;
    int i, old;

    if (a >= SCREEN && a < SCREEN + CELLS) {
        poke_screen((int)(a - SCREEN), v);
        return;
    }
    if (a >= ROM && (a < 0xE800L || a > 0xE8FFL))
        return;                 /* ROM */
    old = mem[a];
    switch (a) {
    case 141: case 142: case 143:
        t = clock_ticks();
        mem[141] = (UCH)(t / 65536.0);
        mem[142] = (UCH)((long)t >> 8 & 255);
        mem[143] = (UCH)((long)t & 255);
        mem[a] = (UCH)v;
        clock_ticks_set(mem[141] * 65536.0 + mem[142] * 256.0 + mem[143]);
        return;
    case 158:
        mem[158] = (UCH)(v > 10 ? 10 : v);
        return;
    case 159:
        rvs = v != 0;
        break;
    case 198:
        col = v < COLS ? v : COLS - 1;
        out_col = col;
        break;
    case 216:
        row = v < rows ? v : rows - 1;
        break;
    case 59464L: case 59466L: case 59467L:
        /* Tongenerator: ein Glockenzeichen, wenn der Ton einsetzt */
        i = mem[59467L] == 16 && mem[59466L] != 0 && mem[59464L] != 0;
        mem[a] = (UCH)v;
        if (!i && mem[59467L] == 16 && mem[59466L] != 0 && mem[59464L] != 0)
            out_term("\007");
        return;
    }
    mem[a] = (UCH)v;
    if (vic_on && a < 16384L)
        vic_memory();
    if ((a == 159 || a == 198 || a == 216) && out_is_term() && !live)
        go_live();
    if (a == 59468L && ((old ^ v) & 2) && live)
        for (i = 0; i < rows * COLS; i++)
            if (shown[i] == 0) {
                old = mem[SCREEN + i] & 127;
                if ((old >= 1 && old <= 26) || (old >= 65 && old <= 90))
                    draw(i);
            }
}

/* Muster n eines Sprites, 63 Byte in den unteren 16 KB */
UCH *mem_block(int n)
{
    return mem + n * 64;
}

/* Adresse wie im ROM: Nachkommastellen fallen weg */
long mem_addr(double x)
{
    if (x < 0.0 || x >= 65536.0)
        error(E_QUANT);
    return (long)x;
}

/* WAIT Adresse, Maske [, Umkehr] */
void mem_wait(long a, int mask, int flip)
{
    long n;

    out_fresh();
    for (n = 0; ((bank_peek(a) ^ flip) & mask) == 0; n++) {
        if (brk_flag)
            return;
        if (key_ended())
            back_to_ready();    /* es kommt keine Taste mehr */
        if (n > 2)
            short_wait();
    }
}
$$ENDE$$
$ WRITE SYS$OUTPUT "BASCPU.C"
$ CREATE BASCPU.C
$ DECK/DOLLARS="$$ENDE$$"
/*
 * BASCPU.C - SYS und USR: ein 6502 fuer kleine Maschinenprogramme
 *
 * Rechnet mit dem Speicher aus BASMEM.C. Das ROM gibt es nicht; von
 * seinen Routinen sind die ueblichen in rom_call() nachgebildet.
 */
#include "bas.h"
#include <math.h>

#define O_BAD 0
#define O_ADC 1
#define O_AND 2
#define O_ASL 3
#define O_BCC 4
#define O_BCS 5
#define O_BEQ 6
#define O_BIT 7
#define O_BMI 8
#define O_BNE 9
#define O_BPL 10
#define O_BRK 11
#define O_BVC 12
#define O_BVS 13
#define O_CLC 14
#define O_CLD 15
#define O_CLI 16
#define O_CLV 17
#define O_CMP 18
#define O_CPX 19
#define O_CPY 20
#define O_DEC 21
#define O_DEX 22
#define O_DEY 23
#define O_EOR 24
#define O_INC 25
#define O_INX 26
#define O_INY 27
#define O_JMP 28
#define O_JSR 29
#define O_LDA 30
#define O_LDX 31
#define O_LDY 32
#define O_LSR 33
#define O_NOP 34
#define O_ORA 35
#define O_PHA 36
#define O_PHP 37
#define O_PLA 38
#define O_PLP 39
#define O_ROL 40
#define O_ROR 41
#define O_RTI 42
#define O_RTS 43
#define O_SBC 44
#define O_SEC 45
#define O_SED 46
#define O_SEI 47
#define O_STA 48
#define O_STX 49
#define O_STY 50
#define O_TAX 51
#define O_TAY 52
#define O_TSX 53
#define O_TXA 54
#define O_TXS 55
#define O_TYA 56

#define M_IMP 0
#define M_IMM 1
#define M_ZP 2
#define M_ZPX 3
#define M_ZPY 4
#define M_IZX 5
#define M_IZY 6
#define M_ABS 7
#define M_ABX 8
#define M_ABY 9
#define M_IND 10
#define M_REL 11
#define M_ACC 12

static UCH op_of[256] = {
    11,35, 0, 0, 0,35, 3, 0,37,35, 3, 0, 0,35, 3, 0,
    10,35, 0, 0, 0,35, 3, 0,14,35, 0, 0, 0,35, 3, 0,
    29, 2, 0, 0, 7, 2,40, 0,39, 2,40, 0, 7, 2,40, 0,
     8, 2, 0, 0, 0, 2,40, 0,45, 2, 0, 0, 0, 2,40, 0,
    42,24, 0, 0, 0,24,33, 0,36,24,33, 0,28,24,33, 0,
    12,24, 0, 0, 0,24,33, 0,16,24, 0, 0, 0,24,33, 0,
    43, 1, 0, 0, 0, 1,41, 0,38, 1,41, 0,28, 1,41, 0,
    13, 1, 0, 0, 0, 1,41, 0,47, 1, 0, 0, 0, 1,41, 0,
     0,48, 0, 0,50,48,49, 0,23, 0,54, 0,50,48,49, 0,
     4,48, 0, 0,50,48,49, 0,56,48,55, 0, 0,48, 0, 0,
    32,30,31, 0,32,30,31, 0,52,30,51, 0,32,30,31, 0,
     5,30, 0, 0,32,30,31, 0,17,30,53, 0,32,30,31, 0,
    20,18, 0, 0,20,18,21, 0,27,18,22, 0,20,18,21, 0,
     9,18, 0, 0, 0,18,21, 0,15,18, 0, 0, 0,18,21, 0,
    19,44, 0, 0,19,44,25, 0,26,44,34, 0,19,44,25, 0,
     6,44, 0, 0, 0,44,25, 0,46,44, 0, 0, 0,44,25, 0
};

static UCH mode_of[256] = {
     0, 5, 0, 0, 0, 2, 2, 0, 0, 1,12, 0, 0, 7, 7, 0,
    11, 6, 0, 0, 0, 3, 3, 0, 0, 9, 0, 0, 0, 8, 8, 0,
     7, 5, 0, 0, 2, 2, 2, 0, 0, 1,12, 0, 7, 7, 7, 0,
    11, 6, 0, 0, 0, 3, 3, 0, 0, 9, 0, 0, 0, 8, 8, 0,
     0, 5, 0, 0, 0, 2, 2, 0, 0, 1,12, 0, 7, 7, 7, 0,
    11, 6, 0, 0, 0, 3, 3, 0, 0, 9, 0, 0, 0, 8, 8, 0,
     0, 5, 0, 0, 0, 2, 2, 0, 0, 1,12, 0,10, 7, 7, 0,
    11, 6, 0, 0, 0, 3, 3, 0, 0, 9, 0, 0, 0, 8, 8, 0,
     0, 5, 0, 0, 2, 2, 2, 0, 0, 0, 0, 0, 7, 7, 7, 0,
    11, 6, 0, 0, 3, 3, 4, 0, 0, 9, 0, 0, 0, 8, 0, 0,
     1, 5, 1, 0, 2, 2, 2, 0, 0, 1, 0, 0, 7, 7, 7, 0,
    11, 6, 0, 0, 3, 3, 4, 0, 0, 9, 0, 0, 8, 8, 9, 0,
     1, 5, 0, 0, 2, 2, 2, 0, 0, 1, 0, 0, 7, 7, 7, 0,
    11, 6, 0, 0, 0, 3, 3, 0, 0, 9, 0, 0, 0, 8, 8, 0,
     1, 5, 0, 0, 2, 2, 2, 0, 0, 1, 0, 0, 7, 7, 7, 0,
    11, 6, 0, 0, 0, 3, 3, 0, 0, 9, 0, 0, 0, 8, 8, 0
};

#define F_C 1
#define F_Z 2
#define F_I 4
#define F_D 8
#define F_B 16
#define F_U 32
#define F_V 64
#define F_N 128

#define FAC 94                  /* Exponent, 4 Byte Mantisse, Vorzeichen */

static long pc;
static int ra, rx, ry, rs, rp;

static long word(long a)
{
    return mem_peek(a) + 256L * mem_peek((a + 1) & 0xFFFFL);
}

static void push(int v)
{
    mem_poke(256L + rs, v & 255);
    rs = (rs - 1) & 255;
}

static int pull(void)
{
    rs = (rs + 1) & 255;
    return mem_peek(256L + rs);
}

static int set_nz(int v)
{
    v &= 255;
    rp &= ~(F_N | F_Z);
    rp |= v & F_N;
    if (v == 0)
        rp |= F_Z;
    return v;
}

static void flag(int f, int on)
{
    if (on)
        rp |= f;
    else
        rp &= ~f;
}

static void compare(int r, int v)
{
    flag(F_C, r >= v);
    (void)set_nz(r - v);
}

/* ADC, fuer SBC kommt v schon als Einerkomplement */
static void add(int v, int sub)
{
    int c, t, lo, hi;

    c = rp & F_C;
    t = ra + v + c;
    if (!(rp & F_D)) {
        flag(F_V, (~(ra ^ v) & (ra ^ t) & 0x80) != 0);
        flag(F_C, t > 255);
        ra = set_nz(t);
        return;
    }
    lo = (ra & 15) + (v & 15) + c;
    hi = (ra >> 4) + (v >> 4);
    if (sub) {
        flag(F_V, (~(ra ^ v) & (ra ^ t) & 0x80) != 0);
        flag(F_C, t > 255);
        (void)set_nz(t);
        if (lo < 16)
            lo -= 6;
        else
            hi++;
        if (hi < 16)
            hi -= 6;
    } else {
        (void)set_nz(t);
        if (lo > 9) {
            lo += 6;
            hi++;
        }
        flag(F_N, hi & 8);
        flag(F_V, (~(ra ^ v) & (ra ^ (hi << 4)) & 0x80) != 0);
        if (hi > 9)
            hi += 6;
        flag(F_C, hi > 15);
    }
    ra = ((hi & 15) << 4) | (lo & 15);
}

static int shift(int op, int v)
{
    int c;

    c = rp & F_C;
    if (op == O_ASL || op == O_ROL) {
        flag(F_C, v & 128);
        v <<= 1;
        if (op == O_ROL)
            v |= c;
    } else {
        flag(F_C, v & 1);
        v >>= 1;
        if (op == O_ROR && c)
            v |= 128;
    }
    return set_nz(v);
}

/* ---- Gleitkommaregister bei 94 ---- */

static void fac_put(double x)
{
    int i, e, b;
    double m;

    for (i = 0; i < 6; i++)
        mem_poke((long)(FAC + i), 0);
    if (x == 0.0)
        return;
    m = frexp(x < 0.0 ? -x : x, &e);
    if (e < -127)
        return;
    mem_poke((long)FAC, e + 128);
    for (i = 1; i < 5; i++) {
        m *= 256.0;
        b = (int)m;
        m -= b;
        mem_poke((long)(FAC + i), b);
    }
    mem_poke((long)(FAC + 5), x < 0.0 ? 255 : 0);
}

static double fac_get(void)
{
    double m;
    int i, e;

    e = mem_peek((long)FAC);
    if (e == 0)
        return 0.0;
    m = 0.0;
    for (i = 4; i > 0; i--)
        m = (m + mem_peek((long)(FAC + i))) / 256.0;
    m = ldexp(m, e - 128);
    return mem_peek((long)(FAC + 5)) & 128 ? -m : m;
}

/* ---- ROM ---- */

static char rom_line[LINE_SIZE];
static int rom_pos = -1;

/* Sprung ins ROM ausfuehren, danach geht es weiter wie nach RTS */
static void rom_call(void)
{
    char buf[40];
    long a;
    int c;

    switch (pc) {
    case 0xFFD2L:               /* Zeichen ausgeben */
    case 0xF266L:
        out_pchar(ra);
        flag(F_C, 0);
        break;
    case 0xFFCFL:               /* Zeichen einer Eingabezeile */
        if (rom_pos < 0) {
            out_flush();
            if (read_line(stdin, rom_line) < 0)
                back_to_ready();
            out_home();
            rom_pos = 0;
        }
        c = (UCH)rom_line[rom_pos++];
        if (c == 0) {
            c = 13;
            rom_pos = -1;
        }
        ra = set_nz(c);
        break;
    case 0xFFE4L:               /* Taste */
        out_get();
        c = get_key();
        if (c == -2)
            back_to_ready();
        if (c < 0)
            short_wait();
        ra = set_nz(c < 0 ? 0 : c);
        break;
    case 0xFFE1L:               /* STOP-Taste: siehe cpu_run */
        ra = set_nz(255);
        break;
    case 0xFFCCL:
    case 0xFFEAL:
        break;
    case 0xFFE7L:
        file_close_all();
        break;
    case 0xBB1DL:               /* Text bei A/Y ausgeben */
        for (a = ra + 256L * ry; (c = mem_peek(a)) != 0;) {
            out_pchar(c);
            a = (a + 1) & 0xFFFFL;
            if (brk_flag)
                break;
        }
        break;
    case 0xBADFL:
        out_nl();
        break;
    case 0xD531L:
        out_char(' ');
        break;
    case 0xC92DL:               /* FAC nach 17/18, A und Y */
        a = mem_addr(fac_get());
        ry = (int)(a & 255);
        ra = (int)(a >> 8);
        mem_poke(17L, ry);
        mem_poke(18L, ra);
        break;
    case 0xC2EAL:               /* FAC als ganze Zahl nach 97/98 */
        c = to_int16(fac_get()) & 0xFFFF;
        mem_poke(97L, c >> 8);
        mem_poke(98L, c & 255);
        break;
    case 0xC4BCL:               /* A/Y nach FAC */
        c = ra * 256 + ry;
        fac_put(c > 32767 ? c - 65536.0 : (double)c);
        break;
    case 0xC373L:
        error(E_QUANT);
        break;
    case 0xFD16L:
        cold_start();
        break;
    default:
        if (out_col != 0)
            out_nl();
        sprintf(buf, "ROM $%04lX (%ld)", pc, pc);
        out_str(buf);
        out_nl();
        error(E_NOTIMPL);
    }
    pc = pull();
    pc = (pc + 256L * pull() + 1) & 0xFFFFL;
}

/* BRK: der CBM landet im Monitor, hier bleibt es bei der Anzeige */
static void show_break(int op)
{
    char buf[60];

    if (out_col != 0)
        out_nl();
    out_str(op == O_BRK ? "B*" : "?*");
    out_nl();
    out_str("     PC  IRQ  SR AC XR YR SP");
    out_nl();
    sprintf(buf, ".; %04lX E455 %02X %02X %02X %02X %02X",
            pc, rp | F_B | F_U, ra, rx, ry, rs);
    out_str(buf);
    out_nl();
    back_to_ready();
}

/* Genau einen Befehl ausfuehren */
static void step(void)
{
    long ea;
    int code, op, mode, v;

    code = mem_peek(pc);
    pc = (pc + 1) & 0xFFFFL;
    op = op_of[code];
    mode = mode_of[code];
    if (op == O_BRK || op == O_BAD)
        show_break(op);
    ea = 0;
    v = 0;
    switch (mode) {
    case M_IMM:
        ea = pc++;
        break;
    case M_ZP:
        ea = mem_peek(pc++);
        break;
    case M_ZPX:
        ea = (mem_peek(pc++) + rx) & 255;
        break;
    case M_ZPY:
        ea = (mem_peek(pc++) + ry) & 255;
        break;
    case M_IZX:
        v = (mem_peek(pc++) + rx) & 255;
        ea = mem_peek((long)v) + 256L * mem_peek((long)((v + 1) & 255));
        break;
    case M_IZY:
        v = mem_peek(pc++);
        ea = mem_peek((long)v) + 256L * mem_peek((long)((v + 1) & 255));
        ea += ry;
        break;
    case M_ABS:
        ea = word(pc);
        pc += 2;
        break;
    case M_ABX:
        ea = word(pc) + rx;
        pc += 2;
        break;
    case M_ABY:
        ea = word(pc) + ry;
        pc += 2;
        break;
    case M_IND:                 /* mit dem Fehler des 6502 bei $xxFF */
        ea = word(pc);
        ea = mem_peek(ea) +
             256L * mem_peek((ea & 0xFF00L) | ((ea + 1) & 255));
        pc += 2;
        break;
    case M_REL:
        v = mem_peek(pc++);
        ea = pc + (v > 127 ? v - 256 : v);
        break;
    }
    ea &= 0xFFFFL;
    pc &= 0xFFFFL;
    switch (op) {
    case O_LDA: ra = set_nz(mem_peek(ea)); break;
    case O_LDX: rx = set_nz(mem_peek(ea)); break;
    case O_LDY: ry = set_nz(mem_peek(ea)); break;
    case O_STA: mem_poke(ea, ra); break;
    case O_STX: mem_poke(ea, rx); break;
    case O_STY: mem_poke(ea, ry); break;
    case O_ADC: add(mem_peek(ea), 0); break;
    case O_SBC: add(mem_peek(ea) ^ 255, 1); break;
    case O_AND: ra = set_nz(ra & mem_peek(ea)); break;
    case O_ORA: ra = set_nz(ra | mem_peek(ea)); break;
    case O_EOR: ra = set_nz(ra ^ mem_peek(ea)); break;
    case O_CMP: compare(ra, mem_peek(ea)); break;
    case O_CPX: compare(rx, mem_peek(ea)); break;
    case O_CPY: compare(ry, mem_peek(ea)); break;
    case O_BIT:
        v = mem_peek(ea);
        flag(F_Z, (v & ra) == 0);
        flag(F_N, v & 128);
        flag(F_V, v & 64);
        break;
    case O_ASL: case O_LSR: case O_ROL: case O_ROR:
        if (mode == M_ACC)
            ra = shift(op, ra);
        else
            mem_poke(ea, shift(op, mem_peek(ea)));
        break;
    case O_INC: mem_poke(ea, set_nz(mem_peek(ea) + 1)); break;
    case O_DEC: mem_poke(ea, set_nz(mem_peek(ea) - 1)); break;
    case O_INX: rx = set_nz(rx + 1); break;
    case O_INY: ry = set_nz(ry + 1); break;
    case O_DEX: rx = set_nz(rx - 1); break;
    case O_DEY: ry = set_nz(ry - 1); break;
    case O_TAX: rx = set_nz(ra); break;
    case O_TAY: ry = set_nz(ra); break;
    case O_TXA: ra = set_nz(rx); break;
    case O_TYA: ra = set_nz(ry); break;
    case O_TSX: rx = set_nz(rs); break;
    case O_TXS: rs = rx; break;
    case O_PHA: push(ra); break;
    case O_PLA: ra = set_nz(pull()); break;
    case O_PHP: push(rp | F_B | F_U); break;
    case O_PLP: rp = pull() & ~(F_B | F_U); break;
    case O_CLC: flag(F_C, 0); break;
    case O_SEC: flag(F_C, 1); break;
    case O_CLI: flag(F_I, 0); break;
    case O_SEI: flag(F_I, 1); break;
    case O_CLD: flag(F_D, 0); break;
    case O_SED: flag(F_D, 1); break;
    case O_CLV: flag(F_V, 0); break;
    case O_BPL: if (!(rp & F_N)) pc = ea; break;
    case O_BMI: if (rp & F_N) pc = ea; break;
    case O_BVC: if (!(rp & F_V)) pc = ea; break;
    case O_BVS: if (rp & F_V) pc = ea; break;
    case O_BCC: if (!(rp & F_C)) pc = ea; break;
    case O_BCS: if (rp & F_C) pc = ea; break;
    case O_BNE: if (!(rp & F_Z)) pc = ea; break;
    case O_BEQ: if (rp & F_Z) pc = ea; break;
    case O_JMP: pc = ea; break;
    case O_JSR:
        push((int)((pc - 1) >> 8 & 255));
        push((int)((pc - 1) & 255));
        pc = ea;
        break;
    case O_RTS:
        pc = pull();
        pc = (pc + 256L * pull() + 1) & 0xFFFFL;
        break;
    case O_RTI:
        rp = pull() & ~(F_B | F_U);
        pc = pull();
        pc = pc + 256L * pull();
        break;
    }
}

/* Unterprogramm ab a ausfuehren, bis es zurueckkehrt */
static void cpu_run(long a)
{
    int n;

    mem_ready();
    pc = a;
    rs = 0xFA;
    rp = 0;
    rom_pos = -1;
    push(0xFF);                 /* Rueckkehr nach $FFFF beendet */
    push(0xFE);
    n = 0;
    while (pc != 0xFFFFL) {
        if (pc >= 0xB000L && (pc < 0xE800L || pc > 0xE8FFL))
            rom_call();
        else
            step();
        if (++n >= 2000) {
            n = 0;
            out_tick();
        }
        if (brk_flag)
            return;             /* run_loop meldet BREAK */
    }
}

void cpu_sys(long a)
{
    ra = 0;
    rx = 0;
    ry = 0;
    cpu_run(a);
}

/* USR(X): X und Ergebnis stehen im FAC, bei 0 liegt JMP */
double cpu_usr(double x)
{
    fac_put(x);
    ra = 0;
    rx = 0;
    ry = 0;
    cpu_run(0L);
    return fac_get();
}
$$ENDE$$
$ WRITE SYS$OUTPUT "BASSID.C"
$ CREATE BASSID.C
$ DECK/DOLLARS="$$ENDE$$"
/*
 * BASSID.C - BANK 15: die Register des SID 6581 der CBM 500/600/700
 *
 * Jeder POKE auf ein Register geht als Textzeile an das Ziel, auf das der
 * logische Name CBM$SID zeigt, einen Terminalanschluss oder eine Datei.
 * Ausserdem bekommt ein Terminal, das den Ton selbst spielt (SIDTERM), die
 * Werte als unsichtbare Steuerfolge im Ausgabestrom. Beides: SID.TXT.
 */
#include "bas.h"
#ifdef ON_VMS
#include <descrip.h>
#include <iodef.h>
#include <dvidef.h>
extern int sys$assign();
extern int sys$qio();
extern int lib$getdvi();
#endif

#define CLASS_TERM 66           /* DC$_TERM */
#define SID_BASE 55808L         /* $DA00 */
#define SID_REGS 25             /* 0 bis 24 sind beschreibbar */
#define SBUF 1024

/* Ziel: noch nicht nachgesehen, keins, Datei, Anschluss */
#define T_UNKNOWN 0
#define T_NONE    1
#define T_FILE    2
#define T_PORT    3

static int target = T_UNKNOWN;
static char target_name[MAX_STRING + 1];
static int brief = 0;           /* CBM$SID_FORMAT = SHORT */
static FILE *fp = NULL;
static int written = 0;         /* Datei wurde schon angelegt */

/* Ton im Terminalstrom: ESC _ S @ Zeit Daten ESC \ */
#define TBUF 200
static int term = -1;           /* -1 = noch nicht entschieden */
static int begun = 0;           /* 1 = Register des Terminals sind auf 0 */
static char tbuf[TBUF + 32];
static int tlen = 0;            /* 0 = keine Folge begonnen */
static long tms = 0;            /* Zeitpunkt der begonnenen Folge */
static UCH sent[32];            /* was das Terminal zuletzt bekam */

static UCH reg[32];
static int bank = 0;
static unsigned long noise = 1;

static char sbuf[SBUF];         /* wartet auf den Anschluss */
static int slen = 0;

#ifdef ON_VMS
/* Ausgabe nebenher: ein angehaltener Anschluss soll das Programm nicht
   blockieren. xbuf und iosb gehoeren dem Treiber, solange iosb[0] = 0. */
static unsigned short chan = 0;
static volatile unsigned short iosb[4];
static char xbuf[SBUF];
static int started = 0;

static int port_busy(void)
{
    return started && iosb[0] == 0;
}

static void port_send(void)
{
    if (slen == 0 || port_busy())
        return;
    memcpy(xbuf, sbuf, slen);
    iosb[0] = 0;
    /* Ereignisflag 5: Flag 0 benutzt die Bildschirmausgabe */
    started = sys$qio(5, chan, IO$_WRITEVBLK | IO$M_NOFORMAT, iosb, 0, 0,
                      xbuf, slen, 0, 0, 0, 0) & 1;
    slen = 0;
}

static void set_name(struct dsc$descriptor_s *d, char *name)
{
    d->dsc$w_length = strlen(name);
    d->dsc$b_dtype = DSC$K_DTYPE_T;
    d->dsc$b_class = DSC$K_CLASS_S;
    d->dsc$a_pointer = name;
}

/* 1 = name ist ein Terminalanschluss und jetzt zugewiesen */
static int port_open(char *name)
{
    static struct dsc$descriptor_s dev;
    unsigned int val;
    int item;

    set_name(&dev, name);
    item = DVI$_DEVCLASS;
    val = 0;
    if (!(lib$getdvi(&item, 0, &dev, &val, 0, 0) & 1) || val != CLASS_TERM)
        return 0;
    if (!(sys$assign(&dev, &chan, 0, 0) & 1))
        error(E_NODEVICE);      /* belegt oder kein Zugriffsrecht */
    return 1;
}
#else
static int port_busy(void)
{
    return 0;
}

static void port_send(void)
{
    slen = 0;
}

static int port_open(char *name)
{
    return name == NULL;
}
#endif

/* Text anhaengen; ist der Puffer voll, auf den Anschluss warten */
static void put(char *s)
{
    int n;

    if (target == T_FILE) {
        if (fp == NULL) {
            fp = fopen(target_name, written ? "a" : "w");
            if (fp == NULL) {
                target = T_UNKNOWN;
                error(E_NODEVICE);
            }
            written = 1;
        }
        fputs(s, fp);
        putc('\n', fp);
        return;
    }
    n = strlen(s);
    while (slen + n + 2 > SBUF) {
        port_send();
        if (brk_flag)
            return;
        if (slen > 0)
            short_wait();
    }
    strcpy(sbuf + slen, s);
    slen += n;
    sbuf[slen++] = '\r';
    sbuf[slen++] = '\n';
    port_send();
}

static int says(char *s, char *word)
{
    if (s == NULL)
        return 0;
    for (; *word; s++, word++)
        if (*s != *word && *s != *word - 'A' + 'a')
            return 0;
    return 1;
}

/* ---- Ton im Terminalstrom ---- */

static void term_add(char *s)
{
    long now;

    now = io_ms();
    if (tlen > 0 && (now != tms || tlen + (int)strlen(s) > TBUF))
        sid_flush();
    if (tlen == 0) {
        out_sync();
        tms = now;
        sprintf(tbuf, "\033_S@%04lX", now & 0xFFFFL);
        tlen = strlen(tbuf);
    }
    strcpy(tbuf + tlen, s);
    tlen += strlen(s);
}

/* Begonnene Folge abschicken */
void sid_flush(void)
{
    if (tlen == 0)
        return;
    strcpy(tbuf + tlen, "\033\\");
    tlen = 0;
    out_tone(tbuf);
}

/* Alle Register des Terminals auf 0 */
static void term_reset(void)
{
    sid_flush();
    out_sync();
    memset((char *)sent, 0, sizeof(sent));
    out_tone("\033_SR\033\\");
}

static void find_term(void)
{
    char *s;

    s = getenv("CBM$SID_TERM");
    if (!out_is_term() || says(s, "N"))
        term = 0;
    else if (says(s, "Y") || says(s, "J") ||
             says(getenv("CBM$SID"), "TERMINAL"))
        term = 1;
    else
        term = out_is_sidterm();
}

/* 1 = das Terminal versteht Ton und Sprites */
int sid_term(void)
{
    if (term < 0)
        find_term();
    return term;
}

static void term_write(int r, int v)
{
    char buf[8];

    if (!sid_term())
        return;
    if (!begun) {
        begun = 1;
        term_reset();
    }
    /* Gleiche Werte aendern nur bei den Tasten-Registern etwas */
    if (sent[r] == v && r != 4 && r != 11 && r != 18)
        return;
    sent[r] = (UCH)v;
    sprintf(buf, "%02X%02X", r, v);
    term_add(buf);
}

/* Beim ersten Registerzugriff nachsehen, wohin es gehen soll */
static void find_target(void)
{
    char *s;

    target = T_NONE;
    s = getenv("CBM$SID");
    if (s == NULL || *s == 0 || strlen(s) > MAX_STRING || says(s, "TERMINAL"))
        return;
    strcpy(target_name, s);
    s = getenv("CBM$SID_FORMAT");
    brief = (s != NULL && (says(s, "S") || says(s, "K")));
    target = T_UNKNOWN;         /* falls port_open abbricht */
    target = port_open(target_name) ? T_PORT : T_FILE;
    put("; CBM BASIC SID 1");
    put("R");
}

/* ---- lesbare Erklaerung hinter dem Registerwert ---- */

static void explain(int r, int v, char *buf)
{
    static char *wave[4] = { " TRIANGLE", " SAWTOOTH", " PULSE",
                             " NOISE" };
    int i, b;
    long f;

    if (r < 21) {
        sprintf(buf, "VOICE %d ", r / 7 + 1);
        buf += strlen(buf);
        b = r - r % 7;
        switch (r - b) {
        case 0:
        case 1:
            /* Hz bei 1 MHz Takt: Wert * 1000000 / 2^24 */
            f = reg[b] + 256L * reg[b + 1];
            sprintf(buf, "FREQUENCY %s: %ld HZ", r == b ? "LOW" : "HIGH",
                    (f * 15625L + 131072L) / 262144L);
            break;
        case 2:
        case 3:
            f = reg[b + 2] + 256L * (reg[b + 3] & 15);
            sprintf(buf, "PULSE WIDTH %s: %ld OF 4095",
                    r == b + 2 ? "LOW" : "HIGH", f);
            break;
        case 4:
            strcpy(buf, v & 1 ? "GATE ON" : "GATE OFF");
            for (i = 0; i < 4; i++)
                if (v & (16 << i))
                    strcat(buf, wave[i]);
            if (v & 2)
                strcat(buf, " SYNC");
            if (v & 4)
                strcat(buf, " RING");
            if (v & 8)
                strcat(buf, " TEST");
            break;
        case 5:
            sprintf(buf, "ATTACK %d DECAY %d", v >> 4, v & 15);
            break;
        case 6:
            sprintf(buf, "SUSTAIN %d RELEASE %d", v >> 4, v & 15);
            break;
        }
        return;
    }
    switch (r) {
    case 21:
    case 22:
        sprintf(buf, "FILTER %s: %d OF 2047", r == 21 ? "LOW" : "HIGH",
                (reg[21] & 7) + 8 * reg[22]);
        break;
    case 23:
        sprintf(buf, "RESONANCE %d FILTER FOR%s%s%s%s", v >> 4,
                v & 1 ? " 1" : "", v & 2 ? " 2" : "", v & 4 ? " 3" : "",
                v & 8 ? " EXT" : "");
        break;
    default:
        sprintf(buf, "VOLUME %d%s%s%s%s", v & 15,
                v & 16 ? " LOW PASS" : "", v & 32 ? " BAND PASS" : "",
                v & 64 ? " HIGH PASS" : "", v & 128 ? " VOICE 3 OFF" : "");
        break;
    }
}

static void sid_write(int r, int v)
{
    char buf[120];

    reg[r] = (UCH)v;
    term_write(r, v);
    if (target == T_UNKNOWN)
        find_target();
    if (target == T_NONE)
        return;
    sprintf(buf, "%02X%02X", r, v);
    if (!brief) {
        strcat(buf, " ; ");
        explain(r, v, buf + strlen(buf));
    }
    put(buf);
}

/* ---- Schnittstelle zum Interpreter ---- */

void bank_set(int n)
{
    if (n > 15)
        error(E_QUANT);
    bank = n;
}

/* Alle Banken ausser 15 zeigen den Speicher des CBM 8032 */
int bank_peek(long a)
{
    int v;

    if (bank != 15)
        return mem_peek(a);
    v = vic_peek(a);
    if (v >= 0)
        return v;
    if (a >= SID_BASE && a < SID_BASE + SID_REGS)
        return 0;               /* diese Register lassen sich nur schreiben */
    if (a == SID_BASE + 27) {   /* Oszillator 3, oft als Zufallszahl */
        noise = (noise * 1103515245L + 12345) & 0x7FFFFFFFL;
        return (int)(noise >> 16 & 255);
    }
    if (a == SID_BASE + 28)
        return 0;
    return 255;
}

void bank_poke(long a, int v)
{
    if (bank != 15)
        mem_poke(a, v);
    else if (a >= SID_BASE && a < SID_BASE + SID_REGS)
        sid_write((int)(a - SID_BASE), v);
    else
        (void)vic_poke(a, v);
}

/* Hin und wieder waehrend des Programmlaufs */
void sid_tick(void)
{
    if (slen > 0)
        port_send();
    if (tlen > 0 && io_ms() != tms)
        sid_flush();
}

/* CTRL/C und STOP: klingende Toene ausklingen lassen. Beim CBM bliebe
   der Ton stehen. */
void sid_quiet(void)
{
    int r;

    for (r = 4; r <= 18; r += 7)
        if (reg[r] & 1)
            sid_write(r, reg[r] & 254);
}

/* READY: Rest hinausschicken, Datei zum Ansehen schliessen */
void sid_ready(void)
{
    int n;

    vic_flush();
    sid_flush();
    if (fp != NULL) {
        fclose(fp);
        fp = NULL;
    }
    for (n = 0; n < 50 && (slen > 0 || port_busy()); n++) {
        port_send();
        if (port_busy())
            short_wait();
    }
}

/* NEW, SYS 64790 und Programmende: Ruhe */
void sid_reset(void)
{
    memset((char *)reg, 0, sizeof(reg));
    bank = 0;
    vic_reset();
    if (begun)
        term_reset();
    /* Laeuft auch beim Verlassen: hier weder warten noch error() */
    if (target == T_FILE && fp == NULL)
        fp = fopen(target_name, "a");
    if (target == T_FILE && fp == NULL)
        return;
    if (target == T_FILE || target == T_PORT) {
        if (slen > SBUF - 3)
            slen = 0;           /* Anschluss haengt */
        put("R");
        sid_ready();
    }
}
$$ENDE$$
$ WRITE SYS$OUTPUT "BASVIC.C"
$ CREATE BASVIC.C
$ DECK/DOLLARS="$$ENDE$$"
/*
 * BASVIC.C - BANK 15: die Sprites des VIC-II im CBM 500
 *
 * BASIC haelt die Register und rechnet die Zusammenstoesse selbst aus. Das
 * Bild der Sprites zeichnet das Terminal (SIDTERM im eigenen Fenster). Es
 * bekommt hoechstens alle 1/50 s, was sich geaendert hat, als unsichtbare
 * Steuerfolge im Ausgabestrom. Protokoll und Register: SPRITES.TXT.
 */
#include "bas.h"

#define VIDEO   53248L          /* $D000: Bildspeicher, 1 KB */
#define VIC     55296L          /* $D800: Register           */
#define POINTER 1016            /* Spritezeiger im Bildspeicher */
#define REGS    47
#define BLOCKS  256             /* zu 64 Byte, zusammen 16 KB */
#define FRAME   20              /* ms */
#define VBUF    200

#define R_MSB    16
#define R_ENABLE 21
#define R_TALL   23
#define R_MULTI  28
#define R_WIDE   29
#define R_SPRSPR 30
#define R_SPRTXT 31

int vic_on = 0;                 /* ein Sprite ist eingeschaltet */

static UCH vreg[REGS];
static UCH video[1024];

/* was das Terminal hat */
static UCH vsent[REGS];
static UCH psent[8];
static UCH known[BLOCKS];       /* 1 = Muster steht in msent */
static UCH msent[BLOCKS * 64];
static int used = 0;            /* es hat schon etwas bekommen */

static int dirty = 0;
static long since = 0;          /* erste noch nicht gesendete Aenderung */

/* Zusammenstoesse. Gerechnet wird erst, wenn ein Programm danach fragt. */
static int hit_spr = 0;
static int hit_txt = 0;
static int want_spr = 0;
static int want_txt = 0;

static int raster = 0;

static char vbuf[VBUF + 16];
static int vlen = 0;
static long vic_ms = 0;

static void mark(void)
{
    if (!dirty) {
        dirty = 1;
        since = io_ms();
    }
}

/* POKE in die unteren 16 KB, solange ein Sprite zu sehen ist */
void vic_memory(void)
{
    mark();
}

/* ---- Zusammenstoesse ---- */

static int spr_x(int i)
{
    int x;

    x = vreg[2 * i] + (vreg[R_MSB] >> i & 1) * 256;
    return x >= 480 ? x - 504 : x;      /* 504 Punkte je Rasterzeile */
}

/* 24 Punkte der Rasterzeile y ab Spalte x0, Bit 23 ist der linke */
static long spr_bits(int i, int x0, int y)
{
    UCH *p;
    long v, w;
    int n, k;

    y -= vreg[2 * i + 1];
    if (y >= 0 && (vreg[R_TALL] >> i & 1))
        y /= 2;
    if (y < 0 || y > 20)
        return 0;
    p = mem_block(video[POINTER + i]) + 3 * y;
    v = ((long)p[0] << 16) + ((long)p[1] << 8) + p[2];
    if (vreg[R_MULTI] >> i & 1) {
        v = (v | v >> 1) & 0x555555L;
        v |= v << 1;
    }
    n = x0 - spr_x(i);
    if (vreg[R_WIDE] >> i & 1) {
        w = 0;
        for (k = 0; k < 24; k++, n++) {
            w <<= 1;
            if (n >= 0 && n < 48)
                w |= v >> (23 - n / 2) & 1;
        }
        return w;
    }
    if (n <= -24 || n >= 24)
        return 0;
    return n >= 0 ? v << n & 0xFFFFFFL : v >> -n;
}

static int spr_width(int i)
{
    return vreg[R_WIDE] >> i & 1 ? 48 : 24;
}

static int spr_height(int i)
{
    return vreg[R_TALL] >> i & 1 ? 42 : 21;
}

/* 1 = zwei Sprites haben einen gemeinsamen Punkt */
static int touching(int i, int j)
{
    int x0, x1, y0, y1, a, x, y;

    x0 = spr_x(i);
    x1 = x0 + spr_width(i);
    a = spr_x(j);
    if (a + spr_width(j) < x1)
        x1 = a + spr_width(j);
    if (a > x0)
        x0 = a;
    y0 = vreg[2 * i + 1];
    y1 = y0 + spr_height(i);
    a = vreg[2 * j + 1];
    if (a + spr_height(j) < y1)
        y1 = a + spr_height(j);
    if (a > y0)
        y0 = a;
    for (x = x0; x < x1; x += 24)
        for (y = y0; y < y1; y++)
            if (spr_bits(i, x, y) & spr_bits(j, x, y))
                return 1;
    return 0;
}

static void check_sprites(void)
{
    int i, j;

    for (i = 0; i < 7; i++)
        for (j = i + 1; j < 8; j++)
            if ((vreg[R_ENABLE] >> i & vreg[R_ENABLE] >> j & 1) &&
                touching(i, j))
                hit_spr |= 1 << i | 1 << j;
}

/* Der Schirm hat 80 Spalten: eine Stelle ist 4 Punkte breit und 8 hoch.
   Jede nicht leere Stelle zaehlt ganz, ihre Schrift kennt nur das
   Terminal. */
static int on_text(int i)
{
    int r, c, r0, r1, c0, c1, k, v;

    c0 = spr_x(i) - 24;
    c1 = (c0 + spr_width(i) + 3) / 4;
    c0 = c0 < 0 ? 0 : c0 / 4;
    r0 = vreg[2 * i + 1] - 50;
    r1 = (r0 + spr_height(i) + 7) / 8;
    r0 = r0 < 0 ? 0 : r0 / 8;
    if (c1 > 80)
        c1 = 80;
    if (r1 > 25)
        r1 = 25;
    for (r = r0; r < r1; r++)
        for (c = c0; c < c1; c++) {
            v = mem_peek(32768L + 80 * r + c);
            if (v == 32 || v == 96)
                continue;
            for (k = 0; k < 8; k++)
                if (spr_bits(i, 24 + 4 * c, 50 + 8 * r + k) & 0xF00000L)
                    return 1;
        }
    return 0;
}

static void check_text(void)
{
    int i;

    for (i = 0; i < 8; i++)
        if ((vreg[R_ENABLE] >> i & 1) && on_text(i))
            hit_txt |= 1 << i;
}

/* ---- Steuerfolge: ESC _ V @ Zeit Gruppen ESC \ ---- */

static void v_end(void)
{
    if (vlen == 0)
        return;
    strcpy(vbuf + vlen, "\033\\");
    vlen = 0;
    used = 1;
    out_tone(vbuf);
}

static void v_add(char *s)
{
    if (vlen + (int)strlen(s) > VBUF)
        v_end();
    if (vlen == 0) {
        sprintf(vbuf, "\033_V@%04lX", vic_ms & 0xFFFFL);
        vlen = strlen(vbuf);
    }
    strcpy(vbuf + vlen, s);
    vlen += strlen(s);
}

static void send_block(int b)
{
    char buf[140];
    UCH *p;
    int i;

    p = mem_block(b);
    if (known[b] && memcmp((char *)p, (char *)msent + b * 64, 63) == 0)
        return;
    memcpy((char *)msent + b * 64, (char *)p, 63);
    known[b] = 1;
    sprintf(buf, "M%02X", b);
    for (i = 0; i < 63; i++)
        sprintf(buf + 3 + 2 * i, "%02X", p[i]);
    v_add(buf);
}

/* Nur was das Aussehen der Sprites bestimmt */
static int shows(int r)
{
    return r <= R_MSB || r == R_ENABLE || r == R_TALL ||
           (r >= 27 && r <= R_WIDE) || r == 37 || r == 38 || r >= 39;
}

/* Aenderungen jetzt abschicken */
void vic_flush(void)
{
    char buf[8];
    int i;

    if (!dirty)
        return;
    dirty = 0;
    if (want_spr)
        check_sprites();
    if (want_txt)
        check_text();
    /* Vorbereitungen gehen erst mit dem ersten Sprite hinaus */
    if ((vreg[R_ENABLE] == 0 && vsent[R_ENABLE] == 0) || !sid_term())
        return;
    sid_flush();                /* die Zeit darf nicht zuruecklaufen */
    out_sync();
    vic_ms = io_ms();
    for (i = 0; i < 8; i++)
        if (vreg[R_ENABLE] >> i & 1)
            send_block(video[POINTER + i]);
    for (i = 0; i < 8; i++)
        if (video[POINTER + i] != psent[i]) {
            psent[i] = video[POINTER + i];
            sprintf(buf, "P%d%02X", i, psent[i]);
            v_add(buf);
        }
    for (i = 0; i < REGS; i++)
        if (shows(i) && vreg[i] != vsent[i]) {
            vsent[i] = vreg[i];
            sprintf(buf, "%02X%02X", i, vsent[i]);
            v_add(buf);
        }
    v_end();
}

/* Hin und wieder waehrend des Programmlaufs. Ein Bild lang sammeln, damit
   X und Y zusammen ankommen. */
void vic_tick(void)
{
    if (dirty && io_ms() - since >= FRAME)
        vic_flush();
}

/* ---- PEEK und POKE ---- */

/* -1 = hier ist kein VIC */
int vic_peek(long a)
{
    int r, v;

    if (a >= VIDEO && a < VIDEO + 1024)
        return video[(int)(a - VIDEO)];
    if (a < VIC || a >= VIC + 64)
        return -1;
    r = (int)(a - VIC);
    switch (r) {
    case 17:
    case 18:                    /* Rasterzeile: jede kommt an die Reihe */
        raster = (raster + 61) % 312;
        if (r == 18)
            return raster & 255;
        return (vreg[17] & 127) | (raster > 255 ? 128 : 0);
    case R_SPRSPR:              /* Lesen loescht, was gemerkt war */
        want_spr = 1;
        check_sprites();
        v = hit_spr;
        hit_spr = 0;
        return v;
    case R_SPRTXT:
        want_txt = 1;
        check_text();
        v = hit_txt;
        hit_txt = 0;
        return v;
    case 22:
        return vreg[r] | 0xC0;
    case 24:
        return vreg[r] | 1;
    }
    if (r >= REGS)
        return 255;
    return r >= 32 ? vreg[r] | 0xF0 : vreg[r];
}

/* 1 = war fuer den VIC */
int vic_poke(long a, int v)
{
    int r;

    if (a >= VIDEO && a < VIDEO + 1024) {
        r = (int)(a - VIDEO);
        if (r >= POINTER && r < POINTER + 8 && video[r] != v)
            mark();
        video[r] = (UCH)v;
        return 1;
    }
    if (a < VIC || a >= VIC + 64)
        return 0;
    r = (int)(a - VIC);
    if (r >= REGS || r == R_SPRSPR || r == R_SPRTXT)
        return 1;
    if (r >= 32)
        v &= 15;
    if (vreg[r] != v && shows(r))
        mark();
    vreg[r] = (UCH)v;
    vic_on = vreg[R_ENABLE] != 0;
    return 1;
}

/* NEW, SYS 64790 und Programmende: alle Sprites weg */
void vic_reset(void)
{
    memset((char *)vreg, 0, sizeof(vreg));
    memset((char *)video, 0, sizeof(video));
    memset((char *)vsent, 0, sizeof(vsent));
    memset((char *)psent, 0, sizeof(psent));
    memset((char *)known, 0, sizeof(known));
    vic_on = 0;
    dirty = 0;
    hit_spr = 0;
    hit_txt = 0;
    want_spr = 0;
    want_txt = 0;
    if (used) {
        sid_flush();
        out_sync();
        out_tone("\033_VR\033\\");
    }
    used = 0;
}
$$ENDE$$
$ WRITE SYS$OUTPUT "VAXC.OPT"
$ CREATE VAXC.OPT
$ DECK/DOLLARS="$$ENDE$$"
SYS$SHARE:VAXCRTL.EXE/SHARE
$$ENDE$$
$ WRITE SYS$OUTPUT "DECC.OPT"
$ CREATE DECC.OPT
$ DECK/DOLLARS="$$ENDE$$"
SYS$SHARE:DECC$SHR.EXE/SHARE
$$ENDE$$
$ WRITE SYS$OUTPUT "BUILD.COM"
$ CREATE BUILD.COM
$ DECK/DOLLARS="$$ENDE$$"
$! BUILD.COM - compile and link CBM BASIC for VMS
$!
$!   @BUILD            find the compiler itself
$!   @BUILD VAXC       use VAX C
$!   @BUILD DECC       use DEC C
$!   @BUILD GNUC       use GNU C (VAX only, untested)
$!
$ ALTES_VERZ = F$ENVIRONMENT("DEFAULT")
$ ON WARNING THEN GOTO FEHLER
$ ON CONTROL_Y THEN GOTO FEHLER
$ PROZ = F$ENVIRONMENT("PROCEDURE")
$ PROZ_DEV = F$PARSE(PROZ,,,"DEVICE")
$ PROZ_DIR = F$PARSE(PROZ,,,"DIRECTORY")
$ SET DEFAULT 'PROZ_DEV''PROZ_DIR'
$ MODULE = "BASMAIN,BASIO,BASTOK,BASNUM,BASVAR,BASEXPR,BASEXEC,BASDIR,BASFILE"
$ MODULE = MODULE + ",BASMEM,BASCPU,BASSID,BASVIC,BASNET"
$!
$! ---- Are all files there? ----
$ DATEI = "BAS.H"
$ IF F$SEARCH(DATEI) .EQS. "" THEN GOTO FEHLT
$ DATEI = "VAXC.OPT"
$ IF F$SEARCH(DATEI) .EQS. "" THEN GOTO FEHLT
$ DATEI = "DECC.OPT"
$ IF F$SEARCH(DATEI) .EQS. "" THEN GOTO FEHLT
$ I = 0
$SUCHEN:
$ M = F$ELEMENT(I,",",MODULE)
$ IF M .EQS. "," THEN GOTO WAHL
$ DATEI = M + ".C"
$ IF F$SEARCH(DATEI) .EQS. "" THEN GOTO FEHLT
$ I = I + 1
$ GOTO SUCHEN
$!
$! ---- Choose the compiler ----
$WAHL:
$ COMPILER = F$EDIT(P1,"UPCASE,TRIM")
$ HAT_DECC = 0
$ HAT_VAXC = 0
$ HAT_GNUC = 0
$ IF F$SEARCH("SYS$SYSTEM:DECC$COMPILER.EXE") .NES. "" THEN HAT_DECC = 1
$ IF F$SEARCH("SYS$SYSTEM:VAXC.EXE") .NES. "" THEN HAT_VAXC = 1
$ IF F$TRNLNM("GNU_CC") .NES. "" THEN HAT_GNUC = 1
$ IF COMPILER .NES. "" THEN GOTO GEWAEHLT
$ IF HAT_GNUC THEN COMPILER = "GNUC"
$ IF HAT_DECC THEN COMPILER = "DECC"
$ IF HAT_VAXC THEN COMPILER = "VAXC"
$ IF COMPILER .EQS. "" THEN GOTO KEIN_CC
$GEWAEHLT:
$ CCBEF = "CC"
$ IF COMPILER .EQS. "GNUC" THEN CCBEF = "GCC"
$ IF COMPILER .EQS. "DECC" THEN CCBEF = "CC/DECC/PREFIX=ALL"
$ IF COMPILER .EQS. "VAXC" .AND. HAT_DECC THEN CCBEF = "CC/VAXC"
$ ZUSATZ = ""
$ IF COMPILER .EQS. "VAXC" THEN ZUSATZ = ",VAXC.OPT/OPTIONS"
$ IF COMPILER .EQS. "GNUC" THEN -
  ZUSATZ = ",GNU_CC:[000000]GCCLIB.OLB/LIBRARY,VAXC.OPT/OPTIONS"
$ ZWEITER = ""
$ IF F$GETSYI("HW_MODEL") .GE. 1024 THEN GOTO AXP
$ IF COMPILER .NES. "DECC" THEN GOTO UEBERSETZEN
$!
$! DEC C on the VAX: before VMS 6.1 the run-time library does not come
$! with VMS but with the kit AACRT060
$ ZWEITER = ",DECC.OPT/OPTIONS"
$ IF F$SEARCH("SYS$SHARE:DECC$SHR.EXE") .NES. "" THEN GOTO UEBERSETZEN
$ ZWEITER = ""
$ ZUSATZ = ",SYS$LIBRARY:DECC$CRTL.OLB/LIBRARY"
$ IF F$SEARCH("SYS$LIBRARY:DECC$CRTL.OLB") .NES. "" THEN GOTO UEBERSETZEN
$ GOTO KEINE_RTL
$!
$AXP:
$! AXP: only DEC C exists there
$ COMPILER = "DECC"
$ CCBEF = "CC/STANDARD=RELAXED_ANSI89/PREFIX=ALL/FLOAT=G_FLOAT"
$!
$UEBERSETZEN:
$ WRITE SYS$OUTPUT "Compiler: ",CCBEF
$! Without its logical names DEC C does not find single header files
$ KOPF = ""
$ IF COMPILER .EQS. "DECC" .AND. F$TRNLNM("DECC$SYSTEM_INCLUDE") .EQS. "" -
  THEN KOPF = F$SEARCH("SYS$COMMON:[DECC$LIB.INCLUDE]STDIO.H")
$! Compiler messages and warnings do not stop the build, errors do
$ ON ERROR THEN GOTO FEHLER
$ I = 0
$SCHLEIFE:
$ M = F$ELEMENT(I,",",MODULE)
$ IF M .EQS. "," THEN GOTO BINDEN
$ WRITE SYS$OUTPUT "  ",M,".C"
$ IF KOPF .NES. "" THEN -
  DEFINE/USER_MODE DECC$SYSTEM_INCLUDE SYS$COMMON:[DECC$LIB.INCLUDE]
$ 'CCBEF' 'M'.C
$ I = I + 1
$ GOTO SCHLEIFE
$!
$BINDEN:
$ WRITE SYS$OUTPUT "Linking: CBMBASIC.EXE"
$ SET NOON
$ LINK/EXECUTABLE=CBMBASIC.EXE 'MODULE''ZUSATZ'
$ ERGEBNIS = $STATUS
$ IF ERGEBNIS THEN GOTO FERTIG
$ IF ZWEITER .EQS. "" THEN GOTO LINK_MELDUNG
$! DECC$SHR may be missing in IMAGELIB, then name it explicitly
$ WRITE SYS$OUTPUT "Second attempt with DECC$SHR ..."
$ LINK/EXECUTABLE=CBMBASIC.EXE 'MODULE''ZWEITER'
$ ERGEBNIS = $STATUS
$ IF ERGEBNIS THEN GOTO FERTIG
$LINK_MELDUNG:
$ WRITE SYS$OUTPUT "The linker reported something, see above."
$ GOTO FEHLER
$!
$FERTIG:
$! For partners on other nodes, see README.TXT
$ OPEN/WRITE BAS_NET CBMNET.COM
$ WRITE BAS_NET "$ CBMNET := $",PROZ_DEV,PROZ_DIR,"CBMBASIC.EXE"
$ WRITE BAS_NET "$ CBMNET /NET"
$ CLOSE BAS_NET
$ WRITE SYS$OUTPUT "Done. Start with: RUN CBMBASIC"
$ SET DEFAULT 'ALTES_VERZ'
$ EXIT 1
$!
$FEHLT:
$ WRITE SYS$OUTPUT "File missing: ",DATEI
$ WRITE SYS$OUTPUT "Please transfer INSTALL.COM again and run it."
$ GOTO FEHLER
$!
$KEINE_RTL:
$ WRITE SYS$OUTPUT "The run-time library of DEC C is missing. Looked for:"
$ WRITE SYS$OUTPUT "  SYS$SHARE:DECC$SHR.EXE"
$ WRITE SYS$OUTPUT "  SYS$LIBRARY:DECC$CRTL.OLB"
$ WRITE SYS$OUTPUT "Please install the kit AACRT060 with VMSINSTAL."
$ GOTO FEHLER
$!
$KEIN_CC:
$ WRITE SYS$OUTPUT "No C compiler found. Looked for:"
$ WRITE SYS$OUTPUT "  VAX C   SYS$SYSTEM:VAXC.EXE"
$ WRITE SYS$OUTPUT "  DEC C   SYS$SYSTEM:DECC$COMPILER.EXE"
$ WRITE SYS$OUTPUT "  GNU C   logical name GNU_CC"
$ WRITE SYS$OUTPUT "CBMBASIC cannot be built without a compiler."
$!
$FEHLER:
$ SET NOON
$ WRITE SYS$OUTPUT "BUILD aborted."
$ SET DEFAULT 'ALTES_VERZ'
$ EXIT 44
$$ENDE$$
$ WRITE SYS$OUTPUT "DEMO.BAS"
$ CREATE DEMO.BAS
$ DECK/DOLLARS="$$ENDE$$"
10 REM *** DEMO FOR CBM BASIC ON VMS ***
20 PRINT "SQUARES AND SQUARE ROOTS"
30 FOR I=1 TO 5
40 PRINT I,I*I,SQR(I)
50 NEXT I
60 DIM N$(3)
70 FOR I=1 TO 3:READ N$(I):NEXT
80 FOR I=3 TO 1 STEP -1:PRINT N$(I);" ";:NEXT:PRINT
90 GOSUB 200
100 PRINT "PRIME NUMBERS:";
110 FOR P=2 TO 50
120 K=2
130 IF K*K>P THEN PRINT P;:GOTO 160
140 IF P/K=INT(P/K) THEN 160
150 K=K+1:GOTO 130
160 NEXT P:PRINT
170 END
200 PRINT "HELLO FROM THE ";LEFT$("VAX 4000",3)
210 RETURN
300 DATA VAX,"VMS",BASIC
$$ENDE$$
$ WRITE SYS$OUTPUT "MANDEL.BAS"
$ CREATE MANDEL.BAS
$ DECK/DOLLARS="$$ENDE$$"
5 LET T0=TI
10 FOR Y=-12 TO 12
20 FOR X=-35 TO 35
30 LET C1=X*.0458
40 LET C2=Y*.08333
50 LET A=C1
60 LET B=C2
70 FOR I=0 TO 15
80 LET T=A*A-B*B+C1
90 LET B=2*A*B+C2
100 LET A=T
110 IF (A*A+B*B)>4 THEN  GO TO 200
120 NEXT I
130 PRINT " ";
140 GO TO 210
200 IF I>9 THEN I=I+7
205 PRINT CHR$(48+I);
210 NEXT X
220 PRINT
230 NEXT Y
240 PRINT "TIME:";INT((TI-T0)/.6+.5)/100;"SECONDS"
$$ENDE$$
$ WRITE SYS$OUTPUT "ADDRESS.BAS"
$ CREATE ADDRESS.BAS
$ DECK/DOLLARS="$$ENDE$$"
10 REM ADDRESS: RELATIVE FILE WITH BASIC 4.0
20 DOPEN#1,"ADDRESS",L60
30 IF DS>=20 AND DS<>50 THEN PRINT DS$:END
40 PRINT:PRINT "1 WRITE  2 READ  3 LIST  4 END"
50 INPUT "CHOICE";W:IF W<1 OR W>4 THEN 40
60 ON W GOSUB 100,200,300,400:GOTO 40
100 INPUT "NUMBER (1-999)";N:IF N<1 OR N>999 THEN 100
110 INPUT "NAME";N$:INPUT "CITY";C$
120 IF LEN(N$)+LEN(C$)>56 THEN PRINT "TOO LONG":GOTO 110
130 RECORD#1,(N):PRINT#1,N$;",";C$
140 IF DS>=20 THEN PRINT DS$
150 RETURN
200 INPUT "NUMBER";N:RECORD#1,(N)
210 IF DS=50 THEN PRINT "DOES NOT EXIST":RETURN
220 GOSUB 500:RETURN
300 N=1
310 RECORD#1,(N):IF DS=50 THEN RETURN
320 GOSUB 500:N=N+1:GOTO 310
400 DCLOSE#1:END
500 GET#1,A$:IF A$=CHR$(255) THEN RETURN
510 RECORD#1,(N):INPUT#1,N$,C$
520 PRINT N;N$;TAB(30);C$
530 RETURN
$$ENDE$$
$ WRITE SYS$OUTPUT "SCREEN.BAS"
$ CREATE SCREEN.BAS
$ DECK/DOLLARS="$$ENDE$$"
10 REM SCREEN MEMORY, KEYBOARD AND MACHINE LANGUAGE
20 PRINT CHR$(147);"POKE TO SCREEN MEMORY, PRESS E TO END"
30 S=32768:FOR I=0 TO 78
40 POKE S+160+I,64:POKE S+1680+I,64:NEXT
50 FOR I=2 TO 21:POKE S+80*I,93:POKE S+80*I+78,93:NEXT
60 POKE S+160,112:POKE S+238,110:POKE S+1680,109:POKE S+1758,125
70 REM 6502: REVERSE ALL CHARACTERS OF LINE 2
80 DATA 162,79,189,80,128,73,128,157,80,128,202,16,245,96
90 FOR I=0 TO 13:READ A:POKE 826+I,A:NEXT
100 PRINT CHR$(19);CHR$(17);"  SYS 826 REVERSES THIS LINE"
110 X=1:Y=3:DX=1:DY=1:N=0
120 P=S+80*Y+X:POKE P,81
130 T=TI
140 IF TI<T+4 THEN 140
150 POKE P,32
160 X=X+DX:Y=Y+DY
170 IF X=1 OR X=77 THEN DX=-DX
180 IF Y=3 OR Y=20 THEN DY=-DY:SYS 826
190 GET A$:IF A$<>"E" AND A$<>"e" THEN 120
200 POKE 216,21:PRINT CHR$(13);"PEEK(50003) =";PEEK(50003)
$$ENDE$$
$ WRITE SYS$OUTPUT "SILENT.BAS"
$ CREATE SILENT.BAS
$ DECK/DOLLARS="$$ENDE$$"
10 REM SILENT NIGHT (F. X. GRUBER, 1818) FOR THE SID OF THE CBM 600
20 REM PLAYS ON THE TERMINAL SIDTERM, OTHERWISE SEE SID.TXT
30 BANK 15:S=55808:TA=9
40 FOR I=0 TO 24:POKE S+I,0:NEXT
50 POKE S+24,15:REM VOLUME
60 POKE S+5,41:POKE S+6,168:REM ENVELOPE VOICE 1
70 POKE S+12,41:POKE S+13,104:REM VOICE 2, SOFTER
80 T=TI
90 READ N,D:IF N=0 THEN 200
100 F=INT(440*2^((N-69)/12)*16.777216+.5)
110 POKE S,F-256*INT(F/256):POKE S+1,F/256
120 G=INT(F/2):POKE S+7,G-256*INT(G/256):POKE S+8,G/256
130 POKE S+4,17:POKE S+11,17
140 T=T+D*TA
150 IF TI<T-3 THEN 150
160 POKE S+4,16:POKE S+11,16
170 IF TI<T THEN 170
180 GOTO 90
200 POKE S+24,0:BANK 0
210 PRINT "MERRY CHRISTMAS!"
300 DATA 67,3,69,1,67,2,64,6,67,3,69,1,67,2,64,6
310 DATA 74,4,74,2,71,6,72,4,72,2,67,6
320 DATA 69,4,69,2,72,3,71,1,69,2,67,3,69,1,67,2,64,6
330 DATA 69,4,69,2,72,3,71,1,69,2,67,3,69,1,67,2,64,6
340 DATA 74,4,74,2,77,3,74,1,71,2,72,6,76,6
350 DATA 72,3,67,1,64,2,67,3,65,1,62,2,60,10
360 DATA 0,0
$$ENDE$$
$ WRITE SYS$OUTPUT "JINGLE.BAS"
$ CREATE JINGLE.BAS
$ DECK/DOLLARS="$$ENDE$$"
10 REM JINGLE BELLS (JAMES PIERPONT, 1857), OWN ARRANGEMENT FOR 3 VOICES
20 REM PLAYS ON THE TERMINAL SIDTERM, OTHERWISE SEE SID.TXT
30 S=55808:TA=9:REM TA = JIFFIES PER EIGHTH NOTE
40 DIM L(80),H(80),B(4,3)
50 FOR N=36 TO 80:F=INT(440*2^((N-69)/12)*16.777216+.5)
60 H(N)=INT(F/256):L(N)=F-256*H(N):NEXT
70 REM PER CHORD: BASS, CHORD NOTE, BASS, CHORD NOTE
80 FOR A=1 TO 4:FOR I=0 TO 3:READ B(A,I):NEXT I,A
90 BANK 15:FOR I=0 TO 24:POKE S+I,0:NEXT
100 POKE S+3,8:POKE S+5,9:POKE S+6,72:REM MELODY: PULSE
110 POKE S+12,8:POKE S+13,100:REM BASS: TRIANGLE
120 POKE S+17,3:POKE S+19,7:POKE S+20,4:REM CHORD: PLUCKED
130 POKE S+24,15
140 PRINT CHR$(147);"*** JINGLE BELLS ***":PRINT
150 T=TI:R=0
160 READ A$:IF A$="END" THEN 400
170 READ A:PRINT A$;:IF RIGHT$(A$,1)<>" " THEN PRINT
180 FOR K=0 TO 7
190 IF R=0 THEN READ N,R:POKE S,L(N):POKE S+1,H(N):POKE S+4,65
200 IF K AND 1 THEN 250
210 N=B(A,K/2):IF K AND 2 THEN 240
220 POKE S+7,L(N):POKE S+8,H(N):POKE S+11,17
230 GOTO 250
240 POKE S+14,L(N):POKE S+15,H(N):POKE S+18,65
250 T=T+TA:R=R-1
260 IF TI<T-2 THEN 260
270 IF R=0 THEN POKE S+4,64
280 IF K AND 1 THEN POKE S+11,16:POKE S+18,64
290 IF TI<T THEN 290
300 NEXT K
310 GOTO 160
400 T=TI+40
410 IF TI<T THEN 410
420 POKE S+24,0:BANK 0
430 PRINT:PRINT "MERRY CHRISTMAS!"
440 END
500 REM CHORDS G, C, D7, A7
510 DATA 43,59,50,62, 48,60,43,64, 50,60,45,66, 45,61,40,67
600 REM PER BAR: LYRICS, CHORD, THEN NOTE AND LENGTH IN EIGHTHS
610 DATA "DASHING THROUGH THE ",1,62,2,71,2,69,2,67,2
620 DATA "SNOW IN A",1,62,6,62,1,62,1
630 DATA "ONE-HORSE OPEN ",1,62,2,71,2,69,2,67,2
640 DATA "SLEIGH,",2,64,8
650 DATA "O'ER THE FIELDS WE ",2,64,2,72,2,71,2,69,2
660 DATA "GO,",3,66,8
670 DATA "LAUGHING ALL THE ",3,74,2,74,2,72,2,69,2
680 DATA "WAY.",1,71,8
690 DATA "BELLS ON BOBTAIL ",1,62,2,71,2,69,2,67,2
700 DATA "RING,",1,62,8
710 DATA "MAKING SPIRITS ",1,62,2,71,2,69,2,67,2
720 DATA "BRIGHT, WHAT",2,64,6,64,2
730 DATA "FUN IT IS TO ",2,64,2,72,2,71,2,69,2
740 DATA "RIDE AND SING A",3,74,2,74,2,74,2,74,2
750 DATA "SLEIGHING SONG TO",3,76,2,74,2,72,2,69,2
760 DATA "NIGHT! OH,",1,67,4,74,4
770 DATA "JINGLE BELLS, ",1,71,2,71,2,71,4
780 DATA "JINGLE BELLS,",1,71,2,71,2,71,4
790 DATA "JINGLE ALL THE ",1,71,2,74,2,67,3,69,1
800 DATA "WAY!",1,71,8
810 DATA "OH WHAT FUN IT ",2,72,2,72,2,72,3,72,1
820 DATA "IS TO RIDE IN A",1,72,2,71,2,71,2,71,1,71,1
830 DATA "ONE-HORSE OPEN ",4,71,2,69,2,69,2,71,2
840 DATA "SLEIGH, HEY!",3,69,4,74,4
850 DATA "JINGLE BELLS, ",1,71,2,71,2,71,4
860 DATA "JINGLE BELLS,",1,71,2,71,2,71,4
870 DATA "JINGLE ALL THE ",1,71,2,74,2,67,3,69,1
880 DATA "WAY!",1,71,8
890 DATA "OH WHAT FUN IT ",2,72,2,72,2,72,3,72,1
900 DATA "IS TO RIDE IN A",1,72,2,71,2,71,2,71,1,71,1
910 DATA "ONE-HORSE OPEN ",3,74,2,74,2,72,2,69,2
920 DATA "SLEIGH!",1,67,8
930 DATA "END"
$$ENDE$$
$ WRITE SYS$OUTPUT "FROGS.BAS"
$ CREATE FROGS.BAS
$ DECK/DOLLARS="$$ENDE$$"
10 REM TIN FROGS - BEAT, SHORT AHHH ON THE BEAT, DRUM SOLOS, ORIGINAL
20 REM PLAYS ON THE TERMINAL SIDTERM, OTHERWISE SEE SID.TXT
30 REM VOICE 1 MELODY AND ECHOES, VOICE 2 DRUMS AND BASS, VOICE 3 AHHH, TOMS
40 S=55808:FT=2:REM FT = JIFFIES PER FRAME, 4 FRAMES PER STEP
50 DIM L(84),H(84),R(6),E(6,3),C(17),P(17),M(17,7),D(2,7),V(5),O(2,15),TM(4)
60 FOR N=28 TO 84:F=INT(440*2^((N-69)/12)*16.777216+.5)
70 H(N)=INT(F/256):L(N)=F-256*H(N):NEXT
80 FOR I=0 TO 5:V(I)=1+.006*SIN(I*1.0472):NEXT:REM VIBRATO
90 FOR A=1 TO 6:READ R(A):FOR I=0 TO 3:READ E(A,I):NEXT I,A
100 FOR A=0 TO 2:FOR K=0 TO 7:READ D(A,K):NEXT K,A
105 FOR A=1 TO 2:FOR K=0 TO 15:READ O(A,K):NEXT K,A
107 FOR A=1 TO 4:READ TM(A):NEXT
110 FOR A=1 TO 17:READ C(A),P(A):FOR K=0 TO 7:READ M(A,K):NEXT K,A
120 BANK 15:FOR I=0 TO 24:POKE S+I,0:NEXT
130 POKE S+3,3:POKE S+13,6:REM MELODY PULSE, DRUM RELEASE
140 POKE S+22,9
150 Z=132:POKE S+23,Z:POKE S+24,59:REM FILTER: LOW PASS AND BAND PASS
160 PRINT CHR$(147);"*** TIN FROGS ***":PRINT
170 W=300:WD=12:B=0:V=0:U=99:T=TI
180 READ A:IF A=0 THEN 600
190 SO=0:IF A>100 THEN SO=A-100:A=8:PRINT "BOOM ";:GOTO 215
195 Q=A<0:A=ABS(A):IF NOT Q THEN PRINT "HOP ";
200 IF B AND 1 THEN 215
205 REM EVERY SECOND BAR: AHHH ON THE BEAT, SLIDES UP TO ITS PITCH
210 Z=132:GOSUB 560:PRINT "AHHH ";
215 C=C(A):R=R(C)
220 IF SO THEN U=99:Z=128:POKE S+18,16:POKE S+19,8:POKE S+20,6
230 FOR K=0 TO 7:D=D(SO,K):IF SO THEN 275
240 N=0:IF NOT Q THEN N=M(A,K)
250 IF N THEN POKE S+5,8:GOTO 270
260 N=E(C,K AND 3):POKE S+5,4:REM SHORT ECHO IN THE GAPS
270 POKE S,L(N):POKE S+1,H(N):POKE S+4,65
275 IF SO THEN IF (K AND 3)=2 THEN POKE S+5,2:POKE S+1,200:POKE S+4,129
280 FOR J=0 TO 3
290 ON D GOSUB 400,440,480,520
300 IF SO THEN GOSUB 580:GOTO 350
305 IF U>24 THEN 350
310 F=F+(G-F)*.3:Y=F*V(V):V=V+1:IF V>5 THEN V=0
315 I=INT(Y/256):POKE S+14,Y-256*I:POKE S+15,I
320 W=W+WD:IF W<260 OR W>680 THEN WD=-WD
330 POKE S+16,W-256*INT(W/256):POKE S+17,INT(W/256)
340 IF X<21 THEN X=X+1:POKE S+22,X
345 U=U+1:IF U=12 THEN POKE S+18,64
350 IF J=3 THEN POKE S+4,64
360 T=T+FT
370 IF TI<T THEN 370
380 NEXT J,K:B=B+1:GOTO 180
400 REM KICK, THEN THE BASS NOTE
410 IF J=0 THEN POKE S+23,Z:POKE S+12,9:POKE S+7,0:POKE S+8,14:POKE S+11,17
420 IF J=1 THEN POKE S+8,5
430 IF J=2 THEN POKE S+7,L(R):POKE S+8,H(R):POKE S+11,33:POKE S+23,Z+2
435 RETURN
440 REM HI-HAT
450 IF J=0 THEN POKE S+23,Z:POKE S+12,3:POKE S+8,240:POKE S+11,129
460 IF J=3 THEN POKE S+11,128
470 RETURN
480 REM SNARE
490 IF J=0 THEN POKE S+23,Z:POKE S+12,7:POKE S+8,15:POKE S+11,17
500 IF J=1 THEN POKE S+8,56:POKE S+11,129
510 IF J=3 THEN POKE S+11,128
515 RETURN
520 REM BASS, ONE OCTAVE UP
530 IF J=0 THEN POKE S+23,Z+2:POKE S+12,8:N=R+12
540 IF J=0 THEN POKE S+7,L(N):POKE S+8,H(N):POKE S+11,33
550 IF J=3 THEN POKE S+11,32
555 RETURN
560 REM START AN AHHH
565 G=256*H(P(A))+L(P(A)):F=G*.92:X=9:U=0:POKE S+22,X
570 POKE S+19,89:POKE S+20,136:POKE S+18,64:POKE S+18,65:RETURN
580 REM TOMS: TWO BEATS PER STEP, THE PITCH FALLS
585 I=O(SO,K*2+INT(J/2)):IF (J AND 1)=0 AND I>0 THEN F=TM(I):POKE S+18,16
590 POKE S+14,F-256*INT(F/256):POKE S+15,INT(F/256):F=F*.87
595 IF (J AND 1)=0 AND I>0 THEN POKE S+18,17
597 RETURN
600 A=1:Z=132:POKE S+23,Z:POKE S+11,32:GOSUB 560:POKE S+15,H(P(A))
605 POKE S+14,L(P(A)):POKE S+22,19:T=TI+40
610 IF TI<T THEN 610
615 POKE S+18,64:T=TI+60
617 IF TI<T THEN 617
620 POKE S+24,0:BANK 0
630 PRINT:PRINT:PRINT "SPLASH!"
640 END
700 REM CHORDS G, BM, C, AM, EM, D: BASS, THEN 4 ECHO NOTES
710 DATA 31,62,67,71,67, 35,62,66,71,66, 36,60,64,67,64
720 DATA 33,60,64,69,64, 28,59,64,67,64, 38,57,62,66,62
730 REM DRUMS: 0 = LET IT RING, 1 KICK, 2 HI-HAT, 3 SNARE, 4 BASS
740 DATA 1,0,2,4,3,4,1,0
750 REM THE SAME FOR THE TWO BARS OF THE DRUM SOLO
760 DATA 1,0,0,1,3,0,1,0, 1,0,3,0,1,3,3,3
770 REM TOMS IN THE SOLO, 16 PER BAR: 1 HIGH TO 4 FLOOR, THEN THEIR PITCH
780 DATA 0,0,1,1,2,0,0,0,0,3,3,0,0,4,4,0
785 DATA 0,1,1,2,0,2,3,3,0,4,0,0,1,2,3,4
790 DATA 4400,3300,2350,1650
800 REM BARS 1 TO 9: CHORD, AHHH NOTE, THEN 8 STEPS, 0 = ECHO
810 DATA 1,67,79,0,74,71,0,74,67,0
820 DATA 2,66,78,0,74,71,0,66,69,0
830 DATA 3,67,76,0,72,67,0,72,79,76
840 DATA 4,69,74,72,0,69,0,0,64,0
850 DATA 1,71,67,0,71,74,0,79,78,0
860 DATA 5,71,76,0,71,79,0,76,71,0
870 DATA 3,72,72,0,76,74,0,72,69,0
880 DATA 6,69,71,69,0,66,0,62,66,69
890 DATA 1,67,74,71,0,67,0,0,79,0
900 REM BARS 10 TO 17: MIDDLE PART
910 DATA 5,71,64,67,71,0,76,0,74,71
920 DATA 3,72,67,0,64,67,72,0,71,0
930 DATA 1,74,62,67,71,0,74,0,71,67
940 DATA 6,69,69,0,66,69,74,0,0,0
950 DATA 5,67,64,67,71,0,76,0,78,79
960 DATA 4,69,76,0,72,69,0,72,76,0
970 DATA 6,69,74,0,78,81,0,78,74,0
980 DATA 6,66,72,0,69,66,0,0,62,0
1000 REM ORDER: NEGATIVE = NO MELODY, 101/102 = DRUM SOLO, 0 = END
1010 DATA -1,-2,-3,-4, 1,2,3,4,5,6,7,8, 101,102, 1,2,3,4,5,6,7,9, 101,102
1020 DATA 10,11,12,13,14,15,16,17, 101,102, 1,2,3,4,5,6,7,9, 101,102
1030 DATA -3,-4,-8,-9, 0
$$ENDE$$
$ WRITE SYS$OUTPUT "CHOIR.BAS"
$ CREATE CHOIR.BAS
$ DECK/DOLLARS="$$ENDE$$"
10 REM FROG CHOIR - THREE FROGS SING TIN FROGS A CAPPELLA
20 REM SOUND ON THE TERMINAL SIDTERM, OTHERWISE SEE SID.TXT
30 REM LEFT: VOICE 1, MELODY. RIGHT: VOICE 2, DRUMS AND BASS. MIDDLE: AHHH
40 S=55808:FT=2:REM FT = JIFFIES PER FRAME, 4 FRAMES PER STEP
50 DIM L(84),H(84),R(6),E(6,3),C(17),P(17),M(17,7),D(2,7),V(5),O(2,15),TM(4)
60 DIM M$(2,4,4),W$(2,4),MS(2),NR(2),MX(2),MY(2),WX(2),E$(1)
70 PRINT CHR$(147);"ONE MOMENT, THE FROGS ARE CLEARING THEIR THROATS ..."
80 FOR N=28 TO 84:F=INT(440*2^((N-69)/12)*16.777216+.5)
90 H(N)=INT(F/256):L(N)=F-256*H(N):NEXT
100 FOR I=0 TO 5:V(I)=1+.006*SIN(I*1.0472):NEXT:REM VIBRATO
110 FOR A=1 TO 6:READ R(A):FOR I=0 TO 3:READ E(A,I):NEXT I,A
120 FOR A=0 TO 2:FOR K=0 TO 7:READ D(A,K):NEXT K,A
130 FOR A=1 TO 2:FOR K=0 TO 15:READ O(A,K):NEXT K,A
140 FOR A=1 TO 4:READ TM(A):NEXT
150 FOR A=1 TO 17:READ C(A),P(A):FOR K=0 TO 7:READ M(A,K):NEXT K,A
160 READ A:IF A THEN 160:REM SKIP THE ORDER OF THE BARS
170 PRINT CHR$(147);TAB(25);"*** T H E   F R O G   C H O I R ***"
180 POKE 34727,32:REM FROM HERE ON THE SCREEN FOLLOWS THE MEMORY
190 A=6:C=1:N=13:GOSUB 900:A=2:C=25:N=17:GOSUB 900:A=6:C=55:N=13:GOSUB 900
200 POKE 216,19:POKE 198,0:FOR I=1 TO 13:PRINT "~^~~~.";:NEXT
210 NR(0)=2:NR(1)=4:NR(2)=2:MX(0)=5:MX(1)=30:MX(2)=59
220 MY(0)=10:MY(1)=8:MY(2)=10:WX(0)=9:WX(1)=36:WX(2)=63
230 N=2:A=0:GOSUB 930:N=3:A=1:GOSUB 930:N=4:A=2:GOSUB 930
240 FOR I=0 TO 2:READ W$(0,I):NEXT
250 FOR I=0 TO 3:READ W$(1,I):NEXT:FOR I=0 TO 4:READ W$(2,I):NEXT
260 FOR A=0 TO 2:FOR I=0 TO 4:N=7-LEN(W$(A,I)):W$=LEFT$("   ",INT(N/2))
270 W$(A,I)=LEFT$(W$+W$(A,I)+"       ",7):NEXT I,A
280 E$(0)="O    )   (    O":E$(1)="-    )   (    -"
290 FOR FG=0 TO 2:MS(FG)=9:NS=0:GOSUB 700:NEXT
300 RESTORE:FOR I=1 TO 260:READ A$:NEXT:REM BACK TO THE ORDER OF THE BARS
310 BANK 15:FOR I=0 TO 24:POKE S+I,0:NEXT
320 POKE S+3,3:POKE S+6,6:POKE S+13,6:POKE S+22,9
330 Z=133:POKE S+23,Z:POKE S+24,59:REM VOICE 1 SINGS THROUGH THE FILTER TOO
340 X(0)=9:X(1)=15:X(2)=21:X(3)=12:REM W-O-P: THE FILTER OPENS AND CLOSES
350 W=300:WD=12:B=0:V=0:U=99:T=TI
360 READ A:IF A=0 THEN 800
370 SO=0:IF A>100 THEN SO=A-100:A=8:GOTO 400
380 Q=A<0:A=ABS(A):IF B AND 1 THEN 400
390 Z=133:GOSUB 650:REM EVERY SECOND BAR: AHHH ON THE BEAT
400 C=C(A):R=R(C)
410 IF SO THEN U=99:Z=128:POKE S+18,16:POKE S+19,8:POKE S+20,6
420 FOR K=0 TO 7:D=D(SO,K):N=0:IF SO THEN 460
430 IF NOT Q THEN N=M(A,K)
440 ML=2:POKE S+5,57:IF N=0 THEN N=E(C,K AND 3):ML=1:POKE S+5,37
450 I=(256*H(N)+L(N))*.94:POKE S,I-256*INT(I/256):POKE S+1,I/256:POKE S+4,65
460 FOR J=0 TO 3
470 ON D GOSUB 600,610,620,630
480 IF SO THEN GOSUB 670:GOTO 550
490 IF J=1 THEN POKE S,L(N):POKE S+1,H(N)
500 IF U>16 THEN POKE S+22,X(J):GOTO 550
510 F=F+(G-F)*.3:Y=F*V(V):V=V+1:IF V>5 THEN V=0
520 I=INT(Y/256):POKE S+14,Y-256*I:POKE S+15,I:POKE S+16,W-256*INT(W/256)
530 POKE S+17,INT(W/256):W=W+WD:IF W<260 OR W>680 THEN WD=-WD
540 IF X<21 THEN X=X+1:POKE S+22,X
545 U=U+1:IF U=12 THEN POKE S+18,64
550 IF J=3 THEN POKE S+4,64
555 REM MOUTHS: ONLY WHAT CHANGES IS DRAWN
560 FG=0:NS=ML:IF J=3 OR SO>0 THEN NS=0
565 IF NS<>MS(0) THEN GOSUB 700
570 FG=2:NS=RM:IF NS<>MS(2) THEN GOSUB 700
575 FG=1:IF SO=0 THEN NS=0:IF U<15 THEN NS=1:IF U>2 AND U<13 THEN NS=2
580 IF SO THEN NS=TP
585 IF NS<>MS(1) THEN GOSUB 700
590 T=T+FT
592 IF TI<T THEN 592
594 NEXT J,K:B=B+1:GOTO 360
600 REM KICK, THEN THE BASS NOTE
601 IF J=0 THEN RM=1:POKE S+23,Z:POKE S+12,9:POKE S+7,0:POKE S+8,14
602 IF J=0 THEN POKE S+11,17
604 IF J=1 THEN POKE S+8,5
606 IF J=2 THEN POKE S+7,L(R):POKE S+8,H(R):POKE S+11,33:POKE S+23,Z+2:RM=4
608 RETURN
610 REM HI-HAT
612 IF J=0 THEN POKE S+23,Z:POKE S+12,3:POKE S+8,240:POKE S+11,129:RM=2
614 IF J=3 THEN POKE S+11,128:RM=0
616 RETURN
620 REM SNARE
622 IF J=0 THEN POKE S+23,Z:POKE S+12,7:POKE S+8,15:POKE S+11,17:RM=3
624 IF J=1 THEN POKE S+8,56:POKE S+11,129
626 IF J=3 THEN POKE S+11,128:RM=0
628 RETURN
630 REM BASS, ONE OCTAVE UP
632 IF J=0 THEN POKE S+23,Z+2:POKE S+12,8:I=R+12:RM=4
634 IF J=0 THEN POKE S+7,L(I):POKE S+8,H(I):POKE S+11,33
636 IF J=3 THEN POKE S+11,32:RM=0
638 RETURN
650 REM START AN AHHH
655 G=256*H(P(A))+L(P(A)):F=G*.92:X=9:U=0:POKE S+22,X
660 POKE S+19,89:POKE S+20,136:POKE S+18,64:POKE S+18,65:RETURN
670 REM TOMS: TWO BEATS PER STEP, THE PITCH FALLS
675 I=O(SO,K*2+INT(J/2)):TP=0:IF I THEN TP=3
680 IF (J AND 1)=0 AND I>0 THEN F=TM(I):POKE S+18,16
685 POKE S+14,F-256*INT(F/256):POKE S+15,INT(F/256):F=F*.87
690 IF (J AND 1)=0 AND I>0 THEN POKE S+18,17
692 IF J AND 1 THEN TP=0
695 RETURN
700 REM DRAW MOUTH NS OF FROG FG
710 MS(FG)=NS:BANK 0
720 FOR I=0 TO NR(FG):POKE 216,MY(FG)+I:POKE 198,MX(FG)
730 PRINT M$(FG,NS,I);:NEXT
740 IF FG=1 THEN POKE 216,4:POKE 198,32:PRINT E$(-(NS=2));
750 POKE 216,21:POKE 198,WX(FG):PRINT W$(FG,NS);:BANK 15:RETURN
800 A=1:Z=133:POKE S+23,Z:POKE S+11,32:GOSUB 650:POKE S+15,H(P(A))
810 POKE S+14,L(P(A)):POKE S+22,19:T=TI+40
820 FG=0:NS=2:GOSUB 700:FG=1:NS=2:GOSUB 700:FG=2:NS=3:GOSUB 700
830 IF TI<T THEN 830
840 POKE S+18,64:NS=0:FOR FG=0 TO 2:GOSUB 700:NEXT:T=TI+60
850 IF TI<T THEN 850
860 POKE S+24,0:BANK 0
870 POKE 216,21:POKE 198,36:PRINT "SPLASH!"
880 END
900 REM DRAW A FROG OF N LINES AT LINE A, COLUMN C
910 FOR I=0 TO N-1:READ A$:POKE 216,A+I:POKE 198,C:PRINT A$;:NEXT:RETURN
930 REM READ THE MOUTHS 0 TO N OF FROG A
940 FOR J=0 TO N:FOR I=0 TO NR(A):READ A$:W$="":FOR K=1 TO LEN(A$)
950 X$=MID$(A$,K,1):IF X$="<" THEN X$=CHR$(18)
960 IF X$=">" THEN X$=CHR$(146)
970 W$=W$+X$:NEXT K:M$(A,J,I)=W$:NEXT I,J:RETURN
1500 REM CHORDS G, BM, C, AM, EM, D: BASS, THEN 4 ECHO NOTES
1510 DATA 31,62,67,71,67, 35,62,66,71,66, 36,60,64,67,64
1520 DATA 33,60,64,69,64, 28,59,64,67,64, 38,57,62,66,62
1530 REM DRUMS: 0 = LET IT RING, 1 KICK, 2 HI-HAT, 3 SNARE, 4 BASS
1540 DATA 1,0,2,4,3,4,1,0
1550 REM THE SAME FOR THE TWO BARS OF THE DRUM SOLO
1560 DATA 1,0,0,1,3,0,1,0, 1,0,3,0,1,3,3,3
1570 REM TOMS IN THE SOLO, 16 PER BAR: 1 HIGH TO 4 FLOOR, THEN THEIR PITCH
1580 DATA 0,0,1,1,2,0,0,0,0,3,3,0,0,4,4,0
1585 DATA 0,1,1,2,0,2,3,3,0,4,0,0,1,2,3,4
1590 DATA 4400,3300,2350,1650
1600 REM BARS 1 TO 9: CHORD, AHHH NOTE, THEN 8 STEPS, 0 = ECHO
1610 DATA 1,67,79,0,74,71,0,74,67,0
1620 DATA 2,66,78,0,74,71,0,66,69,0
1630 DATA 3,67,76,0,72,67,0,72,79,76
1640 DATA 4,69,74,72,0,69,0,0,64,0
1650 DATA 1,71,67,0,71,74,0,79,78,0
1660 DATA 5,71,76,0,71,79,0,76,71,0
1670 DATA 3,72,72,0,76,74,0,72,69,0
1680 DATA 6,69,71,69,0,66,0,62,66,69
1690 DATA 1,67,74,71,0,67,0,0,79,0
1700 REM BARS 10 TO 17: MIDDLE PART
1710 DATA 5,71,64,67,71,0,76,0,74,71
1720 DATA 3,72,67,0,64,67,72,0,71,0
1730 DATA 1,74,62,67,71,0,74,0,71,67
1740 DATA 6,69,69,0,66,69,74,0,0,0
1750 DATA 5,67,64,67,71,0,76,0,78,79
1760 DATA 4,69,76,0,72,69,0,72,76,0
1770 DATA 6,69,74,0,78,81,0,78,74,0
1780 DATA 6,66,72,0,69,66,0,0,62,0
1800 REM ORDER: NEGATIVE = NO MELODY, 101/102 = DRUM SOLO, 0 = END
1810 DATA -1,-2,-3,-4, 1,2,3,4,5,6,7,8, 101,102, 1,2,3,4,5,6,7,9, 101,102
1820 DATA 10,11,12,13,14,15,16,17, 101,102, 1,2,3,4,5,6,7,9, 101,102
1830 DATA -3,-4,-8,-9, 0
2000 REM THE FROGS: LEFT, MIDDLE, RIGHT
2005 DATA "    .---.     .---.","   /     \___/     \"
2010 DATA "  (   O   ) (   O   )","  /'.___.'. .'.___.'\"
2015 DATA " |                   |"," |                   |"
2020 DATA " |                   |","  \                 /"
2025 DATA "  '--.__  :X:  __.--'","   _/   '-----'   \_"
2030 DATA "  /  |   ~ ~ ~   |  \"," /  /|  ~ ~ ~ ~  |\  \"
2035 DATA "(_\_\_\_________/_/_/_)"
2040 DATA "    .-----.       .-----.","   /       \_____/       \"
2045 DATA "  |    O    )   (    O    |","  |         )   (         |"
2050 DATA "  /'.____.-'  . '-.____.'\"," /           '   '         \"
2055 DATA "|                           |","|                           |"
2060 DATA "|                           |","|                           |"
2065 DATA "|                           |"," \                         /"
2070 DATA " '-.___               ___.-'","   _/  '----[oo]----'  \_"
2075 DATA "   /  |   ~  ~  ~  ~  |  \","  /  /|  ~  ~  ~  ~   |\  \"
2080 DATA " (_\_\_\_____________/_/_/_)"
2085 DATA "    .---.     .---.","   /     \___/     \"
2090 DATA "  (   O   ) (   O   )","  /'.___.'. .'.___.'\"
2095 DATA " |                   |"," |                   |"
2100 DATA " |                   |","  \                 /"
2105 DATA "  '--.__  (*)  __.--'","   _/   '-----'   \_"
2110 DATA "  /  |   ~ ~ ~   |  \"," /  /|  ~ ~ ~ ~  |\  \"
2115 DATA "(_\_\_\_________/_/_/_)"
2120 REM MOUTHS, < AND > SWITCH REVERSE ON AND OFF
2125 DATA "               ","  \_________/  ","               "
2130 DATA "      ___      ","     (<   >)     ","      '-'      "
2135 DATA "   .-------.   ","  (<         >)  ","   '--(_)--'   "
2140 DATA "                   ","                   ","  \_____________/  "
2145 DATA "                   ","                   "
2150 DATA "                   ","    .---------.    ","   (<           >)   "
2155 DATA "    '---------'    ","                   "
2160 DATA "   .-----------.   ","  /<             >\  "," (<               >) "
2165 DATA "  \<   .-----.   >/  ","   '-----------'   "
2170 DATA "                   ","      .-----.      ","     (<       >)     "
2175 DATA "      '-----'      ","                   "
2180 DATA "               ","  \_________/  ","               "
2185 DATA "      ___      ","     (<   >)     ","      '-'      "
2190 DATA "  ._________.  ","  |<|_|_|_|_|>|  ","  '---------'  "
2195 DATA "  .---------.  "," (<           >) ","  '---(_)---'  "
2200 DATA "    .-----.    ","   (<       >)   ","    '-----'    "
2205 REM WHAT THEY SING
2210 DATA "","DOO","WOP"
2215 DATA "","AHH","AHHHH!","TOM"
2220 DATA "","BUM","TSS","KAH","DUM"
$$ENDE$$
$ WRITE SYS$OUTPUT "SPRITES.BAS"
$ CREATE SPRITES.BAS
$ DECK/DOLLARS="$$ENDE$$"
10 REM SPRITES AS ON THE CBM 500
20 REM THE WINDOW OF SIDTERM SHOWS THEM (SIDTERMW.EXE, 0.18 OR LATER)
100 REM PATTERNS 11, 13, 14 AND 15, 64 BYTES EACH
110 FOR B=1 TO 4:READ P:FOR I=0 TO 62:READ A:POKE 64*P+I,A:NEXT:NEXT
120 REM THE SCREEN. TEXT COVERS SPRITE 1, SPRITE 0 COVERS TEXT
130 PRINT CHR$(147);"SPRITES - PRESS E TO END"
140 FOR I=1 TO 13:PRINT:NEXT
150 FOR J=1 TO 7
160 FOR X=3 TO 66 STEP 9:PRINT TAB(X+(J AND 1));"((";:NEXT:PRINT
170 NEXT J
200 REM THE REGISTERS OF THE VIC-II START AT V, SPRITE POINTERS AT Q
210 BANK 15:V=55296:Q=54264
220 POKE Q,11:POKE Q+1,14
230 POKE V+39,7:POKE V+40,4:REM YELLOW FISH, PURPLE JELLYFISH
240 POKE V+28,2:POKE V+37,10:POKE V+38,1:REM MULTICOLOUR
250 POKE V+23,3:POKE V+29,3:REM DOUBLE HEIGHT AND WIDTH
260 POKE V+27,2:REM SPRITE 1 BEHIND THE TEXT
270 FX=30:FY=70:DX=3:DY=1:JX=170:JY=120:JD=1:N=0:F=0
280 GOSUB 500:POKE V+21,3:A=PEEK(V+30):REM SWITCH ON
300 REM THE MAIN LOOP, 20 STEPS PER SECOND
310 T=TI
320 FX=FX+DX:FY=FY+DY
330 IF FX<24 OR FX>296 THEN DX=-DX:FX=FX+2*DX:POKE Q,12+SGN(-DX)
340 IF FY<60 OR FY>190 THEN DY=-DY
350 F=F+1:IF F=16 THEN F=0
360 JD=-2:IF F>7 THEN JD=1
370 POKE Q+1,14-(F<8)
380 JY=JY+JD:JX=JX+1:IF JY<60 THEN JY=200
390 IF JX>344 THEN JX=0
400 GOSUB 500
410 IF (PEEK(V+30) AND 1)=0 THEN C=7:GOTO 440
420 IF C<>2 THEN N=N+1:PRINT CHR$(19);CHR$(17);"OUCH!";N
430 C=2
440 POKE V+39,C
450 GET A$:IF A$="E" OR A$="e" THEN 600
460 IF TI<T+3 THEN 460
470 GOTO 310
500 REM POSITIONS: BIT 8 OF X IS IN REGISTER 16
510 M=0:X=FX:IF X>255 THEN X=X-256:M=1
520 POKE V,X:POKE V+1,FY
530 X=JX:IF X>255 THEN X=X-256:M=M+2
540 POKE V+2,X:POKE V+3,JY:POKE V+16,M
550 RETURN
600 POKE V+21,0:BANK 0
610 PRINT CHR$(19);:FOR I=1 TO 21:PRINT:NEXT:END
1000 DATA 11
1010 DATA 0,0,0,0,0,0,0,0,0,0,0,0,0,120,0
1020 DATA 1,254,0,131,255,192,199,255,224,239,255,248,255,255,252
1030 DATA 255,255,246,255,255,254,255,255,252,239,254,56,199,255,224
1040 DATA 131,255,192,1,254,0,0,240,0,0,0,0,0,0,0
1050 DATA 0,0,0
1060 DATA 13
1070 DATA 0,0,0,0,0,0,0,0,0,0,0,0,0,30,0
1080 DATA 0,127,128,3,255,193,7,255,227,31,255,247,63,255,255
1090 DATA 111,255,255,127,255,255,63,255,255,28,127,247,7,255,227
1100 DATA 3,255,193,0,127,128,0,15,0,0,0,0,0,0,0
1110 DATA 0,0,0
1120 DATA 14
1130 DATA 2,170,128,10,170,160,41,85,104,37,85,88,170,170,170
1140 DATA 175,170,250,175,170,250,170,170,170,170,170,170,42,170,168
1150 DATA 74,40,161,65,4,17,17,4,17,16,65,16,64,65,4
1160 DATA 65,4,4,17,4,16,16,65,16,4,65,4,4,0,1
1170 DATA 0,0,0
1180 DATA 15
1190 DATA 0,0,0,0,0,0,2,170,128,42,170,168,169,85,106
1200 DATA 165,85,90,175,170,250,175,170,250,170,170,170,42,170,168
1210 DATA 8,162,136,4,65,16,16,65,4,16,20,4,4,20,16
1220 DATA 4,65,16,16,65,4,0,65,0,0,0,0,0,0,0
1230 DATA 0,0,0
$$ENDE$$
$ WRITE SYS$OUTPUT "CHAT.BAS"
$ CREATE CHAT.BAS
$ DECK/DOLLARS="$$ENDE$$"
10 REM CHAT - TWO USERS, ON ONE NODE OR ON TWO
20 REM START IT TWICE. THE FIRST ONE WAITS, THE SECOND ONE JOINS.
100 PRINT CHR$(147)"CHAT FOR TWO":PRINT
110 INPUT "YOUR NAME";N$
120 INPUT "NODE (* = THIS ONE)";K$:W$="CHAT":IF K$="*" THEN 200
130 INPUT "USER THERE (* = NONE)";U$:IF U$="*" THEN 180
140 PRINT "PASSWORD? ";:P$=""
150 GET A$:IF A$="" THEN 150
160 IF A$=CHR$(20) THEN PRINT:GOTO 140
170 IF A$<>CHR$(13) THEN P$=P$+A$:GOTO 150
175 PRINT:K$=K$+" "+U$+" "+P$
180 W$=K$+"::CHAT"
200 REM ST TELLS WHETHER SOMEBODY IS THERE
210 OPEN 1,7,1,W$:IF ST=0 THEN 300
220 IF K$<>"*" THEN PRINT DS$:CLOSE 1:END
230 CLOSE 1:OPEN 1,7,0,"CHAT"
240 PRINT "WAITING FOR THE OTHER SIDE ..."
300 PRINT#1,N$:INPUT#1,M$:IF ST THEN PRINT "NO CONNECTION":CLOSE 1:END
310 PRINT M$;" IS HERE. RETURN SENDS A LINE, * ALONE ENDS.":PRINT
320 T$="":R$=""
400 REM KEYBOARD
410 GET A$:IF A$="" THEN 500
420 IF A$=CHR$(13) THEN 460
430 IF A$=CHR$(20) THEN 480
440 IF A$>=" " AND A$<CHR$(128) AND LEN(T$)<70 THEN T$=T$+A$:PRINT A$;
450 GOTO 500
460 PRINT:IF T$="*" THEN CLOSE 1:PRINT "BYE.":END
470 PRINT#1,T$:T$="":GOTO 500
480 IF T$<>"" THEN T$=LEFT$(T$,LEN(T$)-1):PRINT A$;
500 REM THE OTHER SIDE: ST=2 NOTHING NEW, ST=-128 GONE
510 GET#1,A$:IF ST=2 THEN 400
520 IF ST THEN PRINT:PRINT M$;" HAS LEFT.":CLOSE 1:END
530 IF A$<>CHR$(13) THEN R$=R$+A$:GOTO 510
540 L=LEN(T$):IF L=0 THEN 560
550 FOR I=1 TO L:PRINT CHR$(20);:NEXT
560 PRINT M$;": ";R$:R$="":PRINT T$;:GOTO 510
$$ENDE$$
$ WRITE SYS$OUTPUT "SID.TXT"
$ CREATE SID.TXT
$ DECK/DOLLARS="$$ENDE$$"
SID.TXT - Sound of the SID 6581 on a terminal or a serial line
==============================================================
A German version of this file is in SID_D.TXT.

IN BASIC
  JINGLE.BAS, SILENT.BAS, FROGS.BAS and CHOIR.BAS are ready-made examples.
  BANK 15                  switches PEEK, POKE and WAIT to the I/O area
                           of the CBM 500/600/700
  POKE 55808+R,V           writes V to SID register R (0 to 24)
  BANK 0                   back to the memory of the CBM 8032

  BANK 0 applies at the start and after RUN, NEW or SYS 64790. Banks 0 to
  14 are all the same memory. Bank 15 contains the SID at 55808 ($DA00)
  and the VIC-II, see SPRITES.TXT. SID registers 0 to 24 read as 0, 55835
  as a random number, everything else as 255. SYS always works
  with the memory of the CBM 8032 and does not reach the SID.

SOUND ON THE TERMINAL (SIDTERM)
  SIDTERM plays the sound itself. It gets the values as an invisible
  control sequence, in addition to a serial line or a file. Before the
  first sound BASIC sends ESC [ c. SIDTERM answers ESC [ ? 62;1;6 c, and
  only then does BASIC send sound. A terminal that does not answer
  delays the program once by 2 seconds.
  $ DEFINE CBM$SID_TERM NO        never send to the terminal
  $ DEFINE CBM$SID_TERM YES       always send, without asking
                                  (also: DEFINE CBM$SID TERMINAL)

  ESC _ S @ TIME DATA ESC \        sound, without the spaces
  ESC _ S R ESC \                  silence, all registers to 0
  TIME   Milliseconds since the first sound modulo 65536, four hex
         digits, in steps of 10
  DATA   any number of RRVV as below
  A sequence has at most about 220 characters. Unchanged values are left
  out, except for registers 4, 11 and 18.

SERIAL LINE OR FILE
  $ DEFINE CBM$SID TXA1:          terminal line
  $ DEFINE CBM$SID SID.LOG        or a file
  $ DEFINE CBM$SID_FORMAT SHORT   without the readable explanations
  Set the names before RUN CBMBASIC. Without CBM$SID nothing goes to a
  serial line. A file can be viewed as soon as READY appears. With a
  serial line the program continues while data is being sent; it only
  slows down when about 1000 characters are waiting.

SETTING UP THE LINE (with the necessary privileges)
  $ SHOW DEVICE T                 list the lines
  $ SET TERMINAL TXA1:/PERMANENT/SPEED=9600/NOAUTOBAUD/NOMODEM -
     /NOTYPEAHEAD/NOBROADCAST/NOECHO/NOWRAP/NOTTSYNC/NOHOSTSYNC
  $ SET PROTECTION=(S:RWLP,O:RWLP,G:RW,W:RW)/DEVICE TXA1:
  TXA1: is only an example. NOTYPEAHEAD prevents a login on this line.
  NOTTSYNC keeps an XOFF from stopping the output.

PROTOCOL FOR SERIAL LINE AND FILE
  Plain ASCII text, 8 bits, no parity, 1 stop bit. Every line ends with
  CR LF. Data only goes from the VAX to the device.

  RRVV       Set register RR to value VV, two upper case hex digits each.
             0411 = register 4, value 17
  R          Set all registers to 0, that is silence. Sent before the
             first register value, on NEW and on exit
  ; text     Comment to the end of the line, also after RRVV
  The receiver should ignore empty and unknown lines.

  The first line is "; CBM BASIC SID 1", 1 is the protocol version. There
  are no time stamps: a value applies when its line arrives. A readable
  line takes about 40 characters, a SHORT one 6. At 9600 baud this gives
  about 24 or 160 values per second. Use SHORT for music, the readable
  form is for watching.

RECEIVER, for example an ESP32
  Collect characters up to LF, cut at ";", remove trailing spaces.
  "R": reg[0..24] = 0. Exactly four hex digits: register = first two,
  value = last two, accept only if register < 25.
  The line of the VAX uses RS-232 or DEC-423 levels. Put a level
  converter such as a MAX3232 in between, otherwise the ESP32 will be
  damaged.

REGISTERS
  Voice 1 at 0, voice 2 at 7, voice 3 at 14, each with:
  +0, +1   Frequency low, high. Value = Hz * 16.777216 at 1 MHz clock
  +2, +3   Pulse width low, high (12 bits)
  +4       1 gate, 2 sync, 4 ring, 8 test, 16 triangle, 32 sawtooth,
           64 pulse, 128 noise
  +5       Attack * 16 + decay
  +6       Sustain * 16 + release
  21, 22   Filter frequency low (3 bits), high (8 bits)
  23       Resonance * 16 + filter for voice 1 (1), 2 (2), 3 (4), ext (8)
  24       Volume + 16 low pass, 32 band pass, 64 high pass,
           128 voice 3 off
$$ENDE$$
$ WRITE SYS$OUTPUT "SID_D.TXT"
$ CREATE SID_D.TXT
$ DECK/DOLLARS="$$ENDE$$"
SID_D.TXT - Toene des SID 6581 ueber eine serielle Leitung
==========================================================

IM BASIC
  JINGLE.BAS, SILENT.BAS, FROGS.BAS und CHOIR.BAS sind fertige Beispiele.
  BANK 15                  schaltet PEEK, POKE und WAIT auf den Ein- und
                           Ausgabebereich der CBM 500/600/700
  POKE 55808+R,W           schreibt W in das SID-Register R (0 bis 24)
  BANK 0                   zurueck zum Speicher des CBM 8032

  Beim Start und nach RUN, NEW oder SYS 64790 gilt BANK 0. Die Banken 0
  bis 14 sind alle derselbe Speicher. In Bank 15 gibt es den SID ab 55808
  ($DA00) und den VIC-II, siehe SPRITES_D.TXT. Die SID-Register 0 bis 24
  liefern beim Lesen 0, 55835 eine Zufallszahl, alles andere 255. SYS
  arbeitet immer mit dem Speicher des CBM 8032 und erreicht den SID nicht.

TON AM TERMINAL (SIDTERM)
  SIDTERM spielt den Ton selbst. Es bekommt die Werte als unsichtbare
  Steuerfolge, zusaetzlich zu einem Anschluss oder einer Datei. Vor dem
  ersten Ton sendet BASIC ESC [ c. SIDTERM antwortet ESC [ ? 62;1;6 c,
  und nur dann sendet BASIC Toene. Ein Terminal, das nicht antwortet,
  haelt das Programm einmal 2 Sekunden auf.
  $ DEFINE CBM$SID_TERM NEIN      nie ans Terminal senden
  $ DEFINE CBM$SID_TERM JA        immer, ohne Frage
                                  (auch: DEFINE CBM$SID TERMINAL)

  ESC _ S @ ZEIT DATEN ESC \       Toene, ohne die Leerzeichen
  ESC _ S R ESC \                  Stille, alle Register auf 0
  ZEIT   Millisekunden seit dem ersten Ton modulo 65536, vier Ziffern
         hexadezimal, in Schritten von 10
  DATEN  beliebig viele RRWW wie unten
  Eine Folge hat hoechstens rund 220 Zeichen. Unveraenderte Werte fehlen,
  ausser bei den Registern 4, 11 und 18.

ANSCHLUSS ODER DATEI
  $ DEFINE CBM$SID TXA1:          Terminalanschluss
  $ DEFINE CBM$SID SID.LOG        oder eine Datei
  $ DEFINE CBM$SID_FORMAT KURZ    ohne die lesbaren Erklaerungen
  Die Erklaerungen selbst sind englisch. Die Namen muessen vor RUN
  CBMBASIC gesetzt sein. Ohne CBM$SID geht nichts an einen Anschluss.
  Eine Datei laesst sich ansehen, sobald READY erscheint. Bei einem
  Anschluss laeuft das Programm weiter, waehrend gesendet wird; erst wenn
  rund 1000 Zeichen warten, bremst es.

ANSCHLUSS EINSTELLEN (mit den noetigen Privilegien)
  $ SHOW DEVICE T                 Anschluesse zeigen
  $ SET TERMINAL TXA1:/PERMANENT/SPEED=9600/NOAUTOBAUD/NOMODEM -
     /NOTYPEAHEAD/NOBROADCAST/NOECHO/NOWRAP/NOTTSYNC/NOHOSTSYNC
  $ SET PROTECTION=(S:RWLP,O:RWLP,G:RW,W:RW)/DEVICE TXA1:
  TXA1: ist nur ein Beispiel. Mit NOTYPEAHEAD startet dort kein Login.
  NOTTSYNC verhindert, dass ein XOFF die Ausgabe anhaelt.

PROTOKOLL FUER ANSCHLUSS UND DATEI
  Reiner ASCII-Text, 8 Bit, keine Paritaet, 1 Stoppbit. Jede Zeile endet
  mit CR LF. Alles laeuft nur von der VAX zum Geraet.

  RRWW       Register RR auf Wert WW setzen, beides zweistellig
             hexadezimal in Grossbuchstaben. 0411 = Register 4, Wert 17
  R          alle Register auf 0 setzen, also Stille. Kommt vor dem
             ersten Registerwert, bei NEW und beim Verlassen
  ; Text     Kommentar bis zum Zeilenende, auch hinter RRWW
  Leere und unbekannte Zeilen soll der Empfaenger ueberlesen.

  Die erste Zeile lautet "; CBM BASIC SID 1", die 1 ist die Version des
  Protokolls. Es gibt keine Zeitangaben: Jeder Wert gilt, sobald seine
  Zeile da ist. Lesbar kostet eine Zeile rund 40 Zeichen, KURZ sind es 6.
  Das ergibt bei 9600 Baud etwa 24 beziehungsweise 160 Werte je Sekunde.
  Fuer Musik ist daher KURZ richtig, die lesbare Form ist zum Mitlesen.

EMPFAENGER, zum Beispiel ein ESP32
  Zeichen bis LF sammeln, ab ";" abschneiden, Leerzeichen am Ende
  entfernen. "R": reg[0..24] = 0. Genau vier Hexziffern: Register =
  erste zwei, Wert = letzte zwei, nur annehmen, wenn Register < 25.
  Der VAX-Anschluss hat RS-232- oder DEC-423-Pegel. Dazwischen gehoert
  ein Pegelwandler wie MAX3232, sonst nimmt der ESP32 Schaden.

REGISTER
  Stimme 1 ab 0, Stimme 2 ab 7, Stimme 3 ab 14, jeweils:
  +0, +1   Frequenz low, high. Wert = Hz * 16.777216 bei 1 MHz Takt
  +2, +3   Pulsbreite low, high (12 Bit)
  +4       1 Ton an, 2 Sync, 4 Ring, 8 Test, 16 Dreieck, 32 Saegezahn,
           64 Rechteck, 128 Rauschen
  +5       Attack * 16 + Decay
  +6       Sustain * 16 + Release
  21, 22   Filterfrequenz low (3 Bit), high (8 Bit)
  23       Resonanz * 16 + Filter fuer Stimme 1 (1), 2 (2), 3 (4), ext (8)
  24       Lautstaerke + 16 Tiefpass, 32 Bandpass, 64 Hochpass,
           128 Stimme 3 aus
$$ENDE$$
$ WRITE SYS$OUTPUT "SPRITES.TXT"
$ CREATE SPRITES.TXT
$ DECK/DOLLARS="$$ENDE$$"
SPRITES.TXT - Sprites of the VIC-II in the window of SIDTERM
============================================================
A German version of this file is in SPRITES_D.TXT.

WHAT YOU NEED
  SIDTERM 0.18 or later in its own window (SIDTERMW.EXE, Windows), with the
  emulation VT200. The console version of SIDTERM and other terminals show
  no sprites; the program runs all the same, including collisions.
  SPRITES.BAS is a ready-made example.

IN BASIC
  The sprites work as on the CBM 500, which had BASIC 4.0 and a VIC-II with
  eight sprites. It is the chip of the C64, so books about the C64 apply;
  only the addresses differ:

                           CBM 500 and here     C64
  Registers of the VIC-II  55296 ($D800)        53248
  Sprite pointers 0 to 7   54264 to 54271       2040 to 2047

  BANK 15                  switches PEEK, POKE and WAIT to this area
  BANK 0                   back to the normal memory. BANK 0 applies at the
                           start and after RUN

  A small program:
  10 FOR I=832 TO 894:POKE I,255:NEXT    pattern 13 = 832/64
  20 BANK 15:V=55296
  30 POKE 54264,13                       sprite 0 shows pattern 13
  40 POKE V+39,7                         yellow
  50 POKE V,100:POKE V+1,100             position
  60 POKE V+21,1                         switch sprite 0 on

PATTERNS
  A pattern has 21 lines of 3 bytes, 63 bytes in all, in the normal memory
  (BANK 0) at an address divisible by 64. The sprite pointer is the address
  divided by 64, 0 to 255, so patterns lie below 16384.
  Free are 704 (pointer 11), 832 (13), 896 (14) and 960 (15). If you need
  more, take addresses behind your program, for example from 12288 (192) on.
  The program itself starts at 1025, PEEK(42)+256*PEEK(43) is its end.
  A change of the pattern is visible at once.

REGISTERS, V=55296
  V+0, V+1     X and Y of sprite 0, V+2 and V+3 of sprite 1, and so on
  V+16         bit 8 of X, one bit for each sprite
  V+21         sprite on
  V+23, V+29   double height, double width
  V+27         1 = sprite behind the text
  V+28         multicolour: pairs of bits, 01 = V+37, 10 = own colour,
               11 = V+38
  V+37, V+38   the two common colours
  V+39 to V+46 colours of sprites 0 to 7
  V+30         collision of sprites with each other, one bit per sprite
  V+31         collision of sprites with text
               Both remember collisions until they are read.
  V+17, V+18   raster line, runs through all values when you read it
  The other registers only keep their value.
  Colours: 0 black, 1 white, 2 red, 3 cyan, 4 purple, 5 green, 6 blue,
  7 yellow, 8 orange, 9 brown, 10 light red, 11 dark grey, 12 grey,
  13 light green, 14 light blue, 15 light grey
  All registers start at 0, colours too, and black cannot be seen on black.

POSITION
  As on the C64, X=24 and Y=50 is the top left corner, and 320 by 200 dots
  are visible. They cover the 80 columns and 25 lines of text: a character
  is 4 dots wide and 8 high. Begin with PRINT CHR$(147), then lines and
  sprites match. With 24 lines on the terminal the last 8 dots are missing.

DIFFERENCES TO THE CBM 500
  - There the VIC-II reads pointers and patterns from RAM only after it has
    been switched over in the chip at 56832. Here that is not necessary.
  - In a collision with text every character that is not blank counts as a
    full cell, because BASIC does not know the font of your window.
  - Collisions are worked out from your first PEEK of V+30 or V+31 on.
  - There are no raster interrupts. SYS does not reach the VIC-II.
  - The picture is updated at most 50 times per second.
  Sprites stay when a program ends, as on the CBM. POKE V+21,0 switches
  them off; NEW, SYS 64790 and leaving BASIC do it, too.
  CBM$SID_TERM, see SID.TXT, applies to sprites as well.

PROTOCOL
  For programs in other languages. Without the spaces:
  ESC _ V @ TIME DATA ESC \
  ESC _ V R ESC \          all sprites off, everything 0
  TIME   Milliseconds modulo 65536, four hex digits, the same clock as for
         sound. It must not run backwards.
  DATA   any number of these groups, upper case hex digits:
         RRVV              register RR (00 to 2E) = VV
         PnBB              sprite n shows pattern BB
         MBB + 126 digits  pattern BB, 63 bytes
  At most 590 characters per sequence. Use one QIO for each sequence, with
  IO$_WRITEVBLK and IO$M_NOFORMAT, and after it IO$_SENSEMODE with
  IO$M_TYPEAHDCNT, or VMS holds it back.
$$ENDE$$
$ WRITE SYS$OUTPUT "SPRITES_D.TXT"
$ CREATE SPRITES_D.TXT
$ DECK/DOLLARS="$$ENDE$$"
SPRITES_D.TXT - Sprites des VIC-II im Fenster von SIDTERM
=========================================================

WAS MAN BRAUCHT
  SIDTERM ab 0.18 im eigenen Fenster (SIDTERMW.EXE, Windows), eingestellt
  auf VT200. SIDTERM in der Konsole und andere Terminals zeigen keine
  Sprites; das Programm laeuft trotzdem, auch mit Zusammenstoessen.
  SPRITES.BAS ist ein fertiges Beispiel.

IM BASIC
  Die Sprites gehen wie beim CBM 500, der BASIC 4.0 und einen VIC-II mit
  acht Sprites hatte. Es ist der Chip des C64, Buecher zum C64 gelten also
  auch hier, nur die Adressen sind andere:

                           CBM 500 und hier     C64
  Register des VIC-II      55296 ($D800)        53248
  Spritezeiger 0 bis 7     54264 bis 54271      2040 bis 2047

  BANK 15                  schaltet PEEK, POKE und WAIT auf diesen Bereich
  BANK 0                   zurueck zum normalen Speicher. Gilt beim Start
                           und nach RUN

  Ein kleines Programm:
  10 FOR I=832 TO 894:POKE I,255:NEXT    Muster 13 = 832/64
  20 BANK 15:V=55296
  30 POKE 54264,13                       Sprite 0 zeigt Muster 13
  40 POKE V+39,7                         gelb
  50 POKE V,100:POKE V+1,100             Position
  60 POKE V+21,1                         Sprite 0 einschalten

MUSTER
  Ein Muster hat 21 Zeilen zu 3 Byte, zusammen 63 Byte, im normalen
  Speicher (BANK 0) ab einer durch 64 teilbaren Adresse. Der Spritezeiger
  ist die Adresse geteilt durch 64, 0 bis 255, Muster liegen also unter
  16384.
  Frei sind 704 (Zeiger 11), 832 (13), 896 (14) und 960 (15). Wer mehr
  braucht, nimmt Adressen hinter dem Programm, etwa ab 12288 (192). Das
  Programm beginnt bei 1025, PEEK(42)+256*PEEK(43) ist sein Ende.
  Eine Aenderung am Muster ist sofort zu sehen.

REGISTER, V=55296
  V+0, V+1     X und Y von Sprite 0, V+2 und V+3 von Sprite 1 und so fort
  V+16         Bit 8 von X, je Sprite ein Bit
  V+21         Sprite an
  V+23, V+29   doppelt hoch, doppelt breit
  V+27         1 = Sprite hinter dem Text
  V+28         mehrfarbig: Bitpaare, 01 = V+37, 10 = eigene Farbe,
               11 = V+38
  V+37, V+38   die beiden gemeinsamen Farben
  V+39 bis V+46 Farben der Sprites 0 bis 7
  V+30         Zusammenstoss von Sprites miteinander, je Sprite ein Bit
  V+31         Zusammenstoss von Sprites mit Text
               Beide merken sich Zusammenstoesse, bis man sie liest.
  V+17, V+18   Rasterzeile, durchlaeuft beim Lesen alle Werte
  Die uebrigen Register merken sich nur ihren Wert.
  Farben: 0 schwarz, 1 weiss, 2 rot, 3 tuerkis, 4 violett, 5 gruen, 6 blau,
  7 gelb, 8 orange, 9 braun, 10 hellrot, 11 dunkelgrau, 12 grau,
  13 hellgruen, 14 hellblau, 15 hellgrau
  Alle Register beginnen bei 0, auch die Farben, und Schwarz sieht man auf
  Schwarz nicht.

POSITION
  Wie beim C64 ist X=24 und Y=50 die linke obere Ecke, zu sehen sind 320
  mal 200 Punkte. Sie decken die 80 Spalten und 25 Zeilen des Textes: ein
  Zeichen ist 4 Punkte breit und 8 hoch. Mit PRINT CHR$(147) anfangen, dann
  passen Zeilen und Sprites zusammen. Hat das Terminal 24 Zeilen, fehlen
  die untersten 8 Punkte.

UNTERSCHIEDE ZUM CBM 500
  - Dort liest der VIC-II Zeiger und Muster erst aus dem RAM, wenn man ihn
    im Baustein ab 56832 umschaltet. Hier ist das nicht noetig.
  - Beim Zusammenstoss mit Text zaehlt jedes nicht leere Zeichen als volle
    Stelle, denn BASIC kennt die Schrift des Fensters nicht.
  - Zusammenstoesse werden ab dem ersten PEEK auf V+30 oder V+31 berechnet.
  - Rasterinterrupts gibt es nicht. SYS erreicht den VIC-II nicht.
  - Das Bild aendert sich hoechstens 50-mal in der Sekunde.
  Wie beim CBM bleiben Sprites stehen, wenn ein Programm endet. POKE V+21,0
  schaltet sie aus, auch NEW, SYS 64790 und das Verlassen von BASIC.
  CBM$SID_TERM, siehe SID_D.TXT, gilt auch fuer Sprites.

  Das Protokoll fuer eigene Programme steht in SPRITES.TXT.
$$ENDE$$
$ SET NOON
$ @BUILD 'P1'
$ EXIT
