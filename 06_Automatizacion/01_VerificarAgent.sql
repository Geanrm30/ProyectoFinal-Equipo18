-- Equipo 18 - Gestion de Servicios Automotrices
-- Estado del servicio, la sesion del Agent y los requisitos de Database Mail.

USE master;
SET NOCOUNT ON;

IF UPPER(CONVERT(nvarchar(128), SERVERPROPERTY(N'ServerName'))) <> N'LEE\LEELEEVON'
    THROW 52000, N'Conecte SSMS a Lee\LeeLeeVon antes de ejecutar este script.', 1;

SELECT @@SERVERNAME AS Instancia, SYSDATETIMEOFFSET() AS HoraServidor,
       servicename AS Servicio, startup_type_desc AS Inicio, status_desc AS Estado,
       service_account AS CuentaServicio
FROM sys.dm_server_services
WHERE servicename = N'SQL Server Agent (LEELEEVON)';

SELECT name AS Configuracion, value_in_use AS ValorActivo
FROM sys.configurations
WHERE name IN (N'Agent XPs', N'Database Mail XPs');

SELECT name AS BaseDatos, state_desc AS Estado, is_broker_enabled AS ServiceBrokerActivo
FROM sys.databases
WHERE name IN (N'TallerAutomotriz', N'msdb');

SELECT TOP (1) session_id AS SesionAgent, agent_start_date AS UltimoInicioAgent
FROM msdb.dbo.syssessions
ORDER BY session_id DESC;
GO
