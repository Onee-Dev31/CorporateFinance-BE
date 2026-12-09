using System.Net.Http.Json;
using System.Text;
using System.Text.Json;
using Microsoft.IdentityModel.JsonWebTokens;
using Microsoft.IdentityModel.Tokens;

namespace CorporateFinance.API.Services;

public enum SsoStatus { Success, InvalidCredentials, Unavailable }

public record SsoResult(SsoStatus Status, string? AdUser = null);

// login ผ่าน Auth API กลาง (SSO / AD) : ส่ง username + password ไปที่ AuthApi:BaseUrl
// ได้ accessToken กลับมา → ตรวจลายเซ็นด้วย AuthApi:JwtSecret / JwtIssuer / JwtAudience → AD user จาก sub ("{prefix}|{adUser}")
public class SsoAuthService(IHttpClientFactory httpClientFactory, IConfiguration config, ILogger<SsoAuthService> logger)
{
    public const string HttpClientName = "AuthApi";
    private const string Section = "AuthApi";

    public bool IsConfigured =>
        !string.IsNullOrWhiteSpace(config[$"{Section}:BaseUrl"]) && !string.IsNullOrWhiteSpace(config[$"{Section}:JwtSecret"]);

    public async Task<SsoResult> AuthenticateAsync(string username, string password, CancellationToken ct)
    {
        if (!IsConfigured)
        {
            logger.LogError("AuthApi:BaseUrl / AuthApi:JwtSecret is not configured");
            return new(SsoStatus.Unavailable);
        }

        string body;
        try
        {
            using var response = await httpClientFactory.CreateClient(HttpClientName)
                .PostAsJsonAsync(config[$"{Section}:BaseUrl"], new { username, password }, ct);

            if ((int)response.StatusCode >= 500)
            {
                logger.LogError("Auth API returned {StatusCode}", (int)response.StatusCode);
                return new(SsoStatus.Unavailable);
            }
            if (!response.IsSuccessStatusCode)
                return new(SsoStatus.InvalidCredentials);

            body = await response.Content.ReadAsStringAsync(ct);
        }
        catch (Exception ex) when (ex is HttpRequestException or TaskCanceledException)
        {
            logger.LogError(ex, "Auth API unreachable");
            return new(SsoStatus.Unavailable);
        }

        string? token;
        try
        {
            using var doc = JsonDocument.Parse(body);
            token = doc.RootElement.TryGetProperty("accessToken", out var t) && t.ValueKind == JsonValueKind.String
                ? t.GetString() : null;
        }
        catch (JsonException)
        {
            token = null;
        }
        if (string.IsNullOrEmpty(token))
        {
            logger.LogError("Auth API response has no accessToken");
            return new(SsoStatus.Unavailable);
        }

        var adUser = await ValidateTokenAsync(token);
        return adUser is null ? new(SsoStatus.Unavailable) : new(SsoStatus.Success, adUser);
    }

    // token ต้องเซ็นด้วย secret เดียวกับ Auth API (กันคำตอบปลอม) → คืน AD user, ไม่ผ่าน → null
    private async Task<string?> ValidateTokenAsync(string token)
    {
        var result = await new JsonWebTokenHandler().ValidateTokenAsync(token, new TokenValidationParameters
        {
            IssuerSigningKey = new SymmetricSecurityKey(Encoding.UTF8.GetBytes(config[$"{Section}:JwtSecret"]!)),
            ValidIssuer = config[$"{Section}:JwtIssuer"] ?? "ONEENext",
            ValidAudience = config[$"{Section}:JwtAudience"] ?? "Everyone",
            ClockSkew = TimeSpan.Zero
        });
        if (!result.IsValid)
        {
            logger.LogError(result.Exception, "Auth API token validation failed (check AuthApi:JwtSecret / JwtIssuer / JwtAudience)");
            return null;
        }

        var subject = ((JsonWebToken)result.SecurityToken).Subject;
        if (string.IsNullOrWhiteSpace(subject))
            return null;
        var parts = subject.Split('|');
        return (parts.Length >= 2 ? parts[1] : parts[0]).Trim();
    }
}
