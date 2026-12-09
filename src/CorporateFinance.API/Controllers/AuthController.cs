using System.Data;
using System.Text;
using CorporateFinance.API.Data;
using CorporateFinance.API.Helpers;
using CorporateFinance.API.Models;
using CorporateFinance.API.Services;
using Dapper;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.RateLimiting;
using Microsoft.IdentityModel.JsonWebTokens;
using Microsoft.IdentityModel.Tokens;

namespace CorporateFinance.API.Controllers;

// login SSO : ตรวจ username/password กับ Auth API กลาง แล้วเช็คสิทธิ์เข้าระบบใน T_USER
[ApiController]
[Route("api/auth")]
public class AuthController(IDbConnectionFactory db, SsoAuthService sso, IConfiguration config, ILogger<AuthController> logger) : ControllerBase
{
    public const string LoginRateLimit = "login";

    // body : { "user": "...", "pass": "..." } (เหมือน api/user/login เดิม)
    // ตอบ [{ user_id, lob, name, lastname, ... }] รูปแบบเดิม → หน้าเว็บเปลี่ยนแค่ URL
    [HttpPost("login")]
    [EnableRateLimiting(LoginRateLimit)]
    public async Task<IActionResult> Login([FromBody] LoginRequest req, CancellationToken ct)
    {
        if (string.IsNullOrWhiteSpace(req.User) || string.IsNullOrEmpty(req.Pass))
            return BadRequest(new { message = "กรุณากรอก Username และ Password" });

        var result = await sso.AuthenticateAsync(req.User.Trim(), req.Pass, ct);
        if (result.Status == SsoStatus.InvalidCredentials)
            return Unauthorized(new { message = "ไม่พบข้อมูล Username หรือ Password" });
        if (result.Status == SsoStatus.Unavailable)
            return StatusCode(StatusCodes.Status503ServiceUnavailable,
                new { message = "ไม่สามารถเชื่อมต่อระบบ SSO ได้ กรุณาลองใหม่อีกครั้ง" });

        using var conn = db.CreateConnection();
        var user = await conn.QueryFirstOrDefaultAsync<UserListRow>("sp_Login_T_User",
            new { p_username = result.AdUser },
            commandType: CommandType.StoredProcedure);
        if (user is null)
        {
            logger.LogWarning("SSO user {AdUser} has no access (not in T_USER or inactive)", result.AdUser);
            return StatusCode(StatusCodes.Status403Forbidden, new { message = "คุณไม่มีสิทธิ์เข้าใช้งานระบบนี้" });
        }

        var hours = config.GetValue("Jwt:ExpireHours", 3);
        var token = new JsonWebTokenHandler().CreateToken(new SecurityTokenDescriptor
        {
            Claims = new Dictionary<string, object> { ["id"] = user.UserID, ["username"] = user.Username ?? "" },
            Expires = DateTime.UtcNow.AddHours(hours),
            SigningCredentials = new SigningCredentials(
                new SymmetricSecurityKey(Encoding.UTF8.GetBytes(config["Jwt:Secret"]!)), SecurityAlgorithms.HmacSha256)
        });
        var cookie = AuthCookie.Options(Request);
        cookie.MaxAge = TimeSpan.FromHours(hours);
        Response.Cookies.Append(AuthCookie.Name, token, cookie);

        logger.LogInformation("User {AdUser} login success", result.AdUser);
        return Ok(new[] { UserController.ToLoginUser(user) });
    }
}
