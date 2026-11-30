-- Ejecutar en la conexion B cuando A tenga su transaccion abierta.
USE TallerAutomotriz;
SET NOCOUNT ON;

IF UPPER(CONVERT(nvarchar(128), SERVERPROPERTY(N'ServerName'))) <> N'LEE\LEELEEVON'
    THROW 52100, N'Conecte la sesion a la instancia Lee\LeeLeeVon.', 1;

IF @@TRANCOUNT <> 0
    THROW 52120, N'La sesion B ya tiene una transaccion abierta.', 1;

DECLARE @ContextoPrevio varbinary(128) = ISNULL(CONTEXT_INFO(), 0x00);
DECLARE @Marca varbinary(128) = CONVERT(varbinary(128), 'Equipo18.M07.B');
DECLARE @Error int, @Mensaje nvarchar(4000), @ExistenciaInicial int;
DECLARE @Inicio datetime2(3) = SYSDATETIME();
SET IMPLICIT_TRANSACTIONS OFF;
SET CONTEXT_INFO @Marca;

BEGIN TRY
    SET LOCK_TIMEOUT 4000;
    BEGIN TRY
        SELECT @ExistenciaInicial = Existencia
        FROM dbo.Repuesto WITH (UPDLOCK, ROWLOCK)
        WHERE IdRepuesto = 1;
    END TRY
    BEGIN CATCH
        IF ERROR_NUMBER() <> 1222 THROW;
        SELECT @Error = ERROR_NUMBER(), @Mensaje = ERROR_MESSAGE();
    END CATCH;

    IF @Error IS NULL
        THROW 52121, N'No se observo el timeout. Inicie primero la sesion A y vuelva a probar.', 1;

    SELECT @@SPID AS Bloqueada, @Error AS ErrorSQL, @Mensaje AS Mensaje,
           DATEDIFF_BIG(millisecond, @Inicio, SYSDATETIME()) AS EsperaMs;

    -- La misma sesion espera de nuevo y devuelve la fila al liberarse A.
    SET LOCK_TIMEOUT 30000;
    DECLARE @Id int, @Codigo varchar(20), @Existencia int, @MarcaReintento nvarchar(20);
    SELECT @MarcaReintento = N'E18M07_REINTENTO', @Id = IdRepuesto,
           @Codigo = Codigo, @Existencia = Existencia
    FROM dbo.Repuesto WITH (UPDLOCK, ROWLOCK)
    WHERE IdRepuesto = 1;

    IF @Id IS NULL
        THROW 52122, N'El reintento no encontro el repuesto de prueba.', 1;

    SELECT @MarcaReintento AS MarcaXE, @@SPID AS Bloqueada, @Id AS IdRepuesto,
           @Codigo AS Codigo, @Existencia AS Existencia, SYSDATETIME() AS ConsultaCompletada,
           @@TRANCOUNT AS TransaccionesDespues;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    SET CONTEXT_INFO @ContextoPrevio;
    SET LOCK_TIMEOUT -1;
    THROW;
END CATCH;

SET CONTEXT_INFO @ContextoPrevio;
SET LOCK_TIMEOUT -1;
GO
