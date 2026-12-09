-- =============================================
-- sp_Update_Menu : แก้ไข / ลบเมนู (POST api/menu/update)
--   @p_action : 'UPDATE' = แก้ไข (เมนูหลักต้องมีอยู่ และต้องไม่ใช่ตัวเอง / เมนูย่อยของตัวเอง กัน tree วน)
--               'DELETE' = ลบเมนูพร้อมสิทธิ์ของเมนูนั้น (ทั้ง role และ user) (ลบไม่ได้ถ้ายังมีเมนูย่อย)
--   คืนค่า status_code (200 / 400 / 404 / 409) + msg
-- =============================================
DROP PROCEDURE IF EXISTS dbo.sp_Delete_Menu;   -- รวมเข้ามาใน SP นี้แล้ว
GO
CREATE OR ALTER PROCEDURE dbo.sp_Update_Menu
    @p_action          NVARCHAR(10),
    @p_menu_id         INT,
    @p_menu_code       NVARCHAR(50)  = NULL,
    @p_menu_name       NVARCHAR(100) = NULL,
    @p_menu_type       NVARCHAR(20)  = NULL,
    @p_route_path      NVARCHAR(255) = NULL,
    @p_icon            NVARCHAR(50)  = NULL,
    @p_parent_menu_id  INT = NULL,
    @p_sort_order      INT = NULL,
    @p_open_in_new_tab BIT = NULL,
    @p_is_active       BIT = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SET @p_action = UPPER(ISNULL(@p_action, ''));
    IF @p_action NOT IN (N'UPDATE', N'DELETE')
    BEGIN
        SELECT 400 AS status_code, N'ACTION ต้องเป็น UPDATE หรือ DELETE' AS msg;
        RETURN;
    END
    IF NOT EXISTS (SELECT 1 FROM dbo.M_MENU WHERE MenuID = @p_menu_id)
    BEGIN
        SELECT 404 AS status_code, N'ไม่พบข้อมูลเมนู' AS msg;
        RETURN;
    END

    IF @p_action = N'DELETE'
    BEGIN
        IF EXISTS (SELECT 1 FROM dbo.M_MENU WHERE ParentMenuID = @p_menu_id)
        BEGIN
            SELECT 409 AS status_code, N'เมนูนี้ยังมีเมนูย่อย ต้องลบหรือย้ายเมนูย่อยก่อน' AS msg;
            RETURN;
        END

        BEGIN TRY
            BEGIN TRANSACTION;
            DELETE FROM dbo.T_ROLE_PERMISSION WHERE MenuID = @p_menu_id;
            DELETE FROM dbo.T_USER_PERMISSION WHERE MenuID = @p_menu_id;
            DELETE FROM dbo.M_MENU WHERE MenuID = @p_menu_id;
            COMMIT TRANSACTION;
            SELECT 200 AS status_code, N'ลบข้อมูลสำเร็จ' AS msg;
        END TRY
        BEGIN CATCH
            IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
            THROW;
        END CATCH
        RETURN;
    END

    -- UPDATE
    IF NULLIF(@p_menu_code, '') IS NULL OR NULLIF(@p_menu_name, '') IS NULL
    BEGIN
        SELECT 400 AS status_code, N'กรุณาระบุรหัสและชื่อเมนู' AS msg;
        RETURN;
    END

    SET @p_menu_type = UPPER(ISNULL(NULLIF(@p_menu_type, ''), N'ROUTE'));
    IF @p_menu_type NOT IN (N'ROUTE', N'GROUP', N'LINK')
    BEGIN
        SELECT 400 AS status_code, N'ประเภทเมนูต้องเป็น ROUTE, GROUP หรือ LINK' AS msg;
        RETURN;
    END

    -- RoutePath : ROUTE ต้องเป็น path ในระบบ (ขึ้นต้น /), LINK ต้องเป็น http(s):// (กัน javascript: ฯลฯ), GROUP ไม่ใช้
    SET @p_route_path = NULLIF(LTRIM(RTRIM(@p_route_path)), '');
    IF @p_menu_type = N'GROUP'
        SET @p_route_path = NULL;
    ELSE IF @p_route_path IS NOT NULL
         AND ((@p_menu_type = N'ROUTE' AND (LEFT(@p_route_path, 1) <> '/' OR LEFT(@p_route_path, 2) = '//'))
           OR (@p_menu_type = N'LINK' AND @p_route_path NOT LIKE 'http://%' AND @p_route_path NOT LIKE 'https://%'))
    BEGIN
        SELECT 400 AS status_code, N'RoutePath ไม่ถูกต้อง (ROUTE ต้องขึ้นต้นด้วย / , LINK ต้องขึ้นต้นด้วย http:// หรือ https://)' AS msg;
        RETURN;
    END

    IF @p_parent_menu_id IS NOT NULL
    BEGIN
        IF NOT EXISTS (SELECT 1 FROM dbo.M_MENU WHERE MenuID = @p_parent_menu_id)
        BEGIN
            SELECT 400 AS status_code, N'ไม่พบเมนูหลัก' AS msg;
            RETURN;
        END

        -- เมนูนี้และเมนูย่อยทุกชั้น
        ;WITH sub AS (
            SELECT MenuID FROM dbo.M_MENU WHERE MenuID = @p_menu_id
            UNION ALL
            SELECT c.MenuID FROM dbo.M_MENU AS c JOIN sub AS s ON c.ParentMenuID = s.MenuID
        )
        SELECT MenuID INTO #sub FROM sub OPTION (MAXRECURSION 100);

        IF EXISTS (SELECT 1 FROM #sub WHERE MenuID = @p_parent_menu_id)
        BEGIN
            SELECT 400 AS status_code, N'เลือกเมนูหลักเป็นตัวเองหรือเมนูย่อยของตัวเองไม่ได้' AS msg;
            RETURN;
        END
    END

    IF EXISTS (SELECT 1 FROM dbo.M_MENU WHERE MenuCode = @p_menu_code AND MenuID <> @p_menu_id)
    BEGIN
        SELECT 409 AS status_code, N'รหัสเมนูนี้มีอยู่แล้ว' AS msg;
        RETURN;
    END

    BEGIN TRY
        UPDATE dbo.M_MENU
        SET MenuCode     = @p_menu_code,
            MenuName     = @p_menu_name,
            MenuType     = @p_menu_type,
            RoutePath    = @p_route_path,
            Icon         = NULLIF(@p_icon, ''),
            ParentMenuID = @p_parent_menu_id,
            SortOrder    = ISNULL(@p_sort_order, SortOrder),
            OpenInNewTab = ISNULL(@p_open_in_new_tab, OpenInNewTab),
            IsActive     = ISNULL(@p_is_active, IsActive)
        WHERE MenuID = @p_menu_id;

        SELECT 200 AS status_code, N'แก้ไขข้อมูลสำเร็จ' AS msg;
    END TRY
    BEGIN CATCH
        IF ERROR_NUMBER() IN (2601, 2627)
            SELECT 409 AS status_code, N'รหัสเมนูนี้มีอยู่แล้ว' AS msg;
        ELSE
            THROW;
    END CATCH
END
GO
