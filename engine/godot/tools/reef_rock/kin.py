"""kin.py: which family of colours a coral of the garden belongs to, by its file's name (cover.py paints with it, tools/blockout/garden_coats.py chooses with it)."""
import os, re
KIN = (('salmon|rose|pink', 'rose'), ('lilac|violet|bluebell|lavender', 'violet'), ('mint|teal|green|sage', 'green'), ('gold|ochre|cream', 'gold'))


def family(file): f = os.path.basename(file); return next((v for p, v in KIN if re.search(p, f)), None)
