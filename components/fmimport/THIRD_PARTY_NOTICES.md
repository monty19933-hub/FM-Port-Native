# Prior art and attribution

`fm-import` is an independent C++20 implementation. It contains no game data.
The following preservation research and MIT-licensed projects informed table
locations, validation probes, and PlayStation pixel interpretation:

- [fmlib-cpp](https://github.com/forbidden-memories-coding/fmlib-cpp), commit
  `0a952ec0e27cdaf0e08931cc5e27b0b089432aa5`: USA SLUS/WA_MRG table offsets
  and packed fusion/equipment structures. Copyright 2017-2019 Forbidden
  Memories Coding; code snippets credited upstream to Neto Rpg and RyuuzakiL5.
- [YGOFM-gamedata](https://github.com/sg4e/YGOFM-gamedata), commit
  `bd91b5b0568059ec38555a3994c30a5068dc3dda`: independent catalog/count and
  Blue-Eyes validation reference. Copyright 2020 sg4e.
- [YGOFM-BGEx](https://github.com/xan1242/YGOFM-BGEx), commit
  `0601c390825982a64248607816eaf3560d91991d`: PS1 RGB555/CLUT interpretation.
  Copyright 2023 Lovro Pleše.
- [Data Crystal ROM map](https://datacrystal.tcrf.net/wiki/Yu-Gi-Oh!_Forbidden_Memories/ROM_map):
  corroborating NTSC-U ROM offsets and password/cost examples.
- [yfm3](https://github.com/antoineol/yfm3), commit
  `2b7c338c6aed93e3f5cedd0be6075ca12217a518`, was consulted as public prior
  art for the documented USA WA_MRG image-record geometry. No yfm3 source code
  is included here.

The first three repositories are licensed under the MIT License:

> Permission is hereby granted, free of charge, to any person obtaining a copy
> of this software and associated documentation files (the "Software"), to deal
> in the Software without restriction, including without limitation the rights
> to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
> copies of the Software, and to permit persons to whom the Software is furnished
> to do so, subject to the following conditions:
>
> The above copyright notice and this permission notice shall be included in all
> copies or substantial portions of the Software.
>
> THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
> IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
> FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
> AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
> LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
> OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
> SOFTWARE.

Yu-Gi-Oh!, Forbidden Memories, and original game content are the property of
their respective rights holders. This component is not endorsed by Konami.

