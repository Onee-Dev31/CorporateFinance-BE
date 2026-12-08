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
