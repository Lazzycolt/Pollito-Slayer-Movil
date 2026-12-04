# Pollito Slayer Móvil

**Clicker incremental 3D para celular.** Tocás la pantalla para que un pollito boxeador le pegue a jefes marinos gigantes, juntás oro, mejorás tu gallinero y cortás la rutina con minijuegos.

Trabajo para la materia **Dispositivos Móviles (Taller de Desarrollo de Videojuegos Móviles)**, UPSO, 2026.
Autores: **Fabricio Mejías, Ignacio Gomez, Bruno Brusadin**.

<p align="center">
  <img src="Docs/Capturas/combate.jpg" width="200" alt="Combate con la pestaña Mejoras abierta">
  <img src="Docs/Capturas/jefe.jpg" width="200" alt="Pelea contra un jefe">
  <img src="Docs/Capturas/combo_swipes.jpg" width="200" alt="Minijuego de combo de swipes">
  <img src="Docs/Capturas/prestigio.jpg" width="200" alt="Menú de prestigio">
</p>

Más capturas en [`Docs/Capturas/`](Docs/Capturas/).

| | |
|---|---|
| Género | Incremental / clicker con minijuegos |
| Motor | Godot 4.7 (GL Compatibility, Jolt Physics) |
| Plataforma | Android, en vertical |
| Controles | Tap y swipe |
| Monetización | Videos con recompensa, siempre opcionales (AdMob) |
| Versión actual | 1.6 |

## Cómo se juega

1. Tocá la pantalla y el pollito golpea al enemigo.
2. Cada fase tiene grupos de sardinas y, al final, un jefe con 30 segundos de tiempo. Si se acaba el tiempo, volvés a la primera pelea de la fase.
3. Los enemigos sueltan oro. Con el oro mejorás los edificios:
   - **Gallinero:** más daño por toque.
   - **Ring:** más oro por enemigo.
4. La **energía** se gasta en minijuegos cortos, como el combo de swipes, y se recarga sola con el tiempo (también con el juego cerrado).
5. Desde la fase 5 podés hacer **prestigio**: reiniciás la partida a cambio de gemas, que compran mejoras permanentes.
6. Cada día podés girar la **ruleta diaria** y cobrar el **premio por racha** si entrás días seguidos.
7. Si querés, podés ver un video para ganar oro, recargar la energía, girar otra vez la ruleta o recuperar la racha. Nunca es obligatorio.

Los jefes, en orden: Foca Retriever, Queen Mermati, Oficial Javier Miguel y Orca Nostra.

## Qué tiene

- Combate por toque con números de daño, golpes críticos, vibración, partículas y sacudida de cámara
- Cuatro jefes con intro y temporizador
- Mejoras con oro, energía con recarga por tiempo y prestigio con 5 mejoras permanentes
- Minijuego de combo de swipes
- HUD con pestañas y tutorial con consejos la primera vez que se juega
- Ruleta diaria y premio por racha de días seguidos
- Videos con recompensa de AdMob
- Analíticas de juego con Talo
- Guardado automático, pausa y opciones de volumen, vibración y tutorial

## Abrir el proyecto

1. Instalar [Godot 4.7](https://godotengine.org/download).
2. En Godot: **Importar** y elegir el `project.godot` de esta carpeta.
3. Ejecutar con **F5**.

En la PC, el clic hace lo mismo que tocar la pantalla. Los videos muestran un anuncio de prueba propio, porque AdMob solo funciona en Android.

## Exportar a Android

1. Instalar las plantillas de export de Godot 4.7, Java 17 y el Android SDK. Del SDK hacen falta estos paquetes (desde Android Studio: **SDK Manager > SDK Tools**, o por consola con `sdkmanager`):
   - Android SDK Build-Tools 36 (`build-tools;36.0.0`)
   - Android SDK Platform-Tools (`platform-tools`)
   - Android SDK Platform 36 (`platforms;android-36`)
   - Android SDK Command-line Tools

   Las rutas se configuran en **Editor > Configuración del editor > Exportar > Android**. Cada PC tiene las suyas, porque no se guardan en el proyecto:
   - **Android SDK Path:** normalmente `C:\Users\<usuario>\AppData\Local\Android\Sdk`
   - **Java SDK Path:** la carpeta del JDK 17

   Si al abrir Godot aparece `Unable to open Android 'build-tools' directory`, la ruta del SDK está mal o falta el paquete Build-Tools.
2. **Proyecto > Instalar plantilla de compilación de Android.** Crea la carpeta `android/`, que no se sube al repositorio. Hace falta porque AdMob se agrega al APK con **Gradle build**.
3. El plugin de AdMob ya está en `addons/admob`. Si falta la librería de Android: **Proyecto > Herramientas > AdMob Manager > Android > Download & Install**.
4. **Proyecto > Exportar > Android.** El preset ya trae Gradle build, `min_sdk` 24, los permisos necesarios y el paquete `com.lazzycolt.pollitoslayermovil`. El APK sale en `../builds/`, fuera del repositorio.

Los anuncios usan los IDs de prueba de Google: se ven con la marca "Test Ad" y no generan pagos.

## Estructura

```
Escenas/        Menú de inicio, combate, jefes, pollito y minijuegos
Scripts/        Lógica del juego: combate y economía, HUD, menús, guardado, anuncios
Assets/         Modelos, texturas, materiales, efectos e interfaz
Animaciones/    Animaciones generadas (.res); no se editan a mano
Herramientas/   Generador de las animaciones procedurales
Audio/          Efectos y música (provisorios)
addons/admob/   Plugin de AdMob de Poing Studios
Docs/           Documentos del proyecto (Godot no la importa)
```

## Documentos

- [Game Design Document](Docs/GDD_Pollito_Slayer_Movil.pdf) (también en [Word](Docs/GDD_Pollito_Slayer_Movil.docx))
- [One pager](Docs/OnePager_Pollito_Slayer_Movil.pdf)
- [Planilla de balance](Docs/Balance_Pollito_Slayer_Movil.xlsx): vida y oro por fase, costos de mejoras

## Créditos

- Música y efectos de sonido: Ignacio Gomez
- Partículas: [Particle Pack de Kenney](https://kenney.nl) (CC0)
- Fuentes: [Lilita One](https://fonts.google.com/specimen/Lilita+One) y [Nunito](https://fonts.google.com/specimen/Nunito) (SIL Open Font License). Las licencias están en `Assets/UI/Fonts/`.
- Analíticas: [Talo](https://trytalo.com)
- Anuncios: [Godot AdMob](https://github.com/poingstudios/godot-admob-plugin) de Poing Studios
- Motor: [Godot Engine](https://godotengine.org)
