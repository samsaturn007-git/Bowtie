"""Finder layout for dmgbuild. Run from the repository root."""

app = "dist/Bowtie.app"
files = [app]
symlinks = {"Applications": "/Applications"}
icon = app + "/Contents/Resources/Bowtie.icns"
background = "Resources/Installer/Background.png"
window_rect = ((160, 130), (660, 400))
icon_locations = {"Bowtie.app": (168, 227), "Applications": (492, 227)}
icon_size = 112
text_size = 14
format = "UDZO"
filesystem = "HFS+"
