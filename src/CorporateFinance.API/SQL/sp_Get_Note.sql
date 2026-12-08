-- =============================================
-- sp_Get_Note : รายการเลขที่ตั๋ว (GET api/bond/getnote)
--   @p_type : '1' / '3' / '4' / 'all' / '13', NULL/อื่น ๆ = ไม่กรอง
--   @p_date : วันที่รายงาน (yyyy-mm-dd) เอาเฉพาะตั๋วที่ยัง active ณ วันนั้น, NULL = ไม่กรอง
-- =============================================
CREATE OR ALTER PROCEDURE dbo.sp_Get_Note
    @p_lob  NVARCHAR(20) = NULL,
    @p_type NVARCHAR(5)  = NULL,
    @p_date NVARCHAR(10) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @d DATE = TRY_CONVERT(DATE, @p_date);

    SELECT a.note_no
    FROM dbo.bond AS a
    WHERE a.status <> '1'
      AND (@p_type IS NULL
           OR (@p_type = '1'   AND a.company_code = @p_lob AND a.note_type_id = 1)
           OR (@p_type = '3'   AND ((a.ins_code = @p_lob AND a.note_type_id = 4) OR (a.company_code = @p_lob AND a.note_type_id = 3)))
           OR (@p_type = '4'   AND ((a.ins_code = @p_lob AND a.note_type_id = 3) OR (a.company_code = @p_lob AND a.note_type_id = 4)))
           OR (@p_type = 'all' AND (a.company_code = @p_lob OR a.ins_code = @p_lob))
           OR (@p_type = '13'  AND a.company_code = @p_lob AND a.note_type_id IN (1, 3))
           OR @p_type NOT IN ('1', '3', '4', 'all', '13'))
      AND (@p_date IS NULL
           OR (a.age_type = 'C' AND ((a.status = '0' AND @d >= a.note_date)
                                     OR (a.status = '2' AND @d BETWEEN a.note_date AND EOMONTH(a.exp_date))))
           OR (a.age_type <> 'C' AND ((a.status = '2' AND a.exp_date IS NOT NULL AND @d BETWEEN a.note_date AND EOMONTH(a.exp_date))
                                      OR (a.status = '0' AND @d >= a.note_date))))
    GROUP BY a.note_no
    ORDER BY a.note_no;
END
GO
