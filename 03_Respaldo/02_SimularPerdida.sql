-- Equipo 18 - Simulacion repetible de perdida exclusivamente en la copia de laboratorio.
USE master;
SET NOCOUNT ON;

IF UPPER(CONVERT(nvarchar(128), SERVERPROPERTY(N'ServerName'))) <> N'LEE\LEELEEVON'
    THROW 52300, N'Conecte la sesion a Lee\LeeLeeVon antes de ejecutar el ejercicio.', 1;
IF @@TRANCOUNT <> 0
    THROW 52301, N'Ejecute el ejercicio sin transacciones abiertas.', 1;

DECLARE @Archivo nvarchar(4000), @Posicion int;

IF DB_ID(N'TallerAutomotriz_PruebaRecuperacion') IS NULL
BEGIN
    -- Preferir el respaldo manual mas reciente del ejercicio sobre los archivos programados del Agent.
    SELECT TOP (1) @Archivo = m.physical_device_name, @Posicion = b.position
    FROM msdb.dbo.backupset AS b
    JOIN msdb.dbo.backupmediafamily AS m ON m.media_set_id = b.media_set_id
    WHERE b.database_name = N'TallerAutomotriz' AND b.type = 'D' AND b.is_copy_only = 1
      AND b.has_backup_checksums = 1 AND b.is_damaged = 0 AND m.device_type = 2
      AND CHARINDEX(N'TallerAutomotriz_FULL_', m.physical_device_name) > 0
    ORDER BY b.backup_finish_date DESC, b.backup_set_id DESC;

    IF @Archivo IS NULL
        THROW 52302, N'Ejecute 01_Backup.sql para crear el respaldo manual del ejercicio.', 1;

    DECLARE @Datos nvarchar(4000) = CONVERT(nvarchar(4000), SERVERPROPERTY(N'InstanceDefaultDataPath'));
    DECLARE @Log nvarchar(4000) = CONVERT(nvarchar(4000), SERVERPROPERTY(N'InstanceDefaultLogPath'));
    IF NULLIF(@Datos, N'') IS NULL OR NULLIF(@Log, N'') IS NULL
        THROW 52303, N'No se encontraron las rutas predeterminadas de la instancia.', 1;

    DECLARE @Mdf nvarchar(4000) = CONCAT(@Datos, CASE WHEN RIGHT(@Datos,1) <> N'\' THEN N'\' END,
        N'TallerAutomotriz_PruebaRecuperacion.mdf');
    DECLARE @Ldf nvarchar(4000) = CONCAT(@Log, CASE WHEN RIGHT(@Log,1) <> N'\' THEN N'\' END,
        N'TallerAutomotriz_PruebaRecuperacion_log.ldf');

    RESTORE VERIFYONLY FROM DISK = @Archivo WITH FILE = @Posicion, CHECKSUM;
    DECLARE @Restaurar nvarchar(max) = N'RESTORE DATABASE [TallerAutomotriz_PruebaRecuperacion]
        FROM DISK = @Medio WITH FILE = @Set, CHECKSUM, RECOVERY,
        MOVE N''TallerAutomotriz'' TO N''' + REPLACE(@Mdf, N'''', N'''''') + N''',
        MOVE N''TallerAutomotriz_log'' TO N''' + REPLACE(@Ldf, N'''', N'''''') + N''';';
    EXEC sys.sp_executesql @Restaurar, N'@Medio nvarchar(4000), @Set int', @Medio = @Archivo, @Set = @Posicion;
END;

IF NOT EXISTS (
    SELECT 1 FROM sys.databases WHERE name = N'TallerAutomotriz_PruebaRecuperacion' AND state_desc = N'ONLINE'
)
    THROW 52305, N'La copia de recuperacion debe estar ONLINE.', 1;

IF EXISTS (
    SELECT 1
    FROM sys.master_files AS copia JOIN sys.master_files AS original ON original.physical_name = copia.physical_name
    WHERE copia.database_id = DB_ID(N'TallerAutomotriz_PruebaRecuperacion')
      AND original.database_id = DB_ID(N'TallerAutomotriz')
)
    THROW 52306, N'La copia y la base original comparten rutas. Se cancelo el ejercicio.', 1;

-- Solo aceptar la ultima restauracion completa, con checksum, que proviene del respaldo manual del proyecto.
DECLARE @Origen sysname, @Tipo char(1), @Checksum bit, @Dispositivo tinyint;
SELECT TOP (1) @Origen = b.database_name, @Tipo = r.restore_type, @Checksum = b.has_backup_checksums,
       @Dispositivo = m.device_type, @Archivo = m.physical_device_name, @Posicion = b.position
FROM msdb.dbo.restorehistory AS r
JOIN msdb.dbo.backupset AS b ON b.backup_set_id = r.backup_set_id
JOIN msdb.dbo.backupmediafamily AS m ON m.media_set_id = b.media_set_id
WHERE r.destination_database_name = N'TallerAutomotriz_PruebaRecuperacion'
ORDER BY r.restore_history_id DESC, m.family_sequence_number;

IF ISNULL(@Origen, N'') <> N'TallerAutomotriz' OR ISNULL(@Tipo, '') <> 'D' OR ISNULL(@Checksum, 0) <> 1
   OR ISNULL(@Dispositivo, 0) <> 2 OR ISNULL(CHARINDEX(N'TallerAutomotriz_FULL_', @Archivo), 0) = 0
    THROW 52307, N'No se reconocio la procedencia de la copia. No se realizaron cambios.', 1;

DECLARE @Antes int, @Despues int, @Original int;
SET XACT_ABORT ON;
BEGIN TRY
    BEGIN TRANSACTION;
    -- El bloqueo de la tabla de prueba hace atomicos el conteo y la perdida simulada.
    SELECT @Antes = COUNT(*) FROM TallerAutomotriz_PruebaRecuperacion.dbo.TecnicoEspecialidad WITH (TABLOCKX, HOLDLOCK);
    IF @Antes > 0
        DELETE FROM TallerAutomotriz_PruebaRecuperacion.dbo.TecnicoEspecialidad;
    SELECT @Despues = COUNT(*) FROM TallerAutomotriz_PruebaRecuperacion.dbo.TecnicoEspecialidad;
    IF @Despues <> 0
        THROW 52308, N'La perdida simulada dejo registros en la copia.', 1;
    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;

SELECT @Original = COUNT(*) FROM TallerAutomotriz.dbo.TecnicoEspecialidad;
SELECT @Antes AS AntesEnCopia, @Despues AS DespuesEnCopia, @Original AS FilasOriginal,
       CASE WHEN @Antes = 0 THEN N'Perdida ya simulada; ejecute 03_Restauracion.sql.'
            ELSE N'Perdida simulada en la copia.' END AS Estado;
GO
