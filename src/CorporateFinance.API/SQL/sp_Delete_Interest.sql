-- =============================================
-- sp_Delete_Interest : ลบรับ/จ่ายดอกเบี้ย (soft delete)
-- =============================================
CREATE OR ALTER PROCEDURE dbo.sp_Delete_Interest
    @p_id NVARCHAR(20)
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE dbo.interest SET is_delete = '1', update_at = GETDATE() WHERE id = TRY_CAST(@p_id AS INT);
END
GO
