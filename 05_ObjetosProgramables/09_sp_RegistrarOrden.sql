/* =====================================================================
   Equipo 18 - Gestión de Servicios Automotrices
   Objetos programables - sp_RegistrarOrden

   Procedimiento de INSERCIÓN CON VALIDACIONES.
   Es la única vía para que rol_operacion cree órdenes de trabajo:
   toda orden nace en estado 'Recibida', con Total = 0 y sin fecha de
   salida. Los demás estados se alcanzan solo con sp_CambiarEstadoOrden.

   Validaciones:
     - El vehículo debe existir.
     - Si se indica una cita: debe existir, estar 'Programada', pertenecer
       al mismo vehículo y no tener ya una orden (UX_Orden_Cita).
     - Si la orden nace de una cita, la cita pasa a 'Atendida'.

   Errores propios: 50040 a 50044.
   ===================================================================== */

USE TallerAutomotriz;
GO

CREATE OR ALTER PROCEDURE dbo.sp_RegistrarOrden
    @IdVehiculo INT,
    @IdCita     INT = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @TranExterna BIT = CASE WHEN @@TRANCOUNT > 0 THEN 1 ELSE 0 END,
            @IdOrden     INT,
            @CitaEstado  VARCHAR(15),
            @CitaVehic   INT;

    IF @IdVehiculo IS NULL OR @IdVehiculo <= 0
        THROW 50040, N'El identificador del vehiculo no es valido.', 1;

    BEGIN TRY
        IF @TranExterna = 1
            SAVE TRANSACTION sp_RegistrarOrden;
        ELSE
            BEGIN TRAN;

        IF NOT EXISTS (SELECT 1 FROM dbo.Vehiculo WHERE IdVehiculo = @IdVehiculo)
            THROW 50041, N'El vehiculo indicado no existe.', 1;

        IF @IdCita IS NOT NULL
        BEGIN
            -- Bloquea la cita para que dos sesiones no generen dos ordenes de la misma cita
            SELECT @CitaEstado = Estado, @CitaVehic = IdVehiculo
            FROM dbo.Cita WITH (UPDLOCK, HOLDLOCK)
            WHERE IdCita = @IdCita;

            IF @CitaEstado IS NULL
                THROW 50042, N'La cita indicada no existe.', 1;

            IF @CitaVehic <> @IdVehiculo
                THROW 50043, N'La cita no corresponde al vehiculo indicado.', 1;

            IF @CitaEstado <> 'Programada'
                THROW 50044, N'Solo se puede generar una orden desde una cita Programada.', 1;
            -- Si la cita ya tiene orden, UX_Orden_Cita rechaza el INSERT (error 2601).
        END;

        INSERT INTO dbo.OrdenTrabajo (IdCita, IdVehiculo, Estado, Total)
        VALUES (@IdCita, @IdVehiculo, 'Recibida', 0);

        SET @IdOrden = CAST(SCOPE_IDENTITY() AS INT);

        IF @IdCita IS NOT NULL
            UPDATE dbo.Cita SET Estado = 'Atendida' WHERE IdCita = @IdCita;

        IF @TranExterna = 0
            COMMIT TRAN;

        SELECT IdOrden, IdCita, IdVehiculo, FechaIngreso, Estado, Total
        FROM dbo.OrdenTrabajo
        WHERE IdOrden = @IdOrden;
    END TRY
    BEGIN CATCH
        IF @TranExterna = 0 AND @@TRANCOUNT > 0
            ROLLBACK TRAN;
        ELSE IF @TranExterna = 1 AND XACT_STATE() = 1
            ROLLBACK TRAN sp_RegistrarOrden;

        THROW;
    END CATCH;
END;
GO

PRINT 'sp_RegistrarOrden creado.';
GO
