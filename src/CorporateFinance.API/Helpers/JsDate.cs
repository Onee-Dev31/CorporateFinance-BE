using System.Globalization;
using System.Text.RegularExpressions;

namespace CorporateFinance.API.Helpers;

/// <summary>
/// จำลอง Date ของ JavaScript เพื่อให้สูตรคำนวณรายงานได้ผลตรงกับ Node เดิมทุกกรณี
///  - เก็บเป็น ms นับจาก epoch (UTC) ; NaN = Invalid Date
///  - new Date(y, m, d) = เวลา local, เดือน/วันล้นได้ (เช่น d = 0 = วันสุดท้ายของเดือนก่อน)
///  - new Date("yyyy-mm-dd") = UTC เที่ยงคืน ; new Date("yyyy-m-d") = local เที่ยงคืน ; new Date(null) = epoch
/// เวลา local ของ server Node เดิม = UTC+7 (ตั้งได้ที่ Report:LocalUtcOffsetHours)
/// </summary>
public readonly partial struct JsDate
{
    private const double MsPerDay = 86_400_000d;
    private static readonly DateTime Epoch = new(1970, 1, 1, 0, 0, 0, DateTimeKind.Unspecified);

    public static TimeSpan LocalOffset { get; set; } = TimeSpan.FromHours(7);
    public static readonly JsDate Invalid = new(double.NaN);

    public double Time { get; }
    private JsDate(double time) => Time = time;

    public bool IsValid => !double.IsNaN(Time);

    private DateTime LocalClock => Epoch.AddMilliseconds(Time + LocalOffset.TotalMilliseconds);
    public double Year => IsValid ? LocalClock.Year : double.NaN;
    public double Month => IsValid ? LocalClock.Month - 1 : double.NaN;   // 0-11 เหมือน getMonth()
    public double Day => IsValid ? LocalClock.Day : double.NaN;           // getDate()

    /// <summary>new Date(y, m, d) (local)</summary>
    public static JsDate Local(double year, double month, double day = 1)
    {
        if (double.IsNaN(year) || double.IsNaN(month) || double.IsNaN(day)) return Invalid;
        try
        {
            var local = new DateTime((int)year, 1, 1).AddMonths((int)month).AddDays(Math.Truncate(day) - 1);
            return new((local - Epoch).TotalMilliseconds - LocalOffset.TotalMilliseconds);
        }
        catch (ArgumentOutOfRangeException)
        {
            return Invalid;
        }
    }

    /// <summary>new Date(local วัน/เดือน/ปี ของ d)</summary>
    public static JsDate LocalDate(JsDate d) => Local(d.Year, d.Month, d.Day);

    /// <summary>new Date(string)</summary>
    public static JsDate Parse(string? s)
    {
        if (s is null) return new(0);   // new Date(null) = epoch

        if (IsoDate().IsMatch(s))
            return DateTime.TryParseExact(s, "yyyy-MM-dd", CultureInfo.InvariantCulture, DateTimeStyles.None, out var utc)
                ? new((utc - Epoch).TotalMilliseconds)
                : Invalid;

        var m = LooseDate().Match(s);
        return m.Success
            ? Local(int.Parse(m.Groups[1].Value), int.Parse(m.Groups[2].Value) - 1, int.Parse(m.Groups[3].Value))
            : Invalid;
    }

    /// <summary>จำนวนวันระหว่าง 2 วัน (ตามวันที่ local) = getDateDiff(end, start) เดิม</summary>
    public static double DayDiff(JsDate end, JsDate start)
        => (LocalDate(end).Time - LocalDate(start).Time) / MsPerDay;

    /// <summary>จำนวนวันในปีของ d (365 / 366)</summary>
    public static double DaysOfYear(JsDate d)
        => d.IsValid ? (DateTime.IsLeapYear((int)d.Year) ? 366 : 365) : double.NaN;

    /// <summary>Number(s) ของ JS</summary>
    public static double Num(string? s)
    {
        if (s is null) return double.NaN;
        s = s.Trim();
        if (s.Length == 0) return 0;
        return double.TryParse(s, NumberStyles.Float, CultureInfo.InvariantCulture, out var v) ? v : double.NaN;
    }

    /// <summary>parseInt(s) ของ JS (อ่านเลขด้านหน้า)</summary>
    public static double ParseInt(string? s)
    {
        var m = LeadingInt().Match(s ?? "");
        return m.Success ? double.Parse(m.Value, CultureInfo.InvariantCulture) : double.NaN;
    }

    [GeneratedRegex(@"^\d{4}-\d{2}-\d{2}$")] private static partial Regex IsoDate();
    [GeneratedRegex(@"^(\d{1,4})-(\d{1,2})-(\d{1,2})$")] private static partial Regex LooseDate();
    [GeneratedRegex(@"^\s*[+-]?\d+")] private static partial Regex LeadingInt();
}
