-- =============================================
-- sp_Insert_Company : เพิ่มบริษัท + เพิ่มใน institute (ins_type = 4) สำหรับตั๋วระหว่างบริษัท
--   คืนค่า status_code (200 / 409) + msg
-- =============================================
CREATE OR ALTER PROCEDURE dbo.sp_Insert_Company
    @p_ledger_name        NVARCHAR(4),
    @p_company_code_old   NVARCHAR(4),
    @p_company_code_sap   NVARCHAR(4),
    @p_company_short_name NVARCHAR(3),
    @p_company_name       NVARCHAR(80)
AS
BEGIN
    SET NOCOUNT ON;

    -- company_code_old / company_code_sap ห้ามซ้ำกับบริษัทอื่น (รวมที่ถูกลบแล้ว)
    IF EXISTS (SELECT 1 FROM dbo.company WHERE company_code_old = @p_company_code_old AND ledger_name <> @p_ledger_name)
    BEGIN
        SELECT 409 AS status_code, N'Company Code (Old) นี้มีอยู่แล้ว' AS msg;
        RETURN;
    END
    IF EXISTS (SELECT 1 FROM dbo.company WHERE company_code_sap = @p_company_code_sap AND ledger_name <> @p_ledger_name)
    BEGIN
        SELECT 409 AS status_code, N'Company Code (SAP) นี้มีอยู่แล้ว' AS msg;
        RETURN;
    END

    BEGIN TRY
        BEGIN TRANSACTION;

        INSERT INTO dbo.company
            (ledger_name, company_code_old, company_code_sap, company_short_name, company_name, is_delete)
        VALUES
            (@p_ledger_name, NULLIF(@p_company_code_old, ''), NULLIF(@p_company_code_sap, ''),
             @p_company_short_name, @p_company_name, '0');

        -- บริษัทในเครือต้องมีใน institute (ins_code = company_code_old, ins_type = 4)
        IF EXISTS (SELECT 1 FROM dbo.institute WHERE ins_code = @p_company_code_old)
            UPDATE dbo.institute SET is_delete = '0' WHERE ins_code = @p_company_code_old;
        ELSE
            INSERT INTO dbo.institute (ins_code, ins_name, ins_type, is_delete)
            VALUES (@p_company_code_old, @p_company_name, '4', '0');

        COMMIT TRANSACTION;
        SELECT 200 AS status_code, N'บันทึกข้อมูลสำเร็จ' AS msg;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        IF ERROR_NUMBER() IN (2601, 2627)   -- duplicate key
            SELECT 409 AS status_code, N'รหัสบริษัทนี้มีอยู่แล้ว' AS msg;
        ELSE
            THROW;
    END CATCH
END
GO
