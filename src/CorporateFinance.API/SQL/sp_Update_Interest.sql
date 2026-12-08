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
