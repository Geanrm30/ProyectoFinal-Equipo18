# CHANGELOG

Todos los cambios relevantes del proyecto se registran aquí.

## [2.0] – Base de datos administrada y optimizada

### Agregado
- **Seguridad** (`02_Seguridad`): logins, usuarios, roles y permisos de mínimo privilegio. Las claves
  de alta se suministran por parámetros de sesión. Pruebas de operación permitida y denegada.
- **Respaldo y recuperación** (`03_Respaldo`): respaldo completo con `CHECKSUM`, simulación de pérdida
  en una copia, restauración y verificación por contenido, con la estrategia de retención documentada.
- **Interoperabilidad** (`04_Interoperabilidad`): instancia remota en Docker, autenticación dedicada,
  linked server `TALLER_REMOTO`, sinónimo `dbo.ProveedoresExternos` y pruebas de conectividad.
- **Objetos programables** (`05_ObjetosProgramables`): función `fn_EstadoStock`, vista
  `vw_HistorialVehiculo`, procedimientos `sp_HistorialVehiculo` (consulta parametrizada),
  `sp_CambiarEstadoOrden` y `sp_RegistrarOrden` (modificación con validaciones), triggers
  `trg_OrdenRepuesto_Stock` (regla de negocio) y `trg_OrdenTrabajo_Auditoria` (auditoría), y la tabla
  de soporte `AuditoriaOrden`. Pruebas con una y varias filas.
- **Automatización** (`06_Automatizacion`): Job `TallerAutomotriz_MantenimientoNocturno` de tres pasos
  con horario diario a las 03:00, ejecución manual y programada, fallo controlado (error 52053)
  diagnosticado desde el historial y recuperación. Database Mail con Mailpit integrado al Job.
- **Monitoreo** (`07_Monitoreo`): consultas de sesiones, solicitudes, I/O y esperas, línea base previa a
  la optimización, bloqueo UPDATE contra UPDATE y sesión de Extended Events.
- **Optimización** (`08_Optimizacion`): índice `IX_OrdenServicio_Orden` con medición antes y después
  (lecturas lógicas de 1,944 a 33; tiempo transcurrido de 34.19 a 4.52 ms).
- **Documentación** (`09_Documentacion`): consultas al catálogo del sistema, diccionario de objetos y
  comparación Versión 1.0 vs. Versión 2.0.

### Cambiado
- `rol_operacion` ya no tiene `INSERT` ni `UPDATE` directos sobre `OrdenTrabajo`. Registra órdenes y
  cambia estados solo con `sp_RegistrarOrden` y `sp_CambiarEstadoOrden`, que aplican las validaciones
  y activan la auditoría. Ambos roles pueden consultar `vw_HistorialVehiculo` y ejecutar
  `sp_HistorialVehiculo`.

## [1.0] – Base de datos funcional
- Análisis de requerimientos y diseño (`09_Documentacion/Reto_de_Diseno.md`).
- Creación de la base de datos `TallerAutomotriz` con 10 tablas, PK, FK, NOT NULL, CHECK y UNIQUE.
- Índices adicionales para consultas por cliente, estado, fecha y vehículo.
- Carga de datos de prueba generados por script (`02_CargaDatos.sql`, 2,867 registros).
- Respaldo de referencia `TallerAutomotriz_v1.0.bak`.
