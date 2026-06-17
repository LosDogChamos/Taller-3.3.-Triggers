CREATE TRIGGER TR_OrderDetails_UpdateStock
ON [Order Details]
AFTER INSERT
AS
BEGIN
    UPDATE P
    SET P.UnitsInStock = P.UnitsInStock - I.Quantity
    FROM Products P
    INNER JOIN inserted I
        ON P.ProductID = I.ProductID;
END;
GO
INSERT INTO [Order Details]
(OrderID, ProductID, UnitPrice, Quantity, Discount)
VALUES (10248, 1, 18, 5, 0);

SELECT ProductID, ProductName, UnitsInStock
FROM Products
WHERE ProductID = 1;