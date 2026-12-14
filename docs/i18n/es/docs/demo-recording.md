# Compilación de demostración y guion de grabación de video de funciones

[English](../../../demo-recording.md) · [简体中文](../../zh-CN/docs/demo-recording.md) · [繁體中文](../../zh-TW/docs/demo-recording.md) · [日本語](../../ja/docs/demo-recording.md) · [Français](../../fr/docs/demo-recording.md) · **Español**

Actualizado: 2026-11-14. Este documento explica el propósito del modo de compilación `demo`, cómo compilarlo y un recorrido central de demostración listo para grabar.

## 1. Qué es la compilación de demostración

`entry/build-profile.json5` define una opción de compilación `demo` (`DEMO_MODE=true`), y el archivo raíz `build-profile.json5` agrega `demo` a `buildModeSet`.

- En una compilación de demostración, `ApiClient` no envía ninguna solicitud de red; todas las llamadas a `/api/v1` son respondidas por `entry/src/main/ets/demo/DemoCloud.ets` utilizando rutas y esquemas de carga útil reales de WAVE-cloud con latencia simulada realista.
- La interfaz es idéntica a la compilación de producción, sin marcas de agua de «simulación/demostración»; la pantalla de inicio de sesión rellena previamente la cuenta de demostración `wave_team`.
- Los recursos de imagen provienen del conjunto de entrenamiento de drones `yolo26` local de WAVE-client (`entry/src/main/resources/base/media/demo_uav_*.jpg`), y los cuadros delimitadores provienen de las etiquetas YOLO correspondientes, de modo que la anotación automática y los cuadros de detección en vivo se alinean con precisión con los drones en el encuadre.
- Tanto las compilaciones `debug` como `release` mantienen `DEMO_MODE=false`; `scripts/release/check-release-readiness.ps1` exige que `DEMO_MODE` sea `false` en la opción de compilación `release`.

**Límite de uso**: La compilación de demostración está destinada exclusivamente a grabar videos de presentación de funciones. El progreso del entrenamiento, las métricas, los costos, las anotaciones y los resultados de inferencia mostrados en pantalla son generados por la nube de demostración integrada y no representan entrenamiento, facturación ni inferencia reales en la nube. Al publicar videos externamente, etiquételos conforme a los estándares de evidencia del equipo (por ejemplo, indicando claramente «Demostración de funciones») y nunca cite material de demostración como mediciones de referencia reales.

## 2. Compilación e instalación

```powershell
cd D:\GitHub\WAVE\repos\WAVE-app
.\hvigorw.bat assembleHap --mode module -p product=default -p module=entry@default -p buildMode=demo --no-daemon
```

Instalar en un emulador en ejecución (también puede elegir `demo` en el menú desplegable Build Mode de DevEco Studio y pulsar Run directamente):

```powershell
$hdc = 'E:\DevEco Studio\sdk\default\openharmony\toolchains\hdc.exe'
& $hdc install -r .\entry\build\default\outputs\default\entry-default-signed.hap
& $hdc shell aa start -a EntryAbility -b com.wavecloud.mobile
```

Nota: El estado de la nube de demostración reside en memoria y **se restablece en cada arranque en frío** (se borran las imágenes recién subidas y los trabajos de entrenamiento creados). Detenga por completo la aplicación y ábrala en frío de forma limpia antes de grabar.

## 3. Flujo principal de demostración (~3 min 30 s)

| Segmento | Tiempo | Acciones | Aspectos visuales destacados |
|---|---|---|---|
| ① Inicio y acceso | 0:00–0:15 | Abrir la App → pulsar «Iniciar sesión» (cuenta prellenada) | Pantalla de bienvenida de marca, pantalla de inicio de sesión con degradado |
| ② Resumen en la nube | 0:15–0:30 | Pausar 3 s en Inicio, deslizar hacia arriba | Insignia de nube en línea, contadores de proyectos/imágenes/tareas, trabajo de entrenamiento activo «Inspección de líneas eléctricas», actividad reciente |
| ③ Recolección en campo | 0:30–1:05 | «Captura en campo» → «Elegir del álbum» (8 fotos preseleccionadas) → «Agregar 8» → «Subir 8» | Marcas de verificación por foto al subir (~5 s) → «IA en la nube anotando automáticamente» (~4 s) → 8 imágenes, 8 objetivos, cuadros de objetos pequeños superpuestos en las miniaturas |
| ④ Entrenamiento en la nube en un clic | 1:05–1:35 | «Entrenar modelo con nuevos datos» → pulsar «Siguiente» en los pasos → «Enviar a entrenamiento en la nube» → «Confirmar envío» | Conjunto de datos actualizado a 1,292 imágenes; YOLO26-S recomendado; Ascend 910B, costo estimado ¥4.99; pipeline de 6 etapas |
| ⑤ Monitor de entrenamiento en vivo | 1:35–2:40 | Permanecer en el detalle del Job, desplazarse hacia abajo a mitad del proceso | En cola → Asignar Ascend 910B → Sincronizar datos → Entrenamiento época por época (anillo de progreso, 6 métricas, curvas mAP/Loss en tiempo real) → Evaluar → Exportar ONNX → Publicar; tarjeta verde «Modelo publicado como servicio de inferencia en la nube» |
| ⑥ Detección en vivo | 2:40–3:20 | «Iniciar detección en vivo» → desplazarse hasta abajo, pulsar «Iniciar» → volver al visor, alternar fuentes de video «Campo de entrenamiento» / «Vista general del campus» / «Corredor eléctrico» | Nuevo modelo seleccionado automáticamente (etiquetado como «Más reciente»); LIVE, 5 FPS, latencia en la nube ~30 ms; detección de objetivos duales y objetivos pequeños a distancia |
| ⑦ Cierre | 3:20–3:35 | Volver a Inicio → «Yo» | La actividad reciente muestra «Servicio de inferencia publicado»; el historial de facturación refleja el gasto de este entrenamiento |

Tomas de apoyo opcionales: resumen de recursos y divisiones de versiones de conjuntos de datos en «Proyectos»; filtrado en «Tareas»; pausa/reanudación en los detalles del Job.

## 4. Ajustes de ritmo

Las duraciones del entrenamiento se controlan mediante constantes de nivel superior y `trainMs()` en `DemoCloud.ets`: cola 2.5 s, asignación 2.2 s, sincronización 2 s, evaluación 2.6 s, exportación 3 s; la etapa de entrenamiento dura `epochs × 550 ms`, acotada entre 24 y 60 segundos. Seleccionar «50 épocas» en el asistente acorta la etapa de entrenamiento a ~28 segundos durante la grabación.

La detección en vivo funciona por defecto a 5 FPS; el visor hace un acercamiento lento para simular grabación a mano alzada. Los cuadros delimitadores se renderizan con un mínimo de 22 vp para que los objetivos pequeños a distancia sigan siendo legibles.

## 5. Archivos relacionados

- `entry/src/main/ets/theme/WaveTheme.ets`: sistema de diseño (paleta del logotipo, tipografía, radios, colores de estado)
- `entry/src/main/ets/components/WaveWidgets.ets`: insignias de estado y componentes de barra de progreso
- `entry/src/main/ets/demo/DemoCloud.ets`, `DemoMedia.ets`: motor de la nube de demostración e índice de recursos multimedia
- `entry/src/main/ets/services/ApiClient.ets`: redirige las llamadas a la nube de demostración cuando `DEMO_BUILD` está habilitado
