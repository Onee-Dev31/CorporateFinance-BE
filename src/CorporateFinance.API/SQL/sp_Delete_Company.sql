-- =============================================
-- sp_Delete_Company : ลบบริษัท (soft delete)  คืนค่า status_code (200 / 404) + msg
-- =============================================
CREATE OR ALTER PROCEDURE dbo.sp_Delete_Company
    @p_ledger_name NVARCHAR(4)
AS
BEGIN
    SET NOCOUNT ON;

    IF NOT EXISTS (SELECT 1 FROM dbo.company WHERE ledger_name = @p_ledger_name)
        SELECT 404 AS status_code, N'ไม่พบข้อมูลบริษัท' AS msg;
    ELSE
    BEGIN
        UPDATE dbo.company SET is_delete = '1' WHERE ledger_name = @p_ledger_name;
        SELECT 200 AS status_code, N'ลบข้อมูลสำเร็จ' AS msg;
    END
END
GO
