-- =============================================
-- sp_Get_Interest_Branch : สาขาที่เคยบันทึกใน interest (GET api/bond/getbranch)
-- =============================================
CREATE OR ALTER PROCEDURE dbo.sp_Get_Interest_Branch
AS
BEGIN
    SET NOCOUNT ON;
    SELECT ins_branch FROM dbo.interest GROUP BY ins_branch ORDER BY ins_branch;
END
GO
