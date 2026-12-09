-- =============================================
-- sp_Get_User_List : ผู้ใช้ใน T_USER พร้อม role (GET api/user/list, GET api/user/auth)
--   @p_user_id : NULL = ทั้งหมด
-- =============================================
CREATE OR ALTER PROCEDURE dbo.sp_Get_User_List
    @p_user_id INT = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SELECT u.UserID,
           u.Username,
           u.DisplayName,
           u.Email,
           u.EmployeeCode,
           RTRIM(u.CompanyCode) AS Lob,
           u.IsActive,
           u.RoleID,
           r.RoleCode,
           r.RoleName,
           u.LastLoginDate
    FROM dbo.T_USER AS u
    LEFT JOIN dbo.M_ROLE AS r ON r.RoleID = u.RoleID
    WHERE (@p_user_id IS NULL OR u.UserID = @p_user_id)
    ORDER BY u.UserID;
END
GO
