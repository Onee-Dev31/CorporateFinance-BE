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
