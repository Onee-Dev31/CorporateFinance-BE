namespace CorporateFinance.API.Models;

// หน้าเว็บส่ง body แบบ { "params": { ... } } (ตาม API เดิม)
public class ParamsBody<T> where T : class
{
    public T? Params { get; set; }
}

// ค่าใน body เก็บเป็น string ทั้งหมด แล้วส่งต่อให้ Stored Procedure (MySQL แปลงชนิดเอง เหมือน Node เดิม)

public class LoginRequest
{
    public string? User { get; set; }
    public string? Pass { get; set; }
}

public class CompanyParams
{
    public string? LedgerName { get; set; }
    public string? CompanyCodeOld { get; set; }
    public string? CompanyCodeSap { get; set; }
    public string? CompanyShortName { get; set; }
    public string? CompanyName { get; set; }
}

public class BondParams
{
    public string? Id { get; set; }
    public string? Lob { get; set; }
    public string? Ins { get; set; }
    public string? InsType { get; set; }
    public string? Branch { get; set; }
    public string? MType { get; set; }
    public string? DocType { get; set; }
    public string? NoteNo { get; set; }
    public string? Times { get; set; }
    public string? AgeType { get; set; }
    public string? BuyDate { get; set; }
    public string? CreateDate { get; set; }
    public string? EndDate { get; set; }
    public string? IntRate { get; set; }
    public string? NoteAmt { get; set; }
    public string? NoteAmtPay { get; set; }
    public string? Status { get; set; }
    public string? Broker { get; set; }
    public string? Description { get; set; }
    public string? FromExRate { get; set; }
    public string? ToExRate { get; set; }
    public string? Rate { get; set; }
    public string? UserId { get; set; }
    // update/exp
    public string? Date { get; set; }
    public string? Reason { get; set; }
}

public class InterestParams
{
    public string? Id { get; set; }
    public string? BondId { get; set; }
    public string? Lob { get; set; }
    public string? RecType { get; set; }
    public string? InsCode { get; set; }
    public string? InsBranch { get; set; }
    public string? NoteNo { get; set; }
    public string? NoteType { get; set; }
    public string? ChequeNo { get; set; }
    public string? ChequeDate { get; set; }
    public string? TransactionDate { get; set; }
    public string? DocType { get; set; }
    public string? Inttitue { get; set; }
    public string? BenefitType { get; set; }
    public string? BenefitAmt { get; set; }
    public string? Description { get; set; }
    public string? UserId { get; set; }
}

public class AdjustIntParams
{
    public string? Id { get; set; }
    public string? BondId { get; set; }
    public string? Lob { get; set; }
    public string? InsCode { get; set; }
    public string? ReportDate { get; set; }
    public string? DocType { get; set; }
    public string? NoteNo { get; set; }
    public string? Amount { get; set; }
    public string? Description { get; set; }
    public string? UserId { get; set; }
}

// ----- สิทธิ์ / เมนู (ตารางใหม่ M_ROLE, M_MENU, T_ROLE_PERMISSION) : ชื่อ field ตามคอลัมน์ -----

public class RoleParams
{
    public string? Action { get; set; }   // update : UPDATE / DELETE
    public int? RoleID { get; set; }
    public string? RoleCode { get; set; }
    public string? RoleName { get; set; }
    public string? Description { get; set; }
    public bool? IsActive { get; set; }
}

public class MenuParams
{
    public string? Action { get; set; }   // update : UPDATE / DELETE
    public int? MenuID { get; set; }
    public string? MenuCode { get; set; }
    public string? MenuName { get; set; }
    public string? MenuType { get; set; }
    public string? RoutePath { get; set; }
    public string? Icon { get; set; }
    public int? ParentMenuID { get; set; }
    public int? SortOrder { get; set; }
    public bool? OpenInNewTab { get; set; }
    public bool? IsActive { get; set; }
}

public class PermissionItem
{
    public int MenuID { get; set; }
    public bool IsVisible { get; set; }
    public bool CanView { get; set; }
    public bool CanCreate { get; set; }
    public bool CanEdit { get; set; }
    public bool CanDelete { get; set; }
    public bool CanExport { get; set; }
}

public class PermissionSaveParams
{
    public int? RoleID { get; set; }
    public List<PermissionItem>? Permissions { get; set; }
}

public class UserRoleParams
{
    public int? UserID { get; set; }
    public int? RoleID { get; set; }
}

// เพิ่ม/แก้ไขผู้ใช้ใน T_USER (api/user/create, api/user/update)
public class UserParams
{
    public string? Action { get; set; }        // update : UPDATE / ACTIVE
    public int? UserID { get; set; }
    public string? Username { get; set; }      // AD username (ใช้ login SSO)
    public string? DisplayName { get; set; }
    public string? Email { get; set; }
    public string? EmployeeCode { get; set; }
    public string? Lob { get; set; }           // T_USER.CompanyCode
    public int? RoleID { get; set; }           // create (ต้องระบุ)
    public bool? IsActive { get; set; }        // ACTIVE
}

public class UserPermissionSaveParams
{
    public string? Action { get; set; }   // SAVE (ค่าเริ่มต้น) / RESET
    public int? UserID { get; set; }
    public List<PermissionItem>? Permissions { get; set; }   // RESET + null = ทุกเมนู
}
