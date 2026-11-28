# KAMI INK — Filo del Pergamino

Videojuego **Hack & Slash 3D en Tercera Persona / Isométrico Dinámico** desarrollado en **Godot 4.7 (`GL Compatibility` / WebGL2)** con estética de pintura japonesa *Sumi-e* (paleta estricta de papel pergamino, tinta negra y acentos carmesí), geometría 3D esculpida proceduralmente y audio japonés sintetizado por código.

## Controles
- `WASD` / Flechas: Mover a Kuro
- `Clic Izquierdo` / `J`: Combo de Katana de 3 golpes
- `Clic Derecho` / `K`: **Parry Perfecto** (cuando el ataque enemigo brilla en **rojo carmesí**)
- `Espacio` / `Shift`: Paso de Tinta (Dash con *i-frames*)
- `Q`: **Corte del Envaine (*Iaijutsu*)** con la barra de Tinta llena
- `Esc`: Pausa y Opciones

## Los 4 Pergaminos
1. **Pergamino I — Puente de los Cerezos**
2. **Pergamino II — Patio de los Torii**
3. **Pergamino III — Bambusal de la Niebla**
4. **Pergamino IV — Santuario del Sello** (Jefe Final: *El Shogun de Tinta*)

## Exportación Web (HTML5 para itch.io)
El proyecto incluye `export_presets.cfg` preconfigurado para Web single-threaded (`variant/thread_support=false`):

```bash
godot --headless --path . --export-release "Web" build/web/index.html
```
