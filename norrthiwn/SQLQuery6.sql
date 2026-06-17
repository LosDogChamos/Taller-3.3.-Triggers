/* Eliminar trigger si existe */
IF OBJECT_ID('TR_Products_AuditChanges', 'TR') IS NOT NULL
    DROP TRIGGER TR_Products_AuditChanges;
GO

/* Eliminar tabla si existe */
IF OBJECT_ID('ProductAudit', 'U') IS NOT NULL
    DROP TABLE ProductAudit;
GO

/* Crear tabla de auditoría */
CREATE TABLE ProductAudit
(
    AuditID INT IDENTITY(1,1) PRIMARY KEY,
    ProductID INT,
    ProductName NVARCHAR(100),
    ActionType VARCHAR(20),
    ChangeDate DATETIME DEFAULT GETDATE()
);
GO

/* Crear trigger */
CREATE TRIGGER TR_Products_AuditChanges
ON Products
AFTER INSERT, UPDATE, DELETE
AS
BEGIN

    -- INSERT
    INSERT INTO ProductAudit
    (ProductID, ProductName, ActionType)
    SELECT I.ProductID, I.ProductName, 'INSERT'
    FROM inserted I
    WHERE NOT EXISTS (
        SELECT 1
        FROM deleted D
        WHERE D.ProductID = I.ProductID
    );

    -- DELETE
    INSERT INTO ProductAudit
    (ProductID, ProductName, ActionType)
    SELECT D.ProductID, D.ProductName, 'DELETE'
    FROM deleted D
    WHERE NOT EXISTS (
        SELECT 1
        FROM inserted I
        WHERE I.ProductID = D.ProductID
    );

    -- UPDATE
    INSERT INTO ProductAudit
    (ProductID, ProductName, ActionType)
    SELECT I.ProductID, I.ProductName, 'UPDATE'
    FROM inserted I
    INNER JOIN deleted D
        ON I.ProductID = D.ProductID;

END;
GO

INSERT INTO Products
(
    ProductName,
    SupplierID,
    CategoryID,
    QuantityPerUnit,
    UnitPrice,
    UnitsInStock,
    UnitsOnOrder,
    ReorderLevel,
    Discontinued
)
VALUES
(
    'Producto Prueba',
    1,
    1,
    '10 cajas',
    20,
    50,
    0,
    5,
    0
);

UPDATE Products
SET UnitPrice = 25
WHERE ProductName = 'Producto Prueba';
DELETE FROM Products
WHERE ProductName = 'Producto Prueba';
SELECT * 
FROM ProductAudit
ORDER BY AuditID;