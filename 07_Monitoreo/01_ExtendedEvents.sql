-- Equipo 18 - Sesion de Extended Events para la prueba de bloqueo.
USE master;
SET NOCOUNT ON;

IF UPPER(CONVERT(nvarchar(128), SERVERPROPERTY(N'ServerName'))) <> N'LEE\LEELEEVON'
    THROW 52100, N'Conecte la sesion a la instancia Lee\LeeLeeVon.', 1;

DECLARE @BaseId int = DB_ID(N'TallerAutomotriz');
IF @BaseId IS NULL
    THROW 52102, N'No existe TallerAutomotriz.', 1;

DECLARE @ErrorLog nvarchar(4000) = CONVERT(nvarchar(4000), SERVERPROPERTY(N'ErrorLogFileName'));
DECLARE @Separador int = CHARINDEX(N'\', REVERSE(@ErrorLog));
IF ISNULL(@Separador, 0) = 0
    THROW 52101, N'No se encontro la carpeta de log de la instancia.', 1;

DECLARE @Ruta nvarchar(4000) = LEFT(@ErrorLog, LEN(@ErrorLog) - @Separador + 1)
    + N'Equipo18_TallerAutomotriz_Monitoreo';

IF NOT EXISTS (SELECT 1 FROM sys.server_event_sessions WHERE name = N'Equipo18_TallerAutomotriz_Monitoreo')
BEGIN
    DECLARE @FiltroBase nvarchar(12) = CONVERT(nvarchar(12), @BaseId);
    DECLARE @Definicion nvarchar(max) = N'
    CREATE EVENT SESSION [Equipo18_TallerAutomotriz_Monitoreo] ON SERVER
    ADD EVENT sqlserver.error_reported(
        ACTION(sqlserver.session_id, sqlserver.database_id)
        WHERE ([error_number] = (1222) AND [sqlserver].[database_id] = (' + @FiltroBase + N'))),
    ADD EVENT sqlserver.lock_timeout_greater_than_0(
        ACTION(sqlserver.session_id, sqlserver.database_id)
        WHERE ([database_id] = (' + @FiltroBase + N'))),
    ADD EVENT sqlserver.sql_statement_completed(
        ACTION(sqlserver.session_id, sqlserver.database_id)
        WHERE ([sqlserver].[database_id] = (' + @FiltroBase + N') AND
            ([sqlserver].[like_i_sql_unicode_string]([statement], N''%E18M07_REINTENTO%'')
             OR [sqlserver].[like_i_sql_unicode_string]([statement], N''%E18M07_ROLLBACK%'')) ))
    ADD TARGET package0.event_file(
        SET filename = N''' + REPLACE(@Ruta + N'.xel', N'''', N'''''') + N''',
            max_file_size = (5), max_rollover_files = (4))
    WITH (MAX_DISPATCH_LATENCY = 1 SECONDS, STARTUP_STATE = OFF);';
    EXEC sys.sp_executesql @Definicion;
END;

IF NOT EXISTS (SELECT 1 FROM sys.dm_xe_sessions WHERE name = N'Equipo18_TallerAutomotriz_Monitoreo')
    ALTER EVENT SESSION [Equipo18_TallerAutomotriz_Monitoreo] ON SERVER STATE = START;

SELECT s.name AS SesionXE, e.name AS Evento, s.startup_state AS IniciaConServidor,
       CASE WHEN x.name IS NOT NULL THEN N'Activa' END AS Estado
FROM sys.server_event_sessions AS s
JOIN sys.server_event_session_events AS e ON e.event_session_id = s.event_session_id
LEFT JOIN sys.dm_xe_sessions AS x ON x.name = s.name
WHERE s.name = N'Equipo18_TallerAutomotriz_Monitoreo'
ORDER BY e.name;
GO
