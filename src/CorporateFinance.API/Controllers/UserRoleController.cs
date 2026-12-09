using System.Data;
using CorporateFinance.API.Data;
using CorporateFinance.API.Helpers;
using CorporateFinance.API.Models;
using CorporateFinance.API.Services;
using Dapper;
using Microsoft.AspNetCore.Mvc;

namespace CorporateFinance.API.Controllers;

// จัดการผู้ใช้ใน T_USER (Username = AD username ที่ใช้ login SSO) + role (T_USER.RoleID)
[ApiController]
[Route("api/user")]
public class UserRoleController(IDbConnectionFactory db, PermissionService permissions) : ControllerBase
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

    // เปลี่ยน role ของผู้ใช้
    [HttpPost("role")]
    [MenuPermission(Perm.Edit, MenuCodes.UserManagement)]
    public async Task<IActionResult> SaveRole([FromBody] ParamsBody<UserRoleParams> body)
    {
        var p = body.Params;
        if (p?.UserID is null || p.RoleID is null)
            return BadRequest(new { msg = "กรุณาระบุ UserID และ RoleID" });

        using var conn = db.CreateConnection();
        var result = await conn.QuerySingleAsync<SpResult>("sp_Save_User_Role",
            new { p_user_id = p.UserID, p_role_id = p.RoleID, p_action_by = ActorName() },
            commandType: CommandType.StoredProcedure);
        return StatusCode(result.StatusCode, new { msg = result.Msg });
    }

    // เพิ่มผู้ใช้ : Username (AD), ชื่อที่แสดง, LOB, role (+ อีเมล, รหัสพนักงาน)
    [HttpPost("create")]
    [MenuPermission(Perm.Create, MenuCodes.UserManagement)]
    public async Task<IActionResult> Create([FromBody] ParamsBody<UserParams> body)
    {
        var p = body.Params;
        if (p is null || p.RoleID is null)
            return BadRequest(new { msg = "กรุณากรอกข้อมูลให้ครบ" });
        if (InvalidProfile(p) is { } bad)
            return BadRequest(new { msg = bad });

        using var conn = db.CreateConnection();
        var result = await conn.QuerySingleAsync<SpIdResult>("sp_Insert_User",
            new
            {
                p_username = p.Username!.Trim(),
                p_display_name = p.DisplayName!.Trim(),
                p_email = p.Email?.Trim(),
                p_employee_code = p.EmployeeCode?.Trim(),
                p_company_code = p.Lob!.Trim(),
                p_role_id = p.RoleID,
                p_create_by = ActorName()
            },
            commandType: CommandType.StoredProcedure);
        return StatusCode(result.StatusCode, new { msg = result.Msg, id = result.Id });
    }

    // Action = UPDATE (Username / ชื่อที่แสดง / อีเมล / รหัสพนักงาน / LOB) / ACTIVE (เปิด-ปิดใช้งาน) : ต้องมีสิทธิ์แก้ไข
    [HttpPost("update")]
    public async Task<IActionResult> Update([FromBody] ParamsBody<UserParams> body)
    {
        var p = body.Params;
        var action = p?.Action?.Trim().ToUpperInvariant();
        if (p?.UserID is null || action is not ("UPDATE" or "ACTIVE"))
            return BadRequest(new { msg = "กรุณาระบุ Action และ UserID" });
        if (await permissions.CheckAsync(User, Perm.Edit, MenuCodes.UserManagement) is { } denied)
            return denied;

        switch (action)
        {
            case "UPDATE" when InvalidProfile(p) is { } bad:
                return BadRequest(new { msg = bad });
            case "ACTIVE" when p.IsActive is null:
                return BadRequest(new { msg = "กรุณาระบุสถานะ" });
            case "ACTIVE" when p.IsActive == false && PermissionService.GetUserId(User) == p.UserID:
                return BadRequest(new { msg = "ปิดใช้งานบัญชีของตัวเองไม่ได้" });
        }

        using var conn = db.CreateConnection();
        var result = await conn.QuerySingleAsync<SpResult>("sp_Update_User",
            new
            {
                p_action = action,
                p_user_id = p.UserID,
                p_username = p.Username?.Trim(),
                p_display_name = p.DisplayName?.Trim(),
                p_email = p.Email?.Trim(),
                p_employee_code = p.EmployeeCode?.Trim(),
                p_company_code = p.Lob?.Trim(),
                p_is_active = p.IsActive,
                p_modify_by = ActorName()
            },
            commandType: CommandType.StoredProcedure);
        return StatusCode(result.StatusCode, new { msg = result.Msg });
    }

    // Username / ชื่อที่แสดง / LOB : ต้องกรอก และไม่เกินขนาดคอลัมน์ของ T_USER
    private static string? InvalidProfile(UserParams p)
    {
        if (string.IsNullOrWhiteSpace(p.Username) || string.IsNullOrWhiteSpace(p.DisplayName) || string.IsNullOrWhiteSpace(p.Lob))
            return "กรุณากรอกข้อมูลให้ครบ";
        if (p.Username.Trim().Length > 100)
            return "Username ต้องไม่เกิน 100 ตัวอักษร";
        if (p.DisplayName.Trim().Length > 200)
            return "ชื่อที่แสดงต้องไม่เกิน 200 ตัวอักษร";
        if (p.Lob.Trim().Length > 4)
            return "LOB ไม่ถูกต้อง";
        if (p.Email?.Trim().Length > 255 || p.EmployeeCode?.Trim().Length > 50)
            return "อีเมลหรือรหัสพนักงานยาวเกินไป";
        return null;
    }

    // ผู้ทำรายการ (CreatedBy / ModifiedBy) = Username ของคนที่ login อยู่
    private string? ActorName() => User.FindFirst("username")?.Value;
}
