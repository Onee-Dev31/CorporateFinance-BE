using System.Data;
using CorporateFinance.API.Data;
using CorporateFinance.API.Helpers;
using CorporateFinance.API.Models;
using Dapper;
using Microsoft.AspNetCore.Mvc;

namespace CorporateFinance.API.Controllers;

[ApiController]
[Route("api/interest")]
public class InterestController(IDbConnectionFactory db) : ControllerBase
{
    [HttpGet]
    public async Task<IActionResult> Get(
        [FromQuery] string? lob, [FromQuery] string? date, [FromQuery] string? inttype,
        [FromQuery] string? noteno, [FromQuery] string? bondid, [FromQuery] string? ins, [FromQuery] string? key)
    {
        using var conn = db.CreateConnection();
        var rows = await conn.QueryAsync<InterestRow>("sp_Get_Interest",
            new
            {
                p_lob = Format.NullIfEmpty(lob),
                p_date = Format.NullIfEmpty(date),
                p_inttype = inttype == "ALL" ? null : Format.NullIfEmpty(inttype),
                p_noteno = Format.NullIfEmpty(noteno),
                p_bondid = Format.NullIfEmpty(bondid),
                p_ins = Format.NullIfEmpty(ins)
            },
            commandType: CommandType.StoredProcedure);

        var ret = new List<object>();
        double sum = 0;
        int i = 1;
        var recType = "";   // เดิมประกาศนอก loop: ถ้า rec_type ไม่ใช่ 1-3 จะได้ค่าของแถวก่อนหน้า
        foreach (var r in rows)
        {
            sum += r.BenefitAmt;
            recType = r.RecType switch
            {
                "1" => "เช็ค",
                "2" => "เงินสด",
                "3" => "ฝากดอกเบี้ยต่อ",
                _ => recType
            };
            ret.Add(new
            {
                no = i++,
                id = r.Id,
                bondId = r.BondId,
                companyCode = r.ComCodeOld,
                noteNo = r.NoteNo,
                benefitType = r.BenefitType == "INT" ? "ดอกเบี้ยรับ" : "ดอกเบี้ยจ่าย",
                recType,
                chequeNo = r.ChequeNo,
                chequeDate = Format.DateThai(r.ChequeDate),
                bank = r.InsCode,
                branch = r.InsBranch,
                transactionDate = Format.DateThai(r.TransactionDate),
                benefitAmt = r.BenefitAmt
            });
        }

        if (key == "Y")
            ret.Add(new { id = "รวม", benefitType = "", recType = "", transactionDate = "รวม", benefitAmt = sum });

        return Ok(ret);
    }

    [HttpPost("create")]
    public async Task<IActionResult> Create([FromBody] ParamsBody<InterestParams> body)
    {
        var p = body.Params;
        if (p?.Lob is null)
            return StatusCode(500, new { msg = "ไม่พบข้อมูล LOB" });

        using var conn = db.CreateConnection();
        await conn.ExecuteAsync("sp_Insert_Interest",
            new
            {
                p_bond_id = p.BondId,
                p_company_code = p.Lob,
                p_rec_type = p.RecType,
                p_ins_code = p.InsCode,
                p_ins_branch = p.InsBranch,
                p_cheque_no = p.ChequeNo,
                p_cheque_date = p.ChequeDate,
                p_transaction_date = p.TransactionDate,
                p_doc_type_code = p.DocType,
                p_note_type = p.NoteType,
                p_note_no = p.NoteNo,
                p_inttitue = p.Inttitue,
                p_benefit_type = p.BenefitType,
                p_benefit_amt = p.BenefitAmt,
                p_description = p.Description,
                p_user_id = p.UserId
            },
            commandType: CommandType.StoredProcedure);
        return Ok(new { msg = "บันทึกข้อมูลสำเร็จ" });
    }

    [HttpPost("update")]
    public async Task<IActionResult> Update([FromBody] ParamsBody<InterestParams> body)
    {
        var p = body.Params ?? new();
        using var conn = db.CreateConnection();
        await conn.ExecuteAsync("sp_Update_Interest",
            new
            {
                p_id = p.Id,
                p_rec_type = p.RecType,
                p_ins_code = p.InsCode,
                p_ins_branch = p.InsBranch,
                p_note_no = p.NoteNo,
                p_cheque_no = p.ChequeNo,
                p_cheque_date = p.ChequeDate,
                p_transaction_date = p.TransactionDate,
                p_doc_type_code = p.DocType,
                p_benefit_type = p.BenefitType,
                p_benefit_amt = p.BenefitAmt,
                p_description = p.Description
            },
            commandType: CommandType.StoredProcedure);
        return Ok(new { msg = "แก้ไขข้อมูลสำเร็จ" });
    }

    [HttpPost("del")]
    public async Task<IActionResult> Delete([FromBody] ParamsBody<InterestParams> body)
    {
        using var conn = db.CreateConnection();
        await conn.ExecuteAsync("sp_Delete_Interest",
            new { p_id = body.Params?.Id },
            commandType: CommandType.StoredProcedure);
        return Ok(new { msg = "ลบข้อมูลสำเร็จ" });
    }
}
