-- Equipo 18 - Restaurar solo la copia vaciada por 02_SimularPerdida.sql.
USE master;
SET NOCOUNT ON;

IF UPPER(CONVERT(nvarchar(128), SERVERPROPERTY(N'ServerName'))) <> N'LEE\LEELEEVON'
    THROW 52300, N'Conecte la sesion a Lee\LeeLeeVon antes de ejecutar el ejercicio.', 1;
IF @@TRANCOUNT <> 0
    THROW 52301, N'Ejecute el ejercicio sin transacciones abiertas.', 1;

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

DECLARE @Archivo nvarchar(4000), @Posicion int;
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

IF NOT EXISTS (SELECT 1 FROM TallerAutomotriz_PruebaRecuperacion.dbo.TecnicoEspecialidad)
BEGIN
    DECLARE @Mdf nvarchar(4000), @Ldf nvarchar(4000);
    IF (SELECT COUNT(*) FROM sys.master_files WHERE database_id = DB_ID(N'TallerAutomotriz_PruebaRecuperacion')) <> 2
        THROW 52309, N'La copia debe tener un archivo de datos y uno de log.', 1;

    SELECT @Mdf = physical_name FROM sys.master_files
    WHERE database_id = DB_ID(N'TallerAutomotriz_PruebaRecuperacion') AND type = 0;
    SELECT @Ldf = physical_name FROM sys.master_files
    WHERE database_id = DB_ID(N'TallerAutomotriz_PruebaRecuperacion') AND type = 1;
    IF @Mdf IS NULL OR @Ldf IS NULL
        THROW 52310, N'No se reconocieron las rutas de la copia.', 1;

    RESTORE VERIFYONLY FROM DISK = @Archivo WITH FILE = @Posicion, CHECKSUM;
    DECLARE @Restaurar nvarchar(max) = N'RESTORE DATABASE [TallerAutomotriz_PruebaRecuperacion]
        FROM DISK = @Medio WITH FILE = @Set, CHECKSUM, RECOVERY, REPLACE,
        MOVE N''TallerAutomotriz'' TO N''' + REPLACE(@Mdf, N'''', N'''''') + N''',
        MOVE N''TallerAutomotriz_log'' TO N''' + REPLACE(@Ldf, N'''', N'''''') + N''';';
    EXEC sys.sp_executesql @Restaurar, N'@Medio nvarchar(4000), @Set int', @Medio = @Archivo, @Set = @Posicion;
END
ELSE
    PRINT N'La copia contiene filas. Para repetir la restauracion, ejecute primero el 02.';

SELECT (SELECT COUNT(*) FROM TallerAutomotriz_PruebaRecuperacion.dbo.TecnicoEspecialidad) AS FilasTrasRestaurar,
       (SELECT COUNT(*) FROM TallerAutomotriz.dbo.TecnicoEspecialidad) AS FilasOriginal;
GO
