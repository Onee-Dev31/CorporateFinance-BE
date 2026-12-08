-- =============================================
-- sp_Update_Role : แก้ไข / ลบสิทธิ์ (POST api/role/update)
--   @p_action : 'UPDATE' = แก้ไข, 'DELETE' = ลบ role พร้อมสิทธิ์เมนูของ role นั้น
--               (ลบไม่ได้ถ้ายังมี user ใช้ role นี้อยู่ใน T_USER_ROLE)
--   คืนค่า status_code (200 / 400 / 404 / 409) + msg
-- =============================================
DROP PROCEDURE IF EXISTS dbo.sp_Delete_Role;   -- รวมเข้ามาใน SP นี้แล้ว
GO
CREATE OR ALTER PROCEDURE dbo.sp_Update_Role
    @p_action      NVARCHAR(10),
    @p_role_id     INT,
    @p_role_code   NVARCHAR(50)  = NULL,
    @p_role_name   NVARCHAR(100) = NULL,
    @p_description NVARCHAR(255) = NULL,
    @p_is_active   BIT = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SET @p_action = UPPER(ISNULL(@p_action, ''));
    IF @p_action NOT IN (N'UPDATE', N'DELETE')
    BEGIN
        SELECT 400 AS status_code, N'ACTION ต้องเป็น UPDATE หรือ DELETE' AS msg;
        RETURN;
    END
    IF NOT EXISTS (SELECT 1 FROM dbo.M_ROLE WHERE RoleID = @p_role_id)
    BEGIN
        SELECT 404 AS status_code, N'ไม่พบข้อมูลสิทธิ์' AS msg;
        RETURN;
    END

    IF @p_action = N'DELETE'
    BEGIN
        IF EXISTS (SELECT 1 FROM dbo.T_USER_ROLE WHERE RoleID = @p_role_id)
        BEGIN
            SELECT 409 AS status_code, N'มีผู้ใช้ที่ใช้สิทธิ์นี้อยู่ ต้องเปลี่ยนสิทธิ์ของผู้ใช้ก่อน' AS msg;
            RETURN;
        END

        BEGIN TRY
            BEGIN TRANSACTION;
            DELETE FROM dbo.T_ROLE_PERMISSION WHERE RoleID = @p_role_id;
            DELETE FROM dbo.M_ROLE WHERE RoleID = @p_role_id;
            COMMIT TRANSACTION;
            SELECT 200 AS status_code, N'ลบข้อมูลสำเร็จ' AS msg;
        END TRY
        BEGIN CATCH
            IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
            THROW;
        END CATCH
        RETURN;
    END

    -- UPDATE
    IF NULLIF(@p_role_code, '') IS NULL OR NULLIF(@p_role_name, '') IS NULL
    BEGIN
        SELECT 400 AS status_code, N'กรุณาระบุรหัสและชื่อสิทธิ์' AS msg;
        RETURN;
    END
    IF EXISTS (SELECT 1 FROM dbo.M_ROLE WHERE RoleCode = @p_role_code AND RoleID <> @p_role_id)
    BEGIN
        SELECT 409 AS status_code, N'รหัสสิทธิ์นี้มีอยู่แล้ว' AS msg;
        RETURN;
    END

    BEGIN TRY
        UPDATE dbo.M_ROLE
        SET RoleCode    = @p_role_code,
            RoleName    = @p_role_name,
            Description = NULLIF(@p_description, ''),
            IsActive    = ISNULL(@p_is_active, IsActive)
        WHERE RoleID = @p_role_id;

        SELECT 200 AS status_code, N'แก้ไขข้อมูลสำเร็จ' AS msg;
    END TRY
    BEGIN CATCH
        IF ERROR_NUMBER() IN (2601, 2627)
            SELECT 409 AS status_code, N'รหัสสิทธิ์นี้มีอยู่แล้ว' AS msg;
        ELSE
            THROW;
    END CATCH
END
GO
