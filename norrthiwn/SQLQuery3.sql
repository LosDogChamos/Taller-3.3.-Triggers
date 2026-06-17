IF OBJECT_ID('TR_Customers_PreventDelete', 'TR') IS NOT NULL
    DROP TRIGGER TR_Customers_PreventDelete;
GO

CREATE TRIGGER TR_Customers_PreventDelete
ON Customers
INSTEAD OF DELETE
AS
BEGIN
    IF EXISTS(
        SELECT 1
        FROM Orders O
        INNER JOIN deleted D
            ON O.CustomerID = D.CustomerID
    )
    BEGIN
        RAISERROR(
        'No se puede eliminar un cliente con pedidos registrados.',
        16,1);
        RETURN;
    END

    DELETE FROM Customers
    WHERE CustomerID IN
    (
        SELECT CustomerID
        FROM deleted
    );
END;
GO
DELETE FROM Customers
WHERE CustomerID = 'ALFKI';