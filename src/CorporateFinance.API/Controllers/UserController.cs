using System.Data;
using System.Security.Claims;
using System.Text;
using CorporateFinance.API.Data;
using CorporateFinance.API.Models;
using Dapper;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.RateLimiting;
using Microsoft.IdentityModel.JsonWebTokens;
using Microsoft.IdentityModel.Tokens;

namespace CorporateFinance.API.Controllers;

[ApiController]
[Route("api/user")]
public class UserController(IDbConnectionFactory db, IConfiguration config) : ControllerBase
{
    public const string AccessTokenCookie = "accessToken";
    public const string LoginRateLimit = "login";
    // Node เดิมใช้ 6 (ต่ำเกินไป) → รหัสเดิมยัง login ได้ และจะ hash ใหม่ด้วยค่านี้ตอน login สำเร็จ
    private const int BcryptRounds = 11;

    [HttpPost("login")]
    [EnableRateLimiting(LoginRateLimit)]
    public async Task<IActionResult> Login([FromBody] LoginRequest req)
    {
        using var conn = db.CreateConnection();
        var rows = (await conn.QueryAsync<LoginRow>("sp_Get_Login_By_UserName",
            new { p_user_name = req.User },
            commandType: CommandType.StoredProcedure)).ToList();

        if (rows.Count == 0 || !VerifyPassword(req.Pass, rows[0].Password))
            return Unauthorized(new { message = "ไม่พบข้อมูล Username หรือ Password" });

        // hash เดิม cost ต่ำ → hash ใหม่ (รหัสผ่านเดิมยังใช้ได้)
        if (BCrypt.Net.BCrypt.PasswordNeedsRehash(rows[0].Password, BcryptRounds))
            await conn.ExecuteAsync("sp_Update_Login_Password",
                new { p_user_id = rows[0].UserId.ToString(), p_password = BCrypt.Net.BCrypt.HashPassword(req.Pass, BcryptRounds) },
                commandType: CommandType.StoredProcedure);

        var hours = config.GetValue("Jwt:ExpireHours", 3);
        var token = new JsonWebTokenHandler().CreateToken(new SecurityTokenDescriptor
        {
            Claims = new Dictionary<string, object> { ["id"] = rows[0].UserId },
            Expires = DateTime.UtcNow.AddHours(hours),
            SigningCredentials = new SigningCredentials(
                new SymmetricSecurityKey(Encoding.UTF8.GetBytes(config["Jwt:Secret"]!)), SecurityAlgorithms.HmacSha256)
        });
        var cookie = AuthCookieOptions();
        cookie.MaxAge = TimeSpan.FromHours(hours);
        Response.Cookies.Append(AccessTokenCookie, token, cookie);

        return Ok(ToUsers(rows));
    }

    [HttpPost("changepass")]
    [EnableRateLimiting(LoginRateLimit)]
    public async Task<IActionResult> ChangePassword([FromBody] ParamsBody<ChangePassParams> body)
    {
        var p = body.Params;
        using var conn = db.CreateConnection();
        var row = (await conn.QueryAsync<LoginRow>("sp_Get_Login_By_UserId",
            new { p_user_id = p?.User },
            commandType: CommandType.StoredProcedure)).FirstOrDefault();

        if (p is null || row is null || !VerifyPassword(p.CurrentPass, row.Password) || string.IsNullOrEmpty(p.NewPass))
            return Unauthorized(new { message = "Unauthenticated" });

        await conn.ExecuteAsync("sp_Update_Login_Password",
            new { p_user_id = p.User, p_password = BCrypt.Net.BCrypt.HashPassword(p.NewPass, BcryptRounds) },
            commandType: CommandType.StoredProcedure);
        return Ok(new { message = "Changed Password Success" });
    }

    // ตรวจ cookie accessToken (ตรวจโดย JwtBearer ใน Program.cs)
    [HttpGet("auth")]
    public async Task<IActionResult> Auth()
    {
        var userId = User.FindFirstValue("id");
        if (User.Identity?.IsAuthenticated != true || userId is null)
            return Unauthorized(new { message = "Unauthenticated" });

        using var conn = db.CreateConnection();
        var rows = (await conn.QueryAsync<LoginRow>("sp_Get_Login_By_UserId",
            new { p_user_id = userId },
            commandType: CommandType.StoredProcedure)).ToList();

        return rows.Count > 0 ? Ok(ToUsers(rows)) : Unauthorized(new { message = "Unauthenticated" });
    }

    // ระบบเดิมไม่เคยออก refresh token → ตอบ Unauthenticated เสมอ
    [HttpPost("refresh")]
    public IActionResult Refresh() => Unauthorized(new { message = "Unauthenticated" });

    [HttpPost("logout")]
    public IActionResult Logout()
    {
        Response.Cookies.Delete(AccessTokenCookie, AuthCookieOptions());
        return Ok();
    }

    // httpOnly + SameSite=Lax (กัน CSRF จากเว็บอื่น) + Secure เมื่อเรียกผ่าน HTTPS
    private CookieOptions AuthCookieOptions() => new()
    {
        HttpOnly = true,
        SameSite = SameSiteMode.Lax,
        Secure = Request.IsHttps
    };

    private static bool VerifyPassword(string? password, string? hash)
    {
        if (string.IsNullOrEmpty(password) || string.IsNullOrEmpty(hash)) return false;
        try { return BCrypt.Net.BCrypt.Verify(password, hash); }
        catch (BCrypt.Net.SaltParseException) { return false; }
    }

    private static IEnumerable<object> ToUsers(IEnumerable<LoginRow> rows)
        => rows.Select(r => new { user_id = r.UserId, lob = r.Lob, name = r.Name, lastname = r.Lastname });
}
