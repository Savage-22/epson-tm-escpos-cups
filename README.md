# epson-tm-escpos-cups

Driver de CUPS para **impresoras térmicas de tickets ESC/POS por USB** (Epson TM-T88 y compatibles de 80 mm y 58 mm) en Linux. Permite **imprimir boletas y tickets desde el navegador** (Ctrl+P) o desde cualquier programa que imprima en PDF.

> 🇬🇧 *CUPS driver for USB ESC/POS thermal receipt printers (Epson TM-T88 and 80/58 mm compatibles). Lets you print receipts from any browser or app. Works on regular and image-based/read-only distros (Fedora Silverblue, Bazzite, etc.). See [English summary](#english-summary).*

## ¿Por qué existe?

Epson no incluye drivers de sus impresoras de tickets en los repositorios de las distribuciones Linux. Sin driver, la impresora solo entiende comandos ESC/POS directos. Si le llega un PDF desde el navegador, imprime el contenido del archivo como texto, una hoja llena de "código".

Este driver convierte el PDF en una imagen ESC/POS:

1. Dibuja cada página con **Ghostscript** con suavizado (antialiasing), para que las letras no salgan gruesas ni empastadas.
2. La ajusta al ancho imprimible del papel (72 mm en papel de 80 mm, 48 mm en papel de 58 mm).
3. **Recorta los espacios en blanco** y une todas las páginas en **un solo ticket continuo**.
4. Corta el papel al final del trabajo (se puede desactivar).

Solo usa programas que vienen con casi cualquier distribución: **CUPS**, **Ghostscript** y **Python 3**. No hace falta compilar nada.

## Distribuciones compatibles

| Distribución | Estado | Dónde se instala el filtro |
|---|---|---|
| **Fedora Workstation 45** | ✅ **Probado** con Epson TM-T88V | `/usr/lib/cups/filter` |
| Fedora (otras versiones), RHEL, Rocky, Alma | 🟡 Debería funcionar | `/usr/lib/cups/filter` |
| Ubuntu, Debian, Linux Mint, Pop!_OS, Zorin | 🟡 Debería funcionar | `/usr/lib/cups/filter` |
| Arch, Manjaro, EndeavourOS | 🟡 Debería funcionar | `/usr/lib/cups/filter` |
| openSUSE Tumbleweed / Leap | 🟡 Debería funcionar | `/usr/lib/cups/filter` |
| **Fedora Silverblue, Kinoite, Sway Atomic** | 🟡 Soportado, no probado aún | `/usr/local/lib/escpos-cups` |
| **Bazzite, Aurora, Bluefin** (Universal Blue) | 🟡 Soportado, no probado aún | `/usr/local/lib/escpos-cups` |
| NixOS | ❌ No soportado por el instalador | — |
| ChromeOS, SteamOS (sin modificar) | ❌ No es posible instalar drivers de CUPS | — |

"Debería funcionar" quiere decir que esas distribuciones usan el mismo CUPS, Ghostscript y Python, pero nadie lo ha probado todavía. Si lo pruebas, [abre un issue](../../issues) contando cómo te fue, aunque haya funcionado.

### Distribuciones de solo lectura (Silverblue, Bazzite, Kinoite…)

En estas distribuciones `/usr` es de **solo lectura**, así que no se puede copiar nada a `/usr/lib/cups/filter`. El instalador lo detecta (por `/run/ostree-booted` o porque esa carpeta no se puede escribir) y:

- instala el filtro en **`/usr/local/lib/escpos-cups`**, que en estos sistemas apunta a `/var/usrlocal`, se puede escribir y se mantiene después de las actualizaciones;
- escribe la **ruta absoluta** del filtro en el PPD de la impresora, algo que CUPS permite;
- le pone al filtro la etiqueta **SELinux `bin_t`** para que CUPS pueda ejecutarlo.

**No hace falta `rpm-ostree install` ni reiniciar.** Ghostscript y Python 3 ya vienen en la imagen base de Silverblue y Bazzite.

## Impresoras compatibles

| Modelo de driver (`--model`) | Impresoras | Resolución | Ancho imprimible | Estado |
|---|---|---|---|---|
| `epson-tm-t88-80mm` | Epson TM-T88IV, **TM-T88V**, TM-T88VI, TM-T70 | 180 dpi | 512 puntos (72 mm) | ✅ TM-T88V probada |
| `escpos-80mm-203dpi` | Epson TM-T20/T20II/T20III, TM-T82, TM-m30; clones de 80 mm (Xprinter, 3nStar, Bixolon, POS-80…) | 203 dpi | 576 puntos (72 mm) | 🟡 No probado |
| `escpos-58mm-203dpi` | Clones de 58 mm (POS-58, Xprinter XP-58, Goojprt…) | 203 dpi | 384 puntos (48 mm) | 🟡 No probado |

El modelo se elige solo: las impresoras **TM-T88** usan `epson-tm-t88-80mm` y todas las demás `escpos-80mm-203dpi`. Si tu impresora es de 58 mm o el ticket sale desplazado o cortado, indica el modelo con `--model`.

## Instalación

1. Conecta la impresora por USB y enciéndela.
2. Instala las dependencias, si no las tienes:

   ```sh
   # Fedora / RHEL
   sudo dnf install cups ghostscript python3 git
   # Ubuntu / Debian / Mint
   sudo apt install cups ghostscript python3 git
   # Arch
   sudo pacman -S cups ghostscript python git
   # openSUSE
   sudo zypper install cups ghostscript python3 git
   # Silverblue / Bazzite / Kinoite: no hace falta, ya vienen incluidas
   ```

3. Descarga el driver e instálalo:

   ```sh
   git clone https://github.com/Savage-22/epson-tm-escpos-cups.git
   cd epson-tm-escpos-cups
   sudo ./install.sh
   ```

4. **Cierra el navegador por completo y vuelve a abrirlo.** Hasta entonces sigue usando la lista de impresoras que tenía guardada.

Es normal que aparezca este aviso; no es un error:

```
lpadmin: Printer drivers are deprecated and will stop working in a future version of CUPS.
```

### Opciones del instalador

```sh
sudo ./install.sh --model escpos-58mm-203dpi   # elegir modelo
sudo ./install.sh --uri 'usb://EPSON/TM-T20?serial=XXXX'  # elegir impresora (ver: lpinfo -v)
sudo ./install.sh --name Caja1                 # nombre de la impresora en el sistema
sudo ./install.sh --no-default                 # no ponerla como predeterminada
./install.sh --dry-run                         # mostrar qué haría, sin cambiar nada
```

Si hay varias impresoras USB conectadas, el instalador muestra una lista para que elijas.

## Imprimir desde el navegador

En Chrome, Brave, Edge, Firefox o Vivaldi presiona **Ctrl+P** y elige:

| Opción | Valor recomendado |
|---|---|
| Destino | Tu impresora (por ejemplo `TM-T88V`). Si no aparece, haz clic en **"Ver más…"** |
| Tamaño del papel | **80 x 297 mm**. Para tickets muy largos, 80 x 1000 mm. Se recorta el espacio en blanco sobrante |
| Márgenes | **Ninguno** o Mínimo |
| Encabezados y pies de página | **Desactivado** |
| Darkness (Más opciones) | `Normal`. Usa `Dark` si sale pálido y `Light` si sale muy cargado |
| Cut paper at end | `Yes`. Usa `No` si tu impresora no tiene cortador |

**Consejo para quien programa la boleta:** usa `@page { size: 80mm auto; margin: 0 }` en el CSS de impresión y letra de **10 pt o más**. A 180–203 dpi, la letra más pequeña no se lee bien en ninguna impresora térmica.

## Solución de problemas

| Problema | Solución |
|---|---|
| La impresora no aparece en el navegador | Cierra el navegador **por completo** y ábrelo de nuevo. Comprueba que aparezca con `lpstat -p` |
| Sale "código" o texto raro | La impresora está configurada sin este driver (cola *raw*). Vuelve a ejecutar `sudo ./install.sh` |
| No imprime nada | Revisa que no esté pausada: `lpstat -p`. Actívala con `sudo cupsenable NOMBRE` (pasa si se desconectó mientras imprimía) |
| Letras gruesas o empastadas | Elige `Darkness: Light` |
| Sale pálido o se pierden las líneas finas | Elige `Darkness: Dark`. Revisa que el papel no esté al revés: la cara que imprime se oscurece al rascarla con la uña |
| El ticket sale desplazado o cortado a los lados | Usaste un modelo con otra resolución. Prueba `--model escpos-80mm-203dpi` o `epson-tm-t88-80mm` |
| Sale borroso aunque cambies la oscuridad | Limpia el cabezal con alcohol isopropílico, con la impresora apagada |

Para ver qué está haciendo CUPS: `journalctl -u cups -f` mientras imprimes.

## Desinstalar

```sh
sudo ./uninstall.sh
```

Elimina las impresoras que usan este driver y el filtro.

## Cómo funciona

```
Navegador ──PDF──▶ CUPS ──▶ pdftoescpos ──ESC/POS──▶ backend usb ──▶ impresora
                              │
                              ├─ gs -sDEVICE=pgmraw (gris con antialiasing)
                              ├─ umbral → 1 bit (Darkness)
                              ├─ recorte de márgenes en blanco + unión de páginas
                              └─ GS v 0 (imagen raster) + GS V (corte)
```

| Archivo | Para qué sirve |
|---|---|
| `filter/pdftoescpos` | Filtro de CUPS en Python 3. Lee la resolución y el ancho desde el PPD (`*EscposDpi`, `*EscposDots`, `*EscposPaperWidth`) |
| `ppd/*.ppd` | Un archivo por modelo: tamaños de papel, opciones y ruta del filtro (`@FILTER@` se reemplaza al instalar) |
| `install.sh` / `uninstall.sh` | Instalación y desinstalación |

Para añadir un modelo nuevo, copia un PPD y cambia `EscposDpi`, `EscposDots` y `EscposPaperWidth` (en puntos tipográficos, mm × 72 / 25.4).

## English summary

- **What:** CUPS filter + PPDs that turn PDFs into ESC/POS raster (`GS v 0`) for USB thermal receipt printers, with anti-aliased rendering, blank trimming, page joining and auto-cut.
- **Install:** `git clone … && cd epson-tm-escpos-cups && sudo ./install.sh` (auto-detects the USB printer; `--model`, `--uri`, `--name`, `--dry-run`). Then fully restart your browser.
- **Distros:** tested on Fedora Workstation 45 with an Epson TM-T88V. It should work on any distro with CUPS 2.x, Ghostscript and Python 3. On **image-based / read-only `/usr` distros** (Silverblue, Kinoite, Bazzite, Aurora, Bluefin) the filter goes to `/usr/local/lib/escpos-cups` (→ `/var/usrlocal`), is referenced by absolute path from the PPD and labelled SELinux `bin_t`. No layering, no reboot.
- **Models:** `epson-tm-t88-80mm` (180 dpi, 512 dots), `escpos-80mm-203dpi` (576 dots), `escpos-58mm-203dpi` (384 dots).

## Licencia

[MIT](LICENSE)
