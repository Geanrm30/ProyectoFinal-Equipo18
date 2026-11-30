-- Equipo 18 - Seguridad. Ejecutar como administrador desde una conexion sin transaccion.
-- TallerAutomotriz: comprobaciones de permisos y validaciones sin crear ordenes.
-- TallerAutomotriz_PruebaSeguridad: incluye alta, cambio de estado y auditoria con ROLLBACK.
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET IMPLICIT_TRANSACTIONS OFF;
SET XACT_ABORT OFF;

IF @@TRANCOUNT <> 0 OR DB_NAME() NOT IN (N'TallerAutomotriz', N'TallerAutomotriz_PruebaSeguridad')
    THROW 52210, N'Seleccione la base principal o la copia de seguridad del ejercicio, sin transacciones abiertas.', 1;

IF OBJECT_ID(N'dbo.sp_RegistrarOrden', N'P') IS NULL
    OR OBJECT_ID(N'dbo.sp_CambiarEstadoOrden', N'P') IS NULL
    OR OBJECT_ID(N'dbo.sp_HistorialVehiculo', N'P') IS NULL
    OR OBJECT_ID(N'dbo.vw_HistorialVehiculo', N'V') IS NULL
    OR OBJECT_ID(N'dbo.AuditoriaOrden', N'U') IS NULL
    OR NOT EXISTS (SELECT 1 FROM sys.triggers
                   WHERE object_id = OBJECT_ID(N'dbo.trg_OrdenTrabajo_Auditoria', N'TR')
                     AND parent_id = OBJECT_ID(N'dbo.OrdenTrabajo') AND is_disabled = 0)
    THROW 52211, N'Instale y habilite los objetos programables requeridos antes de ejecutar las pruebas.', 1;

DECLARE @Resultados table (
    Id int IDENTITY PRIMARY KEY, Usuario sysname, Prueba nvarchar(42),
    ErrorSQL int NULL, Resultado nvarchar(12), Mensaje nvarchar(2048)
);
DECLARE @Casos table (
    Id int IDENTITY PRIMARY KEY, Usuario sysname, Prueba nvarchar(42),
    Sentencia nvarchar(400), ErrorEsperado int
);
DECLARE @Historial table (
    Placa varchar(10), Marca nvarchar(40), Modelo nvarchar(40), Cliente nvarchar(121),
    IdOrden int, FechaIngreso datetime2(0), FechaSalida datetime2(0), EstadoOrden varchar(20),
    Servicio nvarchar(80), TipoServicio varchar(12), Tecnico nvarchar(100),
    PrecioServicio decimal(12,2), Horas decimal(12,2)
);
DECLARE @Auditoria table (
    IdOrden int, Accion varchar(10), EstadoAnterior varchar(20), EstadoNuevo varchar(20),
    TotalAnterior decimal(12,2), TotalNuevo decimal(12,2), Usuario sysname, Fecha datetime2(0)
);

DECLARE @Consulta sysname = N'usuario_consulta', @Operacion sysname = N'usuario_operacion',
        @Usuario sysname, @Impersonando bit = 0, @Prueba nvarchar(42),
        @Error int, @ErrorEsperado int, @Mensaje nvarchar(2048), @Sentencia nvarchar(400),
        @Id int, @Orden int, @Vehiculo int, @Placa varchar(10), @Cita int, @NuevaOrden int,
        @Filas int, @Esperadas int, @Auditor sysname;

BEGIN TRY
    -- Seleccionar una orden existente con un posible salto de estado.
    SELECT TOP (1) @Orden = o.IdOrden, @Vehiculo = v.IdVehiculo, @Placa = v.Placa
    FROM dbo.OrdenTrabajo AS o JOIN dbo.Vehiculo AS v ON v.IdVehiculo = o.IdVehiculo
    WHERE o.Estado = 'EnDiagnostico'
    ORDER BY o.IdOrden;

    SELECT @Esperadas = COUNT(*) FROM dbo.vw_HistorialVehiculo WHERE Placa = @Placa;
    IF @Orden IS NULL OR @Esperadas = 0
        THROW 52212, N'La muestra inicial debe incluir una orden EnDiagnostico con historial.', 1;

    SET @Usuario = @Consulta;
    WHILE @Usuario IS NOT NULL
    BEGIN
        DELETE FROM @Historial;
        EXECUTE AS USER = @Usuario;
        SET @Impersonando = 1;
        SELECT @Filas = COUNT(*) FROM dbo.vw_HistorialVehiculo WHERE Placa = @Placa;
        INSERT INTO @Historial EXEC dbo.sp_HistorialVehiculo @Placa = @Placa;
        REVERT;
        SET @Impersonando = 0;

        IF @Filas <> @Esperadas
            OR (SELECT COUNT(*) FROM @Historial WHERE Placa = @Placa) <> @Esperadas
            OR EXISTS (SELECT 1 FROM @Historial WHERE Placa <> @Placa OR Placa IS NULL)
            THROW 52213, N'La vista y el procedimiento deben devolver todo el historial del vehiculo indicado.', 1;

        INSERT INTO @Resultados (Usuario, Prueba, Resultado, Mensaje)
        VALUES (@Usuario, N'SELECT vw_HistorialVehiculo', N'Permitida', CONCAT(@Filas, N' filas.')),
               (@Usuario, N'EXEC sp_HistorialVehiculo', N'Permitida', CONCAT(@Esperadas, N' filas de la placa solicitada.'));
        SET @Usuario = CASE WHEN @Usuario = @Consulta THEN @Operacion END;
    END;

    -- Las sentencias directas se compilan con sus columnas reales y no afectan filas
    -- aunque alguien vuelva a habilitar por error el permiso que se comprueba.
    INSERT INTO @Casos (Usuario, Prueba, Sentencia, ErrorEsperado)
    SELECT u.Usuario, c.Prueba, c.Sentencia, 229
    FROM (VALUES (@Consulta), (@Operacion)) AS u (Usuario)
    CROSS JOIN (VALUES
        (N'INSERT directo como Entregada', N'INSERT dbo.OrdenTrabajo (IdVehiculo, Estado) SELECT @Vehiculo, ''Entregada'' WHERE 1 = 0;'),
        (N'UPDATE directo hacia Entregada', N'UPDATE dbo.OrdenTrabajo SET Estado = ''Entregada'' WHERE 1 = 0;'),
        (N'DELETE directo', N'DELETE dbo.OrdenTrabajo WHERE 1 = 0;')
    ) AS c (Prueba, Sentencia);

    INSERT INTO @Casos (Usuario, Prueba, Sentencia, ErrorEsperado) VALUES
        (@Consulta, N'EXEC sp_RegistrarOrden', N'EXEC dbo.sp_RegistrarOrden @IdVehiculo = 0;', 229),
        (@Consulta, N'EXEC sp_CambiarEstadoOrden', N'EXEC dbo.sp_CambiarEstadoOrden @IdOrden = 0, @NuevoEstado = ''Entregada'';', 229),
        (@Operacion, N'Alta con vehiculo invalido', N'EXEC dbo.sp_RegistrarOrden @IdVehiculo = 0;', 50040),
        (@Operacion, N'Cambio a estado inexistente', N'EXEC dbo.sp_CambiarEstadoOrden @IdOrden = @Orden, @NuevoEstado = ''Inexistente'';', 50021),
        (@Operacion, N'Salto EnDiagnostico a Entregada', N'EXEC dbo.sp_CambiarEstadoOrden @IdOrden = @Orden, @NuevoEstado = ''Entregada'';', 50024);

    SET @Id = 1;
    WHILE @Id <= (SELECT MAX(Id) FROM @Casos)
    BEGIN
        SELECT @Usuario = Usuario, @Prueba = Prueba, @Sentencia = Sentencia,
               @ErrorEsperado = ErrorEsperado, @Error = NULL, @Mensaje = NULL
        FROM @Casos WHERE Id = @Id;

        EXECUTE AS USER = @Usuario;
        SET @Impersonando = 1;
        BEGIN TRY
            EXEC sys.sp_executesql @Sentencia, N'@Vehiculo int, @Orden int', @Vehiculo, @Orden;
        END TRY
        BEGIN CATCH
            SELECT @Error = ERROR_NUMBER(), @Mensaje = ERROR_MESSAGE();
        END CATCH;
        REVERT;
        SET @Impersonando = 0;

        IF ISNULL(@Error, 0) <> @ErrorEsperado
        BEGIN
            SET @Mensaje = CONCAT(@Usuario, N' / ', @Prueba, N': se esperaba ', @ErrorEsperado,
                N' y se obtuvo ', COALESCE(CONVERT(nvarchar(12), @Error), N'una operacion permitida'), N'. ', @Mensaje);
            THROW 52214, @Mensaje, 1;
        END;

        INSERT INTO @Resultados (Usuario, Prueba, ErrorSQL, Resultado, Mensaje)
        VALUES (@Usuario, @Prueba, @Error,
                CASE WHEN @Error = 229 THEN N'Denegada' ELSE N'Rechazada' END, @Mensaje);
        SET @Id += 1;
    END;

    IF DB_NAME() = N'TallerAutomotriz_PruebaSeguridad'
    BEGIN
        -- SQL Server no revierte el consumo de IDENTITY. El alta real se prueba solo en la copia.
        BEGIN TRANSACTION;
        SELECT TOP (1) @Cita = c.IdCita, @Vehiculo = c.IdVehiculo
        FROM dbo.Cita AS c
        WHERE c.Estado = 'Programada'
          AND NOT EXISTS (SELECT 1 FROM dbo.OrdenTrabajo AS o WHERE o.IdCita = c.IdCita)
        ORDER BY c.IdCita;
        IF @Cita IS NULL
            THROW 52215, N'La copia debe contener una cita Programada sin orden.', 1;

        EXECUTE AS USER = N'usuario_operacion';
        SET @Impersonando = 1;
        SET @Auditor = SUSER_SNAME();
        EXEC dbo.sp_RegistrarOrden @IdVehiculo = @Vehiculo, @IdCita = @Cita;

        SELECT @NuevaOrden = IdOrden
        FROM dbo.OrdenTrabajo
        WHERE IdCita = @Cita AND IdVehiculo = @Vehiculo
          AND Estado = 'Recibida' AND Total = 0 AND FechaSalida IS NULL;

        IF @NuevaOrden IS NULL OR NOT EXISTS (
            SELECT 1 FROM dbo.Cita WHERE IdCita = @Cita AND Estado = 'Atendida')
            THROW 52216, N'El alta debe crear una orden Recibida con total cero, sin salida, y atender la cita.', 1;

        EXEC dbo.sp_CambiarEstadoOrden @IdOrden = @NuevaOrden, @NuevoEstado = 'EnDiagnostico';
        REVERT;
        SET @Impersonando = 0;

        IF NOT EXISTS (SELECT 1 FROM dbo.OrdenTrabajo WHERE IdOrden = @NuevaOrden AND Estado = 'EnDiagnostico')
            THROW 52217, N'La transicion valida debe dejar la orden en EnDiagnostico.', 1;

        INSERT INTO @Auditoria
        SELECT IdOrden, Accion, EstadoAnterior, EstadoNuevo, TotalAnterior, TotalNuevo, Usuario, Fecha
        FROM dbo.AuditoriaOrden WHERE IdOrden = @NuevaOrden;

        IF (SELECT COUNT(*) FROM @Auditoria) <> 2
            OR NOT EXISTS (SELECT 1 FROM @Auditoria WHERE Accion = 'INSERT'
                AND EstadoAnterior IS NULL AND EstadoNuevo = 'Recibida' AND TotalNuevo = 0 AND Usuario = @Auditor)
            OR NOT EXISTS (SELECT 1 FROM @Auditoria WHERE Accion = 'UPDATE'
                AND EstadoAnterior = 'Recibida' AND EstadoNuevo = 'EnDiagnostico'
                AND TotalAnterior = 0 AND TotalNuevo = 0 AND Usuario = @Auditor)
            THROW 52218, N'La auditoria debe guardar el alta y el cambio de estado con el usuario operativo.', 1;

        ROLLBACK TRANSACTION;

        IF EXISTS (SELECT 1 FROM dbo.OrdenTrabajo WHERE IdOrden = @NuevaOrden)
            OR EXISTS (SELECT 1 FROM dbo.AuditoriaOrden WHERE IdOrden = @NuevaOrden)
            OR NOT EXISTS (SELECT 1 FROM dbo.Cita WHERE IdCita = @Cita AND Estado = 'Programada')
            THROW 52219, N'El ROLLBACK debe retirar la orden y sus auditorias, y restaurar la cita.', 1;

        INSERT INTO @Resultados (Usuario, Prueba, Resultado, Mensaje)
        VALUES (@Operacion, N'EXEC sp_RegistrarOrden', N'Permitida', N'Orden Recibida, total cero y sin fecha de salida. Cita Atendida.'),
               (@Operacion, N'EXEC sp_CambiarEstadoOrden', N'Permitida', N'Recibida -> EnDiagnostico.'),
               (@Operacion, N'Auditoria y ROLLBACK', N'Verificada', N'Dos eventos. Sin orden ni auditorias residuales. Cita Programada.');
    END;

    IF @@TRANCOUNT <> 0
        THROW 52220, N'Las pruebas deben terminar sin transacciones abiertas.', 1;

    SELECT Usuario, Prueba, ErrorSQL, Resultado, Mensaje FROM @Resultados ORDER BY Id;
    IF DB_NAME() = N'TallerAutomotriz_PruebaSeguridad'
        SELECT IdOrden, Accion, EstadoAnterior, EstadoNuevo, TotalAnterior, TotalNuevo, Usuario, Fecha
        FROM @Auditoria ORDER BY Accion;
    SELECT DB_NAME() AS BaseVerificada, @@TRANCOUNT AS TransaccionesAbiertas;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    IF @Impersonando = 1 REVERT;
    THROW;
END CATCH;
GO
