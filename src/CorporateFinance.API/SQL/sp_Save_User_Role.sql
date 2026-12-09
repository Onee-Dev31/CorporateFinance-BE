-- =============================================
-- sp_Save_User_Role : เปลี่ยน role ของผู้ใช้ (T_USER.RoleID) (POST api/user/role)
--   คืนค่า status_code (200 / 400 / 404) + msg
-- =============================================
CREATE OR ALTER PROCEDURE dbo.sp_Save_User_Role
    @p_user_id   INT,
    @p_role_id   INT,
    @p_action_by NVARCHAR(100) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    IF NOT EXISTS (SELECT 1 FROM dbo.T_USER WHERE UserID = @p_user_id)
    BEGIN
        SELECT 404 AS status_code, N'ไม่พบข้อมูลผู้ใช้' AS msg;
        RETURN;
    END
    IF NOT EXISTS (SELECT 1 FROM dbo.M_ROLE WHERE RoleID = @p_role_id)
    BEGIN
        SELECT 400 AS status_code, N'ไม่พบข้อมูลสิทธิ์' AS msg;
        RETURN;
    END

    UPDATE dbo.T_USER
    SET RoleID = @p_role_id, ModifiedBy = @p_action_by, ModifiedDate = SYSDATETIME()
    WHERE UserID = @p_user_id;

    SELECT 200 AS status_code, N'บันทึกข้อมูลสำเร็จ' AS msg;
END
GO
