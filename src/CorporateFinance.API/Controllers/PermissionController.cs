using System.Data;
using System.Text.Json;
using CorporateFinance.API.Data;
using CorporateFinance.API.Helpers;
using CorporateFinance.API.Models;
using CorporateFinance.API.Services;
using Dapper;
using Microsoft.AspNetCore.Mvc;

namespace CorporateFinance.API.Controllers;

// สิทธิ์ของ role ต่อเมนู (T_ROLE_PERMISSION)
[ApiController]
[Route("api/permission")]
public class PermissionController(IDbConnectionFactory db, PermissionService permissions) : ControllerBase
{
    // ทุกเมนูพร้อมสิทธิ์ของ role (เมนูที่ยังไม่ตั้งสิทธิ์ = false ทั้งหมด)
    [HttpGet]
    [MenuPermission(Perm.View, MenuCodes.RoleManagement)]
    public async Task<IActionResult> Get([FromQuery] int? roleId)
    {
        if (roleId is null)
            return BadRequest(new { msg = "กรุณาระบุ roleId" });

        using var conn = db.CreateConnection();
        var role = await conn.QueryFirstOrDefaultAsync<RoleRow>("sp_Get_Role",
            new { p_role_id = roleId, p_is_active = (bool?)null },
            commandType: CommandType.StoredProcedure);
        if (role is null)
            return NotFound(new { msg = "ไม่พบข้อมูลสิทธิ์" });

        var rows = await conn.QueryAsync<RolePermissionRow>("sp_Get_Role_Permission",
            new { p_role_id = roleId },
            commandType: CommandType.StoredProcedure);
        return Ok(rows);
    }

    // บันทึกสิทธิ์หลายเมนูพร้อมกัน : เมนูที่ส่งมา = เพิ่ม/แก้ไข, ไม่ได้ส่ง = คงค่าเดิม
    [HttpPost("save")]
    [MenuPermission(Perm.Edit, MenuCodes.RoleManagement)]
    public async Task<IActionResult> Save([FromBody] ParamsBody<PermissionSaveParams> body)
    {
        var p = body.Params;
        if (p?.RoleID is null || p.Permissions is null)
            return BadRequest(new { msg = "กรุณาระบุ RoleID และ Permissions" });

        using var conn = db.CreateConnection();
        var result = await conn.QuerySingleAsync<SpResult>("sp_Save_Role_Permission",
            new { p_role_id = p.RoleID, p_permissions = JsonSerializer.Serialize(p.Permissions) },
            commandType: CommandType.StoredProcedure);
        return StatusCode(result.StatusCode, new { msg = result.Msg });
    }

    // ทุกเมนูพร้อมสิทธิ์จริงของผู้ใช้ (IsOverride = ตั้งสิทธิ์เฉพาะคนไว้)
    [HttpGet("user")]
    [MenuPermission(Perm.View, MenuCodes.UserManagement)]
    public async Task<IActionResult> GetUser([FromQuery] int? userId)
    {
        if (userId is null)
            return BadRequest(new { msg = "กรุณาระบุ userId" });

        using var conn = db.CreateConnection();
        var user = await conn.QueryFirstOrDefaultAsync<UserListRow>("sp_Get_User_List",
            new { p_user_id = userId },
            commandType: CommandType.StoredProcedure);
        if (user is null)
            return NotFound(new { msg = "ไม่พบข้อมูลผู้ใช้" });

        var rows = await conn.QueryAsync<UserPermissionRow>("sp_Get_User_Permission",
            new { p_user_id = userId, p_only_granted = false },
            commandType: CommandType.StoredProcedure);
        return Ok(rows);
    }

    // Action = SAVE : ตั้งสิทธิ์เฉพาะคนของเมนูที่ส่งมา / RESET : กลับไปใช้สิทธิ์ของ role (Permissions = null → ทุกเมนู)
    [HttpPost("user/save")]
    [MenuPermission(Perm.Edit, MenuCodes.UserManagement)]
    public async Task<IActionResult> SaveUser([FromBody] ParamsBody<UserPermissionSaveParams> body)
    {
        var p = body.Params;
        var action = string.IsNullOrWhiteSpace(p?.Action) ? "SAVE" : p.Action;
        if (p?.UserID is null || (p.Permissions is null && !action.Equals("RESET", StringComparison.OrdinalIgnoreCase)))
            return BadRequest(new { msg = "กรุณาระบุ UserID และ Permissions" });

        using var conn = db.CreateConnection();
        var result = await conn.QuerySingleAsync<SpResult>("sp_Save_User_Permission",
            new
            {
                p_action = action,
                p_user_id = p.UserID,
                p_permissions = p.Permissions is null ? null : JsonSerializer.Serialize(p.Permissions)
            },
            commandType: CommandType.StoredProcedure);
        return StatusCode(result.StatusCode, new { msg = result.Msg });
    }

    // เมนูและสิทธิ์ของคนที่ login อยู่ (อ่าน user จาก cookie accessToken) : เฉพาะเมนูที่ใช้งานอยู่และมีสิทธิ์
    [HttpGet("me")]
    public async Task<IActionResult> Me()
    {
        var userId = PermissionService.GetUserId(User);
        if (userId is null)
            return Unauthorized(new { message = "Unauthenticated" });
        return Ok(await permissions.GetGrantedAsync(userId.Value));
    }
}
