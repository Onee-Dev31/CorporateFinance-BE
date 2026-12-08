-- =============================================
-- sp_Save_User_Permission : สิทธิ์เฉพาะผู้ใช้ (POST api/permission/user/save)
--   @p_action      : 'SAVE'  = เพิ่ม/แก้สิทธิ์เฉพาะคนของเมนูที่ส่งมา (ใช้แทนสิทธิ์ของ role)
--                    'RESET' = ลบสิทธิ์เฉพาะคนของเมนูที่ส่งมา กลับไปใช้สิทธิ์ของ role
--                              (@p_permissions = NULL → ลบทุกเมนู)
--   @p_permissions : JSON array [{ "MenuID":1, "IsVisible":true, "CanView":true, ... }, ...]
--                    (RESET ใช้แค่ MenuID)
--   ใช้ OPENJSON → database ต้องตั้ง compatibility level 130 ขึ้นไป
--   คืนค่า status_code (200 / 400 / 404) + msg
-- =============================================
CREATE OR ALTER PROCEDURE dbo.sp_Save_User_Permission
    @p_action      NVARCHAR(10),
    @p_user_id     INT,
    @p_permissions NVARCHAR(MAX) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SET @p_action = UPPER(ISNULL(@p_action, ''));
    IF @p_action NOT IN (N'SAVE', N'RESET')
    BEGIN
        SELECT 400 AS status_code, N'ACTION ต้องเป็น SAVE หรือ RESET' AS msg;
        RETURN;
    END
    IF NOT EXISTS (SELECT 1 FROM dbo.[user] WHERE user_id = @p_user_id)
    BEGIN
        SELECT 404 AS status_code, N'ไม่พบข้อมูลผู้ใช้' AS msg;
        RETURN;
    END

    IF @p_action = N'RESET' AND @p_permissions IS NULL
    BEGIN
        DELETE FROM dbo.T_USER_PERMISSION WHERE UserID = @p_user_id;
        SELECT 200 AS status_code, N'คืนค่าสิทธิ์ตาม role สำเร็จ' AS msg;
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

    IF @p_action = N'RESET'
    BEGIN
        DELETE up
        FROM dbo.T_USER_PERMISSION AS up
        JOIN #perm AS p ON p.MenuID = up.MenuID
        WHERE up.UserID = @p_user_id;
        SELECT 200 AS status_code, N'คืนค่าสิทธิ์ตาม role สำเร็จ' AS msg;
        RETURN;
    END

    -- SAVE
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

        UPDATE up
        SET IsVisible = p.IsVisible,
            CanView   = p.CanView,
            CanCreate = p.CanCreate,
            CanEdit   = p.CanEdit,
            CanDelete = p.CanDelete,
            CanExport = p.CanExport
        FROM dbo.T_USER_PERMISSION AS up
        JOIN #perm AS p ON p.MenuID = up.MenuID
        WHERE up.UserID = @p_user_id;

        INSERT INTO dbo.T_USER_PERMISSION (UserID, MenuID, IsVisible, CanView, CanCreate, CanEdit, CanDelete, CanExport)
        SELECT @p_user_id, p.MenuID, p.IsVisible, p.CanView, p.CanCreate, p.CanEdit, p.CanDelete, p.CanExport
        FROM #perm AS p
        WHERE NOT EXISTS (SELECT 1 FROM dbo.T_USER_PERMISSION AS up
                          WHERE up.UserID = @p_user_id AND up.MenuID = p.MenuID);

        COMMIT TRANSACTION;
        SELECT 200 AS status_code, N'บันทึกข้อมูลสำเร็จ' AS msg;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END
GO
