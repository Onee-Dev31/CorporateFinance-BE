-- =============================================
-- sp_Delete_Bond : ลบตั๋ว (status = '1')  (POST api/bond/del)
-- =============================================
CREATE OR ALTER PROCEDURE dbo.sp_Delete_Bond
    @p_id      NVARCHAR(20),
    @p_user_id NVARCHAR(20)
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE dbo.bond
    SET status = '1', user_id = ISNULL(TRY_CAST(@p_user_id AS INT), 0), update_at = GETDATE()
    WHERE id = TRY_CAST(@p_id AS INT);
END
GO
