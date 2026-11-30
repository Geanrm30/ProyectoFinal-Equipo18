-- Autocomprobacion de permisos. Ejecutar desde una sesion de administracion.
USE TallerAutomotriz;
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;

IF @@TRANCOUNT <> 0
    THROW 52210, N'Ejecute las pruebas de seguridad sin una transaccion abierta.', 1;

DECLARE @Resultados table (
    Prueba int PRIMARY KEY, Usuario sysname, Operacion nvarchar(25),
    Resultado nvarchar(20), ErrorSQL int NULL, Filas int NULL, Mensaje nvarchar(2048)
);
DECLARE @Filas int, @Error int, @Mensaje nvarchar(2048);

-- La cuenta de consulta puede leer ordenes.
EXECUTE AS USER = N'usuario_consulta';
BEGIN TRY
    SELECT @Filas = COUNT(*) FROM (SELECT TOP (5) IdOrden FROM dbo.OrdenTrabajo) AS Muestra;
END TRY
BEGIN CATCH
    REVERT;
    THROW;
END CATCH;
REVERT;
IF @Filas <> 5
    THROW 52211, N'La lectura permitida no devolvio las cinco ordenes de la muestra.', 1;

INSERT INTO @Resultados VALUES (1, N'usuario_consulta', N'SELECT OrdenTrabajo', N'Permitida', NULL, @Filas, N'Lectura de cinco ordenes.');

-- La comprobacion del error usa un lote interno para atrapar el error de permisos.
SELECT @Error = NULL, @Mensaje = NULL;
EXECUTE AS USER = N'usuario_consulta';
BEGIN TRY
    EXEC sys.sp_executesql N'UPDATE dbo.OrdenTrabajo SET Estado = Estado WHERE 1 = 0;';
END TRY
BEGIN CATCH
    SELECT @Error = ERROR_NUMBER(), @Mensaje = ERROR_MESSAGE();
END CATCH;
REVERT;
IF ISNULL(@Error, 0) <> 229
BEGIN
    SET @Mensaje = CONCAT(N'UPDATE de consulta: se esperaba el error 229. Resultado: ',
        COALESCE(CONVERT(nvarchar(12), @Error), N'operacion permitida'), N'. ', @Mensaje);
    THROW 52212, @Mensaje, 1;
END;
INSERT INTO @Resultados VALUES (2, N'usuario_consulta', N'UPDATE OrdenTrabajo', N'Denegada', @Error, NULL, @Mensaje);

-- La cuenta de operacion puede actualizar una orden. Se revierte la transaccion.
EXECUTE AS USER = N'usuario_operacion';
BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE dbo.OrdenTrabajo SET Estado = Estado
    WHERE IdOrden = (SELECT MIN(IdOrden) FROM dbo.OrdenTrabajo);
    SET @Filas = @@ROWCOUNT;
    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    REVERT;
    THROW;
END CATCH;
REVERT;
IF @Filas <> 1
    THROW 52213, N'El UPDATE permitido no afecto exactamente una orden.', 1;

INSERT INTO @Resultados VALUES (3, N'usuario_operacion', N'UPDATE OrdenTrabajo', N'Permitida', NULL, @Filas, N'Una orden. Prueba revertida con ROLLBACK.');

SELECT @Error = NULL, @Mensaje = NULL;
EXECUTE AS USER = N'usuario_operacion';
BEGIN TRY
    EXEC sys.sp_executesql N'DELETE FROM dbo.OrdenTrabajo WHERE 1 = 0;';
END TRY
BEGIN CATCH
    SELECT @Error = ERROR_NUMBER(), @Mensaje = ERROR_MESSAGE();
END CATCH;
REVERT;
IF ISNULL(@Error, 0) <> 229
BEGIN
    SET @Mensaje = CONCAT(N'DELETE de operacion: se esperaba el error 229. Resultado: ',
        COALESCE(CONVERT(nvarchar(12), @Error), N'operacion permitida'), N'. ', @Mensaje);
    THROW 52214, @Mensaje, 1;
END;
INSERT INTO @Resultados VALUES (4, N'usuario_operacion', N'DELETE OrdenTrabajo', N'Denegada', @Error, NULL, @Mensaje);

SELECT Prueba, Usuario, Operacion, Resultado, ErrorSQL, Filas, Mensaje
FROM @Resultados ORDER BY Prueba;
SELECT @@TRANCOUNT AS TransaccionesAbiertas;
GO
