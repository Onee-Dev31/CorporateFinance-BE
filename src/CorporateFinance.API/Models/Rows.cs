namespace CorporateFinance.API.Models;

// แถวที่ได้จาก Stored Procedure (snake_case → PascalCase อัตโนมัติ, MatchNamesWithUnderscores)

public class SpResult
{
    public int StatusCode { get; set; }
    public string Msg { get; set; } = "";
}

public class CompanyRow
{
    public string? LedgerName { get; set; }
    public string? CompanyCodeOld { get; set; }
    public string? CompanyCodeSap { get; set; }
    public string? CompanyShortName { get; set; }
    public string? CompanyName { get; set; }
}

public class DocTypeRow
{
    public string? DocTypeCode { get; set; }
    public string? DocTypeName { get; set; }
}

public class BankRow
{
    public string? BankCode { get; set; }
    public string? BankName { get; set; }
}

public class InstituteRow
{
    public string? InsCode { get; set; }
    public string? InsName { get; set; }
}

public class InstituteBranchRow
{
    public int InsBranchCode { get; set; }
    public string? InsBranchName { get; set; }
}

public class LoginRow
{
    public int UserId { get; set; }
    public string? Lob { get; set; }
    public string? Name { get; set; }
    public string? Lastname { get; set; }
    public string? Password { get; set; }
}

// view transaction_interest
public class InterestRow
{
    public int Id { get; set; }
    public int BondId { get; set; }
    public string? ComCodeOld { get; set; }
    public string? NoteNo { get; set; }
    public string? BenefitType { get; set; }
    public string? RecType { get; set; }
    public string? ChequeNo { get; set; }
    public string? ChequeDate { get; set; }
    public string? InsCode { get; set; }
    public string? InsBranch { get; set; }
    public string? TransactionDate { get; set; }
    public double BenefitAmt { get; set; }
}

// view transaction_adjust_int
public class AdjustIntRow
{
    public int Id { get; set; }
    public int BondId { get; set; }
    public string? NoteNo { get; set; }
    public string? DocTypeCode { get; set; }
    public string? DocTypeName { get; set; }
    public string? DocDate { get; set; }
    public string? InsCode { get; set; }
    public string? InsName { get; set; }
    public double Amount { get; set; }
    public string? Description { get; set; }
}

// view transaction_bond
public class BondRow
{
    public int Id { get; set; }
    public string? LedgerName { get; set; }
    public string? ComCodeOld { get; set; }
    public string? CompanyName { get; set; }
    public string? InsCode { get; set; }
    public string? InsName { get; set; }
    public int? InsTypeId { get; set; }
    public string? InsTypeName { get; set; }
    public string? InsBranchName { get; set; }
    public int? NoteTypeId { get; set; }
    public string? NoteTypeName { get; set; }
    public string? DocTypeCode { get; set; }
    public string? DocTypeName { get; set; }
    public string? NoteNo { get; set; }
    public int AgeOfNote { get; set; }
    public string? AgeType { get; set; }
    public string? PayDate { get; set; }
    public string? NoteDate { get; set; }
    public string? EndingDate { get; set; }
    public double IntRate { get; set; }
    public string? IntRateType { get; set; }
    public double? NoteAmt { get; set; }
    public double? NoteAmtPay { get; set; }
    public string? Status { get; set; }
    public string? Broker { get; set; }
    public string? BrokerName { get; set; }
    public string? Description { get; set; }
    public string? ExpDate { get; set; }
    public string? ExpReason { get; set; }
}

// sp_Get_Report_Transaction (view report_transaction + ยอดรับ/ปรับดอกเบี้ย)
public class ReportRow
{
    public int Id { get; set; }
    public string? LedgerName { get; set; }
    public string? ComCodeOld { get; set; }
    public string? CompanyName { get; set; }
    public string? InsCode { get; set; }
    public string? InsName { get; set; }
    public string? InsBranch { get; set; }
    public int? InsTypeId { get; set; }
    public string? DocTypeCode { get; set; }
    public string? DocTypeName { get; set; }
    public string? NoteNo { get; set; }
    public int? NoteTypeId { get; set; }
    public string? NoteTypeName { get; set; }
    public int AgeOfNote { get; set; }
    public string? AgeType { get; set; }
    public string? NoteDate { get; set; }       // dd/mm/yyyy
    public string? PayDate { get; set; }        // dd/mm/yyyy
    public string? EndingDate { get; set; }     // dd/mm/yyyy
    public string? StartDate { get; set; }      // yyyy-mm-dd
    public string? EndDate { get; set; }        // yyyy-mm-dd
    public string? ExDate { get; set; }         // yyyy-mm-dd
    public string? ExpDate { get; set; }        // dd/mm/yyyy
    public double IntRate { get; set; }
    public double NoteAmt { get; set; }
    public double NoteAmtPay { get; set; }
    public string? Status { get; set; }
    public string? StatusName { get; set; }
    public string? Description { get; set; }
    public string? ExpReason { get; set; }
    public string? FromExcRate { get; set; }
    public string? ToExcRate { get; set; }
    public double ExcRate { get; set; }
    public string? TransactionDate { get; set; }
    public double BenefitAmt { get; set; }
    public double MBenefitAmt { get; set; }
    public double AdjustInt { get; set; }
    public double MAdjustInt { get; set; }
    public string? RowType { get; set; }
}

public class SpIdResult : SpResult
{
    public int? Id { get; set; }
}

public class RoleRow
{
    public int RoleID { get; set; }
    public string? RoleCode { get; set; }
    public string? RoleName { get; set; }
    public string? Description { get; set; }
    public bool IsActive { get; set; }
    public DateTime CreatedDate { get; set; }
}

public class MenuRow
{
    public int MenuID { get; set; }
    public string? MenuCode { get; set; }
    public string? MenuName { get; set; }
    public string? MenuType { get; set; }
    public string? RoutePath { get; set; }
    public string? Icon { get; set; }
    public int? ParentMenuID { get; set; }
    public int SortOrder { get; set; }
    public bool OpenInNewTab { get; set; }
    public bool IsActive { get; set; }
    public DateTime CreatedDate { get; set; }
    public int MenuLevel { get; set; }
}

public class RolePermissionRow
{
    public int RoleID { get; set; }
    public int MenuID { get; set; }
    public string? MenuCode { get; set; }
    public string? MenuName { get; set; }
    public string? MenuType { get; set; }
    public string? RoutePath { get; set; }
    public string? Icon { get; set; }
    public int? ParentMenuID { get; set; }
    public int SortOrder { get; set; }
    public bool OpenInNewTab { get; set; }
    public bool IsActive { get; set; }
    public int MenuLevel { get; set; }
    public bool IsVisible { get; set; }
    public bool CanView { get; set; }
    public bool CanCreate { get; set; }
    public bool CanEdit { get; set; }
    public bool CanDelete { get; set; }
    public bool CanExport { get; set; }
}

public class UserListRow
{
    public int UserID { get; set; }
    public string? UserName { get; set; }
    public string? Name { get; set; }
    public string? Lastname { get; set; }
    public string? Lob { get; set; }
    public bool IsActive { get; set; }
    public int? RoleID { get; set; }
    public string? RoleCode { get; set; }
    public string? RoleName { get; set; }
}

public class UserPermissionRow
{
    public int UserID { get; set; }
    public int? RoleID { get; set; }
    public int MenuID { get; set; }
    public string? MenuCode { get; set; }
    public string? MenuName { get; set; }
    public string? MenuType { get; set; }
    public string? RoutePath { get; set; }
    public string? Icon { get; set; }
    public int? ParentMenuID { get; set; }
    public int SortOrder { get; set; }
    public bool OpenInNewTab { get; set; }
    public bool IsActive { get; set; }
    public int MenuLevel { get; set; }
    public bool IsOverride { get; set; }
    public bool IsVisible { get; set; }
    public bool CanView { get; set; }
    public bool CanCreate { get; set; }
    public bool CanEdit { get; set; }
    public bool CanDelete { get; set; }
    public bool CanExport { get; set; }
}
