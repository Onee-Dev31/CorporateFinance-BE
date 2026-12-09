using System.Data;
using CorporateFinance.API.Data;
using CorporateFinance.API.Helpers;
using CorporateFinance.API.Models;
using CorporateFinance.API.Services;
using Dapper;
using Microsoft.AspNetCore.Mvc;

namespace CorporateFinance.API.Controllers;

// ผู้ใช้กับ role (T_USER_ROLE)
[ApiController]
[Route("api/user")]
public class UserRoleController(IDbConnectionFactory db) : ControllerBase
{
    [HttpGet("list")]
    [MenuPermission(Perm.View, MenuCodes.UserManagement)]
    public async Task<IActionResult> List()
    {
        using var conn = db.CreateConnection();
        var rows = await conn.QueryAsync<UserListRow>("sp_Get_User_List",
            new { p_user_id = (int?)null },
            commandType: CommandType.StoredProcedure);
        return Ok(rows);
    }

    // กำหนด role ให้ผู้ใช้ (RoleID = null → เอา role ออก)
    [HttpPost("role")]
    [MenuPermission(Perm.Edit, MenuCodes.UserManagement)]
    public async Task<IActionResult> SaveRole([FromBody] ParamsBody<UserRoleParams> body)
    {
        var p = body.Params;
        if (p?.UserID is null)
            return BadRequest(new { msg = "กรุณาระบุ UserID" });

        using var conn = db.CreateConnection();
        var result = await conn.QuerySingleAsync<SpResult>("sp_Save_User_Role",
            new { p_user_id = p.UserID, p_role_id = p.RoleID },
            commandType: CommandType.StoredProcedure);
        return StatusCode(result.StatusCode, new { msg = result.Msg });
    }
}
