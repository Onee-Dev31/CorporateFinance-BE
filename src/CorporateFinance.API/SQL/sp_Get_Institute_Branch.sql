-- =============================================
-- sp_Get_Institute_Branch : สาขาสถาบันการเงิน (master/institute/branch)
--   @p_bank / @p_id : NULL = ไม่กรอง
-- =============================================
CREATE OR ALTER PROCEDURE dbo.sp_Get_Institute_Branch
    @p_bank NVARCHAR(20) = NULL,
    @p_id   NVARCHAR(20) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SELECT ins_branch_code, ins_branch_name
    FROM dbo.institute_branch
    WHERE (@p_bank IS NULL OR ins_code = @p_bank)
      AND (@p_id IS NULL OR ins_branch_code = TRY_CAST(@p_id AS INT))
      AND is_delete = '0'
    ORDER BY ins_code, ins_branch_name;
END
GO
