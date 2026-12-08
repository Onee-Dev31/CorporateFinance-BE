-- =============================================
-- sp_Delete_Adjust_Int : ลบปรับดอกเบี้ย (soft delete)
-- =============================================
CREATE OR ALTER PROCEDURE dbo.sp_Delete_Adjust_Int
    @p_id NVARCHAR(20)
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE dbo.adjust_int SET is_delete = '1' WHERE id = TRY_CAST(@p_id AS INT);
END
GO
