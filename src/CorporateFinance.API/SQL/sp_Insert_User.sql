-- =============================================
-- sp_Insert_User : เพิ่มผู้ใช้ใน T_USER (POST api/user/create)
--   @p_username : AD username (ใช้ login SSO)
--   คืนค่า status_code (200 / 404 / 409) + msg + id (UserID ใหม่)
-- =============================================
CREATE OR ALTER PROCEDURE dbo.sp_Insert_User
    @p_username      NVARCHAR(100),
    @p_display_name  NVARCHAR(200),
    @p_email         NVARCHAR(255) = NULL,
    @p_employee_code NVARCHAR(50)  = NULL,
    @p_company_code  NVARCHAR(4),
    @p_role_id       INT,
    @p_create_by     NVARCHAR(100) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (SELECT 1 FROM dbo.T_USER WHERE Username = @p_username)
    BEGIN
        SELECT 409 AS status_code, N'Username นี้มีอยู่แล้ว' AS msg, CAST(NULL AS INT) AS id;
        RETURN;
    END
    IF NOT EXISTS (SELECT 1 FROM dbo.M_ROLE WHERE RoleID = @p_role_id)
    BEGIN
        SELECT 404 AS status_code, N'ไม่พบข้อมูลสิทธิ์' AS msg, CAST(NULL AS INT) AS id;
        RETURN;
    END

    BEGIN TRY
        INSERT INTO dbo.T_USER (Username, DisplayName, Email, EmployeeCode, CompanyCode, RoleID, IsActive, CreatedBy)
        VALUES (@p_username, @p_display_name, NULLIF(@p_email, ''), NULLIF(@p_employee_code, ''),
                @p_company_code, @p_role_id, 1, @p_create_by);

        SELECT 200 AS status_code, N'บันทึกข้อมูลสำเร็จ' AS msg, CAST(SCOPE_IDENTITY() AS INT) AS id;
    END TRY
    BEGIN CATCH
        IF ERROR_NUMBER() IN (2601, 2627)   -- UX_T_USER_Username
            SELECT 409 AS status_code, N'Username นี้มีอยู่แล้ว' AS msg, CAST(NULL AS INT) AS id;
        ELSE
            THROW;
    END CATCH
END
GO
