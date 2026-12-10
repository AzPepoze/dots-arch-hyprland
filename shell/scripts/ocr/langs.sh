# Sourced by OCR scripts. Sets OCR_LANGS to every installed Tesseract language, "+"-joined.
# osd only detects orientation/script; it is not a language to read.
OCR_LANGS=$(tesseract --list-langs 2>/dev/null | awk 'NR>1 && $1!="osd" {print $1}' | paste -sd+)
OCR_LANGS=${OCR_LANGS:-eng}
