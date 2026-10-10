"""DMG Finder config — HalleyMac Beta.

Usa dmgbuild per costruire il .DS_Store senza Finder o AppleScript GUI
sui runner GitHub Actions. Le icone sono quelle vere del filesystem.
"""
import os
from pathlib import Path

app = os.path.abspath(defines["app"])
background_path = os.path.abspath(defines["background"])
app_name = os.path.basename(app)

if not os.path.isdir(app):
    raise RuntimeError(f"App non presente: {app}")
if not os.path.isfile(background_path):
    raise RuntimeError(f"Sfondo DMG mancante: {background_path}")

files = [app]
symlinks = {"Applications": "/Applications"}
volume_name = "HalleyMac 0.5 Beta"
format = "UDZO"
size = "128M"
filesystem = "HFS+"

# Non usiamo badge_icon: richiederebbe PyObjC e non aggiunge nulla.
# L'icona del programma viene estratta dal bundle senza alterazioni.
icon = str(Path(app, "Contents", "Resources", "AppIcon.icns"))

# TIFF multi-risoluzione 600x400pt + 1200x800px per display Retina.
background = background_path
window_rect = ((180, 120), (600, 400))
default_view = "icon-view"
show_toolbar = False
show_status_bar = False
show_tab_view = False
show_pathbar = False
show_sidebar = False
show_icon_preview = False

arrange_by = None
icon_size = 96
text_size = 12
label_pos = "bottom"
icon_locations = {
    app_name: (145, 210),
    "Applications": (455, 210),
}
