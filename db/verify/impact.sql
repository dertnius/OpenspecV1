-- db/verify/impact.sql
-- Lists everything inside the database that depends on one table. Read-only.
-- Run:  sqlcmd -S <server> -d <database> -W -v Table="Sales.SalesOrderHeader" -i db/verify/impact.sql
-- Usually called by scripts/Invoke-ImpactScan.ps1, which also searches application repos.
SET NOCOUNT ON;

DECLARE @obj  int     = OBJECT_ID(N'$(Table)', N'U');
DECLARE @name sysname = PARSENAME(N'$(Table)', 1);

IF @obj IS NULL
    THROW 50000, N'Table $(Table) not found in this database', 1;

PRINT '### 1. Objects that reference the table (views, procs, functions, triggers)';
SELECT OBJECT_SCHEMA_NAME(d.referencing_id) + '.' + OBJECT_NAME(d.referencing_id) AS obj,
       o.type_desc,
       d.is_schema_bound_reference AS schema_bound
FROM sys.sql_expression_dependencies d
JOIN sys.objects o ON o.object_id = d.referencing_id
WHERE d.referenced_id = @obj
ORDER BY obj;

PRINT '### 2. Triggers on the table';
SELECT name, is_disabled, is_instead_of_trigger
FROM sys.triggers
WHERE parent_id = @obj;

PRINT '### 3. Foreign keys pointing at the table';
SELECT OBJECT_SCHEMA_NAME(fk.parent_object_id) + '.' + OBJECT_NAME(fk.parent_object_id) AS from_table,
       fk.name AS fk_name,
       fk.delete_referential_action_desc AS on_delete
FROM sys.foreign_keys fk
WHERE fk.referenced_object_id = @obj
ORDER BY from_table;

PRINT '### 4. Code that a new or changed column can break (SELECT *, INSERT without column list)';
SELECT OBJECT_SCHEMA_NAME(m.object_id) + '.' + OBJECT_NAME(m.object_id) AS obj,
       CASE WHEN m.definition LIKE '%SELECT%*%'               THEN 'SELECT *' ELSE '' END AS select_star,
       CASE WHEN m.definition LIKE '%INSERT%' + @name + '%VALUES%' THEN 'INSERT ... VALUES' ELSE '' END AS insert_values
FROM sys.sql_modules m
WHERE m.definition LIKE '%' + @name + '%'
  AND (m.definition LIKE '%SELECT%*%' OR m.definition LIKE '%INSERT%' + @name + '%VALUES%')
ORDER BY obj;

PRINT '### 5. SQL Agent job steps that mention the table';
BEGIN TRY
    SELECT j.name AS job, s.step_id, s.step_name
    FROM msdb.dbo.sysjobsteps s
    JOIN msdb.dbo.sysjobs j ON j.job_id = s.job_id
    WHERE s.command LIKE '%' + @name + '%'
    ORDER BY j.name, s.step_id;
END TRY
BEGIN CATCH
    PRINT 'Skipped: cannot read msdb (' + ERROR_MESSAGE() + ')';
END CATCH;
