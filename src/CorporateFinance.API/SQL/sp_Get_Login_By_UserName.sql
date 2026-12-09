-- =============================================
-- sp_Get_Login_By_UserName : ข้อมูล login (ใช้ตรวจรหัสผ่านตอน login)
-- =============================================
CREATE OR ALTER PROCEDURE dbo.sp_Get_Login_By_UserName
    @p_user_name NVARCHAR(50)
AS
BEGIN
    SET NOCOUNT ON;

    SELECT a.user_id, RTRIM(b.company_code) AS lob, b.name, b.lastname, a.password
    FROM dbo.[login] AS a
    LEFT JOIN dbo.[user] AS b ON a.user_id = b.user_id
    WHERE a.user_name = @p_user_name
      AND ISNULL(b.is_active, '0') = '0';   -- ผู้ใช้ที่ถูกปิด (is_active = '1') login ไม่ได้
END
GO
