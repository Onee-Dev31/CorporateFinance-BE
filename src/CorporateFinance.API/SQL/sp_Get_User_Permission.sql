-- =============================================
-- sp_Get_User_Permission : สิทธิ์จริงของผู้ใช้ต่อทุกเมนู เรียงตาม tree
--   (GET api/permission/user, GET api/permission/me)
--   สิทธิ์จริง = T_USER_PERMISSION ถ้ามีแถวของเมนูนั้น (IsOverride = 1)
--               ไม่มี → T_ROLE_PERMISSION ของ role ผู้ใช้ (เฉพาะ role ที่ IsActive = 1)
--               ไม่มีทั้งคู่ → ไม่มีสิทธิ์
--   @p_only_granted : 1 = เฉพาะเมนูที่ใช้งานอยู่และมีสิทธิ์อย่างน้อย 1 ช่อง (ใช้สร้างเมนูของคนที่ login / ตรวจสิทธิ์)
--                     ผู้ใช้ที่ถูกปิด (is_active <> '0') ได้ผลว่าง
-- =============================================
CREATE OR ALTER PROCEDURE dbo.sp_Get_User_Permission
    @p_user_id      INT,
    @p_only_granted BIT = 0
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @role_id INT, @role_active BIT = 0;
    SELECT @role_id = ur.RoleID, @role_active = ISNULL(r.IsActive, 0)
    FROM dbo.T_USER_ROLE AS ur
    LEFT JOIN dbo.M_ROLE AS r ON r.RoleID = ur.RoleID
    WHERE ur.UserID = @p_user_id;

    -- ผู้ใช้ต้องยังใช้งานอยู่ (user.is_active = '0')
    DECLARE @user_ok BIT = CASE WHEN EXISTS (SELECT 1 FROM dbo.[user]
                                             WHERE user_id = @p_user_id AND ISNULL(is_active, '0') = '0')
                                THEN 1 ELSE 0 END;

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
    ),
    p AS (
        SELECT m.MenuID, m.MenuCode, m.MenuName, m.MenuType, m.RoutePath, m.Icon,
               m.ParentMenuID, m.SortOrder, m.OpenInNewTab, m.IsActive, t.MenuLevel, t.SortPath,
               CAST(CASE WHEN up.ID IS NULL THEN 0 ELSE 1 END AS BIT) AS IsOverride,
               CAST(COALESCE(up.IsVisible, CASE WHEN @role_active = 1 THEN rp.IsVisible END, 0) AS BIT) AS IsVisible,
               CAST(COALESCE(up.CanView,   CASE WHEN @role_active = 1 THEN rp.CanView   END, 0) AS BIT) AS CanView,
               CAST(COALESCE(up.CanCreate, CASE WHEN @role_active = 1 THEN rp.CanCreate END, 0) AS BIT) AS CanCreate,
               CAST(COALESCE(up.CanEdit,   CASE WHEN @role_active = 1 THEN rp.CanEdit   END, 0) AS BIT) AS CanEdit,
               CAST(COALESCE(up.CanDelete, CASE WHEN @role_active = 1 THEN rp.CanDelete END, 0) AS BIT) AS CanDelete,
               CAST(COALESCE(up.CanExport, CASE WHEN @role_active = 1 THEN rp.CanExport END, 0) AS BIT) AS CanExport
        FROM tree AS t
        JOIN dbo.M_MENU AS m ON m.MenuID = t.MenuID
        LEFT JOIN dbo.T_USER_PERMISSION AS up ON up.UserID = @p_user_id AND up.MenuID = m.MenuID
        LEFT JOIN dbo.T_ROLE_PERMISSION AS rp ON rp.RoleID = @role_id AND rp.MenuID = m.MenuID
    )
    SELECT @p_user_id AS UserID, @role_id AS RoleID,
           p.MenuID, p.MenuCode, p.MenuName, p.MenuType, p.RoutePath, p.Icon,
           p.ParentMenuID, p.SortOrder, p.OpenInNewTab, p.IsActive, p.MenuLevel,
           p.IsOverride, p.IsVisible, p.CanView, p.CanCreate, p.CanEdit, p.CanDelete, p.CanExport
    FROM p
    WHERE ISNULL(@p_only_granted, 0) = 0
       OR (@user_ok = 1 AND p.IsActive = 1
           AND (p.IsVisible = 1 OR p.CanView = 1 OR p.CanCreate = 1 OR p.CanEdit = 1 OR p.CanDelete = 1 OR p.CanExport = 1))
    ORDER BY p.SortPath
    OPTION (MAXRECURSION 100);
END
GO
