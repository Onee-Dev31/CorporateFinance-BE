-- =============================================
-- sp_Update_Login_Password : เปลี่ยนรหัสผ่าน (@p_password = bcrypt hash)
-- =============================================
CREATE OR ALTER PROCEDURE dbo.sp_Update_Login_Password
    @p_user_id  NVARCHAR(20),
    @p_password NVARCHAR(MAX)
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE dbo.[login] SET password = @p_password, update_at = GETDATE() WHERE user_id = TRY_CAST(@p_user_id AS INT);
END
GO
