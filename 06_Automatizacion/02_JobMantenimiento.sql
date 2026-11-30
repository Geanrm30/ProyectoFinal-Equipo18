-- Equipo 18 - Gestion de Servicios Automotrices
-- Define los tres pasos del mantenimiento nocturno en el Agent local.

USE msdb;
SET NOCOUNT ON;
SET XACT_ABORT ON;

IF UPPER(CONVERT(nvarchar(128), SERVERPROPERTY(N'ServerName'))) <> N'LEE\LEELEEVON'
    THROW 52000, N'Conecte SSMS a Lee\LeeLeeVon antes de ejecutar este script.', 1;

IF DB_ID(N'TallerAutomotriz') IS NULL
    THROW 52001, N'No existe la base TallerAutomotriz.', 1;

DECLARE @Trabajo sysname = N'TallerAutomotriz_MantenimientoNocturno';
DECLARE @JobId uniqueidentifier;
DECLARE @Descripcion nvarchar(512) = N'Equipo 18. Respaldo completo verificado, mantenimiento de indices y reporte de repuestos bajo el minimo.';
DECLARE @Pasos table (Paso int PRIMARY KEY, Nombre sysname, BaseDatos sysname, Comando nvarchar(max));

INSERT INTO @Pasos VALUES
(1, N'Respaldo completo verificado', N'master', N'
SET NOCOUNT ON;
DECLARE @Ruta nvarchar(4000) = CONVERT(nvarchar(4000), SERVERPROPERTY(N''InstanceDefaultBackupPath''));
IF NULLIF(@Ruta, N'''') IS NULL
    THROW 52011, N''La instancia no tiene una ruta de respaldo predeterminada.'', 1;

DECLARE @Archivo nvarchar(4000) = CONCAT(@Ruta, CASE WHEN RIGHT(@Ruta, 1) = N''\'' THEN N'''' ELSE N''\'' END,
    N''TallerAutomotriz_Agent_FULL_'', CONVERT(nvarchar(8), SYSDATETIME(), 112), N''_'',
    CONVERT(nvarchar(36), NEWID()), N''.bak'');

-- COPY_ONLY conserva la base de los respaldos diferenciales existentes.
BACKUP DATABASE TallerAutomotriz TO DISK = @Archivo WITH COPY_ONLY, CHECKSUM, COMPRESSION;
RESTORE VERIFYONLY FROM DISK = @Archivo WITH CHECKSUM;

PRINT CONCAT(N''Respaldo verificado: '', @Archivo);
'),
(2, N'Mantenimiento de indices', N'TallerAutomotriz', N'
SET NOCOUNT ON;
SET XACT_ABORT ON;

-- Umbral de laboratorio para que el catalogo pequeno permita demostrar la tecnica.
DECLARE @MinimoPaginas bigint = 4;
DECLARE @Esquema sysname, @Tabla sysname, @Indice sysname;
DECLARE @Particion int, @Paginas bigint, @Fragmentacion float;
DECLARE @Operacion nvarchar(10), @Limite int = 0;
DECLARE @Comando nvarchar(max);

DECLARE candidatos CURSOR LOCAL FAST_FORWARD FOR
    SELECT s.name, t.name, i.name,
           CASE WHEN ps.data_space_id IS NOT NULL THEN p.partition_number END,
           p.page_count, p.avg_fragmentation_in_percent,
           CASE WHEN p.avg_fragmentation_in_percent >= 30 OR i.allow_page_locks = 0
                THEN N''REBUILD'' ELSE N''REORGANIZE'' END
    FROM sys.dm_db_index_physical_stats(DB_ID(), NULL, NULL, NULL, N''LIMITED'') AS p
    JOIN sys.indexes AS i ON i.object_id = p.object_id AND i.index_id = p.index_id
    JOIN sys.tables AS t ON t.object_id = p.object_id
    JOIN sys.schemas AS s ON s.schema_id = t.schema_id
    LEFT JOIN sys.partition_schemes AS ps ON ps.data_space_id = i.data_space_id
    WHERE p.index_level = 0
      AND p.alloc_unit_type_desc = N''IN_ROW_DATA''
      AND t.is_ms_shipped = 0
      AND i.type IN (1, 2)
      AND i.is_disabled = 0
      AND i.is_hypothetical = 0
      AND p.page_count >= @MinimoPaginas
      AND p.avg_fragmentation_in_percent >= 5
    ORDER BY s.name, t.name, i.name, p.partition_number;

OPEN candidatos;
FETCH NEXT FROM candidatos INTO @Esquema, @Tabla, @Indice, @Particion, @Paginas, @Fragmentacion, @Operacion;
WHILE @@FETCH_STATUS = 0
BEGIN
    SET @Comando = CONCAT(N''ALTER INDEX '', QUOTENAME(@Indice), N'' ON '', QUOTENAME(@Esquema), N''.'',
        QUOTENAME(@Tabla), N'' '', @Operacion,
        CASE WHEN @Particion IS NOT NULL THEN CONCAT(N'' PARTITION = '', @Particion) END, N'';'');

    EXEC sys.sp_executesql @Comando;
    SET @Limite += 1;

    PRINT CONCAT(@Comando, N'' Paginas: '', @Paginas, N''. Fragmentacion inicial: '',
        CONVERT(decimal(6, 2), @Fragmentacion), N''%.'');

    FETCH NEXT FROM candidatos INTO @Esquema, @Tabla, @Indice, @Particion, @Paginas, @Fragmentacion, @Operacion;
END;
CLOSE candidatos;
DEALLOCATE candidatos;

PRINT CONCAT(N''Indices o particiones procesados: '', @Limite, N''. Paginas minimas: '', @MinimoPaginas, N''.'');
'),
(3, N'Reporte de repuestos bajo stock minimo', N'TallerAutomotriz', N'
SET NOCOUNT ON;

SELECT IdRepuesto, Codigo, Nombre, Existencia, StockMinimo,
       StockMinimo - Existencia AS UnidadesFaltantes
FROM dbo.Repuesto
WHERE Existencia < StockMinimo
ORDER BY UnidadesFaltantes DESC, Codigo, IdRepuesto;

PRINT CONCAT(N''Repuestos bajo stock minimo: '', @@ROWCOUNT);
');

BEGIN TRY
    BEGIN TRANSACTION;

    SELECT @JobId = job_id FROM dbo.sysjobs WHERE name = @Trabajo;
    IF @JobId IS NULL
        EXEC dbo.sp_add_job @job_name = @Trabajo, @enabled = 1, @description = @Descripcion,
            @notify_level_eventlog = 2, @job_id = @JobId OUTPUT;

    DECLARE @Paso int = 1;
    DECLARE @Nombre sysname, @Base sysname, @Comando nvarchar(max), @AlExito tinyint;

    WHILE @Paso <= 3
    BEGIN
        SELECT @Nombre = Nombre, @Base = BaseDatos, @Comando = Comando FROM @Pasos WHERE Paso = @Paso;
        SET @AlExito = CASE WHEN @Paso = 3 THEN 1 ELSE 3 END;

        -- 4 conserva la salida en historial y 8 guarda la ultima salida completa en msdb.
        IF EXISTS (SELECT 1 FROM dbo.sysjobsteps WHERE job_id = @JobId AND step_id = @Paso)
            EXEC dbo.sp_update_jobstep @job_id = @JobId, @step_id = @Paso, @step_name = @Nombre,
                @subsystem = N'TSQL', @database_name = @Base, @command = @Comando,
                @on_success_action = @AlExito, @on_fail_action = 2, @retry_attempts = 0, @flags = 12;
        ELSE
            EXEC dbo.sp_add_jobstep @job_id = @JobId, @step_id = @Paso, @step_name = @Nombre,
                @subsystem = N'TSQL', @database_name = @Base, @command = @Comando,
                @on_success_action = @AlExito, @on_fail_action = 2, @retry_attempts = 0, @flags = 12;

        SET @Paso += 1;
    END;

    EXEC dbo.sp_update_job @job_id = @JobId, @enabled = 1, @description = @Descripcion,
        @start_step_id = 1, @notify_level_eventlog = 2;

    IF NOT EXISTS (SELECT 1 FROM dbo.sysjobservers WHERE job_id = @JobId AND server_id = 0)
        EXEC dbo.sp_add_jobserver @job_id = @JobId, @server_name = N'(LOCAL)';

    COMMIT;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK;
    THROW;
END CATCH;

SELECT j.name AS Job, s.step_id AS Paso, s.step_name AS NombrePaso, s.database_name AS BaseDatos
FROM dbo.sysjobs AS j
JOIN dbo.sysjobsteps AS s ON s.job_id = j.job_id
WHERE j.job_id = @JobId
ORDER BY s.step_id;
GO
