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
