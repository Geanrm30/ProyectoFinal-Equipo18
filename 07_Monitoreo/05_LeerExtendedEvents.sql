-- Detiene solo la sesion del laboratorio, descarga los eventos y lee el .xel.
USE master;
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;

IF UPPER(CONVERT(nvarchar(128), SERVERPROPERTY(N'ServerName'))) <> N'LEE\LEELEEVON'
    THROW 52100, N'Conecte la sesion a la instancia Lee\LeeLeeVon.', 1;

DECLARE @ErrorLog nvarchar(4000) = CONVERT(nvarchar(4000), SERVERPROPERTY(N'ErrorLogFileName'));
DECLARE @Separador int = CHARINDEX(N'\', REVERSE(@ErrorLog));
IF ISNULL(@Separador, 0) = 0
    THROW 52101, N'No se encontro la carpeta de log de la instancia.', 1;

DECLARE @Ruta nvarchar(4000) = LEFT(@ErrorLog, LEN(@ErrorLog) - @Separador + 1)
    + N'Equipo18_TallerAutomotriz_Monitoreo';
IF EXISTS (SELECT 1 FROM sys.dm_xe_sessions WHERE name = N'Equipo18_TallerAutomotriz_Monitoreo')
    ALTER EVENT SESSION [Equipo18_TallerAutomotriz_Monitoreo] ON SERVER STATE = STOP;

DECLARE @Archivos nvarchar(4000) = @Ruta + N'*.xel';
;WITH Eventos AS (
    SELECT object_name AS Evento, timestamp_utc AS FechaUTC, CONVERT(xml, event_data) AS Datos
    FROM sys.fn_xe_file_target_read_file(@Archivos, NULL, NULL, NULL)
)
SELECT FechaUTC AT TIME ZONE N'UTC' AT TIME ZONE N'Central America Standard Time' AS HoraManagua,
       Evento, Datos.value('(event/action[@name="session_id"]/value)[1]', 'int') AS Sesion,
       Datos.value('(event/data[@name="error_number"]/value)[1]', 'int') AS ErrorSQL,
       Datos.value('(event/data[@name="mode"]/text)[1]', 'nvarchar(12)') AS ModoLock,
       Datos.value('(event/data[@name="resource_type"]/text)[1]', 'nvarchar(25)') AS TipoRecurso,
       Datos.value('(event/data[@name="row_count"]/value)[1]', 'bigint') AS Filas,
       COALESCE(Datos.value('(event/data[@name="message"]/value)[1]', 'nvarchar(300)'),
           CASE WHEN Datos.exist('event/data[@name="statement"]/value[contains(., "E18M07_ROLLBACK_B")]') = 1
                THEN N'ROLLBACK: la sesion B revirtio el UPDATE.'
                WHEN Datos.exist('event/data[@name="statement"]/value[contains(., "E18M07_ROLLBACK")]') = 1
                THEN N'ROLLBACK: la sesion A libero su bloqueo.'
                WHEN Datos.exist('event/data[@name="statement"]/value[contains(., "E18M07_REINTENTO_UPDATE")]') = 1
                THEN N'Reintento del UPDATE en la sesion B.'
                WHEN Datos.exist('event/data[@name="statement"]/value[contains(., "E18M07_REINTENTO")]') = 1
                THEN N'Reintento del SELECT en la sesion B.' END) AS Detalle
FROM Eventos
ORDER BY FechaUTC, Evento;
GO
