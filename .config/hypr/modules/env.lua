-------------------------------
---- ENVIRONMENT VARIABLES ----
-------------------------------

hl.env("XCURSOR_SIZE", "24")
-- needs the matching icon theme installed; Quickshell falls back without it
-- hl.env("QS_ICON_THEME", "FairyWren_Light")
-- needs the aosp-cursors package
-- hl.env("XCURSOR_THEME", "aosp-cursors")
hl.env("QT_QPA_PLATFORMTHEME", "qt6ct")

-- set from lucid settings > environment
hl.env("XCURSOR_THEME", "sweet-cursors")
hl.env("QS_ICON_THEME", "FairyWren_Dark")

hl.env("XDG_DATA_DIRS", os.getenv("HOME") .. "/.local/share/flatpak/exports/share:/var/lib/flatpak/exports/share:/usr/local/share:/usr/share")
