-- =============================================
-- sp_Insert_Menu : เพิ่มเมนู (POST api/menu/create)
--   @p_menu_type : ROUTE / GROUP / LINK (NULL = ROUTE)
--   คืนค่า status_code (200 / 400 / 409) + msg + id
-- =============================================
CREATE OR ALTER PROCEDURE dbo.sp_Insert_Menu
    @p_menu_code       NVARCHAR(50),
    @p_menu_name       NVARCHAR(100),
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

    SET @p_menu_type = UPPER(ISNULL(NULLIF(@p_menu_type, ''), N'ROUTE'));
    IF @p_menu_type NOT IN (N'ROUTE', N'GROUP', N'LINK')
    BEGIN
        SELECT 400 AS status_code, N'ประเภทเมนูต้องเป็น ROUTE, GROUP หรือ LINK' AS msg, CAST(NULL AS INT) AS id;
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
        SELECT 400 AS status_code, N'RoutePath ไม่ถูกต้อง (ROUTE ต้องขึ้นต้นด้วย / , LINK ต้องขึ้นต้นด้วย http:// หรือ https://)' AS msg, CAST(NULL AS INT) AS id;
        RETURN;
    END
    IF @p_parent_menu_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.M_MENU WHERE MenuID = @p_parent_menu_id)
    BEGIN
        SELECT 400 AS status_code, N'ไม่พบเมนูหลัก' AS msg, CAST(NULL AS INT) AS id;
        RETURN;
    END
    IF EXISTS (SELECT 1 FROM dbo.M_MENU WHERE MenuCode = @p_menu_code)
    BEGIN
        SELECT 409 AS status_code, N'รหัสเมนูนี้มีอยู่แล้ว' AS msg, CAST(NULL AS INT) AS id;
        RETURN;
    END

    BEGIN TRY
        INSERT INTO dbo.M_MENU
            (MenuCode, MenuName, MenuType, RoutePath, Icon, ParentMenuID, SortOrder, OpenInNewTab, IsActive)
        VALUES
            (@p_menu_code, @p_menu_name, @p_menu_type, @p_route_path, NULLIF(@p_icon, ''),
             @p_parent_menu_id, ISNULL(@p_sort_order, 0), ISNULL(@p_open_in_new_tab, 0), ISNULL(@p_is_active, 1));

        SELECT 200 AS status_code, N'บันทึกข้อมูลสำเร็จ' AS msg, CAST(SCOPE_IDENTITY() AS INT) AS id;
    END TRY
    BEGIN CATCH
        IF ERROR_NUMBER() IN (2601, 2627)
            SELECT 409 AS status_code, N'รหัสเมนูนี้มีอยู่แล้ว' AS msg, CAST(NULL AS INT) AS id;
        ELSE
            THROW;
    END CATCH
END
GO
