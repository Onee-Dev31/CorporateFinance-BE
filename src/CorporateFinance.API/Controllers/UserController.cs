using System.Data;
using CorporateFinance.API.Data;
using CorporateFinance.API.Helpers;
using CorporateFinance.API.Models;
using CorporateFinance.API.Services;
using Dapper;
using Microsoft.AspNetCore.Mvc;

namespace CorporateFinance.API.Controllers;

// session ของผู้ใช้ (login อยู่ที่ api/auth/login : SSO)
// login / changepass แบบเดิม (ตาราง login + รหัสผ่าน) ปิดแล้ว
[ApiController]
[Route("api/user")]
public class UserController(IDbConnectionFactory db) : ControllerBase
{
    // ตรวจ cookie accessToken (ตรวจโดย JwtBearer ใน Program.cs) + ผู้ใช้ยังใช้งานอยู่ใน T_USER
    [HttpGet("auth")]
    public async Task<IActionResult> Auth()
    {
        var userId = PermissionService.GetUserId(User);
        if (userId is null)
            return Unauthorized(new { message = "Unauthenticated" });

        using var conn = db.CreateConnection();
        var user = await conn.QueryFirstOrDefaultAsync<UserListRow>("sp_Get_User_List",
            new { p_user_id = userId },
            commandType: CommandType.StoredProcedure);

        return user is { IsActive: true }
            ? Ok(new[] { ToLoginUser(user) })
            : Unauthorized(new { message = "Unauthenticated" });
    }

    // ระบบเดิมไม่เคยออก refresh token → ตอบ Unauthenticated เสมอ
    [HttpPost("refresh")]
    public IActionResult Refresh() => Unauthorized(new { message = "Unauthenticated" });

    [HttpPost("logout")]
    public IActionResult Logout()
    {
        Response.Cookies.Delete(AuthCookie.Name, AuthCookie.Options(Request));
        return Ok();
    }

    // รูปแบบเดียวกับ login เดิม (user_id, lob, name, lastname) : name / lastname แยกจาก DisplayName ที่ช่องว่างแรก
    internal static object ToLoginUser(UserListRow u)
    {
        var display = (u.DisplayName ?? "").Trim();
        var space = display.IndexOf(' ');
        return new
        {
            user_id = u.UserID,
            lob = u.Lob,
            name = space < 0 ? display : display[..space],
            lastname = space < 0 ? "" : display[(space + 1)..].Trim(),
            username = u.Username,
            display_name = u.DisplayName,
            email = u.Email,
            role_id = u.RoleID,
            role_name = u.RoleName
        };
    }
}
