# Supported disc format

The first supported revision is the canonical USA `SLUS_014.11` image.

| Property | Value |
| --- | --- |
| Track | One `MODE2/2352` data track |
| Raw sectors | 220,184 |
| BIN bytes | 517,872,768 |
| SHA-256 | `6e22494a45bf50fa2d239cd3819a57163a5f9b91e0365babc3e101509b5c3a7c` |
| Main executable | `SLUS_014.11`, LBA 24, 1,902,592 bytes |
| Main gameplay data | `DATA/WA_MRG.MRG`, LBA 10,102, 37,748,736 bytes |
| Models/scenes | `DATA/MODEL.MRG`, LBA 28,534, 351,019,008 bytes |

A raw sector contains 24 bytes before the 2048-byte Form 1 user payload. Form 2
sectors contain 2324 user bytes and cannot be preserved by flattening the disc
to a 2048-byte ISO. `MASTER.XA` and `MOVIE.STR` therefore retain raw-sector
mappings or raw copies in the private cache.

Known fixed retail data includes 722 cards, 39 duelists, and 25,131 decoded
fusion entries. The fixed tables are useful for parity and existing-slot mods;
they are not evidence that the retail executable can safely accept card 723.

`MODEL.MRG`, `SU.MRG`, and `SD_SE.DAT` are not claimed as fully decoded. Their
formats must be correlated with CD reads, RAM destinations, and GPU/SPU traces
before semantic or native-parity claims are added.

