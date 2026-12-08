-- =============================================
-- sp_Get_Bank : ธนาคาร (master/bank)
-- =============================================
CREATE OR ALTER PROCEDURE dbo.sp_Get_Bank
AS
BEGIN
    SET NOCOUNT ON;
    SELECT bank_code, bank_name FROM dbo.bank WHERE is_delete = '0' ORDER BY bank_code;
END
GO
