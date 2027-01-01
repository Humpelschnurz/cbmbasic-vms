# CBM BASIC 4.0 for VMS

A Commodore BASIC 4.0 interpreter for VMS on VAX, written in C from scratch.
It contains no translated 6502 ROM code. Current version: 1.7.

- All keywords of BASIC 4.0, plus `BANK` from the CBM 500/600/700
- Screen editor as on the CBM: move up to a line, change it, press RETURN
- 64 KB of emulated memory with screen memory for `PEEK` and `POKE`, and a
  6502 for `SYS` and `USR`
- Sequential and relative files, `DIRECTORY`, `DS$`
- Two BASIC programs talk to each other with `OPEN`, `PRINT#`, `INPUT#` and
  `GET#`, on one VAX or between two nodes over DECnet
- SID 6581 sound through the terminal program SIDTERM (distributed separately)
- Eight VIC-II sprites as on the CBM 500, shown in the window of SIDTERM

Built and run on a VAX 4000 with VMS 5.5-2H4 and DEC C. The same executable
also runs on OpenVMS VAX 7.3. VAX C, GNU C and Alpha are prepared but have not
been tested.

## Installation without a compiler (VAX only)

The [releases](https://github.com/Humpelschnurz/cbmbasic-vms/releases) have the
ready-made program for VAX. It was built on VMS 5.5-2H4 and also ran on
OpenVMS VAX 7.3. It needs the run-time library of DEC C (`DECC$SHR.EXE` and
`CMA$TIS_SHR.EXE` in `SYS$SHARE`). Older versions of VMS have not been tried.

Unpack the ZIP file on the PC, copy `CBMBASIC_VAX.COM` to an empty directory on
the VAX with FTP in ASCII mode and type there:

    $ @CBMBASIC_VAX
    $ RUN CBMBASIC

## Installation from source

You need a C compiler on the VMS side. Copy the single file
[INSTALL.COM](INSTALL.COM) to an empty directory there, preferably with FTP in
ASCII mode. It contains all sources and checks that it arrived complete.

    $ @INSTALL
    $ RUN CBMBASIC

## Manuals

- English: [src/readme.txt](src/readme.txt), sound: [src/sid.txt](src/sid.txt),
  sprites: [src/sprites.txt](src/sprites.txt)
- Deutsch: [src/liesmich.txt](src/liesmich.txt), Ton: [src/sid_d.txt](src/sid_d.txt),
  Sprites: [src/sprites_d.txt](src/sprites_d.txt)

## Examples

In [src](src): `demo.bas` (tour of the commands), `mandel.bas` (Mandelbrot
set), `address.bas` (relative file), `screen.bas` (screen memory and `SYS`),
`jingle.bas`, `silent.bas` and `frogs.bas` (SID sound), `choir.bas` (three
animated frogs sing, with SID sound), `sprites.bas` (sprites), `chat.bas` (two users, one or two
nodes).

## Development

The interpreter also builds on Linux, which is how it is tested. Comments in
the sources are in German.

    cd src
    make
    python3 tests/run.py ./cbmbasic
    python3 tests/net.py ./cbmbasic

The VMS code path is tested against small stand-ins for the VMS routines. The
screen editor test and part of the sprite test run on that build; the editor test
needs pyte:

    gcc -w -DVMS -Dvms=1 -Dvax=1 -Itests/vmsstub -o cbmvms bas*.c tests/vmsstub/stub.c -lm
    python3 tests/editor.py ./cbmvms 1
    python3 tests/sprites.py ./cbmbasic ./cbmvms

After changing a source file, run `python3 mkinstall.py` in `src` and copy
`install.com` to `INSTALL.COM` in the top directory.

`python3 mkexe.py DIRECTORY`, also in `src`, packs a `CBMBASIC.EXE` fetched
from the VAX into the file for a release.

## Auf Deutsch

Ein Interpreter für Commodore BASIC 4.0 unter VMS auf der VAX. `INSTALL.COM`
auf die VAX kopieren und mit `@INSTALL` starten, alles Weitere steht in
[src/liesmich.txt](src/liesmich.txt). Ohne C-Compiler geht es mit dem fertigen
Programm aus den [Releases](https://github.com/Humpelschnurz/cbmbasic-vms/releases):
ZIP auf dem PC auspacken, `CBMBASIC_VAX.COM` auf die VAX kopieren (FTP, ASCII)
und dort `@CBMBASIC_VAX` eingeben.

## License

MIT, see [LICENSE](LICENSE). Copyright (c) 2026 Humpelschnurz.
