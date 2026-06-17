IF OBJECT_ID('TR_Products_PriceLimit', 'TR') IS NOT NULL
    DROP TRIGGER TR_Products_PriceLimit;
GO

CREATE TRIGGER TR_Products_PriceLimit
ON Products
AFTER UPDATE
AS
BEGIN

    IF UPDATE(UnitPrice)
    BEGIN
        IF EXISTS(
            SELECT 1
            FROM inserted I
            INNER JOIN deleted D
                ON I.ProductID = D.ProductID
            WHERE I.UnitPrice > D.UnitPrice * 1.20
        )
        BEGIN
            RAISERROR(
            'El precio no puede aumentar más del 20%',
            16,1);

            ROLLBACK TRANSACTION;
            RETURN;
        END
    END

END;
GO
SELECT ProductID, ProductName, UnitPrice
FROM Products
WHERE ProductID = 1;
UPDATE Products
SET UnitPrice = UnitPrice * 1.50
WHERE ProductID = 1;