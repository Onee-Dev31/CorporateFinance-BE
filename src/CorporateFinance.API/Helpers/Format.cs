using System.Globalization;

namespace CorporateFinance.API.Helpers;

// ฟังก์ชันจัดรูปแบบ (ให้ผลเหมือนฟังก์ชันเดิมใน Node)
public static class Format
{
    private static readonly CultureInfo Inv = CultureInfo.InvariantCulture;

    // null / "" → null, อื่น ๆ คืนค่าเดิม (ใช้กับ parameter ที่ "ค่าว่าง = ไม่กรอง")
    public static string? NullIfEmpty(string? s) => string.IsNullOrEmpty(s) ? null : s;

    // "dd/mm/yyyy" → "dd/mm/yyyy(พ.ศ.)"
    public static string DateThai(string? input)
    {
        if (string.IsNullOrEmpty(input) || input == "00/00/0000") return "";
        var d = input.Split('/');
        if (d.Length < 3 || !int.TryParse(d[2], out var year)) return "";
        return $"{d[0]}/{d[1]}/{year + 543}";
    }

    // 1234.5 → "1,234.50" ; 0 / null → ""
    public static string Number(double? num, int decimals)
        => num is null || num == 0 ? "" : num.Value.ToString("N" + decimals, Inv);

    // Number.prototype.toFixed(2) แล้ว parseFloat กลับ
    public static double ToFixed(double v, int decimals)
        => double.IsFinite(v) ? double.Parse(v.ToString("F" + decimals, Inv), Inv) : v;

    // อายุตั๋วภาษาไทย
    public static string AgeThai(string? ageType, int ageOfNote, string otherwise) => ageType switch
    {
        "D" => $"{ageOfNote} วัน",
        "M" => $"{ageOfNote} เดือน",
        "Y" => $"{ageOfNote} ปี",
        _ => otherwise
    };

    // JSON ของ JS เขียน NaN / Infinity เป็น null
    public static double? Json(double v) => double.IsFinite(v) ? v : null;

    // ต่อ string แบบ JS (null → "null")
    public static string Js(object? v) => v switch
    {
        null => "null",
        double d => d.ToString(Inv),
        _ => Convert.ToString(v, Inv) ?? ""
    };
}
