-- =============================================
-- Corporate Finance : Stored Procedures ทั้งหมด (SQL Server)
-- วิธีใช้ : เลือก database ของระบบก่อน (หรือแก้บรรทัด USE ด้านล่าง) แล้วรันทั้งไฟล์
--          รันซ้ำได้ (CREATE OR ALTER) — ต้องใช้ SQL Server 2016 SP1 ขึ้นไป
-- ไฟล์นี้รวมจาก SQL/sp_*.sql — ถ้าแก้ SP ให้แก้ไฟล์ย่อยแล้วสร้างไฟล์นี้ใหม่
-- =============================================
-- USE [CorporateFinanceDB];
-- GO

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

-- =============================================
-- sp_Delete_Adjust_Int : ลบปรับดอกเบี้ย (soft delete)
-- =============================================
CREATE OR ALTER PROCEDURE dbo.sp_Delete_Adjust_Int
    @p_id NVARCHAR(20)
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE dbo.adjust_int SET is_delete = '1' WHERE id = TRY_CAST(@p_id AS INT);
END
GO

-- =============================================
-- sp_Delete_Bond : ลบตั๋ว (status = '1')  (POST api/bond/del)
-- =============================================
CREATE OR ALTER PROCEDURE dbo.sp_Delete_Bond
    @p_id      NVARCHAR(20),
    @p_user_id NVARCHAR(20)
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE dbo.bond
    SET status = '1', user_id = ISNULL(TRY_CAST(@p_user_id AS INT), 0), update_at = GETDATE()
    WHERE id = TRY_CAST(@p_id AS INT);
END
GO

-- =============================================
-- sp_Delete_Company : ลบบริษัท (soft delete)  คืนค่า status_code (200 / 404) + msg
-- =============================================
CREATE OR ALTER PROCEDURE dbo.sp_Delete_Company
    @p_ledger_name NVARCHAR(4)
AS
BEGIN
    SET NOCOUNT ON;

    IF NOT EXISTS (SELECT 1 FROM dbo.company WHERE ledger_name = @p_ledger_name)
        SELECT 404 AS status_code, N'ไม่พบข้อมูลบริษัท' AS msg;
    ELSE
    BEGIN
        UPDATE dbo.company SET is_delete = '1' WHERE ledger_name = @p_ledger_name;
        SELECT 200 AS status_code, N'ลบข้อมูลสำเร็จ' AS msg;
    END
END
GO

-- =============================================
-- sp_Delete_Interest : ลบรับ/จ่ายดอกเบี้ย (soft delete)
-- =============================================
CREATE OR ALTER PROCEDURE dbo.sp_Delete_Interest
    @p_id NVARCHAR(20)
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE dbo.interest SET is_delete = '1', update_at = GETDATE() WHERE id = TRY_CAST(@p_id AS INT);
END
GO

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

-- =============================================
-- sp_Get_Bank : ธนาคาร (master/bank)
-- =============================================
CREATE OR ALTER PROCEDURE dbo.sp_Get_Bank
AS
BEGIN
    SET NOCOUNT ON;
    SELECT bank_code, bank_name FROM dbo.bank WHERE is_delete = '0' ORDER BY bank_code;
END
GO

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

-- =============================================
-- sp_Get_Bond_Exp_Reason : เหตุผลการไถ่ถอนที่เคยบันทึก (GET api/bond/getexpreason)
-- =============================================
CREATE OR ALTER PROCEDURE dbo.sp_Get_Bond_Exp_Reason
AS
BEGIN
    SET NOCOUNT ON;
    SELECT exp_reason FROM dbo.bond GROUP BY exp_reason ORDER BY exp_reason;
END
GO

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

-- =============================================
-- sp_Get_Institute : สถาบันการเงิน (master/institute)
--   @p_type : NULL = ไม่กรอง, '1' = ins_type 1, '4' = ins_type 4, ค่าอื่น = ins_type <> 4
--   @p_id   : NULL = ไม่กรอง
-- =============================================
CREATE OR ALTER PROCEDURE dbo.sp_Get_Institute
    @p_type NVARCHAR(5)  = NULL,
    @p_id   NVARCHAR(20) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SELECT ins_code, ins_name
    FROM dbo.institute
    WHERE is_delete = '0'
      AND (@p_type IS NULL
           OR (@p_type = '1' AND ins_type = '1')
           OR (@p_type = '4' AND ins_type = '4')
           OR (@p_type NOT IN ('1', '4') AND ins_type <> '4'))
      AND (@p_id IS NULL OR ins_code = @p_id)
    ORDER BY ins_name;
END
GO

-- =============================================
-- sp_Get_Institute_Branch : สาขาสถาบันการเงิน (master/institute/branch)
--   @p_bank / @p_id : NULL = ไม่กรอง
-- =============================================
CREATE OR ALTER PROCEDURE dbo.sp_Get_Institute_Branch
    @p_bank NVARCHAR(20) = NULL,
    @p_id   NVARCHAR(20) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SELECT ins_branch_code, ins_branch_name
    FROM dbo.institute_branch
    WHERE (@p_bank IS NULL OR ins_code = @p_bank)
      AND (@p_id IS NULL OR ins_branch_code = TRY_CAST(@p_id AS INT))
      AND is_delete = '0'
    ORDER BY ins_code, ins_branch_name;
END
GO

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

-- =============================================
-- sp_Get_Interest_Branch : สาขาที่เคยบันทึกใน interest (GET api/bond/getbranch)
-- =============================================
CREATE OR ALTER PROCEDURE dbo.sp_Get_Interest_Branch
AS
BEGIN
    SET NOCOUNT ON;
    SELECT ins_branch FROM dbo.interest GROUP BY ins_branch ORDER BY ins_branch;
END
GO

-- =============================================
-- sp_Get_Interest_Cheque : เลขที่เช็คที่เคยบันทึกใน interest (GET api/bond/getcheque)
-- =============================================
CREATE OR ALTER PROCEDURE dbo.sp_Get_Interest_Cheque
AS
BEGIN
    SET NOCOUNT ON;
    SELECT cheque_no FROM dbo.interest GROUP BY cheque_no ORDER BY cheque_no;
END
GO

-- =============================================
-- sp_Get_Menu : รายการเมนู เรียงตามลำดับ tree (GET api/menu, GET api/menu/{id})
--   @p_menu_id   : NULL = ทั้งหมด
--   @p_is_active : NULL = ทั้งหมด
--   MenuLevel : 0 = เมนูหลัก, 1 = เมนูย่อย, ...
-- =============================================
CREATE OR ALTER PROCEDURE dbo.sp_Get_Menu
    @p_menu_id   INT = NULL,
    @p_is_active BIT = NULL
AS
BEGIN
    SET NOCOUNT ON;

    WITH tree AS (
        -- เมนูหลัก (รวมเมนูที่ ParentMenuID ชี้ไปเมนูที่ไม่มีอยู่)
        SELECT m.MenuID, 0 AS MenuLevel,
               CAST(RIGHT('0000000000' + CAST(m.SortOrder AS VARCHAR(10)), 10)
                    + RIGHT('0000000000' + CAST(m.MenuID AS VARCHAR(10)), 10) AS VARCHAR(2000)) AS SortPath
        FROM dbo.M_MENU AS m
        WHERE m.ParentMenuID IS NULL
           OR NOT EXISTS (SELECT 1 FROM dbo.M_MENU AS p WHERE p.MenuID = m.ParentMenuID)
        UNION ALL
        SELECT c.MenuID, t.MenuLevel + 1,
               CAST(t.SortPath + RIGHT('0000000000' + CAST(c.SortOrder AS VARCHAR(10)), 10)
                    + RIGHT('0000000000' + CAST(c.MenuID AS VARCHAR(10)), 10) AS VARCHAR(2000))
        FROM dbo.M_MENU AS c
        JOIN tree AS t ON c.ParentMenuID = t.MenuID
    )
    SELECT m.MenuID, m.MenuCode, m.MenuName, m.MenuType, m.RoutePath, m.Icon,
           m.ParentMenuID, m.SortOrder, m.OpenInNewTab, m.IsActive, m.CreatedDate,
           t.MenuLevel
    FROM tree AS t
    JOIN dbo.M_MENU AS m ON m.MenuID = t.MenuID
    WHERE (@p_menu_id IS NULL OR m.MenuID = @p_menu_id)
      AND (@p_is_active IS NULL OR m.IsActive = @p_is_active)
    ORDER BY t.SortPath
    OPTION (MAXRECURSION 100);
END
GO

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

-- =============================================
-- sp_Get_Role : รายการสิทธิ์ (GET api/role, GET api/role/{id})
--   @p_role_id   : NULL = ทั้งหมด
--   @p_is_active : NULL = ทั้งหมด
-- =============================================
CREATE OR ALTER PROCEDURE dbo.sp_Get_Role
    @p_role_id   INT = NULL,
    @p_is_active BIT = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SELECT RoleID, RoleCode, RoleName, Description, IsActive, CreatedDate
    FROM dbo.M_ROLE
    WHERE (@p_role_id IS NULL OR RoleID = @p_role_id)
      AND (@p_is_active IS NULL OR IsActive = @p_is_active)
    ORDER BY RoleID;
END
GO

-- =============================================
-- sp_Get_Role_Permission : สิทธิ์ของ role ต่อทุกเมนู เรียงตาม tree (GET api/permission)
--   เมนูที่ยังไม่เคยตั้งสิทธิ์ ได้ค่า 0 ทุกช่อง
-- =============================================
CREATE OR ALTER PROCEDURE dbo.sp_Get_Role_Permission
    @p_role_id INT
AS
BEGIN
    SET NOCOUNT ON;

    WITH tree AS (
        SELECT m.MenuID, 0 AS MenuLevel,
               CAST(RIGHT('0000000000' + CAST(m.SortOrder AS VARCHAR(10)), 10)
                    + RIGHT('0000000000' + CAST(m.MenuID AS VARCHAR(10)), 10) AS VARCHAR(2000)) AS SortPath
        FROM dbo.M_MENU AS m
        WHERE m.ParentMenuID IS NULL
           OR NOT EXISTS (SELECT 1 FROM dbo.M_MENU AS p WHERE p.MenuID = m.ParentMenuID)
        UNION ALL
        SELECT c.MenuID, t.MenuLevel + 1,
               CAST(t.SortPath + RIGHT('0000000000' + CAST(c.SortOrder AS VARCHAR(10)), 10)
                    + RIGHT('0000000000' + CAST(c.MenuID AS VARCHAR(10)), 10) AS VARCHAR(2000))
        FROM dbo.M_MENU AS c
        JOIN tree AS t ON c.ParentMenuID = t.MenuID
    )
    SELECT @p_role_id AS RoleID,
           m.MenuID, m.MenuCode, m.MenuName, m.MenuType, m.RoutePath, m.Icon,
           m.ParentMenuID, m.SortOrder, m.OpenInNewTab, m.IsActive, t.MenuLevel,
           ISNULL(rp.IsVisible, 0) AS IsVisible,
           ISNULL(rp.CanView, 0)   AS CanView,
           ISNULL(rp.CanCreate, 0) AS CanCreate,
           ISNULL(rp.CanEdit, 0)   AS CanEdit,
           ISNULL(rp.CanDelete, 0) AS CanDelete,
           ISNULL(rp.CanExport, 0) AS CanExport
    FROM tree AS t
    JOIN dbo.M_MENU AS m ON m.MenuID = t.MenuID
    LEFT JOIN dbo.T_ROLE_PERMISSION AS rp ON rp.MenuID = m.MenuID AND rp.RoleID = @p_role_id
    ORDER BY t.SortPath
    OPTION (MAXRECURSION 100);
END
GO

-- =============================================
-- sp_Get_User_List : ผู้ใช้ใน T_USER พร้อม role (GET api/user/list, GET api/user/auth)
--   @p_user_id : NULL = ทั้งหมด
-- =============================================
CREATE OR ALTER PROCEDURE dbo.sp_Get_User_List
    @p_user_id INT = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SELECT u.UserID,
           u.Username,
           u.DisplayName,
           u.Email,
           u.EmployeeCode,
           RTRIM(u.CompanyCode) AS Lob,
           u.IsActive,
           u.RoleID,
           r.RoleCode,
           r.RoleName,
           u.LastLoginDate
    FROM dbo.T_USER AS u
    LEFT JOIN dbo.M_ROLE AS r ON r.RoleID = u.RoleID
    WHERE (@p_user_id IS NULL OR u.UserID = @p_user_id)
    ORDER BY u.UserID;
END
GO

-- =============================================
-- sp_Get_User_Permission : สิทธิ์จริงของผู้ใช้ต่อทุกเมนู เรียงตาม tree
--   (GET api/permission/user, GET api/permission/me)
--   สิทธิ์จริง = T_USER_PERMISSION ถ้ามีแถวของเมนูนั้น (IsOverride = 1)
--               ไม่มี → T_ROLE_PERMISSION ของ role ผู้ใช้ (T_USER.RoleID, เฉพาะ role ที่ IsActive = 1)
--               ไม่มีทั้งคู่ → ไม่มีสิทธิ์
--   @p_only_granted : 1 = เฉพาะเมนูที่ใช้งานอยู่และมีสิทธิ์อย่างน้อย 1 ช่อง (ใช้สร้างเมนูของคนที่ login / ตรวจสิทธิ์)
--                     ผู้ใช้ที่ถูกปิด (T_USER.IsActive = 0) ได้ผลว่าง
-- =============================================
CREATE OR ALTER PROCEDURE dbo.sp_Get_User_Permission
    @p_user_id      INT,
    @p_only_granted BIT = 0
AS
BEGIN
    SET NOCOUNT ON;

    -- role ของผู้ใช้ (T_USER.RoleID) + ผู้ใช้ต้องยังใช้งานอยู่ (T_USER.IsActive = 1)
    DECLARE @role_id INT, @role_active BIT = 0, @user_ok BIT = 0;
    SELECT @role_id = u.RoleID, @role_active = ISNULL(r.IsActive, 0), @user_ok = u.IsActive
    FROM dbo.T_USER AS u
    LEFT JOIN dbo.M_ROLE AS r ON r.RoleID = u.RoleID
    WHERE u.UserID = @p_user_id;

    WITH tree AS (
        SELECT m.MenuID, 0 AS MenuLevel,
               CAST(RIGHT('0000000000' + CAST(m.SortOrder AS VARCHAR(10)), 10)
                    + RIGHT('0000000000' + CAST(m.MenuID AS VARCHAR(10)), 10) AS VARCHAR(2000)) AS SortPath
        FROM dbo.M_MENU AS m
        WHERE m.ParentMenuID IS NULL
           OR NOT EXISTS (SELECT 1 FROM dbo.M_MENU AS p WHERE p.MenuID = m.ParentMenuID)
        UNION ALL
        SELECT c.MenuID, t.MenuLevel + 1,
               CAST(t.SortPath + RIGHT('0000000000' + CAST(c.SortOrder AS VARCHAR(10)), 10)
                    + RIGHT('0000000000' + CAST(c.MenuID AS VARCHAR(10)), 10) AS VARCHAR(2000))
        FROM dbo.M_MENU AS c
        JOIN tree AS t ON c.ParentMenuID = t.MenuID
    ),
    p AS (
        SELECT m.MenuID, m.MenuCode, m.MenuName, m.MenuType, m.RoutePath, m.Icon,
               m.ParentMenuID, m.SortOrder, m.OpenInNewTab, m.IsActive, t.MenuLevel, t.SortPath,
               CAST(CASE WHEN up.ID IS NULL THEN 0 ELSE 1 END AS BIT) AS IsOverride,
               CAST(COALESCE(up.IsVisible, CASE WHEN @role_active = 1 THEN rp.IsVisible END, 0) AS BIT) AS IsVisible,
               CAST(COALESCE(up.CanView,   CASE WHEN @role_active = 1 THEN rp.CanView   END, 0) AS BIT) AS CanView,
               CAST(COALESCE(up.CanCreate, CASE WHEN @role_active = 1 THEN rp.CanCreate END, 0) AS BIT) AS CanCreate,
               CAST(COALESCE(up.CanEdit,   CASE WHEN @role_active = 1 THEN rp.CanEdit   END, 0) AS BIT) AS CanEdit,
               CAST(COALESCE(up.CanDelete, CASE WHEN @role_active = 1 THEN rp.CanDelete END, 0) AS BIT) AS CanDelete,
               CAST(COALESCE(up.CanExport, CASE WHEN @role_active = 1 THEN rp.CanExport END, 0) AS BIT) AS CanExport
        FROM tree AS t
        JOIN dbo.M_MENU AS m ON m.MenuID = t.MenuID
        LEFT JOIN dbo.T_USER_PERMISSION AS up ON up.UserID = @p_user_id AND up.MenuID = m.MenuID
        LEFT JOIN dbo.T_ROLE_PERMISSION AS rp ON rp.RoleID = @role_id AND rp.MenuID = m.MenuID
    )
    SELECT @p_user_id AS UserID, @role_id AS RoleID,
           p.MenuID, p.MenuCode, p.MenuName, p.MenuType, p.RoutePath, p.Icon,
           p.ParentMenuID, p.SortOrder, p.OpenInNewTab, p.IsActive, p.MenuLevel,
           p.IsOverride, p.IsVisible, p.CanView, p.CanCreate, p.CanEdit, p.CanDelete, p.CanExport
    FROM p
    WHERE ISNULL(@p_only_granted, 0) = 0
       OR (@user_ok = 1 AND p.IsActive = 1
           AND (p.IsVisible = 1 OR p.CanView = 1 OR p.CanCreate = 1 OR p.CanEdit = 1 OR p.CanDelete = 1 OR p.CanExport = 1))
    ORDER BY p.SortPath
    OPTION (MAXRECURSION 100);
END
GO

-- =============================================
-- sp_Insert_Adjust_Int : บันทึกปรับดอกเบี้ย (POST api/adjust/create)
--   note_type_id ไม่ได้ส่งมาจากหน้าจอ (Node เดิมไม่ได้ใส่) → ใส่ 0
-- =============================================
CREATE OR ALTER PROCEDURE dbo.sp_Insert_Adjust_Int
    @p_bond_id          NVARCHAR(20),
    @p_company_code     NVARCHAR(4),
    @p_ins_code         NVARCHAR(20),
    @p_transaction_date NVARCHAR(10),
    @p_doc_type_code    NVARCHAR(20),
    @p_note_no          NVARCHAR(20),
    @p_amount           NVARCHAR(20),
    @p_description      NVARCHAR(200),
    @p_user_id          NVARCHAR(20)
AS
BEGIN
    SET NOCOUNT ON;

    INSERT INTO dbo.adjust_int
        (bond_id, company_code, ins_code, transaction_date, note_type_id, doc_type_code, note_no, amount, description, user_id)
    VALUES
        (@p_bond_id, @p_company_code, @p_ins_code, @p_transaction_date, 0, @p_doc_type_code, @p_note_no,
         ISNULL(TRY_CAST(@p_amount AS DECIMAL(15, 2)), 0), @p_description, @p_user_id);
END
GO

-- =============================================
-- sp_Insert_Bond : บันทึกตั๋ว (POST api/bond/create)  คืนค่า id ที่สร้าง
--   ins_type_id : Node เดิมใส่ '' (= 0) → ใส่ 0, แก้ภายหลังผ่าน sp_Update_Bond
--   ตัวเลขที่ว่าง / แปลงไม่ได้ = 0 (เหมือน MySQL เดิม)
-- =============================================
CREATE OR ALTER PROCEDURE dbo.sp_Insert_Bond
    @p_company_code       NVARCHAR(4),
    @p_ins_code           NVARCHAR(20),
    @p_ins_branch         NVARCHAR(80),
    @p_note_type_id       NVARCHAR(5),
    @p_doc_type_code      NVARCHAR(20),
    @p_note_no            NVARCHAR(20),
    @p_age_of_note        NVARCHAR(10),
    @p_age_type           NVARCHAR(1),
    @p_days_of_note       NVARCHAR(10),
    @p_pay_date           NVARCHAR(10),
    @p_note_date          NVARCHAR(10),
    @p_ending_date        NVARCHAR(10),
    @p_int_rate           NVARCHAR(20),
    @p_note_amt           NVARCHAR(20),
    @p_note_amt_pay       NVARCHAR(20),
    @p_broker             NVARCHAR(20),
    @p_description        NVARCHAR(200),
    @p_from_exchange_rate NVARCHAR(4),
    @p_to_exchange_rate   NVARCHAR(4),
    @p_exchange_rate      NVARCHAR(20),
    @p_user_id            NVARCHAR(20)
AS
BEGIN
    SET NOCOUNT ON;

    INSERT INTO dbo.bond
        (company_code, ins_code, ins_type_id, ins_branch, note_type_id, doc_type_code, note_no, age_of_note, age_type,
         days_of_note, pay_date, note_date, ending_date, int_rate, int_rate_type, note_amt, note_amt_pay, status,
         broker, description, from_exchange_rate, to_exchange_rate, exchange_rate, user_id)
    VALUES
        (@p_company_code, @p_ins_code, 0, @p_ins_branch, ISNULL(TRY_CAST(@p_note_type_id AS INT), 0), @p_doc_type_code, @p_note_no,
         ISNULL(TRY_CAST(@p_age_of_note AS INT), 0), @p_age_type, ISNULL(TRY_CAST(@p_days_of_note AS INT), 0),
         @p_pay_date, @p_note_date, NULLIF(@p_ending_date, ''),
         ISNULL(TRY_CAST(@p_int_rate AS DECIMAL(7, 4)), 0), 'P',
         ISNULL(TRY_CAST(@p_note_amt AS DECIMAL(15, 2)), 0), ISNULL(TRY_CAST(@p_note_amt_pay AS DECIMAL(15, 2)), 0), '0',
         @p_broker, @p_description, ISNULL(@p_from_exchange_rate, ''), ISNULL(@p_to_exchange_rate, ''),
         ISNULL(TRY_CAST(@p_exchange_rate AS DECIMAL(7, 4)), 0), ISNULL(TRY_CAST(@p_user_id AS INT), 0));

    SELECT CAST(SCOPE_IDENTITY() AS BIGINT) AS id;
END
GO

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

-- =============================================
-- sp_Insert_Interest : บันทึกรับ/จ่ายดอกเบี้ย (POST api/interest/create)
-- =============================================
CREATE OR ALTER PROCEDURE dbo.sp_Insert_Interest
    @p_bond_id          NVARCHAR(20),
    @p_company_code     NVARCHAR(4),
    @p_rec_type         NVARCHAR(1),
    @p_ins_code         NVARCHAR(20),
    @p_ins_branch       NVARCHAR(80),
    @p_cheque_no        NVARCHAR(20),
    @p_cheque_date      NVARCHAR(10),
    @p_transaction_date NVARCHAR(10),
    @p_doc_type_code    NVARCHAR(20),
    @p_note_type        NVARCHAR(1),
    @p_note_no          NVARCHAR(20),
    @p_inttitue         NVARCHAR(20),
    @p_benefit_type     NVARCHAR(6),
    @p_benefit_amt      NVARCHAR(20),
    @p_description      NVARCHAR(200),
    @p_user_id          NVARCHAR(20)
AS
BEGIN
    SET NOCOUNT ON;

    INSERT INTO dbo.interest
        (bond_id, company_code, rec_type, ins_code, ins_branch, cheque_no, cheque_date, transaction_date,
         doc_type_code, note_type, note_no, inttitue, benefit_type, benefit_amt, description, user_id)
    VALUES
        (@p_bond_id, @p_company_code, @p_rec_type, @p_ins_code, @p_ins_branch, @p_cheque_no, NULLIF(@p_cheque_date, ''), @p_transaction_date,
         @p_doc_type_code, @p_note_type, @p_note_no, @p_inttitue, @p_benefit_type, ISNULL(TRY_CAST(@p_benefit_amt AS DECIMAL(15, 2)), 0), @p_description, @p_user_id);
END
GO

-- =============================================
-- sp_Insert_Menu : เพิ่มเมนู (POST api/menu/create)
--   @p_menu_type : ROUTE / GROUP / LINK (NULL = ROUTE)
--   คืนค่า status_code (200 / 400 / 409) + msg + id
-- =============================================
CREATE OR ALTER PROCEDURE dbo.sp_Insert_Menu
    @p_menu_code       NVARCHAR(50),
    @p_menu_name       NVARCHAR(100),
    @p_menu_type       NVARCHAR(20)  = NULL,
    @p_route_path      NVARCHAR(255) = NULL,
    @p_icon            NVARCHAR(50)  = NULL,
    @p_parent_menu_id  INT = NULL,
    @p_sort_order      INT = NULL,
    @p_open_in_new_tab BIT = NULL,
    @p_is_active       BIT = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SET @p_menu_type = UPPER(ISNULL(NULLIF(@p_menu_type, ''), N'ROUTE'));
    IF @p_menu_type NOT IN (N'ROUTE', N'GROUP', N'LINK')
    BEGIN
        SELECT 400 AS status_code, N'ประเภทเมนูต้องเป็น ROUTE, GROUP หรือ LINK' AS msg, CAST(NULL AS INT) AS id;
        RETURN;
    END

    -- RoutePath : ROUTE ต้องเป็น path ในระบบ (ขึ้นต้น /), LINK ต้องเป็น http(s):// (กัน javascript: ฯลฯ), GROUP ไม่ใช้
    SET @p_route_path = NULLIF(LTRIM(RTRIM(@p_route_path)), '');
    IF @p_menu_type = N'GROUP'
        SET @p_route_path = NULL;
    ELSE IF @p_route_path IS NOT NULL
         AND ((@p_menu_type = N'ROUTE' AND (LEFT(@p_route_path, 1) <> '/' OR LEFT(@p_route_path, 2) = '//'))
           OR (@p_menu_type = N'LINK' AND @p_route_path NOT LIKE 'http://%' AND @p_route_path NOT LIKE 'https://%'))
    BEGIN
        SELECT 400 AS status_code, N'RoutePath ไม่ถูกต้อง (ROUTE ต้องขึ้นต้นด้วย / , LINK ต้องขึ้นต้นด้วย http:// หรือ https://)' AS msg, CAST(NULL AS INT) AS id;
        RETURN;
    END
    IF @p_parent_menu_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.M_MENU WHERE MenuID = @p_parent_menu_id)
    BEGIN
        SELECT 400 AS status_code, N'ไม่พบเมนูหลัก' AS msg, CAST(NULL AS INT) AS id;
        RETURN;
    END
    IF EXISTS (SELECT 1 FROM dbo.M_MENU WHERE MenuCode = @p_menu_code)
    BEGIN
        SELECT 409 AS status_code, N'รหัสเมนูนี้มีอยู่แล้ว' AS msg, CAST(NULL AS INT) AS id;
        RETURN;
    END

    BEGIN TRY
        INSERT INTO dbo.M_MENU
            (MenuCode, MenuName, MenuType, RoutePath, Icon, ParentMenuID, SortOrder, OpenInNewTab, IsActive)
        VALUES
            (@p_menu_code, @p_menu_name, @p_menu_type, @p_route_path, NULLIF(@p_icon, ''),
             @p_parent_menu_id, ISNULL(@p_sort_order, 0), ISNULL(@p_open_in_new_tab, 0), ISNULL(@p_is_active, 1));

        SELECT 200 AS status_code, N'บันทึกข้อมูลสำเร็จ' AS msg, CAST(SCOPE_IDENTITY() AS INT) AS id;
    END TRY
    BEGIN CATCH
        IF ERROR_NUMBER() IN (2601, 2627)
            SELECT 409 AS status_code, N'รหัสเมนูนี้มีอยู่แล้ว' AS msg, CAST(NULL AS INT) AS id;
        ELSE
            THROW;
    END CATCH
END
GO

-- =============================================
-- sp_Insert_Role : เพิ่มสิทธิ์ (POST api/role/create)
--   คืนค่า status_code (200 / 409) + msg + id
-- =============================================
CREATE OR ALTER PROCEDURE dbo.sp_Insert_Role
    @p_role_code   NVARCHAR(50),
    @p_role_name   NVARCHAR(100),
    @p_description NVARCHAR(255) = NULL,
    @p_is_active   BIT = NULL
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (SELECT 1 FROM dbo.M_ROLE WHERE RoleCode = @p_role_code)
    BEGIN
        SELECT 409 AS status_code, N'รหัสสิทธิ์นี้มีอยู่แล้ว' AS msg, CAST(NULL AS INT) AS id;
        RETURN;
    END

    BEGIN TRY
        INSERT INTO dbo.M_ROLE (RoleCode, RoleName, Description, IsActive)
        VALUES (@p_role_code, @p_role_name, NULLIF(@p_description, ''), ISNULL(@p_is_active, 1));

        SELECT 200 AS status_code, N'บันทึกข้อมูลสำเร็จ' AS msg, CAST(SCOPE_IDENTITY() AS INT) AS id;
    END TRY
    BEGIN CATCH
        IF ERROR_NUMBER() IN (2601, 2627)   -- duplicate key
            SELECT 409 AS status_code, N'รหัสสิทธิ์นี้มีอยู่แล้ว' AS msg, CAST(NULL AS INT) AS id;
        ELSE
            THROW;
    END CATCH
END
GO

-- =============================================
-- sp_Insert_User : เพิ่มผู้ใช้ใน T_USER (POST api/user/create)
--   @p_username : AD username (ใช้ login SSO)
--   คืนค่า status_code (200 / 404 / 409) + msg + id (UserID ใหม่)
-- =============================================
CREATE OR ALTER PROCEDURE dbo.sp_Insert_User
    @p_username      NVARCHAR(100),
    @p_display_name  NVARCHAR(200),
    @p_email         NVARCHAR(255) = NULL,
    @p_employee_code NVARCHAR(50)  = NULL,
    @p_company_code  NVARCHAR(4),
    @p_role_id       INT,
    @p_create_by     NVARCHAR(100) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (SELECT 1 FROM dbo.T_USER WHERE Username = @p_username)
    BEGIN
        SELECT 409 AS status_code, N'Username นี้มีอยู่แล้ว' AS msg, CAST(NULL AS INT) AS id;
        RETURN;
    END
    IF NOT EXISTS (SELECT 1 FROM dbo.M_ROLE WHERE RoleID = @p_role_id)
    BEGIN
        SELECT 404 AS status_code, N'ไม่พบข้อมูลสิทธิ์' AS msg, CAST(NULL AS INT) AS id;
        RETURN;
    END

    BEGIN TRY
        INSERT INTO dbo.T_USER (Username, DisplayName, Email, EmployeeCode, CompanyCode, RoleID, IsActive, CreatedBy)
        VALUES (@p_username, @p_display_name, NULLIF(@p_email, ''), NULLIF(@p_employee_code, ''),
                @p_company_code, @p_role_id, 1, @p_create_by);

        SELECT 200 AS status_code, N'บันทึกข้อมูลสำเร็จ' AS msg, CAST(SCOPE_IDENTITY() AS INT) AS id;
    END TRY
    BEGIN CATCH
        IF ERROR_NUMBER() IN (2601, 2627)   -- UX_T_USER_Username
            SELECT 409 AS status_code, N'Username นี้มีอยู่แล้ว' AS msg, CAST(NULL AS INT) AS id;
        ELSE
            THROW;
    END CATCH
END
GO

-- =============================================
-- sp_Login_T_User : หลังผ่าน SSO แล้ว เช็คว่า user มีสิทธิ์เข้าระบบนี้ (POST api/auth/login)
--   @p_username : AD username ที่ได้จาก token ของ SSO
--   มีสิทธิ์ (T_USER.IsActive = 1) → 1 แถว + บันทึก LastLoginDate, ไม่มีสิทธิ์ → 0 แถว
-- =============================================
CREATE OR ALTER PROCEDURE dbo.sp_Login_T_User
    @p_username NVARCHAR(100)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @user_id INT = (SELECT UserID FROM dbo.T_USER WHERE Username = @p_username AND IsActive = 1);
    IF @user_id IS NULL
        RETURN;

    UPDATE dbo.T_USER SET LastLoginDate = SYSDATETIME() WHERE UserID = @user_id;

    SELECT u.UserID, u.Username, u.DisplayName, u.Email, u.EmployeeCode,
           RTRIM(u.CompanyCode) AS Lob, u.RoleID, r.RoleName
    FROM dbo.T_USER AS u
    LEFT JOIN dbo.M_ROLE AS r ON r.RoleID = u.RoleID
    WHERE u.UserID = @user_id;
END
GO

-- =============================================
-- sp_Save_Role_Permission : บันทึกสิทธิ์ของ role หลายเมนูพร้อมกัน (POST api/permission/save)
--   @p_permissions : JSON array [{ "MenuID":1, "IsVisible":true, "CanView":true, "CanCreate":false,
--                                  "CanEdit":false, "CanDelete":false, "CanExport":false }, ...]
--   เมนูที่ส่งมา = เพิ่ม/แก้ไข, เมนูที่ไม่ได้ส่งมา = คงค่าเดิม
--   ใช้ OPENJSON → database ต้องตั้ง compatibility level 130 ขึ้นไป
--   คืนค่า status_code (200 / 400 / 404) + msg
-- =============================================
CREATE OR ALTER PROCEDURE dbo.sp_Save_Role_Permission
    @p_role_id     INT,
    @p_permissions NVARCHAR(MAX)
AS
BEGIN
    SET NOCOUNT ON;

    IF NOT EXISTS (SELECT 1 FROM dbo.M_ROLE WHERE RoleID = @p_role_id)
    BEGIN
        SELECT 404 AS status_code, N'ไม่พบข้อมูลสิทธิ์' AS msg;
        RETURN;
    END
    IF ISJSON(@p_permissions) = 0
    BEGIN
        SELECT 400 AS status_code, N'รูปแบบข้อมูลสิทธิ์ไม่ถูกต้อง' AS msg;
        RETURN;
    END

    SELECT j.MenuID,
           ISNULL(j.IsVisible, 0) AS IsVisible,
           ISNULL(j.CanView, 0)   AS CanView,
           ISNULL(j.CanCreate, 0) AS CanCreate,
           ISNULL(j.CanEdit, 0)   AS CanEdit,
           ISNULL(j.CanDelete, 0) AS CanDelete,
           ISNULL(j.CanExport, 0) AS CanExport
    INTO #perm
    FROM OPENJSON(@p_permissions)
         WITH (MenuID    INT '$.MenuID',
               IsVisible BIT '$.IsVisible',
               CanView   BIT '$.CanView',
               CanCreate BIT '$.CanCreate',
               CanEdit   BIT '$.CanEdit',
               CanDelete BIT '$.CanDelete',
               CanExport BIT '$.CanExport') AS j;

    IF EXISTS (SELECT 1 FROM #perm AS p WHERE p.MenuID IS NULL
                   OR NOT EXISTS (SELECT 1 FROM dbo.M_MENU AS m WHERE m.MenuID = p.MenuID))
    BEGIN
        SELECT 400 AS status_code, N'ไม่พบข้อมูลเมนู' AS msg;
        RETURN;
    END
    IF EXISTS (SELECT 1 FROM #perm GROUP BY MenuID HAVING COUNT(*) > 1)
    BEGIN
        SELECT 400 AS status_code, N'ส่งเมนูซ้ำกัน' AS msg;
        RETURN;
    END

    BEGIN TRY
        BEGIN TRANSACTION;

        UPDATE rp
        SET IsVisible = p.IsVisible,
            CanView   = p.CanView,
            CanCreate = p.CanCreate,
            CanEdit   = p.CanEdit,
            CanDelete = p.CanDelete,
            CanExport = p.CanExport
        FROM dbo.T_ROLE_PERMISSION AS rp
        JOIN #perm AS p ON p.MenuID = rp.MenuID
        WHERE rp.RoleID = @p_role_id;

        INSERT INTO dbo.T_ROLE_PERMISSION (RoleID, MenuID, IsVisible, CanView, CanCreate, CanEdit, CanDelete, CanExport)
        SELECT @p_role_id, p.MenuID, p.IsVisible, p.CanView, p.CanCreate, p.CanEdit, p.CanDelete, p.CanExport
        FROM #perm AS p
        WHERE NOT EXISTS (SELECT 1 FROM dbo.T_ROLE_PERMISSION AS rp
                          WHERE rp.RoleID = @p_role_id AND rp.MenuID = p.MenuID);

        COMMIT TRANSACTION;
        SELECT 200 AS status_code, N'บันทึกข้อมูลสำเร็จ' AS msg;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END
GO

-- =============================================
-- sp_Save_User_Permission : สิทธิ์เฉพาะผู้ใช้ (POST api/permission/user/save)
--   @p_action      : 'SAVE'  = เพิ่ม/แก้สิทธิ์เฉพาะคนของเมนูที่ส่งมา (ใช้แทนสิทธิ์ของ role)
--                    'RESET' = ลบสิทธิ์เฉพาะคนของเมนูที่ส่งมา กลับไปใช้สิทธิ์ของ role
--                              (@p_permissions = NULL → ลบทุกเมนู)
--   @p_permissions : JSON array [{ "MenuID":1, "IsVisible":true, "CanView":true, ... }, ...]
--                    (RESET ใช้แค่ MenuID)
--   ใช้ OPENJSON → database ต้องตั้ง compatibility level 130 ขึ้นไป
--   คืนค่า status_code (200 / 400 / 404) + msg
-- =============================================
CREATE OR ALTER PROCEDURE dbo.sp_Save_User_Permission
    @p_action      NVARCHAR(10),
    @p_user_id     INT,
    @p_permissions NVARCHAR(MAX) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SET @p_action = UPPER(ISNULL(@p_action, ''));
    IF @p_action NOT IN (N'SAVE', N'RESET')
    BEGIN
        SELECT 400 AS status_code, N'ACTION ต้องเป็น SAVE หรือ RESET' AS msg;
        RETURN;
    END
    IF NOT EXISTS (SELECT 1 FROM dbo.T_USER WHERE UserID = @p_user_id)
    BEGIN
        SELECT 404 AS status_code, N'ไม่พบข้อมูลผู้ใช้' AS msg;
        RETURN;
    END

    IF @p_action = N'RESET' AND @p_permissions IS NULL
    BEGIN
        DELETE FROM dbo.T_USER_PERMISSION WHERE UserID = @p_user_id;
        SELECT 200 AS status_code, N'คืนค่าสิทธิ์ตาม role สำเร็จ' AS msg;
        RETURN;
    END

    IF ISJSON(@p_permissions) = 0
    BEGIN
        SELECT 400 AS status_code, N'รูปแบบข้อมูลสิทธิ์ไม่ถูกต้อง' AS msg;
        RETURN;
    END

    SELECT j.MenuID,
           ISNULL(j.IsVisible, 0) AS IsVisible,
           ISNULL(j.CanView, 0)   AS CanView,
           ISNULL(j.CanCreate, 0) AS CanCreate,
           ISNULL(j.CanEdit, 0)   AS CanEdit,
           ISNULL(j.CanDelete, 0) AS CanDelete,
           ISNULL(j.CanExport, 0) AS CanExport
    INTO #perm
    FROM OPENJSON(@p_permissions)
         WITH (MenuID    INT '$.MenuID',
               IsVisible BIT '$.IsVisible',
               CanView   BIT '$.CanView',
               CanCreate BIT '$.CanCreate',
               CanEdit   BIT '$.CanEdit',
               CanDelete BIT '$.CanDelete',
               CanExport BIT '$.CanExport') AS j;

    IF @p_action = N'RESET'
    BEGIN
        DELETE up
        FROM dbo.T_USER_PERMISSION AS up
        JOIN #perm AS p ON p.MenuID = up.MenuID
        WHERE up.UserID = @p_user_id;
        SELECT 200 AS status_code, N'คืนค่าสิทธิ์ตาม role สำเร็จ' AS msg;
        RETURN;
    END

    -- SAVE
    IF EXISTS (SELECT 1 FROM #perm AS p WHERE p.MenuID IS NULL
                   OR NOT EXISTS (SELECT 1 FROM dbo.M_MENU AS m WHERE m.MenuID = p.MenuID))
    BEGIN
        SELECT 400 AS status_code, N'ไม่พบข้อมูลเมนู' AS msg;
        RETURN;
    END
    IF EXISTS (SELECT 1 FROM #perm GROUP BY MenuID HAVING COUNT(*) > 1)
    BEGIN
        SELECT 400 AS status_code, N'ส่งเมนูซ้ำกัน' AS msg;
        RETURN;
    END

    BEGIN TRY
        BEGIN TRANSACTION;

        UPDATE up
        SET IsVisible = p.IsVisible,
            CanView   = p.CanView,
            CanCreate = p.CanCreate,
            CanEdit   = p.CanEdit,
            CanDelete = p.CanDelete,
            CanExport = p.CanExport
        FROM dbo.T_USER_PERMISSION AS up
        JOIN #perm AS p ON p.MenuID = up.MenuID
        WHERE up.UserID = @p_user_id;

        INSERT INTO dbo.T_USER_PERMISSION (UserID, MenuID, IsVisible, CanView, CanCreate, CanEdit, CanDelete, CanExport)
        SELECT @p_user_id, p.MenuID, p.IsVisible, p.CanView, p.CanCreate, p.CanEdit, p.CanDelete, p.CanExport
        FROM #perm AS p
        WHERE NOT EXISTS (SELECT 1 FROM dbo.T_USER_PERMISSION AS up
                          WHERE up.UserID = @p_user_id AND up.MenuID = p.MenuID);

        COMMIT TRANSACTION;
        SELECT 200 AS status_code, N'บันทึกข้อมูลสำเร็จ' AS msg;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END
GO

-- =============================================
-- sp_Save_User_Role : เปลี่ยน role ของผู้ใช้ (T_USER.RoleID) (POST api/user/role)
--   คืนค่า status_code (200 / 400 / 404) + msg
-- =============================================
CREATE OR ALTER PROCEDURE dbo.sp_Save_User_Role
    @p_user_id   INT,
    @p_role_id   INT,
    @p_action_by NVARCHAR(100) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    IF NOT EXISTS (SELECT 1 FROM dbo.T_USER WHERE UserID = @p_user_id)
    BEGIN
        SELECT 404 AS status_code, N'ไม่พบข้อมูลผู้ใช้' AS msg;
        RETURN;
    END
    IF NOT EXISTS (SELECT 1 FROM dbo.M_ROLE WHERE RoleID = @p_role_id)
    BEGIN
        SELECT 400 AS status_code, N'ไม่พบข้อมูลสิทธิ์' AS msg;
        RETURN;
    END

    UPDATE dbo.T_USER
    SET RoleID = @p_role_id, ModifiedBy = @p_action_by, ModifiedDate = SYSDATETIME()
    WHERE UserID = @p_user_id;

    SELECT 200 AS status_code, N'บันทึกข้อมูลสำเร็จ' AS msg;
END
GO

-- =============================================
-- sp_Update_Adjust_Int : แก้ไขปรับดอกเบี้ย (POST api/adjust/update)
-- =============================================
CREATE OR ALTER PROCEDURE dbo.sp_Update_Adjust_Int
    @p_id               NVARCHAR(20),
    @p_company_code     NVARCHAR(4),
    @p_ins_code         NVARCHAR(20),
    @p_transaction_date NVARCHAR(10),
    @p_doc_type_code    NVARCHAR(20),
    @p_note_no          NVARCHAR(20),
    @p_amount           NVARCHAR(20),
    @p_description      NVARCHAR(200)
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE dbo.adjust_int
    SET company_code     = @p_company_code,
        ins_code         = @p_ins_code,
        transaction_date = @p_transaction_date,
        doc_type_code    = @p_doc_type_code,
        note_no          = @p_note_no,
        amount           = ISNULL(TRY_CAST(@p_amount AS DECIMAL(15, 2)), 0),
        description      = @p_description,
        user_id          = 1
    WHERE id = TRY_CAST(@p_id AS INT);
END
GO

-- =============================================
-- sp_Update_Bond : แก้ไขตั๋ว (POST api/bond/update)
--   หมายเหตุ: Node เดิมอัปเดตคอลัมน์ ins_branch_code ซึ่งไม่มีในตาราง bond → ใช้ ins_branch
-- =============================================
CREATE OR ALTER PROCEDURE dbo.sp_Update_Bond
    @p_id            NVARCHAR(20),
    @p_ins_code      NVARCHAR(20),
    @p_ins_type_id   NVARCHAR(5),
    @p_ins_branch    NVARCHAR(80),
    @p_doc_type_code NVARCHAR(20),
    @p_note_no       NVARCHAR(20),
    @p_age_of_note   NVARCHAR(10),
    @p_age_type      NVARCHAR(1),
    @p_note_date     NVARCHAR(10),
    @p_ending_date   NVARCHAR(10),
    @p_int_rate      NVARCHAR(20),
    @p_note_amt      NVARCHAR(20),
    @p_note_amt_pay  NVARCHAR(20),
    @p_status        NVARCHAR(1),
    @p_broker        NVARCHAR(20),
    @p_description   NVARCHAR(200)
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE dbo.bond
    SET ins_code      = @p_ins_code,
        ins_type_id   = TRY_CAST(@p_ins_type_id AS INT),
        ins_branch    = @p_ins_branch,
        doc_type_code = @p_doc_type_code,
        note_no       = @p_note_no,
        age_of_note   = ISNULL(TRY_CAST(@p_age_of_note AS INT), 0),
        age_type      = @p_age_type,
        note_date     = @p_note_date,
        ending_date   = NULLIF(@p_ending_date, ''),
        int_rate      = ISNULL(TRY_CAST(@p_int_rate AS DECIMAL(7, 4)), 0),
        note_amt      = ISNULL(TRY_CAST(@p_note_amt AS DECIMAL(15, 2)), 0),
        note_amt_pay  = ISNULL(TRY_CAST(@p_note_amt_pay AS DECIMAL(15, 2)), 0),
        status        = @p_status,
        broker        = @p_broker,
        description   = @p_description,
        update_at     = GETDATE()
    WHERE id = TRY_CAST(@p_id AS INT);
END
GO

-- =============================================
-- sp_Update_Bond_Exp : ไถ่ถอน/สิ้นสุดตั๋ว (POST api/bond/update/exp)
--   @p_exp_date / @p_exp_reason ค่าว่าง = NULL
-- =============================================
CREATE OR ALTER PROCEDURE dbo.sp_Update_Bond_Exp
    @p_id         NVARCHAR(20),
    @p_exp_date   NVARCHAR(10),
    @p_exp_reason NVARCHAR(200),
    @p_status     NVARCHAR(1)
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE dbo.bond
    SET exp_date   = NULLIF(@p_exp_date, ''),
        exp_reason = NULLIF(@p_exp_reason, ''),
        status     = @p_status,
        user_id    = 1,
        update_at  = GETDATE()
    WHERE id = TRY_CAST(@p_id AS INT);
END
GO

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

-- =============================================
-- sp_Update_Interest : แก้ไขรับ/จ่ายดอกเบี้ย (POST api/interest/update)
-- =============================================
CREATE OR ALTER PROCEDURE dbo.sp_Update_Interest
    @p_id               NVARCHAR(20),
    @p_rec_type         NVARCHAR(1),
    @p_ins_code         NVARCHAR(20),
    @p_ins_branch       NVARCHAR(80),
    @p_note_no          NVARCHAR(20),
    @p_cheque_no        NVARCHAR(20),
    @p_cheque_date      NVARCHAR(10),
    @p_transaction_date NVARCHAR(10),
    @p_doc_type_code    NVARCHAR(20),
    @p_benefit_type     NVARCHAR(6),
    @p_benefit_amt      NVARCHAR(20),
    @p_description      NVARCHAR(200)
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE dbo.interest
    SET rec_type         = @p_rec_type,
        ins_code         = @p_ins_code,
        ins_branch       = @p_ins_branch,
        note_no          = @p_note_no,
        cheque_no        = @p_cheque_no,
        cheque_date      = NULLIF(@p_cheque_date, ''),
        transaction_date = @p_transaction_date,
        doc_type_code    = @p_doc_type_code,
        benefit_type     = @p_benefit_type,
        benefit_amt      = ISNULL(TRY_CAST(@p_benefit_amt AS DECIMAL(15, 2)), 0),
        description      = @p_description,
        update_at        = GETDATE()
    WHERE id = TRY_CAST(@p_id AS INT);
END
GO

-- =============================================
-- sp_Update_Menu : แก้ไข / ลบเมนู (POST api/menu/update)
--   @p_action : 'UPDATE' = แก้ไข (เมนูหลักต้องมีอยู่ และต้องไม่ใช่ตัวเอง / เมนูย่อยของตัวเอง กัน tree วน)
--               'DELETE' = ลบเมนูพร้อมสิทธิ์ของเมนูนั้น (ทั้ง role และ user) (ลบไม่ได้ถ้ายังมีเมนูย่อย)
--   คืนค่า status_code (200 / 400 / 404 / 409) + msg
-- =============================================
DROP PROCEDURE IF EXISTS dbo.sp_Delete_Menu;   -- รวมเข้ามาใน SP นี้แล้ว
GO
CREATE OR ALTER PROCEDURE dbo.sp_Update_Menu
    @p_action          NVARCHAR(10),
    @p_menu_id         INT,
    @p_menu_code       NVARCHAR(50)  = NULL,
    @p_menu_name       NVARCHAR(100) = NULL,
    @p_menu_type       NVARCHAR(20)  = NULL,
    @p_route_path      NVARCHAR(255) = NULL,
    @p_icon            NVARCHAR(50)  = NULL,
    @p_parent_menu_id  INT = NULL,
    @p_sort_order      INT = NULL,
    @p_open_in_new_tab BIT = NULL,
    @p_is_active       BIT = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SET @p_action = UPPER(ISNULL(@p_action, ''));
    IF @p_action NOT IN (N'UPDATE', N'DELETE')
    BEGIN
        SELECT 400 AS status_code, N'ACTION ต้องเป็น UPDATE หรือ DELETE' AS msg;
        RETURN;
    END
    IF NOT EXISTS (SELECT 1 FROM dbo.M_MENU WHERE MenuID = @p_menu_id)
    BEGIN
        SELECT 404 AS status_code, N'ไม่พบข้อมูลเมนู' AS msg;
        RETURN;
    END

    IF @p_action = N'DELETE'
    BEGIN
        IF EXISTS (SELECT 1 FROM dbo.M_MENU WHERE ParentMenuID = @p_menu_id)
        BEGIN
            SELECT 409 AS status_code, N'เมนูนี้ยังมีเมนูย่อย ต้องลบหรือย้ายเมนูย่อยก่อน' AS msg;
            RETURN;
        END

        BEGIN TRY
            BEGIN TRANSACTION;
            DELETE FROM dbo.T_ROLE_PERMISSION WHERE MenuID = @p_menu_id;
            DELETE FROM dbo.T_USER_PERMISSION WHERE MenuID = @p_menu_id;
            DELETE FROM dbo.M_MENU WHERE MenuID = @p_menu_id;
            COMMIT TRANSACTION;
            SELECT 200 AS status_code, N'ลบข้อมูลสำเร็จ' AS msg;
        END TRY
        BEGIN CATCH
            IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
            THROW;
        END CATCH
        RETURN;
    END

    -- UPDATE
    IF NULLIF(@p_menu_code, '') IS NULL OR NULLIF(@p_menu_name, '') IS NULL
    BEGIN
        SELECT 400 AS status_code, N'กรุณาระบุรหัสและชื่อเมนู' AS msg;
        RETURN;
    END

    SET @p_menu_type = UPPER(ISNULL(NULLIF(@p_menu_type, ''), N'ROUTE'));
    IF @p_menu_type NOT IN (N'ROUTE', N'GROUP', N'LINK')
    BEGIN
        SELECT 400 AS status_code, N'ประเภทเมนูต้องเป็น ROUTE, GROUP หรือ LINK' AS msg;
        RETURN;
    END

    -- RoutePath : ROUTE ต้องเป็น path ในระบบ (ขึ้นต้น /), LINK ต้องเป็น http(s):// (กัน javascript: ฯลฯ), GROUP ไม่ใช้
    SET @p_route_path = NULLIF(LTRIM(RTRIM(@p_route_path)), '');
    IF @p_menu_type = N'GROUP'
        SET @p_route_path = NULL;
    ELSE IF @p_route_path IS NOT NULL
         AND ((@p_menu_type = N'ROUTE' AND (LEFT(@p_route_path, 1) <> '/' OR LEFT(@p_route_path, 2) = '//'))
           OR (@p_menu_type = N'LINK' AND @p_route_path NOT LIKE 'http://%' AND @p_route_path NOT LIKE 'https://%'))
    BEGIN
        SELECT 400 AS status_code, N'RoutePath ไม่ถูกต้อง (ROUTE ต้องขึ้นต้นด้วย / , LINK ต้องขึ้นต้นด้วย http:// หรือ https://)' AS msg;
        RETURN;
    END

    IF @p_parent_menu_id IS NOT NULL
    BEGIN
        IF NOT EXISTS (SELECT 1 FROM dbo.M_MENU WHERE MenuID = @p_parent_menu_id)
        BEGIN
            SELECT 400 AS status_code, N'ไม่พบเมนูหลัก' AS msg;
            RETURN;
        END

        -- เมนูนี้และเมนูย่อยทุกชั้น
        ;WITH sub AS (
            SELECT MenuID FROM dbo.M_MENU WHERE MenuID = @p_menu_id
            UNION ALL
            SELECT c.MenuID FROM dbo.M_MENU AS c JOIN sub AS s ON c.ParentMenuID = s.MenuID
        )
        SELECT MenuID INTO #sub FROM sub OPTION (MAXRECURSION 100);

        IF EXISTS (SELECT 1 FROM #sub WHERE MenuID = @p_parent_menu_id)
        BEGIN
            SELECT 400 AS status_code, N'เลือกเมนูหลักเป็นตัวเองหรือเมนูย่อยของตัวเองไม่ได้' AS msg;
            RETURN;
        END
    END

    IF EXISTS (SELECT 1 FROM dbo.M_MENU WHERE MenuCode = @p_menu_code AND MenuID <> @p_menu_id)
    BEGIN
        SELECT 409 AS status_code, N'รหัสเมนูนี้มีอยู่แล้ว' AS msg;
        RETURN;
    END

    BEGIN TRY
        UPDATE dbo.M_MENU
        SET MenuCode     = @p_menu_code,
            MenuName     = @p_menu_name,
            MenuType     = @p_menu_type,
            RoutePath    = @p_route_path,
            Icon         = NULLIF(@p_icon, ''),
            ParentMenuID = @p_parent_menu_id,
            SortOrder    = ISNULL(@p_sort_order, SortOrder),
            OpenInNewTab = ISNULL(@p_open_in_new_tab, OpenInNewTab),
            IsActive     = ISNULL(@p_is_active, IsActive)
        WHERE MenuID = @p_menu_id;

        SELECT 200 AS status_code, N'แก้ไขข้อมูลสำเร็จ' AS msg;
    END TRY
    BEGIN CATCH
        IF ERROR_NUMBER() IN (2601, 2627)
            SELECT 409 AS status_code, N'รหัสเมนูนี้มีอยู่แล้ว' AS msg;
        ELSE
            THROW;
    END CATCH
END
GO

-- =============================================
-- sp_Update_Role : แก้ไข / ลบสิทธิ์ (POST api/role/update)
--   @p_action : 'UPDATE' = แก้ไข, 'DELETE' = ลบ role พร้อมสิทธิ์เมนูของ role นั้น
--               (ลบไม่ได้ถ้ายังมี user ใช้ role นี้อยู่ใน T_USER)
--   คืนค่า status_code (200 / 400 / 404 / 409) + msg
-- =============================================
DROP PROCEDURE IF EXISTS dbo.sp_Delete_Role;   -- รวมเข้ามาใน SP นี้แล้ว
GO
CREATE OR ALTER PROCEDURE dbo.sp_Update_Role
    @p_action      NVARCHAR(10),
    @p_role_id     INT,
    @p_role_code   NVARCHAR(50)  = NULL,
    @p_role_name   NVARCHAR(100) = NULL,
    @p_description NVARCHAR(255) = NULL,
    @p_is_active   BIT = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SET @p_action = UPPER(ISNULL(@p_action, ''));
    IF @p_action NOT IN (N'UPDATE', N'DELETE')
    BEGIN
        SELECT 400 AS status_code, N'ACTION ต้องเป็น UPDATE หรือ DELETE' AS msg;
        RETURN;
    END
    IF NOT EXISTS (SELECT 1 FROM dbo.M_ROLE WHERE RoleID = @p_role_id)
    BEGIN
        SELECT 404 AS status_code, N'ไม่พบข้อมูลสิทธิ์' AS msg;
        RETURN;
    END

    IF @p_action = N'DELETE'
    BEGIN
        IF EXISTS (SELECT 1 FROM dbo.T_USER WHERE RoleID = @p_role_id)
        BEGIN
            SELECT 409 AS status_code, N'มีผู้ใช้ที่ใช้สิทธิ์นี้อยู่ ต้องเปลี่ยนสิทธิ์ของผู้ใช้ก่อน' AS msg;
            RETURN;
        END

        BEGIN TRY
            BEGIN TRANSACTION;
            DELETE FROM dbo.T_ROLE_PERMISSION WHERE RoleID = @p_role_id;
            DELETE FROM dbo.M_ROLE WHERE RoleID = @p_role_id;
            COMMIT TRANSACTION;
            SELECT 200 AS status_code, N'ลบข้อมูลสำเร็จ' AS msg;
        END TRY
        BEGIN CATCH
            IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
            THROW;
        END CATCH
        RETURN;
    END

    -- UPDATE
    IF NULLIF(@p_role_code, '') IS NULL OR NULLIF(@p_role_name, '') IS NULL
    BEGIN
        SELECT 400 AS status_code, N'กรุณาระบุรหัสและชื่อสิทธิ์' AS msg;
        RETURN;
    END
    IF EXISTS (SELECT 1 FROM dbo.M_ROLE WHERE RoleCode = @p_role_code AND RoleID <> @p_role_id)
    BEGIN
        SELECT 409 AS status_code, N'รหัสสิทธิ์นี้มีอยู่แล้ว' AS msg;
        RETURN;
    END

    BEGIN TRY
        UPDATE dbo.M_ROLE
        SET RoleCode    = @p_role_code,
            RoleName    = @p_role_name,
            Description = NULLIF(@p_description, ''),
            IsActive    = ISNULL(@p_is_active, IsActive)
        WHERE RoleID = @p_role_id;

        SELECT 200 AS status_code, N'แก้ไขข้อมูลสำเร็จ' AS msg;
    END TRY
    BEGIN CATCH
        IF ERROR_NUMBER() IN (2601, 2627)
            SELECT 409 AS status_code, N'รหัสสิทธิ์นี้มีอยู่แล้ว' AS msg;
        ELSE
            THROW;
    END CATCH
END
GO

-- =============================================
-- sp_Update_User : แก้ไขผู้ใช้ใน T_USER (POST api/user/update)
--   @p_action : UPDATE = แก้ Username / ชื่อที่แสดง / อีเมล / รหัสพนักงาน / LOB
--               ACTIVE = เปิด/ปิดใช้งาน (@p_is_active 1 = ใช้งาน, 0 = ปิด)
--   (เปลี่ยน role ใช้ api/user/role)
--   คืนค่า status_code (200 / 400 / 404 / 409) + msg
-- =============================================
CREATE OR ALTER PROCEDURE dbo.sp_Update_User
    @p_action        NVARCHAR(10),
    @p_user_id       INT,
    @p_username      NVARCHAR(100) = NULL,
    @p_display_name  NVARCHAR(200) = NULL,
    @p_email         NVARCHAR(255) = NULL,
    @p_employee_code NVARCHAR(50)  = NULL,
    @p_company_code  NVARCHAR(4)   = NULL,
    @p_is_active     BIT = NULL,
    @p_modify_by     NVARCHAR(100) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    IF NOT EXISTS (SELECT 1 FROM dbo.T_USER WHERE UserID = @p_user_id)
    BEGIN
        SELECT 404 AS status_code, N'ไม่พบข้อมูลผู้ใช้' AS msg;
        RETURN;
    END

    IF @p_action = 'UPDATE'
    BEGIN
        IF EXISTS (SELECT 1 FROM dbo.T_USER WHERE Username = @p_username AND UserID <> @p_user_id)
        BEGIN
            SELECT 409 AS status_code, N'Username นี้มีอยู่แล้ว' AS msg;
            RETURN;
        END

        UPDATE dbo.T_USER
        SET Username     = @p_username,
            DisplayName  = @p_display_name,
            Email        = NULLIF(@p_email, ''),
            EmployeeCode = NULLIF(@p_employee_code, ''),
            CompanyCode  = @p_company_code,
            ModifiedBy   = @p_modify_by,
            ModifiedDate = SYSDATETIME()
        WHERE UserID = @p_user_id;
        SELECT 200 AS status_code, N'แก้ไขข้อมูลสำเร็จ' AS msg;
    END
    ELSE IF @p_action = 'ACTIVE' AND @p_is_active IS NOT NULL
    BEGIN
        UPDATE dbo.T_USER
        SET IsActive = @p_is_active, ModifiedBy = @p_modify_by, ModifiedDate = SYSDATETIME()
        WHERE UserID = @p_user_id;
        SELECT 200 AS status_code,
               CASE WHEN @p_is_active = 1 THEN N'เปิดใช้งานผู้ใช้สำเร็จ' ELSE N'ปิดใช้งานผู้ใช้สำเร็จ' END AS msg;
    END
    ELSE
        SELECT 400 AS status_code, N'Action ไม่ถูกต้อง' AS msg;
END
GO

