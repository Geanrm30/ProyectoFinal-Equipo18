# Estrategia de respaldo y recuperación

## Frecuencia, selección y retención

- Ejecutá un respaldo manual completo `COPY_ONLY` con `CHECKSUM` antes de cambios importantes o de la defensa. El Job diario agrega un respaldo completo verificado a las **03:00**, hora de Managua.
- Conservá los **siete respaldos diarios verificados más recientes** y **una copia semanal por cuatro semanas** en almacenamiento fuera del repositorio. Identificá cada copia por fecha, `backup_set_id` y ubicación. Conservá además el respaldo histórico de la versión inicial mientras se necesite para la línea base. La política se aplica manualmente y los scripts no purgan archivos.
- Para recuperar, elegí el último respaldo completo y verificado anterior al incidente. Consultá `msdb.dbo.backupset` y `backupmediafamily`, verificá la posición del set con `RESTORE VERIFYONLY ... WITH CHECKSUM` y validá los datos en una copia. El ejercicio recupera hasta la fecha del respaldo elegido.

## Ejercicio reproducible

1. `01_Backup.sql` crea un archivo manual único debajo de `InstanceDefaultBackupPath`.
2. `02_SimularPerdida.sql` crea la copia con el respaldo manual verificado más reciente si todavía no existe. Si ya existe, comprueba su procedencia en `msdb` y usa esa copia, con archivos físicos separados de `TallerAutomotriz`. Vacía únicamente `TecnicoEspecialidad` de la copia. Un segundo 02 con la copia vacía conserva ese estado.
3. `03_Restauracion.sql` verifica y restaura el mismo respaldo de origen si la tabla de la copia está vacía. Cuando la copia ya contiene filas, informa su estado y permite volver al paso 02. Cerrá las conexiones que estén usando la **copia** antes de restaurarla.
4. `04_Verificacion.sql` compara conteos y contenido en ambos sentidos y ejecuta `DBCC CHECKDB`. Si encuentra diferencias lanza `52311`. Con `sqlcmd`, pasá `-b` para que el error se refleje en el código de salida.

El 29 de noviembre de 2026 se comprobaron dos ciclos consecutivos de **24 → 0 → 24** filas en la copia. El original quedó en **24** filas. La verificación con la copia vacía devolvió `52311`. El respaldo inicial corresponde al set **3**, del **25 de noviembre de 2026 a las 18:06:11** de Managua. `01_RespaldoInicial.png` registra su verificación.

[Verificación de respaldos en SQL Server](https://learn.microsoft.com/en-us/sql/t-sql/statements/restore-statements-verifyonly-transact-sql)
