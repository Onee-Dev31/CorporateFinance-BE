-- =============================================
-- sp_Get_Adjust_Int : รายการปรับดอกเบี้ย (GET api/adjust)
--   ทุก parameter : NULL = ไม่กรอง
-- =============================================
CREATE OR ALTER PROCEDURE dbo.sp_Get_Adjust_Int
    @p_lob     NVARCHAR(20) = NULL,
    @p_date    NVARCHAR(10) = NULL,
    @p_doctype NVARCHAR(20) = NULL,
    @p_noteno  NVARCHAR(20) = NULL,
    @p_bondid  NVARCHAR(20) = NULL,
    @p_ins     NVARCHAR(20) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SELECT a.id,
           a.bond_id,
           a.note_no,
           a.doc_type_code,
           e.doc_type_name,
           CONVERT(VARCHAR(10), a.transaction_date, 103) AS doc_date,   -- dd/mm/yyyy
           a.ins_code,
           c.ins_name,
           a.amount,
           a.description
    FROM dbo.adjust_int AS a
    LEFT JOIN dbo.institute AS c ON a.ins_code = c.ins_code
    LEFT JOIN dbo.doc_type  AS e ON a.doc_type_code = e.doc_type_code
    WHERE a.is_delete = '0'
      AND (@p_lob     IS NULL OR a.company_code = @p_lob)
      AND (@p_date    IS NULL OR CONVERT(VARCHAR(10), a.transaction_date, 23) LIKE @p_date + '%')
      AND (@p_doctype IS NULL OR a.doc_type_code = @p_doctype)
      AND (@p_noteno  IS NULL OR a.note_no = @p_noteno)
      AND (@p_bondid  IS NULL OR a.bond_id = TRY_CAST(@p_bondid AS INT))
      AND (@p_ins     IS NULL OR a.ins_code = @p_ins)
    ORDER BY a.transaction_date, a.id;
END
GO
