#!/bin/sh
# ocr.sh PICTURE width:height:x:y    copies the words in that area
command -v tesseract >/dev/null || { rm -f "$1"; exec notify-send -u critical "Reading text needs tesseract" "Install tesseract and tesseract-data-eng"; }
langs=$(tesseract --list-langs 2>/dev/null | tail -n +2 | grep -vE '^(osd|equ)$' | paste -sd+)
# small letters read better when they are larger, and dark on light
light=$(ffmpeg -v error -i "$1" -vf "crop=$2,scale=1:1,format=gray" -frames:v 1 -f rawvideo - | od -An -tu1 | tr -d ' ')
[ "${light:-200}" -lt 110 ] && turn=,negate || turn=
text=$(ffmpeg -v error -i "$1" -vf "crop=$2,scale=iw*3:ih*3:flags=lanczos,format=gray$turn" -frames:v 1 -c:v png -f image2pipe - | tesseract stdin stdout -l "${langs:-eng}" --psm 6 2>/dev/null | sed -e 's/[[:space:]]*$//' -e '/./,$!d')
rm -f "$1"
if [ -n "$text" ]; then
    printf %s "$text" | wl-copy
    notify-send -a "Text from screen" -i edit-copy "Text copied" "$(printf %s "$text" | head -c 160)"
else
    notify-send -a "Text from screen" "No text found there" "Try an area with only the words in it"
fi
