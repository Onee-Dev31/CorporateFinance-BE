using CorporateFinance.API.Helpers;
using CorporateFinance.API.Models;
using static CorporateFinance.API.Helpers.JsDate;

namespace CorporateFinance.API.Services;

/// <summary>
/// คำนวณดอกเบี้ยค้างรับ/ค้างจ่ายของรายงานตั๋ว (GET api/bond/report_transection)
/// พอร์ตจาก tranformAllData / setDataForReport ใน bond-repo.js แบบ 1:1
/// (ใช้ JsDate เลียนแบบ Date ของ JS เพื่อให้ตัวเลขตรงกับระบบเดิม)
/// </summary>
public class BondReportService
{
    // ช่วงวันของแต่ละเดือนที่ตั๋วมีผล (1 แถว / 1 เดือน)
    //   DStart : Invalid สำหรับ Key 1, 3 (โค้ดเดิมได้ NaN จาก string - 1)
    public record MonthPeriod(JsDate DStart, JsDate DEnd, double Days, double DaysOfYear, int Key);

    public List<object> Build(IReadOnlyList<ReportRow> rows, string reportDate)
    {
        var ret = new List<object>();
        foreach (var row in rows)
        {
            var periods = SplitByMonth(row.StartDate, row.EndDate, row.ExDate, reportDate);
            if (periods is null || periods.Count == 0) continue;   // โค้ดเดิมไม่เรียก callback → ไม่มีแถวนี้

            var item = BuildRow(row, periods, reportDate);
            if (item is not null) ret.Add(item);
        }
        return ret;
    }

    private static object? BuildRow(ReportRow r, List<MonthPeriod> periods, string reportDate)
    {
        double amtRate = r.NoteAmt * (r.IntRate / 100);

        // ดอกเบี้ยของทุกเดือนก่อนเดือนสุดท้าย (ปัดทศนิยม 2 ตำแหน่งทีละเดือน)
        double sumNoteAmt = 0;
        for (int k = 0; k < periods.Count - 1; k++)
            sumNoteAmt += Format.ToFixed(amtRate * periods[k].Days / periods[k].DaysOfYear, 2);

        var last = periods[^1];
        double days = last.Days;
        double daysOfYear = last.DaysOfYear;

        var dStart = last.DStart;
        var dEnd = last.DEnd;
        var dRp = Parse(reportDate);
        var noteDate = Parse(r.StartDate);
        var noteEnd = Parse(r.EndDate);
        var noteExp = Parse(r.ExDate);
        var dateS = Local(dStart.Year, dStart.Month, 1);
        var dateE = Local(dEnd.Year, dEnd.Month, 1);
        var dateRp = Local(dRp.Year, dRp.Month, 1);
        var dateN = Local(noteDate.Year, noteDate.Month, 1);

        if (dateRp.Time > dateE.Time)
        {
            if (((noteEnd.Time > 0 && noteEnd.Time <= dRp.Time) || (noteExp.Time > 0 && noteExp.Time <= dRp.Time))
                && dateRp.Time == dateE.Time)
            {
                days = Math.Truncate(last.Days) - 1;
            }
        }

        // B : ดอกเบี้ยเดือนปัจจุบัน
        double intCur;
        if (dateRp.Time <= dateE.Time)
        {
            intCur = Format.ToFixed(amtRate * Math.Truncate(days) / daysOfYear, 2);
        }
        else
        {
            intCur = 0;
            sumNoteAmt += Format.ToFixed(amtRate * Math.Truncate(days) / daysOfYear, 2);
        }

        // A : ยกมา
        double noteIntPrv = sumNoteAmt - (r.BenefitAmt - r.MBenefitAmt) + (r.AdjustInt - r.MAdjustInt);

        // ค้างรับ/ค้างจ่าย
        double noteIntAmt;
        if (dateS.Time <= dateN.Time)
            noteIntAmt = (noteIntPrv + intCur) - r.MBenefitAmt + r.MAdjustInt;
        else if (dateE.Time < dateRp.Time)
            noteIntAmt = noteIntPrv - r.MBenefitAmt + r.MAdjustInt;
        else
            noteIntAmt = noteIntPrv + intCur - r.MBenefitAmt + r.MAdjustInt;

        bool show = dateRp.Time <= dateE.Time
                    || r.MBenefitAmt > 0
                    || r.MAdjustInt > 0
                    || Format.ToFixed(r.BenefitAmt, 2) != Format.ToFixed(sumNoteAmt + r.AdjustInt, 2);
        if (!show) return null;

        bool isC1 = r.RowType == "C1";
        return new
        {
            Key = "D",
            ID = r.Id,
            CompanyCode = r.LedgerName,
            CompanyOld = r.ComCodeOld,
            CompanyName = r.CompanyName,
            Institute = r.InsCode,
            InstituteName = r.InsName,
            InstituteBranch = r.InsBranch,
            InsType = r.InsTypeId,
            DocTypeCode = r.DocTypeCode,
            DocTypeName = r.DocTypeName,
            NoteNo = r.NoteNo,
            NoteTypeID = r.NoteTypeId,
            NoteType = Format.Js(r.NoteTypeId) + "-" + Format.Js(r.NoteTypeName),
            AgeOfNote = r.AgeOfNote,
            AgeType = r.AgeType,
            AgeThai = Format.AgeThai(r.AgeType, r.AgeOfNote, "CALL"),
            NoteDate = Format.DateThai(r.NoteDate),
            PayDate = Format.DateThai(r.PayDate),
            EndingDate = Format.DateThai(r.EndingDate),
            startDate = r.StartDate,
            endDate = r.EndDate,
            InterestRate = r.IntRate.ToString("F4", System.Globalization.CultureInfo.InvariantCulture),
            NoteAmt = r.NoteAmt,
            NoteAmtPay = r.NoteAmtPay,
            Days = isC1 && days > 0 && dateRp.Time <= dateE.Time ? (object?)Format.Json(days) : "",
            NoteIntPvr = Format.Json(Format.ToFixed(noteIntPrv, 2)),                 // A ยกมา
            NoteIntCur = isC1 ? Format.Json(intCur) : 0,                             // B ปัจจุบัน
            NoteIntAmt = Format.Json(Format.ToFixed(noteIntAmt, 2)),                 // ค้างรับ/จ่าย
            AdjustInt = r.AdjustInt,                                                 // ปรับดอกเบี้ยรวม
            AdjustIntPrv = r.MAdjustInt,                                             // ปรับดอกเบี้ยเดือนปัจจุบัน
            Status = r.Status,
            StatusDesc = r.StatusName,
            Description = r.Description,
            BenefitDate = Format.DateThai(r.TransactionDate),
            BenefitAmt = r.MBenefitAmt,                                              // C รับดอกเบี้ย
            SumBenefitAmt = r.BenefitAmt,
            SumNoteInt = Format.Json(sumNoteAmt),
            exDate = r.ExDate,
            ExpDate = Format.DateThai(r.ExpDate),
            ExpReason = r.ExpReason,
            FromExcRate = r.FromExcRate,
            ToExcRate = r.ToExcRate,
            ExcRate = r.ExcRate == 0 ? (object)"" : r.ExcRate,
        };
    }

    private static bool IsBlankDate(string? d) => d is null || d == "0000-00-00";

    private static double DiffMonths(JsDate s, JsDate e)
        => e.Month - s.Month + 12 * (e.Year - s.Year);

    private static string? Part(string[] parts, int i) => i < parts.Length ? parts[i] : null;

    /// <summary>
    /// แบ่งช่วงตั๋วเป็นรายเดือนจนถึงวันที่รายงาน (setDataForReport เดิม)
    /// คืน null เมื่อโค้ดเดิมไม่เรียก callback
    /// </summary>
    public static List<MonthPeriod>? SplitByMonth(string? startDate, string? endDate, string? expDate, string reportDate)
    {
        try
        {
            var dStart = Parse(startDate);
            var lastDate = Local(dStart.Year, dStart.Month + 1, 0);

            var dEnd = Parse(IsBlankDate(endDate) ? reportDate : endDate);
            var dExp = Parse(IsBlankDate(expDate) ? reportDate : expDate);

            var rp = reportDate.Split('-');
            var dReport = Local(Num(Part(rp, 0)), Num(Part(rp, 1)) - 1, ParseInt(Part(rp, 2)));

            JsDate dateEnd, dateExp;
            if (!IsBlankDate(endDate))
            {
                var e = endDate!.Split('-');
                dateEnd = Local(Num(Part(e, 0)), Num(Part(e, 1)) - 1, Num(Part(e, 2)) - 1);
            }
            else dateEnd = dReport;

            if (!IsBlankDate(expDate))
            {
                var x = expDate!.Split('-');
                dateExp = Local(Num(Part(x, 0)), Num(Part(x, 1)) - 1, Num(Part(x, 2)) - 1);
            }
            else dateExp = dReport;

            // จำนวนเดือนตั้งแต่เดือนเริ่มตั๋ว
            double month;
            var firstOfStart = Local(dStart.Year, dStart.Month, 1);
            if (dEnd.Time < dReport.Time || dExp.Time < dReport.Time)
            {
                month = dEnd.Time < dExp.Time
                    ? DiffMonths(firstOfStart, Local(dEnd.Year, dEnd.Month + 1, 0))
                    : DiffMonths(firstOfStart, Local(dExp.Year, dExp.Month + 1, 0));
            }
            else
            {
                var e = Local(dReport.Year, dReport.Month + 1, 0);
                if (dReport.Time < e.Time) e = LocalDate(dReport);
                month = DiffMonths(firstOfStart, e);
            }

            var mStart = Local(dStart.Year, dStart.Month);
            var mEnd = Local(dEnd.Year, dEnd.Month);
            var mExp = Local(dExp.Year, dExp.Month);
            var mReport = Local(dReport.Year, dReport.Month);

            double thisMonth;
            if (month == 0)
            {
                if (mEnd.Time <= mStart.Time) thisMonth = 1;
                else if (mExp.Time <= mStart.Time) thisMonth = 1;
                else if (mReport.Time < mEnd.Time) thisMonth = 1;
                else thisMonth = 2;
            }
            else thisMonth = month + 1;

            // วันก่อนหน้า 1 วัน ของ dEnd / dExp ตัวที่มาก่อน
            JsDate EarlierEndMinus1() => dEnd.Time < dExp.Time
                ? Local(dEnd.Year, dEnd.Month, dEnd.Day - 1)
                : Local(dExp.Year, dExp.Month, dExp.Day - 1);

            var con = new List<MonthPeriod>();
            for (int i = 0; i < thisMonth; i++)
            {
                if (lastDate.Time < dReport.Time)
                {
                    if (i == 0)
                    {
                        // เดือนแรก
                        if (dateEnd.Time > 0 && dateEnd.Time <= lastDate.Time)
                        {
                            lastDate = dateExp.Time > 0 && dateExp.Time <= dateEnd.Time
                                ? Local(dExp.Year, dExp.Month, dExp.Day - 1)
                                : Local(dEnd.Year, dEnd.Month, dEnd.Day - 1);
                        }
                        else if (dateExp.Time > 0 && dateExp.Time <= lastDate.Time)
                        {
                            lastDate = LocalDate(dateExp);
                        }
                        con.Add(new(Invalid, lastDate, DayDiff(lastDate, dStart) + 1, DaysOfYear(lastDate), 1));
                    }
                    else
                    {
                        // เดือนถัดไป
                        var mNext = Local(lastDate.Year, lastDate.Month + 1);
                        var firstDate = Local(lastDate.Year, lastDate.Month + 1, 1);
                        if (mEnd.Time <= mNext.Time || mExp.Time <= mNext.Time)
                        {
                            if (dateEnd.Time > 0 && dReport.Time <= dateEnd.Time)
                            {
                                lastDate = dReport.Time <= dateExp.Time ? LocalDate(dReport) : LocalDate(dateExp);
                            }
                            else if (dateExp.Time > 0 && dReport.Time <= dateExp.Time)
                            {
                                lastDate = EarlierEndMinus1();
                            }
                            else
                            {
                                // เดิม: !isNaN((dateExp.getTime()) && ...) → จริงเมื่อ dateExp เป็นวันที่ที่ถูกต้อง
                                lastDate = dateExp.IsValid || dateEnd.Time > 0 ? EarlierEndMinus1() : LocalDate(dReport);
                            }
                        }
                        else
                        {
                            if (mReport.Time <= mNext.Time)
                            {
                                lastDate = LocalDate(dReport);
                            }
                            else if (mReport.Time > mNext.Time)
                            {
                                lastDate = Local(firstDate.Year, firstDate.Month + 1, 0);
                                if (dReport.Time <= lastDate.Time)
                                {
                                    // เดิมมีอีกเงื่อนไข (dateExp.getTime > 0) ซึ่งเป็นเท็จเสมอ จึงตัดออก
                                    lastDate = dateEnd.Time > 0 && dateEnd.Time <= dReport.Time
                                        ? EarlierEndMinus1()
                                        : LocalDate(dReport);
                                }
                            }
                            else
                            {
                                lastDate = mReport.Time <= mEnd.Time || mReport.Time <= mExp.Time
                                    ? LocalDate(dReport)
                                    : Local(firstDate.Year, firstDate.Month + 1, 0);
                            }
                        }
                        con.Add(new(firstDate, lastDate, DayDiff(lastDate, firstDate) + 1, DaysOfYear(lastDate), 2));
                    }
                }
                else
                {
                    // ตั๋วเริ่มในเดือนเดียวกับวันที่รายงาน
                    if (dateEnd.Time > 0 && dateEnd.Time <= lastDate.Time)
                    {
                        lastDate = dateExp.Time > 0 && dateExp.Time <= dateEnd.Time ? LocalDate(dateExp) : LocalDate(dateEnd);
                    }
                    else if (dateExp.Time > 0 && dateExp.Time <= lastDate.Time)
                    {
                        lastDate = LocalDate(dExp);
                    }
                    else if (dateEnd.Time > 0 && dReport.Time <= dateEnd.Time)
                    {
                        if (dReport.Time <= dateExp.Time)
                        {
                            if (dReport.Time <= lastDate.Time) lastDate = LocalDate(dReport);
                        }
                        else
                        {
                            lastDate = EarlierEndMinus1();
                        }
                    }
                    con.Add(new(Invalid, lastDate, DayDiff(lastDate, dStart) + 1, DaysOfYear(lastDate), 3));
                }

                if (thisMonth == i + 1) return con;
            }
            return null;
        }
        catch (Exception)
        {
            return null;   // โค้ดเดิม catch แล้วไม่เรียก callback
        }
    }
}
