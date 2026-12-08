-- =============================================
-- sp_Update_Company : แก้ไขบริษัท  คืนค่า status_code (200 / 404 / 409) + msg
--   ตรวจรหัสซ้ำเฉพาะช่องที่ค่าเปลี่ยนจากเดิม (ข้อมูลจริงมี SAP ซ้ำกันอยู่แล้วบางบริษัท)
--   Code (Old) : นับบริษัทที่ลบแล้วด้วย เพราะ bond / รายงาน join company ด้วย company_code_old
--                โดยไม่กรอง is_delete → ห้ามใช้รหัสซ้ำกับบริษัทที่ลบไปแล้ว
--   Code (SAP) : นับเฉพาะบริษัทที่ยังไม่ถูกลบ
-- =============================================
CREATE OR ALTER PROCEDURE dbo.sp_Update_Company
    @p_ledger_name        NVARCHAR(4),
    @p_company_code_old   NVARCHAR(4),
    @p_company_code_sap   NVARCHAR(4),
    @p_company_short_name NVARCHAR(3),
    @p_company_name       NVARCHAR(80)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @cur_old NVARCHAR(4), @cur_sap NVARCHAR(4);
    SELECT TOP (1) @cur_old = company_code_old, @cur_sap = company_code_sap
    FROM dbo.company
    WHERE ledger_name = @p_ledger_name AND is_delete = '0';

    IF @@ROWCOUNT = 0
        SELECT 404 AS status_code, N'ไม่พบข้อมูลบริษัท' AS msg;
    ELSE IF ISNULL(@p_company_code_old, '') <> ISNULL(@cur_old, '')
         AND EXISTS (SELECT 1 FROM dbo.company
                     WHERE company_code_old = @p_company_code_old AND ledger_name <> @p_ledger_name)
        SELECT 409 AS status_code, N'Company Code (Old) นี้มีอยู่แล้ว' AS msg;
    ELSE IF ISNULL(@p_company_code_sap, '') <> ISNULL(@cur_sap, '')
         AND EXISTS (SELECT 1 FROM dbo.company
                     WHERE company_code_sap = @p_company_code_sap AND ledger_name <> @p_ledger_name AND is_delete = '0')
        SELECT 409 AS status_code, N'Company Code (SAP) นี้มีอยู่แล้ว' AS msg;
    ELSE
    BEGIN
        UPDATE dbo.company
        SET company_code_old   = @p_company_code_old,
            company_code_sap   = @p_company_code_sap,
            company_short_name = @p_company_short_name,
            company_name       = @p_company_name
        WHERE ledger_name = @p_ledger_name AND is_delete = '0';

        SELECT 200 AS status_code, N'แก้ไขข้อมูลสำเร็จ' AS msg;
    END
END
GO
