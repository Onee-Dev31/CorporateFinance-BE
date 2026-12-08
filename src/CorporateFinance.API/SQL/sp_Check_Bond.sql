-- =============================================
-- sp_Check_Bond : ตรวจเลขที่ตั๋วซ้ำ (GET api/bond/chkbond)
-- =============================================
CREATE OR ALTER PROCEDURE dbo.sp_Check_Bond
    @p_noteno NVARCHAR(20)
AS
BEGIN
    SET NOCOUNT ON;

    SELECT a.note_no, a.doc_type_code, f.doc_type_name
    FROM dbo.bond AS a
    LEFT JOIN dbo.doc_type AS f ON a.doc_type_code = f.doc_type_code
    WHERE a.status <> '1' AND a.note_no = @p_noteno;
END
GO
