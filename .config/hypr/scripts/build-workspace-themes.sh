#!/usr/bin/env bash

# Gera o cache de cores uma vez por wallpaper.
# Uso: bash build-workspace-themes.sh [dark|light]

set -euo pipefail

BASE_DIR="$HOME/.config/hypr"
WALL_DIR="$HOME/Imagens/hyprlandWallpapers"
CONFIG="$BASE_DIR/workspace-matugen.toml"
CACHE_DIR="$HOME/.cache/hypr/workspace-themes/${1:-dark}"
OUTPUT="/tmp/hypr-workspace-colors.json"
HYPR_OUTPUT="/tmp/hypr-workspace-colors.lua"
KITTY_OUTPUT="/tmp/hypr-workspace-kitty.conf"
VSCODE_OUTPUT="/tmp/hypr-workspace-vscode-colors"
VSCODE_JSON_OUTPUT="/tmp/hypr-workspace-vscode-colors.json"
MODE="${1:-dark}"

declare -A WALLPAPERS=(
	[1]="aestheric2.jpg"
	[2]="cerydra1.jpg"
	[3]="kita.png"
	[4]="toki.png"
	[5]="cute.jpg"
	[6]="shana.jpg"
	[7]="goth.jpg"
	[8]="aestheric.jpeg"
	[9]="cerydra2.jpg"
	[10]="sparxie.jpg"
	[11]="ellen.jpg"
	[12]="kita.png"
)

command -v matugen >/dev/null || {
	echo "matugen não encontrado" >&2
	exit 1
}

mkdir -p "$CACHE_DIR"

for workspace in "${!WALLPAPERS[@]}"; do
	wallpaper="$WALL_DIR/${WALLPAPERS[$workspace]}"
	cache="$CACHE_DIR/$workspace.json"
	hypr_cache="$CACHE_DIR/$workspace.lua"
	kitty_cache="$CACHE_DIR/$workspace.kitty.conf"
	vscode_cache="$CACHE_DIR/$workspace.vscode-colors"
	vscode_json_cache="$CACHE_DIR/$workspace.vscode-colors.json"

	if [[ -f "$cache" && -f "$hypr_cache" && -f "$kitty_cache" && -f "$vscode_cache" && -f "$vscode_json_cache" \
		&& "$cache" -nt "$wallpaper" && "$hypr_cache" -nt "$wallpaper" \
		&& "$kitty_cache" -nt "$wallpaper" \
		&& "$vscode_cache" -nt "$wallpaper" && "$vscode_json_cache" -nt "$wallpaper" ]]; then
		echo "workspace $workspace: cache já atual"
		continue
	fi

	[[ -f "$wallpaper" ]] || {
		echo "wallpaper não encontrado: $wallpaper" >&2
		exit 1
	}

	echo "workspace $workspace: gerando $MODE"
	matugen image "$wallpaper" --mode "$MODE" --config "$CONFIG" --quiet
	cp "$OUTPUT" "$cache"
	cp "$HYPR_OUTPUT" "$hypr_cache"
	cp "$KITTY_OUTPUT" "$kitty_cache"
	cp "$VSCODE_OUTPUT" "$vscode_cache"
	cp "$VSCODE_JSON_OUTPUT" "$vscode_json_cache"
done

echo "Cache pronto em: $CACHE_DIR"
