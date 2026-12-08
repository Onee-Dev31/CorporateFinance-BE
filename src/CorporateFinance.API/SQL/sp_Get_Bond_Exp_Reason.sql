-- =============================================
-- sp_Get_Bond_Exp_Reason : เหตุผลการไถ่ถอนที่เคยบันทึก (GET api/bond/getexpreason)
-- =============================================
CREATE OR ALTER PROCEDURE dbo.sp_Get_Bond_Exp_Reason
AS
BEGIN
    SET NOCOUNT ON;
    SELECT exp_reason FROM dbo.bond GROUP BY exp_reason ORDER BY exp_reason;
END
GO
