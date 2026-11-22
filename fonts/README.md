# Terminal font

`terminal.ttf` is **PxPlus IBM VGA 9x16** from VileR's
[The Ultimate Oldschool PC Font Pack](https://int10h.org/oldschool-pc-fonts/)
(v2.2), licensed **CC BY-SA 4.0**. It's a pixel-outline font, so its import
settings (`terminal.ttf.import`) turn off antialiasing, hinting and subpixel
positioning to keep it crisp.

`Main.gd` sizes the font so one grid cell is 12px wide (`TARGET_CHAR_W`) and
derives the cell height from it, so any monospace TTF dropped in as
`terminal.ttf` works without code changes. Box-drawing characters, the block
cursor and Morse dots/dashes are drawn as geometry, not glyphs, so they don't
depend on the font at all. If the file is missing, Godot's built-in font is
used.
