# Propuestas para README y CHANGELOG del Equipo 18

Material preparado en `dev-b` para que el equipo revise el orden de despliegue, la comparación de versiones y los resultados defensivos.

## Texto propuesto para el README compartido

### Orden y conexiones

1. En `Lee\LeeLeeVon`, ejecutá la creación y la carga de `01_Database` para preparar `TallerAutomotriz`.
2. Ejecutá `02_Seguridad/01`–`04` en la principal. Suministrá las claves en el alta inicial mediante el contexto de sesión documentado.
3. Ejecutá `03_Respaldo/01`–`04` en la principal. La simulación y la restauración apuntan a `TallerAutomotriz_PruebaRecuperacion`. Dejá la copia restaurada para la línea base.
4. En `04_Interoperabilidad`, iniciá Docker. Ejecutá `01` y `02` en `127.0.0.1,14332`; ejecutá `03`, `04` y `05` en `Lee\LeeLeeVon`.
5. Coordiná el despliegue y la prueba de roles para `05_ObjetosProgramables` con Gean. Los procedimientos y triggers dependen de las tablas de `01_Database`; la vista precede a `sp_HistorialVehiculo` y la tabla de auditoría al trigger de órdenes.
6. En `06_Automatizacion`, iniciá Mailpit, ejecutá `01`–`04` y verificá el servicio de Agent. `05` requiere habilitación expresa en la sesión y dispara un aviso real en el laboratorio. `06` consulta las evidencias.
7. En `07_Monitoreo`, tomá primero las mediciones normales (`07` general y `08` sobre la copia histórica confirmada). Para concurrencia, iniciá `01`, después `04` en una sesión observadora, `02` en A y `03` en B. Cerrá con `05` y `06`.
8. Coordiná `08_Optimizacion` y `09_Documentacion` con Gean. Si la optimización ya está aplicada, reproducí la medición inicial en la copia del respaldo histórico indicado en el README de monitoreo.

### Comparación propuesta de 1.0 y 2.0

| Área | Versión 1.0 | Versión 2.0 |
| --- | --- | --- |
| Acceso | Esquema funcional y datos de prueba | Roles diferenciados y pruebas positivas y negativas |
| Recuperación | Carga reproducible | Respaldos con checksum, recuperación aislada y verificación por contenido |
| Interoperabilidad | Datos locales | Catálogo remoto de solo lectura disponible mediante un sinónimo local |
| Automatización | Tareas manuales | Job diario con tres pasos y aviso de fallo en Mailpit |
| Monitoreo | Observación puntual | Línea base reconstruida, diagnóstico de bloqueos y captura de Extended Events |
| Objetos programables y rendimiento | Sin extensiones de 2.0 | Presentar las mediciones y los objetos de A una vez validado el despliegue conjunto |

## Texto propuesto para el CHANGELOG compartido

- Seguridad: pruebas que exigen `229`, informan el mensaje completo y revierten las operaciones de prueba. Las claves de alta se suministran por sesión.
- Respaldo: simulación repetible en la copia, verificación con `THROW` y documentación de recuperación y retención.
- Interoperabilidad: semilla que completa cargas parciales, remapeo de SID SQL y guía de Docker, conexiones y sinónimo.
- Automatización y Database Mail: Job diario a las 03:00, fallo de prueba recuperado y entrega nuevamente confirmada en Mailpit.
- Monitoreo: consultas DMV, línea base en una copia histórica y prueba UPDATE contra UPDATE con Extended Events y cierre verificado.
- Integración pendiente: definir acceso a la vista y procedimientos, retirar las rutas directas que evaden las validaciones, y ejecutar la defensa conjunta.

## Coordinación con Gean

La restauración temporal del backup histórico permitió desplegar los siete objetos y ejecutar las pruebas de `05_ObjetosProgramables` con sus scripts originales, redirigidos a la copia en memoria. Se confirmó `50030` en la prueba de stock insuficiente. La copia temporal se retiró al terminar.

| Objeto de A | Dependencia y comprobación |
| --- | --- |
| `AuditoriaOrden` | Tabla que recibe el historial de cambios de `OrdenTrabajo`. El trigger de auditoría se instaló después de la tabla. |
| `fn_EstadoStock` | Función escalar sobre existencia y mínimo. La prueba devolvió `Bajo` para 2/5 y `Agotado` para 0/5. |
| `vw_HistorialVehiculo` | Lee `Vehiculo`, `Cliente`, `OrdenTrabajo`, `OrdenServicio`, `Servicio` y `Tecnico`. |
| `sp_HistorialVehiculo` | Valida la placa en `Vehiculo` y consulta `vw_HistorialVehiculo`. |
| `sp_CambiarEstadoOrden` | Lee y actualiza `OrdenTrabajo`. Sus cambios válidos activan el trigger de auditoría. |
| `trg_OrdenRepuesto_Stock` | Se ejecuta sobre `OrdenRepuesto` y ajusta `Repuesto`. La prueba de stock insuficiente devolvió `50030`. |
| `trg_OrdenTrabajo_Auditoria` | Se ejecuta sobre `OrdenTrabajo` y registra eventos en `AuditoriaOrden`. |

Con los roles actuales, ambos usuarios obtuvieron `0` para lectura de la vista y ejecución del procedimiento de historial. Operación obtuvo `0` para ejecutar `sp_CambiarEstadoOrden` y `1` para actualizar la tabla. En el laboratorio, el procedimiento rechazó `EnDiagnostico → Entregada` con `50024`. La cuenta de operación logró esa misma transición por `UPDATE` directo antes del `ROLLBACK`. En la misma transacción de laboratorio, operación también pudo insertar una orden nueva directamente en estado Entregada. El ROLLBACK revirtió ambas pruebas.

Acordar con Gean y con el equipo qué campos puede consultar cada rol, qué procedimiento usa para registrar y cambiar estados, y qué permisos directos se retiran al desplegar los objetos en la principal. Validar juntos el reporte de repuestos, que hoy incluye los `Agotado` cuando su mínimo es positivo, aunque `fn_EstadoStock` los distinga de `Bajo`. Esta propuesta deja el README y CHANGELOG compartidos para revisión del equipo.
