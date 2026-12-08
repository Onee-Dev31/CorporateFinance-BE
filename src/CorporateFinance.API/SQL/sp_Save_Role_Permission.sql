-- =============================================
-- sp_Save_Role_Permission : บันทึกสิทธิ์ของ role หลายเมนูพร้อมกัน (POST api/permission/save)
--   @p_permissions : JSON array [{ "MenuID":1, "IsVisible":true, "CanView":true, "CanCreate":false,
--                                  "CanEdit":false, "CanDelete":false, "CanExport":false }, ...]
--   เมนูที่ส่งมา = เพิ่ม/แก้ไข, เมนูที่ไม่ได้ส่งมา = คงค่าเดิม
--   ใช้ OPENJSON → database ต้องตั้ง compatibility level 130 ขึ้นไป
--   คืนค่า status_code (200 / 400 / 404) + msg
-- =============================================
CREATE OR ALTER PROCEDURE dbo.sp_Save_Role_Permission
    @p_role_id     INT,
    @p_permissions NVARCHAR(MAX)
AS
BEGIN
    SET NOCOUNT ON;

    IF NOT EXISTS (SELECT 1 FROM dbo.M_ROLE WHERE RoleID = @p_role_id)
    BEGIN
        SELECT 404 AS status_code, N'ไม่พบข้อมูลสิทธิ์' AS msg;
        RETURN;
    END
    IF ISJSON(@p_permissions) = 0
    BEGIN
        SELECT 400 AS status_code, N'รูปแบบข้อมูลสิทธิ์ไม่ถูกต้อง' AS msg;
        RETURN;
    END

    SELECT j.MenuID,
           ISNULL(j.IsVisible, 0) AS IsVisible,
           ISNULL(j.CanView, 0)   AS CanView,
           ISNULL(j.CanCreate, 0) AS CanCreate,
           ISNULL(j.CanEdit, 0)   AS CanEdit,
           ISNULL(j.CanDelete, 0) AS CanDelete,
           ISNULL(j.CanExport, 0) AS CanExport
    INTO #perm
    FROM OPENJSON(@p_permissions)
         WITH (MenuID    INT '$.MenuID',
               IsVisible BIT '$.IsVisible',
               CanView   BIT '$.CanView',
               CanCreate BIT '$.CanCreate',
               CanEdit   BIT '$.CanEdit',
               CanDelete BIT '$.CanDelete',
               CanExport BIT '$.CanExport') AS j;

    IF EXISTS (SELECT 1 FROM #perm AS p WHERE p.MenuID IS NULL
                   OR NOT EXISTS (SELECT 1 FROM dbo.M_MENU AS m WHERE m.MenuID = p.MenuID))
    BEGIN
        SELECT 400 AS status_code, N'ไม่พบข้อมูลเมนู' AS msg;
        RETURN;
    END
    IF EXISTS (SELECT 1 FROM #perm GROUP BY MenuID HAVING COUNT(*) > 1)
    BEGIN
        SELECT 400 AS status_code, N'ส่งเมนูซ้ำกัน' AS msg;
        RETURN;
    END

    BEGIN TRY
        BEGIN TRANSACTION;

        UPDATE rp
        SET IsVisible = p.IsVisible,
            CanView   = p.CanView,
            CanCreate = p.CanCreate,
            CanEdit   = p.CanEdit,
            CanDelete = p.CanDelete,
            CanExport = p.CanExport
        FROM dbo.T_ROLE_PERMISSION AS rp
        JOIN #perm AS p ON p.MenuID = rp.MenuID
        WHERE rp.RoleID = @p_role_id;

        INSERT INTO dbo.T_ROLE_PERMISSION (RoleID, MenuID, IsVisible, CanView, CanCreate, CanEdit, CanDelete, CanExport)
        SELECT @p_role_id, p.MenuID, p.IsVisible, p.CanView, p.CanCreate, p.CanEdit, p.CanDelete, p.CanExport
        FROM #perm AS p
        WHERE NOT EXISTS (SELECT 1 FROM dbo.T_ROLE_PERMISSION AS rp
                          WHERE rp.RoleID = @p_role_id AND rp.MenuID = p.MenuID);

        COMMIT TRANSACTION;
        SELECT 200 AS status_code, N'บันทึกข้อมูลสำเร็จ' AS msg;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END
GO
