using System.Text;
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
                ctx.Token = ctx.Request.Cookies[UserController.AccessTokenCookie];
                return Task.CompletedTask;
            }
        };
    });

// CORS : ไม่กำหนด AllowedOrigins = อนุญาตทุก origin (เหมือน Node เดิม) แต่ส่ง cookie ข้าม origin ไม่ได้
var allowedOrigins = builder.Configuration.GetSection("Cors:AllowedOrigins").Get<string[]>() ?? [];
builder.Services.AddCors(o => o.AddDefaultPolicy(p =>
{
    if (allowedOrigins.Length > 0)
        p.WithOrigins(allowedOrigins).AllowCredentials();
    else
        p.AllowAnyOrigin();
    p.AllowAnyHeader().AllowAnyMethod();
}));

builder.Services.AddEndpointsApiExplorer();
builder.Services.AddSwaggerGen();

var app = builder.Build();

// error ที่ไม่ได้จัดการ → 500 ไม่มี body (เหมือน Node เดิม) และ log ไว้
app.UseExceptionHandler(e => e.Run(ctx =>
{
    ctx.Response.StatusCode = StatusCodes.Status500InternalServerError;
    return Task.CompletedTask;
}));

if (app.Environment.IsDevelopment())
{
    app.UseSwagger();
    app.UseSwaggerUI();
}

app.UseSerilogRequestLogging();
app.UseCors();
app.UseAuthentication();
app.MapControllers();

app.Run();
