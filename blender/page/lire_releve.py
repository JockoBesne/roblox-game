"""Relit dans le journal de Studio le dernier relevé imprimé par relever.luau : python lire_releve.py <dossier>/arenes.json"""
import base64
import glob
import os
import re
import sys

for log in sorted(glob.glob(os.path.expandvars(r"%LOCALAPPDATA%\Roblox\logs\*Studio*.log")), key=os.path.getmtime)[::-1][:8]:
    t = open(log, encoding="utf-8", errors="ignore").read()
    fins = re.findall(r"(PAGEJEU\d{10})FIN\|(\d+)\|(\d+)", t)
    if fins:
        marque, n, taille = max(fins)
        lignes = dict(re.findall(marque + r"\|(\d{5})\|([A-Za-z0-9+/=]+)", t))
        s = "".join(lignes.get(f"{i:05d}", "") for i in range(1, int(n) + 1))
        if len(s) == int(taille):
            open(sys.argv[1], "wb").write(base64.b64decode(s, validate=True))
            sys.exit(print(sys.argv[1], len(s) * 3 // 4, "octets"))
sys.exit("relevé introuvable ou incomplet dans le journal (attendre quelques secondes et relancer)")
