using System.Data;
using System.Security.Claims;
using CorporateFinance.API.Data;
using CorporateFinance.API.Models;
using Dapper;
using Microsoft.AspNetCore.Mvc;

namespace CorporateFinance.API.Services;

public enum Perm { View, Create, Edit, Delete, Export }

// รหัสเมนูของหน้าจัดการ (M_MENU.MenuCode)
public static class MenuCodes
{
    public const string RoleManagement = "ROLE_MANAGEMENT";
    public const string MenuManagement = "MENU_MANAGEMENT";
    public const string UserManagement = "USER_MANAGEMENT";
}

// ตรวจสิทธิ์ของผู้ใช้ที่ login อยู่ (user id จาก JWT ใน cookie accessToken)
public class PermissionService(IDbConnectionFactory db)
{
    public static int? GetUserId(ClaimsPrincipal user)
        => user.Identity?.IsAuthenticated == true && int.TryParse(user.FindFirstValue("id"), out var id) ? id : null;

    // Action ของ update : DELETE → สิทธิ์ลบ, อื่น ๆ → สิทธิ์แก้ไข
    public static Perm ActionPerm(string? action)
        => string.Equals(action, "DELETE", StringComparison.OrdinalIgnoreCase) ? Perm.Delete : Perm.Edit;

    // เมนูที่ผู้ใช้มีสิทธิ์ (ผู้ใช้ที่ถูกปิด → ว่าง)
    public async Task<IReadOnlyList<UserPermissionRow>> GetGrantedAsync(int userId)
    {
        using var conn = db.CreateConnection();
        var rows = await conn.QueryAsync<UserPermissionRow>("sp_Get_User_Permission",
            new { p_user_id = userId, p_only_granted = true },
            commandType: CommandType.StoredProcedure);
        return rows.ToList();
    }

    // null = ผ่าน, ไม่ผ่าน = 401 (ยังไม่ login) / 403 (ไม่มีสิทธิ์ perm ในเมนูใดเลยของ menuCodes)
    public async Task<IActionResult?> CheckAsync(ClaimsPrincipal user, Perm perm, params string[] menuCodes)
    {
        var userId = GetUserId(user);
        if (userId is null)
            return new UnauthorizedObjectResult(new { message = "Unauthenticated" });

        var granted = await GetGrantedAsync(userId.Value);
        var ok = granted.Any(r => menuCodes.Contains(r.MenuCode) && perm switch
        {
            Perm.View => r.CanView,
            Perm.Create => r.CanCreate,
            Perm.Edit => r.CanEdit,
            Perm.Delete => r.CanDelete,
            Perm.Export => r.CanExport,
            _ => false
        });
        return ok ? null : new ObjectResult(new { msg = "ไม่มีสิทธิ์ใช้งาน" }) { StatusCode = StatusCodes.Status403Forbidden };
    }
}
