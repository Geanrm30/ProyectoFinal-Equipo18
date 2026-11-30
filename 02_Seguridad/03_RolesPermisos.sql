-- Equipo 18 - Gestion de Servicios Automotrices
-- Integrante B - Roles, permisos y acceso a los objetos programables.

USE TallerAutomotriz;
GO

SET NOCOUNT ON;
SET XACT_ABORT ON;

IF @@TRANCOUNT <> 0
    THROW 52201, N'Ejecute el script sin una transaccion abierta.', 1;

-- El alta y los cambios de estado deben estar disponibles antes de revocar el acceso directo.
IF OBJECT_ID(N'dbo.sp_RegistrarOrden', N'P') IS NULL
    OR OBJECT_ID(N'dbo.sp_CambiarEstadoOrden', N'P') IS NULL
    OR OBJECT_ID(N'dbo.sp_HistorialVehiculo', N'P') IS NULL
    OR OBJECT_ID(N'dbo.vw_HistorialVehiculo', N'V') IS NULL
    OR OBJECT_ID(N'dbo.AuditoriaOrden', N'U') IS NULL
    OR NOT EXISTS (SELECT 1 FROM sys.triggers
                   WHERE object_id = OBJECT_ID(N'dbo.trg_OrdenTrabajo_Auditoria', N'TR')
                     AND parent_id = OBJECT_ID(N'dbo.OrdenTrabajo') AND is_disabled = 0)
    THROW 52202, N'Instale los procedimientos, la vista y la auditoria de ordenes antes de aplicar los permisos.', 1;

IF DATABASE_PRINCIPAL_ID(N'usuario_consulta') IS NULL OR DATABASE_PRINCIPAL_ID(N'usuario_operacion') IS NULL
    THROW 52203, N'Ejecute 02_Usuarios.sql antes de aplicar los permisos.', 1;

BEGIN TRY
    BEGIN TRANSACTION;

    IF DATABASE_PRINCIPAL_ID(N'rol_consulta') IS NULL
        CREATE ROLE rol_consulta AUTHORIZATION dbo;

    IF DATABASE_PRINCIPAL_ID(N'rol_operacion') IS NULL
        CREATE ROLE rol_operacion AUTHORIZATION dbo;

    -- Permisos de lectura para ambos roles.
    GRANT SELECT ON dbo.Vehiculo TO rol_consulta, rol_operacion;
    GRANT SELECT ON dbo.Cita TO rol_consulta, rol_operacion;
    GRANT SELECT ON dbo.OrdenTrabajo TO rol_consulta, rol_operacion;
    GRANT SELECT ON dbo.OrdenServicio TO rol_consulta, rol_operacion;
    GRANT SELECT ON dbo.Servicio TO rol_consulta, rol_operacion;
    GRANT SELECT ON dbo.Tecnico TO rol_consulta, rol_operacion;
    GRANT SELECT ON dbo.Repuesto TO rol_consulta, rol_operacion;
    GRANT SELECT ON dbo.OrdenRepuesto TO rol_consulta, rol_operacion;

    -- Alta y cambio de estado mediante los procedimientos validados.
    REVOKE INSERT, UPDATE ON dbo.OrdenTrabajo FROM rol_operacion;
    GRANT EXECUTE ON dbo.sp_RegistrarOrden TO rol_operacion;
    GRANT EXECUTE ON dbo.sp_CambiarEstadoOrden TO rol_operacion;
    GRANT EXECUTE ON dbo.sp_HistorialVehiculo TO rol_consulta, rol_operacion;
    GRANT SELECT ON dbo.vw_HistorialVehiculo TO rol_consulta, rol_operacion;

    DENY DELETE ON SCHEMA::dbo TO rol_consulta, rol_operacion;

    IF IS_ROLEMEMBER(N'rol_consulta', N'usuario_consulta') = 0
        ALTER ROLE rol_consulta ADD MEMBER usuario_consulta;

    IF IS_ROLEMEMBER(N'rol_operacion', N'usuario_operacion') = 0
        ALTER ROLE rol_operacion ADD MEMBER usuario_operacion;

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;

-- Mostrar membresias y permisos explicitos. El script 04 verifica los permisos efectivos.
SELECT r.name AS Rol, u.name AS Usuario
FROM sys.database_role_members AS drm
JOIN sys.database_principals AS r ON drm.role_principal_id = r.principal_id
JOIN sys.database_principals AS u ON drm.member_principal_id = u.principal_id
WHERE r.name IN (N'rol_consulta', N'rol_operacion')
ORDER BY r.name, u.name;

SELECT dp.name AS Rol, p.permission_name AS Permiso, p.state_desc AS Estado,
       CASE p.class WHEN 1 THEN OBJECT_NAME(p.major_id) WHEN 3 THEN SCHEMA_NAME(p.major_id) END AS Objeto
FROM sys.database_permissions AS p
JOIN sys.database_principals AS dp ON p.grantee_principal_id = dp.principal_id
WHERE dp.name IN (N'rol_consulta', N'rol_operacion')
ORDER BY Rol, Objeto, Permiso;
GO
