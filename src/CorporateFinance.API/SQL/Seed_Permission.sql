-- =============================================
-- Seed_Permission : ข้อมูลสิทธิ์ตั้งต้น (รันครั้งเดียวหลังสร้างตาราง M_ROLE, M_MENU, T_ROLE_PERMISSION,
--                   T_USER, T_USER_PERMISSION) — รันซ้ำได้ ไม่สร้างข้อมูลซ้ำ
--   1. เพิ่มเมนูหน้าจัดการสิทธิ์ใต้ "การจัดการ"
--   2. SystemAdmin ได้สิทธิ์เต็มทุกเมนู
-- =============================================
SET XACT_ABORT ON;
BEGIN TRANSACTION;

-- 1. เมนูหน้าจัดการ
INSERT INTO dbo.M_MENU (MenuCode, MenuName, MenuType, RoutePath, Icon, ParentMenuID, SortOrder, OpenInNewTab, IsActive)
SELECT v.MenuCode, v.MenuName, N'ROUTE', v.RoutePath, NULL, p.MenuID, v.SortOrder, 0, 1
FROM (VALUES
        (N'ROLE_MANAGEMENT', N'สิทธิ์การใช้งาน', N'/management/role', 2),
        (N'MENU_MANAGEMENT', N'เมนู',           N'/management/menu', 3),
        (N'USER_MANAGEMENT', N'ผู้ใช้งาน',       N'/management/user', 4)
     ) AS v (MenuCode, MenuName, RoutePath, SortOrder)
CROSS JOIN (SELECT MenuID FROM dbo.M_MENU WHERE MenuCode = N'MANAGEMENT') AS p
WHERE NOT EXISTS (SELECT 1 FROM dbo.M_MENU AS m WHERE m.MenuCode = v.MenuCode);

-- 2. SystemAdmin สิทธิ์เต็มทุกเมนู
DECLARE @admin INT = (SELECT RoleID FROM dbo.M_ROLE WHERE RoleCode = N'SystemAdmin');
IF @admin IS NULL
    THROW 50000, N'ไม่พบ role SystemAdmin', 1;

UPDATE dbo.T_ROLE_PERMISSION
SET IsVisible = 1, CanView = 1, CanCreate = 1, CanEdit = 1, CanDelete = 1, CanExport = 1
WHERE RoleID = @admin;

INSERT INTO dbo.T_ROLE_PERMISSION (RoleID, MenuID, IsVisible, CanView, CanCreate, CanEdit, CanDelete, CanExport)
SELECT @admin, m.MenuID, 1, 1, 1, 1, 1, 1
FROM dbo.M_MENU AS m
WHERE NOT EXISTS (SELECT 1 FROM dbo.T_ROLE_PERMISSION AS rp WHERE rp.RoleID = @admin AND rp.MenuID = m.MenuID);

COMMIT TRANSACTION;

-- ตรวจผล
SELECT u.UserID, u.Username, u.DisplayName, r.RoleCode
FROM dbo.T_USER AS u
LEFT JOIN dbo.M_ROLE AS r ON r.RoleID = u.RoleID
ORDER BY u.UserID;
GO
