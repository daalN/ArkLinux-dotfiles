#!/usr/bin/env bash
# ArkLinux - Restaurador seguro de configuraciones (v1)
# No instala paquetes ni modifica el sistema hasta usar --apply.
set -Eeuo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
MODE="${1:---dry-run}"

usage() {
  cat <<'HELP'
ArkLinux - restaurador de configuraciones

  bash install.sh                 Muestra lo que se restauraria (sin cambios)
  bash install.sh --dry-run       Igual que arriba
  bash install.sh --apply         Restaura, previa confirmacion y con respaldos
  bash install.sh --help          Muestra esta ayuda

No instala paquetes ni modifica configuraciones del sistema (root).
Se recomienda usarlo en una instalacion nueva de Arch Linux.
HELP
}

case "$MODE" in
  --dry-run|--apply) ;;
  -h|--help) usage; exit 0 ;;
  *) usage >&2; exit 2 ;;
esac
if (( $# > 1 )); then usage >&2; exit 2; fi
if [[ ! -f /etc/arch-release ]]; then
  echo 'ERROR: este restaurador fue creado para Arch Linux.' >&2
  exit 1
fi
if [[ ! -d "$ROOT/.config/hypr" || ! -d "$ROOT/.config/quickshell" ]]; then
  echo 'ERROR: faltan .config/hypr o .config/quickshell en el repositorio.' >&2
  exit 1
fi
if [[ $EUID -eq 0 ]]; then
  echo 'ERROR: no ejecutes este script con sudo o como root.' >&2
  exit 1
fi

CONFIG_DIRS=(
  .config/hypr
  .config/quickshell
  .config/fish
  .config/kitty
  .config/gtk-3.0
  .config/gtk-4.0
  .local/share/icons
  .local/share/applications
  .icons/default
)

printf '\n== ArkLinux - Restauracion segura ==\n'
printf 'Origen:  %s\nDestino: %s\nModo:    %s\n\n' "$ROOT" "$HOME" "$MODE"

for path in "${CONFIG_DIRS[@]}"; do
  if [[ -d "$ROOT/$path" ]]; then
    n="$(find "$ROOT/$path" -type f | wc -l)"
    printf '  %-34s %s archivos\n' "$path" "$n"
  fi
done
for theme in FairyWren_Dark FairyWren_Light; do
  if [[ -f "$ROOT/assets/icons/$theme.tar.gz" ]]; then
    printf '  %-34s %s\n' "assets/icons/$theme.tar.gz" 'tema comprimido'
  fi
done
if [[ -f "$ROOT/assets/wallpapers/fondo-actual.jpg" ]]; then
  printf '  %-34s %s\n' 'assets/wallpapers/fondo-actual.jpg' 'fondo de pantalla'
else
  echo '  NOTA: aun no hay fondo-actual.jpg en el respaldo; se omitira.'
fi

echo
if [[ "$MODE" == --dry-run ]]; then
  echo 'SIMULACION: no se cambio ningun archivo.'
  echo 'Para restaurar en otra PC: bash install.sh --apply'
  exit 0
fi

printf '%s\n' 'AVISO: se copiaran configuraciones a tu HOME.' \
  'Los archivos existentes que cambien se guardaran en un respaldo.' \
  'No se instalaran programas ni se iniciara Hyprland o Lucid.'
printf 'Escribe RESTAURAR para continuar: '
read -r answer
if [[ "$answer" != 'RESTAURAR' ]]; then
  echo 'Cancelado. No se modifico ningun archivo.'
  exit 0
fi

BACKUP="$HOME/.local/share/ArkLinux/backups/$(date +%Y%m%d-%H%M%S)-$$"
mkdir -p -- "$BACKUP"
copied=0
backed_up=0
skipped_links=0

# Devuelve error si una carpeta del camino de destino es un symlink.
ensure_safe_parents() {
  local current="$HOME" part
  local relative="${1%/*}"
  local -a parts
  IFS='/' read -r -a parts <<< "$relative"
  for part in "${parts[@]}"; do
    [[ -z "$part" ]] && continue
    current="$current/$part"
    if [[ -L "$current" ]]; then
      printf 'ERROR: carpeta de destino es enlace simbolico: %s\n' "$current" >&2
      return 1
    fi
  done
}

copy_one() {
  local src="$1" rel="$2"
  local dest="$HOME/$rel" bkp="$BACKUP/$rel"
  if [[ -L "$src" ]]; then
    printf 'AVISO: se omite enlace simbolico del respaldo: %s\n' "$rel"
    skipped_links=$((skipped_links + 1))
    return 0
  fi
  [[ -f "$src" ]] || return 0
  ensure_safe_parents "$rel"
  if [[ -f "$dest" && ! -L "$dest" ]] && cmp -s -- "$src" "$dest"; then
    return 0
  fi
  if [[ -e "$dest" || -L "$dest" ]]; then
    mkdir -p -- "$(dirname -- "$bkp")"
    cp -a -- "$dest" "$bkp"
    backed_up=$((backed_up + 1))
  fi
  mkdir -p -- "$(dirname -- "$dest")"
  cp -a --remove-destination -- "$src" "$dest"
  copied=$((copied + 1))
}

copy_tree() {
  local src_dir="$1" dest_rel="$2" file sub
  [[ -d "$src_dir" ]] || return 0
  while IFS= read -r -d '' file; do
    sub="${file#"$src_dir"/}"
    copy_one "$file" "$dest_rel/$sub"
  done < <(find "$src_dir" \( -type f -o -type l \) -print0)
}

for path in "${CONFIG_DIRS[@]}"; do
  copy_tree "$ROOT/$path" "$path"
done

# Descomprimir en un directorio temporal primero; nunca sobre las carpetas activas.
tmpdir="$(mktemp -d)"
trap 'rm -rf -- "$tmpdir"' EXIT
for theme in FairyWren_Dark FairyWren_Light; do
  archive="$ROOT/assets/icons/$theme.tar.gz"
  if [[ -f "$archive" ]]; then
    mkdir -p -- "$tmpdir/$theme"
    tar -xzf "$archive" -C "$tmpdir"
    if [[ ! -d "$tmpdir/$theme" ]]; then
      printf 'ERROR: estructura inesperada en %s\n' "$archive" >&2
      exit 1
    fi
    copy_tree "$tmpdir/$theme" ".local/share/icons/$theme"
  fi
done

if [[ -f "$ROOT/assets/wallpapers/fondo-actual.jpg" ]]; then
  copy_one "$ROOT/assets/wallpapers/fondo-actual.jpg" 'Pictures/Wallpapers/ArkLinux/fondo-actual.jpg'
fi

printf '\nRESTauracion de archivos finalizada.\n'
printf '  Archivos copiados: %s\n  Archivos anteriores respaldados: %s\n  Enlaces omitidos: %s\n' \
  "$copied" "$backed_up" "$skipped_links"
printf '  Carpeta de respaldo: %s\n' "$BACKUP"
echo
printf '%s\n' 'Pendiente: instalar Hyprland, Quickshell/Lucid y sus dependencias.' \
  'Revisar rutas /home/daaln/ en lanzadores, dock y fondo de pantalla.' \
  'Reiniciar sesion despues de comprobar la configuracion.'
