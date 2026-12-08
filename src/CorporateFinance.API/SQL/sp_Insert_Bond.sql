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
