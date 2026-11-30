/* =====================================================================
   Equipo 18 - Gestión de Servicios Automotrices
   Optimización - Script 02: medición ANTES de la intervención

   Consulta a optimizar: servicios de las órdenes de un vehículo.
   Es la operación central del historial por placa (vw_HistorialVehiculo y
   sp_HistorialVehiculo): une OrdenTrabajo con OrdenServicio por IdOrden.

   ANTES DE EJECUTAR:
   1. Activar "Incluir plan de ejecución real" (Ctrl+M) en SSMS.
   2. Ejecutar el script por bloques (GO) y tomar capturas de:
        - la pestaña Resultados con el plan de ejecución,
        - la pestaña Mensajes (STATISTICS IO y TIME).

   NOTA: DBCC DROPCLEANBUFFERS vacía la caché de datos de TODA la instancia.
   Usar solo en un equipo de pruebas (requiere permisos de administrador).
   ===================================================================== */

USE TallerAutomotriz_Opt;
GO

/* ---------------------------------------------------------------------
   1. Estado del escenario y evidencia disponible
   --------------------------------------------------------------------- */
SELECT 'OrdenTrabajo' AS Tabla, COUNT(*) AS Filas FROM dbo.OrdenTrabajo
UNION ALL
SELECT 'OrdenServicio', COUNT(*) FROM dbo.OrdenServicio;

-- Índices actuales de OrdenServicio (solo la PK)
SELECT i.name AS Indice, i.type_desc AS Tipo
FROM sys.indexes i
WHERE i.object_id = OBJECT_ID(N'dbo.OrdenServicio') AND i.name IS NOT NULL;

-- Tamaño de OrdenServicio en páginas (referencia para interpretar las lecturas)
SELECT SUM(ps.used_page_count) AS PaginasUsadas,
       SUM(ps.row_count)       AS Filas
FROM sys.dm_db_partition_stats ps
WHERE ps.object_id = OBJECT_ID(N'dbo.OrdenServicio') AND ps.index_id IN (0, 1);
GO

/* ---------------------------------------------------------------------
   2. Medición en frío (caché de datos y de planes limpias)
   --------------------------------------------------------------------- */
CHECKPOINT;
DBCC DROPCLEANBUFFERS;
ALTER DATABASE SCOPED CONFIGURATION CLEAR PROCEDURE_CACHE;
GO

SET STATISTICS IO ON;
SET STATISTICS TIME ON;

DECLARE @IdVehiculo INT = 777;

/*OPT_Q1*/
SELECT o.IdOrden, o.FechaIngreso, o.Estado,
       os.IdServicio, os.IdTecnico, os.Precio, os.Horas
FROM dbo.OrdenTrabajo o
JOIN dbo.OrdenServicio os ON os.IdOrden = o.IdOrden
WHERE o.IdVehiculo = @IdVehiculo
ORDER BY o.FechaIngreso DESC, o.IdOrden;

SET STATISTICS IO OFF;
SET STATISTICS TIME OFF;
GO

/* ---------------------------------------------------------------------
   3. Registrar la medición (duración, CPU y lecturas) desde el servidor
   --------------------------------------------------------------------- */
INSERT INTO dbo.MedicionOptimizacion
    (Etapa, DuracionMs, CpuMs, LecturasLogicas, LecturasFisicas, Filas)
SELECT TOP (1)
    'ANTES',
    qs.last_elapsed_time / 1000.0,
    qs.last_worker_time  / 1000.0,
    qs.last_logical_reads,
    qs.last_physical_reads,
    qs.last_rows
FROM sys.dm_exec_query_stats qs
CROSS APPLY sys.dm_exec_sql_text(qs.sql_handle) st
WHERE st.text LIKE N'%/*OPT_Q1*/%'
  AND st.text NOT LIKE N'%dm_exec_query_stats%'
ORDER BY qs.last_execution_time DESC;

SELECT * FROM dbo.MedicionOptimizacion WHERE Etapa = 'ANTES' ORDER BY IdMedicion;
GO

/* ---------------------------------------------------------------------
   4. Evidencia adicional: índice que el motor habría querido tener
   (puede no aparecer si el plan no lo registró; no es obligatorio)
   --------------------------------------------------------------------- */
SELECT mid.statement          AS Tabla,
       mid.equality_columns   AS ColumnasIgualdad,
       mid.inequality_columns AS ColumnasDesigualdad,
       mid.included_columns   AS ColumnasIncluidas,
       migs.user_seeks        AS Busquedas,
       migs.avg_user_impact   AS ImpactoPromedioPct
FROM sys.dm_db_missing_index_details mid
JOIN sys.dm_db_missing_index_groups mig       ON mig.index_handle = mid.index_handle
JOIN sys.dm_db_missing_index_group_stats migs ON migs.group_handle = mig.index_group_handle
WHERE mid.database_id = DB_ID()
  AND mid.statement LIKE N'%OrdenServicio%';
GO

/* ---------------------------------------------------------------------
   QUÉ ANOTAR (comportamiento observado):
   - En el plan de ejecución: operador usado sobre OrdenServicio
     (Table Scan / Clustered Index Scan) y tipo de unión (Hash Match).
   - En STATISTICS IO: lecturas lógicas de OrdenServicio.
   - En STATISTICS TIME: tiempo de CPU y tiempo transcurrido.
   --------------------------------------------------------------------- */
