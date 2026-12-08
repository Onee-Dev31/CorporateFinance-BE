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
