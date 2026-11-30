-- Equipo 18 - Instantanea de la instancia. Ejecutar fuera del ejercicio de bloqueo.
USE TallerAutomotriz;
SET NOCOUNT ON;

IF UPPER(CONVERT(nvarchar(128), SERVERPROPERTY(N'ServerName'))) <> N'LEE\LEELEEVON'
    THROW 52100, N'Conecte la sesion a la instancia Lee\LeeLeeVon.', 1;

SELECT SYSDATETIMEOFFSET() AS ObservadoEn, @@SERVERNAME AS Instancia, DB_NAME() AS Base,
       i.sqlserver_start_time AS DesdeMotor,
       (SELECT COUNT(*) FROM sys.dm_exec_sessions WHERE is_user_process = 1) AS SesionesUsuario,
       (SELECT COUNT(*) FROM sys.dm_exec_requests AS r JOIN sys.dm_exec_sessions AS s ON s.session_id = r.session_id
        WHERE s.is_user_process = 1 AND r.session_id <> @@SPID) AS SolicitudesUsuario,
       (SELECT COUNT(*) FROM sys.dm_exec_requests WHERE database_id = DB_ID() AND blocking_session_id > 0) AS BloqueosEnBase
FROM sys.dm_os_sys_info AS i;

-- Valores de la solicitud actual. Reads/writes son I/O de la solicitud, logical_reads cuenta paginas leidas.
SELECT s.session_id AS Sesion, s.status AS EstadoSesion, DB_NAME(COALESCE(r.database_id, s.database_id)) AS Base,
       r.status AS EstadoSolicitud, r.command AS Comando, r.total_elapsed_time AS DuracionMs, r.cpu_time AS CpuMs,
       r.logical_reads AS LecturasLogicas, r.reads AS LecturasIO, r.writes AS EscriturasIO,
       NULLIF(r.blocking_session_id, 0) AS Bloqueadora, r.wait_type AS Espera, r.wait_time AS EsperaMs
FROM sys.dm_exec_sessions AS s LEFT JOIN sys.dm_exec_requests AS r ON r.session_id = s.session_id
WHERE s.is_user_process = 1 AND s.session_id <> @@SPID
  AND (s.database_id = DB_ID() OR r.database_id = DB_ID())
ORDER BY CASE WHEN r.session_id IS NULL THEN 1 ELSE 0 END, s.session_id;

-- Acumulados de archivos de datos y log. La latencia media es tiempo de espera dividido por operaciones.
SELECT f.name AS Archivo, f.type_desc AS Tipo, io.num_of_reads AS Lecturas,
       io.num_of_writes AS Escrituras, io.num_of_bytes_read AS BytesLeidos,
       io.num_of_bytes_written AS BytesEscritos,
       CONVERT(decimal(18,2), 1.0 * io.io_stall_read_ms / NULLIF(io.num_of_reads,0)) AS LatenciaLecturaMs,
       CONVERT(decimal(18,2), 1.0 * io.io_stall_write_ms / NULLIF(io.num_of_writes,0)) AS LatenciaEscrituraMs
FROM sys.dm_io_virtual_file_stats(DB_ID(), NULL) AS io
JOIN sys.database_files AS f ON f.file_id = io.file_id;

-- Esperas actuales de solicitudes de usuario. No mezclar con acumulados historicos de la instancia.
SELECT r.session_id AS Sesion, r.wait_type AS TipoEspera, r.wait_time AS EsperaMs,
       r.wait_resource AS Recurso, NULLIF(r.blocking_session_id,0) AS Bloqueadora
FROM sys.dm_exec_requests AS r JOIN sys.dm_exec_sessions AS s ON s.session_id = r.session_id
WHERE s.is_user_process = 1 AND r.database_id = DB_ID() AND r.session_id <> @@SPID AND r.wait_type IS NOT NULL
ORDER BY r.wait_time DESC, r.session_id;
GO
