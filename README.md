# 🐧 ArkLinux

Configuración personal de Arch Linux con Hyprland y Lucid.

## Componentes
- Arch Linux
- Hyprland (configuración Lua)
- Lucid + Quickshell
- Fish y Kitty
- Iconos y lanzadores personalizados

## Configuraciones respaldadas
- .config/hypr
- .config/quickshell
- .config/fish
- .config/kitty
- .local/share/icons
- .local/share/applications
- paquetes/

## Instalación en otra computadora
Clonar este repositorio y restaurar las configuraciones.
Es necesario instalar las dependencias antes de iniciar Lucid.
Vista previa: `bash install.sh --dry-run`. Restauración: `bash install.sh --apply`.

## Seguridad
No incluye contraseñas, sesiones de cuentas ni archivos de juegos de forma intencional.

## Instalador ArkLinux v2

Comandos disponibles:

- `bash install.sh --check-deps`: comprobar dependencias.
- `bash install.sh --install-deps`: instalar dependencias con confirmación.
- `bash install.sh --dry-run`: simular la restauración.
- `bash install.sh --apply`: restaurar las configuraciones.

IMPORTANTE: probar primero en una instalación nueva de Arch Linux.
El instalador no configura automáticamente todos los servicios ni instala los juegos.

## ArkLinux v3

### Auditoria y servicios
- `bash install.sh --audit`: revisar dependencias, servicios, autoinicio y rutas.
- `bash install.sh --check-services`: consultar servicios.
- `bash install.sh --check-paths`: identificar rutas absolutas.
- `bash install.sh --enable-services`: habilitar servicios con confirmacion.

### Restauracion en otra PC
1. Instalar Arch Linux y Git.
2. Clonar el repositorio privado.
3. Ejecutar `bash install.sh --audit`.
4. Ejecutar `bash install.sh --install-deps` si faltan dependencias.
5. Ejecutar `bash install.sh --enable-services` si corresponde.
6. Ejecutar `bash install.sh --dry-run`.
7. Ejecutar `bash install.sh --apply` para restaurar con confirmacion.

El instalador adapta referencias de /home/daaln/ en archivos restaurados cuando cambia HOME.
No instala Arch Linux, controladores graficos, juegos ni bases de datos.
Revisar la compatibilidad de Hyprland Lua y el autoinicio de Lucid.
