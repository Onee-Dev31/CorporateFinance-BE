-- =============================================
-- sp_Get_Menu : รายการเมนู เรียงตามลำดับ tree (GET api/menu, GET api/menu/{id})
--   @p_menu_id   : NULL = ทั้งหมด
--   @p_is_active : NULL = ทั้งหมด
--   MenuLevel : 0 = เมนูหลัก, 1 = เมนูย่อย, ...
-- =============================================
CREATE OR ALTER PROCEDURE dbo.sp_Get_Menu
    @p_menu_id   INT = NULL,
    @p_is_active BIT = NULL
AS
BEGIN
    SET NOCOUNT ON;

    WITH tree AS (
        -- เมนูหลัก (รวมเมนูที่ ParentMenuID ชี้ไปเมนูที่ไม่มีอยู่)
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
    SELECT m.MenuID, m.MenuCode, m.MenuName, m.MenuType, m.RoutePath, m.Icon,
           m.ParentMenuID, m.SortOrder, m.OpenInNewTab, m.IsActive, m.CreatedDate,
           t.MenuLevel
    FROM tree AS t
    JOIN dbo.M_MENU AS m ON m.MenuID = t.MenuID
    WHERE (@p_menu_id IS NULL OR m.MenuID = @p_menu_id)
      AND (@p_is_active IS NULL OR m.IsActive = @p_is_active)
    ORDER BY t.SortPath
    OPTION (MAXRECURSION 100);
END
GO
