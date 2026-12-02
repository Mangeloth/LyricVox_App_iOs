# LyricVox nativo para iOS (iOS 12 o superior) · 0.4.3

Un solo proyecto para todos los iPhone y iPad: el mínimo es iOS 12 y en equipos más nuevos corre el mismo código. Las mejoras que solo existen en iOS 13 o superior se agregan con `if #available(iOS 13.0, *)` y una alternativa para iOS 12; no hay un repo aparte (si algún día se sube el mínimo, se limpian esos bloques).

App 100 % nativa (Swift + UIKit), sin páginas web. Misma identidad visual (negro, naranja #FF6400, Barlow Semi Condensed y Atkinson Hyperlegible).

## Compilar
1. Sube el contenido de esta carpeta a un repositorio de GitHub (con GitHub Desktop).
2. Actions → «iOS nativo» → Run workflow.
3. Descarga el artefacto `LyricVox-nativo-ipa`, saca el `.ipa` y fírmalo con Sideloadly.
4. Si falla el compilado, descarga también `build.log` del mismo artefacto y envíalo: el código no se ha podido compilar todavía.

## Qué trae
- **Biblioteca**: carpetas y setlists, búsqueda, índice A–Z, orden por título/artista/tono/BPM/añadida/manual (con «Mover»), selección múltiple, nueva canción, pegar letra, importar/exportar con el selector de Archivos.
- **Editor**: todos los campos de LyricVox App, botones de sección, acordes y «Ver letra con acordes», duplicar en otro tono, buscar letra en LRCLIB, BPM y tono (Deezer/GetSongBPM), análisis de audio, «Primera línea al pulsar PLAY».
- **Setlists**: crear, copiar, candado, datos del evento, agregar/quitar/reordenar, usar en el escenario.
- **Escenario** (pestaña ESCENARIO, pantalla completa): ▶/❚❚, ▲▼ (mantén pulsado para saltar de sección), ⏮⏭ cambian de canción, Aa abre los ajustes, ✕ vuelve a la biblioteca.
- **Ajustes**: respaldo (exportar, respaldo completo con ajustes, importar, copias automáticas, aviso a los 7 días), letra y apariencia, rendimiento (modo ligero, introducción, FPS), clave de GetSongBPM, Deck (dirección, PIN, sincronizar, revisar).

## No incluido todavía
- Conexión con StageVox Pro (STG-NET) y «seguir la apariencia del Pro».
- Compilado y pruebas en un teléfono real.

La biblioteca nativa es independiente de la app web: para pasar canciones entre una y otra se usa el archivo de intercambio (Exportar / Importar).

## 0.5.1 · «A lo largo» en pt
- El slider «A lo largo» del editor de recorte ahora va en dp (en iOS, pt), igual que distancia al borde, ancho, alto, separación y grosor; antes estaba en %. Lo ya guardado se conserva igual (internamente sigue siendo la misma posición).

## 0.5.0 · Editor de recorte y contador circular
- Apariencia › Recorte › «Editar recorte…»: menú con scroll en el 80 % de la pantalla y franja viva del 20 % junto a la cámara (arrastra el aro con el dedo).
- Formas: Automático (aproximado con las zonas seguras: iOS no da la forma real), Círculo, Gota, Isla, Renglón, Notch. Sliders con botones − / + (mantener pulsado repite). Medidas por orientación; en iPhone sin recorte o en horizontal, zona virtual.
- Aro: Apagado / Solo pulso / Solo contador / Ambos; 2–8 tiempos por compás, se llena 1‑2‑3‑4 o un tiempo a la vez, intensidad, acento o blanco. La cuenta ENTRA usa el mismo aro.
- El acento del metrónomo sigue los tiempos por compás elegidos (4 por defecto).
- Sin compilar ni probar: este código Swift no se pudo compilar aquí; si falla, mándame `build.log`.

## 0.4.6 · Diálogos propios al estilo StageVox
- `Dlg.swift`: `DAlert`/`DAction` sustituyen a `UIAlertController`/`UIAlertAction` en toda la app (avisos, confirmaciones, pedir texto, listas que antes eran hojas de acción, «buscando…/analizando…»). Misma API, así que la lógica de las pantallas no cambió.
- Lenguaje de las ventanas (i) de StageVox: vidrio oscuro cálido, borde de acento, título en acento con mayúsculas espaciadas, botones de solo contorno (gris neutro, acento principal, rojo peligro). Escenario = esquinas redondeadas con halo; Panel = casi rectas; Minimal = rectas con filete fino.
- El teclado empuja la tarjeta; tocar fuera cierra (menos «trabajando…»); anillo de progreso dibujado (sin SF Symbols, iOS 12).
- Sin compilar todavía (Swift): primera revisión en GitHub Actions.

## 0.4.5 · Arreglo de compilación
- 0.4.4 no compilaba: al reescribir `AppDelegate.swift` se perdió la clase `RootTabs` (error «cannot find RootTabs in scope» en GitHub Actions). Restaurada tal cual estaba en 0.4.3.

## 0.4.4 · Introducción con vida
- **Introducción viva**: la firma «Mike's Customs» estaba en 337 px y se escalaba sin suavizado (de ahí el aspecto de pixel art); ahora va en alta resolución (1348 px) con filtrado, y se «escribe» con borde suave y una luz que la acompaña. El destello final dejó de ser un signo de suma: es una estrella de cuatro puntas con brillo, rayo horizontal y giro lento, más tres destellos pequeños sobre las letras. Estelas de brasas suavizadas (curvas, halo + núcleo + punta brillante), resplandor cálido al nacer LYRICVOX y barrido de luz sobre el nombre.
- **Intro corta** ya no es una imagen fija: usa la misma coreografía desde el destello y más rápida (~2.8 s).
- Se quitó «Veracruz» de la marca en Ajustes: queda «Mike's Customs».

Nada de esto se ha compilado aún (Swift): primera revisión en GitHub Actions.

## 0.4.3 · Editor «letra primero»
- Al editar una canción desaparece la barra de navegación (Escenario / Biblioteca / Ajustes) y vuelve al guardar y salir.
- Título y artista en una fila; carpeta, tono, modo, BPM, desfase, duración y notas quedan plegados tras «▾ DATOS» (resumen en una línea; abiertos si la canción es nueva).
- La letra ocupa el resto de la pantalla. Barra de cristal abajo con LETRA, BPM · TONO, AUDIO y ACORDES; sube con el teclado. Duplicar, Cargar en el escenario y Borrar pasan al menú ⋯.
- La barra de cristal sigue el estilo (Escenario redondeada, Panel con borde, Minimal plana). iconos dibujados y desenfoque clásico: funciona desde iOS 12.
- Sin compilar ni probar en teléfono.

## 0.4.2 · Notch, barras y estilos
- Barras superior e inferior translúcidas (cristal oscuro): el fondo animado llega al notch, a la isla y al borde inferior. En iOS 26 o superior se deja el cristal del sistema.
- Editor de canción con fondo animado.
- Escenario: con notch, título a un lado y Aa al otro (antes caía a la disposición normal); la sección se muestra solo si cabe.
- Halo del recorte sin borde duro (elipse que se desvanece).
- Iconos de control según el estilo: Escenario = tecla blanda con relleno; Panel = tecla de chasis con borde e icono en contorno; Minimal = solo el icono, fino. Aa sigue el estilo.
- Sin compilar ni probar en teléfono; no hay compilador de Swift aquí.

## 0.4.1 · Introducción completa
- «Completa» usa la animación original (torbellino, destello, LYRICVOX + APP, firma Mike's Customs con brillo y estrella). «Corta» queda como estaba. Un toque la salta.

## 0.4.0 · Paridad con Android 0.5.7
- Escenario es una pestaña (barra visible, sin ✕); la letra arranca arriba; iconos de control dibujados; arrastra el dedo para subir/bajar línea en POR LÍNEA.
- Cuenta «ENTRA» compacta (últimos 4 tiempos, ritmo cada tiempo / cada 2), halo recortado a la zona del recorte con tamaño y posición ajustables; fondo que nace del recorte apagado por defecto.
- Los 3 estilos (Escenario, Panel, Minimal) cambian toda la interfaz; fondo animado detrás de todas las pantallas.
- Biblioteca: ＋ carpeta/setlist, ＋ dentro de carpeta = canción/pegar letra, «Más» = importar/ejemplo; editor «Guardar»; «▶ Al escenario».
- Aa del Escenario solo muestra ajustes del Escenario. Deck oculta tras «Funciones experimentales» (Ajustes › Avanzado).
- Introducción al abrir la app con los logos oficiales (Assets: LogoLyricVox, LogoMikes).
- Sin compilar ni probar en teléfono; solo revisión de sintaxis.

## 0.3.0 · Enlace con WearVox y recorte de pantalla
- Hub.swift: cliente WebSocket propio sobre NWConnection (iOS 12), mismo protocolo que Android (ver docs de Android: role=lv, qt→pair→tok, cmd/gq/lib, hb).
- QRScanVC.swift: lector de QR (AVFoundation). Pide permiso de cámara (NSCameraUsageDescription ya está en Info.plist).
- CutFx.swift: Cutout.rect aproxima notch (190×34 pt) e isla (125×37 pt, y=11) con las zonas seguras; efectos de luz, pulso, onda y aro.
- Ajustes: «Enlace con WearVox» arriba; la Deck queda en «Experimental». Letra y apariencia: sección «Recorte de pantalla».
- Sin compilar: la primera compilación en GitHub Actions dirá qué ajustar.
