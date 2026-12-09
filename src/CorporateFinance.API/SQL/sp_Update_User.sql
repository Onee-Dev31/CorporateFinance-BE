-- =============================================
-- sp_Update_User : แก้ไขผู้ใช้ใน T_USER (POST api/user/update)
--   @p_action : UPDATE = แก้ Username / ชื่อที่แสดง / อีเมล / รหัสพนักงาน / LOB
--               ACTIVE = เปิด/ปิดใช้งาน (@p_is_active 1 = ใช้งาน, 0 = ปิด)
--   (เปลี่ยน role ใช้ api/user/role)
--   คืนค่า status_code (200 / 400 / 404 / 409) + msg
-- =============================================
CREATE OR ALTER PROCEDURE dbo.sp_Update_User
    @p_action        NVARCHAR(10),
    @p_user_id       INT,
    @p_username      NVARCHAR(100) = NULL,
    @p_display_name  NVARCHAR(200) = NULL,
    @p_email         NVARCHAR(255) = NULL,
    @p_employee_code NVARCHAR(50)  = NULL,
    @p_company_code  NVARCHAR(4)   = NULL,
    @p_is_active     BIT = NULL,
    @p_modify_by     NVARCHAR(100) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    IF NOT EXISTS (SELECT 1 FROM dbo.T_USER WHERE UserID = @p_user_id)
    BEGIN
        SELECT 404 AS status_code, N'ไม่พบข้อมูลผู้ใช้' AS msg;
        RETURN;
    END

    IF @p_action = 'UPDATE'
    BEGIN
        IF EXISTS (SELECT 1 FROM dbo.T_USER WHERE Username = @p_username AND UserID <> @p_user_id)
        BEGIN
            SELECT 409 AS status_code, N'Username นี้มีอยู่แล้ว' AS msg;
            RETURN;
        END

        UPDATE dbo.T_USER
        SET Username     = @p_username,
            DisplayName  = @p_display_name,
            Email        = NULLIF(@p_email, ''),
            EmployeeCode = NULLIF(@p_employee_code, ''),
            CompanyCode  = @p_company_code,
            ModifiedBy   = @p_modify_by,
            ModifiedDate = SYSDATETIME()
        WHERE UserID = @p_user_id;
        SELECT 200 AS status_code, N'แก้ไขข้อมูลสำเร็จ' AS msg;
    END
    ELSE IF @p_action = 'ACTIVE' AND @p_is_active IS NOT NULL
    BEGIN
        UPDATE dbo.T_USER
        SET IsActive = @p_is_active, ModifiedBy = @p_modify_by, ModifiedDate = SYSDATETIME()
        WHERE UserID = @p_user_id;
        SELECT 200 AS status_code,
               CASE WHEN @p_is_active = 1 THEN N'เปิดใช้งานผู้ใช้สำเร็จ' ELSE N'ปิดใช้งานผู้ใช้สำเร็จ' END AS msg;
    END
    ELSE
        SELECT 400 AS status_code, N'Action ไม่ถูกต้อง' AS msg;
END
GO
