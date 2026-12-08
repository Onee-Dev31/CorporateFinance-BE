-- =============================================
-- sp_Get_Login_By_UserId : ข้อมูล login จาก user_id (user/auth, user/changepass)
-- =============================================
CREATE OR ALTER PROCEDURE dbo.sp_Get_Login_By_UserId
    @p_user_id NVARCHAR(20)
AS
BEGIN
    SET NOCOUNT ON;

    SELECT a.user_id, RTRIM(b.company_code) AS lob, b.name, b.lastname, a.password
    FROM dbo.[login] AS a
    LEFT JOIN dbo.[user] AS b ON a.user_id = b.user_id
    WHERE a.user_id = TRY_CAST(@p_user_id AS INT);
END
GO
