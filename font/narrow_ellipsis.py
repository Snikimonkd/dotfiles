"""Run with Python and fonttools after updating Iosevka Nerd Font in dist/."""

from pathlib import Path

from fontTools.ttLib import TTFont


for path in Path(__file__).with_name("dist").glob("IosevkaNerdFont-*.ttf"):
    with TTFont(path, recalcTimestamp=False) as font:
        width = font["hmtx"]["slash"][0]
        if font["hmtx"][font.getBestCmap()[0x2026]][0] == width:
            continue
        if font["hmtx"]["ellipsis.NWID"][0] != width:
            raise ValueError(f"{path}: expected a single-cell ellipsis")

        for table in font["cmap"].tables:
            if table.isUnicode() and 0x2026 in table.cmap:
                table.cmap[0x2026] = "ellipsis.NWID"
        font.save(path)
