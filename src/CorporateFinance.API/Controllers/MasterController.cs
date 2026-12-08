using System.Data;
using CorporateFinance.API.Data;
using CorporateFinance.API.Helpers;
using CorporateFinance.API.Models;
using Dapper;
using Microsoft.AspNetCore.Mvc;

namespace CorporateFinance.API.Controllers;

[ApiController]
[Route("api/master")]
public class MasterController(IDbConnectionFactory db) : ControllerBase
{
    // ===== Company CRUD =====
    [HttpGet("company/list")]
    public async Task<IActionResult> GetCompanyList([FromQuery] string? id)
    {
        var rows = await GetCompanies(Format.NullIfEmpty(id));
        return Ok(rows.Select(r => new
        {
            ledgerName = r.LedgerName,
            companyCodeOld = r.CompanyCodeOld,
            companyCodeSap = r.CompanyCodeSap,
            companyShortName = r.CompanyShortName,
            companyName = r.CompanyName
        }));
    }

    [HttpPost("company/create")]
    public Task<IActionResult> CreateCompany([FromBody] ParamsBody<CompanyParams> body)
        => SaveCompany("sp_Insert_Company", body.Params);

    [HttpPost("company/update")]
    public Task<IActionResult> UpdateCompany([FromBody] ParamsBody<CompanyParams> body)
        => SaveCompany("sp_Update_Company", body.Params);

    [HttpPut("company/del")]
    public async Task<IActionResult> DeleteCompany([FromBody] ParamsBody<CompanyParams> body)
    {
        var p = body.Params;
        if (string.IsNullOrEmpty(p?.LedgerName))
            return BadRequest(new { msg = "ไม่พบรหัสบริษัท" });

        using var conn = db.CreateConnection();
        var result = await conn.QuerySingleAsync<SpResult>("sp_Delete_Company",
            new { p_ledger_name = p.LedgerName },
            commandType: CommandType.StoredProcedure);
        return StatusCode(result.StatusCode, new { msg = result.Msg });
    }

    private async Task<IActionResult> SaveCompany(string sp, CompanyParams? p)
    {
        if (p is null
            || string.IsNullOrEmpty(p.LedgerName) || string.IsNullOrEmpty(p.CompanyCodeOld) || string.IsNullOrEmpty(p.CompanyCodeSap)
            || string.IsNullOrEmpty(p.CompanyShortName) || string.IsNullOrEmpty(p.CompanyName))
            return BadRequest(new { msg = "กรุณากรอกข้อมูลก่อนทำรายการ" });

        using var conn = db.CreateConnection();
        var result = await conn.QuerySingleAsync<SpResult>(sp,
            new
            {
                p_ledger_name = p.LedgerName,
                p_company_code_old = p.CompanyCodeOld,
                p_company_code_sap = p.CompanyCodeSap,
                p_company_short_name = p.CompanyShortName,
                p_company_name = p.CompanyName
            },
            commandType: CommandType.StoredProcedure);
        return StatusCode(result.StatusCode, new { msg = result.Msg });
    }

    // ===== Lookup =====
    [HttpGet("company")]
    public async Task<IActionResult> GetCompany()
        => Ok((await GetCompanies(null)).Select(r => new
        {
            id = r.LedgerName,
            name = r.CompanyName,
            short_name = r.CompanyShortName,
            old_code = r.CompanyCodeOld
        }));

    [HttpGet("lob")]
    public async Task<IActionResult> GetLob()
        => Ok((await GetCompanies(null)).Select(r => new
        {
            id = r.CompanyCodeOld,
            name = r.CompanyName,
            short_name = r.CompanyShortName,
            old_code = r.LedgerName
        }));

    [HttpGet("doctype")]
    public async Task<IActionResult> GetDocType()
    {
        using var conn = db.CreateConnection();
        var rows = await conn.QueryAsync<DocTypeRow>("sp_Get_Doc_Type", commandType: CommandType.StoredProcedure);
        return Ok(rows.Select(r => new
        {
            id = r.DocTypeCode,
            name = r.DocTypeCode + " : " + r.DocTypeName,
            type_name = r.DocTypeName
        }));
    }

    // type : 1 = ins_type 1, 4 = ins_type 4, ค่าอื่น = ins_type <> 4
    [HttpGet("institute")]
    public async Task<IActionResult> GetInstitute([FromQuery] string? type, [FromQuery] string? id)
    {
        using var conn = db.CreateConnection();
        var rows = await conn.QueryAsync<InstituteRow>("sp_Get_Institute",
            new { p_type = type, p_id = id },
            commandType: CommandType.StoredProcedure);
        return Ok(rows.Select(r => new { id = r.InsCode, name = r.InsName, ins_name = r.InsName }));
    }

    [HttpGet("institute/branch")]
    public async Task<IActionResult> GetInstituteBranch([FromQuery] string? bank, [FromQuery] string? id)
    {
        using var conn = db.CreateConnection();
        var rows = await conn.QueryAsync<InstituteBranchRow>("sp_Get_Institute_Branch",
            new { p_bank = bank, p_id = id },
            commandType: CommandType.StoredProcedure);
        return Ok(rows.Select(r => new { id = r.InsBranchCode, name = r.InsBranchName }));
    }

    [HttpGet("bank")]
    public async Task<IActionResult> GetBank()
    {
        using var conn = db.CreateConnection();
        var rows = await conn.QueryAsync<BankRow>("sp_Get_Bank", commandType: CommandType.StoredProcedure);
        return Ok(rows.Select(r => new { id = r.BankCode, name = r.BankName }));
    }

    private async Task<IEnumerable<CompanyRow>> GetCompanies(string? ledgerName)
    {
        using var conn = db.CreateConnection();
        return await conn.QueryAsync<CompanyRow>("sp_Get_Company",
            new { p_ledger_name = ledgerName },
            commandType: CommandType.StoredProcedure);
    }
}
