# Monitoreo de TallerAutomotriz

La fase 07 reproduce un bloqueo de clave en `Lee\LeeLeeVon` y lo correlaciona con Extended Events. Las dos sesiones solicitan un bloqueo de actualización sobre el repuesto `REP-0001` mediante `SELECT`. Al finalizar, el repuesto conserva sus 57 unidades.

## Cómo reproducir la prueba en SSMS

1. Conectate a `Lee\LeeLeeVon` y ejecutá `01_ExtendedEvents.sql`. La sesión `Equipo18_TallerAutomotriz_Monitoreo` registra eventos en archivos `.xel` en la carpeta del log de errores de la instancia.
2. Prepará tres ventanas de consulta conectadas a `TallerAutomotriz`. En la ventana de observación, ejecutá `04_DiagnosticarBloqueo.sql`. El script busca las dos solicitudes de la prueba por un máximo de 35 segundos.
3. En la ventana A, ejecutá `02_SesionBloqueadora.sql`. A abre una transacción, obtiene un bloqueo `U` y lo retiene durante 18 segundos.
4. En la ventana B, ejecutá `03_SesionBloqueada.sql` inmediatamente después de iniciar A. La primera lectura espera hasta 4 segundos y registra el error `1222`. La segunda espera hasta 30 segundos y completa la lectura cuando A ejecuta `ROLLBACK`.
5. Cuando terminen A y B, ejecutá `05_LeerExtendedEvents.sql`. Detiene la captura del laboratorio, descarga los eventos al archivo y lee el historial. Si repetís la prueba, usá el horario y los SPID para distinguir cada ejecución.
6. Ejecutá `06_VerificarCierre.sql`. El resultado esperado es `0` transacciones de la conexión, `0` transacciones de usuario en `TallerAutomotriz` y `0` solicitudes bloqueadas.

Si cancelás manualmente la ventana A durante la espera, ejecutá `IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;` en esa misma ventana o cerrá la conexión A antes de ejecutar la comprobación final.

## Resultados del 29 de noviembre de 2026

| Hora de Managua | Sesión | Resultado observado |
| --- | --- | --- |
| 20:59:39.886 | 59, bloqueadora | Una transacción abierta. Lock `U` concedido sobre una clave de `dbo.Repuesto`, índice `PK_Repuesto`. |
| 20:59:40 | 62, bloqueada | Solicitud suspendida en `LCK_M_U`. El lock `U` de la sesión 62 esperaba sobre la misma clave que tenía la sesión 59. |
| 20:59:43.917 | 62, bloqueada | `error_reported` registró `1222` y «Lock request time out period exceeded.». `lock_timeout_greater_than_0` registró modo `U` y recurso `KEY`. La primera lectura esperó 4.000 ms. |
| 20:59:57.894 | 59, bloqueadora | Ejecutó `ROLLBACK`. Extended Events registró la finalización de la instrucción y la sesión informó `@@TRANCOUNT = 0`. |
| 20:59:57.894 | 62, bloqueada | Su reintento devolvió una fila con `REP-0001` y existencia `57`. Extended Events registró `row_count = 1`. La sesión informó `@@TRANCOUNT = 0`. |

Al cierre, las consultas de diagnóstico devolvieron cero transacciones de usuario en `TallerAutomotriz` y cero solicitudes bloqueadas. La sesión de Extended Events quedó detenida con los archivos `.xel` disponibles para consulta.

## Capturas de evidencia

| Archivo | Contenido |
| --- | --- |
| `01_SSMS_Configuracion_Extended_Events.png` | Configuración activa con `error_reported`, `lock_timeout_greater_than_0`, `sql_statement_completed` y destino `event_file`. |
| `02_SSMS_Sesiones_Bloqueo_y_Espera.png` | SPID 59 y 62, espera `LCK_M_U`, recurso `KEY`, modos `U` y transacción de la bloqueadora. |
| `03_SSMS_Eventos_Timeout_Rollback_y_Reintento.png` | Cuatro eventos de la última ejecución, incluido el error y el reintento que devolvió una fila. |
| `04_SSMS_Cierre_Transacciones_y_Stock.png` | Cero transacciones y solicitudes bloqueadas, sesión XE detenida y existencia final. |
| `05_SSMS_DBCC_OPENTRAN.png` | Mensaje de SQL Server que confirma que no hay transacciones activas. |

[Diagnóstico de bloqueos en SQL Server](https://learn.microsoft.com/en-us/troubleshoot/sql/database-engine/performance/understand-resolve-blocking) · [Guía de bloqueos y versiones de filas de SQL Server](https://learn.microsoft.com/en-us/sql/relational-databases/sql-server-transaction-locking-and-row-versioning-guide)
