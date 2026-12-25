#!/bin/bash
# Rend plusieurs scènes, trois Blender à la fois : rendre.sh <dossier> <échelle> <échantillons> scène…
SP=$1; K=$2; E=$3; shift 3
printf '%s\n' "$@" | xargs -P 3 -I{} sh -c '"/c/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b -P blender/page/scenes.py -- {} "'$SP'" '$K' '$E' 2>&1 | grep -E "Error|line [0-9]" | grep -v HIP; echo {} fini'
