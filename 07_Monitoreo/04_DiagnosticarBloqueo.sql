-- Ejecutar en una tercera conexion. Espera hasta 35 s para observar A y B.
USE TallerAutomotriz;
SET NOCOUNT ON;

IF UPPER(CONVERT(nvarchar(128), SERVERPROPERTY(N'ServerName'))) <> N'LEE\LEELEEVON'
    THROW 52100, N'Conecte la sesion a la instancia Lee\LeeLeeVon.', 1;

DECLARE @MarcaA varbinary(128) = CONVERT(varbinary(128), 'Equipo18.M07.A');
DECLARE @MarcaB varbinary(128) = CONVERT(varbinary(128), 'Equipo18.M07.B');
DECLARE @Limite datetime2(3) = DATEADD(second, 35, SYSDATETIME());
DECLARE @A smallint, @B smallint;

WHILE @B IS NULL AND SYSDATETIME() < @Limite
BEGIN
    SELECT TOP (1) @A = a.session_id, @B = r.session_id
    FROM sys.dm_exec_requests AS r
    JOIN sys.dm_exec_requests AS a ON a.session_id = r.blocking_session_id
    WHERE r.database_id = DB_ID() AND r.wait_type LIKE N'LCK[_]M[_]%' AND r.wait_time >= 600
      AND SUBSTRING(a.context_info, 1, DATALENGTH(@MarcaA)) = @MarcaA
      AND SUBSTRING(r.context_info, 1, DATALENGTH(@MarcaB)) = @MarcaB
    ORDER BY r.wait_time DESC;

    IF @B IS NULL WAITFOR DELAY '00:00:00.200';
END;

IF @B IS NULL
    THROW 52130, N'No hubo un bloqueo de la prueba durante la ventana de observacion.', 1;

-- Cadena de bloqueo y tipo de espera real.
SELECT SYSDATETIME() AS ObservadoEn, r.blocking_session_id AS Bloqueadora, r.session_id AS Bloqueada,
       r.status AS EstadoBloqueada, r.wait_type AS TipoEspera, r.wait_time AS EsperaMs,
       r.wait_resource AS Recurso, a.open_transaction_count AS TransaccionesBloqueadora
FROM sys.dm_exec_requests AS r
JOIN sys.dm_exec_sessions AS a ON a.session_id = r.blocking_session_id
WHERE r.session_id = @B AND r.blocking_session_id = @A;

-- Confirma los modos GRANT y WAIT sobre la clave del mismo indice.
SELECT l.request_session_id AS Sesion, l.resource_type AS TipoRecurso, l.request_mode AS Modo,
       l.request_status AS EstadoLock, OBJECT_NAME(p.object_id) AS Tabla, i.name AS Indice,
       l.resource_description AS Recurso
FROM sys.dm_tran_locks AS l
JOIN sys.partitions AS p ON p.hobt_id = l.resource_associated_entity_id
JOIN sys.indexes AS i ON i.object_id = p.object_id AND i.index_id = p.index_id
WHERE l.resource_database_id = DB_ID() AND l.resource_type = N'KEY'
  AND l.request_session_id IN (@A, @B) AND p.object_id = OBJECT_ID(N'dbo.Repuesto')
ORDER BY CASE WHEN l.request_session_id = @A THEN 0 ELSE 1 END, l.request_status;
GO
