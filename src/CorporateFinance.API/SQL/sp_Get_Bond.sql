-- =============================================
-- sp_Get_Bond : รายการตั๋ว (GET api/bond)
--   @p_type    : '1' = ตั๋วกับสถาบันการเงิน, '3' / '4' = ตั๋วระหว่างบริษัท, NULL/อื่น ๆ = ไม่กรอง
--   @p_instype : '4' = ins_type_id 4, ค่าอื่น = ins_type_id <> 4, NULL = ไม่กรอง
--   parameter อื่น : NULL = ไม่กรอง
-- =============================================
CREATE OR ALTER PROCEDURE dbo.sp_Get_Bond
    @p_lob     NVARCHAR(20),
    @p_type    NVARCHAR(5)  = NULL,
    @p_id      NVARCHAR(20) = NULL,
    @p_noteno  NVARCHAR(20) = NULL,
    @p_doctype NVARCHAR(20) = NULL,
    @p_instype NVARCHAR(5)  = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SELECT a.id,
           RTRIM(b.ledger_name)   AS ledger_name,
           RTRIM(a.company_code)  AS com_code_old,
           b.company_name,
           c.ins_code,
           c.ins_name,
           e.ins_type_id,
           e.ins_type_name,
           a.ins_branch           AS ins_branch_name,
           a.note_type_id,
           nt.note_type_name,
           a.doc_type_code,
           g.doc_type_name,
           a.note_no,
           a.age_of_note,
           RTRIM(a.age_type)      AS age_type,
           CONVERT(VARCHAR(10), a.pay_date, 103)    AS pay_date,      -- dd/mm/yyyy
           CONVERT(VARCHAR(10), a.note_date, 103)   AS note_date,
           CONVERT(VARCHAR(10), a.ending_date, 103) AS ending_date,
           a.int_rate,
           RTRIM(a.int_rate_type) AS int_rate_type,
           a.note_amt,
           a.note_amt_pay,
           CASE RTRIM(a.status) WHEN '2' THEN 'COMPLETE' WHEN '1' THEN 'DELETE' ELSE 'PROCESS' END AS status,
           a.broker,
           h.ins_name             AS broker_name,
           a.description,
           CONVERT(VARCHAR(10), a.exp_date, 103)    AS exp_date,
           a.exp_reason
    FROM dbo.bond AS a
    OUTER APPLY (SELECT TOP (1) co.ledger_name, co.company_name
                 FROM dbo.company AS co WHERE co.company_code_old = a.company_code
                 ORDER BY co.is_delete) AS b   -- มีบริษัทรหัสซ้ำ (ที่ลบแล้ว) → ใช้บริษัทที่ยังไม่ถูกลบก่อน
    LEFT JOIN dbo.institute      AS c  ON a.ins_code = c.ins_code
    LEFT JOIN dbo.institute_type AS e  ON c.ins_type = e.ins_type_id
    LEFT JOIN dbo.note_type      AS nt ON a.note_type_id = nt.note_type_id
    LEFT JOIN dbo.doc_type       AS g  ON a.doc_type_code = g.doc_type_code
    LEFT JOIN dbo.institute      AS h  ON a.broker = h.ins_code
    WHERE a.status <> '1'
      AND (@p_type IS NULL
           OR (@p_type = '1' AND a.company_code = @p_lob AND a.note_type_id = 1)
           OR (@p_type = '3' AND ((a.ins_code = @p_lob AND a.note_type_id = 4) OR (a.company_code = @p_lob AND a.note_type_id = 3)))
           OR (@p_type = '4' AND ((a.ins_code = @p_lob AND a.note_type_id = 3) OR (a.company_code = @p_lob AND a.note_type_id = 4)))
           OR @p_type NOT IN ('1', '3', '4'))
      AND (@p_id      IS NULL OR a.id = TRY_CAST(@p_id AS INT))
      AND (@p_noteno  IS NULL OR a.note_no = @p_noteno)
      AND (@p_doctype IS NULL OR a.doc_type_code = @p_doctype)
      AND (@p_instype IS NULL
           OR (@p_instype = '4' AND e.ins_type_id = 4)
           OR (@p_instype <> '4' AND e.ins_type_id <> 4))
    ORDER BY b.company_name, status, a.note_date, a.doc_type_code, a.note_no;
END
GO
