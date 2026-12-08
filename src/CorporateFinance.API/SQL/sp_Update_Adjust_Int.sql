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
