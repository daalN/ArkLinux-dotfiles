#!/usr/bin/env bash
# ArkLinux - Restaurador seguro de configuraciones y dependencias (v3)
# No cambia nada sin un modo explicito y una confirmacion.
set -Eeuo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
MODE="${1:---dry-run}"

usage() {
  cat <<'HELP'
ArkLinux - restaurador de configuraciones

  bash install.sh                 Muestra lo que se restauraria (sin cambios)
  bash install.sh --dry-run       Igual que arriba
  bash install.sh --apply         Restaura, previa confirmacion y con respaldos
  bash install.sh --check-deps    Revisa paquetes necesarios, sin cambios
  bash install.sh --install-deps  Instala paquetes faltantes, previa confirmacion
  bash install.sh --check-services Consulta los servicios del sistema
  bash install.sh --enable-services Habilita servicios, previa confirmacion (PC nueva)
  bash install.sh --check-paths   Busca rutas fijas del equipo original
  bash install.sh --audit         Diagnostico general, sin cambios
  bash install.sh --help          Muestra esta ayuda

--install-deps utiliza sudo pacman -Syu: puede actualizar todo Arch Linux.
--enable-services utiliza sudo systemctl enable --now, solo con confirmacion.
--apply adapta referencias /home/daaln/ en archivos de texto RESTAURADOS
si el HOME del nuevo equipo es diferente; NO reinstala juegos ni sus datos.
Se recomienda usarlo en una instalacion nueva de Arch Linux.
HELP
}

case "$MODE" in
  --dry-run|--apply|--check-deps|--install-deps|--check-services|--enable-services|--check-paths|--audit) ;;
  -h|--help) usage; exit 0 ;;
  *) usage >&2; exit 2 ;;
esac
if (( $# > 1 )); then usage >&2; exit 2; fi
if [[ ! -f /etc/arch-release ]]; then
  echo 'ERROR: este restaurador fue creado para Arch Linux.' >&2
  exit 1
fi
if [[ $EUID -eq 0 ]]; then
  echo 'ERROR: no ejecutes este script con sudo o como root.' >&2
  exit 1
fi

# Diagnosticos y servicios separados de la restauracion de archivos.
service_report() {
  local unit enabled active
  for unit in NetworkManager.service accounts-daemon.service power-profiles-daemon.service bluetooth.service; do
    if systemctl list-unit-files --no-legend --no-pager "$unit" 2>/dev/null | grep -qE "^${unit}[[:space:]]"; then
      enabled="$(systemctl is-enabled "$unit" 2>/dev/null || true)"
      active="$(systemctl is-active "$unit" 2>/dev/null || true)"
      printf '  %-29s enabled=%-10s active=%s\n' "$unit" "${enabled:-unknown}" "${active:-unknown}"
    else
      printf '  %-29s NO ENCONTRADO\n' "$unit"
    fi
  done
  echo '  Nota: Bluetooth inactivo puede ser normal si no hay adaptador.'
  echo '  upower y portales suelen activarse mediante D-Bus; no se habilitan aqui.'
}

path_report() {
  echo '== Rutas absolutas del usuario antiguo (archivos del respaldo) =='
  local found=0 f
  while IFS= read -r -d '' f; do
    if [[ -f "$f" && ! -L "$f" ]] && grep -IlFq -- '/home/daaln/' "$f" 2>/dev/null; then
      printf '  %s\n' "${f#"$ROOT"/}"
      found=1
    fi
  done < <(find "$ROOT/.config" "$ROOT/.local" "$ROOT/.icons" -type f -print0 2>/dev/null)
  if [[ "$found" -eq 0 ]]; then
    echo '  Sin coincidencias con /home/daaln/.'
  fi
  echo '  NOTA: en una PC nueva los programas externos y juegos se reinstalan aparte.'
}

autostart_report() {
  echo '== Referencias de arranque en Hyprland (requiere revision) =='
  local f
  if [[ -d "$ROOT/.config/hypr" ]]; then
    # Estas lineas pueden contener comentarios o ejemplos; no confirman que QS arranque.
    grep -RniE --include='*.lua' 'quickshell|(^|[^a-zA-Z])qs([^a-zA-Z]|$)|awww|hypridle|polkit|autostart' "$ROOT/.config/hypr" 2>/dev/null | head -45 || true
  fi
  echo '  Nota: encontrar una referencia no garantiza que el autoinicio funcione.'
}

if [[ "$MODE" == --check-services || "$MODE" == --enable-services || "$MODE" == --audit ]]; then
  if [[ "$MODE" == --audit ]]; then
    echo '== Dependencias principales =='
    count=0; missing=0
    if [[ -f "$ROOT/paquetes/escritorio.txt" ]] && command -v pacman >/dev/null 2>&1; then
      while IFS= read -r package || [[ -n "$package" ]]; do
        [[ -z "$package" || "$package" == \#* ]] && continue
        count=$((count + 1))
        if ! pacman -Qq -- "$package" >/dev/null 2>&1; then
          printf '  FALTA: %s\n' "$package"
          missing=$((missing + 1))
        fi
      done < "$ROOT/paquetes/escritorio.txt"
      printf '  Paquetes: %d | Faltantes: %d\n' "$count" "$missing"
    else
      echo '  Falta paquetes/escritorio.txt o pacman.'
    fi
    echo
  fi
  echo '== Servicios de ArkLinux =='
  if command -v systemctl >/dev/null 2>&1; then
    service_report
  else
    echo '  No se encuentra systemctl.'
    if [[ "$MODE" == --enable-services ]]; then exit 1; fi
  fi
  if [[ "$MODE" == --check-services ]]; then
    echo 'SIMULACION: no se modificaron servicios.'
    exit 0
  fi
  if [[ "$MODE" == --enable-services ]]; then
    echo
    echo 'ATENCION: en la PC NUEVA se habilitaran NetworkManager, accounts-daemon y power-profiles-daemon.'
    echo 'Revisa antes si ya utilizas otro servicio de red o gestion de energia.'
    printf 'Escribe SERVICIOS para continuar: '
    read -r answer
    if [[ "$answer" != SERVICIOS ]]; then
      echo 'Cancelado, sin cambios.'
      exit 0
    fi
    for unit in NetworkManager.service accounts-daemon.service power-profiles-daemon.service; do
      if systemctl list-unit-files --no-legend --no-pager "$unit" 2>/dev/null | grep -qE "^${unit}[[:space:]]"; then
        sudo systemctl enable --now "$unit"
      else
        printf 'FALTA EL SERVICIO: %s (instala sus dependencias antes)\n' "$unit"
      fi
    done
    printf 'Activar Bluetooth tambien? (s/N): '
    read -r answer
    if [[ "$answer" == s || "$answer" == S ]]; then
      if systemctl list-unit-files --no-legend --no-pager bluetooth.service 2>/dev/null | grep -qE '^bluetooth.service[[:space:]]'; then
        sudo systemctl enable --now bluetooth.service
      else
        echo 'bluetooth.service no esta instalado.'
      fi
    fi
    echo 'Servicios procesados. Comprueba su estado con --check-services.'
    exit 0
  fi
  echo
  autostart_report
  echo
  path_report
  echo
  echo 'Diagnostico finalizado. Ningun archivo ni servicio fue modificado.'
  exit 0
fi

if [[ "$MODE" == --check-paths ]]; then
  path_report
  echo 'SIMULACION: no se modificaron archivos.'
  exit 0
fi

# Comprobar o instalar dependencias por separado, sin tocar las dotfiles.
if [[ "$MODE" == --check-deps || "$MODE" == --install-deps ]]; then
  list="$ROOT/paquetes/escritorio.txt"
  if [[ ! -f "$list" ]]; then
    printf 'ERROR: falta el archivo de dependencias: %s\n' "$list" >&2
    exit 1
  fi
  if ! command -v pacman >/dev/null 2>&1; then
    echo 'ERROR: pacman no esta disponible.' >&2
    exit 1
  fi

  declare -a missing=()
  declare -A seen=()
  total=0
  while IFS= read -r package || [[ -n "$package" ]]; do
    package="${package%$'\r'}"
    [[ -z "$package" || "$package" == \#* ]] && continue
    if [[ ! "$package" =~ ^[a-zA-Z0-9_+@.\-]+$ ]]; then
      printf 'ERROR: nombre de paquete no valido: %q\n' "$package" >&2
      exit 1
    fi
    if [[ -n "${seen[$package]+yes}" ]]; then continue; fi
    seen[$package]=1
    total=$((total + 1))
    if pacman -Qq -- "$package" >/dev/null 2>&1; then
      printf '  OK:     %s\n' "$package"
    else
      printf '  FALTA:  %s\n' "$package"
      missing+=("$package")
    fi
  done < "$list"
  if (( total == 0 )); then
    echo 'ERROR: lista de dependencias vacia.' >&2
    exit 1
  fi
  printf '\nPaquetes en lista: %d | Faltantes: %d\n' "$total" "${#missing[@]}"
  if [[ "$MODE" == --check-deps ]]; then
    echo 'SIMULACION: no se instalo nada.'
    exit 0
  fi
  if (( ${#missing[@]} == 0 )); then
    echo 'Ya estan instaladas todas las dependencias de esta lista.'
    exit 0
  fi
  if ! command -v sudo >/dev/null 2>&1; then
    echo 'ERROR: falta sudo; instala las dependencias manualmente.' >&2
    exit 1
  fi
  printf '%s\n' '' \
    'AVISO: se ejecutara sudo pacman -Syu --needed con los paquetes faltantes.' \
    'En Arch Linux -Syu puede actualizar tambien otros paquetes del sistema.'
  printf 'Escribe INSTALAR para continuar: '
  read -r answer
  if [[ "$answer" != INSTALAR ]]; then
    echo 'Cancelado. No se instalaron paquetes.'
    exit 0
  fi
  sudo pacman -Syu --needed -- "${missing[@]}"
  printf '%s\n' 'Dependencias procesadas. Queda verificar servicios y restaurar configuraciones.'
  exit 0
fi

if [[ ! -d "$ROOT/.config/hypr" || ! -d "$ROOT/.config/quickshell" ]]; then
  echo 'ERROR: faltan .config/hypr o .config/quickshell en el repositorio.' >&2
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
# Solo se adaptaran los archivos COPIADOS por este proceso.
copied_config_files=()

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
  case "$rel" in
    .config/*|.local/share/applications/*|.icons/*)
      copied_config_files+=("$dest") ;;
  esac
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

# Adaptar rutas solo en archivos de configuracion recien copiados.
# No se modifica ningun archivo del repositorio ni archivos ajenos al respaldo.
adapted=0
if [[ "$HOME" != /home/daaln && ${#copied_config_files[@]} -gt 0 ]]; then
  if command -v python3 >/dev/null 2>&1; then
    adapted="$(printf '%s\0' "${copied_config_files[@]}" | python3 -c '
import os, sys
old = b"/home/daaln/"
new = (sys.argv[1].rstrip("/") + "/").encode()
count = 0
for raw in sys.stdin.buffer.read().split(b"\0"):
    if not raw:
        continue
    path = os.fsdecode(raw)
    if os.path.islink(path):
        continue
    with open(path, "rb") as f:
        data = f.read()
    if old in data and b"\0" not in data:
        with open(path, "wb") as f:
            f.write(data.replace(old, new))
        count += 1
print(count)
' "$HOME")"
  else
    echo 'AVISO: python3 no esta instalado; revisa manualmente las rutas /home/daaln/.'
  fi
fi

printf '\nRestauracion de archivos finalizada.\n'
printf '  Archivos copiados: %s\n  Archivos anteriores respaldados: %s\n  Enlaces omitidos: %s\n' \
  "$copied" "$backed_up" "$skipped_links"
printf '  Archivos con rutas adaptadas: %s\n' "$adapted"
printf '  Carpeta de respaldo: %s\n' "$BACKUP"
echo
printf '%s\n' 'Puedes revisar dependencias: bash install.sh --check-deps' \
  'Revisar rutas a juegos y aplicaciones externas que NO estan incluidos en el respaldo.' \
  'Reiniciar sesion despues de comprobar la configuracion.'
