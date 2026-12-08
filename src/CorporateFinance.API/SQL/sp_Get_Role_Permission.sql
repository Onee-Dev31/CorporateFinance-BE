-- =============================================
-- sp_Get_Role_Permission : สิทธิ์ของ role ต่อทุกเมนู เรียงตาม tree (GET api/permission)
--   เมนูที่ยังไม่เคยตั้งสิทธิ์ ได้ค่า 0 ทุกช่อง
-- =============================================
CREATE OR ALTER PROCEDURE dbo.sp_Get_Role_Permission
    @p_role_id INT
AS
BEGIN
    SET NOCOUNT ON;

    WITH tree AS (
        SELECT m.MenuID, 0 AS MenuLevel,
               CAST(RIGHT('0000000000' + CAST(m.SortOrder AS VARCHAR(10)), 10)
                    + RIGHT('0000000000' + CAST(m.MenuID AS VARCHAR(10)), 10) AS VARCHAR(2000)) AS SortPath
        FROM dbo.M_MENU AS m
        WHERE m.ParentMenuID IS NULL
           OR NOT EXISTS (SELECT 1 FROM dbo.M_MENU AS p WHERE p.MenuID = m.ParentMenuID)
        UNION ALL
        SELECT c.MenuID, t.MenuLevel + 1,
               CAST(t.SortPath + RIGHT('0000000000' + CAST(c.SortOrder AS VARCHAR(10)), 10)
                    + RIGHT('0000000000' + CAST(c.MenuID AS VARCHAR(10)), 10) AS VARCHAR(2000))
        FROM dbo.M_MENU AS c
        JOIN tree AS t ON c.ParentMenuID = t.MenuID
    )
    SELECT @p_role_id AS RoleID,
           m.MenuID, m.MenuCode, m.MenuName, m.MenuType, m.RoutePath, m.Icon,
           m.ParentMenuID, m.SortOrder, m.OpenInNewTab, m.IsActive, t.MenuLevel,
           ISNULL(rp.IsVisible, 0) AS IsVisible,
           ISNULL(rp.CanView, 0)   AS CanView,
           ISNULL(rp.CanCreate, 0) AS CanCreate,
           ISNULL(rp.CanEdit, 0)   AS CanEdit,
           ISNULL(rp.CanDelete, 0) AS CanDelete,
           ISNULL(rp.CanExport, 0) AS CanExport
    FROM tree AS t
    JOIN dbo.M_MENU AS m ON m.MenuID = t.MenuID
    LEFT JOIN dbo.T_ROLE_PERMISSION AS rp ON rp.MenuID = m.MenuID AND rp.RoleID = @p_role_id
    ORDER BY t.SortPath
    OPTION (MAXRECURSION 100);
END
GO
