namespace CorporateFinance.API.Helpers;

// cookie session ของระบบ (JWT ที่ระบบนี้ออกเอง claim "id" = T_USER.UserID)
public static class AuthCookie
{
    public const string Name = "accessToken";

    // httpOnly + SameSite=Lax (กัน CSRF จากเว็บอื่น) + Secure เมื่อเรียกผ่าน HTTPS
    public static CookieOptions Options(HttpRequest request) => new()
    {
        HttpOnly = true,
        SameSite = SameSiteMode.Lax,
        Secure = request.IsHttps
    };
}
