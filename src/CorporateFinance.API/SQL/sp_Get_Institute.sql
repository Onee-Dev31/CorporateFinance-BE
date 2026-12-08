-- =============================================
-- sp_Get_Institute : สถาบันการเงิน (master/institute)
--   @p_type : NULL = ไม่กรอง, '1' = ins_type 1, '4' = ins_type 4, ค่าอื่น = ins_type <> 4
--   @p_id   : NULL = ไม่กรอง
-- =============================================
CREATE OR ALTER PROCEDURE dbo.sp_Get_Institute
    @p_type NVARCHAR(5)  = NULL,
    @p_id   NVARCHAR(20) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SELECT ins_code, ins_name
    FROM dbo.institute
    WHERE is_delete = '0'
      AND (@p_type IS NULL
           OR (@p_type = '1' AND ins_type = '1')
           OR (@p_type = '4' AND ins_type = '4')
           OR (@p_type NOT IN ('1', '4') AND ins_type <> '4'))
      AND (@p_id IS NULL OR ins_code = @p_id)
    ORDER BY ins_name;
END
GO
