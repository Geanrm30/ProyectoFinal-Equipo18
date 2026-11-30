-- Equipo 18 - Carga de lectura sin bloqueo en una copia de respaldo preoptimizacion.
-- Suministrar el backup_set_id previamente verificado en Equipo18.BackupLineaBaseId.
USE TallerAutomotriz_PruebaRecuperacion;
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;

IF UPPER(CONVERT(nvarchar(128), SERVERPROPERTY(N'ServerName'))) <> N'LEE\LEELEEVON'
    THROW 52100, N'Conecte la sesion a la instancia Lee\LeeLeeVon.', 1;

DECLARE @Esperado int = TRY_CONVERT(int, SESSION_CONTEXT(N'Equipo18.BackupLineaBaseId'));
DECLARE @BackupId int, @FechaBackup datetime;
SELECT TOP (1) @BackupId = b.backup_set_id, @FechaBackup = b.backup_finish_date
FROM msdb.dbo.restorehistory AS r JOIN msdb.dbo.backupset AS b ON b.backup_set_id = r.backup_set_id
WHERE r.destination_database_name = DB_NAME() AND r.restore_type = 'D'
  AND b.database_name = N'TallerAutomotriz' AND b.has_backup_checksums = 1
ORDER BY r.restore_history_id DESC;

IF @Esperado IS NULL OR @BackupId IS NULL OR @Esperado <> @BackupId
    THROW 52510, N'Confirme el backup_set_id historico restaurado y suministre Equipo18.BackupLineaBaseId.', 1;
IF EXISTS (SELECT 1 FROM sys.indexes
           WHERE object_id = OBJECT_ID(N'dbo.OrdenServicio') AND name = N'IX_OrdenServicio_Orden')
   OR (SELECT COUNT(*) FROM sys.tables WHERE is_ms_shipped = 0) <> 10
   OR (SELECT COUNT(*) FROM dbo.TecnicoEspecialidad) <> 24
    THROW 52511, N'La copia no tiene el esquema y los datos iniciales esperados.', 1;

IF @@TRANCOUNT <> 0 OR EXISTS (
    SELECT 1 FROM sys.dm_exec_requests WHERE database_id = DB_ID() AND blocking_session_id > 0
)
    THROW 52512, N'Ejecute la linea base con la copia restaurada y sin bloqueos inducidos.', 1;

DECLARE @Corrida char(36) = CONVERT(char(36), NEWID());
DECLARE @Cargas table (Id int PRIMARY KEY, Escenario nvarchar(50), Consulta nvarchar(max), Marca nvarchar(60) NULL, Filas bigint NULL);
INSERT INTO @Cargas (Id, Escenario, Consulta) VALUES
(1,N'Ordenes del vehiculo 1',N'SELECT @n=COUNT_BIG(*) FROM dbo.OrdenTrabajo WHERE IdVehiculo=1;'),
(2,N'Servicios de la orden 1',N'SELECT @n=COUNT_BIG(*) FROM dbo.OrdenServicio WHERE IdOrden=1;'),
(3,N'Repuestos bajo el minimo',N'SELECT @n=COUNT_BIG(*) FROM dbo.Repuesto WHERE Existencia<StockMinimo;');

DECLARE @Id int = 1, @Marca nvarchar(60), @Consulta nvarchar(max), @Filas bigint;
WHILE @Id <= 3
BEGIN
    SET @Marca = CONCAT(N'E18BASE:', @Corrida, N':', @Id);
    SELECT @Consulta = CONCAT(N'/* ', @Marca, N' */ ', Consulta) FROM @Cargas WHERE Id = @Id;

    -- Una ejecucion de calentamiento y una medida. No se vacian caches compartidas.
    EXEC sys.sp_executesql @Consulta, N'@n bigint OUTPUT', @n = @Filas OUTPUT;
    EXEC sys.sp_executesql @Consulta, N'@n bigint OUTPUT', @n = @Filas OUTPUT;
    UPDATE @Cargas SET Marca = @Marca, Filas = @Filas WHERE Id = @Id;
    SET @Id += 1;
END;

DECLARE @Medidas table (
    Id int, Escenario nvarchar(50), Filas bigint, DuracionMs decimal(19,3), CpuMs decimal(19,3),
    LecturasLogicas bigint, LecturasFisicas bigint, EscriturasLogicas bigint, Ejecuciones bigint
);
INSERT INTO @Medidas
SELECT c.Id, c.Escenario, c.Filas, q.last_elapsed_time / 1000.0, q.last_worker_time / 1000.0,
       q.last_logical_reads, q.last_physical_reads, q.last_logical_writes, q.execution_count
FROM @Cargas AS c CROSS APPLY (
    SELECT TOP (1) qs.last_elapsed_time, qs.last_worker_time, qs.last_logical_reads,
           qs.last_physical_reads, qs.last_logical_writes, qs.execution_count
    FROM sys.dm_exec_query_stats AS qs CROSS APPLY sys.dm_exec_sql_text(qs.sql_handle) AS st
    WHERE CHARINDEX(c.Marca, st.text) > 0
    ORDER BY qs.last_execution_time DESC
) AS q;

IF (SELECT COUNT(*) FROM @Medidas WHERE Ejecuciones = 2) <> 3
    THROW 52513, N'La cache no conserva las tres mediciones. Repita la corrida.', 1;
IF EXISTS (SELECT 1 FROM sys.dm_exec_requests WHERE database_id = DB_ID() AND blocking_session_id > 0)
    THROW 52514, N'Se detecto un bloqueo en la copia durante la medicion. Repita sin interferencia.', 1;

SELECT DB_NAME() AS BaseMedida, @BackupId AS BackupSetId, @FechaBackup AS FechaBackup,
       SYSDATETIMEOFFSET() AS MedidoEn, @Corrida AS Corrida;
SELECT Escenario, Filas, DuracionMs, CpuMs, LecturasLogicas, LecturasFisicas, EscriturasLogicas, Ejecuciones
FROM @Medidas ORDER BY Id;
GO
