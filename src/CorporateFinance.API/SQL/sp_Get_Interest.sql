-- =============================================
-- sp_Get_Interest : รายการรับ/จ่ายดอกเบี้ย (GET api/interest)
--   ทุก parameter : NULL = ไม่กรอง
--   @p_date : ขึ้นต้นด้วยค่านี้ เช่น '2023-01' / '2023-01-31'
-- =============================================
CREATE OR ALTER PROCEDURE dbo.sp_Get_Interest
    @p_lob     NVARCHAR(20) = NULL,
    @p_date    NVARCHAR(10) = NULL,
    @p_inttype NVARCHAR(6)  = NULL,
    @p_noteno  NVARCHAR(20) = NULL,
    @p_bondid  NVARCHAR(20) = NULL,
    @p_ins     NVARCHAR(20) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SELECT a.id,
           a.bond_id,
           RTRIM(a.company_code)                     AS com_code_old,
           a.note_no,
           RTRIM(a.benefit_type)                     AS benefit_type,
           RTRIM(a.rec_type)                         AS rec_type,
           a.cheque_no,
           CONVERT(VARCHAR(10), a.cheque_date, 103)      AS cheque_date,       -- dd/mm/yyyy
           a.ins_code,
           a.ins_branch,
           CONVERT(VARCHAR(10), a.transaction_date, 103) AS transaction_date,  -- dd/mm/yyyy
           a.benefit_amt
    FROM dbo.interest AS a
    WHERE a.is_delete = '0'
      AND (@p_lob     IS NULL OR a.company_code = @p_lob)
      AND (@p_date    IS NULL OR CONVERT(VARCHAR(10), a.transaction_date, 23) LIKE @p_date + '%')
      AND (@p_inttype IS NULL OR a.benefit_type = @p_inttype)
      AND (@p_noteno  IS NULL OR a.note_no = @p_noteno)
      AND (@p_bondid  IS NULL OR a.bond_id = TRY_CAST(@p_bondid AS INT))
      AND (@p_ins     IS NULL OR a.ins_code = @p_ins)
    ORDER BY a.transaction_date, a.id;
END
GO
