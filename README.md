# CorporateFinance-BE

Backend API ของระบบ Corporate Finance (ONEE) ย้ายจาก Node.js (`coperate-finance/api`) มาเป็น .NET
- C# / .NET 10 (ล็อก SDK ไว้ด้วย `global.json`)
- Dapper + SQL Server (`Microsoft.Data.SqlClient`) ย้ายข้อมูลมาจาก MySQL `corporate_finance_onee`
- SQL ทั้งหมดอยู่ใน Stored Procedure (`src/CorporateFinance.API/SQL/sp_*.sql` รวมทุกตัวไว้ใน `_All_StoredProcedures.sql`)
- Serilog, Swagger (เปิดเฉพาะ Development ที่ `/swagger`)

Route และรูปแบบ JSON เหมือน API เดิมทุกตัว หน้าเว็บ Vue จึงใช้ต่อได้โดยไม่ต้องแก้ (เปลี่ยนแค่ URL ของ API ถ้า port ต่างกัน)

## โครงสร้าง

```
src/CorporateFinance.API/
├── Program.cs                ← DI, JSON, JWT (cookie), CORS, Dapper config
├── Controllers/              ← Bond, Master, Interest, AdjustInt, User
├── Services/BondReportService.cs ← คำนวณดอกเบี้ยของรายงานตั๋ว (พอร์ตจาก bond-repo.js)
├── Helpers/                  ← JsDate (เลียนแบบ Date ของ JS), Format, JSON/model binding
├── Models/                   ← Request (body) และ Row (ผลจาก SP)
├── Data/                     ← IDbConnectionFactory
└── SQL/                      ← Stored Procedures (SQL Server)
```

## เริ่มใช้งาน

0. ครั้งแรกที่เปลี่ยนมาใช้ SSO: รัน `src/CorporateFinance.API/SQL/Migration_SSO.sql` (เพิ่มคอลัมน์ `T_USER.CompanyCode`, ลบ SP login เดิม, ย้ายผู้ใช้จากตาราง `[user]` ถ้าต้องการ)
   แล้วหลังข้อ 1 รัน `SQL/Seed_Permission.sql` (เมนูจัดการ + สิทธิ์ SystemAdmin)
1. ติดตั้ง Stored Procedure: เปิด `src/CorporateFinance.API/SQL/_All_StoredProcedures.sql` ใน SSMS เลือก database แล้วรันทั้งไฟล์
   (รันซ้ำได้ ใช้ `CREATE OR ALTER` ต้องเป็น SQL Server 2016 SP1 ขึ้นไป)
   - SP อ่านจาก**ตารางหลัก**โดยตรง (schema `dbo` ชื่อตาราง/คอลัมน์เหมือน MySQL เดิม) ไม่ใช้ view เดิม
   - ถ้าแก้ SP ให้แก้ไฟล์ย่อย `sp_*.sql` แล้วสร้างไฟล์รวมใหม่
   - user ที่ API ใช้ต้องมีสิทธิ์ `EXECUTE`
2. ตั้งค่าใน `appsettings.json` (หรือ user-secrets / environment variable — อย่า commit ค่าจริง)
   - `ConnectionStrings:DefaultConnection`
   - `Jwt:Secret` สุ่มใหม่ ยาวอย่างน้อย 32 ตัวอักษร
   - `AuthApi:BaseUrl` URL ของ Auth API กลาง (SSO) ค่าเริ่มต้น `https://10.10.0.28:7054/api/auth/token`
   - `AuthApi:JwtSecret` **ต้องใส่** secret เดียวกับที่ Auth API ใช้เซ็น token (ใช้ตรวจว่า token มาจาก Auth API จริง) ว่าง = login ไม่ได้ (503)
   - `AuthApi:JwtIssuer` / `JwtAudience` ค่าเริ่มต้น `ONEENext` / `Everyone`
   - `AuthApi:SkipSslValidation` ตั้ง `true` เฉพาะถ้า server นี้ไม่เชื่อถือ cert ของ Auth API (ควรติดตั้ง cert แทน)
   - `Cors:AllowedOrigins` ใส่ URL ของหน้าเว็บ ถ้าต้องส่ง cookie ข้าม origin (ว่าง = อนุญาตทุก origin แต่ไม่ส่ง cookie)
   - `Report:LocalUtcOffsetHours` timezone ที่ใช้คำนวณรายงาน (ค่าเริ่มต้น 7 = เวลาไทย เท่ากับ server Node เดิม)
3. รัน
   ```bash
   dotnet run --project src/CorporateFinance.API     # http://localhost:3002 (port เดียวกับ Node เดิม)
   ```

## รายงานตั๋ว (`GET api/bond/report_transection`)

SP `sp_Get_Report_Transaction` ดึงข้อมูลตั๋วพร้อมยอดรับ/ปรับดอกเบี้ย ส่วนการแบ่งดอกเบี้ยรายเดือนทำใน `BondReportService`
ซึ่งพอร์ตจาก `tranformAllData` / `setDataForReport` แบบบรรทัดต่อบรรทัด (รวมพฤติกรรมของ `Date` ใน JS)
ทดสอบด้วยข้อมูลสุ่ม 7,500 ชุด เทียบกับโค้ด JS เดิมแล้วได้ผลตรงกันทุกค่า
และทดสอบ SP ทุกตัวบน SQL Server (LocalDB) ผ่าน API ครบทุก endpoint แล้ว

## Login (SSO)

`POST api/auth/login` body `{ "user": "AD username", "pass": "..." }` (เหมือน `api/user/login` เดิม)

1. ส่ง `{ username, password }` ไปที่ `AuthApi:BaseUrl` → ได้ `accessToken`
2. ตรวจลายเซ็น / issuer / audience / วันหมดอายุของ token แล้วเอา AD user จาก `sub` (`prefix|adUser`)
3. หา AD user ใน `T_USER.Username` ที่ `IsActive = 1` (`sp_Login_T_User` อัปเดต `LastLoginDate`)
4. ออก JWT ของระบบนี้ (claim `id` = `T_USER.UserID`, `username`) ใส่ cookie `accessToken`

ผลลัพธ์ `[{ user_id, lob, name, lastname, username, display_name, email, role_id, role_name }]` (`lob` = `CompanyCode`, `name` / `lastname` แยกจาก `DisplayName` ที่ช่องว่างแรก)
ผิดพลาด → `{ message }` : 401 รหัสผ่านผิด, 403 ไม่มีใน `T_USER` หรือถูกปิด, 503 ติดต่อ Auth API ไม่ได้ / token ไม่ผ่าน, 429 ลองบ่อยเกิน

`api/user/login` และ `api/user/changepass` (ตาราง `login` + รหัสผ่าน) ปิดแล้ว ผู้ใช้เปลี่ยนรหัสผ่านที่ AD

ผู้ใช้ (`T_USER`) : `GET api/user/list`, `POST api/user/create` `{ Username, DisplayName, Lob, RoleID, Email?, EmployeeCode? }`,
`POST api/user/update` `Action` = `UPDATE` (ข้อมูลเดียวกับ create ยกเว้น RoleID) / `ACTIVE` `{ IsActive }` (ปิดบัญชีตัวเองไม่ได้)

## สิทธิ์และเมนู (API ใหม่ ไม่มีใน Node เดิม)

ใช้ตาราง `M_ROLE`, `M_MENU`, `T_ROLE_PERMISSION` ชื่อ field ใน JSON ตรงกับชื่อคอลัมน์ (`RoleID`, `MenuCode`, `CanEdit` ...)
body เป็น `{ "params": { ... } }` เหมือน API อื่น ผลลัพธ์ของการบันทึกเป็น `{ msg }` (create มี `id` ด้วย) พร้อม status 200 / 400 / 404 / 409

| Method | Route | หน้าที่ |
|---|---|---|
| GET | `api/role` (`?active=true`), `api/role/{id}` | รายการ / รายละเอียด role |
| POST | `api/role/create` | เพิ่ม role |
| POST | `api/role/update` | `Action` = `UPDATE` แก้ไข / `DELETE` ลบ role (ลบสิทธิ์เมนูของ role นั้นด้วย) |
| GET | `api/menu` (`?active=true`), `api/menu/{id}` | รายการเมนูเรียงตาม tree พร้อม `MenuLevel` |
| POST | `api/menu/create` | เพิ่มเมนู (`MenuType` = ROUTE / GROUP / LINK) |
| POST | `api/menu/update` | `Action` = `UPDATE` แก้ไข (กัน parent วน) / `DELETE` ลบ (ลบไม่ได้ถ้ายังมีเมนูย่อย) |
| GET | `api/permission?roleId=1` | ทุกเมนูพร้อมสิทธิ์ของ role (ยังไม่ตั้ง = false) |
| POST | `api/permission/save` | `{ params: { RoleID, Permissions: [{ MenuID, IsVisible, CanView, CanCreate, CanEdit, CanDelete, CanExport }] } }` เพิ่ม/แก้เฉพาะเมนูที่ส่งมา |

| GET | `api/user/list` | รายชื่อผู้ใช้พร้อม role |
| POST | `api/user/role` | `{ UserID, RoleID }` เปลี่ยน role ของผู้ใช้ (ต้องระบุ RoleID) |
| GET | `api/permission/user?userId=` | สิทธิ์จริงของผู้ใช้ทุกเมนู (`IsOverride` = ตั้งเฉพาะคน) |
| POST | `api/permission/user/save` | `Action` = `SAVE` ตั้งสิทธิ์เฉพาะคน / `RESET` คืนค่าตาม role |
| GET | `api/permission/me` | เมนูและสิทธิ์ของคนที่ login อยู่ (อ่านจาก cookie) |

สิทธิ์จริง = สิทธิ์เฉพาะคน (`T_USER_PERMISSION`) ถ้ามี ไม่มี → สิทธิ์ของ role (`T_USER.RoleID` → `T_ROLE_PERMISSION`, เฉพาะ role ที่ active)
รายละเอียดสำหรับทีมหน้าบ้าน: [docs/FRONTEND_PERMISSION_API.md](docs/FRONTEND_PERMISSION_API.md)

`sp_Save_Role_Permission` / `sp_Save_User_Permission` ใช้ `OPENJSON` → database ต้องตั้ง compatibility level 130 ขึ้นไป

## สิ่งที่ต่างจาก Node เดิม

| เรื่อง | Node เดิม | .NET |
|---|---|---|
| SQL | ต่อ string (เสี่ยง SQL injection) | Stored Procedure + parameter |
| `POST api/bond/update` | อัปเดตคอลัมน์ `ins_branch_code` ซึ่งไม่มีในตาราง `bond` | อัปเดต `ins_branch` |
| วันที่ว่าง (`ending_date`, `cheque_date`, `exp_date`) | บันทึก `''` (= `0000-00-00`) | บันทึก `NULL` (แสดงผลเหมือนเดิม) |
| ตัวเลขที่ว่าง (อัตราแลกเปลี่ยน, ยอดเงิน) | MySQL แปลงเป็น 0 | SP แปลงเป็น 0 เหมือนเดิม |
| `update_at` | MySQL อัปเดตเอง (`ON UPDATE`) | SP ใส่ `GETDATE()` ให้ |
| `POST api/master/company/update` ตรวจรหัสซ้ำ | ตรวจทุกครั้ง (บริษัทที่ SAP ซ้ำอยู่แล้วแก้ไม่ได้) | ตรวจเฉพาะช่องที่เปลี่ยนค่า, SAP ไม่นับบริษัทที่ลบแล้ว |
| `GET api/adjust` field `description` | view ไม่มีคอลัมน์นี้ → ไม่ส่งกลับ | ส่งค่าจริงกลับไป |
| บริษัทรหัส Old ซ้ำ (มีที่ลบแล้ว) ใน bond / รายงาน | view join ได้แถวซ้ำ / เลือกบริษัทแบบสุ่ม | ใช้บริษัทที่ยังไม่ถูกลบ แถวไม่ซ้ำ |
| `POST api/bond/upload` | import ไฟล์ Excel ที่ fix ชื่อไว้ | ไม่ได้ย้ายมา (เป็นงาน import ครั้งเดียว) |
| `GET api/user/auth` | อ่าน cookie ไม่ได้ (ไม่มี cookie-parser) | ตรวจ JWT จาก cookie `accessToken` ได้จริง |
| `POST api/user/refresh` | ไม่เคยออก refresh token | ตอบ 401 เสมอ |
| login | ตาราง `login` + bcrypt (`api/user/login`) | SSO ผ่าน Auth API กลาง + `T_USER` (`api/auth/login`) |
| เปลี่ยนรหัสผ่าน (`api/user/changepass`) | มี | ไม่มี (เปลี่ยนที่ AD) |

## ความปลอดภัย

- API จัดการสิทธิ์ (role / menu / permission / user list) ต้อง login และมีสิทธิ์ในเมนู `ROLE_MANAGEMENT` / `MENU_MANAGEMENT` / `USER_MANAGEMENT`
  (`[MenuPermission]` / `PermissionService`) → 401 / 403
- `auth/login` จำกัด 10 ครั้งต่อนาทีต่อ IP (429) ถ้าวางหลัง reverse proxy ต้องตั้ง forwarded headers ไม่อย่างนั้นทุกคนจะนับเป็น IP เดียวกัน
- ระบบนี้ไม่เก็บรหัสผ่าน : ตรวจกับ Auth API กลาง และตรวจลายเซ็น token ด้วย `AuthApi:JwtSecret` ก่อนเชื่อ
- ผู้ใช้ที่ถูกปิด (`T_USER.IsActive = 0`) login / auth ไม่ได้ และไม่ได้สิทธิ์เมนู
- cookie `accessToken` : HttpOnly, SameSite=Lax, Secure เมื่อเรียกผ่าน HTTPS (ขึ้นใช้งานจริงควรเปิด HTTPS)
- เมนู : ROUTE ต้องขึ้นต้นด้วย `/`, LINK ต้องเป็น `http(s)://` (กัน `javascript:`)
- **API เดิม (bond, interest, adjust, master) ยังไม่บังคับ login** เหมือน Node เดิม ต้องรอหน้าเว็บส่ง cookie (`withCredentials`) ก่อน
- ถ้า admin ตัดสิทธิ์จัดการของทุกคนออกหมด จะเข้าหน้าจัดการไม่ได้ แก้ได้โดยรัน `SQL/Seed_Permission.sql` อีกรอบ
