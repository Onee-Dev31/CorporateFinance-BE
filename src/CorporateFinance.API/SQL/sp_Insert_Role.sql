-- =============================================
-- sp_Insert_Role : เพิ่มสิทธิ์ (POST api/role/create)
--   คืนค่า status_code (200 / 409) + msg + id
-- =============================================
CREATE OR ALTER PROCEDURE dbo.sp_Insert_Role
    @p_role_code   NVARCHAR(50),
    @p_role_name   NVARCHAR(100),
    @p_description NVARCHAR(255) = NULL,
    @p_is_active   BIT = NULL
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (SELECT 1 FROM dbo.M_ROLE WHERE RoleCode = @p_role_code)
    BEGIN
        SELECT 409 AS status_code, N'รหัสสิทธิ์นี้มีอยู่แล้ว' AS msg, CAST(NULL AS INT) AS id;
        RETURN;
    END

    BEGIN TRY
        INSERT INTO dbo.M_ROLE (RoleCode, RoleName, Description, IsActive)
        VALUES (@p_role_code, @p_role_name, NULLIF(@p_description, ''), ISNULL(@p_is_active, 1));

        SELECT 200 AS status_code, N'บันทึกข้อมูลสำเร็จ' AS msg, CAST(SCOPE_IDENTITY() AS INT) AS id;
    END TRY
    BEGIN CATCH
        IF ERROR_NUMBER() IN (2601, 2627)   -- duplicate key
            SELECT 409 AS status_code, N'รหัสสิทธิ์นี้มีอยู่แล้ว' AS msg, CAST(NULL AS INT) AS id;
        ELSE
            THROW;
    END CATCH
END
GO
