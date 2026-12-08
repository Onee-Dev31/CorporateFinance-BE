-- =============================================
-- sp_Save_User_Role : กำหนด role ให้ผู้ใช้ (POST api/user/role)
--   @p_role_id : NULL = เอา role ออกจากผู้ใช้
--   คืนค่า status_code (200 / 404) + msg
-- =============================================
CREATE OR ALTER PROCEDURE dbo.sp_Save_User_Role
    @p_user_id INT,
    @p_role_id INT = NULL
AS
BEGIN
    SET NOCOUNT ON;

    IF NOT EXISTS (SELECT 1 FROM dbo.[user] WHERE user_id = @p_user_id)
    BEGIN
        SELECT 404 AS status_code, N'ไม่พบข้อมูลผู้ใช้' AS msg;
        RETURN;
    END

    IF @p_role_id IS NULL
    BEGIN
        DELETE FROM dbo.T_USER_ROLE WHERE UserID = @p_user_id;
        SELECT 200 AS status_code, N'บันทึกข้อมูลสำเร็จ' AS msg;
        RETURN;
    END

    IF NOT EXISTS (SELECT 1 FROM dbo.M_ROLE WHERE RoleID = @p_role_id)
    BEGIN
        SELECT 404 AS status_code, N'ไม่พบข้อมูลสิทธิ์' AS msg;
        RETURN;
    END

    BEGIN TRY
        BEGIN TRANSACTION;
        UPDATE dbo.T_USER_ROLE SET RoleID = @p_role_id WHERE UserID = @p_user_id;
        IF @@ROWCOUNT = 0
            INSERT INTO dbo.T_USER_ROLE (UserID, RoleID) VALUES (@p_user_id, @p_role_id);
        COMMIT TRANSACTION;
        SELECT 200 AS status_code, N'บันทึกข้อมูลสำเร็จ' AS msg;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END
GO
