-- Brightness of the screen and the keyboard
hl.bind("XF86MonBrightnessUp",  hl.dsp.exec_cmd("~/.config/quickshell/scripts/light.sh up"),                  { locked = true, repeating = true, description = "Media: Brighten screen" })
hl.bind("XF86MonBrightnessDown",hl.dsp.exec_cmd("~/.config/quickshell/scripts/light.sh down"),                  { locked = true, repeating = true, description = "Media: Dim screen" })
hl.bind("XF86KbdBrightnessUp",   hl.dsp.exec_cmd("brightnessctl -q -d '*::kbd_backlight' set 20%+"), { locked = true, repeating = true, description = "Media: Brighten keyboard" })
hl.bind("XF86KbdBrightnessDown", hl.dsp.exec_cmd("brightnessctl -q -d '*::kbd_backlight' set 20%-"), { locked = true, repeating = true, description = "Media: Dim keyboard" })
