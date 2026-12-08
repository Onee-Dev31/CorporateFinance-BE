-- =============================================
-- sp_Get_Interest_Cheque : เลขที่เช็คที่เคยบันทึกใน interest (GET api/bond/getcheque)
-- =============================================
CREATE OR ALTER PROCEDURE dbo.sp_Get_Interest_Cheque
AS
BEGIN
    SET NOCOUNT ON;
    SELECT cheque_no FROM dbo.interest GROUP BY cheque_no ORDER BY cheque_no;
END
GO
