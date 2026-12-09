# สิทธิ์และเมนู: สิ่งที่หน้าบ้านต้องทำ

Backend เพิ่มระบบสิทธิ์ใหม่แล้ว ใช้กำหนดว่าผู้ใช้แต่ละคนเห็นเมนูไหน และกดปุ่ม เพิ่ม/แก้ไข/ลบ/Export ได้หรือไม่
API เดิมทุกตัวยังใช้ได้เหมือนเดิม เอกสารนี้อธิบายเฉพาะส่วนที่เพิ่มมา

## 1. หลักการ

- **Role** คือกลุ่มสิทธิ์ เช่น SystemAdmin, Account, Financial แต่ละ role กำหนดสิทธิ์ได้ทีละเมนู
- **User** ผูกกับ role ได้ 1 role และได้สิทธิ์ตาม role นั้น
- **สิทธิ์เฉพาะคน** ใช้แทนสิทธิ์ของ role ได้ทีละเมนู เมนูไหนตั้งไว้ จะใช้ค่าเฉพาะคนแทนของ role
- **สิทธิ์ต่อเมนูมี 6 ช่อง (ทุกช่องเป็น true/false)**

  | ช่อง | ใช้ทำอะไร |
  |---|---|
  | `IsVisible` | แสดงในเมนูด้านข้าง |
  | `CanView` | เข้าหน้านั้นได้ |
  | `CanCreate` | แสดงปุ่มเพิ่ม |
  | `CanEdit` | แสดงปุ่มแก้ไข |
  | `CanDelete` | แสดงปุ่มลบ |
  | `CanExport` | แสดงปุ่ม Export |

## 2. งานที่ต้องทำ

### 2.0 เปลี่ยน login เป็น SSO (จำเป็น)

- เปลี่ยน URL login จาก `POST api/user/login` เป็น **`POST api/auth/login`** body เหมือนเดิม `{ "user": "...", "pass": "..." }` ผู้ใช้กรอก username / password ของ AD
- ผลลัพธ์ยังมี `user_id`, `lob`, `name`, `lastname` เหมือนเดิม และเพิ่ม `username`, `display_name`, `email`, `role_id`, `role_name`
- ผิดพลาดได้ `{ "message": "..." }` ให้แสดงข้อความได้เลย : 401 รหัสผ่านผิด, 403 ไม่มีสิทธิ์เข้าระบบนี้ (ไม่มีใน `T_USER` หรือถูกปิด), 503 ระบบ SSO ใช้ไม่ได้
- **ลบหน้าเปลี่ยนรหัสผ่าน** (`api/user/changepass` ไม่มีแล้ว) และเมนู `CHANGE_PASSWORD` ถ้ามี

### 2.1 ส่ง cookie ไปกับทุก request (จำเป็น)

หลัง login แล้ว backend จะเก็บ token ไว้ใน cookie `accessToken` แบบ httpOnly หน้าบ้านจึงต้องส่ง cookie กลับไปทุกครั้ง

```js
// axios
axios.defaults.withCredentials = true;
// fetch
fetch(url, { credentials: 'include' });
```

ถ้าไม่ส่ง cookie `GET api/permission/me` จะตอบ 401

> ถ้าหน้าเว็บกับ API อยู่คนละ origin (คนละ port หรือ domain) ต้องแจ้ง URL ของหน้าเว็บให้ทีม backend ใส่ใน `Cors:AllowedOrigins` ก่อน ไม่อย่างนั้น browser จะไม่ส่ง cookie

### 2.2 สร้างเมนูด้านข้างจากสิทธิ์ของผู้ใช้

หลัง login สำเร็จ หรือตอนเปิดหน้าเว็บแล้วมี session อยู่ ให้เรียก `GET api/permission/me` แล้วเก็บผลไว้ใน store เช่น Vuex หรือ Pinia

- **ข้อมูลที่ได้:** เฉพาะเมนูที่เปิดใช้งาน (`IsActive`) และผู้ใช้มีสิทธิ์อย่างน้อย 1 ช่อง เรียงลำดับมาให้แล้ว
- **เมนูด้านข้าง:** แสดงเฉพาะแถวที่ `IsVisible = true` แล้วสร้าง tree จาก `ParentMenuID`
- **`MenuType`:**
  - `ROUTE` เป็นลิงก์ภายในแอป ใช้ `router.push(RoutePath)`
  - `GROUP` เป็นหัวข้อที่มีเมนูย่อย ไม่ต้องลิงก์ไปไหน
  - `LINK` เป็นลิงก์ภายนอก ใช้ `RoutePath` เป็น URL และถ้า `OpenInNewTab = true` ให้เปิดแท็บใหม่
- **`Icon`:** เป็นชื่อไอคอนของ lucide เช่น `layers`, `landmark`, `wallet`, `settings`
- **ถ้าได้ array ว่าง:** ผู้ใช้ยังไม่มีสิทธิ์ใดเลย ให้แสดงข้อความ "ยังไม่ได้รับสิทธิ์ใช้งาน กรุณาติดต่อผู้ดูแลระบบ"

> **เมนูกลุ่ม:** ถ้าผู้ใช้เห็นเมนูย่อย แต่ไม่ได้รับสิทธิ์ของเมนูกลุ่มที่เป็นแม่ เมนูกลุ่มจะไม่อยู่ในผลลัพธ์
> ให้แสดงเมนูย่อยนั้นที่ชั้นบนสุด หรือเพิ่มกลุ่มเองจาก `ParentMenuID` ตามที่ทีมตกลงกัน
> ฝั่งผู้ดูแลควรเปิด `IsVisible` ของเมนูกลุ่มด้วยเสมอ

### 2.3 กันการเข้าหน้าและซ่อนปุ่ม

- **Route guard:** ก่อนเข้าแต่ละหน้า ให้หาแถวที่ `RoutePath` ตรงกับหน้านั้น ถ้าไม่มีแถว หรือ `CanView = false` ให้พาไปหน้า 403 หรือหน้าแรก
- **ปุ่มในหน้า:** ซ่อนปุ่ม เพิ่ม / แก้ไข / ลบ / Export ตาม `CanCreate` / `CanEdit` / `CanDelete` / `CanExport` ของเมนูนั้น
- แนะนำให้ทำ helper เช่น `can('COMPANY_MANAGEMENT', 'Edit')` ที่ค้นจาก `MenuCode`

> **API จัดการสิทธิ์** (role / menu / permission / user list) backend ตรวจ login และสิทธิ์เองแล้ว: ไม่ได้ login ตอบ 401, ไม่มีสิทธิ์ตอบ 403
> ใช้สิทธิ์ของเมนู `ROLE_MANAGEMENT` / `MENU_MANAGEMENT` / `USER_MANAGEMENT` (ดู = CanView, เพิ่ม = CanCreate, แก้ = CanEdit, `Action: DELETE` = CanDelete)
> `GET api/role` ใช้ได้ทั้งคนที่มีสิทธิ์ดู `ROLE_MANAGEMENT` หรือ `USER_MANAGEMENT` (ใช้ทำ dropdown ในหน้าผู้ใช้)
> **API เดิม** (bond, interest, master ฯลฯ) ยังไม่ได้ตรวจสิทธิ์ การซ่อนที่หน้าบ้านเป็นด่านเดียวของส่วนนี้ในตอนนี้

### 2.4 หน้าจัดการที่ต้องสร้างใหม่ (สำหรับผู้ดูแลระบบ)

| หน้า | API ที่ใช้ |
|---|---|
| จัดการ Role: ตาราง + ฟอร์มเพิ่ม/แก้ไข/ลบ | `GET api/role`, `POST api/role/create`, `POST api/role/update` |
| จัดการเมนู: ตาราง tree + ฟอร์มเพิ่ม/แก้ไข/ลบ | `GET api/menu`, `POST api/menu/create`, `POST api/menu/update` |
| สิทธิ์ของ Role: เลือก role แล้วแสดงตาราง เมนู × 6 checkbox | `GET api/permission?roleId=`, `POST api/permission/save` |
| ผู้ใช้: รายชื่อ + dropdown เลือก role | `GET api/user/list`, `POST api/user/role` |
| สิทธิ์เฉพาะคน: เลือก user แล้วแสดงตาราง เมนู × 6 checkbox + ปุ่ม "คืนค่าตาม role" | `GET api/permission/user?userId=`, `POST api/permission/user/save` |

หน้าจัดการมีเมนูใน `M_MENU` แล้ว (อยู่ใต้ "การจัดการ") ให้ใช้ path เหล่านี้ จะได้ทำ route guard ได้

| MenuCode | RoutePath | ประกอบด้วย |
|---|---|---|
| `ROLE_MANAGEMENT` | `/management/role` | จัดการ Role + สิทธิ์ของ Role |
| `MENU_MANAGEMENT` | `/management/menu` | จัดการเมนู |
| `USER_MANAGEMENT` | `/management/user` | ผู้ใช้ + role + สิทธิ์เฉพาะคน |

## 3. รูปแบบ request / response

- `POST` ทุกตัวส่ง body แบบ `{ "params": { ... } }` เหมือน API เดิม
- ชื่อ field ตรงกับตัวอย่างข้างล่าง ตัวพิมพ์เล็ก/ใหญ่ไม่มีผล
- ผลของการบันทึกเป็น `{ "msg": "..." }` พร้อม HTTP status ดังนี้ ให้แสดง `msg` ให้ผู้ใช้เห็นได้เลย

| Status | ความหมาย |
|---|---|
| 200 | สำเร็จ |
| 400 | ข้อมูลไม่ครบหรือไม่ถูกต้อง |
| 401 | ยังไม่ได้ login หรือ token หมดอายุ → ไปหน้า login |
| 403 | ไม่มีสิทธิ์ใช้งาน |
| 429 | login บ่อยเกินไป (เกิน 10 ครั้งต่อนาที) ให้แสดง `message` แล้วรอ 1 นาที |
| 404 | ไม่พบข้อมูล |
| 409 | ข้อมูลซ้ำ หรือลบไม่ได้เพราะยังถูกใช้งานอยู่ |

### Role

`GET api/role` (เลือกส่ง `?active=true` ได้), `GET api/role/{id}`

```json
[{ "RoleID": 1, "RoleCode": "SystemAdmin", "RoleName": "System Administrator",
   "Description": "ผู้ดูแลระบบ", "IsActive": true, "CreatedDate": "2026-12-08T10:00:00" }]
```

`POST api/role/create` ตอบกลับ `{ msg, id }`

```json
{ "params": { "RoleCode": "Viewer", "RoleName": "ผู้ดูข้อมูล", "Description": "", "IsActive": true } }
```

`POST api/role/update` ใช้ทั้งแก้ไขและลบ โดยระบุ `Action`

```json
{ "params": { "Action": "UPDATE", "RoleID": 4, "RoleCode": "Viewer", "RoleName": "ผู้ดู", "Description": "", "IsActive": true } }
{ "params": { "Action": "DELETE", "RoleID": 4 } }
```

ลบ role ที่ยังมีผู้ใช้อยู่ไม่ได้ จะได้ 409

### เมนู

`GET api/menu` (เลือกส่ง `?active=true` ได้), `GET api/menu/{id}` ข้อมูลเรียงตาม tree มาแล้ว `MenuLevel` ใช้ทำ indent ได้ (0 = เมนูหลัก)

```json
[{ "MenuID": 4, "MenuCode": "BORROWER_INTERNAL", "MenuName": "ให้กู้ยืมกับบริษัทในเครือ", "MenuType": "ROUTE",
   "RoutePath": "/borrower/4", "Icon": null, "ParentMenuID": 3, "SortOrder": 1, "OpenInNewTab": false,
   "IsActive": true, "CreatedDate": "...", "MenuLevel": 1 }]
```

`POST api/menu/create` ตอบกลับ `{ msg, id }`

```json
{ "params": { "MenuCode": "ROLE_MANAGEMENT", "MenuName": "สิทธิ์", "MenuType": "ROUTE",
              "RoutePath": "/management/role", "Icon": null, "ParentMenuID": 11, "SortOrder": 2,
              "OpenInNewTab": false, "IsActive": true } }
```

`POST api/menu/update` ใช้ field เดียวกับ create และเพิ่ม `Action` กับ `MenuID`

```json
{ "params": { "Action": "UPDATE", "MenuID": 13, "MenuCode": "ROLE_MANAGEMENT", "MenuName": "จัดการสิทธิ์", "...": "..." } }
{ "params": { "Action": "DELETE", "MenuID": 13 } }
```

- `MenuType` ต้องเป็น ROUTE, GROUP หรือ LINK
- `RoutePath`: ROUTE ต้องขึ้นต้นด้วย `/`, LINK ต้องขึ้นต้นด้วย `http://` หรือ `https://`, GROUP ไม่ใช้ (backend ตั้งเป็น null ให้) ไม่ตรงตอบ 400
- เลือกเมนูแม่เป็นตัวเองหรือเมนูย่อยของตัวเองไม่ได้ จะได้ 400
- ลบเมนูที่ยังมีเมนูย่อยไม่ได้ จะได้ 409

### สิทธิ์ของ Role

`GET api/permission?roleId=1` ได้ทุกเมนู (ข้อมูลเมนูเหมือน `GET api/menu`) พร้อมสิทธิ์ 6 ช่อง เมนูที่ยังไม่ได้ตั้งเป็น false

```json
[{ "RoleID": 1, "MenuID": 1, "MenuCode": "LOB", "MenuName": "LOB", "MenuLevel": 0, "...": "...",
   "IsVisible": true, "CanView": true, "CanCreate": true, "CanEdit": true, "CanDelete": false, "CanExport": true }]
```

`POST api/permission/save` จะเพิ่มหรือแก้เฉพาะเมนูที่ส่งไป แต่จะส่งทุกแถวในตารางไปก็ได้

```json
{ "params": { "RoleID": 1, "Permissions": [
  { "MenuID": 1, "IsVisible": true, "CanView": true, "CanCreate": true, "CanEdit": true, "CanDelete": false, "CanExport": true }
] } }
```

### ผู้ใช้และ Role

ผู้ใช้อยู่ในตาราง `T_USER` ทุกคนต้องมี role 1 role, `Username` = AD username ที่ใช้ login

`GET api/user/list`

```json
[{ "UserID": 1, "Username": "admin1", "DisplayName": "ชื่อ นามสกุล", "Email": null, "EmployeeCode": null, "Lob": "0100",
   "IsActive": true, "RoleID": 1, "RoleCode": "SystemAdmin", "RoleName": "System Administrator", "LastLoginDate": "2026-12-09T16:35:33" }]
```

`POST api/user/create` (ต้องมีสิทธิ์ Create ของ `USER_MANAGEMENT`) ตอบ `{ msg, id }`, Username ซ้ำ → 409

```json
{ "params": { "Username": "somchai.j", "DisplayName": "สมชาย ใจดี", "Lob": "0100", "RoleID": 2, "Email": "", "EmployeeCode": "" } }
```

`POST api/user/update` (สิทธิ์ Edit)

```json
// แก้ข้อมูล
{ "params": { "Action": "UPDATE", "UserID": 5, "Username": "somchai.j", "DisplayName": "สมชาย ใจดี", "Lob": "0100", "Email": "", "EmployeeCode": "" } }
// เปิด / ปิดใช้งาน (ปิดบัญชีตัวเองไม่ได้)
{ "params": { "Action": "ACTIVE", "UserID": 5, "IsActive": false } }
```

`POST api/user/role` เปลี่ยน role (ต้องส่ง `RoleID`)

```json
{ "params": { "UserID": 1, "RoleID": 2 } }
```

### สิทธิ์เฉพาะคน

`GET api/permission/user?userId=2` ได้ทุกเมนูพร้อม**สิทธิ์ที่ผู้ใช้ได้จริง**
`IsOverride = true` แปลว่าเมนูนั้นตั้งสิทธิ์เฉพาะคนไว้ ควรแสดงให้เห็นต่างจากแถวอื่น เช่นไฮไลต์หรือใส่ป้าย "กำหนดเอง"

```json
[{ "UserID": 2, "RoleID": 1, "MenuID": 1, "MenuCode": "LOB", "...": "...",
   "IsOverride": true, "IsVisible": true, "CanView": true, "CanCreate": false, "CanEdit": false, "CanDelete": false, "CanExport": false }]
```

`POST api/permission/user/save`

```json
// บันทึกสิทธิ์เฉพาะคน (Action ไม่ส่งก็ได้ ค่าเริ่มต้นคือ SAVE)
{ "params": { "Action": "SAVE", "UserID": 2, "Permissions": [
  { "MenuID": 1, "IsVisible": true, "CanView": true, "CanCreate": false, "CanEdit": false, "CanDelete": false, "CanExport": false }
] } }

// คืนค่าตาม role เฉพาะบางเมนู
{ "params": { "Action": "RESET", "UserID": 2, "Permissions": [{ "MenuID": 1 }] } }

// คืนค่าตาม role ทุกเมนู
{ "params": { "Action": "RESET", "UserID": 2 } }
```

> **ข้อควรระวัง:** ตอน SAVE ให้ส่งเฉพาะแถวที่ผู้ดูแลแก้จริงเท่านั้น
> ถ้าส่งทุกแถว ทุกเมนูจะกลายเป็นสิทธิ์เฉพาะคน และจะไม่เปลี่ยนตามเมื่อแก้สิทธิ์ของ role ในภายหลัง

### สิทธิ์ของผู้ใช้ที่ login อยู่

`GET api/permission/me` ต้องส่ง cookie ด้วย ไม่อย่างนั้นได้ 401 รูปแบบข้อมูลเหมือน `GET api/permission/user` แต่มีเฉพาะเมนูที่ใช้งานอยู่และผู้ใช้มีสิทธิ์

## 4. เงื่อนไขที่ backend จัดการให้แล้ว

- **Role ที่ปิดใช้งาน** (`IsActive = false`): ผู้ใช้ใน role นั้นจะไม่ได้สิทธิ์จาก role แต่สิทธิ์เฉพาะคนยังใช้ได้
- **เมนูที่ปิดใช้งาน:** จะไม่อยู่ในผลของ `me`
- **ลบเมนู:** สิทธิ์ของเมนูนั้นทั้งของ role และของผู้ใช้จะถูกลบด้วย
- **ลบ role:** สิทธิ์ของ role นั้นจะถูกลบด้วย
