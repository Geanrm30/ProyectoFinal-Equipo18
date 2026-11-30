# Automatización de TallerAutomotriz

El Job `TallerAutomotriz_MantenimientoNocturno` se ejecuta en `Lee\LeeLeeVon` todos los días a las 03:00, hora de Managua. SQL Server Agent registra cada paso en `msdb` y envía un aviso a Mailpit si el Job falla.

## Job de mantenimiento

| Paso | Tarea | Evidencia |
| --- | --- | --- |
| 1 | Respaldo completo comprimido con `COPY_ONLY` y `CHECKSUM`. Cada archivo tiene un nombre único en la ruta de respaldo predeterminada de la instancia. `RESTORE VERIFYONLY` comprueba que el respaldo es legible y que sus checksums son válidos. | Historial del paso y archivo registrado en `msdb`. |
| 2 | Para los índices rowstore con al menos 4 páginas, reorganiza desde el 5 % de fragmentación y reconstruye desde el 30 %. Si un índice requiere mantenimiento y no permite bloqueos de página, lo reconstruye. El mínimo de 4 páginas corresponde al tamaño del conjunto de datos del curso. | Salida del paso con operación, páginas y fragmentación inicial. |
| 3 | Consulta `dbo.Repuesto` y muestra las existencias, el mínimo y las unidades faltantes de los repuestos por debajo del mínimo. | Salida del paso y consulta de inventario en `06_Evidencias.sql`. |

## Mailpit y Database Mail

| Parámetro | Valor |
| --- | --- |
| Contenedor e imagen | `taller-mailpit`, `axllent/mailpit` |
| SMTP local | `127.0.0.1:1025`, anónimo, sin TLS |
| Bandeja | [Mailpit](http://localhost:8025), publicado en `127.0.0.1:8025` |
| Persistencia | Volumen `taller-mailpit-data` montado en `/data`, con la base `/data/mailpit.db` |
| Perfil del Agent | `TallerAutomotrizMail`, privado para `dbo` en `msdb` |
| Cuenta y remitente | `TallerAutomotriz_Mailpit`, `sqlserver@taller.example` |
| Operador y destinatario | `TallerAutomotriz_Operador`, `administrador@taller.example` |

Para crear el contenedor en Docker Desktop, ejecutá lo siguiente en PowerShell. Si `taller-mailpit` ya existe con esta configuración, usá `docker start taller-mailpit`.

```powershell
docker volume create taller-mailpit-data
docker run -d --name taller-mailpit --restart unless-stopped --publish 127.0.0.1:1025:1025 --publish 127.0.0.1:8025:8025 --mount type=volume,source=taller-mailpit-data,target=/data --env MP_DATABASE=/data/mailpit.db --env MP_MAX_MESSAGES=0 axllent/mailpit
docker port taller-mailpit
```

## Instalación y ejecución de las pruebas

1. Conectate a `Lee\LeeLeeVon` en SSMS y ejecutá los scripts `01_VerificarAgent.sql` a `04_DatabaseMail.sql` en orden.
2. Si el Agent está detenido, ejecutá lo siguiente en PowerShell como administrador. Si estaba activo cuando se cambió su perfil de correo, reiniciá el servicio para cargar el perfil.

   ```powershell
   Set-Service -Name 'SQLAgent$LEELEEVON' -StartupType Automatic
   Start-Service -Name 'SQLAgent$LEELEEVON'
   ```

3. Para repetir las pruebas, abrí `05_PruebasJob.sql` en SSMS. Ejecutá la siguiente instrucción en esa misma sesión antes de ejecutar el script.

   ```sql
   EXEC sys.sp_set_session_context @key = N'TallerAutomotriz.ProbarJob', @value = 1;
   ```

   El guion lanza una ejecución manual, provoca un error 52053 en el paso 3, restaura su comando y ejecuta el Job de nuevo. Después adelanta el horario diario unos minutos para observar un arranque del programador y lo vuelve a dejar a las 03:00. Si se interrumpe la sesión mientras el guion cambia el Job, volvé a aplicar `02_JobMantenimiento.sql` y `03_Programacion.sql`.

## Capturas en SSMS y Mailpit

| Captura | Consulta o vista |
| --- | --- |
| Servicio, Steps y operador | `01_VerificarAgent.sql` para el servicio y la sección **Captura 1** de `06_Evidencias.sql`. |
| Horario diario | Sección **Captura 2**. La hora final debe ser 03:00:00. |
| Manual, programada, fallo y recuperación | Sección **Captura 3**. Las filas con `Paso = 0` resumen cada ejecución y muestran quién la inició. La fila del paso 3 con error 52053 identifica el fallo controlado. |
| Respaldo, índices y stock | Sección **Captura 4**. El log de cada paso está en la columna `Salida`. Para ver el texto multilínea podés usar **Resultados a texto** (`Ctrl+T`). |
| Correo del fallo | Sección **Captura 5** y el mensaje recibido en la [bandeja de Mailpit](http://localhost:8025). Mostrá el asunto, el destinatario y el cuerpo con el resultado del Job. |

Para abrir el historial completo en SSMS, también podés ejecutar esta consulta.

```sql
EXEC msdb.dbo.sp_help_jobhistory
    @job_name = N'TallerAutomotriz_MantenimientoNocturno',
    @mode = N'FULL';
```

## Resultados de la prueba del 29 de noviembre de 2026

| Hora de Managua | Prueba | Resultado en SQL Server Agent |
| --- | --- | --- |
| 20:26:56 | Inicio manual | Historial 29. Los tres pasos finalizaron correctamente. El paso 2 registró dos reconstrucciones y dos reorganizaciones. El reporte mostró ocho repuestos bajo el mínimo. |
| 20:26:58 | Fallo controlado | Historial 30 para el paso 3 y 31 para el Job. Un `THROW` temporal produjo el error 52053 con el mensaje «Fallo controlado del Paso 3 para probar el diagnostico y la notificacion del Job». |
| 20:27:00 | Recuperación | Historial 35. El comando original del paso 3 volvió a ejecutarse correctamente junto con los otros dos pasos. |
| 20:29:00 | Inicio programado | Historial 39. El Agent inició el Job mediante `TallerAutomotriz_Diario_0300`. El horario quedó de nuevo a las 03:00. |

Database Mail marcó como `sent` el correo 1. Mailpit lo recibió a las 20:26:59 y su cuerpo identifica el Job fallido y el paso 3. Durante el arranque, el registro del Agent anotó los avisos 474 y 260 de inicialización de correo. El envío del Job posterior a esos avisos llegó al destinatario de la prueba.

## Reauditoría del correo y el horario

Los avisos `474` y `260` aparecieron a las **20:26:45** de Managua, dos segundos después del inicio de la sesión 4 de Agent. En la misma sesión, el fallo controlado del historial **45** generó el correo **2**, marcado `sent` y recibido en Mailpit a las **21:22:21**. La consulta de Database Mail devolvió cero envíos pendientes, en reintento o fallidos para el Job. El historial **49** registró la recuperación y el **53** el arranque por el horario diario.

No se observó un problema operativo de entrega. La causa del par de avisos de inicialización no quedó establecida porque la prueba conservó el servicio en funcionamiento. Si vuelven a aparecer en un reinicio programado, contrastá la sesión de Agent, `sp_readerrorlog`, la cola de Database Mail y la entrega efectiva. La comprobación final conservó el Job habilitado a las **03:00**, con la próxima ejecución el **30/11/2026 a las 03:00**.

[Configuración de Database Mail para SQL Server Agent](https://learn.microsoft.com/en-us/sql/relational-databases/database-mail/configure-sql-server-agent-mail-to-use-database-mail) · [Almacenamiento de mensajes en Mailpit](https://mailpit.axllent.org/docs/configuration/email-storage/)
