-- =============================================
-- sp_Get_Role : รายการสิทธิ์ (GET api/role, GET api/role/{id})
--   @p_role_id   : NULL = ทั้งหมด
--   @p_is_active : NULL = ทั้งหมด
-- =============================================
CREATE OR ALTER PROCEDURE dbo.sp_Get_Role
    @p_role_id   INT = NULL,
    @p_is_active BIT = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SELECT RoleID, RoleCode, RoleName, Description, IsActive, CreatedDate
    FROM dbo.M_ROLE
    WHERE (@p_role_id IS NULL OR RoleID = @p_role_id)
      AND (@p_is_active IS NULL OR IsActive = @p_is_active)
    ORDER BY RoleID;
END
GO
