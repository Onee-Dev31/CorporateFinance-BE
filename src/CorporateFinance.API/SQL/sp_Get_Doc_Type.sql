-- =============================================
-- sp_Get_Doc_Type : ประเภทเอกสาร (master/doctype)
-- =============================================
CREATE OR ALTER PROCEDURE dbo.sp_Get_Doc_Type
AS
BEGIN
    SET NOCOUNT ON;
    SELECT doc_type_code, doc_type_name FROM dbo.doc_type WHERE is_delete = '0' ORDER BY doc_type_code;
END
GO
