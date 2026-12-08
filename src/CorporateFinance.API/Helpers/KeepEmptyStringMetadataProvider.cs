using Microsoft.AspNetCore.Mvc.ModelBinding.Metadata;

namespace CorporateFinance.API.Helpers;

// ค่า default ของ ASP.NET แปลง query string ว่าง (?to_date=) เป็น null
// แต่ API เดิม (Node) แยก "ไม่ส่ง" (null) กับ "ส่งค่าว่าง" ("") ออกจากกัน → ปิดการแปลงสำหรับ string
public class KeepEmptyStringMetadataProvider : IDisplayMetadataProvider
{
    public void CreateDisplayMetadata(DisplayMetadataProviderContext context)
    {
        if (context.Key.ModelType == typeof(string))
            context.DisplayMetadata.ConvertEmptyStringToNull = false;
    }
}
