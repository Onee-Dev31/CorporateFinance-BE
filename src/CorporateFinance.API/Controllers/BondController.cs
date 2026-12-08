using System.Data;
using CorporateFinance.API.Data;
using CorporateFinance.API.Helpers;
using CorporateFinance.API.Models;
using CorporateFinance.API.Services;
using Dapper;
using Microsoft.AspNetCore.Mvc;

namespace CorporateFinance.API.Controllers;

[ApiController]
[Route("api/bond")]
public class BondController(IDbConnectionFactory db, BondReportService reportService) : ControllerBase
{
    [HttpGet]
    public async Task<IActionResult> Get(
        [FromQuery] string? lob, [FromQuery] string? type, [FromQuery] string? id,
        [FromQuery] string? noteno, [FromQuery] string? doctype, [FromQuery] string? instype)
    {
        if (lob is null)
            return StatusCode(500, new { msg = "ไม่พบข้อมูล LOB" });

        using var conn = db.CreateConnection();
        var rows = await conn.QueryAsync<BondRow>("sp_Get_Bond",
            new
            {
                p_lob = lob,
                p_type = Format.NullIfEmpty(type),
                p_id = Format.NullIfEmpty(id),
                p_noteno = Format.NullIfEmpty(noteno),
                p_doctype = Format.NullIfEmpty(doctype),
                p_instype = Format.NullIfEmpty(instype)
            },
            commandType: CommandType.StoredProcedure);

        return Ok(rows.Select(r => new
        {
            ID = r.Id,
            Company = r.LedgerName,
            CompanyOld = r.ComCodeOld,
            CompanyName = r.CompanyName,
            Institute = r.InsCode,
            InstituteName = r.InsName,
            InsType = r.InsTypeId,
            InstituteType = r.InsTypeName,
            InstituteBranch = r.InsBranchName,
            NoteTypeID = r.NoteTypeId,
            NoteType = Format.Js(r.NoteTypeId) + "-" + Format.Js(r.NoteTypeName),
            DocTypeCode = r.DocTypeCode,
            DocType = Format.Js(r.DocTypeCode) + "-" + Format.Js(r.DocTypeName),
            NoteNo = r.NoteNo,
            AgeOfNote = r.AgeOfNote,
            AgeType = r.AgeType,
            AgeThai = Format.AgeThai(r.AgeType, r.AgeOfNote, ""),
            PayDate = Format.DateThai(r.PayDate),
            NoteDate = Format.DateThai(r.NoteDate),
            EndingDate = Format.DateThai(r.EndingDate),
            InterestRate = r.IntRate.ToString("F4", System.Globalization.CultureInfo.InvariantCulture),
            InterestRateType = r.IntRateType,
            NoteAmt = Format.Number(r.NoteAmt, 2),
            NoteAmtPay = Format.Number(r.NoteAmtPay, 2),
            Status = r.Status,
            // คงตามสูตรเดิม (view transaction_bond คืน status เป็นข้อความอยู่แล้ว)
            StatusDesc = r.Status == "0" ? "PROCESS" : r.Status == "1" ? "DELETE" : "COMPLETE",
            Broker = r.Broker,
            BrokerName = r.BrokerName,
            Description = r.Description,
            ExpDate = Format.DateThai(r.ExpDate),
            ExpReason = r.ExpReason
        }).ToList());
    }

    [HttpPost("create")]
    public async Task<IActionResult> Create([FromBody] ParamsBody<BondParams> body)
    {
        var p = body.Params;
        if (p?.Lob is null)
            return StatusCode(500, new { msg = "ไม่พบข้อมูล LOB" });

        // จำนวนวันของตั๋ว
        string? daysOfNote = p.AgeType switch
        {
            "D" => p.Times,
            "M" => DaysBetween(p.EndDate, p.CreateDate),
            _ => "99999"
        };

        using var conn = db.CreateConnection();
        var newId = await conn.QuerySingleAsync<long>("sp_Insert_Bond",
            new
            {
                p_company_code = p.Lob,
                p_ins_code = p.Ins,
                p_ins_branch = p.Branch,
                p_note_type_id = p.MType,
                p_doc_type_code = p.DocType,
                p_note_no = p.NoteNo,
                p_age_of_note = p.Times,
                p_age_type = p.AgeType,
                p_days_of_note = daysOfNote,
                p_pay_date = p.BuyDate,
                p_note_date = p.CreateDate,
                p_ending_date = p.EndDate,
                p_int_rate = p.IntRate,
                p_note_amt = p.NoteAmt,
                p_note_amt_pay = p.NoteAmtPay,
                p_broker = p.Broker,
                p_description = p.Description,
                p_from_exchange_rate = p.FromExRate,
                p_to_exchange_rate = p.ToExRate,
                p_exchange_rate = p.Rate,
                p_user_id = p.UserId
            },
            commandType: CommandType.StoredProcedure);
        return Ok(new { msg = "บันทึกข้อมูลสำเร็จ", id = newId });
    }

    [HttpPost("update")]
    public async Task<IActionResult> Update([FromBody] ParamsBody<BondParams> body)
    {
        var p = body.Params ?? new();
        using var conn = db.CreateConnection();
        await conn.ExecuteAsync("sp_Update_Bond",
            new
            {
                p_id = p.Id,
                p_ins_code = p.Ins,
                p_ins_type_id = p.InsType,
                p_ins_branch = p.Branch,
                p_doc_type_code = p.DocType,
                p_note_no = p.NoteNo,
                p_age_of_note = p.Times,
                p_age_type = p.AgeType,
                p_note_date = p.CreateDate,
                p_ending_date = p.EndDate,
                p_int_rate = p.IntRate,
                p_note_amt = p.NoteAmt,
                p_note_amt_pay = p.NoteAmtPay,
                p_status = p.Status,
                p_broker = p.Broker,
                p_description = p.Description
            },
            commandType: CommandType.StoredProcedure);
        return Ok(new { msg = "แก้ไขข้อมูลสำเร็จ" });
    }

    [HttpPost("del")]
    public async Task<IActionResult> Delete([FromBody] ParamsBody<BondParams> body)
    {
        var p = body.Params ?? new();
        using var conn = db.CreateConnection();
        await conn.ExecuteAsync("sp_Delete_Bond",
            new { p_id = p.Id, p_user_id = p.UserId },
            commandType: CommandType.StoredProcedure);
        return Ok(new { msg = "แก้ไขข้อมูลสำเร็จ" });
    }

    [HttpPost("update/exp")]
    public async Task<IActionResult> UpdateExp([FromBody] ParamsBody<BondParams> body)
    {
        var p = body.Params ?? new();
        using var conn = db.CreateConnection();
        await conn.ExecuteAsync("sp_Update_Bond_Exp",
            new { p_id = p.Id, p_exp_date = p.Date, p_exp_reason = p.Reason, p_status = p.Status },
            commandType: CommandType.StoredProcedure);
        return Ok(new { msg = "แก้ไขข้อมูลสำเร็จ" });
    }

    // report_transection : สะกดตาม API เดิม
    [HttpGet("report_transection")]
    public async Task<IActionResult> GetReportTransaction(
        [FromQuery] string? lob, [FromQuery] string? date, [FromQuery(Name = "to_date")] string? toDate,
        [FromQuery] string? instype, [FromQuery] string? type, [FromQuery] string? ins,
        [FromQuery] string? ordertype, [FromQuery] string? noteno, [FromQuery] string? id,
        [FromQuery(Name = "doc_type")] string? docType)
    {
        if (lob is null)
            return StatusCode(500, new { msg = "ไม่พบข้อมูล LOB" });

        // A = ส่ง date อย่างเดียว, B = ส่ง date + to_date (to_date ว่างได้), "" = ไม่กรองวันที่
        var mode = string.IsNullOrEmpty(date) ? "" : toDate is null ? "A" : "B";
        var reportDate = mode == "A" ? date! : "";

        using var conn = db.CreateConnection();
        var rows = (await conn.QueryAsync<ReportRow>("sp_Get_Report_Transaction",
            new
            {
                p_mode = mode,
                p_date = date,
                p_to_date = toDate,
                p_first_date = mode == "A" ? FirstDayOfMonth(date!) : null,
                p_lob = lob,
                p_type = Format.NullIfEmpty(type),
                p_ins = Format.NullIfEmpty(ins),
                p_instype = Format.NullIfEmpty(instype),
                p_ordertype = Format.NullIfEmpty(ordertype),
                p_noteno = Format.NullIfEmpty(noteno),
                p_id = Format.NullIfEmpty(id),
                p_doc_type = Format.NullIfEmpty(docType)
            },
            commandType: CommandType.StoredProcedure)).ToList();

        if (rows.Count == 0)
            return Ok(new { msg = "ไม่พบข้อมูล" });

        if (reportDate == "")
        {
            // วันนี้ (เวลาไทย) รูปแบบเดียวกับ Node เดิม: yyyy-m-d ไม่เติม 0
            var today = DateTime.UtcNow + JsDate.LocalOffset;
            reportDate = $"{today.Year}-{today.Month}-{today.Day}";
        }

        return Ok(reportService.Build(rows, reportDate));
    }

    [HttpGet("getnote")]
    public async Task<IActionResult> GetNote([FromQuery] string? lob, [FromQuery] string? type, [FromQuery] string? date)
    {
        using var conn = db.CreateConnection();
        var rows = await conn.QueryAsync<string?>("sp_Get_Note",
            new { p_lob = lob, p_type = type, p_date = Format.NullIfEmpty(date) },
            commandType: CommandType.StoredProcedure);
        return Ok(rows);
    }

    [HttpGet("getbranch")]
    public Task<IActionResult> GetBranch() => GetStringList("sp_Get_Interest_Branch");

    [HttpGet("getcheque")]
    public Task<IActionResult> GetCheque() => GetStringList("sp_Get_Interest_Cheque");

    [HttpGet("getexpreason")]
    public Task<IActionResult> GetExpReason() => GetStringList("sp_Get_Bond_Exp_Reason");

    [HttpGet("chkbond")]
    public async Task<IActionResult> CheckBond([FromQuery] string? noteno)
    {
        using var conn = db.CreateConnection();
        var rows = await conn.QueryAsync<DocTypeRowWithNote>("sp_Check_Bond",
            new { p_noteno = noteno },
            commandType: CommandType.StoredProcedure);
        return Ok(rows.Select(r => new { note_no = r.NoteNo, doc_type = r.DocTypeCode, doc_type_name = r.DocTypeName }));
    }

    private async Task<IActionResult> GetStringList(string sp)
    {
        using var conn = db.CreateConnection();
        return Ok(await conn.QueryAsync<string?>(sp, commandType: CommandType.StoredProcedure));
    }

    // "yyyy-mm-dd" → "yyyy-mm-01"
    private static string FirstDayOfMonth(string date)
    {
        var d = date.Split('-');
        return $"{d[0]}-{(d.Length > 1 ? d[1] : "undefined")}-01";
    }

    // getDateDiff(end, start) เดิม : จำนวนวันระหว่าง 2 วันที่ (yyyy-mm-dd)
    private static string DaysBetween(string? end, string? start)
    {
        static JsDate ToDate(string? s)
        {
            var p = (s ?? "").Split('-');
            return JsDate.Local(JsDate.Num(p[0]), JsDate.Num(p.Length > 1 ? p[1] : null) - 1, JsDate.Num(p.Length > 2 ? p[2] : null));
        }
        var diff = JsDate.DayDiff(ToDate(end), ToDate(start));
        return double.IsFinite(diff) ? diff.ToString(System.Globalization.CultureInfo.InvariantCulture) : "0";
    }

    private class DocTypeRowWithNote
    {
        public string? NoteNo { get; set; }
        public string? DocTypeCode { get; set; }
        public string? DocTypeName { get; set; }
    }
}
