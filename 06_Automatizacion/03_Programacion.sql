-- Equipo 18 - Gestion de Servicios Automotrices
-- Programacion diaria a las 03:00, hora de la instancia (America/Managua).

USE msdb;
SET NOCOUNT ON;
SET XACT_ABORT ON;

IF UPPER(CONVERT(nvarchar(128), SERVERPROPERTY(N'ServerName'))) <> N'LEE\LEELEEVON'
    THROW 52000, N'Conecte SSMS a Lee\LeeLeeVon antes de ejecutar este script.', 1;

DECLARE @JobId uniqueidentifier = (
    SELECT job_id FROM dbo.sysjobs WHERE name = N'TallerAutomotriz_MantenimientoNocturno'
);
DECLARE @Nombre sysname = N'TallerAutomotriz_Diario_0300';
DECLARE @ScheduleId int;

IF @JobId IS NULL
    THROW 52030, N'Ejecute 02_JobMantenimiento.sql primero.', 1;

BEGIN TRY
    BEGIN TRANSACTION;

    SELECT @ScheduleId = schedule_id FROM dbo.sysschedules WHERE name = @Nombre;
    IF EXISTS (SELECT 1 FROM dbo.sysjobschedules WHERE schedule_id = @ScheduleId AND job_id <> @JobId)
        THROW 52031, N'El horario ya esta asignado a otro job. Revise la configuracion.', 1;

    IF @ScheduleId IS NULL
        EXEC dbo.sp_add_schedule @schedule_name = @Nombre, @enabled = 1, @freq_type = 4,
            @freq_interval = 1, @freq_subday_type = 1, @active_start_time = 030000,
            @schedule_id = @ScheduleId OUTPUT;
    ELSE
        EXEC dbo.sp_update_schedule @schedule_id = @ScheduleId, @enabled = 1, @freq_type = 4,
            @freq_interval = 1, @freq_subday_type = 1, @active_start_time = 030000;

    IF NOT EXISTS (SELECT 1 FROM dbo.sysjobschedules WHERE schedule_id = @ScheduleId AND job_id = @JobId)
        EXEC dbo.sp_attach_schedule @job_id = @JobId, @schedule_id = @ScheduleId;

    COMMIT;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK;
    THROW;
END CATCH;

SELECT s.name AS Horario, s.enabled AS Activo, s.freq_type AS Frecuencia,
       s.freq_interval AS CadaDias, s.active_start_time AS HoraHHMMSS
FROM dbo.sysschedules AS s
WHERE s.schedule_id = @ScheduleId;
GO
