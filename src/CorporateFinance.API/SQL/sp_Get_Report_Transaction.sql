-- =============================================
-- sp_Get_Report_Transaction : ข้อมูลตั๋วสำหรับรายงาน (GET api/bond/report_transection)
--   การคำนวณดอกเบี้ยรายเดือนทำต่อใน C# (Services/BondReportService.cs)
--
--   @p_mode       : 'A' = ส่ง date อย่างเดียว (ตั๋วที่ active ณ วันที่รายงาน + ยอดรับ/ปรับดอกเบี้ย)
--                   'B' = ส่ง date + to_date (ตั๋วที่ครบกำหนดในช่วง / ในวันนั้นถ้า to_date ว่าง)
--                   ''  = ไม่กรองตามวันที่
--   @p_date       : วันที่รายงาน yyyy-mm-dd
--   @p_to_date    : วันที่สิ้นสุด (mode B)
--   @p_first_date : วันที่ 1 ของเดือนที่รายงาน (mode A)
--   @p_type       : '1' / '3' / '4' / 'all' / '13', NULL = ไม่กรอง
--   @p_ordertype  : '1' = note_no, '2' = start_date, '3' = end_date, NULL = start_date
--   อื่น ๆ        : NULL = ไม่กรอง
--
--   row_type : 'C1' = ตั๋วตามเงื่อนไขวันที่
--              'C2' = ตั๋วที่ปิดแล้ว (status 2) แต่ยังมีดอกเบี้ยค้าง / มีรับ-ปรับดอกเบี้ยในเดือนนี้
--   วันที่คืนค่าเป็นข้อความ: *_date แบบ dd/mm/yyyy, start_date / end_date / ex_date แบบ yyyy-mm-dd
-- =============================================
CREATE OR ALTER PROCEDURE dbo.sp_Get_Report_Transaction
    @p_mode       NVARCHAR(1)  = '',
    @p_date       NVARCHAR(10) = NULL,
    @p_to_date    NVARCHAR(10) = NULL,
    @p_first_date NVARCHAR(10) = NULL,
    @p_lob        NVARCHAR(20) = NULL,
    @p_type       NVARCHAR(5)  = NULL,
    @p_ins        NVARCHAR(20) = NULL,
    @p_instype    NVARCHAR(5)  = NULL,
    @p_ordertype  NVARCHAR(5)  = NULL,
    @p_noteno     NVARCHAR(20) = NULL,
    @p_id         NVARCHAR(20) = NULL,
    @p_doc_type   NVARCHAR(20) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @d     DATE = TRY_CONVERT(DATE, NULLIF(@p_date, ''));
    DECLARE @to    DATE = TRY_CONVERT(DATE, NULLIF(@p_to_date, ''));
    DECLARE @first DATE = TRY_CONVERT(DATE, NULLIF(@p_first_date, ''));

    WITH b AS (
        -- ข้อมูลตั๋ว (เทียบเท่า view report_transaction เดิม)
        SELECT a.id,
               RTRIM(a.company_code)  AS com_code_old,
               RTRIM(co.ledger_name)  AS ledger_name,
               co.company_name,
               a.ins_code,
               c.ins_name,
               g.ins_type_id,
               a.ins_branch,
               a.note_type_id,
               h.note_type_name,
               a.note_no,
               a.doc_type_code,
               f.doc_type_name,
               a.age_of_note,
               RTRIM(a.age_type)      AS age_type,
               a.pay_date             AS d_pay,
               a.note_date            AS d_start,
               a.ending_date          AS d_end,
               a.exp_date             AS d_exp,
               a.int_rate,
               a.note_amt,
               a.note_amt_pay,
               RTRIM(a.from_exchange_rate) AS from_exc_rate,
               RTRIM(a.to_exchange_rate)   AS to_exc_rate,
               a.exchange_rate        AS exc_rate,
               RTRIM(a.status)        AS status,
               ISNULL(a.description, '') AS description,
               ISNULL(a.exp_reason, '')  AS exp_reason
        FROM dbo.bond AS a
        OUTER APPLY (SELECT TOP (1) x.ledger_name, x.company_name
                     FROM dbo.company AS x WHERE x.company_code_old = a.company_code
                     ORDER BY x.is_delete) AS co   -- ใช้บริษัทที่ยังไม่ถูกลบก่อน
        LEFT JOIN dbo.institute      AS c ON a.ins_code = c.ins_code
        LEFT JOIN dbo.institute_type AS g ON c.ins_type = g.ins_type_id
        LEFT JOIN dbo.doc_type       AS f ON a.doc_type_code = f.doc_type_code
        LEFT JOIN dbo.note_type      AS h ON a.note_type_id = h.note_type_id
        WHERE (@p_instype IS NULL
               OR (@p_instype = '4' AND g.ins_type_id = 4)
               OR (@p_instype <> '4' AND g.ins_type_id <> 4))
          AND (@p_type IS NULL
               OR (@p_type = '1' AND a.company_code = @p_lob AND a.note_type_id = 1
                   AND (@p_ins IS NULL OR a.ins_code = @p_ins))
               OR (@p_type = '3' AND ((a.ins_code = @p_lob AND a.note_type_id = 4 AND (@p_ins IS NULL OR a.company_code = @p_ins))
                                      OR (a.company_code = @p_lob AND a.note_type_id = 3 AND (@p_ins IS NULL OR a.ins_code = @p_ins))))
               OR (@p_type = '4' AND ((a.ins_code = @p_lob AND a.note_type_id = 3 AND (@p_ins IS NULL OR a.company_code = @p_ins))
                                      OR (a.company_code = @p_lob AND a.note_type_id = 4 AND (@p_ins IS NULL OR a.ins_code = @p_ins))))
               OR (@p_type = 'all' AND (a.company_code = @p_lob OR a.ins_code = @p_lob))
               OR (@p_type = '13'  AND a.company_code = @p_lob AND a.note_type_id IN (1, 3))
               OR @p_type NOT IN ('1', '3', '4', 'all', '13'))
          AND (@p_noteno   IS NULL OR a.note_no = @p_noteno)
          AND (@p_id       IS NULL OR a.id = TRY_CAST(@p_id AS INT))
          AND (@p_doc_type IS NULL OR a.doc_type_code = @p_doc_type)
    ),
    t AS (
        SELECT b.*,
               -- ยอดรับดอกเบี้ยสะสม / ในเดือน, ยอดปรับดอกเบี้ยสะสม / ในเดือน (เฉพาะ mode A)
               CASE WHEN @p_mode = 'A' THEN ISNULL((SELECT ROUND(SUM(i.benefit_amt), 2) FROM dbo.interest AS i
                    WHERE i.bond_id = b.id AND i.transaction_date BETWEEN b.d_start AND @d AND i.is_delete = '0'), 0)
                    ELSE 0 END AS benefit_amt,
               CASE WHEN @p_mode = 'A' THEN ISNULL((SELECT ROUND(SUM(i.benefit_amt), 2) FROM dbo.interest AS i
                    WHERE i.bond_id = b.id AND i.transaction_date BETWEEN @first AND @d AND i.is_delete = '0'), 0)
                    ELSE 0 END AS m_benefit_amt,
               CASE WHEN @p_mode = 'A' THEN ISNULL((SELECT ROUND(SUM(j.amount), 2) FROM dbo.adjust_int AS j
                    WHERE j.bond_id = b.id AND j.transaction_date BETWEEN b.d_start AND @d AND j.is_delete = '0'), 0)
                    ELSE 0 END AS adjust_int,
               CASE WHEN @p_mode = 'A' THEN ISNULL((SELECT ROUND(SUM(j.amount), 2) FROM dbo.adjust_int AS j
                    WHERE j.bond_id = b.id AND j.transaction_date BETWEEN @first AND @d AND j.is_delete = '0'), 0)
                    ELSE 0 END AS m_adjust_int,
               -- ดอกเบี้ยทั้งอายุตั๋ว
               ISNULL(ROUND(b.note_amt * (b.int_rate / 100)
                    * CASE WHEN b.d_exp IS NOT NULL AND b.d_end IS NULL
                           THEN DATEDIFF(DAY, b.d_start, b.d_exp)
                           ELSE DATEDIFF(DAY, b.d_start, b.d_end) END / 365, 2), 0) AS total_int,
               -- เงื่อนไขตามวันที่ (C1)
               CASE @p_mode
                   WHEN 'A' THEN
                       CASE WHEN (b.age_type = 'C' AND ((b.status = '0' AND @d >= b.d_start)
                                                        OR (b.status = '2' AND @d BETWEEN b.d_start AND EOMONTH(b.d_exp))))
                              OR (b.age_type <> 'C' AND ((b.status = '2' AND b.d_exp IS NOT NULL AND @d BETWEEN b.d_start AND EOMONTH(b.d_exp))
                                                         OR (b.status = '0' AND @d >= b.d_start)))
                            THEN 1 ELSE 0 END
                   WHEN 'B' THEN
                       CASE WHEN (@to IS NOT NULL AND b.d_end BETWEEN @d AND @to)
                              OR (@to IS NULL AND b.d_end = @d)
                            THEN 1 ELSE 0 END
                   ELSE 1
               END AS by_date_ok
        FROM b
    )
    SELECT t.id,
           t.ledger_name,
           t.com_code_old,
           t.company_name,
           t.ins_code,
           t.ins_name,
           t.ins_branch,
           t.ins_type_id,
           t.doc_type_code,
           t.doc_type_name,
           t.note_no,
           t.note_type_id,
           t.note_type_name,
           t.age_of_note,
           t.age_type,
           CONVERT(VARCHAR(10), t.d_start, 103) AS note_date,     -- dd/mm/yyyy
           CONVERT(VARCHAR(10), t.d_pay, 103)   AS pay_date,
           CONVERT(VARCHAR(10), t.d_end, 103)   AS ending_date,
           CONVERT(VARCHAR(10), t.d_start, 23)  AS start_date,    -- yyyy-mm-dd
           CONVERT(VARCHAR(10), t.d_end, 23)    AS end_date,
           CONVERT(VARCHAR(10), t.d_exp, 23)    AS ex_date,
           CONVERT(VARCHAR(10), t.d_exp, 103)   AS exp_date,
           t.int_rate,
           t.note_amt,
           t.note_amt_pay,
           t.status,
           CASE t.status WHEN '2' THEN 'SUCCESS' WHEN '1' THEN 'DELETE' ELSE 'ACTIVE' END AS status_name,
           t.description,
           t.exp_reason,
           t.from_exc_rate,
           t.to_exc_rate,
           t.exc_rate,
           t.benefit_amt,
           t.m_benefit_amt,
           t.adjust_int,
           t.m_adjust_int,
           CASE WHEN t.status IN ('0', '2') AND t.by_date_ok = 1 THEN 'C1' ELSE 'C2' END AS row_type
    FROM t
    WHERE
        -- C1
        (t.status IN ('0', '2') AND t.by_date_ok = 1)
        -- C2 (เฉพาะแถวที่ไม่อยู่ใน C1 แล้ว — Node เดิม UNION แล้ว GROUP BY id)
        OR (t.status = '2'
            AND @d >= t.d_start
            AND t.by_date_ok = 0
            AND (ROUND((t.total_int + t.adjust_int) - t.benefit_amt, 2) > 0 OR t.m_benefit_amt > 0 OR t.m_adjust_int > 0))
    ORDER BY
        CASE WHEN @p_type IN ('1', '3', 'all', '13') THEN t.ins_name
             WHEN @p_type = '4' THEN t.company_name END,
        t.status,
        CASE WHEN @p_ordertype = '1' THEN NULL
             WHEN @p_ordertype = '3' THEN t.d_end
             ELSE t.d_start END,
        t.note_no;
END
GO
