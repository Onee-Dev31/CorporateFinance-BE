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
