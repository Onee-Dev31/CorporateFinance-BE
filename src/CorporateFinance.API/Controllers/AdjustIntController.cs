using System.Data;
using CorporateFinance.API.Data;
using CorporateFinance.API.Helpers;
using CorporateFinance.API.Models;
using Dapper;
using Microsoft.AspNetCore.Mvc;

namespace CorporateFinance.API.Controllers;

[ApiController]
[Route("api/adjust")]
public class AdjustIntController(IDbConnectionFactory db) : ControllerBase
{
    [HttpGet]
    public async Task<IActionResult> Get(
        [FromQuery] string? lob, [FromQuery] string? date, [FromQuery] string? doctype,
        [FromQuery] string? noteno, [FromQuery] string? bondid, [FromQuery] string? ins)
    {
        using var conn = db.CreateConnection();
        var rows = await conn.QueryAsync<AdjustIntRow>("sp_Get_Adjust_Int",
            new
            {
                p_lob = Format.NullIfEmpty(lob),
                p_date = Format.NullIfEmpty(date),
                p_doctype = Format.NullIfEmpty(doctype),
                p_noteno = Format.NullIfEmpty(noteno),
                p_bondid = Format.NullIfEmpty(bondid),
                p_ins = Format.NullIfEmpty(ins)
            },
            commandType: CommandType.StoredProcedure);

        int i = 1;
        return Ok(rows.Select(r => new
        {
            no = i++,
            id = r.Id,
            bondId = r.BondId,
            noteNo = r.NoteNo,
            docType = r.DocTypeCode,
            docTypeName = r.DocTypeName,
            docDate = Format.DateThai(r.DocDate),
            insCode = r.InsCode,
            insName = r.InsName,
            amount = r.Amount,
            description = r.Description
        }).ToList());
    }

    [HttpPut("del")]
    public async Task<IActionResult> Delete([FromBody] ParamsBody<AdjustIntParams> body)
    {
        using var conn = db.CreateConnection();
        await conn.ExecuteAsync("sp_Delete_Adjust_Int",
            new { p_id = body.Params?.Id },
            commandType: CommandType.StoredProcedure);
        return Ok(new { msg = "แก้ไขข้อมูลสำเร็จ" });
    }

    [HttpPost("create")]
    public async Task<IActionResult> Create([FromBody] ParamsBody<AdjustIntParams> body)
    {
        var p = body.Params;
        if (p?.Lob is null)
            return StatusCode(500, new { msg = "ไม่พบข้อมูล LOB" });

        using var conn = db.CreateConnection();
        await conn.ExecuteAsync("sp_Insert_Adjust_Int",
            new
            {
                p_bond_id = p.BondId,
                p_company_code = p.Lob,
                p_ins_code = p.InsCode,
                p_transaction_date = p.ReportDate,
                p_doc_type_code = p.DocType,
                p_note_no = p.NoteNo,
                p_amount = p.Amount,
                p_description = p.Description,
                p_user_id = p.UserId
            },
            commandType: CommandType.StoredProcedure);
        return Ok(new { msg = "บันทึกข้อมูลสำเร็จ" });
    }

    [HttpPost("update")]
    public async Task<IActionResult> Update([FromBody] ParamsBody<AdjustIntParams> body)
    {
        var p = body.Params ?? new();
        using var conn = db.CreateConnection();
        await conn.ExecuteAsync("sp_Update_Adjust_Int",
            new
            {
                p_id = p.Id,
                p_company_code = p.Lob,
                p_ins_code = p.InsCode,
                p_transaction_date = p.ReportDate,
                p_doc_type_code = p.DocType,
                p_note_no = p.NoteNo,
                p_amount = p.Amount,
                p_description = p.Description
            },
            commandType: CommandType.StoredProcedure);
        return Ok(new { msg = "แก้ไขข้อมูลสำเร็จ" });
    }
}
