using System.Data;
using CorporateFinance.API.Data;
using CorporateFinance.API.Helpers;
using CorporateFinance.API.Models;
using CorporateFinance.API.Services;
using Dapper;
using Microsoft.AspNetCore.Mvc;

namespace CorporateFinance.API.Controllers;

// จัดการสิทธิ์ (M_ROLE)
[ApiController]
[Route("api/role")]
public class RoleController(IDbConnectionFactory db, PermissionService permissions) : ControllerBase
{
    // หน้าจัดการผู้ใช้ใช้รายการ role ด้วย (dropdown)
    [HttpGet]
    [MenuPermission(Perm.View, MenuCodes.RoleManagement, MenuCodes.UserManagement)]
    public async Task<IActionResult> List([FromQuery] bool? active)
    {
        using var conn = db.CreateConnection();
        var rows = await conn.QueryAsync<RoleRow>("sp_Get_Role",
            new { p_role_id = (int?)null, p_is_active = active },
            commandType: CommandType.StoredProcedure);
        return Ok(rows);
    }

    [HttpGet("{id:int}")]
    [MenuPermission(Perm.View, MenuCodes.RoleManagement, MenuCodes.UserManagement)]
    public async Task<IActionResult> Get(int id)
    {
        using var conn = db.CreateConnection();
        var row = await conn.QueryFirstOrDefaultAsync<RoleRow>("sp_Get_Role",
            new { p_role_id = id, p_is_active = (bool?)null },
            commandType: CommandType.StoredProcedure);
        return row is null ? NotFound(new { msg = "ไม่พบข้อมูลสิทธิ์" }) : Ok(row);
    }

    [HttpPost("create")]
    [MenuPermission(Perm.Create, MenuCodes.RoleManagement)]
    public async Task<IActionResult> Create([FromBody] ParamsBody<RoleParams> body)
    {
        var p = body.Params;
        if (string.IsNullOrWhiteSpace(p?.RoleCode) || string.IsNullOrWhiteSpace(p.RoleName))
            return BadRequest(new { msg = "กรุณาระบุรหัสและชื่อสิทธิ์" });

        using var conn = db.CreateConnection();
        var result = await conn.QuerySingleAsync<SpIdResult>("sp_Insert_Role",
            new { p_role_code = p.RoleCode, p_role_name = p.RoleName, p_description = p.Description, p_is_active = p.IsActive },
            commandType: CommandType.StoredProcedure);
        return StatusCode(result.StatusCode, new { msg = result.Msg, id = result.Id });
    }

    // Action = UPDATE (แก้ไข) / DELETE (ลบ พร้อมสิทธิ์เมนูของ role นั้น)
    [HttpPost("update")]
    public async Task<IActionResult> Update([FromBody] ParamsBody<RoleParams> body)
    {
        var p = body.Params;
        if (p?.RoleID is null || string.IsNullOrWhiteSpace(p.Action))
            return BadRequest(new { msg = "กรุณาระบุ Action และ RoleID" });
        if (await permissions.CheckAsync(User, PermissionService.ActionPerm(p.Action), MenuCodes.RoleManagement) is { } denied)
            return denied;

        using var conn = db.CreateConnection();
        var result = await conn.QuerySingleAsync<SpResult>("sp_Update_Role",
            new { p_action = p.Action, p_role_id = p.RoleID, p_role_code = p.RoleCode, p_role_name = p.RoleName, p_description = p.Description, p_is_active = p.IsActive },
            commandType: CommandType.StoredProcedure);
        return StatusCode(result.StatusCode, new { msg = result.Msg });
    }
}
