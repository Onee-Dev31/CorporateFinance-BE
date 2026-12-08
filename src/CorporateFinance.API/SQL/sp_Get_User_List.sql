-- =============================================
-- sp_Get_User_List : รายชื่อผู้ใช้พร้อม role (GET api/user/list)
--   @p_user_id : NULL = ทั้งหมด
--   IsActive   : user.is_active '0' = ใช้งาน
-- =============================================
CREATE OR ALTER PROCEDURE dbo.sp_Get_User_List
    @p_user_id INT = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SELECT u.user_id               AS UserID,
           RTRIM(u.user_name)      AS UserName,
           u.name                  AS Name,
           u.lastname              AS Lastname,
           RTRIM(u.company_code)   AS Lob,
           CAST(CASE WHEN u.is_active = '0' THEN 1 ELSE 0 END AS BIT) AS IsActive,
           r.RoleID,
           r.RoleCode,
           r.RoleName
    FROM dbo.[user] AS u
    LEFT JOIN dbo.T_USER_ROLE AS ur ON ur.UserID = u.user_id
    LEFT JOIN dbo.M_ROLE      AS r  ON r.RoleID = ur.RoleID
    WHERE (@p_user_id IS NULL OR u.user_id = @p_user_id)
    ORDER BY u.user_id;
END
GO
