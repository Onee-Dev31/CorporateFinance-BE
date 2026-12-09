using System.Data;
using CorporateFinance.API.Data;
using CorporateFinance.API.Helpers;
using CorporateFinance.API.Models;
using CorporateFinance.API.Services;
using Dapper;
using Microsoft.AspNetCore.Mvc;

namespace CorporateFinance.API.Controllers;

// จัดการเมนู (M_MENU) : รายการเรียงตาม tree (เมนูหลัก → เมนูย่อย ตาม SortOrder)
[ApiController]
[Route("api/menu")]
public class MenuController(IDbConnectionFactory db, PermissionService permissions) : ControllerBase
{
    [HttpGet]
    [MenuPermission(Perm.View, MenuCodes.MenuManagement)]
    public async Task<IActionResult> List([FromQuery] bool? active)
    {
        using var conn = db.CreateConnection();
        var rows = await conn.QueryAsync<MenuRow>("sp_Get_Menu",
            new { p_menu_id = (int?)null, p_is_active = active },
            commandType: CommandType.StoredProcedure);
        return Ok(rows);
    }

    [HttpGet("{id:int}")]
    [MenuPermission(Perm.View, MenuCodes.MenuManagement)]
    public async Task<IActionResult> Get(int id)
    {
        using var conn = db.CreateConnection();
        var row = await conn.QueryFirstOrDefaultAsync<MenuRow>("sp_Get_Menu",
            new { p_menu_id = id, p_is_active = (bool?)null },
            commandType: CommandType.StoredProcedure);
        return row is null ? NotFound(new { msg = "ไม่พบข้อมูลเมนู" }) : Ok(row);
    }

    [HttpPost("create")]
    [MenuPermission(Perm.Create, MenuCodes.MenuManagement)]
    public async Task<IActionResult> Create([FromBody] ParamsBody<MenuParams> body)
    {
        var p = body.Params;
        if (string.IsNullOrWhiteSpace(p?.MenuCode) || string.IsNullOrWhiteSpace(p.MenuName))
            return BadRequest(new { msg = "กรุณาระบุรหัสและชื่อเมนู" });

        using var conn = db.CreateConnection();
        var result = await conn.QuerySingleAsync<SpIdResult>("sp_Insert_Menu", ToSpParams(p),
            commandType: CommandType.StoredProcedure);
        return StatusCode(result.StatusCode, new { msg = result.Msg, id = result.Id });
    }

    // Action = UPDATE (แก้ไข) / DELETE (ลบ พร้อมสิทธิ์ของเมนูนั้น, ลบไม่ได้ถ้ายังมีเมนูย่อย)
    [HttpPost("update")]
    public async Task<IActionResult> Update([FromBody] ParamsBody<MenuParams> body)
    {
        var p = body.Params;
        if (p?.MenuID is null || string.IsNullOrWhiteSpace(p.Action))
            return BadRequest(new { msg = "กรุณาระบุ Action และ MenuID" });
        if (await permissions.CheckAsync(User, PermissionService.ActionPerm(p.Action), MenuCodes.MenuManagement) is { } denied)
            return denied;

        var dp = ToSpParams(p);
        dp.Add("p_action", p.Action);
        dp.Add("p_menu_id", p.MenuID);

        using var conn = db.CreateConnection();
        var result = await conn.QuerySingleAsync<SpResult>("sp_Update_Menu", dp,
            commandType: CommandType.StoredProcedure);
        return StatusCode(result.StatusCode, new { msg = result.Msg });
    }

    private static DynamicParameters ToSpParams(MenuParams p)
    {
        var dp = new DynamicParameters(new
        {
            p_menu_code = p.MenuCode,
            p_menu_name = p.MenuName,
            p_menu_type = p.MenuType,
            p_route_path = p.RoutePath,
            p_icon = p.Icon,
            p_parent_menu_id = p.ParentMenuID,
            p_sort_order = p.SortOrder,
            p_open_in_new_tab = p.OpenInNewTab,
            p_is_active = p.IsActive
        });
        return dp;
    }
}
