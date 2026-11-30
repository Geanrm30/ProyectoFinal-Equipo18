-- Equipo 18 - Gestion de Servicios Automotrices
-- Ejecutar con el Agent activo y el perfil de correo cargado.
-- Para habilitar las pruebas, ejecutar primero en la misma sesion de SSMS:
-- EXEC sys.sp_set_session_context @key=N'TallerAutomotriz.ProbarJob', @value=1;
-- El guion consume esa bandera. Provoca una falla real y genera respaldos nuevos.

USE msdb;
SET NOCOUNT ON;

IF UPPER(CONVERT(nvarchar(128), SERVERPROPERTY(N'ServerName'))) <> N'LEE\LEELEEVON'
    THROW 52000, N'Conecte SSMS a Lee\LeeLeeVon antes de ejecutar este script.', 1;

IF ISNULL(TRY_CONVERT(bit, SESSION_CONTEXT(N'TallerAutomotriz.ProbarJob')), 0) = 0
BEGIN
    PRINT N'Pruebas omitidas. Habilite TallerAutomotriz.ProbarJob en esta sesion si desea ejecutarlas.';
    RETURN;
END;
EXEC sys.sp_set_session_context @key = N'TallerAutomotriz.ProbarJob', @value = NULL;

IF @@TRANCOUNT <> 0
    THROW 52050, N'Ejecute las pruebas sin una transaccion abierta.', 1;

IF NOT EXISTS (
    SELECT 1 FROM sys.dm_server_services
    WHERE servicename = N'SQL Server Agent (LEELEEVON)' AND status_desc = N'Running'
)
    THROW 52051, N'Inicie SQL Server Agent antes de ejecutar las pruebas.', 1;

DECLARE @JobId uniqueidentifier, @ScheduleId int, @HoraOriginal int, @HorarioActivo bit;
DECLARE @SesionAgent int = (SELECT MAX(session_id) FROM dbo.syssessions);
DECLARE @Paso3 sysname, @ComandoOriginal nvarchar(max);
DECLARE @Fallo nvarchar(max) =
    N';THROW 52053, N''Fallo controlado del Paso 3 para probar el diagnostico y la notificacion del Job.'', 1;';
DECLARE @PasoModificado bit = 0, @HorarioModificado bit = 0;
DECLARE @Lock int;

EXEC @Lock = sys.sp_getapplock @Resource = N'Equipo18.PruebasMantenimiento', @LockMode = N'Exclusive',
    @LockOwner = N'Session', @LockTimeout = 0;
IF @Lock < 0
    THROW 52052, N'Ya se estan ejecutando las pruebas de mantenimiento.', 1;

BEGIN TRY
    SELECT @JobId = j.job_id, @ScheduleId = s.schedule_id,
           @HoraOriginal = s.active_start_time, @HorarioActivo = s.enabled
    FROM dbo.sysjobs AS j
    JOIN dbo.sysjobschedules AS js ON js.job_id = j.job_id
    JOIN dbo.sysschedules AS s ON s.schedule_id = js.schedule_id
    WHERE j.name = N'TallerAutomotriz_MantenimientoNocturno'
      AND j.enabled = 1 AND j.notify_level_email = 2
      AND s.name = N'TallerAutomotriz_Diario_0300' AND s.freq_type = 4
      AND s.freq_interval = 1 AND s.freq_subday_type = 1 AND s.enabled = 1;

    SELECT @Paso3 = step_name, @ComandoOriginal = command
    FROM dbo.sysjobsteps
    WHERE job_id = @JobId AND step_id = 3;

    IF @JobId IS NULL OR @ComandoOriginal IS NULL OR @ComandoOriginal = @Fallo
        THROW 52054, N'Ejecute 02, 03 y 04 antes de probar el job y compruebe el comando del Paso 3.', 1;

    IF EXISTS (
        SELECT 1 FROM dbo.sysjobactivity
        WHERE session_id = @SesionAgent AND job_id = @JobId
          AND run_requested_date IS NOT NULL AND stop_execution_date IS NULL
    )
        THROW 52055, N'El job ya esta solicitado o en ejecucion.', 1;

    IF EXISTS (
        SELECT 1
        FROM dbo.sysjobschedules AS js JOIN dbo.sysschedules AS s ON s.schedule_id = js.schedule_id
        WHERE js.job_id = @JobId AND s.schedule_id <> @ScheduleId AND s.enabled = 1
    )
        THROW 52056, N'Desactive otros horarios del job antes de ejecutar esta prueba.', 1;

    -- Evitar que el horario diario lance el job durante el fallo controlado.
    EXEC dbo.sp_update_schedule @schedule_id = @ScheduleId, @enabled = 0;
    SET @HorarioModificado = 1;

    DECLARE @Caso int = 1;
    DECLARE @Etiqueta nvarchar(35), @UltimoId int, @Registro int, @Estado int, @Fuente int;
    DECLARE @Esperado int, @FuenteEsperada int, @HoraPrueba int;
    DECLARE @Limite datetime2(0), @HoraProgramada datetime2(0);
    DECLARE @Resultados table (
        Caso int PRIMARY KEY, Prueba nvarchar(35), HistorialId int,
        OrigenAgent int, Estado int, Mensaje nvarchar(4000)
    );

    WHILE @Caso <= 4
    BEGIN
        SET @Etiqueta = CASE @Caso WHEN 1 THEN N'Manual'
                                  WHEN 2 THEN N'Fallo controlado'
                                  WHEN 3 THEN N'Recuperacion'
                                  ELSE N'Programada por el horario diario' END;
        SET @Esperado = CASE WHEN @Caso = 2 THEN 0 ELSE 1 END;
        SET @FuenteEsperada = CASE WHEN @Caso = 4 THEN 1 ELSE 4 END;
        SELECT @UltimoId = ISNULL(MAX(instance_id), 0) FROM dbo.sysjobhistory WHERE job_id = @JobId;
        SET @Registro = NULL;
        SET @Limite = DATEADD(second, CASE WHEN @Caso = 4 THEN 240 ELSE 120 END, SYSDATETIME());

        IF @Caso = 2
        BEGIN
            -- Arrancar solo en el Paso 3 evita respaldos adicionales en la prueba negativa.
            EXEC dbo.sp_update_jobstep @job_id = @JobId, @step_id = 3, @command = @Fallo;
            SET @PasoModificado = 1;
            EXEC dbo.sp_start_job @job_id = @JobId, @step_name = @Paso3;
        END
        ELSE IF @Caso = 4
        BEGIN
            -- El Agent lo inicia por el mismo horario diario, adelantado para la prueba.
            SET @HoraProgramada = DATEADD(minute, 2, DATETRUNC(minute, SYSDATETIME()));
            SET @HoraPrueba = CONVERT(int, REPLACE(CONVERT(char(8), @HoraProgramada, 108), ':', ''));

            EXEC dbo.sp_update_schedule @schedule_id = @ScheduleId, @enabled = 1, @active_start_time = @HoraPrueba;

            DECLARE @HoraTexto nvarchar(30) = CONVERT(nvarchar(30), @HoraProgramada, 120);
            RAISERROR(N'Esperando al horario diario adelantado a %s.', 10, 1, @HoraTexto) WITH NOWAIT;
        END
        ELSE
            EXEC dbo.sp_start_job @job_id = @JobId;

        WHILE @Registro IS NULL AND SYSDATETIME() < @Limite
        BEGIN
            SELECT TOP (1) @Registro = h.instance_id, @Estado = h.run_status,
                           @Fuente = TRY_CONVERT(int, a.run_requested_source)
            FROM dbo.sysjobhistory AS h
            JOIN dbo.sysjobactivity AS a ON a.job_id = h.job_id AND a.job_history_id = h.instance_id
            WHERE h.job_id = @JobId AND h.step_id = 0 AND h.instance_id > @UltimoId
              AND a.session_id = @SesionAgent AND a.stop_execution_date IS NOT NULL
            ORDER BY h.instance_id DESC;

            IF @Registro IS NULL
                WAITFOR DELAY '00:00:02';
        END;

        IF @PasoModificado = 1
        BEGIN
            EXEC dbo.sp_update_jobstep @job_id = @JobId, @step_id = 3, @command = @ComandoOriginal;
            SET @PasoModificado = 0;
        END;

        IF @Caso = 4
        BEGIN
            EXEC dbo.sp_update_schedule @schedule_id = @ScheduleId,
                @enabled = @HorarioActivo, @active_start_time = @HoraOriginal;
            SET @HorarioModificado = 0;
        END;

        IF @Registro IS NULL OR @Estado <> @Esperado OR ISNULL(@Fuente, 0) <> @FuenteEsperada
        BEGIN
            DECLARE @Mensaje nvarchar(2048) = CONCAT(N'Resultado inesperado para ', @Etiqueta,
                N'. Historial: ', COALESCE(CONVERT(varchar(20), @Registro), 'sin cierre'),
                N'. Estado: ', @Estado, N'. Origen Agent: ', @Fuente, N'. Revise 06_Evidencias.sql.');
            THROW 52057, @Mensaje, 1;
        END;

        IF @Caso = 2 AND NOT EXISTS (
            SELECT 1 FROM dbo.sysjobhistory
            WHERE job_id = @JobId AND instance_id > @UltimoId AND instance_id < @Registro
              AND step_id = 3 AND run_status = 0 AND sql_message_id = 52053
        )
            THROW 52058, N'El job fallo por otra causa. Revise el historial antes de reintentar.', 1;

        INSERT INTO @Resultados
        SELECT @Caso, @Etiqueta, @Registro, @Fuente, @Estado, message
        FROM dbo.sysjobhistory WHERE instance_id = @Registro;

        RAISERROR(N'Prueba verificada: %s (historial %d).', 10, 1, @Etiqueta, @Registro) WITH NOWAIT;
        SET @Caso += 1;
    END;

    EXEC sys.sp_releaseapplock @Resource = N'Equipo18.PruebasMantenimiento', @LockOwner = N'Session';

    SELECT Prueba, HistorialId, OrigenAgent,
           CASE Estado WHEN 0 THEN N'Fallo esperado' WHEN 1 THEN N'Correcto' END AS Resultado, Mensaje
    FROM @Resultados
    ORDER BY Caso;
END TRY
BEGIN CATCH
    IF @PasoModificado = 1
        EXEC dbo.sp_update_jobstep @job_id = @JobId, @step_id = 3, @command = @ComandoOriginal;

    IF @HorarioModificado = 1
        EXEC dbo.sp_update_schedule @schedule_id = @ScheduleId,
            @enabled = @HorarioActivo, @active_start_time = @HoraOriginal;

    EXEC sys.sp_releaseapplock @Resource = N'Equipo18.PruebasMantenimiento', @LockOwner = N'Session';
    THROW;
END CATCH;
GO
