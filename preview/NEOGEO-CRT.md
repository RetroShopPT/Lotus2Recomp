# NeoGeo presentation compatibility

The NeoGeo Scanlines and NeoGeo CRT modes port the presentation-overlay
formula used in the local Neo Drift Out and Metal Slug iPad recomp projects.
Their shared NeoGeoRecomp src/window_sdl.c files were byte-identical:
SHA-256 3c6bb2bf3d0c30bea030a3ed44c4bb5ef6436c6c9ca7ceabded44bee6692dd25.

Reference: sp00nznet/neodriftout and sp00nznet/metalslug, NeoGeoRecomp
MIT-licensed window backend, with the local optional iOS filter.
The port implements the 18% sin-squared scanline attenuation, 6% RGB
mask and 10% radial vignette on the Metal fragment path. At intensity 1
the multiplier uses the original 8-bit quantization. Intensity 0 bypasses
the effect. The reference overlay is adapted to the game's viewport and
source line count, so aspect-ratio letterboxing stays untouched. SDL and
Metal channel rounding can differ by one 8-bit value. CPU, audio, timing
and framebuffer contents are unchanged.

NeoGeo CRT at 100% is the default. Pixel perfect and the previous classic
monitor mode remain available. Synthetic GPU tests compare both NeoGeo
styles against a separate CPU reference at 2x, 2.5x and 3x.

Original license notice follows.

MIT License

Copyright (c) 2026 sp00nznet

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
