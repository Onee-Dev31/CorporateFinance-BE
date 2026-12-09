-- =============================================
-- Migration_SSO : เปลี่ยนไปใช้ login SSO + ผู้ใช้ใน T_USER (รันครั้งเดียว ก่อน _All_StoredProcedures.sql)
--   รันซ้ำได้ (ข้อ 4 ปิดไว้ อ่านก่อนเปิด)
-- =============================================
SET XACT_ABORT ON;

-- 1. T_USER : LOB ของผู้ใช้ (หน้าเว็บใช้ค่า lob ทุกหน้า) + Username ห้ามซ้ำ
IF COL_LENGTH('dbo.T_USER', 'CompanyCode') IS NULL
    ALTER TABLE dbo.T_USER ADD CompanyCode NVARCHAR(4) NULL;
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'UX_T_USER_Username' AND object_id = OBJECT_ID('dbo.T_USER'))
    CREATE UNIQUE INDEX UX_T_USER_Username ON dbo.T_USER (Username);
GO

-- 2. SP ของ login เดิม (ตาราง login + รหัสผ่าน) เลิกใช้แล้ว
DROP PROCEDURE IF EXISTS dbo.sp_Get_Login_By_UserName;
DROP PROCEDURE IF EXISTS dbo.sp_Get_Login_By_UserId;
DROP PROCEDURE IF EXISTS dbo.sp_Update_Login_Password;
GO

-- 3. (ทางเลือก) คัดลอกผู้ใช้จากตาราง user เดิมเข้า T_USER เป็น SystemAdmin
--    Username = user.user_name → ต้องตรงกับ AD username ที่ใช้ login SSO ไม่ตรงให้แก้ทีหลังในหน้าจัดการผู้ใช้
--    ไม่ต้องการ → ลบส่วนนี้ก่อนรัน
INSERT INTO dbo.T_USER (Username, DisplayName, CompanyCode, RoleID, IsActive, CreatedBy)
SELECT RTRIM(u.user_name),
       LTRIM(RTRIM(u.name + N' ' + u.lastname)),
       RTRIM(u.company_code),
       (SELECT RoleID FROM dbo.M_ROLE WHERE RoleCode = N'SystemAdmin'),
       CASE WHEN u.is_active = '0' THEN 1 ELSE 0 END,
       N'migration'
FROM dbo.[user] AS u
WHERE NOT EXISTS (SELECT 1 FROM dbo.T_USER AS t WHERE t.Username = RTRIM(u.user_name));
GO

-- 4. สิทธิ์เฉพาะคนที่ตั้งไว้ "ก่อน" เปลี่ยนมาใช้ T_USER อิง user_id ของตาราง user เดิม (คนละชุดกับ T_USER.UserID)
--    ถ้าเคยตั้งไว้ ให้เปิดบรรทัดนี้รัน "ครั้งเดียว" (ห้ามรันหลังเริ่มตั้งสิทธิ์ผ่าน T_USER แล้ว จะลบสิทธิ์ใหม่ทิ้ง)
-- DELETE FROM dbo.T_USER_PERMISSION;

-- 5. T_USER_ROLE ไม่ใช้แล้ว (role อยู่ใน T_USER.RoleID) ลบได้เมื่อแน่ใจ
-- DROP TABLE dbo.T_USER_ROLE;

SELECT UserID, Username, DisplayName, CompanyCode, RoleID, IsActive FROM dbo.T_USER ORDER BY UserID;
