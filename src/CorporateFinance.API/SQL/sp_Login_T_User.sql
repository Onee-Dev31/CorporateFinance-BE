-- =============================================
-- sp_Login_T_User : หลังผ่าน SSO แล้ว เช็คว่า user มีสิทธิ์เข้าระบบนี้ (POST api/auth/login)
--   @p_username : AD username ที่ได้จาก token ของ SSO
--   มีสิทธิ์ (T_USER.IsActive = 1) → 1 แถว + บันทึก LastLoginDate, ไม่มีสิทธิ์ → 0 แถว
-- =============================================
CREATE OR ALTER PROCEDURE dbo.sp_Login_T_User
    @p_username NVARCHAR(100)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @user_id INT = (SELECT UserID FROM dbo.T_USER WHERE Username = @p_username AND IsActive = 1);
    IF @user_id IS NULL
        RETURN;

    UPDATE dbo.T_USER SET LastLoginDate = SYSDATETIME() WHERE UserID = @user_id;

    SELECT u.UserID, u.Username, u.DisplayName, ISNULL(u.Email, e.Email) AS Email, u.EmployeeCode,
           RTRIM(u.CompanyCode) AS Lob, u.RoleID, r.RoleName
    FROM dbo.T_USER AS u
    LEFT JOIN dbo.M_ROLE AS r ON r.RoleID = u.RoleID
    LEFT JOIN [10.31.1.87].[HRMS].[dbo].[T_EMPLOYEE_SSO] e ON u.Username = e.AD_USER
    WHERE u.UserID = @user_id;
END
GO
