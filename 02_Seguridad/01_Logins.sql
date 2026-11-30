-- Equipo 18 - Alta de logins. Suministrar las claves como parametros de sesion.
USE master;
SET NOCOUNT ON;

IF DB_ID(N'TallerAutomotriz') IS NULL
    THROW 52200, N'Primero cree TallerAutomotriz en la instancia principal.', 1;

DECLARE @Consulta nvarchar(4000) = TRY_CONVERT(nvarchar(4000), SESSION_CONTEXT(N'Equipo18.ClaveConsulta'));
DECLARE @Operacion nvarchar(4000) = TRY_CONVERT(nvarchar(4000), SESSION_CONTEXT(N'Equipo18.ClaveOperacion'));
EXEC sys.sp_set_session_context @key = N'Equipo18.ClaveConsulta', @value = NULL;
EXEC sys.sp_set_session_context @key = N'Equipo18.ClaveOperacion', @value = NULL;

IF SUSER_ID(N'login_consulta') IS NULL
   AND (@Consulta IS NULL OR LEN(@Consulta) = 0 OR DATALENGTH(@Consulta) > 256)
    THROW 52201, N'Para el alta de login_consulta suministre Equipo18.ClaveConsulta.', 1;
IF SUSER_ID(N'login_operacion') IS NULL
   AND (@Operacion IS NULL OR LEN(@Operacion) = 0 OR DATALENGTH(@Operacion) > 256)
    THROW 52202, N'Para el alta de login_operacion suministre Equipo18.ClaveOperacion.', 1;

DECLARE @Sql nvarchar(max);
IF SUSER_ID(N'login_consulta') IS NULL
BEGIN
    SET @Sql = N'CREATE LOGIN [login_consulta] WITH PASSWORD = ' + QUOTENAME(@Consulta, N'''')
             + N', CHECK_POLICY = ON, DEFAULT_DATABASE = [TallerAutomotriz];';
    EXEC sys.sp_executesql @Sql;
END;
IF SUSER_ID(N'login_operacion') IS NULL
BEGIN
    SET @Sql = N'CREATE LOGIN [login_operacion] WITH PASSWORD = ' + QUOTENAME(@Operacion, N'''')
             + N', CHECK_POLICY = ON, DEFAULT_DATABASE = [TallerAutomotriz];';
    EXEC sys.sp_executesql @Sql;
END;
SELECT @Consulta = NULL, @Operacion = NULL, @Sql = NULL;

SELECT name AS Login, type_desc AS Tipo, is_disabled AS Deshabilitado, default_database_name AS BaseDatos
FROM sys.sql_logins
WHERE name IN (N'login_consulta', N'login_operacion')
ORDER BY name;
GO
