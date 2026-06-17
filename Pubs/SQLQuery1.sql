USE pubs;
GO

-- 1. Creamos la tabla de auditoría de forma segura
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID('audit_price_changes') AND type = 'U')
BEGIN
    CREATE TABLE audit_price_changes (
        audit_id INT IDENTITY(1,1) PRIMARY KEY,
        title_id VARCHAR(6) NOT NULL,
        old_price MONEY,
        new_price MONEY,
        change_date DATETIME DEFAULT GETDATE(),
        changed_by VARCHAR(100) DEFAULT SYSTEM_USER
    );
END
GO

-- 2. Eliminamos el trigger si ya existiera en pubs
IF EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID('tr_titles_PriceAudit') AND type = 'TR')
BEGIN
    DROP TRIGGER tr_titles_PriceAudit;
END
GO
--Trigger de Auditoría: Historial de Cambios de Precios
-- 3. Compilamos el trigger encapsulándolo explícitamente dentro de PUBS
EXEC pubs..sp_executesql N'
CREATE TRIGGER tr_titles_PriceAudit
ON titles
FOR UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    IF UPDATE(price)
    BEGIN
        INSERT INTO audit_price_changes (title_id, old_price, new_price)
        SELECT 
            i.title_id, 
            d.price, 
            i.price  
        FROM inserted i
        INNER JOIN deleted d ON i.title_id = d.title_id
        WHERE i.price <> d.price OR (d.price IS NULL AND i.price IS NOT NULL);
    END
END';
--Prueba de uso del primer Trigger
GO
USE pubs;
GO

SELECT title_id, title, price 
FROM titles 
WHERE title_id = 'BU1032';
GO

--Trigger 2: Control de Stock / Cantidad Máxima de Venta

USE pubs;
GO

-- 1. Eliminamos el trigger si ya existiera
IF EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID('tr_sales_ValidateQuantity') AND type = 'TR')
BEGIN
    DROP TRIGGER tr_sales_ValidateQuantity;
END
GO

-- 2. Compilamos el trigger de forma segura usando SQL Dinámico
EXEC pubs..sp_executesql N'
CREATE TRIGGER tr_sales_ValidateQuantity
ON sales
FOR INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    -- Validamos si alguna fila supera el límite de 500 unidades
    IF EXISTS (SELECT 1 FROM inserted WHERE qty > 500)
    BEGIN
        RAISERROR (''No se permiten ventas individuales superiores a 500 unidades. Contacte al administrador de inventario.'', 16, 1);
        ROLLBACK TRANSACTION;
    END
END';
GO
--Prueba del Trigger 2
USE pubs;
GO

-- 1. Intentas insertar la orden exagerada (Dará error)
INSERT INTO sales (stor_id, ord_num, ord_date, qty, payterms, title_id)
VALUES ('6380', 'ORD-ERROR-2', GETDATE(), 600, 'Net 30', 'BU1032');
GO

-- 2. Tu consulta de verificación: Compruebas si se guardó algo con ese número de orden
SELECT * FROM sales WHERE ord_num = 'ORD-ERROR-2';
GO
-- (El resultado debe salir completamente vacío, demostrando que el trigger la bloqueó)


--Trigger 3 Integridad Referencial: Control de Borrado de Autores Activos

USE pubs;
GO

-- 1. Eliminamos el trigger si ya existiera
IF EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID('tr_authors_PreventDeleteActiveContract') AND type = 'TR')
BEGIN
    DROP TRIGGER tr_authors_PreventDeleteActiveContract;
END
GO

-- 2. Compilamos el trigger de forma segura usando SQL Dinámico
EXEC pubs..sp_executesql N'
CREATE TRIGGER tr_authors_PreventDeleteActiveContract
ON authors
FOR DELETE
AS
BEGIN
    SET NOCOUNT ON;

    -- Comprobamos si alguno de los autores eliminados tenía contrato activo
    IF EXISTS (SELECT 1 FROM deleted WHERE contract = 1)
    BEGIN
        RAISERROR (''No se puede eliminar un autor que tiene un contrato activo.'', 16, 1);
        ROLLBACK TRANSACTION;
    END
END';
GO
--Prueba del trigger 3 
USE pubs;
GO

PRINT '=== PRUEBA 1: Borrado bloqueado por el TRIGGER (Contrato Activo) ===';
-- 1. Insertamos un autor ficticio con contrato activo (contract = 1)
INSERT INTO authors (au_id, au_lname, au_fname, phone, contract)
VALUES ('999-00-1111', 'Test', 'Trigger3', '555-555-5555', 1);
GO

-- 2. Intentamos borrarlo. Aquí saltará NUESTRO TRIGGER antes de que intervenga la base de datos
BEGIN TRY
    DELETE FROM authors WHERE au_id = '999-00-1111';
END TRY
BEGIN CATCH
    PRINT 'Resultado esperado: Nuestro trigger frenó el borrado exitosamente.';
    PRINT ERROR_MESSAGE();
END CATCH;
GO


PRINT '=== PRUEBA 2: Borrado EXITOSO (Sin Contrato y sin Libros) ===';
-- 3. Ahora modificamos a ese mismo autor para que NO tenga contrato (contract = 0)
UPDATE authors SET contract = 0 WHERE au_id = '999-00-1111';
GO

-- 4. Volvemos a intentar el borrado. 
-- Como contract = 0 (el trigger lo permite) y es un autor nuevo sin libros (la FK lo permite), se borrará limpio.
DELETE FROM authors WHERE au_id = '999-00-1111';
PRINT 'Resultado esperado: El autor se eliminó de la base de datos sin ningún impedimento.';
GO

--Trigger 4 Automatización de Datos: Sincronización de Ventas Acumuladas
USE pubs;
GO

-- 1. Eliminamos el trigger si ya existiera
IF EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID('tr_sales_UpdateYTDSales') AND type = 'TR')
BEGIN
    DROP TRIGGER tr_sales_UpdateYTDSales;
END
GO

-- 2. Compilamos el trigger de forma segura usando SQL Dinámico
EXEC pubs..sp_executesql N'
CREATE TRIGGER tr_sales_UpdateYTDSales
ON sales
FOR INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;

    -- Si se insertaron o modificaron ventas, sumamos al acumulado
    IF EXISTS (SELECT 1 FROM inserted)
    BEGIN
        UPDATE t
        SET t.ytd_sales = ISNULL(t.ytd_sales, 0) + i.total_qty
        FROM titles t
        INNER JOIN (
            SELECT title_id, SUM(qty) AS total_qty 
            FROM inserted 
            GROUP BY title_id
        ) i ON t.title_id = i.title_id;
    END

    -- Si se eliminaron o modificaron ventas antiguas, restamos del acumulado
    IF EXISTS (SELECT 1 FROM deleted)
    BEGIN
        UPDATE t
        SET t.ytd_sales = ISNULL(t.ytd_sales, 0) - d.total_qty
        FROM titles t
        INNER JOIN (
            SELECT title_id, SUM(qty) AS total_qty 
            FROM deleted 
            GROUP BY title_id
        ) d ON t.title_id = d.title_id;
    END
END';
GO
--Prueba del trigger 4
USE pubs;
GO

-- 1. Tu consulta de verificación INICIAL (Anota cuántas ventas tiene el libro 'BU2075')
SELECT title_id, ytd_sales FROM titles WHERE title_id = 'BU2075';
GO

-- 2. Insertamos una venta nueva de 50 unidades
INSERT INTO sales (stor_id, ord_num, ord_date, qty, payterms, title_id)
VALUES ('7066', 'ORD-OK-4', GETDATE(), 50, 'Net 30', 'BU2075');
GO

-- 3. Tu consulta de verificación FINAL (El valor de ytd_sales habrá subido en 50)
SELECT title_id, ytd_sales FROM titles WHERE title_id = 'BU2075';
GO

-- 4. Limpieza (Para no dejar datos basura en tu base de datos)
DELETE FROM sales WHERE ord_num = 'ORD-OK-4';
GO


--Trigger 5 Regla de Consistencia: Límite del Porcentaje de Regalías
USE pubs;
GO

-- 1. Eliminamos la versión anterior con el error de formato
IF EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID('tr_titleauthor_CheckRoyaltyLimit') AND type = 'TR')
BEGIN
    DROP TRIGGER tr_titleauthor_CheckRoyaltyLimit;
END
GO

-- 2. Volvemos a compilar el trigger con el símbolo %% corregido
EXEC pubs..sp_executesql N'
CREATE TRIGGER tr_titleauthor_CheckRoyaltyLimit
ON titleauthor
FOR INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    -- Validamos si la suma de regalías de los autores del libro supera el 100%
    IF EXISTS (
        SELECT 1 
        FROM titleauthor ta
        WHERE ta.title_id IN (SELECT DISTINCT title_id FROM inserted)
        GROUP BY ta.title_id
        HAVING SUM(ta.royaltyper) > 100
    )
    BEGIN
        -- Usamos %% para que SQL Server no se confunda con el formato de texto
        RAISERROR (''La suma total de los porcentajes de regalías (royaltyper) para los autores de un mismo libro no puede exceder el 100%%.'', 16, 1);
        ROLLBACK TRANSACTION;
    END
END';
GO
--Prueba del trigger 5
USE pubs;
GO

-- 1. Intentamos añadir un coautor con un porcentaje que haga que el total supere el 100% (Dará error)
-- El libro 'BU1111' ya tiene el 100% asignado en la base de datos por defecto.
INSERT INTO titleauthor (au_id, title_id, au_ord, royaltyper)
VALUES ('409-56-7008', 'BU1111', 2, 10);
GO

-- 2. Tu consulta de verificación: Compruebas que el coautor NO se haya guardado
SELECT * FROM titleauthor 
WHERE title_id = 'BU1111';
GO
-- (Verás que el listado de autores para ese libro sigue exactamente igual que antes, 
-- demostrando que el trigger protegió la consistencia y bloqueó la inserción).