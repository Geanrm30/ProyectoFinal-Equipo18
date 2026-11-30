# Monitoreo de TallerAutomotriz

El ejercicio usa `Lee\LeeLeeVon`. Las mediciones normales se toman antes de iniciar la prueba de concurrencia.

## Monitoreo general y línea base

1. Ejecutá `07_MonitoreoGeneral.sql` para observar sesiones de usuario, solicitudes activas, duración y CPU en milisegundos, lecturas lógicas, I/O y esperas actuales. En las sesiones que están `sleeping`, las columnas de solicitud salen `NULL`. El I/O por archivo es acumulado. Compará dos muestras de la misma instancia si necesitás calcular variaciones.
2. Con la copia restaurada y sin ejecutar el laboratorio de bloqueo, asigná `EXEC sys.sp_set_session_context @key=N'Equipo18.BackupLineaBaseId', @value=3;` y ejecutá `08_LineaBase.sql` **en esa misma conexión**. El script valida el respaldo, las 10 tablas, las 24 especialidades y la ausencia del índice de optimización `IX_OrdenServicio_Orden`.

La línea base se **reconstruyó** a partir del respaldo histórico **3**, terminado el **25/11/2026 a las 18:06:11** de Managua. La medición se tomó el **29/11/2026 a las 21:24:09** en `TallerAutomotriz_PruebaRecuperacion`, corrida `A7CCD419-F86B-4903-9202-4BC470818247`. Cada consulta tuvo una ejecución de calentamiento y una ejecución medida. Se mantuvo la caché compartida y no hubo bloqueos inducidos. Los tiempos representan una muestra de la instancia actual con el esquema y los datos del respaldo histórico.

| Consulta | Filas | Duración ms | CPU ms | Lecturas lógicas | Lecturas físicas | Escrituras lógicas |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Órdenes del vehículo 1 | 2 | 0,027 | 0,027 | 2 | 0 | 0 |
| Servicios de la orden 1 | 2 | 0,097 | 0,097 | 6 | 0 | 0 |
| Repuestos bajo el mínimo | 8 | 0,034 | 0,034 | 3 | 0 | 0 |

En el muestreo general de las **21:24:09**, la instancia mostró **14 sesiones de usuario**, **1 solicitud de usuario** fuera del observador y **0 bloqueos** en `TallerAutomotriz`. Las dos sesiones visibles en esa base estaban `sleeping`. Los archivos de datos y log acumulaban **1.301 / 219** y **17 / 219** lecturas y escrituras, respectivamente. Sus latencias medias eran **0,75 / 1,91 ms** y **0,82 / 0,54 ms**. La captura SSMS de línea base corresponde a una reejecución real sobre la misma copia.

## Concurrencia UPDATE contra UPDATE

1. Ejecutá `01_ExtendedEvents.sql` en la instancia principal.
2. Abrí tres conexiones. Iniciá `04_DiagnosticarBloqueo.sql` en la observadora. Ejecutá `02_SesionBloqueadora.sql` en A y, enseguida, `03_SesionBloqueada.sql` en B.
3. A conserva el lock de su `UPDATE` durante 18 segundos. B agota la espera inicial de 4 segundos y realiza un nuevo `UPDATE` con un máximo de 30 segundos. A y B terminan con `ROLLBACK`.
4. Ejecutá `05_LeerExtendedEvents.sql` para detener la sesión de laboratorio y leer los `.xel` de la carpeta del log de la instancia. Filtrá por hora y SPID para distinguir corridas. Ejecutá `06_VerificarCierre.sql` para confirmar cero transacciones y bloqueos.

Si cancelás A manualmente durante la espera, ejecutá `IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;` en esa ventana o cerrá su conexión antes de verificar el cierre.

| Hora de Managua del 29/11/2026 | Sesión | Observación |
| --- | --- | --- |
| 21:27:41.547 | 78 | `UPDATE` temporal de 57 a 58 sobre `REP-0001`. Lock `X` concedido en la clave de `PK_Repuesto`. |
| 21:27:42 | 79 | `UPDATE` sobre la misma clave. Solicitud suspendida en `LCK_M_X`, con lock `X` en espera. |
| 21:27:45.579 | 79 | `error_reported` registró `1222` y `lock_timeout_greater_than_0` registró `X` sobre `KEY`. La sesión midió 4.003 ms. |
| 21:27:59.558–21:27:59.559 | 78 y 79 | A liberó el lock. El reintento de B actualizó una fila, pasó temporalmente a 59 y se revirtió. XEL registró el UPDATE y ambos ROLLBACK en el mismo milisegundo. |

El cierre devolvió **57** unidades, cero transacciones de ambas sesiones, cero transacciones de usuario en la base y cero solicitudes bloqueadas. Las capturas `01`–`05` conservan el ejercicio anterior con `SELECT … UPDLOCK`. Para la entrega actual, usá las capturas nuevas de línea base, monitoreo, UPDATE contra UPDATE, eventos y cierre en `evidencias`.

[Diagnóstico de bloqueos en SQL Server](https://learn.microsoft.com/en-us/troubleshoot/sql/database-engine/performance/understand-resolve-blocking) · [Métricas de solicitudes activas](https://learn.microsoft.com/en-us/sql/relational-databases/system-dynamic-management-views/sys-dm-exec-requests-transact-sql)
