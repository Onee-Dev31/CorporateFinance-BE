using System.Text;
using System.Threading.RateLimiting;
using System.Text.Encodings.Web;
using System.Text.Unicode;
using CorporateFinance.API.Controllers;
using CorporateFinance.API.Data;
using CorporateFinance.API.Helpers;
using CorporateFinance.API.Services;
using Dapper;
using Microsoft.AspNetCore.Authentication.JwtBearer;
using Microsoft.IdentityModel.Tokens;
using Serilog;

var builder = WebApplication.CreateBuilder(args);

builder.Host.UseSerilog((ctx, lc) => lc
    .ReadFrom.Configuration(ctx.Configuration)
    .WriteTo.Console());

// Dapper : column snake_case → property PascalCase
DefaultTypeMap.MatchNamesWithUnderscores = true;

// เวลา local ที่ใช้คำนวณรายงาน (server Node เดิม = UTC+7)
JsDate.LocalOffset = TimeSpan.FromHours(builder.Configuration.GetValue("Report:LocalUtcOffsetHours", 7d));

builder.Services.AddSingleton<IDbConnectionFactory, DbConnectionFactory>();
builder.Services.AddSingleton<BondReportService>();
builder.Services.AddSingleton<PermissionService>();

// Auth API กลาง (SSO) : SkipSslValidation = true เฉพาะกรณี server ใช้ cert ที่เครื่องนี้ไม่เชื่อถือ (ควรติดตั้ง cert แทน)
var skipSsl = builder.Configuration.GetValue("AuthApi:SkipSslValidation", false);
builder.Services.AddHttpClient(SsoAuthService.HttpClientName, c => c.Timeout = TimeSpan.FromSeconds(15))
    .ConfigurePrimaryHttpMessageHandler(() => new HttpClientHandler
    {
        ServerCertificateCustomValidationCallback = skipSsl ? HttpClientHandler.DangerousAcceptAnyServerCertificateValidator : null
    });
builder.Services.AddSingleton<SsoAuthService>();

builder.Services
    .AddControllers(o => o.ModelMetadataDetailsProviders.Add(new KeepEmptyStringMetadataProvider()))
    .AddJsonOptions(o =>
    {
        // ชื่อ field ใน JSON ตรงตามที่เขียนในโค้ด (หน้าเว็บเดิมใช้ทั้ง ID, CompanyCode, user_id, bondId ...)
        o.JsonSerializerOptions.PropertyNamingPolicy = null;
        o.JsonSerializerOptions.Encoder = JavaScriptEncoder.Create(UnicodeRanges.All);
        o.JsonSerializerOptions.Converters.Add(new LenientStringConverter());
    });

// JWT อ่านจาก cookie accessToken (ใช้กับ api/user/auth)
var jwtSecret = builder.Configuration["Jwt:Secret"]
    ?? throw new InvalidOperationException("Jwt:Secret is not configured.");
builder.Services
    .AddAuthentication(JwtBearerDefaults.AuthenticationScheme)
    .AddJwtBearer(o =>
    {
        o.MapInboundClaims = false;
        o.TokenValidationParameters = new TokenValidationParameters
        {
            ValidateIssuer = false,
            ValidateAudience = false,
            ValidateLifetime = true,
            ClockSkew = TimeSpan.Zero,
            IssuerSigningKey = new SymmetricSecurityKey(Encoding.UTF8.GetBytes(jwtSecret))
        };
        o.Events = new JwtBearerEvents
        {
            OnMessageReceived = ctx =>
            {
                ctx.Token = ctx.Request.Cookies[AuthCookie.Name];
                return Task.CompletedTask;
            }
        };
    });

// CORS : อนุญาตเฉพาะหน้าเว็บที่กำหนดใน Cors:AllowedOrigins (เช่น "http://10.10.0.46:8080") พร้อมส่ง cookie ได้
//   ไม่กำหนด = ไม่อนุญาตเว็บอื่นเลย (กันเว็บภายนอกสั่ง browser ของพนักงานดึงข้อมูลจาก API ภายใน)
var allowedOrigins = builder.Configuration.GetSection("Cors:AllowedOrigins").Get<string[]>() ?? [];
builder.Services.AddCors(o => o.AddDefaultPolicy(p => p
    .WithOrigins(allowedOrigins)
    .AllowCredentials()
    .AllowAnyHeader()
    .AllowAnyMethod()));

// จำกัดการลอง login : 10 ครั้งต่อนาทีต่อ IP (กันเดารหัสผ่าน)
builder.Services.AddRateLimiter(o =>
{
    o.RejectionStatusCode = StatusCodes.Status429TooManyRequests;
    o.OnRejected = (ctx, ct) => new ValueTask(ctx.HttpContext.Response.WriteAsJsonAsync(
        new { message = "ทำรายการบ่อยเกินไป กรุณารอ 1 นาทีแล้วลองใหม่" }, ct));
    o.AddPolicy(AuthController.LoginRateLimit, http => RateLimitPartition.GetFixedWindowLimiter(
        http.Connection.RemoteIpAddress?.ToString() ?? "unknown",
        _ => new FixedWindowRateLimiterOptions { PermitLimit = 10, Window = TimeSpan.FromMinutes(1), QueueLimit = 0 }));
});

builder.Services.AddEndpointsApiExplorer();
builder.Services.AddSwaggerGen();

var app = builder.Build();

if (allowedOrigins.Length == 0)
    app.Logger.LogWarning("Cors:AllowedOrigins ว่าง : หน้าเว็บที่อยู่คนละ origin จะเรียก API ไม่ได้");

// error ที่ไม่ได้จัดการ → 500 ไม่มี body (เหมือน Node เดิม) และ log ไว้
app.UseExceptionHandler(e => e.Run(ctx =>
{
    ctx.Response.StatusCode = StatusCodes.Status500InternalServerError;
    return Task.CompletedTask;
}));

// if (app.Environment.IsDevelopment())
// {
    app.UseSwagger();
    app.UseSwaggerUI();
// }

app.UseSerilogRequestLogging();
app.UseCors();
app.UseRateLimiter();
app.UseAuthentication();
app.MapControllers();

app.Run();
