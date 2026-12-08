-- =============================================
-- sp_Get_Company : รายการบริษัท (master/company, master/lob, master/company/list)
--   @p_ledger_name : NULL / '' = ทั้งหมด
-- =============================================
CREATE OR ALTER PROCEDURE dbo.sp_Get_Company
    @p_ledger_name NVARCHAR(4) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SELECT RTRIM(ledger_name)        AS ledger_name,
           RTRIM(company_code_old)   AS company_code_old,
           RTRIM(company_code_sap)   AS company_code_sap,
           RTRIM(company_short_name) AS company_short_name,
           company_name
    FROM dbo.company
    WHERE is_delete = '0'
      AND (ISNULL(@p_ledger_name, '') = '' OR ledger_name = @p_ledger_name)
    ORDER BY company_name;
END
GO
