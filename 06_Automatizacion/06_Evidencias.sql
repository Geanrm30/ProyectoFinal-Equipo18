-- Equipo 18 - Gestion de Servicios Automotrices
-- Consultas de solo lectura para las capturas de evidencia en SSMS.

USE msdb;
SET NOCOUNT ON;

IF UPPER(CONVERT(nvarchar(128), SERVERPROPERTY(N'ServerName'))) <> N'LEE\LEELEEVON'
    THROW 52000, N'Conecte SSMS a Lee\LeeLeeVon antes de ejecutar este script.', 1;

DECLARE @Job sysname = N'TallerAutomotriz_MantenimientoNocturno';
DECLARE @JobId uniqueidentifier = (SELECT job_id FROM dbo.sysjobs WHERE name = @Job);

-- Captura 1. Servicio, tres Steps y notificacion de falla.
SELECT servicename AS Servicio, startup_type_desc AS Inicio, status_desc AS Estado
FROM sys.dm_server_services
WHERE servicename = N'SQL Server Agent (LEELEEVON)';

SELECT j.name AS Job, j.enabled AS Activo, s.step_id AS Paso, s.step_name AS NombrePaso,
       s.database_name AS BaseDatos, o.name AS Operador, o.email_address AS Destinatario,
       CASE j.notify_level_email WHEN 2 THEN N'Al fallar' ELSE N'Revisar nivel de aviso' END AS Notificacion
FROM dbo.sysjobs AS j
JOIN dbo.sysjobsteps AS s ON s.job_id = j.job_id
LEFT JOIN dbo.sysoperators AS o ON o.id = j.notify_email_operator_id
WHERE j.job_id = @JobId
ORDER BY s.step_id;

-- Captura 2. Frecuencia diaria y hora final en formato HH:mm:ss.
SELECT s.name AS Horario, s.enabled AS Activo,
       CASE WHEN s.freq_type = 4 THEN N'Diaria' END AS Frecuencia,
       s.freq_interval AS CadaDias,
       STUFF(STUFF(RIGHT(CONCAT('000000', s.active_start_time), 6), 3, 0, ':'), 6, 0, ':') AS Hora
FROM dbo.sysjobschedules AS js
JOIN dbo.sysschedules AS s ON s.schedule_id = js.schedule_id
WHERE js.job_id = @JobId;

SELECT a.run_requested_date AS UltimaSolicitud,
       a.run_requested_source AS CodigoOrigenAgent,
       CASE a.run_requested_source WHEN N'1' THEN N'Horario' WHEN N'4' THEN N'Manual' END AS Origen,
       a.start_execution_date AS Inicio, a.stop_execution_date AS Fin,
       a.next_scheduled_run_date AS ProximaEjecucion
FROM dbo.sysjobactivity AS a
WHERE a.job_id = @JobId AND a.session_id = (SELECT MAX(session_id) FROM dbo.syssessions);

-- Captura 3. Historial del job y sus Steps, incluidos el origen y el error controlado.
SELECT TOP (40) h.instance_id AS HistorialId,
       DATETIME2FROMPARTS(h.run_date / 10000, h.run_date / 100 % 100, h.run_date % 100,
           h.run_time / 10000, h.run_time / 100 % 100, h.run_time % 100, 0, 0) AS FechaHoraLocal,
       h.step_id AS Paso, h.step_name AS NombrePaso,
       CASE h.run_status WHEN 0 THEN N'Fallido' WHEN 1 THEN N'Exitoso'
                         WHEN 2 THEN N'Reintento' WHEN 3 THEN N'Cancelado'
                         WHEN 4 THEN N'En curso' END AS Estado,
       h.sql_message_id AS ErrorSQL, h.message AS Mensaje
FROM dbo.sysjobhistory AS h
WHERE h.job_id = @JobId AND h.run_date > 0
ORDER BY h.instance_id DESC;

-- Captura 4. Archivos de respaldo, actividad de indices y salida del reporte.
SELECT TOP (10) b.backup_start_date AS Inicio, b.backup_finish_date AS Fin,
       b.is_copy_only AS CopyOnly, b.has_backup_checksums AS TieneChecksum, f.physical_device_name AS Archivo
FROM dbo.backupset AS b
JOIN dbo.backupmediafamily AS f ON f.media_set_id = b.media_set_id
WHERE b.database_name = N'TallerAutomotriz' AND b.type = 'D'
  AND CHARINDEX(N'TallerAutomotriz_Agent_FULL_', f.physical_device_name) > 0
ORDER BY b.backup_set_id DESC;

SELECT s.step_id AS Paso, s.step_name AS NombrePaso, l.date_modified AS UltimaSalida, l.log AS Salida
FROM dbo.sysjobstepslogs AS l
JOIN dbo.sysjobsteps AS s ON s.step_uid = l.step_uid
WHERE s.job_id = @JobId
ORDER BY s.step_id;

SELECT IdRepuesto, Codigo, Nombre, Existencia, StockMinimo,
       StockMinimo - Existencia AS UnidadesFaltantes
FROM TallerAutomotriz.dbo.Repuesto
WHERE Existencia < StockMinimo
ORDER BY UnidadesFaltantes DESC, Codigo, IdRepuesto;

-- Captura 5. Perfil SMTP y estado de la notificacion que origino el job.
SELECT p.name AS Perfil, a.email_address AS Remitente, s.servername AS SMTP, s.port AS Puerto,
       s.enable_ssl AS SSL, s.use_default_credentials AS CredencialesWindows,
       CASE WHEN s.username IS NULL THEN N'Anonima' ELSE N'Con usuario' END AS Autenticacion
FROM dbo.sysmail_profile AS p
JOIN dbo.sysmail_profileaccount AS pa ON pa.profile_id = p.profile_id
JOIN dbo.sysmail_account AS a ON a.account_id = pa.account_id
JOIN dbo.sysmail_server AS s ON s.account_id = a.account_id
WHERE p.name = N'TallerAutomotrizMail';

SELECT TOP (10) m.mailitem_id AS CorreoId, m.recipients AS Destinatario,
       m.subject AS Asunto, m.sent_status AS Estado, m.send_request_date AS Encolado, m.sent_date AS Enviado
FROM dbo.sysmail_allitems AS m
WHERE CHARINDEX(@Job, m.subject) > 0
ORDER BY m.mailitem_id DESC;

SELECT TOP (20) e.log_date AS Fecha, e.event_type AS Evento, e.mailitem_id AS CorreoId, e.description AS Detalle
FROM dbo.sysmail_event_log AS e
JOIN dbo.sysmail_allitems AS m ON m.mailitem_id = e.mailitem_id
WHERE CHARINDEX(@Job, m.subject) > 0
ORDER BY e.log_id DESC;
GO
