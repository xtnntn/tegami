"""Finder layout for the Tegami installation postcard, in points."""

app = defines["app"]
files = [app]
symlinks = {"Applications": "/Applications"}
icon = app + "/Contents/Resources/Tegami.icns"
background = defines["card"]
format = "UDZO"
filesystem = "HFS+"
# Finder includes the title bar in its outer window height.
window_rect = ((200, 130), (720, 512))
default_view = "icon-view"
icon_size = 108
text_size = 14
icon_locations = {"Tegami.app": (170, 190), "Applications": (550, 190)}
