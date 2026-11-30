/* =====================================================================
   Equipo 18 - Gestión de Servicios Automotrices
   Documentación - Script 01: catálogo del sistema de TallerAutomotriz

   Consulta las vistas del catálogo (sys.*) para documentar la base
   directamente desde el motor, sin escribir nada a mano:
     1. Resumen de objetos
     2. Tablas
     3. Columnas
     4. Llaves primarias y restricciones únicas
     5. Relaciones (llaves foráneas)
     6. Restricciones CHECK
     7. Valores por defecto
     8. Índices
     9. Vistas
    10. Funciones
    11. Procedimientos almacenados
    12. Triggers
    13. Dependencias entre objetos programables

   Solo lectura: no modifica nada. Ejecutar por bloques (cada bloque
   termina en GO) y tomar una captura de cada resultado.
   ===================================================================== */
USE TallerAutomotriz;
GO

/* ---------------------------------------------------------------------
   1. Resumen de objetos del usuario (sin objetos del sistema)
   --------------------------------------------------------------------- */
SELECT o.type_desc AS TipoObjeto, COUNT(*) AS Cantidad
FROM sys.objects o
WHERE o.is_ms_shipped = 0
  AND o.parent_object_id = 0
  AND o.type IN ('U', 'V', 'P', 'FN', 'IF', 'TF')
GROUP BY o.type_desc
UNION ALL
SELECT 'TRIGGER', COUNT(*) FROM sys.triggers WHERE is_ms_shipped = 0 AND parent_class = 1
UNION ALL
SELECT 'INDEX (sin PK ni UNIQUE constraint)', COUNT(*)
FROM sys.indexes i
JOIN sys.objects o ON o.object_id = i.object_id
WHERE o.is_ms_shipped = 0 AND o.type = 'U'
  AND i.type > 0 AND i.is_primary_key = 0 AND i.is_unique_constraint = 0
ORDER BY TipoObjeto;
GO

/* ---------------------------------------------------------------------
   2. Tablas: filas y número de columnas
   --------------------------------------------------------------------- */
SELECT s.name AS Esquema,
       t.name AS Tabla,
       (SELECT COUNT(*) FROM sys.columns c WHERE c.object_id = t.object_id) AS Columnas,
       (SELECT SUM(ps.row_count) FROM sys.dm_db_partition_stats ps
         WHERE ps.object_id = t.object_id AND ps.index_id IN (0, 1)) AS Filas,
       t.create_date AS FechaCreacion
FROM sys.tables t
JOIN sys.schemas s ON s.schema_id = t.schema_id
WHERE t.is_ms_shipped = 0
ORDER BY t.name;
GO

/* ---------------------------------------------------------------------
   3. Columnas: tipo, nulabilidad, identidad, valor por defecto y llave
   --------------------------------------------------------------------- */
SELECT t.name AS Tabla,
       c.column_id AS Orden,
       c.name AS Columna,
       CASE
            WHEN ty.name IN ('varchar', 'char', 'varbinary')
                 THEN ty.name + '(' + CASE WHEN c.max_length = -1 THEN 'MAX'
                                           ELSE CAST(c.max_length AS VARCHAR(10)) END + ')'
            WHEN ty.name IN ('nvarchar', 'nchar')
                 THEN ty.name + '(' + CASE WHEN c.max_length = -1 THEN 'MAX'
                                           ELSE CAST(c.max_length / 2 AS VARCHAR(10)) END + ')'
            WHEN ty.name IN ('decimal', 'numeric')
                 THEN ty.name + '(' + CAST(c.precision AS VARCHAR(5)) + ',' + CAST(c.scale AS VARCHAR(5)) + ')'
            WHEN ty.name IN ('datetime2', 'time', 'datetimeoffset')
                 THEN ty.name + '(' + CAST(c.scale AS VARCHAR(5)) + ')'
            ELSE ty.name
       END AS TipoDato,
       CASE WHEN c.is_nullable = 1 THEN 'NULL' ELSE 'NOT NULL' END AS Nulabilidad,
       CASE WHEN c.is_identity = 1 THEN 'IDENTITY' ELSE '' END AS Identidad,
       ISNULL(dc.definition, '') AS ValorPorDefecto,
       CASE WHEN EXISTS (SELECT 1
                         FROM sys.indexes i
                         JOIN sys.index_columns ic
                           ON ic.object_id = i.object_id AND ic.index_id = i.index_id
                         WHERE i.object_id = c.object_id
                           AND i.is_primary_key = 1
                           AND ic.column_id = c.column_id)
            THEN 'PK' ELSE '' END AS Llave
FROM sys.tables t
JOIN sys.columns c ON c.object_id = t.object_id
JOIN sys.types ty ON ty.user_type_id = c.user_type_id
LEFT JOIN sys.default_constraints dc
       ON dc.parent_object_id = c.object_id AND dc.parent_column_id = c.column_id
WHERE t.is_ms_shipped = 0
ORDER BY t.name, c.column_id;
GO

/* ---------------------------------------------------------------------
   4. Llaves primarias y restricciones únicas
   --------------------------------------------------------------------- */
SELECT t.name AS Tabla,
       i.name AS Restriccion,
       CASE WHEN i.is_primary_key = 1 THEN 'PRIMARY KEY' ELSE 'UNIQUE' END AS Tipo,
       STRING_AGG(c.name, ', ') WITHIN GROUP (ORDER BY ic.key_ordinal) AS Columnas
FROM sys.tables t
JOIN sys.indexes i ON i.object_id = t.object_id
JOIN sys.index_columns ic ON ic.object_id = i.object_id AND ic.index_id = i.index_id
JOIN sys.columns c ON c.object_id = ic.object_id AND c.column_id = ic.column_id
WHERE t.is_ms_shipped = 0
  AND (i.is_primary_key = 1 OR i.is_unique_constraint = 1)
GROUP BY t.name, i.name, i.is_primary_key
ORDER BY t.name, Tipo DESC, i.name;
GO

/* ---------------------------------------------------------------------
   5. Relaciones (llaves foráneas): hijo -> padre
   --------------------------------------------------------------------- */
SELECT fk.name AS LlaveForanea,
       OBJECT_NAME(fk.parent_object_id) AS TablaHija,
       STRING_AGG(pc.name, ', ') WITHIN GROUP (ORDER BY fkc.constraint_column_id) AS ColumnaHija,
       OBJECT_NAME(fk.referenced_object_id) AS TablaPadre,
       STRING_AGG(rc.name, ', ') WITHIN GROUP (ORDER BY fkc.constraint_column_id) AS ColumnaPadre,
       fk.delete_referential_action_desc AS AlEliminar,
       fk.update_referential_action_desc AS AlActualizar
FROM sys.foreign_keys fk
JOIN sys.foreign_key_columns fkc ON fkc.constraint_object_id = fk.object_id
JOIN sys.columns pc ON pc.object_id = fkc.parent_object_id AND pc.column_id = fkc.parent_column_id
JOIN sys.columns rc ON rc.object_id = fkc.referenced_object_id AND rc.column_id = fkc.referenced_column_id
GROUP BY fk.name, fk.parent_object_id, fk.referenced_object_id,
         fk.delete_referential_action_desc, fk.update_referential_action_desc
ORDER BY TablaHija, fk.name;
GO

/* ---------------------------------------------------------------------
   6. Restricciones CHECK (reglas de dominio)
   --------------------------------------------------------------------- */
SELECT OBJECT_NAME(cc.parent_object_id) AS Tabla,
       cc.name AS Restriccion,
       cc.definition AS Regla,
       CASE WHEN cc.is_disabled = 1 THEN 'Deshabilitada' ELSE 'Activa' END AS Estado
FROM sys.check_constraints cc
WHERE cc.is_ms_shipped = 0
ORDER BY Tabla, cc.name;
GO

/* ---------------------------------------------------------------------
   7. Valores por defecto
   --------------------------------------------------------------------- */
SELECT OBJECT_NAME(dc.parent_object_id) AS Tabla,
       c.name AS Columna,
       dc.name AS Restriccion,
       dc.definition AS ValorPorDefecto
FROM sys.default_constraints dc
JOIN sys.columns c ON c.object_id = dc.parent_object_id AND c.column_id = dc.parent_column_id
WHERE dc.is_ms_shipped = 0
ORDER BY Tabla, c.name;
GO

/* ---------------------------------------------------------------------
   8. Índices: tipo, unicidad, filtro, columnas clave e incluidas
   --------------------------------------------------------------------- */
SELECT t.name AS Tabla,
       i.name AS Indice,
       i.type_desc AS Tipo,
       CASE WHEN i.is_primary_key = 1 THEN 'PRIMARY KEY'
            WHEN i.is_unique_constraint = 1 THEN 'UNIQUE constraint'
            WHEN i.is_unique = 1 THEN 'UNIQUE index'
            ELSE 'No único' END AS Unicidad,
       STRING_AGG(CASE WHEN ic.is_included_column = 0 THEN c.name END, ', ')
            WITHIN GROUP (ORDER BY ic.key_ordinal) AS ColumnasClave,
       STRING_AGG(CASE WHEN ic.is_included_column = 1 THEN c.name END, ', ')
            WITHIN GROUP (ORDER BY ic.index_column_id) AS ColumnasIncluidas,
       ISNULL(i.filter_definition, '') AS Filtro
FROM sys.tables t
JOIN sys.indexes i ON i.object_id = t.object_id
JOIN sys.index_columns ic ON ic.object_id = i.object_id AND ic.index_id = i.index_id
JOIN sys.columns c ON c.object_id = ic.object_id AND c.column_id = ic.column_id
WHERE t.is_ms_shipped = 0 AND i.type > 0
GROUP BY t.name, i.name, i.type_desc, i.is_primary_key, i.is_unique_constraint,
         i.is_unique, i.filter_definition
ORDER BY t.name, i.name;
GO

/* ---------------------------------------------------------------------
   9. Vistas (con las tablas que consultan)
   --------------------------------------------------------------------- */
SELECT v.name AS Vista,
       OBJECTPROPERTY(v.object_id, 'IsSchemaBound') AS ConSchemabinding,
       (SELECT STRING_AGG(x.Ref, ', ') WITHIN GROUP (ORDER BY x.Ref)
          FROM (SELECT DISTINCT d.referenced_entity_name AS Ref
                FROM sys.sql_expression_dependencies d
                WHERE d.referencing_id = v.object_id
                  AND d.referenced_id IS NOT NULL) x) AS Consulta,
       v.create_date AS FechaCreacion
FROM sys.views v
WHERE v.is_ms_shipped = 0
ORDER BY v.name;
GO

/* ---------------------------------------------------------------------
   10. Funciones escalares y de tabla: parámetros y tipo de retorno
   --------------------------------------------------------------------- */
SELECT o.name AS Funcion,
       o.type_desc AS Tipo,
       ISNULL((SELECT STRING_AGG(p.name + ' ' + TYPE_NAME(p.user_type_id), ', ')
                      WITHIN GROUP (ORDER BY p.parameter_id)
               FROM sys.parameters p
               WHERE p.object_id = o.object_id AND p.parameter_id > 0), '(sin parámetros)') AS Parametros,
       ISNULL((SELECT TYPE_NAME(p.user_type_id)
               FROM sys.parameters p
               WHERE p.object_id = o.object_id AND p.parameter_id = 0), 'tabla') AS Retorna,
       OBJECTPROPERTY(o.object_id, 'IsDeterministic') AS EsDeterminista,
       o.create_date AS FechaCreacion
FROM sys.objects o
WHERE o.is_ms_shipped = 0 AND o.type IN ('FN', 'IF', 'TF')
ORDER BY o.name;
GO

/* ---------------------------------------------------------------------
   11. Procedimientos almacenados y sus parámetros
   --------------------------------------------------------------------- */
SELECT o.name AS Procedimiento,
       ISNULL((SELECT STRING_AGG(
                    p.name + ' ' + TYPE_NAME(p.user_type_id)
                           + CASE WHEN p.has_default_value = 1 THEN ' = (opcional)' ELSE '' END, ', ')
                      WITHIN GROUP (ORDER BY p.parameter_id)
               FROM sys.parameters p
               WHERE p.object_id = o.object_id), '(sin parámetros)') AS Parametros,
       o.create_date AS FechaCreacion,
       o.modify_date AS UltimaModificacion
FROM sys.procedures o
WHERE o.is_ms_shipped = 0
ORDER BY o.name;
GO

/* ---------------------------------------------------------------------
   12. Triggers: tabla, tipo y eventos
   --------------------------------------------------------------------- */
SELECT tr.name AS Trigger_,
       OBJECT_NAME(tr.parent_id) AS Tabla,
       CASE WHEN tr.is_instead_of_trigger = 1 THEN 'INSTEAD OF' ELSE 'AFTER' END AS Momento,
       (SELECT STRING_AGG(te.type_desc, ', ') WITHIN GROUP (ORDER BY te.type_desc)
        FROM sys.trigger_events te WHERE te.object_id = tr.object_id) AS Eventos,
       CASE WHEN tr.is_disabled = 1 THEN 'Deshabilitado' ELSE 'Habilitado' END AS Estado,
       tr.create_date AS FechaCreacion
FROM sys.triggers tr
WHERE tr.is_ms_shipped = 0 AND tr.parent_class = 1
ORDER BY Tabla, tr.name;
GO

/* ---------------------------------------------------------------------
   13. Dependencias: qué objetos usa cada objeto programable
   --------------------------------------------------------------------- */
SELECT OBJECT_NAME(d.referencing_id) AS ObjetoProgramable,
       o.type_desc AS Tipo,
       d.referenced_entity_name AS Usa,
       ISNULL(ro.type_desc, 'N/D') AS TipoUsado
FROM sys.sql_expression_dependencies d
JOIN sys.objects o ON o.object_id = d.referencing_id
LEFT JOIN sys.objects ro ON ro.object_id = d.referenced_id
WHERE o.is_ms_shipped = 0
  AND (o.type IN ('V', 'P', 'FN', 'IF', 'TF') OR o.type = 'TR')
  AND d.referenced_id IS NOT NULL
GROUP BY OBJECT_NAME(d.referencing_id), o.type_desc, d.referenced_entity_name, ro.type_desc
ORDER BY ObjetoProgramable, Usa;
GO
