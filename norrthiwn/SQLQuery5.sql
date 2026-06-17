IF OBJECT_ID('TR_OrderDetails_CheckStock', 'TR') IS NOT NULL
    DROP TRIGGER TR_OrderDetails_CheckStock;
GO

CREATE TRIGGER TR_OrderDetails_CheckStock
ON [Order Details]
AFTER INSERT
AS
BEGIN

    IF EXISTS (
        SELECT 1
        FROM inserted I
        INNER JOIN Products P
            ON I.ProductID = P.ProductID
        WHERE I.Quantity > P.UnitsInStock
    )
    BEGIN
        RAISERROR(
        'Stock insuficiente.',
        16,
        1);

        ROLLBACK TRANSACTION;
        RETURN;
    END

END;
GO

INSERT INTO [Order Details]
VALUES
(
    10248,
    2,
    18,
    10,
    0
);